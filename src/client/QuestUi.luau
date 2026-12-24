-- Quest tracker, talking to characters, "!" markers and the webs that close off locked areas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local make, label, round = Hud.make, Hud.label, Hud.round
local Q = Config.Quests
local player = Players.LocalPlayer
local QuestUi = {}
local GREEN = Color3.fromRGB(150, 235, 110)
local LEFT = Enum.TextXAlignment.Left

local active = {}
-- Worth walking over: what you carry finishes the order, or no more fits in your belly
local function canFeed(q)
	local carry = q.carry or 0
	return carry > 0 and (carry >= q.need - q.have or player:GetAttribute("Carry") >= player:GetAttribute("Belly"))
end
---------------------------------------------------------------- tracker, right side
local tracker = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 118), Size = UDim2.fromOffset(250, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, Hud.gui)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, tracker)
Hud.layout(tracker, { Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(218, 0) })

local function drawTracker()
	for _, c in tracker:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
	for i, q in active do
		local bring = canFeed(q)
		if Hud.mode == "phone" then -- small and without a bar, in the giver's color
			local row = make("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Hud.INK, BackgroundTransparency = 0.25 }, tracker)
			round(row, 10)
			label({ Position = UDim2.fromOffset(9, 0), Size = UDim2.new(1, -62, 1, 0), Text = q.done and "Done! Claim your reward" or bring and `Hand over {q.carry} food!` or q.text, TextSize = 13, TextWrapped = true, TextColor3 = (q.done or bring) and GREEN or Q.Givers[q.giver].Color, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd }, row)
			label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0, 50, 1, 0), Text = `{q.have}/{q.need}`, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right }, row)
			continue
		end
		local row = make("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = Hud.INK, BackgroundTransparency = 0.25 }, tracker)
		round(row, 12)
		label({ Position = UDim2.fromOffset(12, 5), Size = UDim2.new(1, -24, 0, 18), Text = Q.Givers[q.giver].Name, TextSize = 15, TextColor3 = Q.Givers[q.giver].Color, TextXAlignment = LEFT }, row)
		label({ Position = UDim2.fromOffset(12, 23), Size = UDim2.new(1, -24, 0, 18), Text = q.done and "Done! Claim your reward" or bring and `Hand over your {q.carry} food!` or q.text, TextSize = 15, TextColor3 = (q.done or bring) and GREEN or Hud.CREAM, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd }, row)
		local bar = make("Frame", { Position = UDim2.new(0, 12, 0, 45), Size = UDim2.new(1, -90, 0, 7), BackgroundColor3 = Color3.fromRGB(90, 62, 48) }, row)
		round(bar, 4)
		round(make("Frame", { Size = UDim2.fromScale(math.clamp(q.have / q.need, 0, 1), 1), BackgroundColor3 = q.done and GREEN or Hud.AMBER }, bar), 4)
		label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 39), Size = UDim2.fromOffset(66, 16), Text = `{q.have}/{q.need}`, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right }, row)
	end
end

---------------------------------------------------------------- "!" over characters with a reward, or waiting for food you carry
local markers = {}
local function drawMarkers()
	local stations = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Stations")
	for _, q in active do
		local base = stations and stations:FindFirstChild("Talk" .. q.giver) and (stations["Talk" .. q.giver]:FindFirstChild("Solid") or stations["Talk" .. q.giver]:FindFirstChild("Base"))
		if base and (not markers[q.giver] or markers[q.giver].Adornee ~= base) then
			if markers[q.giver] then markers[q.giver]:Destroy() end
			local bb = make("BillboardGui", { Adornee = base, Size = UDim2.fromScale(4, 5), StudsOffsetWorldSpace = Vector3.new(0, Q.Givers[q.giver].Marker, 0), LightInfluence = 0, MaxDistance = 220, ResetOnSpawn = false }, player.PlayerGui)
			local t = label({ Size = UDim2.fromScale(1, 1), Text = "!", TextScaled = true, TextColor3 = Hud.AMBER }, bb)
			make("UIStroke", { Color = Hud.INK, Thickness = 3 }, t)
			markers[q.giver] = bb
		end
		if markers[q.giver] then markers[q.giver].Enabled = q.done or canFeed(q) end
	end
