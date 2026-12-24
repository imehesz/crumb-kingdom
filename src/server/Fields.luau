-- Food pieces: spawning, being bitten, growing back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Fields = {}
local fields = {}
local G = Config.Gather

local function show(node)
	local part = node.part
	if node.stage == 0 then
		part.Transparency = 1
	else
		part.Transparency = 0
		part.Size = node.size * (0.4 + 0.6 * node.stage / G.Stages)
	end
end

function Fields.start()
	local root = Instance.new("Folder")
	root.Name = "FoodPieces"
	local rng = Random.new(7)
	for _, def in Config.Fields do
		local nodes = {}
		for i = 1, def.Nodes do
			-- golden-angle spiral: even cover without visible rows
			local r = def.Radius * math.sqrt((i - 0.5) / def.Nodes)
			local a = i * 2.39996
			local scale = rng:NextNumber(0.75, 1.3)
			local part = Instance.new("Part")
			part.Name = "Food"
			part.Shape = Enum.PartType[def.Shape]
			part.Size = Vector3.one * def.Size * scale
			part.Color = def.Colors[rng:NextInteger(1, #def.Colors)]
			part.Material = Enum.Material.SmoothPlastic
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
			part.CFrame = CFrame.new(def.Center + Vector3.new(math.cos(a) * r, part.Size.Y * 0.35, math.sin(a) * r))
				* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4))
			part.Parent = root
			table.insert(nodes, { part = part, pos = part.Position, size = part.Size, stage = G.Stages, regrowAt = 0 })
		end
		table.insert(fields, { def = def, nodes = nodes })
	end
	root.Parent = workspace

	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for _, field in fields do
				for _, node in field.nodes do
					if node.stage < G.Stages and now >= node.regrowAt then
						node.stage += 1
						node.regrowAt = now + G.RegrowStep
						show(node)
					end
				end
			end
		end
	end)
end

-- Bites up to `pieces` of the closest food, never more than `room` is worth.
-- Returns food gained, where it came from, and its colour.
function Fields.bite(origin: Vector3, pieces: number, room: number)
	for _, field in fields do
		local def = field.def
		local flat = Vector3.new(origin.X - def.Center.X, 0, origin.Z - def.Center.Z)
		if flat.Magnitude <= def.Radius + G.Reach and math.abs(origin.Y - def.Center.Y) < 15 then
			local near = {}
			for _, node in field.nodes do
				if node.stage > 0 then
					local d = (node.pos - origin) * Vector3.new(1, 0, 1)
					if d.Magnitude <= G.Reach then
						table.insert(near, { node = node, dist = d.Magnitude })
					end
				end
			end
			table.sort(near, function(a, b) return a.dist < b.dist end)
			local gained, first = 0, nil
			for i = 1, math.min(pieces, #near) do
				if gained >= room then break end
				local node = near[i].node
				node.stage -= 1
				node.regrowAt = os.clock() + G.RegrowDelay
				show(node)
				gained += def.Value
				first = first or node
			end
			if first then
				return math.min(gained, room), first.pos, first.part.Color
			end
		end
	end
	return 0
end

return Fields
