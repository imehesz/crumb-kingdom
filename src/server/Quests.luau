-- Quests: the Queen tells the main story, Dot and Digby hand out endless small jobs.
-- The active quests are mirrored to the client in the player's "Quests" attribute (JSON).
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Q = Config.Quests

local Quests = {}
local state = {} -- [player] = { [giver] = { done = finished count, have = progress, job = current side job } }
local rng = Random.new()
local api

local function sideJob(player, giver, done)
	local scale = 1.22 ^ math.min(done, 18)
	if giver == "Dot" then
		local open = {}
		for _, f in Config.Fields do
			if (player:GetAttribute("AntCount") or 0) >= f.Ants then table.insert(open, f) end
		end
		local f = open[rng:NextInteger(math.max(1, #open - 1), #open)] -- one of the two newest areas
		-- never more than three full bellies; the food goes to Dot, not the pantry, so she pays more than it is worth
		local amount = math.floor(math.min(40 * f.Value * scale, player:GetAttribute("Belly") * 3) / 10) * 10
		return { Goal = "Bring", Target = f.Name, Amount = amount, Food = math.floor(amount * 1.5), Gems = 2 + math.min(done, 18) }
	end
	if done % 4 == 3 then return { Goal = "Chamber", Amount = 1, Gems = math.floor(25 * scale) } end
	local amount = math.floor(20 * scale)
	return { Goal = "Gems", Amount = amount, Gems = math.floor(amount * 0.4), Food = amount * 2 }
end

local function current(player, giver)
	local s = state[player][giver]
	if giver == "Queen" then return Q.Queen[s.done + 1] end
	s.job = s.job or sideJob(player, giver, s.done)
	return s.job
end

-- Some goals look at what you own, the rest count from when the quest began
local function progress(player, giver, quest)
	local have = state[player][giver].have
	if quest.Goal == "Ants" then have = player:GetAttribute("AntCount") or 0 end
	if quest.Goal == "Level" then have = player:GetAttribute(quest.Target .. "Level") or 1 end
	return math.min(have, quest.Amount)
end

function Quests.refresh(player)
	if not state[player] then return end
	local list = {}
	for _, giver in Q.Order do
		local quest = current(player, giver)
		if quest then
			local have = progress(player, giver, quest)
			table.insert(list, { giver = giver, text = Config.questText(quest), have = have, need = quest.Amount, done = have >= quest.Amount,
					carry = quest.Goal == "Bring" and math.min(api.carried(player, quest.Target), quest.Amount - have) or nil })
		end
	end
	player:SetAttribute("Quests", HttpService:JSONEncode(list))
end

function Quests.event(player, goal, amount, target)
	if not state[player] then return end
	local changed = false
	for _, giver in Q.Order do
		local quest = current(player, giver)
		if quest and quest.Goal == goal and (not quest.Target or quest.Target == target) then
			local s = state[player][giver]
			local before = s.have
			s.have += amount
			changed = true
			if before < quest.Amount and s.have >= quest.Amount then
				api.notice:FireClient(player, `Quest done! Go back to {Q.Givers[giver].Name}`)
			end
		end
	end
	if changed then Quests.refresh(player) end
end

local function talk(player, giver)
	if not state[player] then return end
	local s, quest, who = state[player][giver], current(player, giver), Q.Givers[giver]
	local paid, egg, ate
	if quest and quest.Goal == "Bring" then
		ate = api.feed(player, quest.Target, quest.Amount - s.have)
		s.have += ate
	end
	if quest and progress(player, giver, quest) >= quest.Amount then
		s.done, s.have, s.job = s.done + 1, 0, nil
		paid = Config.rewardText(quest)
		if quest.Food then player:SetAttribute("Food", player:GetAttribute("Food") + quest.Food) end
		if quest.Gems then player:SetAttribute("Gems", player:GetAttribute("Gems") + quest.Gems) end
		egg = quest.Egg
		if egg then api.giveAnt(player, quest.Egg) end
		quest = current(player, giver)
	end
	Quests.refresh(player)
	local line = quest and (quest.Line or who.Lines[s.done % #who.Lines + 1]) or who.Finished
	if ate and not paid then
		if ate > 0 then line = who.More elseif player:GetAttribute("Carry") >= player:GetAttribute("Belly") then line = who.Wrong end
	end
	if giver == "Dot" and player:GetAttribute("RaidSeen") then
		player:SetAttribute("RaidSeen", nil)
		line = Q.Givers.Dot.Alibi[rng:NextInteger(1, #Q.Givers.Dot.Alibi)]
	end
	api.dialog:FireClient(player, {
		giver = giver, line = line, paid = paid, egg = egg,
		goal = quest and Config.questText(quest), reward = quest and Config.rewardText(quest),
		have = quest and progress(player, giver, quest), need = quest and quest.Amount,
	})
end

function Quests.load(player, saved)
	local s = {}
	for _, giver in Q.Order do
		local old = saved and saved[giver] or {}
		s[giver] = { done = old.done or 0, have = old.have or 0, job = old.job }
		-- Dot's jobs used to count gathering; swap an old one for a new one
		if giver == "Dot" and old.job and old.job.Goal ~= "Bring" then s[giver].have, s[giver].job = 0, nil end
	end
	state[player] = s
	Quests.refresh(player)
end
function Quests.data(player) return state[player] end
function Quests.remove(player) state[player] = nil end

-- shared: notice, dialog, giveAnt, feed, carried
function Quests.start(shared)
	api = shared
	local stations = workspace:WaitForChild("World"):WaitForChild("Stations")
	for _, giver in Q.Order do
		task.spawn(function()
			stations:WaitForChild("Talk" .. giver):WaitForChild("Base"):WaitForChild("Prompt").Triggered:Connect(function(player) talk(player, giver) end)
		end)
	end
end

return Quests
