-- Run in EDIT mode only. Rebuilds terrain and workspace.World from scratch.
return function()
	local T = workspace.Terrain
	local M = Enum.Material
	local rng = Random.new(42)
	local V, C, RGB, A = Vector3.new, CFrame.new, Color3.fromRGB, CFrame.Angles

	local old = workspace:FindFirstChild("World")
	if old then old:Destroy() end
	local world = Instance.new("Folder")
	world.Name = "World"
	local function folder(name)
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = world
		return f
	end
	local garden, colony, stations = folder("Garden"), folder("Colony"), folder("Stations")

	local spot, spots = nil, {} -- where the plant being built stands, so later areas can clear it whole
	local function part(parent, size, cf, color, mat, props)
		local p = Instance.new("Part")
		if spot then spots[p] = spot end
		p.Anchored = true
		p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat or M.SmoothPlastic
		for k, v in props or {} do p[k] = v end
		p.Parent = parent
		return p
	end
	local function blob(parent, size, cf, color, mat, props) -- stretched sphere
		local p = part(parent, size, cf, color, mat, props)
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
		return p
	end
	local function pole(parent, height, dia, cf, color, mat, props) -- upright cylinder
		local p = part(parent, V(height, dia, dia), cf * A(0, 0, math.pi / 2), color, mat, props)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	local function sign(adornee, text, offset, color)
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromScale(16, 3)
		bb.MaxDistance, bb.LightInfluence = 170, 0
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency, t.TextScaled = UDim2.fromScale(1, 1), 1, true
		t.FontFace, t.Text, t.TextColor3 = Font.fromEnum(Enum.Font.FredokaOne), text, color or RGB(255, 243, 219)
		local s = Instance.new("UIStroke")
		s.Color, s.Thickness = RGB(43, 24, 16), 2
		s.Parent = t
		t.Parent = bb
		-- own upright anchor: billboard offsets follow a rotated part's axes
		bb.Parent = part(adornee.Parent, V(1, 1, 1), C(adornee.Position + V(0, offset, 0)), RGB(0, 0, 0), nil,
			{ Name = "SignAnchor", Transparency = 1, CanCollide = false, CanQuery = false })
	end
	local function light(p, color, range, brightness)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness = color, range, brightness or 1.5
		l.Parent = p
	end

	---------------------------------------------------------------- terrain
	T:Clear()
	T:FillBlock(C(0, -62, 0), V(520, 116, 520), M.Ground)
	T:FillBlock(C(0, -2, 0), V(520, 4, 520), M.Grass)
	task.wait()
	T:FillBall(V(0, -8, 0), 46, M.Ground)
	T:FillCylinder(C(0, -2, 92), 4, 14, M.Ground)
	for _, f in {
		{ V(0, -2, 135), M.Sand }, { V(-140, -2, 60), M.LeafyGrass }, { V(140, -2, 60), M.Limestone },
		{ V(0, -2, -165), M.Grass }, { V(-150, -2, -130), M.Sand },
	} do
		T:FillCylinder(C(f[1]), 4, 38, f[2])
	end
	local function tunnel(points, radius)
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local n = math.ceil((b - a).Magnitude / 3)
			for s = 0, n do T:FillBall(a:Lerp(b, s / n), radius, M.Air) end
		end
	end
	tunnel({ V(0, 8, 56), V(0, 6, 44), V(0, -2, 20), V(0, -47, -95) }, 8)
	task.wait()
	for _, b in {
		{ V(0, -40, -125), 30 }, { V(26, -42, -125), 24 }, { V(-26, -42, -125), 24 }, { V(0, -42, -150), 26 },
		{ V(-95, -44, -125), 22 }, { V(95, -44, -125), 22 },
	} do
		T:FillBall(b[1], b[2], M.Air)
	end
	tunnel({ V(-40, -48, -125), V(-95, -48, -125) }, 8)
	tunnel({ V(40, -48, -125), V(95, -48, -125) }, 8)
	T:FillBlock(C(0, -64, -132), V(260, 16, 110), M.Ground) -- flat colony floor at y = -56
	T.Decoration = false
	task.wait()

	---------------------------------------------------------------- garden
	local blocked = {
		{ 0, 0, 52 }, { 0, 100, 34 }, { 0, 135, 44 }, { -140, 60, 44 }, { 140, 60, 44 }, { 0, 200, 34 },
		{ -190, 30, 16 }, { 190, 30, 20 },
	}
	local function freeSpot(margin)
		for _ = 1, 40 do
			local x, z = rng:NextNumber(-240, 240), rng:NextNumber(-240, 240)
			local ok = true
			for _, b in blocked do
				if (V(x, 0, z) - V(b[1], 0, b[2])).Magnitude < b[3] + margin then ok = false break end
			end
			-- keep walking lanes from the anthill to the side fields
			if math.abs(x) < 140 and math.abs(z - (100 - math.abs(x) * 0.29)) < 9 + margin then ok = false end
			if ok then
				spot = V(x, 0, z)
				return x, z
			end
		end
	end
	for _ = 1, 230 do
		local x, z = freeSpot(2)
		if x then
			local h, w = rng:NextNumber(16, 34), rng:NextNumber(2.4, 4.2)
			local green = RGB(70, 150, 50):Lerp(RGB(150, 205, 80), rng:NextNumber())
			local base = C(x, -1, z) * A(0, rng:NextNumber(0, 6.28), 0) * A(rng:NextNumber(0.03, 0.16), 0, 0)
			part(garden, V(w, h, 0.7), base * C(0, h / 2, 0), green)
			local top = base * C(0, h, 0) * A(rng:NextNumber(0.25, 0.6), 0, 0)
			local tip = Instance.new("WedgePart")
			tip.Anchored, tip.CanCollide, tip.Material = true, false, M.SmoothPlastic
			tip.Size, tip.Color = V(0.7, h * 0.7, w), green:Lerp(RGB(200, 230, 110), 0.25)
			tip.CFrame = top * C(0, h * 0.35, 0) * A(0, math.pi / 2, 0)
			tip.Parent = garden
			spots[tip] = spot
		end
	end
	task.wait()
	for i = 1, 14 do
		local x, z = freeSpot(6)
		if x then
			local h = rng:NextNumber(28, 48)
			local petal = ({ RGB(255, 255, 255), RGB(255, 170, 200), RGB(190, 160, 255), RGB(255, 215, 90) })[i % 4 + 1]
			pole(garden, h, 1.8, C(x, h / 2 - 1, z), RGB(84, 150, 60))
			local head = C(x, h, z) * A(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4))
			for k = 1, 9 do
				blob(garden, V(4, 1, 9), head * A(0, k * math.pi * 2 / 9, 0) * C(0, 0, 6.5), petal, nil, { CanCollide = false })
			end
			blob(garden, V(7, 3.5, 7), head * C(0, 0.6, 0), RGB(245, 180, 40))
		end
	end
	for _ = 1, 12 do
		local x, z = freeSpot(6)
		if x then
			local h = rng:NextNumber(7, 15)
			pole(garden, h, h * 0.28, C(x, h / 2 - 1, z), RGB(240, 228, 205))
			blob(garden, V(h, h * 0.55, h), C(x, h - 0.5, z), RGB(214, 62, 48))
			for k = 1, 5 do
				local a = k * 1.26
				blob(garden, V(1.6, 1, 1.6), C(x + math.cos(a) * h * 0.3, h + h * 0.17, z + math.sin(a) * h * 0.3), RGB(255, 246, 230), nil, { CanCollide = false })
			end
		end
	end
	for _ = 1, 34 do
		local x, z = freeSpot(3)
		if x then
			local s = rng:NextNumber(4, 12)
			blob(garden, V(s, s * 0.6, s * 0.8), C(x, s * 0.12, z) * A(0, rng:NextNumber(0, 6.28), 0), RGB(140, 140, 146):Lerp(RGB(185, 175, 160), rng:NextNumber()), M.Slate)
		end
	end
	spot = nil
	for p, s in spots do
		for _, c in { V(0, 0, -165), V(-150, 0, -130), V(24, 0, 98) } do
			if p.Parent and (s - c).Magnitude < (c.X == 24 and 12 or 54) then p:Destroy() end
		end
	end
	-- landmarks: cookie, berries, sugar cubes
	local cookie = C(0, 17, 200) * A(math.rad(68), 0, 0)
	pole(garden, 6, 46, cookie, RGB(205, 145, 78))
	for _ = 1, 16 do
		local a, r = rng:NextNumber(0, 6.28), 20 * math.sqrt(rng:NextNumber())
		blob(garden, V(5, 3, 5), cookie * C(math.cos(a) * r, -3, math.sin(a) * r), RGB(84, 46, 30))
	end
	for i, p in { V(-192, 9, 30), V(-184, 7, 48), V(-196, 6, 52) } do
		blob(garden, V(1, 1, 1) * p.Y * 2.1, C(p), i == 2 and RGB(150, 40, 130) or RGB(214, 40, 70))
		pole(garden, 4, 0.8, C(p + V(0, p.Y + 1.5, 0)), RGB(70, 130, 50))
	end
	for _, c in { { 190, 6, 28, 0.2 }, { 203, 6, 36, 0.7 }, { 192, 6, 44, -0.3 }, { 195, 18, 35, 0.4 } } do
		part(garden, V(12, 12, 12), C(c[1], c[2], c[3]) * A(0, c[4], 0), RGB(250, 250, 255), M.Sand)
	end
	-- picnic: checkered blanket, apple, cheese
	for i = -4, 3 do
		for j = -4, 3 do
			part(garden, V(10, 0.4, 10), C(i * 10 + 5, 2, -165 + j * 10 + 5), (i + j) % 2 == 0 and RGB(214, 60, 56) or RGB(250, 244, 232), M.Fabric)
		end
	end
	blob(garden, V(34, 31, 34), C(-34, 14, -222), RGB(206, 44, 48))
	pole(garden, 9, 1.8, C(-34, 32, -222) * A(0, 0, 0.2), RGB(104, 72, 44), M.Wood)
	blob(garden, V(10, 1.4, 5), C(-28, 35, -222) * A(0, 0.4, 0.4), RGB(96, 178, 70))
	local cheese = Instance.new("WedgePart")
	cheese.Anchored, cheese.Material, cheese.Color = true, M.SmoothPlastic, RGB(255, 205, 70)
	cheese.Size, cheese.CFrame = V(18, 20, 38), C(28, 11, -222) * A(0, math.pi / 2, 0)
	cheese.Parent = garden
	-- honey: a jar on its side, still dripping
	pole(garden, 0.5, 70, C(-150, 2, -130), RGB(255, 180, 50), M.Glass, { Transparency = 0.15 })
	local jar = C(-206, 17, -130)
	part(garden, V(40, 32, 32), jar, RGB(225, 240, 250), M.Glass, { Shape = Enum.PartType.Cylinder, Transparency = 0.6 })
	part(garden, V(37, 28, 28), jar * C(-0.5, 0, 0), RGB(255, 170, 40), M.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
	part(garden, V(4, 28, 28), jar * C(21, 0, 0), RGB(255, 190, 70), M.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
	blob(garden, V(30, 8, 22), C(-180, 3, -130), RGB(255, 180, 50))
	-- fence keeps players in
	for i = -16, 15 do
		for side = 0, 3 do
			local h = 74 + rng:NextNumber(-2, 2)
			local cf = A(0, side * math.pi / 2, 0) * C(i * 16 + 8, h / 2 - 2, -254)
			part(garden, V(15.4, h, 3), cf, RGB(176, 124, 78):Lerp(RGB(150, 100, 62), rng:NextNumber()), M.WoodPlanks)
		end
	end
	for side = 0, 3 do
		part(garden, V(520, 300, 2), A(0, side * math.pi / 2, 0) * C(0, 140, -251), RGB(0, 0, 0), nil, { Transparency = 1, CanQuery = false })
	end
	local fieldNames = { ["Crumb Patch"] = V(0, 0, 135), ["Berry Bramble"] = V(-140, 0, 60), ["Sugar Spill"] = V(140, 0, 60),
		["Picnic Blanket"] = V(0, 0, -165), ["Honey Puddle"] = V(-150, 0, -130) }
	for name, p in fieldNames do
		sign(part(garden, V(1, 1, 1), C(p + V(0, 26, 0)), RGB(0, 0, 0), nil, { Transparency = 1, CanCollide = false, CanQuery = false }), name, 0)
	end
	sign(part(garden, V(1, 1, 1), C(0, 22, 50), RGB(0, 0, 0), nil, { Transparency = 1, CanCollide = false, CanQuery = false }), "Your Colony", 0, RGB(255, 200, 90))
	task.wait()

	---------------------------------------------------------------- colony
	local GLOW = { RGB(90, 230, 210), RGB(255, 170, 80), RGB(190, 130, 255) }
	local function glowshroom(pos, h, color)
		pole(colony, h, h * 0.22, C(pos + V(0, h / 2 - 0.5, 0)), RGB(235, 225, 210), nil, { CanCollide = false })
		light(blob(colony, V(h * 0.9, h * 0.5, h * 0.9), C(pos + V(0, h, 0)), color, M.SmoothPlastic, { CanCollide = false }), color:Lerp(RGB(255, 205, 150), 0.55), 30, 0.8)
	end
	for i = 0, 5 do -- down the tunnel, alternating sides
		local c = V(0, -2, 20):Lerp(V(0, -47, -95), (i + 0.3) / 6)
		glowshroom(c + V(i % 2 == 0 and 5.5 or -5.5, -6.5, 0), 3, GLOW[i % 2 + 1])
	end
	for i, p in { V(-30, -56, -108), V(30, -56, -108), V(-34, -56, -142), V(34, -56, -142), V(-14, -56, -166), V(14, -56, -166), V(-95, -56, -138), V(-104, -56, -114), V(106, -56, -137), V(106, -56, -113) } do
		glowshroom(p, rng:NextNumber(5, 8), GLOW[i % 3 + 1])
	end
	for _ = 1, 16 do -- roots hanging from the ceiling
		local x, z = rng:NextNumber(-26, 26), rng:NextNumber(-148, -108)
		pole(colony, 14, rng:NextNumber(0.6, 1.6), C(x, -20, z) * A(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3)), RGB(120, 84, 58), M.Wood, { CanCollide = false })
	end

	local pad = pole(colony, 1, 18, C(0, -53.9, -112), RGB(110, 200, 80))
	pad.Name = "PantryPad"
	light(pad, RGB(150, 255, 120), 18, 1)
	sign(pad, "Pantry", 9, RGB(180, 255, 140))

	-- the Queen
	local queen = Instance.new("Model")
	queen.Name = "Queen"
	queen.Parent = colony
	local q, shell = C(0, -49, -156) * A(0, math.pi, 0), RGB(128, 48, 36)
	pole(colony, 3, 34, C(0, -53, -158), RGB(120, 84, 58), M.Slate)
	blob(queen, V(13, 12, 20), q * C(0, 5, 13), RGB(190, 96, 50))
	blob(queen, V(8, 8, 9), q * C(0, 6, 0), shell)
	blob(queen, V(9, 8, 8), q * C(0, 9, -7), shell)
	for _, s in { -1, 1 } do
		blob(queen, V(2.4, 3, 1.6), q * C(s * 2.6, 10, -10), RGB(20, 14, 16))
		blob(queen, V(0.8, 0.8, 0.6), q * C(s * 2.3, 10.8, -10.8), RGB(255, 255, 255))
		part(queen, V(0.5, 6, 0.5), q * C(s * 2.5, 15, -8) * A(-0.4, 0, -s * 0.4), shell)
		part(queen, V(0.8, 0.9, 3), q * C(s * 1.4, 6.5, -11) * A(0, s * 0.4, 0), RGB(70, 28, 22))
		for k = -1, 1 do
			part(queen, V(9, 0.9, 0.9), q * C(s * 6.5, 3.5, k * 3) * A(0, k * s * 0.35, -s * 0.6), shell)
		end
	end
	local gold = RGB(255, 200, 60)
	pole(queen, 1.5, 5, q * C(0, 13.2, -6.5), gold, M.Metal)
	for k = 1, 5 do
		local a = k * math.pi * 2 / 5
		part(queen, V(1, 2, 1), q * C(math.cos(a) * 2, 14.6, -6.5 + math.sin(a) * 2), gold, M.Metal)
	end
	sign(queen:FindFirstChildOfClass("Part"), "The Queen", 15, gold)

	local function station(key, title, pos, color)
		local m = Instance.new("Model")
		m.Name = key
		m.Parent = stations
		local base = pole(m, 3, 8, C(pos + V(0, 1.5, 0)), RGB(120, 84, 58), M.Slate)
		base.Name = "Base"
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ObjectText, prompt.ActionText = "Prompt", title, "Upgrade"
		prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 0.3, 12, false
		prompt.Parent = base
		sign(base, title, 9, color)
		return m, C(pos + V(0, 5.5, 0))
	end
	local belly, bc = station("Belly", "Bigger Belly", V(-22, -54, -122), RGB(255, 190, 80))
	light(blob(belly, V(5, 5, 6), bc, RGB(255, 176, 40), M.Neon), RGB(255, 176, 40), 20)
	local jaws, jc = station("Jaws", "Sharper Jaws", V(22, -54, -122), RGB(140, 220, 255))
	for _, s in { -1, 1 } do
		light(part(jaws, V(1, 5, 1.4), jc * C(s * 1.4, 0, 0) * A(0, 0, s * 0.35), RGB(120, 210, 255), M.Neon), RGB(120, 210, 255), 14, 1)
	end

	sign(part(colony, V(1, 1, 1), C(-40, -43, -125), RGB(0, 0, 0), nil, { Transparency = 1, CanCollide = false }), "Nursery", 0, RGB(255, 225, 200))
	local nest = Instance.new("Model")
	nest.Name = "Nest"
	nest.Parent = stations
	local nestBase = pole(nest, 2, 13, C(-95, -53.6, -125), RGB(150, 110, 70), M.Fabric)
	nestBase.Name = "Base"
	light(nestBase, RGB(255, 210, 160), 26, 0.45)
	local nestPrompt = Instance.new("ProximityPrompt")
	nestPrompt.Name, nestPrompt.ObjectText, nestPrompt.ActionText = "Prompt", "Ant egg", "Hatch"
	nestPrompt.HoldDuration, nestPrompt.MaxActivationDistance, nestPrompt.RequiresLineOfSight = 0.4, 14, false
	nestPrompt.Parent = nestBase
	for k = 0, 6 do
		local a, r = k * math.pi / 3, k == 6 and 0 or 3.7
		blob(nest, V(3, 4.2, 3), C(-95 + math.cos(a) * r, -51 + (k == 6 and 0.6 or 0), -125 + math.sin(a) * r) * A(math.sin(a) * 0.3, 0, -math.cos(a) * 0.3), RGB(255, 244, 222):Lerp(RGB(255, 214, 190), rng:NextNumber()))
	end
	-- board on the far wall, facing the door
	local board = part(nest, V(15, 12, 1), CFrame.lookAt(V(-111, -42, -125), V(-80, -42, -125)), RGB(70, 46, 34), M.Wood)
	board.Name = "OddsBoard"
	sign(part(colony, V(1, 1, 1), C(40, -43, -125), RGB(0, 0, 0), nil, { Transparency = 1, CanCollide = false }), "Dig Site", 0, RGB(130, 225, 255))
	sign(part(colony, V(1, 1, 1), C(110, -44, -125), RGB(0, 0, 0), nil, { Transparency = 1, CanCollide = false }), "Dig here!", 0, RGB(130, 225, 255))
	local claws, cc = station("Claws", "Stronger Claws", V(86, -54, -112), RGB(130, 225, 255))
	for k = -1, 1 do
		light(part(claws, V(0.9, 4.5, 0.9), cc * C(k * 1.5, 0, 0) * A(0.35, 0, -k * 0.25), RGB(90, 220, 255), M.Neon), RGB(90, 220, 255), 12, 0.6)
	end
	local royal, rc = station("RoyalNest", "Royal Egg", V(86, -54, -138), RGB(255, 200, 60))
	blob(royal, V(4, 5.6, 4), rc * C(0, 0.4, 0), RGB(255, 214, 90), M.Glass)
	light(blob(royal, V(2.6, 3.8, 2.6), rc * C(0, 0.3, 0), RGB(255, 170, 40), M.Neon), RGB(255, 200, 90), 16, 1)
	local royalBoard = part(royal, V(10, 6, 0.6), CFrame.lookAt(V(97, -46.5, -143), V(95, -48, -125)), RGB(70, 46, 34), M.Wood)
	royalBoard.Name = "OddsBoard"

	---------------------------------------------------------------- characters
	local function talker(giver, name, pos, reach)
		local m = Instance.new("Model")
		m.Name = "Talk" .. giver
		m.Parent = stations
		local base = part(m, V(2, 2, 2), C(pos), RGB(0, 0, 0), nil, { Name = "Base", Transparency = 1, CanCollide = false, CanQuery = false })
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ObjectText, prompt.ActionText = "Prompt", name, "Talk"
		prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 0, reach, false
		prompt.Parent = base
		return m, base
	end
	talker("Queen", "The Queen", V(0, -50, -143), 18)
	local dot, dotBase = talker("Dot", "Dot the Ladybug", V(24, 5, 98), 14)
	local d = CFrame.lookAt(V(24, 2, 98), V(0, 2, 84))
	blob(dot, V(8, 6.4, 9), d * C(0, 3.2, 1), RGB(222, 48, 44))
	blob(dot, V(4.6, 4.4, 4), d * C(0, 3, -4), RGB(34, 26, 30))
	part(dot, V(0.25, 0.4, 7.5), d * C(0, 6.25, 1.2), RGB(34, 26, 30))
	for _, s in { -1, 1 } do
		blob(dot, V(1.7, 2, 0.9), d * C(s * 1.1, 3.6, -5.6), RGB(255, 255, 255))
		blob(dot, V(0.9, 1.2, 0.6), d * C(s * 1.0, 3.6, -6), RGB(20, 14, 16))
		part(dot, V(0.25, 2.6, 0.25), d * C(s * 0.9, 6, -4.6) * A(-0.35, 0, -s * 0.35), RGB(34, 26, 30))
		for _, k in { { 1.7, 5.6, -0.6 }, { 2.7, 4.7, 1.8 }, { 1.3, 5.7, 3 } } do
			blob(dot, V(1.7, 1, 1.7), d * C(s * k[1], k[2], k[3]) * A(0, 0, -s * k[1] * 0.3), RGB(34, 26, 30))
		end
		for k = -1, 1 do part(dot, V(2.4, 0.5, 0.5), d * C(s * 3.8, 0.9, 1 + k * 2.4) * A(0, 0, -s * 0.6), RGB(34, 26, 30)) end
	end
	sign(dotBase, "Dot", 5.5, RGB(255, 170, 160))
	local digby, digbyBase = talker("Digby", "Digby the Beetle", V(99, -51, -139), 13)
	local g = CFrame.lookAt(V(99, -54, -139), V(90, -54, -124))
	blob(digby, V(6.4, 5, 8), g * C(0, 2.7, 1), RGB(46, 84, 150))
	blob(digby, V(4.2, 3.8, 3.4), g * C(0, 2.6, -3.4), RGB(34, 54, 96))
	blob(digby, V(4.8, 2.6, 4.2), g * C(0, 4.3, -3.2), RGB(255, 196, 50))
	light(blob(digby, V(1.2, 1.2, 0.8), g * C(0, 4.6, -5.2), RGB(255, 250, 210), M.Neon), RGB(255, 240, 190), 16, 0.8)
	part(digby, V(0.8, 2.8, 0.8), g * C(0, 2.6, -5.6) * A(-0.7, 0, 0), RGB(30, 40, 66))
	for _, s in { -1, 1 } do
		blob(digby, V(1.3, 1.5, 0.8), g * C(s * 1.1, 2.9, -4.8), RGB(255, 255, 255))
		blob(digby, V(0.7, 0.9, 0.5), g * C(s * 1.0, 2.9, -5.15), RGB(20, 14, 16))
		for k = -1, 1 do part(digby, V(2.2, 0.5, 0.5), g * C(s * 3.1, 0.9, 1 + k * 2.2) * A(0, 0, -s * 0.6), RGB(30, 40, 66)) end
	end
	sign(digbyBase, "Digby", 5, RGB(150, 205, 255))

	---------------------------------------------------------------- spawn, light
	world.Parent = workspace
	local spawnPad = workspace:FindFirstChildOfClass("SpawnLocation") or Instance.new("SpawnLocation")
	spawnPad.Anchored, spawnPad.CanCollide, spawnPad.Transparency = true, false, 1
	spawnPad.Size, spawnPad.CFrame = V(10, 1, 10), C(0, 2.5, 82) * A(0, math.pi, 0)
	for _, d in spawnPad:GetChildren() do if d:IsA("Decal") then d:Destroy() end end
	spawnPad.Parent = workspace
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then baseplate:Destroy() end
	local L = game:GetService("Lighting")
	local dof = L:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then dof.Enabled = false end
	L.ClockTime, L.Brightness, L.OutdoorAmbient = 14.5, 3, RGB(130, 130, 120)
	game:GetService("StarterPlayer").CharacterWalkSpeed = 24
	return #world:GetDescendants()
end
