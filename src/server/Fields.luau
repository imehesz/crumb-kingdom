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

-- A random piece of food near `origin`, for ants to run to. Returns the node and its field.
function Fields.pick(origin: Vector3, reach: number, ants: number)
	for _, field in fields do
		local d = (origin - field.def.Center) * Vector3.new(1, 0, 1)
		if ants >= field.def.Ants and d.Magnitude <= field.def.Radius + 4 and math.abs(origin.Y - field.def.Center.Y) < 15 then
			local options = {}
			for _, node in field.nodes do
				if node.stage > 0 and ((node.pos - origin) * Vector3.new(1, 0, 1)).Magnitude <= reach then
					table.insert(options, node)
				end
			end
			if #options > 0 then return options[math.random(#options)], field.def end
		end
	end
	return nil
end

function Fields.eat(node): boolean
	if node.stage <= 0 then return false end
	node.stage -= 1
	node.regrowAt = os.clock() + G.RegrowDelay
	show(node)
	return true
end

-- Bites up to `pieces` of the closest food, never more than `room` is worth.
-- Returns food gained, where it came from, its colour, and the name of the field.
function Fields.bite(origin: Vector3, pieces: number, room: number, ants: number)
	for _, field in fields do
		local def = field.def
		local flat = Vector3.new(origin.X - def.Center.X, 0, origin.Z - def.Center.Z)
		if ants >= def.Ants and flat.Magnitude <= def.Radius + G.Reach and math.abs(origin.Y - def.Center.Y) < 15 then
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
				Fields.eat(node)
				gained += def.Value
				first = first or node
			end
			if first then
				return math.min(gained, room), first.pos, first.part.Color, def.Name
			end
		end
	end
	return 0
end

return Fields
