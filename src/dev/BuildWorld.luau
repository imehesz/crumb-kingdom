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
	T:FillBall(V(-58, -44, -70), 24, M.Air) -- Aphid Farm
	tunnel({ V(-34, -48, -118), V(-46, -48, -98), V(-58, -48, -78) }, 8)
	T:FillBlock(C(-58, -64, -70), V(60, 16, 60), M.Ground)
	T:FillCylinder(C(-58, -57, -70), 2, 19, M.LeafyGrass)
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
		for _, c in { V(0, 0, -165), V(-150, 0, -130), V(150, 0, -130), V(24, 0, 98), V(168, 0, 168) } do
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

	-- the leaf is a 3D body like the characters; an unseen disc underneath is what you stand on
	local pad = pole(colony, 1, 18, C(0, -53.9, -112), RGB(110, 200, 80))
	pad.Name = "PantryPad"
	light(part(colony, V(1, 1, 1), C(0, -42, -112), RGB(0, 0, 0), nil, { Name = "PantryLight", Transparency = 1, CanCollide = false, CanQuery = false }), RGB(210, 255, 190), 26, 1)
	local bodies = game:GetService("ReplicatedStorage"):FindFirstChild("Characters")
	local leafTemplate = bodies and bodies:FindFirstChild("Leaf")
	if leafTemplate then
		local leaf = leafTemplate:Clone()
		leaf.Size = leafTemplate.Size * (21 / leafTemplate.Size.X) * V(1, 0.65, 1)
		leaf.Anchored, leaf.CanCollide, leaf.CanTouch, leaf.CanQuery = true, false, false, false
		leaf.CFrame = C(0, -54 + leaf.Size.Y / 2, -112) * A(0, math.rad(100), 0) -- tip clear of the tunnel wall
		leaf.Parent = colony
		pad.Transparency = 1
	end
	sign(pad, "Pantry", 9, RGB(180, 255, 140))

	-- the Queen
	pole(colony, 3, 34, C(0, -53, -158), RGB(120, 84, 58), M.Slate) -- her throne; she is placed with the characters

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
	-- 3D bodies live in ReplicatedStorage.Characters (in the place, not in git). home: spot on the floor, front = -Z
	local function character(model, giver, home, height)
		local template = bodies and bodies:FindFirstChild(giver)
		if not template then warn("No 3D body for", giver) return nil end
		local body = template:Clone()
		body.Name, body.Size = "Body", template.Size * (height / template.Size.Y)
		body.Anchored, body.CanCollide, body.CanTouch, body.CanQuery = true, false, false, false
		local turn = template:GetAttribute("Turn") or 0
		body.CFrame = home * C(0, height / 2, 0) * A(0, turn, 0)
		body:SetAttribute("Turn", turn)
		body:SetAttribute("Home", home)
		body:SetAttribute("FullSize", body.Size)
		body.Parent = model
		-- the body moves a little, so an unseen block does the blocking
		part(model, V(height * 0.8, height, height * 0.95), home * C(0, height / 2, 0), RGB(0, 0, 0), nil, { Name = "Solid", Transparency = 1, CanQuery = false })
		return body
	end
	local queen = talker("Queen", "The Queen", V(0, -50, -143), 18)
	character(queen, "Queen", CFrame.lookAt(V(0, -51.5, -157), V(0, -51.5, -100)), 22)
	sign(queen:FindFirstChild("Solid") or queen.Base, "The Queen", 13.5, RGB(255, 200, 60))
	local royalLamp = part(queen, V(1, 1, 1), CFrame.lookAt(V(0, -26, -128), V(0, -41, -157)), RGB(0, 0, 0), nil, { Name = "RoyalLight", Transparency = 1, CanCollide = false, CanQuery = false })
	local royal = Instance.new("SpotLight")
	royal.Face, royal.Angle, royal.Range, royal.Brightness, royal.Color = Enum.NormalId.Front, 50, 55, 4, RGB(255, 226, 180)
	royal.Parent = royalLamp
	local dot, dotBase = talker("Dot", "Dot the Ladybug", V(24, 5, 98), 14)
	character(dot, "Dot", CFrame.lookAt(V(24, 2, 98), V(0, 2, 84)), 8.5)
	sign(dotBase, "Dot", 7.5, RGB(255, 170, 160))
	local digby, digbyBase = talker("Digby", "Digby the Beetle", V(99, -51, -139), 13)
	local digbyBody = character(digby, "Digby", CFrame.lookAt(V(99, -54, -139), V(90, -54, -124)), 7.5)
	if digbyBody then
		local size = digbyBody:GetAttribute("FullSize")
		local offset = C(0, size.X * 0.245, -size.X * 0.345) -- the lamp on his helmet
		local lamp = blob(digby, V(1.1, 1.1, 0.3), digbyBody:GetAttribute("Home") * C(0, size.Y / 2, 0) * offset, RGB(255, 246, 205), M.Neon, { Name = "Lamp", CanCollide = false, CanQuery = false })
		lamp:SetAttribute("Offset", offset)
		light(lamp, RGB(255, 240, 190), 18, 1)
		local beam = Instance.new("SpotLight")
		beam.Face, beam.Angle, beam.Range, beam.Brightness, beam.Color = Enum.NormalId.Front, 60, 32, 1.2, RGB(255, 240, 190)
		beam.Parent = lamp
		lamp.Parent = digbyBody
	end
	sign(digbyBase, "Digby", 7, RGB(150, 205, 255))

	---------------------------------------------------------------- the aphid tree
	-- The mesh has no collision; hidden ramps follow its spiral stairs, measured from the model in tree heights.
	local tree = Instance.new("Model")
	tree.Name = "AphidTree"
	tree.Parent = world
	local H = 110
	local treeAt = C(150, 1.2, -130) * A(0, math.rad(-139), 0)
	local treeTemplate = bodies and bodies:FindFirstChild("Tree")
	if treeTemplate then
		local body = treeTemplate:Clone()
		body.Name, body.Size = "Body", treeTemplate.Size * (H / treeTemplate.Size.Y)
		body.Anchored, body.CanCollide, body.CanTouch, body.CanQuery = true, false, false, false
		body.CastShadow = false -- its own shade made it almost black
		body.CFrame = treeAt * C(0, H / 2, 0) * A(0, math.pi, 0) -- the importer turned it round
		body.Parent = tree
	end
	local hidden = { Transparency = 1, Name = "Solid" }
	-- { angle walked round the trunk, height, inner radius, outer radius }
	local STAIRS = {
		{ -12, 0.01, 0.13, 0.2 }, { 15, 0.05, 0.13, 0.2 }, { 45, 0.085, 0.125, 0.195 }, { 60, 0.105, 0.12, 0.195 }, { 90, 0.13, 0.115, 0.19 }, { 120, 0.155, 0.11, 0.185 },
		{ 150, 0.18, 0.1, 0.175 }, { 180, 0.208, 0.095, 0.175 }, { 210, 0.232, 0.09, 0.17 }, { 240, 0.258, 0.09, 0.165 },
		{ 270, 0.28, 0.09, 0.165 }, { 300, 0.302, 0.09, 0.17 }, { 330, 0.322, 0.09, 0.19 }, { 360, 0.342, 0.095, 0.185 },
		{ 390, 0.363, 0.1, 0.185 }, { 420, 0.39, 0.1, 0.175 }, { 450, 0.415, 0.085, 0.17 }, { 480, 0.445, 0.08, 0.17 },
		{ 510, 0.47, 0.08, 0.17 }, { 540, 0.492, 0.08, 0.155 }, { 570, 0.508, 0.07, 0.155 }, { 600, 0.525, 0.07, 0.155 },
		{ 630, 0.548, 0.08, 0.15 }, { 660, 0.565, 0.075, 0.155 }, { 690, 0.582, 0.07, 0.18 }, { 720, 0.602, 0.07, 0.16 },
		{ 750, 0.62, 0.06, 0.15 }, { 780, 0.642, 0.05, 0.125 }, { 810, 0.66, 0.06, 0.115 }, { 840, 0.68, 0.06, 0.16 },
		{ 870, 0.685, 0.06, 0.12 }, { 900, 0.7, 0.05, 0.15 }, { 930, 0.712, 0.05, 0.15 }, { 960, 0.722, 0.06, 0.15 },
	}
	local function onStairs(i)
		local k = STAIRS[i]
		local a, mid = math.rad(-k[1]), (k[3] + k[4]) / 2
		return V(math.cos(a) * mid * H, k[2] * H, math.sin(a) * mid * H), (k[4] - k[3]) * H, a
	end
	for i = 1, #STAIRS - 1 do
		local p, w1, a1 = onStairs(i)
		local q, w2, a2 = onStairs(i + 1)
		local out = V(math.cos((a1 + a2) / 2), 0, math.sin((a1 + a2) / 2))
		local along = (q - p).Unit
		local up = out:Cross(along)
		if up.Y < 0 then up = -up end
		part(tree, V(math.max(w1, w2) + 0.5, 1.4, (q - p).Magnitude + 4.5), treeAt * CFrame.lookAlong((p + q) / 2 - up * 0.7, along, up), RGB(255, 80, 200), nil, hidden)
	end
	for _, k in { { 0, 0.13, 0.2 }, { 0.12, 0.3, 0.17 }, { 0.29, 0.5, 0.14 }, { 0.49, 0.8, 0.095 } } do -- trunk: from, to, width
		pole(tree, (k[2] - k[1]) * H, k[3] * H, treeAt * C(0, (k[1] + k[2]) / 2 * H, 0), RGB(80, 160, 255), nil, hidden)
	end
	local CLUMPS = { { 0.184, 0.43, 0.258, 0.105 }, { 0.15, 0.681, 0.229, 0.1 }, { -0.03, 0.775, -0.259, 0.09 }, { 0.026, 0.45, -0.281, 0.09 }, { -0.169, 0.579, -0.189, 0.085 }, { -0.045, 0.842, 0.243, 0.075 } }
	for _, k in CLUMPS do -- leaves you can stand on: x, top, z, radius
		pole(tree, 3, k[4] * 1.7 * H, treeAt * C(k[1] * H, k[2] * H - 2.6, k[3] * H), RGB(120, 255, 90), nil, hidden)
	end
	-- a bridge along the branch to the clump that is level with the stairs
	local from, to = V(0.012, 0.408, -0.135) * H, V(0.024, 0.44, -0.215) * H
	part(tree, V(7, 1, (to - from).Magnitude + 2), treeAt * CFrame.lookAt((from + to) / 2 - V(0, 0.5, 0), to - V(0, 0.5, 0)), RGB(255, 80, 200), nil, hidden)
	-- fireflies light the stairs from outside the path, so heads do not glow: angle walked, height of the stairs there
	for _, k in { { 75, 0.118 }, { 195, 0.22 }, { 270, 0.28 }, { 400, 0.372 }, { 530, 0.485 }, { 610, 0.532 }, { 720, 0.602 }, { 850, 0.682 }, { 950, 0.72 } } do
		local a = math.rad(-k[1])
		local fly = blob(tree, V(0.9, 0.9, 0.9), treeAt * C(math.cos(a) * 0.24 * H, k[2] * H + 12, math.sin(a) * 0.24 * H), RGB(255, 240, 150), M.Neon, { Name = "Firefly", CanCollide = false, CanQuery = false, CastShadow = false })
		light(fly, RGB(255, 226, 170), 32, 0.7)
		fly:SetAttribute("Home", fly.Position) -- Daylight.luau moves them and lights them after sunset
		fly.Transparency, fly:FindFirstChildOfClass("PointLight").Enabled = 1, false
	end
	-- where wild aphids sit: x, height, z in tree heights; the rare ones live high up
	local function step(walked, height, r) return V(math.cos(math.rad(-walked)) * r, height, math.sin(math.rad(-walked)) * r) end
	for _, k in {
		{ step(180, 0.208, 0.15), "Normal" }, { step(300, 0.302, 0.15), "Normal" }, { step(510, 0.47, 0.15), "Normal" },
		{ V(0.184, 0.42, 0.258), "Normal" }, { V(0.026, 0.44, -0.281), "Normal" },
		{ V(-0.169, 0.569, -0.189), "Rare" }, { step(945, 0.717, 0.125), "Rare" },
	} do
		local at = treeAt * (k[1] * H)
		local away = (at - treeAt.Position) * V(1, 0, 1)
		part(tree, V(1, 1, 1), CFrame.lookAlong(at, -away.Unit), RGB(0, 0, 0), nil, { Name = "Perch", Transparency = 1, CanCollide = false, CanQuery = false }):SetAttribute("Kind", k[2])
	end
	sign(part(tree, V(1, 1, 1), treeAt * C(0, 0.19 * H, 0), RGB(0, 0, 0), nil, { Transparency = 1, CanCollide = false, CanQuery = false }), "Aphid Tree", 0, RGB(190, 255, 150))

	---------------------------------------------------------------- the aphid farm
	local farm = Instance.new("Model")
	farm.Name = "AphidFarm"
	farm.Parent = world
	local middle = V(-58, -54, -70)
	sign(part(colony, V(1, 1, 1), C(-40, -43, -108), RGB(0, 0, 0), nil, { Transparency = 1, CanCollide = false, CanQuery = false }), "Aphid Farm", 0, RGB(190, 255, 150))
	for i = 1, 6 do -- stalls in a ring, the way in stays open
		local a = math.rad(-25 + 45 * (i - 1))
		local at = middle + V(math.cos(a) * 12, 0, math.sin(a) * 12)
		part(farm, V(1, 1, 1), CFrame.lookAt(at, middle), RGB(0, 0, 0), nil, { Name = "Stall" .. i, Transparency = 1, CanCollide = false, CanQuery = false })
	end
	for i = 0, 25 do -- twig fence along the wall
		local a = i / 26 * math.pi * 2
		local at = middle + V(math.cos(a) * 18, 0, math.sin(a) * 18)
		if (at - V(-46, -54, -98)).Magnitude > 17 then
			local face = CFrame.lookAt(at, middle)
			pole(farm, 5, 0.8, face * C(0, 2.2, 0), RGB(150, 104, 66), M.Wood)
			for _, y in { 1.8, 3.6 } do part(farm, V(4.6, 0.5, 0.5), face * C(0, y, 0), RGB(170, 120, 78), M.Wood) end
		end
	end
	for i, k in { { 15.5, 4, 6 }, { -10, 13.5, 5 } } do glowshroom(middle + V(k[1], -2, k[2]), k[3], GLOW[i % 2 + 1]) end
	light(part(farm, V(1, 1, 1), C(middle + V(0, 16, 0)), RGB(0, 0, 0), nil, { Name = "FarmLight", Transparency = 1, CanCollide = false, CanQuery = false }), RGB(225, 255, 190), 34, 0.45)
	local feast, fc = station("Feast", "Honeydew Feast", middle, RGB(255, 226, 120))
	feast.Base.Prompt.ActionText, feast.Base.Prompt.MaxActivationDistance = "Feed your ants (10 honeydew)", 9
	pole(feast, 1.2, 6, fc * C(0, -2, 0), RGB(150, 104, 66), M.Wood)
	light(blob(feast, V(5, 2.4, 5), fc * C(0, -1.4, 0), RGB(255, 190, 60), M.Neon), RGB(255, 200, 90), 14, 0.35)

	---------------------------------------------------------------- the spider's lair
	local lair = Instance.new("Model")
	lair.Name = "SpiderLair"
	lair.Parent = world
	local SILK, BARK = RGB(238, 242, 255), RGB(74, 56, 46)
	local ghost = { CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0.25 }
	local lairAt = CFrame.lookAt(V(168, 2, 168), V(168, 2, 168) + V(-1, 0, -1)) -- front towards the garden
	local function strand(a, b, thick)
		part(lair, V(thick, thick, (b - a).Magnitude + thick), CFrame.lookAt((a + b) / 2, b), SILK, nil, ghost)
	end
	local function web(plane, spokes, rings, sag) -- plane: middle of the web, lying in its X and Y
		local function p(i, r) local a = i / spokes * math.pi * 2 return (plane * C(math.cos(a) * r, math.sin(a) * r, 0)).Position end
		for i = 1, spokes do
			strand(p(i, 0), p(i, rings[#rings] + 3), 0.3)
			for _, r in rings do
				local mid = p(i + 0.5, r * sag) -- threads hang in towards the middle
				strand(p(i, r), mid, 0.2)
				strand(mid, p(i + 1, r), 0.2)
			end
		end
	end
	web(lairAt * C(0, 0.15, 0) * A(math.pi / 2, 0, 0), 14, { 8, 16, 24, 31 }, 0.93)
	web(lairAt * C(0, 27, 38), 16, { 5, 10, 15, 20 }, 0.92)
	local function twig(foot, top, dia) -- a bent dead branch in two pieces
		local a, b = lairAt * foot, lairAt * top
		local mid = (a + b) / 2 + lairAt.RightVector * (foot.X > 0 and 3 or -3)
		for _, k in { { a - V(0, 3, 0), mid, dia }, { mid, b, dia * 0.7 } } do
			local d = k[2] - k[1]
			pole(lair, d.Magnitude + 1, k[3], CFrame.lookAt((k[1] + k[2]) / 2, k[2]) * A(math.pi / 2, 0, 0), BARK, M.Wood)
		end
	end
	twig(V(-25, 0, 39), V(-21, 58, 38), 4)
	twig(V(25, 0, 39), V(22, 54, 38), 4)
	twig(V(-22, 52, 38), V(23, 49, 38), 2.4)
	for _, k in { { -38, 4, 26 }, { 38, 2, 24 }, { -34, -20, 17 }, { 35, -18, 19 } } do twig(V(k[1], 0, k[2]), V(k[1] * 0.86, k[3], k[2] * 0.9), 2) end
	for i, k in { { -28, 14, 5 }, { 29, 12, 6 }, { 27, 21, 4 }, { -24, 24, 7 }, { -33, -8, 4 } } do -- somebody's dinner
		local c = lairAt * C(k[1], k[3] * 0.62, k[2]) * A(0, i * 1.3, 0.25)
		blob(lair, V(k[3], k[3] * 1.5, k[3]), c, RGB(232, 236, 246), M.Fabric)
		for y = -1, 1 do blob(lair, V(k[3] * 1.04, 0.35, k[3] * 1.04), c * C(0, y * k[3] * 0.3, 0) * A(0.25 * y, 0, 0.3), SILK, nil, { CanCollide = false }) end
	end
	local lairSign = part(lair, V(1, 1, 1), lairAt * C(0, 34, 0), RGB(0, 0, 0), nil, { Transparency = 1, CanCollide = false, CanQuery = false })
	sign(lairSign, "The Spider's Corner", 0, RGB(255, 120, 120))
	light(lairSign, RGB(200, 185, 255), 60, 1.3)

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
	require(game:GetService("ServerStorage").Dev.BuildBoards:Clone())(world)
	return #world:GetDescendants()
end
