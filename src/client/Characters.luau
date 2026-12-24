-- Brings the Queen, Dot and Digby to life: they breathe, sway and turn towards you when you come close.
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer

local Characters = {}
local SEE = 45 -- studs
local MAX_TURN = { Queen = math.rad(35), Dot = math.rad(110), Digby = math.rad(110) }
local rigs = {} -- [giver] = { body, size, home, turn, extras }

local function findRig(giver)
	local rig = rigs[giver]
	if rig and rig.body:IsDescendantOf(workspace) then return rig end
	local world = workspace:FindFirstChild("World")
	local talk = world and world:FindFirstChild("Stations") and world.Stations:FindFirstChild("Talk" .. giver)
	local body = talk and talk:FindFirstChild("Body")
	if not body or not body:GetAttribute("Home") then rigs[giver] = nil return nil end
	rig = { body = body, size = body:GetAttribute("FullSize"), home = body:GetAttribute("Home"), turn = 0, extras = {} }
	for _, p in body:GetChildren() do
		if p:IsA("BasePart") then table.insert(rig.extras, { part = p, offset = p:GetAttribute("Offset") }) end
	end
	rigs[giver] = rig
	return rig
end

-- Home is the spot on the floor, facing -Z. The body's own turn is in its Turn attribute.
local function pose(rig, root, limit, phase, dt)
	local home, want = rig.home, 0
	if root then
		local to = home:PointToObjectSpace(root.Position)
		if Vector2.new(to.X, to.Z).Magnitude < SEE and math.abs(to.Y) < 25 then
			want = math.clamp(math.atan2(-to.X, -to.Z), -limit, limit)
		end
	end
	rig.turn += (want - rig.turn) * (1 - math.exp(-dt * 3))
	local t = os.clock() * 2 + phase
	local breath = math.sin(t) * 0.012
	local size = rig.size * Vector3.new(1 - breath * 0.5, 1 + breath, 1 - breath * 0.5)
	local cf = home * CFrame.Angles(0, rig.turn, 0) * CFrame.Angles(math.sin(t * 0.5) * 0.012, 0, math.sin(t * 0.37) * 0.015)
		* CFrame.new(0, size.Y / 2, 0)
	rig.body.Size = size
	rig.body.CFrame = cf * CFrame.Angles(0, rig.body:GetAttribute("Turn"), 0)
	for _, e in rig.extras do e.part.CFrame = cf * e.offset end
end

function Characters.start()
	RunService.RenderStepped:Connect(function(dt)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		for i, giver in Config.Quests.Order do
			local rig = findRig(giver)
			-- far away nobody can see it
			if rig and (workspace.CurrentCamera.CFrame.Position - rig.home.Position).Magnitude < 160 then
				pose(rig, root, MAX_TURN[giver], i * 1.7, dt)
			end
		end
	end)
end

return Characters
