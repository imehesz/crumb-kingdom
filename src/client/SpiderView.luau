-- Draws the spider boss: a 3D body on eight legs that really step, its warning circles, web shots and the boss bar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local S = Config.Spider
local player = Players.LocalPlayer

local SpiderView = {}
local FLAT = Vector3.new(1, 0, 1)
local BLACK, RED = Color3.fromRGB(26, 26, 31), Color3.fromRGB(215, 18, 34)
local U = S.Length / 0.97 -- studs per model unit; the numbers below are measured from the model
local STAND = 0.362 * U
local THIGH, SHIN = 0.342 * U, 0.529 * U

local tag, holder, body
local pos, yaw, hitAt, health = S.Center, 0, 0, nil
local fixed, legs = {}, {} -- fixed = { part, offset from the body }
local allParts, cframes = {}, {}

local function solid(size, color, material)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Material, p.Color, p.Size = material or Enum.Material.SmoothPlastic, color, size
	p.Parent = holder
	return p
end
local function ball(diameter, color, material)
	local p = solid(Vector3.one * diameter, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end
local function rod(length, diameter)
	local p = solid(Vector3.new(length, diameter, diameter), BLACK)
	p.Shape = Enum.PartType.Cylinder
	return p
end
-- model coordinates (forward, up, side) to an offset inside the body frame, whose front is -Z
local function at(x, y, z) return Vector3.new(z, y, -x) * U end

local function build()
	local template = ReplicatedStorage:WaitForChild("Characters"):WaitForChild("SpiderBody")
	body = template:Clone()
	body.Name, body.Anchored, body.CanCollide, body.CanTouch, body.CanQuery = "Body", true, false, false, false
	body.Size = template.Size * (S.Length / template.Size.X)
	body.Parent = holder
	table.insert(fixed, { body, CFrame.new(at(0, 0.0835, 0)) * CFrame.Angles(0, -math.pi / 2, 0) })
	for _, b in { { -0.1991, 0.0735, 0, 0.272 }, { 0.2817, 0.0146, 0, 0.211 }, { 0.06, -0.03, 0, 0.15 } } do
		table.insert(fixed, { ball(b[4] * 2 * U, BLACK), CFrame.new(at(b[1], b[2], b[3])) })
	end
	for _, side in { 1, -1 } do
		for _, e in { { 0.425, 0.037, 0.112, 0.084 }, { 0.452, 0.142, 0.05, 0.026 }, { 0.392, 0.156, 0.13, 0.026 } } do
			table.insert(fixed, { ball(e[4] * 2 * U, RED), CFrame.new(at(e[1], e[2], e[3] * side)) })
		end
		table.insert(fixed, { ball(0.034 * U, Color3.new(1, 1, 1), Enum.Material.Neon), CFrame.new(at(0.486, 0.08, 0.088 * side)) })
		for i, leg in { { 0.17, 58 }, { 0.09, 22 }, { 0.02, -18 }, { -0.06, -52 } } do -- hip, angle forward
			local a = math.rad(leg[2])
			local hip = Vector3.new(leg[1], -0.05, 0.1 * side)
			local foot = hip + Vector3.new(math.sin(a) * 0.47, 0, math.cos(a) * 0.47 * side)
			table.insert(legs, {
				hip = at(hip.X, hip.Y, hip.Z), rest = at(foot.X, -0.33, foot.Z), group = (i + (side == 1 and 0 or 1)) % 2,
				thigh = rod(THIGH, 0.068 * U), shin = rod(SHIN, 0.056 * U), knee = ball(0.074 * U, BLACK), toe = ball(0.064 * U, BLACK), stepAt = -1,
			})
		end
	end
	for _, f in fixed do table.insert(allParts, f[1]) end
	for _, l in legs do for _, p in { l.thigh, l.shin, l.knee, l.toe } do table.insert(allParts, p) end end
end

local function between(a, b) return CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0) end

