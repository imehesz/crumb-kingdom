-- The two Top 50 boards in the garden: total food ever earned, across all servers.
-- Scores live in an ordered data store, key User_<UserId>. The boards themselves are built by src/dev/BuildBoards.luau.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local UserService = game:GetService("UserService")

local Leaderboard = {}
local REFRESH, PLACES, PER_BOARD = 60, 50, 25
local written = {} -- [player] = last score sent; only players whose progress is being saved
local names = {} -- [userId] = display name
local pending = 0
local hurry = false -- somebody just joined: refresh soon
local store
pcall(function() store = DataStoreService:GetOrderedDataStore("FoodTotal_v1") end)

local function send(player)
	local score = player:GetAttribute("FoodTotal")
	if not store or not score or score <= 0 or player.UserId <= 0 or not written[player] or written[player] == score then return end
	local before = written[player]
	written[player] = score
	pending += 1
	local ok, err = pcall(function() store:SetAsync("User_" .. player.UserId, math.floor(score)) end)
	pending -= 1
	if not ok then
		warn("Leaderboard score not sent for", player.UserId, err)
		if written[player] then written[player] = before end -- try again next time
	end
end

local function learnNames(list)
	local missing = {}
	for _, p in Players:GetPlayers() do names[p.UserId] = p.DisplayName end
	for _, entry in list do
		if entry.id and not names[entry.id] then table.insert(missing, entry.id) end
	end
	if #missing == 0 then return end
	local ok, infos = pcall(function() return UserService:GetUserInfosByUserIdsAsync(missing) end)
	for _, info in ok and infos or {} do names[info.Id] = info.DisplayName end
end

local function commas(n)
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- list: up to 50 of { name, score }, best first
function Leaderboard.paint(list)
	local boards = workspace:WaitForChild("World"):WaitForChild("Boards")
	for place = 1, PLACES do
		local board = boards:WaitForChild("Board" .. math.ceil(place / PER_BOARD))
		local row = board:WaitForChild("Screen"):WaitForChild("List"):WaitForChild("Row" .. place)
		local entry = list[place]
		row.PlayerName.Text = entry and entry.name or "-"
		row.Score.Text = entry and commas(entry.score) or ""
	end
end

local function refresh()
	local list = {}
	local ok, err = pcall(function()
		for _, item in store:GetSortedAsync(false, PLACES):GetCurrentPage() do
			table.insert(list, { id = tonumber(string.match(item.key, "%d+")), score = item.value })
		end
	end)
	if not ok then warn("Leaderboard not refreshed", err) return end -- keep showing the old one
	learnNames(list)
	for _, entry in list do entry.name = names[entry.id] or "Mystery ant" end
	Leaderboard.paint(list)
end

-- Call once this player's progress is loaded and being saved
function Leaderboard.join(player)
	written[player] = 0
	hurry = true
end

function Leaderboard.leave(player)
	task.spawn(send, player)
	written[player] = nil
end

function Leaderboard.start()
	if not store then return end
	task.spawn(function()
		while true do
			hurry = false
			for player in table.clone(written) do send(player) end
			refresh()
			local start = os.clock()
			repeat task.wait(1) until os.clock() - start > (hurry and 10 or REFRESH)
		end
	end)
	game:BindToClose(function()
		for player in table.clone(written) do task.spawn(send, player) end
		local start = os.clock()
		while pending > 0 and os.clock() - start < 20 do task.wait(0.1) end
	end)
end

return Leaderboard
