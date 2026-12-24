local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Fields = require(script.Parent.Fields)
local AntSuit = require(script.Parent.AntSuit)
local Ants = require(script.Parent.Ants)
local DigSite = require(script.Parent.DigSite)
local Quests = require(script.Parent.Quests)
local Save = require(script.Parent.Save)
local Belly = require(script.Parent.Belly)
local Aphids = require(script.Parent.Aphids)
local Beetles = require(script.Parent.Beetles)
local Raids = require(script.Parent.Raids)
local Spider = require(script.Parent.Spider)
local Leaderboard = require(script.Parent.Leaderboard)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(name)
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local Bite, Gathered, Notice = remote("Bite"), remote("Gathered"), remote("Notice")
local Hatched, AntWork = remote("Hatched"), remote("AntWork")
local Dig, Dug, Home = remote("Dig"), remote("Dug"), remote("Home")
local Dialog = remote("Dialog")
local Milk, DropAphid = remote("Milk"), remote("DropAphid")
local Hurt = remote("Hurt")
local SpiderFx = remote("SpiderFx")
local SetVolume = remote("SetVolume")
local SkipTime = RunService:IsStudio() and remote("SkipTime") or nil
local StartOver = RunService:IsStudio() and remote("StartOver") or nil
remotes.Parent = ReplicatedStorage

local lastBite = {}

-- `field` says where newly gathered food came from
local function setCarry(player, amount, field)
	local gained = amount - (player:GetAttribute("Carry") or 0)
	if field and gained > 0 then Belly.add(player, field, gained) end
	Belly.fit(player, amount)
	player:SetAttribute("Carry", amount)
	AntSuit.setFullness(player.Character, math.clamp(amount / player:GetAttribute("Belly"), 0, 1))
	Quests.refresh(player)
end

-- A character eats up to `amount` of one food out of the player's belly
local function feed(player, field, amount)
	local got = Belly.take(player, field, math.min(amount, player:GetAttribute("Carry")))
	if got > 0 then setCarry(player, player:GetAttribute("Carry") - got) end
	return got
end

-- Food that was earned counts for the leaderboard; refunds do not
local function earnFood(player, amount)
	player:SetAttribute("Food", player:GetAttribute("Food") + amount)
	player:SetAttribute("FoodTotal", player:GetAttribute("FoodTotal") + amount)
end

-- Upgrade levels plus ant bonuses -> the numbers the game uses
local function refreshStats(player)
	for key, def in Config.Upgrades do
		local value = def.Levels[player:GetAttribute(key .. "Level")].Value
		player:SetAttribute(key, value + (player:GetAttribute(key .. "Bonus") or 0))
	end
	setCarry(player, math.min(player:GetAttribute("Carry"), player:GetAttribute("Belly")))
end

local function onCharacter(player, char)
	AntSuit.wear(char)
	if player:GetAttribute("Loaded") then setCarry(player, player:GetAttribute("Carry")) end
end

local antApi -- filled in below

