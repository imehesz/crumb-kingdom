-- Hatch reveal and the squad panel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local AntModel = require(Shared:WaitForChild("AntModel"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local make, label, round = Hud.make, Hud.label, Hud.round

local player = Players.LocalPlayer
local AntUi = {}
local defs = {}
for _, def in Config.Ants do defs[def.Name] = def end

local function describe(def)
	local text = string.format("Gathers %d every %.1fs", def.Power, def.Interval)
	if def.BellyBonus then text ..= `, +{def.BellyBonus} belly` end
	if def.Fight >= 5 then text ..= ", strong fighter" end
	if def.Favorite then text ..= `, double in the {def.Favorite}` end
	return text
end

local function portrait(def, parent, size, position)
	local view = make("ViewportFrame", { Size = size, Position = position or UDim2.new(), AnchorPoint = position and Vector2.new(0.5, 0.5) or Vector2.zero, BackgroundTransparency = 1, Ambient = Color3.fromRGB(170, 160, 160), LightDirection = Vector3.new(-1, -1.5, 1) }, parent)
	local ant = AntModel.new(def)
	ant:place(CFrame.Angles(0, math.rad(-35), 0))
	ant.model.Parent = view
	local cam = make("Camera", { FieldOfView = 30 }, view)
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 2.6, -6.4) * def.Size, Vector3.new(0, 0.95, 0.2) * def.Size)
	view.CurrentCamera = cam
	return view, ant
end

---------------------------------------------------------------- hatch reveal
local revealId = 0
local card = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromOffset(320, 270), BackgroundColor3 = Hud.INK, BackgroundTransparency = 0.08, Visible = false }, Hud.gui)
round(card, 22)
local cardStroke = make("UIStroke", { Thickness = 4, Color = Hud.AMBER }, card)
local cardScale = make("UIScale", {}, card)

function AntUi.reveal(name, note)
	revealId += 1
	local id, def = revealId, defs[name]
	local color = Config.Rarity[def.Rarity]
	for _, c in card:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
	local full = Hud.mode == "phone" and 0.85 or 1
	cardStroke.Color, cardScale.Scale, card.Visible = Hud.AMBER, full, true

	local egg = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(104, 136), BackgroundColor3 = Hud.CREAM }, card)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, egg)
	local start = os.clock()
	while os.clock() - start < Config.HatchTime do
		local t = (os.clock() - start) / Config.HatchTime
		egg.Rotation = math.sin(os.clock() * 26) * (3 + 15 * t)
		RunService.RenderStepped:Wait()
		if id ~= revealId then return end
	end
	egg:Destroy()

	cardStroke.Color = color
	cardScale.Scale = full * 0.75
	TweenService:Create(cardScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = full }):Play()
	local _, ant = portrait(def, card, UDim2.fromOffset(180, 140), UDim2.new(0.5, 0, 0, 82))
	label({ Position = UDim2.fromOffset(0, 150), Size = UDim2.new(1, 0, 0, 34), Text = def.Name, TextSize = 32, TextColor3 = color }, card)
	label({ Position = UDim2.fromOffset(0, 184), Size = UDim2.new(1, 0, 0, 22), Text = def.Rarity, TextSize = 20 }, card)
	label({ Position = UDim2.fromOffset(12, 208), Size = UDim2.new(1, -24, 0, 50), Text = note or describe(def), TextSize = 17, TextWrapped = true }, card)
	start = os.clock()
	while os.clock() - start < 3 do
		ant:place(CFrame.Angles(0, (os.clock() - start) * 1.8 - 0.6, 0))
		RunService.RenderStepped:Wait()
		if id ~= revealId then return end
	end
	card.Visible = false
end

---------------------------------------------------------------- squad button + panel
local button = make("TextButton", { Position = UDim2.new(0, 14, 0.36, 0), Size = UDim2.fromOffset(116, 52), BackgroundColor3 = Hud.INK, BackgroundTransparency = 0.15, Text = "", FontFace = Hud.FONT, TextSize = 21, TextColor3 = Hud.CREAM }, Hud.gui)
round(button, 16)
Hud.layout(button, { Position = UDim2.fromOffset(8, 4), Size = UDim2.fromOffset(104, 44), TextSize = 17 }, { Position = UDim2.fromOffset(14, 10) })
local panel = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.86, 0, 0.72, 0), BackgroundColor3 = Hud.INK, BackgroundTransparency = 0.05, Visible = false, Active = true }, Hud.gui)
make("UISizeConstraint", { MaxSize = Vector2.new(560, 440) }, panel)
Hud.layout(panel, { Size = UDim2.new(0.86, 0, 0.96, 0), ZIndex = 5 }, { ZIndex = 5 })
round(panel, 20)
local title = label({ Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -90, 0, 40), TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left }, panel)
local close = make("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(48, 48), BackgroundColor3 = Color3.fromRGB(200, 74, 56), Text = "X", TextColor3 = Hud.CREAM, TextSize = 24, FontFace = Hud.FONT }, panel)
round(close, 14)
local list = make("ScrollingFrame", { Position = UDim2.fromOffset(14, 64), Size = UDim2.new(1, -28, 1, -78), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, panel)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local function refresh()
	local ants = player:WaitForChild("Ants"):GetChildren()
	button.Text = `Ants {#ants}/{Config.MaxAnts}`
	title.Text = `Your squad  {#ants}/{Config.MaxAnts}`
	if not panel.Visible then return end
	for _, c in list:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
	local tally = {}
	for _, c in ants do
		local t = c:GetAttribute("Type")
		tally[t] = (tally[t] or 0) + 1
	end
	if #ants == 0 then
		label({ Size = UDim2.new(1, 0, 0, 60), Text = "No ants yet. Hatch an egg in the Nursery!", TextWrapped = true, TextSize = 20 }, list)
	end
	for i, def in Config.Ants do
		if tally[def.Name] then
			local row = make("Frame", { LayoutOrder = -i, Size = UDim2.new(1, -12, 0, 76), BackgroundColor3 = Color3.fromRGB(72, 44, 32) }, list)
			round(row, 14)
			portrait(def, row, UDim2.fromOffset(92, 76))
			label({ Position = UDim2.fromOffset(98, 8), Size = UDim2.new(1, -106, 0, 28), Text = `{def.Name}  x{tally[def.Name]}`, TextSize = 22, TextColor3 = Config.Rarity[def.Rarity], TextXAlignment = Enum.TextXAlignment.Left }, row)
			label({ Position = UDim2.fromOffset(98, 36), Size = UDim2.new(1, -106, 0, 36), Text = describe(def), TextSize = 16, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, row)
		end
	end
end

function AntUi.isOpen() return panel.Visible end
function AntUi.toggle() panel.Visible = not panel.Visible refresh() end

-- Colors of an ant start loading when it is first drawn: draw one of each in a dot nobody sees,
-- so a new ant is never white at its big reveal
local function warmUp()
	local dots = make("Frame", { Name = "WarmUp", Size = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, ZIndex = -5 }, Hud.gui)
	for _, def in Config.Ants do portrait(def, dots, UDim2.fromOffset(4, 4)) end
	task.delay(40, dots.Destroy, dots)
end

function AntUi.start(hatched)
	task.spawn(warmUp)
	hatched.OnClientEvent:Connect(AntUi.reveal)
	button.Activated:Connect(AntUi.toggle)
	close.Activated:Connect(function() panel.Visible = false end)
	local folder = player:WaitForChild("Ants")
	folder.ChildAdded:Connect(function() task.defer(refresh) end)
	folder.ChildRemoved:Connect(function() task.defer(refresh) end)
	refresh()
end

return AntUi
