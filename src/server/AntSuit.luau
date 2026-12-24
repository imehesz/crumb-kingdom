-- Turns a player's avatar into an ant: an ant head, extra legs and a belly that swells with food.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AntSuit = {}

local SHELL = Color3.fromRGB(96, 44, 30)
local AMBER = Color3.fromRGB(255, 176, 40)

local function piece(char, name, size, parentPart, c0, color, sphere)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color or SHELL
	p.Material = Enum.Material.SmoothPlastic
	p.Massless, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	if sphere then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	local w = Instance.new("Weld")
	w.Name = "AntWeld"
	w.Part0, w.Part1, w.C0 = parentPart, p, c0
	w.Parent = p
	p.CFrame = parentPart.CFrame * c0
	p.Parent = char
	return p
end

-- The 3D head (in the place, not in git) sits where the avatar's own head is. Skull = its share of the model without the antennae.
local WIDTH = 2.5 -- studs, ear to ear
local SKULL = { top = 0.2, bottom = -0.5 } -- in model heights from the middle
local HEAD_SPOTS = { "HatAttachment", "HairAttachment", "FaceFrontAttachment", "FaceCenterAttachment" }

local function hide(thing) -- hair, hats, faces and glasses go; everything worn on the body stays
	if thing:IsA("Decal") then thing.Transparency = 1 return end
	local handle = thing:IsA("Accessory") and thing:WaitForChild("Handle", 5)
	if not handle then return end
	for _, spot in HEAD_SPOTS do
		if handle:FindFirstChild(spot) then
			handle.Transparency = 1
			for _, d in handle:GetDescendants() do
				if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Fire") or d:IsA("Sparkles") then d.Enabled = false end
			end
		end
	end
end

-- Roblox draws names inside the big ant head, so everybody gets a tag above the antennae (hidden from yourself)
local function nameTag(char, head)
	local player, hum = Players:GetPlayerFromCharacter(char), char:FindFirstChildOfClass("Humanoid")
	if not player or not hum then return end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local tag = Instance.new("BillboardGui")
	tag.Name = "NameTag"
	tag.Size, tag.StudsOffsetWorldSpace = UDim2.fromScale(9, 1.3), Vector3.new(0, char:GetAttribute("HeadTop") + 2.9, 0)
	tag.Adornee, tag.PlayerToHideFrom, tag.MaxDistance, tag.LightInfluence = head, player, 110, 0
	local text = Instance.new("TextLabel")
	text.Size, text.BackgroundTransparency, text.TextScaled = UDim2.fromScale(1, 1), 1, true
	text.FontFace, text.TextColor3, text.Text = Font.fromEnum(Enum.Font.FredokaOne), Color3.fromRGB(255, 243, 219), player.DisplayName
	local edge = Instance.new("UIStroke")
	edge.Color, edge.Thickness = Color3.fromRGB(43, 24, 16), 2
	edge.Parent = text
	text.Parent = tag
	tag.Parent = char
end

local function antHead(char, head)
	local template = ReplicatedStorage:WaitForChild("Characters"):FindFirstChild("PlayerHead")
	if not template then return end
	local body = template:Clone()
	body.Name = "AntHead"
	body.Size = template.Size * (WIDTH / template:GetAttribute("SkullWidth"))
	body.Anchored, body.Massless, body.CanCollide, body.CanTouch, body.CanQuery = false, true, false, false, false
	local weld = Instance.new("Weld")
	weld.Name = "AntWeld"
	weld.Part0, weld.Part1 = head, body
	weld.C0 = CFrame.new(0, -head.Size.Y * 0.5 - SKULL.bottom * body.Size.Y - 0.08, 0) * CFrame.Angles(0, template:GetAttribute("Turn"), 0)
	weld.Parent = body
	body.CFrame = head.CFrame * weld.C0
	body.Parent = char
	char:SetAttribute("HeadTop", weld.C0.Y + SKULL.top * body.Size.Y) -- where a carried aphid sits
	head.Transparency = 1
	nameTag(char, head)
	for _, d in head:GetChildren() do hide(d) end
	head.ChildAdded:Connect(hide)
	for _, d in char:GetChildren() do task.spawn(hide, d) end
	char.ChildAdded:Connect(hide)
end

function AntSuit.wear(char)
	local head = char:WaitForChild("Head", 10)
	local torso = char:WaitForChild("UpperTorso", 5) or char:FindFirstChild("Torso")
	if not head or not torso then return end
	antHead(char, head)
	for _, side in { -1, 1 } do
		piece(char, "MidLeg", Vector3.new(1.3, 0.2, 0.2), torso,
			CFrame.new(side * (torso.Size.X * 0.5 + 0.5), -torso.Size.Y * 0.35, 0.1) * CFrame.Angles(0, 0, -side * 0.5))
	end
	piece(char, "Belly", Vector3.one, torso, CFrame.new(), SHELL, true)
	AntSuit.setFullness(char, 0)
end

function AntSuit.setFullness(char, f)
	local belly = char and char:FindFirstChild("Belly")
	local weld = belly and belly:FindFirstChild("AntWeld")
	if not weld or not weld.Part0 then return end
	local width, len = 1.3 + 2 * f, 1.8 + 2.4 * f
	belly.Size = Vector3.new(width, width, len)
	belly.Color = SHELL:Lerp(AMBER, f)
	weld.C0 = CFrame.new(0, -0.3 + f * 0.4, weld.Part0.Size.Z * 0.5 + len * 0.42) * CFrame.Angles(0.25, 0, 0)
end

return AntSuit
