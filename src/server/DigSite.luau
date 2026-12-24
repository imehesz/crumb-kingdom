-- The Dig Site: layered terrain players carve for real, gems in the walls, hidden chambers with geodes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local D = Config.Dig
local T = workspace.Terrain
local AIR = Enum.Material.Air

local DigSite = {}
local rng = Random.new()
local gems = {} -- [model] = { pos, value, name, color, geode }
local lastDig, luck, lastNag, bites = {}, {}, {}, {}
local dugVolume, resetAt, warned = 0, nil, false

local folder = Instance.new("Folder")
folder.Name = "DigFinds"
folder.Parent = workspace

---------------------------------------------------------------- crystals
local function crystal(pos, kind, scale, geode)
	local model = Instance.new("Model")
	model.Name = geode and "Geode" or kind.Name
	local up = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, 6.28), rng:NextNumber(-0.6, 0.6))
	for i = 1, geode and 7 or 3 do
		local p = Instance.new("Part")
		local h = (i == 1 and 3 or rng:NextNumber(1.6, 2.4)) * scale
		p.Size = Vector3.new(0.9 * scale, h, 0.9 * scale)
		p.Color = kind.Color:Lerp(Color3.new(0, 0, 0), i == 1 and 0.3 or 0)
		p.Material = i == 1 and Enum.Material.Neon or Enum.Material.Glass
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		local lean = i == 1 and 0 or 0.65
		p.CFrame = up * CFrame.Angles(0, i * 2.4, 0) * CFrame.Angles(lean, 0, 0) * CFrame.new(0, h * 0.3, 0)
		p.Parent = model
		if i == 1 then
			model.PrimaryPart = p
			local l = Instance.new("PointLight")
			l.Color, l.Range, l.Brightness = kind.Color, geode and 22 or 9, geode and 1 or 0.8
			l.Parent = p
		end
	end
	gems[model] = { pos = pos, value = kind.Value * (geode and D.GeodeBonus or 1), name = model.Name, color = kind.Color, geode = geode }
	model.Parent = folder
end

local function pickGem(layer)
	local total = 0
	for _, g in layer.Gems do total += g.Weight end
	local r = rng:NextNumber(0, total)
	for _, g in layer.Gems do
		r -= g.Weight
		if r <= 0 then return g end
	end
	return layer.Gems[1]
end

