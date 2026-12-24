local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Fields = require(script.Parent.Fields)
local AntSuit = require(script.Parent.AntSuit)
local Ants = require(script.Parent.Ants)
local DigSite = require(script.Parent.DigSite)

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
remotes.Parent = ReplicatedStorage

local lastBite = {}

local function setCarry(player, amount)
	player:SetAttribute("Carry", amount)
	AntSuit.setFullness(player.Character, math.clamp(amount / player:GetAttribute("Belly"), 0, 1))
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
	setCarry(player, player:GetAttribute("Carry"))
end

local antApi -- filled in below

local function onPlayer(player)
	player:SetAttribute("Food", 0)
	player:SetAttribute("Gems", 0)
	player:SetAttribute("Carry", 0)
	for key in Config.Upgrades do player:SetAttribute(key .. "Level", 1) end
	refreshStats(player)
	Ants.setup(player, antApi)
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
	local carry = player:GetAttribute("Carry")
	local gained, pos, color = Fields.bite(root.Position + root.CFrame.LookVector * 2, player:GetAttribute("Jaws"), capacity - carry)
	if gained > 0 then
		setCarry(player, carry + gained)
		Gathered:FireClient(player, gained, pos, color)
	end
end)

local function hookUpgrades()
	local stations = workspace:WaitForChild("World"):WaitForChild("Stations")
	for key, def in Config.Upgrades do
		local prompt = stations:WaitForChild(key):WaitForChild("Base"):WaitForChild("Prompt")
		prompt.Triggered:Connect(function(player)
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
	rootOf = rootOf, setCarry = setCarry, refreshStats = refreshStats,
	dig = Dig, dug = Dug, home = Home,
	notice = Notice, hatched = Hatched, antWork = AntWork, gathered = Gathered,
}
Fields.start()
Ants.start(antApi)
task.spawn(DigSite.start, antApi)
Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(function(player)
	lastBite[player] = nil
	Ants.remove(player)
	DigSite.remove(player)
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
				player:SetAttribute("Food", player:GetAttribute("Food") + drop)
			end
		end
	end
end
