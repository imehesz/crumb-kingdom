-- Night raids: hungry ladybugs come down the tunnel, grab one aphid and run for the exit.
-- Raiders are drawn by the clients from the same attributes as the beetles (From, To, Start, Finish, State).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local R = Config.Raids

local Raids = {}
local raids = {} -- [player] = { raiders = {}, stolen = herd entry, lost, beaten, started }
local quiet = {} -- [player] = nights in a row without a raid
local route -- floor points from the garden to the farm gate
local rng = Random.new()
local FLAT = Vector3.new(1, 0, 1)
local folder, api, herd

local function clock() return workspace:GetServerTimeNow() end

local function where(r)
	return r.from:Lerp(r.to, math.clamp((clock() - r.start) / math.max(r.finish - r.start, 0.01), 0, 1))
end

local function go(r, state, to, seconds)
	r.from = where(r)
	r.state, r.to, r.start = state, to or r.from, clock()
	r.finish = r.start + seconds
	local way = (r.to - r.from) * FLAT
	if way.Magnitude > 0.2 then r.face = way.Unit end
	for key, value in { State = state, From = r.from, To = r.to, Start = r.start, Finish = r.finish, Face = r.face } do
		r.tag:SetAttribute(key, value)
	end
end

-- The tunnel is dug terrain, so measure its floor once
local function findRoute()
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain }
	local points = {}
	for i = 1, #R.Path - 1 do
		local a, b = R.Path[i], R.Path[i + 1]
		local n = math.max(1, math.ceil((b - a).Magnitude / 8))
		for s = i == 1 and 0 or 1, n do
			local p = a:Lerp(b, s / n)
			local hit = workspace:Raycast(p, Vector3.new(0, -25, 0), params)
			table.insert(points, hit and hit.Position or p - Vector3.new(0, 7, 0))
		end
	end
	return points
end

local function spotOn(r, i) -- everyone keeps to their own side of the tunnel
	return route[i] + Vector3.new(r.side, 0, 0)
end

local function finish(player)
	local raid = raids[player]
	if not raid then return end
	raids[player] = nil
	player:SetAttribute("Raid", nil)
	player:SetAttribute("RaidSeen", true) -- Dot has something to say about it
	if raid.lost then
		api.notice:FireClient(player, "They got away! Your aphid ran back to the big tree")
	elseif raid.beaten > 0 then
		player:SetAttribute("Gems", player:GetAttribute("Gems") + R.SafeGems)
		api.notice:FireClient(player, `Your aphids are safe! +{R.SafeGems} gems`)
	end
end

local function drop(player, raid, r) -- the aphid goes straight home
	if r.loot then
		herd.setStolen(player, r.loot, false)
		raid.stolen, r.loot = nil, nil
		r.tag:SetAttribute("Loot", nil)
	end
end

local function leave(r, state, seconds)
	r.out = true
	go(r, state, nil, seconds)
	task.delay(seconds + 0.5, r.tag.Destroy, r.tag)
end

local function think(player, raid, r)
	if r.goingHome then
		if r.at <= 1 then
			if r.loot then
				herd.lose(player, r.loot)
				raid.lost, raid.stolen, r.loot = true, nil, nil
			end
			leave(r, "gone", 0.6)
			return
		end
		r.at -= 1
		local goal = spotOn(r, r.at)
		go(r, "walk", goal, (goal - where(r)).Magnitude / (r.loot and R.CarrySpeed or R.WalkSpeed))
	elseif r.at < #route then
		r.at += 1
		local goal = spotOn(r, r.at)
		go(r, "walk", goal, (goal - where(r)).Magnitude / R.WalkSpeed)
	elseif raid.lost or clock() - raid.started > R.Patience then
		r.goingHome = true
	elseif r.state == "grab" then
		-- done stuffing the sack
		if r.prey and not raid.stolen and herd.setStolen(player, r.prey, true) then
			raid.stolen, r.loot = r.prey, r.prey
			r.tag:SetAttribute("Loot", r.prey.Kind)
			api.notice:FireClient(player, "A raider has your aphid! Stop him before he gets out!")
			r.goingHome = true
		end
		r.prey = nil
		if not r.loot then go(r, "rest", nil, 1) end
	elseif r.stall then
		r.stall = nil
		go(r, "grab", nil, R.GrabSeconds)
	elseif not raid.stolen then
		local prey, slot = herd.pickPrey(player)
		if not prey then r.goingHome = true return end
		local stall = workspace.World.AphidFarm:FindFirstChild("Stall" .. slot)
		local goal = (stall.CFrame * CFrame.new(r.side, 0, -4)).Position
		r.prey, r.stall = prey, true
		go(r, "walk", goal, (goal - where(r)).Magnitude / R.WalkSpeed)
	else
		go(r, "rest", nil, 1) -- a friend is already carrying one: stand guard
	end
