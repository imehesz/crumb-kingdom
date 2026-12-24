-- Client side of digging: aiming, crumbs flying, lamp, depth and the antennae hint.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local D = Config.Dig
local player = Players.LocalPlayer
local Digging = {}

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include
ray.FilterDescendantsInstances = { workspace.Terrain }

-- Mouse: dig towards the spot under the cursor. Touch and gamepad: the way you face, tilted by the camera.
local function aim(root)
	local camera = workspace.CurrentCamera
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local m = UserInputService:GetMouseLocation()
		local r = camera:ViewportPointToRay(m.X, m.Y)
		local hit = workspace:Raycast(r.Origin, r.Direction * 200, ray)
		local dir = (hit and hit.Position or r.Origin + r.Direction * 40) - root.Position
		if dir.Magnitude > 2 then return dir.Unit end
	end
	local pitch = math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1)) + math.rad(15)
	local flat = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	return (flat * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)).Unit
end

-- Returns how long to wait before the next bite
function Digging.bite(root)
	local dir = aim(root)
	ReplicatedStorage.Remotes.Dig:FireServer(dir)
	return D.Cooldown
end

local function crumbs(pos, color)
	local at = Instance.new("Attachment")
	at.WorldPosition = pos
	at.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0.2) })
	e.Lifetime, e.Speed = NumberRange.new(0.35, 0.7), NumberRange.new(8, 18)
	e.SpreadAngle, e.Acceleration = Vector2.new(180, 180), Vector3.new(0, -40, 0)
	e.Parent = at
	e:Emit(14)
	Debris:AddItem(at, 1.2)
end

local lamp = Instance.new("PointLight")
lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = Color3.fromRGB(255, 225, 170), 30, 0.7, false

local function sense(pos)
	local finds, best = workspace:FindFirstChild("DigFinds"), math.huge
	for _, m in finds and finds:GetChildren() or {} do
		if m.Name == "Geode" and m.PrimaryPart then best = math.min(best, (m.PrimaryPart.Position - pos).Magnitude) end
	end
	if best > D.SenseRange then return nil end
	return best < 16 and "Your antennae are going wild!" or best < 34 and "Your antennae tingle strongly..." or "Your antennae tingle a little..."
end

-- Called a few times a second. Returns a goal text while at the Dig Site, nil elsewhere.
function Digging.update(root)
	local here = root ~= nil and Config.inDigZone(root.Position)
	lamp.Parent = here and root or nil
	Hud.HomeButton.Visible = here and (root.Position - D.Room).Magnitude > 26
	if not here then Hud.digInfo(nil) return nil end
	local depth = math.max(0, math.floor(-50 - root.Position.Y))
	local layer = Config.digLayer(root.Position.Y - 3)
	local tingle = sense(root.Position)
	Hud.digInfo(`Depth {depth}  -  {layer.Name}` .. (tingle and `  -  {tingle}` or ""))
	local nextClaws = Config.Upgrades.Claws.Levels[(player:GetAttribute("ClawsLevel") or 1) + 1]
	if nextClaws and (player:GetAttribute("Gems") or 0) >= nextClaws.Cost then return "You can afford stronger claws! Climb out to the Dig Site room" end
	local input = UserInputService.PreferredInput
	return (input == Enum.PreferredInput.Touch and "Hold BITE" or input == Enum.PreferredInput.Gamepad and "Hold the right trigger" or "Point and hold the mouse button") .. " to dig for gems"
end

function Digging.start(remotes)
	remotes:WaitForChild("Dug").OnClientEvent:Connect(function(pos, color, found)
		crumbs(pos, color)
		for i, f in found do
			task.delay((i - 1) * 0.12, Hud.popup, f.text, f.pos, f.color)
		end
	end)
	local home = remotes:WaitForChild("Home")
	Hud.HomeButton.Activated:Connect(function() home:FireServer() end)
	return function() if Hud.HomeButton.Visible then home:FireServer() end end
end

return Digging