---------------------------------------------------------------- terrain
local function reset()
	for model in gems do model:Destroy() end
	table.clear(gems)
	local size = D.Max - D.Min
	local top = D.Max.Y
	for _, layer in D.Layers do
		local bottom = math.max(layer.Bottom, D.Min.Y)
		T:FillBlock(CFrame.new((D.Min.X + D.Max.X) / 2, (top + bottom) / 2, (D.Min.Z + D.Max.Z) / 2), Vector3.new(size.X, top - bottom, size.Z), layer.Material)
		top = bottom
		task.wait()
	end
	-- the entrance room reaches into the zone: open it again and keep its floor flat
	T:FillBall(D.Room, 22, AIR)
	T:FillBlock(CFrame.new(100, -64, -125), Vector3.new(60, 16, 60), D.Layers[1].Material)
	-- hidden chambers
	for _, index in D.Chambers do
		local layer = D.Layers[index]
		local ceiling = index == 1 and D.Max.Y or D.Layers[index - 1].Bottom
		local floor = math.max(layer.Bottom, D.Min.Y)
		local pos
		repeat
			pos = Vector3.new(rng:NextNumber(D.Min.X + 40, D.Max.X - 16), rng:NextNumber(floor + 14, ceiling - 14), rng:NextNumber(D.Min.Z + 16, D.Max.Z - 16))
		until (pos - D.Room).Magnitude > 45
		T:FillBall(pos, 10, AIR)
		crystal(pos - Vector3.new(0, 6.5, 0), layer.Gems[#layer.Gems], 2.2, true)
		for k = 1, 5 do
			local a = k * 1.257
			crystal(pos + Vector3.new(math.cos(a) * 7, -5, math.sin(a) * 7), pickGem(layer), 1)
		end
	end
	dugVolume, resetAt, warned = 0, nil, false
end

-- cubic studs of earth in the cells around a ball
local function earth(center, radius)
	local pad = Vector3.one * (radius + 2)
	local _, occupancy = T:ReadVoxels(Region3.new(center - pad, center + pad):ExpandToGrid(4), 4)
	local sum = 0
	local size = occupancy.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do sum += occupancy[x][y][z] end
		end
	end
	return sum * 64
end

local function isSolid(pos)
	local _, occupancy = T:ReadVoxels(Region3.new(pos - Vector3.one, pos + Vector3.one):ExpandToGrid(4), 4)
	return occupancy[1][1][1] > 0.6
end

local function inside(pos, margin)
	local lo, hi = D.Min + Vector3.one * margin, D.Max - Vector3.one * margin
	return pos.X > lo.X and pos.X < hi.X and pos.Y > lo.Y and pos.Y < hi.Y and pos.Z > lo.Z and pos.Z < hi.Z
end

-- Good digging earns a vein: some gems straight ahead, some peeking out of the walls.
local function spawnVein(center, dir, radius, layer)
	local side = dir:Cross(math.abs(dir.Y) > 0.9 and Vector3.xAxis or Vector3.yAxis).Unit
	local up = side:Cross(dir)
	local kind, placed = pickGem(layer), false
	for i = 1, rng:NextInteger(1, 3) do
		local a = rng:NextNumber(0, math.pi * 2)
		local out = i == 1 and rng:NextNumber(0, 2) or radius + 0.4
		local pos = center + dir * (radius + 1 + i * 2) + (side * math.cos(a) + up * math.sin(a)) * out
		if inside(pos, 3) and isSolid(pos) then
			crystal(pos, kind, 1)
			placed = true
		end
	end
	return placed
end

---------------------------------------------------------------- digging
local function nag(player, api, text)
	if os.clock() - (lastNag[player] or 0) > 2 then
		lastNag[player] = os.clock()
		api.notice:FireClient(player, text)
	end
end

local function dig(player, dir, api)
	if typeof(dir) ~= "Vector3" or dir ~= dir or dir.Magnitude < 0.5 or dir.Magnitude > 2 then return end
	dir = dir.Unit
	local root, level = api.rootOf(player), player:GetAttribute("ClawsLevel")
	if not root or not level then return end
	local radius = player:GetAttribute("Claws")
	local center = Config.digCenter(root.Position, dir, radius)
	local layer, index = Config.digLayer(center.Y)
	local now = os.clock()
	if now - (lastDig[player] or 0) < D.Cooldown * 0.8 then return end
	lastDig[player] = now

	local found = {}
	local function collect()
		for model, gem in gems do
			if (gem.pos - center).Magnitude <= radius + (gem.geode and 3 or 1) then
				gems[model] = nil
				model:Destroy()
				player:SetAttribute("Gems", player:GetAttribute("Gems") + gem.value)
				api.quest(player, "Gems", gem.value)
				if gem.geode then api.quest(player, "Chamber", 1) end
				table.insert(found, { text = `+{gem.value} {gem.name}`, pos = gem.pos, color = gem.color })
				if gem.geode then
					api.notice:FireAllClients(`{player.DisplayName} found a hidden chamber! +{gem.value} gems`)
				end
			end
		end
	end

	if not inside(center, radius) then
		if (root.Position - D.Room).Magnitude > 24 then nag(player, api, "Solid bedrock! Try another way") end
		return
	end
	if index > level then
		collect()
		if #found > 0 then api.dug:FireClient(player, center, layer.Color, found) end
		nag(player, api, `{layer.Name} is too hard! You need claws level {index}`)
		return
	end
	collect()
	bites[player] = (bites[player] or 0) + 1
	if bites[player] < math.max(1, layer.Bites - (level - index)) then
		api.dug:FireClient(player, center + dir * radius * 0.6, layer.Color, found) -- cracks first
		return
	end
	bites[player] = 0
	local before = earth(center, radius)
	T:FillBall(center, radius, AIR)
	local removed = before - earth(center, radius)
	collect()
	if removed > 15 then
		dugVolume += removed
		resetAt = resetAt or now + D.ResetTime
		luck[player] = (luck[player] or 0) + removed * rng:NextNumber(0.6, 1.4)
		if luck[player] >= D.VeinEvery and spawnVein(center, dir, radius, layer) then luck[player] = 0 end
	end
	if removed > 15 or #found > 0 then
		for _, other in Players:GetPlayers() do
			local r = api.rootOf(other)
			if other == player or r and (r.Position - center).Magnitude < 120 then
				api.dug:FireClient(other, center, layer.Color, other == player and found or {})
			end
		end
	end
end

local function sendHome(player, api)
	local root = api.rootOf(player)
	if root and Config.inDigZone(root.Position) then
		player.Character:PivotTo(CFrame.lookAt(D.Home, D.Home + Vector3.xAxis))
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

function DigSite.remove(player)
	lastDig[player], luck[player], lastNag[player], bites[player] = nil, nil, nil, nil
end

-- api: rootOf, notice, dig, dug, home
function DigSite.start(api)
	reset()
	api.dig.OnServerEvent:Connect(function(player, dir) dig(player, dir, api) end)
	api.home.OnServerEvent:Connect(function(player) sendHome(player, api) end)
	-- after a while the tunnels cave in and everything is fresh again
	task.spawn(function()
		local size = D.Max - D.Min
		local limit = size.X * size.Y * size.Z * D.ResetShare
		while true do
			task.wait(1)
			if resetAt and dugVolume > limit then resetAt = math.min(resetAt, os.clock() + D.ResetWarning) end
			local left = resetAt and resetAt - os.clock()
			if left and left <= D.ResetWarning and not warned then
				warned = true
				api.notice:FireAllClients(`The Dig Site caves in {D.ResetWarning} seconds from now!`)
			end
			if left and left <= 0 then
				for _, player in Players:GetPlayers() do sendHome(player, api) end
				reset()
				api.notice:FireAllClients("Fresh soil at the Dig Site! New gems and chambers")
			end
		end
	end)
end

return DigSite