-- Puts saved progress (or an empty table for a fresh start) onto the player
local function apply(player, data)
	for _, key in { "Food", "Gems", "Carry" } do player:SetAttribute(key, data[key] or 0) end
	player:SetAttribute("FoodTotal", data.FoodTotal or data.Food or 0) -- saves from before the leaderboard start with what they have
	local levels = data.Levels or {}
	for key, def in Config.Upgrades do
		player:SetAttribute(key .. "Level", math.clamp(levels[key] or 1, 1, #def.Levels))
		player:SetAttribute(key .. "Bonus", 0)
	end
	-- the belly must fit what was carried before ant bonuses are counted
	local carried = data.Carry or 0
	refreshStats(player)
	Ants.setup(player, antApi, data.Ants, data.EggsHatched, data.RoyalHatched)
	-- saves from before bellies remembered the kind of food: call it crumbs
	Belly.load(player, data.Contents or (carried > 0 and { [Config.Fields[1].Name] = carried } or nil))
	setCarry(player, math.min(carried, player:GetAttribute("Belly")))
	Raids.cancel(player)
	Aphids.load(player, data.Honeydew, data.Herd)
	Quests.load(player, data.Quests)
	player:SetAttribute("SpiderWins", data.SpiderWins or 0)
	player:SetAttribute("MusicVolume", data.MusicVolume or (data.MusicOff and 0 or 1)) -- older saves only knew on and off
	player:SetAttribute("EffectsVolume", data.EffectsVolume or 1)
end

local function collect(player)
	if not player:GetAttribute("Loaded") then return nil end
	local data = { Version = 1, Levels = {}, Ants = Ants.list(player), Quests = Quests.data(player), Contents = Belly.data(player), Herd = Aphids.data(player) }
	for _, key in { "Food", "FoodTotal", "Gems", "Carry", "Honeydew", "EggsHatched", "RoyalHatched", "SpiderWins", "MusicVolume", "EffectsVolume" } do data[key] = player:GetAttribute(key) end
	for key in Config.Upgrades do data.Levels[key] = player:GetAttribute(key .. "Level") end
	return data
end

local function onPlayer(player)
	local data = Save.load(player)
	if not player.Parent then return end
	apply(player, data or {})
	player:SetAttribute("Loaded", true)
	if Save.isOn(player) then Leaderboard.join(player) end
	if not data then
		task.delay(4, function() Notice:FireClient(player, "Heads up: progress is not being saved right now") end)
	end
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then onCharacter(player, player.Character) end
end

local function rootOf(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum and hum.Health > 0 and char:FindFirstChild("HumanoidRootPart") or nil
end

Bite.OnServerEvent:Connect(function(player)
	local now = os.clock()
	if now - (lastBite[player] or 0) < Config.Gather.Cooldown * 0.8 then return end
	local root = rootOf(player)
	local capacity = player:GetAttribute("Belly")
	if not root or not capacity then return end
	lastBite[player] = now
	local mouth = root.Position + root.CFrame.LookVector * 2
	local foe = Beetles.near(player, mouth) or Raids.near(player, mouth) or Spider.near(player, mouth)
	if foe then antApi.hitFoe(player, foe, player:GetAttribute("Jaws")) return end
	local carry = player:GetAttribute("Carry")
	local gained, pos, color, where = Fields.bite(root.Position + root.CFrame.LookVector * 2, player:GetAttribute("Jaws"), capacity - carry, player:GetAttribute("AntCount") or 0)
	if gained > 0 then
		setCarry(player, carry + gained, where)
		Gathered:FireClient(player, gained, pos, color)
		Quests.event(player, "Gather", gained, where)
	end
end)

local function hookUpgrades()
	local stations = workspace:WaitForChild("World"):WaitForChild("Stations")
	for key, def in Config.Upgrades do
		local prompt = stations:WaitForChild(key):WaitForChild("Base"):WaitForChild("Prompt")
		prompt.Triggered:Connect(function(player)
			if not player:GetAttribute("Loaded") then return end
			local level = player:GetAttribute(key .. "Level")
			local nextLevel = def.Levels[level + 1]
			if not nextLevel then
				Notice:FireClient(player, def.Title .. " is already maxed out!")
				return
			end
			local currency = def.Currency or "Food"
			local have = player:GetAttribute(currency)
			if have < nextLevel.Cost then
				Notice:FireClient(player, `Need {nextLevel.Cost - have} more {currency:lower()}`)
				return
			end
			player:SetAttribute(currency, have - nextLevel.Cost)
			player:SetAttribute(key .. "Level", level + 1)
			refreshStats(player)
			Notice:FireClient(player, `{def.Title}: level {level + 1}!`)
		end)
	end
end

antApi = {
	earnFood = earnFood, rootOf = rootOf, setCarry = setCarry, feed = feed, carried = Belly.of, refreshStats = refreshStats,
	dialog = Dialog, quest = Quests.event, giveAnt = function(player, kind) task.spawn(Ants.give, player, kind, antApi) end,
	dig = Dig, dug = Dug, home = Home,
	notice = Notice, hatched = Hatched, antWork = AntWork, gathered = Gathered,
	isFeasting = Aphids.isFeasting, resetWalk = Aphids.resetWalk, hurt = Hurt, spiderFx = SpiderFx,
	foeOf = function(player, root)
		local foe, pos = Raids.foe(player, root)
		if foe then return foe, pos end
		foe, pos = Spider.foe(player, root)
		if foe then return foe, pos end
		return Beetles.foe(player, root)
	end,
	inBossFight = function(player)
		local root = rootOf(player)
		return root ~= nil and Spider.foe(player, root) ~= nil
	end,
	hitFoe = function(player, foe, damage) (foe.raid and Raids or foe.spider and Spider or Beetles).hit(player, foe, damage) end,
}
Fields.start()
Aphids.start(antApi, Milk, DropAphid)
Beetles.start(antApi)
Raids.start(antApi, Aphids)
Spider.start(antApi)
Ants.start(antApi)
task.spawn(DigSite.start, antApi)
Quests.start(antApi)
Save.start(collect)
Leaderboard.start()
SetVolume.OnServerEvent:Connect(function(player, key, value)
	if not player:GetAttribute("Loaded") or key ~= "MusicVolume" and key ~= "EffectsVolume" then return end
	if type(value) == "number" and value >= 0 and value <= 1 then player:SetAttribute(key, value) end
end)
if SkipTime then
	SkipTime.OnServerEvent:Connect(function()
		local whole = Config.Sky.DaySeconds + Config.Sky.NightSeconds
		local t, dusk = Config.skyNow() % whole, Config.Sky.DaySeconds * 0.97
		workspace:SetAttribute("SkySkip", (workspace:GetAttribute("SkySkip") or 0) + (t < dusk and dusk - t or whole - t))
	end)
end
if StartOver then
	StartOver.OnServerEvent:Connect(function(player)
		if player:GetAttribute("Loaded") then apply(player, {}) end
	end)
end
Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(function(player)
	local data = collect(player)
	lastBite[player] = nil
	Leaderboard.leave(player)
	Ants.remove(player)
	DigSite.remove(player)
	Quests.remove(player)
	Belly.remove(player)
	Raids.remove(player)
	Aphids.remove(player)
	Beetles.remove(player)
	Spider.remove(player)
	if data then Save.release(player, data) end
end)
for _, player in Players:GetPlayers() do task.spawn(onPlayer, player) end
task.spawn(hookUpgrades)

-- Pantry: standing on the leaf empties your belly into your food store.
while true do
	task.wait(0.15)
	for _, player in Players:GetPlayers() do
		local carry = player:GetAttribute("Carry") or 0
		local root = carry > 0 and rootOf(player)
		if root then
			local d = root.Position - Config.World.PantryPad
			if Vector2.new(d.X, d.Z).Magnitude <= Config.World.PantryRadius and math.abs(d.Y) < 10 then
				local drop = math.min(carry, math.ceil(player:GetAttribute("Belly") * 0.08))
				setCarry(player, carry - drop)
				earnFood(player, drop)
				Quests.event(player, "Stock", drop)
			end
		end
	end
end