local function placeLeg(leg, frame, foot)
	local hip = frame:PointToWorldSpace(leg.hip)
	local way = foot - hip
	local d = math.clamp(way.Magnitude, math.abs(THIGH - SHIN) + 0.1, THIGH + SHIN - 0.1)
	way = way.Unit
	foot = hip + way * d
	local along = (THIGH * THIGH - SHIN * SHIN + d * d) / (2 * d)
	local up = frame.UpVector - way * frame.UpVector:Dot(way)
	local knee = hip + way * along + up.Unit * math.sqrt(math.max(THIGH * THIGH - along * along, 0))
	table.insert(cframes, between(hip, knee))
	table.insert(cframes, between(knee, foot))
	table.insert(cframes, CFrame.new(knee))
	table.insert(cframes, CFrame.new(foot))
end

local shown = 0 -- transparency everything has now
local function fade(t)
	if t == shown then return end
	shown = t
	for _, p in allParts do p.Transparency = t end
end

local function draw(dt)
	local now, clock = os.clock(), workspace:GetServerTimeNow()
	local from, to, start, finish = tag:GetAttribute("From"), tag:GetAttribute("To"), tag:GetAttribute("Start"), tag:GetAttribute("Finish")
	local state, face = tag:GetAttribute("State"), tag:GetAttribute("Face")
	local t = math.clamp((clock - start) / math.max(finish - start, 0.01), 0, 1)
	local goal = from:Lerp(to, t)
	if state == "dead" then goal = from end
	pos = (goal - pos).Magnitude < 30 and pos:Lerp(goal, 1 - math.exp(-dt * 25)) or goal
	local inside = (workspace.CurrentCamera.CFrame.Position - pos - Vector3.new(0, STAND, 0)).Magnitude < S.Length * 0.8
	fade(math.max(state == "dead" and math.clamp((clock - start - 2.2) / 0.8, 0, 1) or 0, inside and 0.75 or 0)) -- see through her when the camera is in her
	if shown == 1 then return end
	local diff = (math.atan2(-face.X, -face.Z) - yaw + math.pi) % (2 * math.pi) - math.pi
	yaw += diff * (1 - math.exp(-dt * 7))

	local lift, tilt, roll, free = 0, 0, 0, false
	local breath = math.sin(now * 1.8) * 0.012 * U
	if state == "sleep" then
		lift = -0.13 * U + breath * 2
	elseif state == "wake" then -- rears up and shakes
		lift, tilt, roll = (0.1 * math.sin(t * math.pi) - 0.13 * (1 - t)) * U, 0.35 * math.sin(t * math.pi), math.sin(now * 40) * 0.03
	elseif state == "web" then
		tilt = 0.22 * math.sin(math.min(t * 1.3, 1) * math.pi)
	elseif state == "crouch" then
		lift, roll = -0.14 * U * math.min(t * 3, 1), math.sin(now * 45) * 0.02
	elseif state == "leap" then
		lift, tilt, free = math.sin(t * math.pi) * 15, 0.35 - t * 0.7, true
	elseif state == "dizzy" then
		lift, roll, tilt = -0.07 * U, math.sin(now * 5) * 0.1, math.cos(now * 5) * 0.07
	elseif state == "dead" then
		local k = math.min((clock - start) / 0.7, 1)
		roll, lift, free = k * math.pi, math.sin(k * math.pi) * 5 - k * 0.1 * U, true
	end
	local ground = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	local frame = ground * CFrame.new(0, STAND + lift + breath, 0) * CFrame.Angles(tilt, 0, roll)
	local flash = now - hitAt < 0.12
	body.Color = flash and Color3.fromRGB(255, 130, 110) or Color3.new(1, 1, 1)

	table.clear(cframes)
	for _, f in fixed do table.insert(cframes, frame * f[2]) end
	for i, leg in legs do
		local foot
		if free then -- in the air or on its back the legs curl in
			foot = frame:PointToWorldSpace(leg.rest * Vector3.new(0.62, 0.75, 0.62) + Vector3.new(0, math.sin(now * 25 + i * 2) * 0.03 * U, 0))
			leg.foot, leg.old, leg.stepAt = nil, nil, -1
		else
			local want = ground:PointToWorldSpace(leg.rest + Vector3.new(0, STAND, 0))
			leg.foot = leg.foot or want
			if leg.stepAt < 0 and (leg.foot - want).Magnitude > 0.1 * U and (now * 4 // 1) % 2 == leg.group then
				leg.old, leg.stepAt = leg.foot, now
			elseif (leg.foot - want).Magnitude > 0.5 * U then
				leg.foot = want
			end
			if leg.stepAt >= 0 then
				local k = math.min((now - leg.stepAt) / 0.16, 1)
				leg.foot = leg.old:Lerp(want, k)
				foot = leg.foot + Vector3.new(0, math.sin(k * math.pi) * 0.12 * U, 0)
				if k >= 1 then leg.stepAt = -1 end
			else
				foot = leg.foot
			end
		end
		placeLeg(leg, frame, foot)
	end
	workspace:BulkMoveTo(allParts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

---------------------------------------------------------------- warning circles and web shots
local function disc(p, radius, color, height, transparency)
	local d = Instance.new("Part")
	d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
	d.Shape, d.Material, d.Color, d.Transparency = Enum.PartType.Cylinder, Enum.Material.Neon, color, transparency
	d.Size = Vector3.new(0.15, radius * 2, radius * 2)
	d.CFrame = CFrame.new(p + Vector3.new(0, height, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	d.Parent = holder
	return d
end

local function warn(p, seconds, radius, color)
	local rim = disc(p, radius, color, 0.25, 0.72)
	local fill = disc(p, 0.2, color, 0.42, 0.45)
	TweenService:Create(fill, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = rim.Size }):Play()
	task.delay(seconds, function() rim:Destroy() fill:Destroy() end)
end

local function splat(p, radius)
	local bits = {}
	for i = 1, 6 do
		local strand = solid(Vector3.new(radius * 2, 0.12, 0.35), Color3.fromRGB(245, 248, 255))
		strand.CFrame = CFrame.new(p + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, i * math.pi / 6, 0)
		table.insert(bits, strand)
	end
	for r = 1, 2 do
		for i = 1, 12 do
			local a, rr = i * math.pi / 6, radius * r * 0.42
			local strand = solid(Vector3.new(rr * 0.54, 0.12, 0.3), Color3.fromRGB(245, 248, 255))
			strand.CFrame = CFrame.new(p + Vector3.new(math.cos(a) * rr, 0.3, math.sin(a) * rr)) * CFrame.Angles(0, math.pi / 2 - a, 0)
			table.insert(bits, strand)
		end
	end
	for _, b in bits do
		TweenService:Create(b, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, S.WebSeconds), { Transparency = 1 }):Play()
		task.delay(S.WebSeconds + 0.7, b.Destroy, b)
	end
end

local function shoot(spot, seconds, radius, from)
	task.wait(seconds * 0.5)
	local shot = ball(2.4, Color3.fromRGB(245, 248, 255))
	local a, began, flight = from + Vector3.new(0, STAND, 0), os.clock(), seconds * 0.5
	repeat
		local k = math.min((os.clock() - began) / flight, 1)
		shot.Position = a:Lerp(spot, k) + Vector3.new(0, math.sin(k * math.pi) * 7, 0)
		RunService.RenderStepped:Wait()
	until k >= 1
	shot:Destroy()
	splat(spot, radius)
end

local function shake()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	for i = 8, 0, -1 do
		hum.CameraOffset = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * i * 0.14
		task.wait(0.03)
	end
	hum.CameraOffset = Vector3.zero
end

local function near(radius)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and ((root.Position - S.Center) * FLAT).Magnitude < radius and math.abs(root.Position.Y - S.Center.Y) < 40
end

-- What to tell the player while the fight is on
function SpiderView.goal(): string?
	local state = tag and tag:GetAttribute("State")
	if not state or state == "sleep" or state == "dead" or not near(S.Edge) then return nil end
	return state == "dizzy" and "She's dizzy! Bites count double!" or "Get out of the circles, then bite!"
end

function SpiderView.near(root: BasePart, reach: number): boolean
	local state = tag and tag:GetAttribute("State")
	return state ~= nil and state ~= "sleep" and state ~= "dead" and ((root.Position - pos) * FLAT).Magnitude < S.Length * 0.5 + reach + 3
end

function SpiderView.start(fx: RemoteEvent)
	tag = workspace:WaitForChild("Spider")
	holder = Instance.new("Folder")
	holder.Name = "SpiderBody"
	build()
	holder.Parent = workspace

	local bar = Hud.make("Frame", { Name = "BossBar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 94), Size = UDim2.new(0.5, 0, 0, 30), BackgroundColor3 = Hud.INK, BackgroundTransparency = 0.15, Visible = false }, Hud.gui)
	Hud.make("UISizeConstraint", { MaxSize = Vector2.new(460, 30) }, bar)
	Hud.round(bar, 15)
	Hud.layout(bar, { Position = UDim2.new(0.5, -57, 0, 80), Size = UDim2.new(1, -375, 0, 26) })
	local fill = Hud.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED }, bar)
	Hud.round(fill, 15)
	Hud.make("UIStroke", { Color = Hud.INK, Thickness = 2 }, Hud.label({ Size = UDim2.fromScale(1, 1), TextSize = 19, Text = "The Spider" }, bar))

	health = tag:GetAttribute("Health")
	tag:GetAttributeChangedSignal("Health"):Connect(function()
		local new, max = tag:GetAttribute("Health"), tag:GetAttribute("MaxHealth")
		if new < health then
			hitAt = os.clock()
			local double = tag:GetAttribute("State") == "dizzy"
			if near(S.Radius + 30) then Hud.popup("-" .. health - new, pos + Vector3.new(math.random(-5, 5), STAND + 8, math.random(-5, 5)), double and Color3.fromRGB(255, 226, 90) or Color3.fromRGB(255, 120, 90)) end
		end
		health = new
		TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.max(new / max, 0.02), 1) }):Play()
	end)

	-- over the empty lair: when she comes back
	local anchor = solid(Vector3.one, BLACK)
	anchor.Transparency, anchor.Position = 1, S.Center + Vector3.new(0, 12, 0)
	local timer = Hud.label({ Size = UDim2.fromScale(1, 1), TextScaled = true, Text = "" }, Hud.make("BillboardGui", { Size = UDim2.fromScale(26, 3.4), LightInfluence = 0, MaxDistance = 150 }, anchor))
	Hud.make("UIStroke", { Color = Hud.INK, Thickness = 2 }, timer)
	local mark = Hud.label({ Size = UDim2.fromScale(1, 1), TextScaled = true, Text = "" }, Hud.make("BillboardGui", { Size = UDim2.fromScale(6, 6), StudsOffsetWorldSpace = Vector3.new(0, S.Length * 0.5, 0), LightInfluence = 0, MaxDistance = 150 }, body))
	Hud.make("UIStroke", { Color = Hud.INK, Thickness = 3 }, mark)

	fx.OnClientEvent:Connect(function(kind, spots, seconds, radius, from)
		for _, p in spots do
			warn(p, seconds, radius, kind == "pounce" and Color3.fromRGB(255, 50, 40) or Color3.fromRGB(235, 240, 255))
			if kind == "web" then task.spawn(shoot, p, seconds, radius, from) end
		end
		if kind == "pounce" then
			task.wait(seconds)
			if near(S.Radius + 20) then shake() end
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		local state = tag:GetAttribute("State")
		bar.Visible = state ~= "sleep" and state ~= "dead" and near(S.Radius + 30) or false
		if (workspace.CurrentCamera.CFrame.Position - S.Center).Magnitude > 280 then return end
		local text = state == "sleep" and "z Z z" or state == "dizzy" and "?" or state == "crouch" and "!" or ""
		if mark.Text ~= text then
			mark.Text = text
			mark.TextColor3 = state == "crouch" and Color3.fromRGB(255, 90, 60) or state == "dizzy" and Color3.fromRGB(255, 226, 120) or Hud.CREAM
		end
		local left = math.ceil(tag:GetAttribute("Finish") - workspace:GetServerTimeNow())
		local back = state == "dead" and shown == 1 and string.format("The Spider is back in %d:%02d", left // 60, left % 60) or ""
		if timer.Text ~= back then timer.Text = back end
		draw(dt)
	end)
end

return SpiderView
