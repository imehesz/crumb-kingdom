-- Turns a player's avatar into an ant: antennae, jaws, extra legs and a belly that swells with food.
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

function AntSuit.wear(char)
	local head = char:WaitForChild("Head", 10)
	local torso = char:WaitForChild("UpperTorso", 5) or char:FindFirstChild("Torso")
	if not head or not torso then return end
	for _, side in { -1, 1 } do
		local base = CFrame.new(side * 0.3, head.Size.Y * 0.5, -0.2) * CFrame.Angles(-0.35, 0, -side * 0.35)
		piece(char, "Antenna", Vector3.new(0.12, 1.3, 0.12), head, base * CFrame.new(0, 0.6, 0))
		piece(char, "AntennaTip", Vector3.one * 0.32, head, base * CFrame.new(0, 1.3, 0), AMBER, true)
		piece(char, side < 0 and "JawL" or "JawR", Vector3.new(0.16, 0.2, 0.7), head,
			CFrame.new(side * 0.28, -head.Size.Y * 0.28, -head.Size.Z * 0.5 - 0.25) * CFrame.Angles(0, side * 0.35, 0))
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
