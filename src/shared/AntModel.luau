-- Builds an ant: a 3D body from ReplicatedStorage.AntBodies when one exists (simple shapes otherwise)
-- on six jointed legs. pose() moves and animates it. Ants face -Z and stand on y = 0.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AntModel = {}
AntModel.__index = AntModel

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local DARK = Color3.fromRGB(28, 18, 18)

-- Right-hand legs, front to back; the left side is mirrored. Group = which feet step together.
local LEGS = {
	{ hip = V(0.2, 0.86, -0.37), knee = V(0.8, 1.2, -0.75), foot = V(1.2, 0.08, -1.15), group = 0 },
	{ hip = V(0.2, 0.86, -0.19), knee = V(0.9, 1.2, -0.12), foot = V(1.4, 0.08, -0.08), group = 1 },
	{ hip = V(0.2, 0.86, -0.02), knee = V(0.8, 1.2, 0.5), foot = V(1.2, 0.08, 1.05), group = 0 },
}
local STRIDE, LIFT = 0.38, 0.32

function AntModel.new(def)
	local self = setmetatable({ pieces = {}, legs = {}, size = def.Size }, AntModel)
	local model = Instance.new("Model")
	model.Name = def.Name
	self.model = model
	local s, b = def.Size, def.BellyScale

	local function solid(p)
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Parent = model
		return p
	end
	local function blob(size, color) -- stretched sphere
		local p = Instance.new("Part")
		p.Size, p.Color, p.Material = size * s, color, def.Material or Enum.Material.SmoothPlastic
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
		return solid(p)
	end
	local function attach(part, offset)
		table.insert(self.pieces, { part = part, offset = offset.Rotation + offset.Position * s })
	end

	local bodies = ReplicatedStorage:FindFirstChild("AntBodies")
	local template = bodies and bodies:FindFirstChild(def.Name)
	if template then
		local body = template:Clone()
		body.Size = template.Size * s
		-- extra parts stored inside the body (like the honey belly) become pieces of their own
		for _, extra in body:GetChildren() do
			if extra:IsA("BasePart") then
				extra.Size *= s
				attach(solid(extra), extra:GetAttribute("Offset"))
			end
		end
		attach(solid(body), template:GetAttribute("Offset") or C(0, 1.3, 0))
	else
		attach(blob(V(0.8, 0.7, 1), def.Color), C(0, 0.8, 0))
		attach(blob(V(1, 0.9, 0.95), def.Color), C(0, 1, -0.95))
		attach(blob(V(1.1, 1, 1.5) * b, def.BellyColor), C(0, 0.75 + 0.25 * b, 0.45 + 0.65 * b))
		for _, side in { -1, 1 } do
			attach(blob(V(0.3, 0.38, 0.2), DARK), C(side * 0.3, 1.12, -1.35))
			attach(blob(V(0.13, 0.9, 0.13), def.Color), C(side * 0.28, 1.7, -1.25) * A(-0.5, 0, -side * 0.45))
		end
		if def.Crown then
			for k = 0, 4 do
				local a = k * math.pi * 2 / 5
				attach(blob(V(0.16, 0.45, 0.16), Color3.fromRGB(255, 225, 110)), C(math.cos(a) * 0.25, 1.6, -0.95 + math.sin(a) * 0.25))
			end
		end
	end

	local legColor = def.LegColor or def.Color
	for _, side in { -1, 1 } do
		local mirror = V(side, 1, 1)
		for _, leg in LEGS do
			local hip, knee, foot = leg.hip * mirror, leg.knee * mirror, leg.foot * mirror
			table.insert(self.legs, {
				hip = hip, knee = knee, foot = foot,
				shift = (leg.group + (side > 0 and 1 or 0)) % 2 * math.pi,
				upper = blob(V(0.23, 0.23, (knee - hip).Magnitude + 0.14), legColor),
				lower = blob(V(0.2, 0.2, (foot - knee).Magnitude + 0.14), legColor),
				toe = blob(V(0.24, 0.17, 0.4), legColor),
			})
		end
	end
	return self
end

-- phase drives the steps; swing 0 = standing still, 1 = full stride
function AntModel:pose(cf: CFrame, phase: number, swing: number)
	local parts, frames, n, s = {}, {}, 0, self.size
	local function put(part, offset)
		n += 1
		parts[n], frames[n] = part, cf * offset
	end
	for _, piece in self.pieces do put(piece.part, piece.offset) end
	for _, leg in self.legs do
		local t = phase + leg.shift
		local reach = V(0, math.max(0, math.cos(t)) * LIFT, math.sin(t) * -STRIDE) * swing
		local hip, knee, foot = leg.hip * s, (leg.knee + reach * 0.45) * s, (leg.foot + reach) * s
		put(leg.upper, CFrame.lookAt((hip + knee) / 2, knee))
		put(leg.lower, CFrame.lookAt((knee + foot) / 2, foot))
		put(leg.toe, C(foot + V(0, 0, -0.08) * s))
	end
	return parts, frames
end

function AntModel:place(cf: CFrame)
	local parts, frames = self:pose(cf, 0, 0)
	for i, p in parts do p.CFrame = frames[i] end
end

return AntModel