end

local function step()
	local now = clock()
	for player, raid in raids do
		local left = 0
		for _, r in raid.raiders do
			if r.out then continue end
			left += 1
			if now >= r.finish then think(player, raid, r) end
		end
		if left == 0 then finish(player) end
	end
end

-- Any player may help: bites find the closest raider of anybody's raid
function Raids.near(_, pos)
	for owner, raid in raids do
		for _, r in raid.raiders do
			local p = not r.out and where(r)
			if p and math.abs(pos.Y - p.Y) < 9 and ((pos - p) * FLAT).Magnitude < R.Length * 0.5 + Config.Beetles.BiteReach then return r, owner end
		end
	end
	return nil
end

-- Ants defend on their own, as soon as one of your raiders comes close
function Raids.foe(player, root)
	local raid = raids[player]
	local best, near = nil, 30
	for _, r in raid and raid.raiders or {} do
		local d = not r.out and (where(r) - root.Position).Magnitude or math.huge
		if d < near then best, near = r, d end
	end
	if best then return best, where(best) end
	return nil
end

function Raids.hit(player, r, damage)
	local owner = r.owner
	local raid = raids[owner]
	if not raid or r.out then return end
	r.health = math.max(r.health - damage, 0)
	r.tag:SetAttribute("Health", r.health)
	if r.health > 0 then
		-- a good bite makes him stumble, but not every time
		if player and clock() - (r.stumbled or 0) > 1.4 and r.state ~= "grab" then
			r.stumbled = clock()
			local goal, left = r.to, r.finish - clock()
			go(r, "hit", nil, 0.45)
			if r.stall == nil and left > 0 and (goal - r.from).Magnitude > 0.5 then r.at += r.goingHome and 1 or -1 end
			r.at = math.clamp(r.at, r.goingHome and 1 or 0, #route)
		end
		return
	end
	drop(owner, raid, r)
	raid.beaten += 1
	leave(r, "dead", 1.6)
	owner:SetAttribute("Honeydew", owner:GetAttribute("Honeydew") + R.Honeydew)
	api.gathered:FireClient(owner, R.Honeydew, where(r) + Vector3.new(0, 4, 0), Color3.fromRGB(255, 190, 60))
end

function Raids.begin(player)
	if raids[player] or not herd.pickPrey(player) then return false end
	route = route or findRoute()
	local raid = { raiders = {}, beaten = 0, started = clock() }
	raids[player] = raid
	player:SetAttribute("Raid", true)
	api.notice:FireClient(player, "Something is sneaking into your Aphid Farm!")
	local health = R.Health + player:GetAttribute("Jaws") * R.HealthPerJaw + player:GetAttribute("AntCount") * R.HealthPerAnt
	for i = 1, #herd.data(player) >= 3 and 3 or 2 do
		local tag = Instance.new("Configuration")
		tag.Name = "Raider"
		tag:SetAttribute("Model", "Raider")
		tag:SetAttribute("Length", R.Length)
		tag:SetAttribute("MaxHealth", health)
		tag:SetAttribute("Health", health)
		local r = { owner = player, tag = tag, health = health, at = 1, side = (i - 2) * 2.2, face = Vector3.new(0, 0, -1), start = 0, finish = 0, raid = true }
		r.from = spotOn(r, 1)
		r.to = r.from
		go(r, "rest", nil, R.Head + (i - 1) * 3)
		tag.Parent = folder
		table.insert(raid.raiders, r)
	end
	return true
end

function Raids.cancel(player)
	local raid = raids[player]
	if not raid then return end
	raids[player] = nil
	player:SetAttribute("Raid", nil)
	for _, r in raid.raiders do
		drop(player, raid, r)
		r.out = true
		r.tag:Destroy()
	end
end

function Raids.remove(player)
	Raids.cancel(player)
	quiet[player] = nil
end

function Raids.start(serverApi, herdApi)
	api, herd, folder = serverApi, herdApi, workspace:WaitForChild("Beetles")
	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		local wasNight = true -- a server that starts at night waits for the next one
		while true do
			task.wait(1)
			local night = Config.isNight()
			if night and not wasNight then
				for _, player in Players:GetPlayers() do
					if not player:GetAttribute("Loaded") then continue end
					if api.inBossFight(player) then
						quiet[player] = true -- one fight at a time
					elseif quiet[player] or rng:NextNumber() < R.Chance then
						if Raids.begin(player) then quiet[player] = nil end
					else
						quiet[player] = true -- never two quiet nights in a row
					end
				end
			end
			wasNight = night
		end
	end)
end

return Raids
