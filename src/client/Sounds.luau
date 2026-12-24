-- Music that follows what is going on, and every sound effect. Listens to the same attributes and remotes the screen uses.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local player = Players.LocalPlayer

local Sounds = {}
local folder = Instance.new("Folder")
folder.Name = "GameSounds"
local speaker = Instance.new("AudioDeviceOutput")
speaker.Player = player
speaker.Parent = folder

local function newPlayer(name, volume)
	local id = Config.Sounds[name]
	if not id or id == 0 then return nil end
	local p = Instance.new("AudioPlayer")
	p.Name, p.Asset, p.Volume = name, "rbxassetid://" .. id, volume
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = p, speaker
	wire.Parent = p
	p.Parent = folder
	return p
end

---------------------------------------------------------------- effects
local VOLUME = { bite = 0.3, dig = 0.4, pantry = 0.4, talk = 0.45, charge = 0.5, warn = 0.5, honeydew = 0.5, land = 0.9, wake = 0.8 }
local WAIT = { bite = 0.2, dig = 0.18, pantry = 0.55, gem = 0.25, honeydew = 0.2, full = 6 } -- seconds before the same sound may start again
local pools, lastAt = {}, {}

-- pitch 1 = as recorded; at = where it happens, so far away things are quieter
function Sounds.play(name: string, pitch: number?, at: Vector3?)
	local now = os.clock()
	if now - (lastAt[name] or -math.huge) < (WAIT[name] or 0.05) then return end
	local near = 1
	if at then
		near = 1 - math.clamp(((workspace.CurrentCamera.CFrame.Position - at).Magnitude - 30) / 70, 0, 1)
		if near <= 0 then return end
	end
	local pool = pools[name]
	if not pool or #pool == 0 then return end
	lastAt[name] = now
	pool.next = pool.next % #pool + 1
	local p = pool[pool.next]
	p:Stop()
	p.TimePosition = 0
	p.Volume = (VOLUME[name] or 0.6) * near
	p.PlaybackSpeed = (pitch or 1) * (0.94 + math.random() * 0.12) -- never twice exactly the same
	p:Play()
end
local play = Sounds.play

-- Everything is loaded up front: a sound that still has to load is lost the first time
local function loadEffects()
	for name in Config.Sounds do
		if name == "garden" or name == "night" or name == "anthill" or name == "raid" or name == "boss" then continue end
		local pool = { next = 0 }
		for i = 1, 2 do pool[i] = newPlayer(name, 0) end
		pools[name] = pool
	end
end

---------------------------------------------------------------- music
local MUSIC = { garden = 0.42, night = 0.42, anthill = 0.42, raid = 0.46, boss = 0.5 }
local FADE = 1.6
local tracks = {}

local function wanted()
	if player:GetAttribute("MusicOff") then return nil end
	local spider = workspace:FindFirstChild("Spider")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local state = spider and spider:GetAttribute("State")
	if root and state and state ~= "sleep" and state ~= "dead" and (root.Position - Config.Spider.Center).Magnitude < Config.Spider.Edge + 20 then return "boss" end
	if player:GetAttribute("Raid") then return "raid" end
	if root and root.Position.Y < Config.World.UndergroundY then return "anthill" end
	return Config.isNight() and "night" or "garden"
end

local function startMusic()
	for name in MUSIC do
		local p = newPlayer(name, 0)
		if p then
			p.Looping = true
			tracks[name] = p
		end
	end
	local want, nextLook = nil, 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		if now > nextLook then nextLook, want = now + 0.25, wanted() end
		for name, p in tracks do
			local goal = name == want and MUSIC[name] or 0
			if goal > 0 and not p.IsPlaying then p:Play() end
			local step = MUSIC[name] * dt / FADE
			p.Volume += math.clamp(goal - p.Volume, -step, step)
			if goal == 0 and p.Volume <= 0 and p.IsPlaying then
				p:Stop()
				if name == "boss" or name == "raid" then p.TimePosition = 0 end -- a new fight starts at the beginning
			end
		end
	end)
end