end

function QuestUi.ready(giver)
	for _, q in active do if q.giver == giver then return q.done end end
	return false
end
function QuestUi.carrying(giver)
	for _, q in active do if q.giver == giver then return canFeed(q) end end
	return false
end
function QuestUi.first() return active[1] end

---------------------------------------------------------------- dialog
local dialogId = 0
local box = make("TextButton", { Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -76), Size = UDim2.new(0.8, 0, 0, 168), BackgroundColor3 = Hud.INK, BackgroundTransparency = 0.06, Visible = false }, Hud.gui)
make("UISizeConstraint", { MaxSize = Vector2.new(620, 168) }, box)
Hud.layout(box, { Position = UDim2.new(0.5, -38, 1, -46), Size = UDim2.new(1, -310, 0, 158) })
round(box, 20)
local boxStroke = make("UIStroke", { Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
local who = label({ Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -40, 0, 28), TextSize = 24, TextXAlignment = LEFT }, box)
local line = label({ Position = UDim2.fromOffset(20, 40), Size = UDim2.new(1, -40, 0, 64), TextSize = 19, TextWrapped = true, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top }, box)
local goal = label({ Position = UDim2.fromOffset(20, 106), Size = UDim2.new(1, -40, 0, 24), TextSize = 19, TextColor3 = Hud.AMBER, TextXAlignment = LEFT }, box)
local reward = label({ Position = UDim2.fromOffset(20, 132), Size = UDim2.new(1, -40, 0, 24), TextSize = 17, TextColor3 = GREEN, TextXAlignment = LEFT }, box)

Hud.layout(who, { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 22), TextSize = 19 })
Hud.layout(line, { Position = UDim2.fromOffset(16, 32), Size = UDim2.new(1, -32, 0, 66), TextSize = 16 })
Hud.layout(goal, { Position = UDim2.fromOffset(16, 100), Size = UDim2.new(1, -32, 0, 22), TextSize = 15 })
Hud.layout(reward, { Position = UDim2.fromOffset(16, 124), Size = UDim2.new(1, -32, 0, 22), TextSize = 15 })

local function showDialog(d)
	dialogId += 1
	local id, giver = dialogId, Q.Givers[d.giver]
	if d.paid then Hud.notice("You got " .. d.paid .. "!") end
	if d.egg then -- let the new ant's card have the screen first
		box.Visible = false
		task.wait(Config.HatchTime + 3.3)
		if id ~= dialogId then return end
	end
	who.Text, who.TextColor3, boxStroke.Color = giver.Name, giver.Color, giver.Color
	line.Text = d.line
	goal.Text = d.goal and `{d.goal}  ({d.have}/{d.need})` or ""
	reward.Text = d.reward and "Reward: " .. d.reward or ""
	box.Visible = true
	line.MaxVisibleGraphemes = 0
	for i = 1, utf8.len(d.line) or #d.line do
		line.MaxVisibleGraphemes = i
		task.wait(0.015)
		if id ~= dialogId then return end
	end
	line.MaxVisibleGraphemes = -1
	task.wait(8)
	if id == dialogId then box.Visible = false end
end

