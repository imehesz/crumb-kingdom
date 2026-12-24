-- Run in EDIT mode only. Builds (or replaces) World.Boards: the two Top 50 boards beside the garden path.
-- src/server/Leaderboard.luau fills in the names.
return function(world)
	local old = world:FindFirstChild("Boards")
	if old then old:Destroy() end
	local V, RGB = Vector3.new, Color3.fromRGB
	local WOOD, DARK, CREAM = RGB(120, 80, 50), RGB(58, 36, 26), RGB(255, 243, 219)
	local MEDALS = { RGB(255, 205, 60), RGB(214, 222, 232), RGB(226, 150, 90) }
	local folder = Instance.new("Folder")
	folder.Name = "Boards"

	local function make(class, props, parent)
		local o = Instance.new(class)
		for k, v in props do o[k] = v end
		o.Parent = parent
		return o
	end
	local function part(model, name, size, cf, color, props)
		local p = make("Part", { Name = name, Anchored = true, Size = size, CFrame = cf, Color = color, Material = Enum.Material.Wood }, nil)
		for k, v in props or {} do p[k] = v end
		p.Parent = model
		return p
	end
	local function text(parent, name, x, width, words, color, align)
		return make("TextLabel", {
			Name = name, Position = UDim2.fromScale(x, 0.08), Size = UDim2.fromScale(width, 0.84), BackgroundTransparency = 1,
			FontFace = Font.fromEnum(Enum.Font.FredokaOne), TextScaled = true, Text = words, TextColor3 = color, TextXAlignment = align,
		}, parent)
	end

	for n = 1, 2 do
		local model = make("Model", { Name = "Board" .. n }, folder)
		-- side by side on the right of the path (Dot has the left), turned towards arriving players
		local cf = n == 1 and CFrame.lookAt(V(-27, 0, 106), V(0, 0, 70)) or CFrame.lookAt(V(-47, 0, 90.5), V(-5, 0, 58))
		part(model, "Back", V(20, 25, 1), cf * CFrame.new(0, 15.5, 0), DARK)
		for _, x in { -10.4, 10.4 } do
			part(model, "Post", V(29.5, 1.8, 1.8), cf * CFrame.new(x, 14, 0) * CFrame.Angles(0, 0, math.pi / 2), WOOD, { Shape = Enum.PartType.Cylinder })
		end
		part(model, "Beam", V(24, 1.6, 1.8), cf * CFrame.new(0, 28.2, 0), WOOD)
		local screen = make("SurfaceGui", {
			Name = "Screen", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
			PixelsPerStud = 40, LightInfluence = 0, MaxDistance = 150,
		}, model.Back)
		screen.Parent = model
		screen.Adornee = model.Back
		local first = (n - 1) * 25
		local title = make("Frame", { Name = "Title", Size = UDim2.fromScale(1, 0.1), BackgroundTransparency = 1 }, screen)
		text(title, "Words", 0.04, 0.92, "Top Food Collectors", RGB(255, 190, 60), Enum.TextXAlignment.Center).Size = UDim2.fromScale(0.92, 0.6)
		local small = text(title, "Places", 0.04, 0.92, `Places {first + 1} to {first + 25}`, CREAM, Enum.TextXAlignment.Center)
		small.Position, small.Size = UDim2.fromScale(0.04, 0.66), UDim2.fromScale(0.92, 0.3)
		local list = make("Frame", { Name = "List", Position = UDim2.fromScale(0, 0.105), Size = UDim2.fromScale(1, 0.885), BackgroundTransparency = 1 }, screen)
		for i = 1, 25 do
			local place = first + i
			local color = MEDALS[place] or CREAM
			local row = make("Frame", {
				Name = "Row" .. place, Position = UDim2.fromScale(0.03, (i - 1) / 25), Size = UDim2.fromScale(0.94, 1 / 25),
				BorderSizePixel = 0, BackgroundColor3 = RGB(255, 220, 170), BackgroundTransparency = i % 2 == 1 and 0.9 or 1,
			}, list)
			text(row, "Place", 0.01, 0.09, tostring(place), color, Enum.TextXAlignment.Right)
			text(row, "PlayerName", 0.13, 0.57, "-", color, Enum.TextXAlignment.Left)
			text(row, "Score", 0.71, 0.27, "", RGB(255, 190, 60), Enum.TextXAlignment.Right)
		end
	end
	folder.Parent = world
	return #folder:GetDescendants()
end
