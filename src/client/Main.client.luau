local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local AntSquad = require(script.Parent:WaitForChild("AntSquad"))
local AntUi = require(script.Parent:WaitForChild("AntUi"))
local Digging = require(script.Parent:WaitForChild("Digging"))
local QuestUi = require(script.Parent:WaitForChild("QuestUi"))
local Characters = require(script.Parent:WaitForChild("Characters"))
local Daylight = require(script.Parent:WaitForChild("Daylight"))
local Herd = require(script.Parent:WaitForChild("Herd"))
local BeetleView = require(script.Parent:WaitForChild("BeetleView"))
local SpiderView = require(script.Parent:WaitForChild("SpiderView"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local SettingsUi = require(script.Parent:WaitForChild("SettingsUi"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local W = Config.World

Hud.start()
AntSquad.start(remotes:WaitForChild("AntWork"))
task.spawn(AntUi.start, remotes:WaitForChild("Hatched"))
task.spawn(QuestUi.start, remotes)
Characters.start()
Daylight.start(RunService:IsStudio() and remotes:WaitForChild("SkipTime") or nil)
task.spawn(BeetleView.start, remotes:WaitForChild("Hurt"))
task.spawn(Sounds.start, remotes)
task.spawn(SettingsUi.start, remotes)
task.spawn(SpiderView.start, remotes:WaitForChild("SpiderFx"))

-- Input: one Bite action for mouse, keyboard, gamepad and touch
local inputs = Instance.new("Folder")
inputs.Name = "Inputs"
local context = Instance.new("InputContext")
context.Name = "PlayContext"
context.Parent = inputs
local biteAction = Instance.new("InputAction")
biteAction.Name = "Bite"
biteAction.Parent = context
for _, key in { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.F, Enum.KeyCode.ButtonR2 } do
	local b = Instance.new("InputBinding")
	b.KeyCode = key
	b.Parent = biteAction
end
local touch = Instance.new("InputBinding")
touch.UIButton = Hud.BiteButton
touch.Parent = biteAction
local homeAction = Instance.new("InputAction")
homeAction.Name = "ClimbOut"
homeAction.Parent = context
for _, key in { Enum.KeyCode.H, Enum.KeyCode.DPadUp } do
	local b = Instance.new("InputBinding")
	b.KeyCode = key
	b.Parent = homeAction
end
local dropAction = Instance.new("InputAction")
dropAction.Name = "DropAphid"
dropAction.Parent = context
for _, key in { Enum.KeyCode.Q, Enum.KeyCode.DPadDown } do
	local b = Instance.new("InputBinding")
	b.KeyCode = key
	b.Parent = dropAction
end
local dropTouch = Instance.new("InputBinding")
dropTouch.UIButton = Hud.DropButton
dropTouch.Parent = dropAction
local squadAction = Instance.new("InputAction")
squadAction.Name = "Squad"
squadAction.Parent = context
local squadKey = Instance.new("InputBinding")
squadKey.KeyCode = Enum.KeyCode.DPadLeft
squadKey.Parent = squadAction
squadAction.Pressed:Connect(AntUi.toggle)
inputs.Parent = ReplicatedStorage
homeAction.Pressed:Connect(Digging.start(remotes))
task.spawn(function() dropAction.Pressed:Connect(Herd.start(remotes)) end)

local function refreshInput()
	Hud.BiteButton.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshInput)
refreshInput()

local function rootPart()
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local headRest = setmetatable({}, { __mode = "k" })
local function chomp() -- a quick nod
	local head = player.Character and player.Character:FindFirstChild("AntHead")
	local weld = head and head:FindFirstChild("AntWeld")
	if not weld then return end
	headRest[weld] = headRest[weld] or weld.C0
	weld.C0 = CFrame.new(0, 0, -0.25) * CFrame.Angles(-0.3, 0, 0) * headRest[weld]
	TweenService:Create(weld, TweenInfo.new(0.2, Enum.EasingStyle.Back), { C0 = headRest[weld] }):Play()
end

local nextBite = 0
RunService.Heartbeat:Connect(function()
	if not player:GetAttribute("Loaded") or not biteAction:GetState() or Hud.panelOpen() or os.clock() < nextBite or not rootPart() then return end
	nextBite = os.clock() + Config.Gather.Cooldown
	chomp()
	if Config.inDigZone(rootPart().Position) then
		nextBite = os.clock() + Digging.bite(rootPart())
	elseif player:GetAttribute("Carry") >= player:GetAttribute("Belly") and not BeetleView.near(rootPart(), Config.Beetles.BiteReach) and not SpiderView.near(rootPart(), Config.Spider.BiteReach) then
		Hud.notice("Belly full! Take it down to the pantry")
	else
		remotes.Bite:FireServer()
		Sounds.play("bite")
	end
end)

remotes.Gathered.OnClientEvent:Connect(function(amount, position, color) Hud.popup("+" .. amount, position, color) end)
remotes.Notice.OnClientEvent:Connect(Hud.notice)

-- Upgrade prompts show this player's own level and price
local function refreshPrompt(key, prompt)
	local def = Config.Upgrades[key]
	local level = player:GetAttribute(key .. "Level") or 1
	local nextLevel = def.Levels[level + 1]
	prompt.ObjectText = `{def.Title} (level {level})`
	prompt.ActionText = nextLevel and `Upgrade for {nextLevel.Cost} {(def.Currency or "Food"):lower()}` or "Maxed out"
end
local function refreshNest(prompt)
	local full = (player:GetAttribute("AntCount") or 0) >= Config.MaxAnts
	prompt.ObjectText = full and "Ant egg (squad full: replaces your weakest)" or "Ant egg"
	prompt.ActionText = `Hatch for {player:GetAttribute("EggCost") or "?"} food`
end
local function refreshRoyal(prompt)
	prompt.ObjectText = "Royal egg: rare ants or better"
	prompt.ActionText = `Hatch for {player:GetAttribute("RoyalCost") or "?"} gems`
end
local function watchPrompt(d)
	local station = d:IsA("ProximityPrompt") and d.Parent and d.Parent.Parent
	if station and station.Name == "RoyalNest" then
		refreshRoyal(d)
		player:GetAttributeChangedSignal("RoyalCost"):Connect(function() refreshRoyal(d) end)
	end
	if station and station.Name == "Nest" then
		refreshNest(d)
		player:GetAttributeChangedSignal("EggCost"):Connect(function() refreshNest(d) end)
		player:GetAttributeChangedSignal("AntCount"):Connect(function() refreshNest(d) end)
	end
	if station and Config.Upgrades[station.Name] then
		refreshPrompt(station.Name, d)
		player:GetAttributeChangedSignal(station.Name .. "Level"):Connect(function() refreshPrompt(station.Name, d) end)
	end
end
workspace.DescendantAdded:Connect(watchPrompt)
for _, d in workspace:GetDescendants() do watchPrompt(d) end

-- Guide trail towards the next goal
local target = Instance.new("Attachment")
target.Parent = workspace.Terrain
local beam = Instance.new("Beam")
beam.Attachment1 = target
beam.Width0, beam.Width1 = 0.6, 0.6
beam.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80))
beam.Transparency = NumberSequence.new(0.35)
beam.LightEmission, beam.FaceCamera = 0.6, true
beam.Parent = workspace.Terrain

local upgradeCost = math.huge
while true do
	task.wait(0.2)
	local root = rootPart()
	local digGoal = Digging.update(root)
	if not root then beam.Enabled = false continue end
	local pos = root.Position
	local under = pos.Y < W.UndergroundY
	Daylight.setUnder(under)

	upgradeCost = math.huge
	for key, def in Config.Upgrades do
		local nextLevel = def.Levels[(player:GetAttribute(key .. "Level") or 1) + 1]
		if nextLevel and not def.Currency then upgradeCost = math.min(upgradeCost, nextLevel.Cost) end
	end
	local carry, cap, food = player:GetAttribute("Carry") or 0, player:GetAttribute("Belly") or 1, player:GetAttribute("Food") or 0
	local antCount = player:GetAttribute("AntCount") or 0
	local aim
	local fight = SpiderView.goal()
	if fight then
		Hud.goal(fight)
	elseif player:GetAttribute("Raid") then
		aim = under and W.Farm or W.TunnelMouth
		Hud.goal("Ladybugs are raiding your Aphid Farm! Bite them!")
	elseif player:GetAttribute("HoldingAphid") then
		aim = under and W.Farm or W.TunnelMouth
		Hud.goal(under and "Bring the aphid to the Aphid Farm" or "Carry the aphid down into the anthill")
	elseif digGoal then
		Hud.goal(digGoal)
	elseif carry >= cap or (under and carry > 0) then
		aim = under and W.PantryPad or W.TunnelMouth
		Hud.goal(under and "Stand on the leaf to stock the pantry" or QuestUi.carrying("Dot") and "Belly full! Feed Dot, or head down into the anthill" or "Belly full! Head down into the anthill")
	elseif QuestUi.ready("Queen") then
		aim = under and W.Queen or W.TunnelMouth
		Hud.goal("The Queen has a reward for you!")
	elseif antCount < Config.MaxAnts and food >= (player:GetAttribute("EggCost") or math.huge) then
		aim = under and W.Nest or W.TunnelMouth
		Hud.goal(under and "Hatch an ant egg in the Nursery" or "You can afford an egg! Visit the Nursery")
	elseif food >= upgradeCost then
		if not under then aim = W.TunnelMouth end
		Hud.goal(under and "Buy an upgrade from a glowing station" or "You can afford an upgrade in the anthill")
	else
		local how = UserInputService.PreferredInput == Enum.PreferredInput.Touch and "Hold BITE"
			or UserInputService.PreferredInput == Enum.PreferredInput.Gamepad and "Hold the right trigger" or "Hold the mouse button"
		if under then
			Hud.goal("Dig for gems at the Dig Site, or climb up for more food")
		else
			Hud.goal(how .. " in a food field to gather")
			if carry == 0 and food == 0 then aim = Config.Fields[1].Center + Vector3.new(0, 2, 0) end
		end
	end
	local rootAttachment = root:FindFirstChild("RootAttachment") or root:FindFirstChildOfClass("Attachment")
	beam.Attachment0 = rootAttachment
	beam.Enabled = aim ~= nil and rootAttachment ~= nil and (aim - pos).Magnitude > 14
	if aim then target.WorldPosition = aim end
end