---------------------------------------------------------------- locked areas
local webs = {} -- [field name] = folder
local function buildWeb(field)
	local f = Instance.new("Folder")
	f.Name = "Web " .. field.Name
	local n, r = 26, field.Radius + 5
	local width = 2 * math.pi * r / n
	local function sheet(size, cf, transparency, solid)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, solid, false, false, false
		p.Material, p.Color, p.Transparency = Enum.Material.SmoothPlastic, Color3.fromRGB(240, 245, 255), transparency
		p.Size, p.CFrame = size, cf
		p.Parent = f
	end
	for i = 1, n do
		local a = i / n * 2 * math.pi
		local cf = CFrame.lookAt(field.Center + Vector3.new(math.cos(a) * r, 11, math.sin(a) * r), field.Center + Vector3.new(0, 11, 0))
		sheet(Vector3.new(width + 0.6, 26, 1), cf, 0.88, true)
		-- silk: one upright strand, and threads that sag between them
		sheet(Vector3.new(0.35, 26, 0.35), cf * CFrame.new(width / 2, 0, 0), 0.15, false)
		for h = -8, 12, 5 do
			for _, s in { -1, 1 } do
				sheet(Vector3.new(width / 2 + 0.4, 0.22, 0.22), cf * CFrame.new(s * width / 4, h - 0.7, 0) * CFrame.Angles(0, 0, s * 0.28), 0.25, false)
			end
		end
	end
	local anchor = Instance.new("Part")
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.Transparency, anchor.Size = true, false, false, 1, Vector3.one
	anchor.Position = field.Center + Vector3.new(0, 18, 0)
	anchor.Parent = f
	local bb = make("BillboardGui", { Size = UDim2.fromScale(26, 4), LightInfluence = 0, MaxDistance = 260 }, anchor)
	local t = label({ Size = UDim2.fromScale(1, 1), TextScaled = true, Text = `Opens at {field.Ants} ants`, TextColor3 = Color3.fromRGB(255, 200, 90) }, bb)
	make("UIStroke", { Color = Hud.INK, Thickness = 2 }, t)
	f.Parent = workspace
	return f
end

local ready = false
local function refreshWebs()
	if not player:GetAttribute("Loaded") then return end
	local ants = player:GetAttribute("AntCount") or 0
	for _, field in Config.Fields do
		if ants < field.Ants and not webs[field.Name] then
			webs[field.Name] = buildWeb(field)
		elseif ants >= field.Ants and webs[field.Name] then
			local web = webs[field.Name]
			webs[field.Name] = nil
			if ready then Hud.notice(field.Name .. " is open!") end
			for _, p in web:GetChildren() do
				p.CanCollide = false
				TweenService:Create(p, TweenInfo.new(1.2), { Transparency = 1, Size = p.Size * Vector3.new(1, 0.05, 1) }):Play()
			end
			task.delay(1.3, web.Destroy, web)
		end
	end
	ready = true
end

function QuestUi.start(remotes)
	local function refresh()
		local ok, list = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("Quests") or "[]")
		active = ok and list or {}
		drawTracker()
		drawMarkers()
	end
	player:GetAttributeChangedSignal("Quests"):Connect(refresh)
	refresh()
	Hud.onMode(drawTracker)
	remotes:WaitForChild("Dialog").OnClientEvent:Connect(showDialog)
	box.Activated:Connect(function() dialogId += 1 box.Visible = false end)
	player:GetAttributeChangedSignal("AntCount"):Connect(refreshWebs)
	player:GetAttributeChangedSignal("Loaded"):Connect(refreshWebs)
	refreshWebs()
	task.spawn(function() while true do task.wait(1.5) drawMarkers() end end) -- characters can stream in later

	-- Studio only: wipe progress to test from the beginning
	local wipe = RunService:IsStudio() and remotes:WaitForChild("StartOver", 10)
	if wipe then
		local b = make("TextButton", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -14), Size = UDim2.fromOffset(170, 40), BackgroundColor3 = Color3.fromRGB(120, 60, 52), Text = "Start over (test)", TextColor3 = Hud.CREAM, TextSize = 17, FontFace = Hud.FONT }, Hud.gui)
		Hud.layout(b, { Visible = false }, { Visible = false })
		round(b, 12)
		local armed = 0
		b.Activated:Connect(function()
			if os.clock() - armed < 3 then
				wipe:FireServer()
				armed = 0
				b.Text = "Start over (test)"
			else
				armed = os.clock()
				b.Text = "Sure? Click again"
				task.delay(3, function() b.Text = "Start over (test)" end)
			end
		end)
	end
end

return QuestUi
