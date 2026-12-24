-- Keeps each player's progress in a data store. Key: User_<UserId>.
-- A lock in the data makes sure only one server writes at a time. If loading fails the player can
-- still play, but nothing is written, so an outage can never wipe real progress.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local Save = {}
local SERVER = HttpService:GenerateGUID(false) -- not JobId, which is not reliable inside Studio
local AUTOSAVE, LOCK_LIFE = 60, 180
local owned, busy = {}, {} -- owned: we hold this player's lock
local pending = 0
local store
pcall(function() store = DataStoreService:GetDataStore("PlayerData_v1") end)

local function keyOf(player) return "User_" .. player.UserId end

local function write(player, data, release)
	while busy[player] do task.wait() end
	if not release and not owned[player] then return false end -- the final save got in first
	busy[player] = true
	local ok, err
	for attempt = 1, 4 do
		ok, err = pcall(function()
			store:UpdateAsync(keyOf(player), function(old)
				if old and old.lock and old.lock.id ~= SERVER then return nil end -- another server took over
				data.lock = if release then nil else { id = SERVER, time = os.time() }
				return data, { player.UserId }
			end)
		end)
		if ok then break end
		task.wait(attempt)
	end
	busy[player] = nil
	if not ok then warn("Saving failed for", player.UserId, err) end
	return ok
end

-- Returns the saved table (empty for a new player), or nil when saves are unavailable. Can take a while.
function Save.load(player)
	if not store then return nil end
	local failures = 0
	while player.Parent do
		local blocked, data = false, nil
		local ok, err = pcall(function()
			data = store:UpdateAsync(keyOf(player), function(old)
				local d = old or {}
				if d.lock and d.lock.id ~= SERVER and os.time() - d.lock.time < LOCK_LIFE then
					blocked = true
					return nil
				end
				blocked = false
				d.lock = { id = SERVER, time = os.time() }
				return d, { player.UserId }
			end)
		end)
		if ok and data and not blocked then
			if not player.Parent then -- left while loading: hand the lock back untouched
				write(player, data, true)
				return nil
			end
			owned[player] = true
			return data
		end
		if not ok then
			failures += 1
			if failures >= 3 or tostring(err):find("Studio access") or tostring(err):find("not enabled") then
				warn("Loading failed for", player.UserId, err)
				return nil
			end
		end
		task.wait(ok and 5 or failures * 1.5)
	end
	return nil
end

function Save.isOn(player) return owned[player] == true end

function Save.store(player, data)
	return owned[player] and write(player, data, false)
end

-- Final save when the player leaves
function Save.release(player, data)
	if not owned[player] then return end
	owned[player] = nil
	pending += 1
	write(player, data, true)
	pending -= 1
end

-- collect(player) -> table to save, or nil when the player is not ready
function Save.start(collect)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for _, player in Players:GetPlayers() do
				local data = owned[player] and collect(player)
				if data then task.spawn(Save.store, player, data) end
			end
		end
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			local data = collect(player)
			if data then task.spawn(Save.release, player, data) end
		end
		local start = os.clock()
		repeat task.wait(0.1) until pending == 0 or os.clock() - start > 25
	end)
end

return Save