local function musicButton(remote)
	local button = Hud.make("TextButton", { Name = "MusicButton", Position = UDim2.new(0, 14, 0.36, 60), Size = UDim2.fromOffset(116, 46), BackgroundColor3 = Hud.INK, BackgroundTransparency = 0.15, FontFace = Hud.FONT, TextSize = 18, TextColor3 = Hud.CREAM }, Hud.gui)
	Hud.round(button, 16)
	Hud.layout(button, { Position = UDim2.fromOffset(8, 52), Size = UDim2.fromOffset(104, 40), TextSize = 16 }, { Position = UDim2.fromOffset(14, 70) })
	local function refresh()
		local off = player:GetAttribute("MusicOff")
		button.Text = off and "Music: off" or "Music: on"
		button.TextTransparency = off and 0.45 or 0
	end
	button.Activated:Connect(function() remote:FireServer(not player:GetAttribute("MusicOff")) end)
	player:GetAttributeChangedSignal("MusicOff"):Connect(refresh)
	refresh()
end

---------------------------------------------------------------- what makes which sound
local function onRise(key, action) -- when a number on the player goes up (not while a save is loading)
	local before = player:GetAttribute(key) or 0
	player:GetAttributeChangedSignal(key):Connect(function()
		local now = player:GetAttribute(key) or 0
		if now > before and player:GetAttribute("Loaded") then action(now - before) end
		before = now
	end)
end

local NOTICES = { -- pieces of messages that deserve a sound
	{ "hidden chamber!", "chamber" }, { ": level ", "upgrade" }, { "Quest done!", "quest" }, { "Beetle beaten", "quest" },
	{ "beat the Spider", "victory" }, { "aphids are safe", "victory" }, { "Welcome to the farm", "aphid" }, { "feast!", "upgrade" },
}
local VOICE = { Queen = 0.85, Dot = 1.3, Digby = 0.68 }

local function watchBeetle(tag)
	if tag:GetAttribute("Model") == "Raider" then return end
	tag:GetAttributeChangedSignal("State"):Connect(function()
		local state = tag:GetAttribute("State")
		if state == "warn" or state == "charge" then play(state, 1, tag:GetAttribute("From")) end
	end)
end

function Sounds.start(remotes)
	folder.Parent = SoundService
	startMusic()
	loadEffects()
	musicButton(remotes:WaitForChild("SetMusicOff"))
	-- a save that is loading changes every number at once: stay quiet until that is over
	while not player:GetAttribute("Loaded") do task.wait(0.2) end
	task.wait(1)

	player:GetAttributeChangedSignal("Carry"):Connect(function()
		local carry, belly = player:GetAttribute("Carry") or 0, player:GetAttribute("Belly") or math.huge
		if carry >= belly and player:GetAttribute("Loaded") then play("full") end
	end)
	onRise("Food", function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - Config.World.PantryPad).Magnitude < 16 then play("pantry") end
	end)
	onRise("Gems", function() play("gem") end)
	onRise("Honeydew", function() play("honeydew") end)
	player:GetAttributeChangedSignal("HoldingAphid"):Connect(function()
		if player:GetAttribute("HoldingAphid") then play("aphid") end
	end)
	remotes:WaitForChild("Notice").OnClientEvent:Connect(function(text)
		for _, n in NOTICES do
			if string.find(text, n[1], 1, true) then play(n[2]) return end
		end
	end)
	remotes:WaitForChild("Hatched").OnClientEvent:Connect(function(name)
		task.wait(Config.HatchTime)
		play("hatch")
		for _, def in Config.Ants do
			if def.Name == name and def.Rarity ~= "Common" and def.Rarity ~= "Uncommon" then
				task.wait(0.35)
				play("fanfare")
			end
		end
	end)
	remotes:WaitForChild("Dialog").OnClientEvent:Connect(function(d)
		if d.paid then play("quest") task.wait(0.7) end
		play("talk", VOICE[d.giver])
	end)
	remotes:WaitForChild("Dug").OnClientEvent:Connect(function(pos) play("dig", 1, pos) end)
	remotes:WaitForChild("Hurt").OnClientEvent:Connect(function() play("hurt") end)
	remotes:WaitForChild("SpiderFx").OnClientEvent:Connect(function(kind, spots, seconds)
		task.wait(kind == "web" and seconds * 0.5 or seconds)
		play(kind == "web" and "spit" or "land", 1, spots[1])
	end)
	local spider = workspace:WaitForChild("Spider")
	spider:GetAttributeChangedSignal("State"):Connect(function()
		if spider:GetAttribute("State") == "wake" then play("wake", 1, spider:GetAttribute("From")) end
	end)
	local beetles = workspace:WaitForChild("Beetles")
	beetles.ChildAdded:Connect(watchBeetle)
	for _, tag in beetles:GetChildren() do watchBeetle(tag) end
end

return Sounds
