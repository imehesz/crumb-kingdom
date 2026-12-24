-- The gear button and its panel: how loud the music and the sound effects are. Remembered in the player's save.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Hud = require(script.Parent:WaitForChild("Hud"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local make, label, round = Hud.make, Hud.label, Hud.round
local player = Players.LocalPlayer

local SettingsUi = {}

---------------------------------------------------------------- gear button
local button = make("TextButton", { Name = "SettingsButton", Position = UDim2.new(0, 14, 0.36, 60), Size = UDim2.fromOffset(52, 52), BackgroundColor3 = Hud.INK, BackgroundTransparency = 0.15, Text = "" }, Hud.gui)
round(button, 16)
Hud.layout(button, { Position = UDim2.fromOffset(8, 52), Size = UDim2.fromOffset(46, 46) }, { Position = UDim2.fromOffset(14, 70) })
local MIDDLE = { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BorderSizePixel = 0 }
local function piece(size, color, turn)
	local f = make("Frame", MIDDLE, button)
	f.Size, f.BackgroundColor3, f.Rotation = UDim2.fromOffset(size.X, size.Y), color, turn or 0
	return f
end
for i = 0, 3 do round(piece(Vector2.new(8, 32), Hud.CREAM, i * 45), 3) end -- teeth
round(piece(Vector2.new(24, 24), Hud.CREAM), 12)
round(piece(Vector2.new(10, 10), Hud.INK), 5)

---------------------------------------------------------------- panel
local panel = make("Frame", { Name = "Settings", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(400, 244), BackgroundColor3 = Hud.INK, BackgroundTransparency = 0.05, Visible = false, Active = true, ZIndex = 6 }, Hud.gui)
round(panel, 20)
label({ Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -90, 0, 40), Text = "Settings", TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left }, panel)
local close = make("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(48, 48), BackgroundColor3 = Color3.fromRGB(200, 74, 56), Text = "X", TextColor3 = Hud.CREAM, TextSize = 24, FontFace = Hud.FONT }, panel)
round(close, 14)

local function slider(title, key, y, remote, onDone)
	label({ Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 26), Text = title, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left }, panel)
	local percent = label({ Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 26), TextSize = 20, TextColor3 = Hud.AMBER, TextXAlignment = Enum.TextXAlignment.Right }, panel)
	-- the bar looks thin, but everything around it can be touched
	local area = make("TextButton", { Name = key, Position = UDim2.fromOffset(76, y + 28), Size = UDim2.new(1, -152, 0, 46), BackgroundTransparency = 1, Text = "", Selectable = false }, panel)
	local track = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 14), BackgroundColor3 = Color3.fromRGB(98, 64, 46) }, area)
	round(track, 7)
	local fill = make("Frame", { BackgroundColor3 = Hud.AMBER }, track)
	round(fill, 7)
	local knob = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Hud.CREAM }, track)
	round(knob, 14)

	local function show()
		local v = player:GetAttribute(key) or 1
		percent.Text = v <= 0 and "Off" or `{math.round(v * 100)}%`
		fill.Size, knob.Position = UDim2.fromScale(v, 1), UDim2.fromScale(v, 0.5)
	end
	local function set(v) player:SetAttribute(key, math.clamp(math.round(v * 20) / 20, 0, 1)) end -- heard at once, steps of 5%
	local function done()
		remote:FireServer(key, player:GetAttribute(key))
		if onDone then onDone() end
	end
	player:GetAttributeChangedSignal(key):Connect(show)
	show()

	local held -- the finger or mouse button that is dragging
	local function follow(input) set((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X) end
	area.InputBegan:Connect(function(input)
		if held or input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
		held = input
		follow(input)
	end)
	UserInputService.InputChanged:Connect(function(input)
		if held and (input == held or held.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then follow(input) end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if held and (input == held or held.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1) then
			held = nil
			done()
		end
	end)
	for _, b in { { "-", -0.1, UDim2.fromOffset(16, y + 28), Vector2.zero }, { "+", 0.1, UDim2.new(1, -16, 0, y + 28), Vector2.new(1, 0) } } do
		local step = make("TextButton", { Name = key .. b[1], AnchorPoint = b[4], Position = b[3], Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Color3.fromRGB(98, 64, 46), Text = b[1], TextColor3 = Hud.CREAM, TextSize = 28, FontFace = Hud.FONT }, panel)
		round(step, 14)
		step.Activated:Connect(function()
			set((player:GetAttribute(key) or 1) + b[2])
			done()
		end)
	end
end

function SettingsUi.start(remotes)
	local remote = remotes:WaitForChild("SetVolume")
	while not player:GetAttribute("Loaded") do task.wait(0.2) end
	slider("Music", "MusicVolume", 62, remote)
	slider("Sound effects", "EffectsVolume", 150, remote, function() Sounds.play("gem") end)
	button.Activated:Connect(function() Hud.showPanel(panel, not panel.Visible) end)
	close.Activated:Connect(function() Hud.showPanel(panel, false) end)
end

return SettingsUi
