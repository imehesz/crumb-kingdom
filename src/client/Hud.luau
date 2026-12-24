-- Builds the screen UI in code and keeps it in sync with the player's attributes.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer

local INK, CREAM, AMBER = Color3.fromRGB(43, 24, 16), Color3.fromRGB(255, 243, 219), Color3.fromRGB(255, 176, 40)
local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local Hud = { INK = INK, CREAM = CREAM, AMBER = AMBER, FONT = FONT }

local gui = Instance.new("ScreenGui")
gui.Name = "AntHud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	o.Parent = parent
	return o
end
local function round(o, r) make("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function label(props, parent)
	local base = { BackgroundTransparency = 1, FontFace = FONT, TextColor3 = CREAM, TextSize = 22 }
	for k, v in props do base[k] = v end
	return make("TextLabel", base, parent)
end

Hud.gui, Hud.make, Hud.label, Hud.round = gui, make, label, round

local pill = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, -166, 0, 10), Size = UDim2.fromOffset(190, 46), BackgroundColor3 = INK, BackgroundTransparency = 0.15 }, gui)
round(pill, 23)
local foodText = label({ Size = UDim2.fromScale(1, 1), TextSize = 26, TextColor3 = AMBER }, pill)
local foodScale = make("UIScale", {}, pill)

local gemPill = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 20, 0, 10), Size = UDim2.fromOffset(170, 46), BackgroundColor3 = INK, BackgroundTransparency = 0.15 }, gui)
round(gemPill, 23)
local gemText = label({ Size = UDim2.fromScale(1, 1), TextSize = 26, TextColor3 = Color3.fromRGB(130, 225, 255) }, gemPill)
local gemScale = make("UIScale", {}, gemPill)

local honeyPill = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 194, 0, 10), Size = UDim2.fromOffset(166, 46), BackgroundColor3 = INK, BackgroundTransparency = 0.15 }, gui)
round(honeyPill, 23)
local honeyText = label({ Size = UDim2.fromScale(1, 1), TextSize = 22, TextColor3 = Color3.fromRGB(255, 226, 120) }, honeyPill)
local honeyScale = make("UIScale", {}, honeyPill)

-- Dig Site: depth, antennae hint, way home
local digInfo = label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.new(0.9, 0, 0, 26), TextSize = 20, TextColor3 = Color3.fromRGB(130, 225, 255), Visible = false }, gui)
make("UIStroke", { Color = INK, Thickness = 2 }, digInfo)
Hud.HomeButton = make("TextButton", { Name = "HomeButton", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 68), Size = UDim2.fromOffset(136, 52), BackgroundColor3 = Color3.fromRGB(90, 200, 235), Text = "Climb out", TextColor3 = INK, TextSize = 20, FontFace = FONT, Visible = false }, gui)
round(Hud.HomeButton, 14)

Hud.DropButton = make("TextButton", { Name = "DropButton", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 130), Size = UDim2.fromOffset(136, 52), BackgroundColor3 = Color3.fromRGB(150, 230, 180), Text = "Let it go", TextColor3 = INK, TextSize = 20, FontFace = FONT, Visible = false }, gui)
round(Hud.DropButton, 14)

local goal = label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.new(0.9, 0, 0, 26), TextSize = 20 }, gui)
make("UIStroke", { Color = INK, Thickness = 2 }, goal)

local bar = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.new(0.34, 0, 0, 34), BackgroundColor3 = INK, BackgroundTransparency = 0.15 }, gui)
make("UISizeConstraint", { MinSize = Vector2.new(210, 34), MaxSize = Vector2.new(420, 34) }, bar)
round(bar, 17)
local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = AMBER }, bar)
round(fill, 17)
local barText = label({ Size = UDim2.fromScale(1, 1), TextSize = 20 }, bar)
make("UIStroke", { Color = INK, Thickness = 2 }, barText)

local feastText = label({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -68), Size = UDim2.new(0.5, 0, 0, 26), TextSize = 20, TextColor3 = Color3.fromRGB(255, 226, 120), Visible = false }, gui)
make("UIStroke", { Color = INK, Thickness = 2 }, feastText)
function Hud.feast(seconds)
	feastText.Visible = seconds > 0
	if seconds > 0 then feastText.Text = `Honeydew feast! Ants work twice as fast  {math.ceil(seconds)}s` end
end

local notice = label({ AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 10, Position = UDim2.fromScale(0.5, 0.245), Size = UDim2.new(0.9, 0, 0, 40), TextSize = 30, TextTransparency = 1 }, gui)
local noticeStroke = make("UIStroke", { Color = INK, Thickness = 3, Transparency = 1 }, notice)

Hud.BiteButton = make("TextButton", { Name = "BiteButton", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -150, 1, -40), Size = UDim2.fromOffset(92, 92), BackgroundColor3 = AMBER, Text = "BITE", TextColor3 = INK, TextSize = 24, FontFace = FONT, Visible = false }, gui)
round(Hud.BiteButton, 46)

function Hud.digInfo(text)
	digInfo.Visible = text ~= nil
	if text and digInfo.Text ~= text then digInfo.Text = text end
end
function Hud.goal(text) if goal.Text ~= text then goal.Text = text end end

local noticeId = 0
function Hud.notice(text)
	noticeId += 1
	local id = noticeId
	notice.Text, notice.TextTransparency, noticeStroke.Transparency = text, 0, 0
	task.delay(1.8, function()
		if id ~= noticeId then return end
		TweenService:Create(notice, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		TweenService:Create(noticeStroke, TweenInfo.new(0.4), { Transparency = 1 }):Play()
	end)
end

function Hud.popup(text, position, color)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position + Vector3.new(0, 2, 0)
	anchor.Parent = workspace.Terrain
	local bb = make("BillboardGui", { Adornee = anchor, Size = UDim2.fromOffset(200, 44), AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false }, player.PlayerGui) -- does not draw inside a ScreenGui
	local t = label({ Size = UDim2.fromScale(1, 1), Text = text, TextSize = 30, TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.35) }, bb)
	make("UIStroke", { Color = INK, Thickness = 2.5 }, t)
	TweenService:Create(bb, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 4, 0) }):Play()
	task.delay(0.7, function() bb:Destroy() anchor:Destroy() end)
end

local function refreshBar()
	local carry, cap = player:GetAttribute("Carry") or 0, player:GetAttribute("Belly") or 1
	local f = math.clamp(carry / cap, 0, 1)
	barText.Text = f >= 1 and "BELLY FULL!" or `Belly {carry} / {cap}`
	TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(f, 1), BackgroundColor3 = f >= 1 and Color3.fromRGB(235, 84, 60) or AMBER }):Play()
end
local function refreshFood()
	foodText.Text = `Food  {player:GetAttribute("Food") or 0}`
	foodScale.Scale = 1.12
	TweenService:Create(foodScale, TweenInfo.new(0.2), { Scale = 1 }):Play()
end

local function refreshGems()
	gemText.Text = `Gems  {player:GetAttribute("Gems") or 0}`
	gemScale.Scale = 1.12
	TweenService:Create(gemScale, TweenInfo.new(0.2), { Scale = 1 }):Play()
end

local function refreshHoney()
	honeyText.Text = `Honeydew  {player:GetAttribute("Honeydew") or 0}`
	honeyScale.Scale = 1.12
	TweenService:Create(honeyScale, TweenInfo.new(0.2), { Scale = 1 }):Play()
end
local function refreshHolding()
	Hud.DropButton.Visible = player:GetAttribute("HoldingAphid") ~= nil
end

function Hud.start()
	gui.Parent = player:WaitForChild("PlayerGui")
	player:GetAttributeChangedSignal("Carry"):Connect(refreshBar)
	player:GetAttributeChangedSignal("Belly"):Connect(refreshBar)
	player:GetAttributeChangedSignal("Food"):Connect(refreshFood)
	player:GetAttributeChangedSignal("Gems"):Connect(refreshGems)
	player:GetAttributeChangedSignal("Honeydew"):Connect(refreshHoney)
	player:GetAttributeChangedSignal("HoldingAphid"):Connect(refreshHolding)
	refreshHoney()
	refreshHolding()
	refreshBar()
	refreshFood()
	refreshGems()
end

return Hud
