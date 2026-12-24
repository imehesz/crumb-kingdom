-- Draws the beetles and the night raiders: walking, the warning shake, the charge, seeing stars, and the health bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local player = game:GetService("Players").LocalPlayer

local BeetleView = {}
local views = {} -- [tag] = view
local holder

local function build(tag)
	local template = ReplicatedStorage:WaitForChild("Characters"):WaitForChild(tag:GetAttribute("Model") or "Beetle")
	local body = template:Clone()
	body.Name, body.Anchored, body.CanCollide, body.CanTouch, body.CanQuery = tag.Name, true, false, false, false
	local size = template.Size * (tag:GetAttribute("Length") / template.Size.X) -- the model looks along its X axis
	local bb = Hud.make("BillboardGui", { Size = UDim2.fromScale(7, 1.1), StudsOffsetWorldSpace = Vector3.new(0, size.Y * 0.5 + 1.6, 0), MaxDistance = 90, LightInfluence = 0, Enabled = false }, body)
	local back = Hud.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Hud.INK }, bb)
	Hud.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, back)
	local fill = Hud.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(235, 84, 60) }, back)
	Hud.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)
	local mark = Hud.make("BillboardGui", { Size = UDim2.fromScale(4, 4), StudsOffsetWorldSpace = Vector3.new(0, size.Y * 0.5 + 4, 0), LightInfluence = 0, MaxDistance = 120 }, body)
	local markText = Hud.label({ Size = UDim2.fromScale(1, 1), TextScaled = true, Text = "" }, mark)
	Hud.make("UIStroke", { Color = Hud.INK, Thickness = 3 }, markText)
	local view = { tag = tag, body = body, size = size, yaw = 0, step = 0, hitAt = 0, health = tag:GetAttribute("Health"), mark = markText }
	tag:GetAttributeChangedSignal("Health"):Connect(function()
		local health, max = tag:GetAttribute("Health"), tag:GetAttribute("MaxHealth")
		if health < view.health then
			view.hitAt = os.clock()
			if view.pos then Hud.popup("-" .. view.health - health, view.pos + Vector3.new(math.random(-2, 2), size.Y, 0), Color3.fromRGB(255, 120, 90)) end
		end
		view.health = health
		bb.Enabled = health < max and health > 0
		TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.max(health / max, 0.02), 1) }):Play()
	end)
	tag:GetAttributeChangedSignal("Loot"):Connect(function() -- the stolen aphid rides on his back
		if view.loot then view.loot:Destroy() view.loot = nil end
		local def = Config.Aphids.Kinds[tag:GetAttribute("Loot")]
		if not def then return end
		local loot = ReplicatedStorage.Characters[def.Model]:Clone()
		loot.Size *= def.Length * 0.6 / loot.Size.Z
		loot.Anchored, loot.CanCollide, loot.CanTouch, loot.CanQuery = true, false, false, false
		loot.Parent = body
		view.loot = loot
	end)
	tag.Destroying:Connect(function()
		views[tag] = nil
		body:Destroy()
	end)
	body.Parent = holder
	views[tag] = view
end

local function draw(view, dt)
	local tag, now, clock = view.tag, os.clock(), workspace:GetServerTimeNow()
	local from, to = tag:GetAttribute("From"), tag:GetAttribute("To")
	local start, finish, state, face = tag:GetAttribute("Start"), tag:GetAttribute("Finish"), tag:GetAttribute("State"), tag:GetAttribute("Face")
	local goal = from:Lerp(to, math.clamp((clock - start) / math.max(finish - start, 0.01), 0, 1))
	if state == "dead" and clock - start > 1.6 then
		view.body.Transparency, view.pos, view.mark.Text = 1, nil, ""
		return
	end
	view.body.Transparency = state == "dead" and math.clamp((clock - start - 1) / 0.6, 0, 1) or state == "gone" and math.clamp((clock - start) / 0.5, 0, 1) or 0
	view.pos = view.pos and (goal - view.pos).Magnitude < 20 and view.pos:Lerp(goal, 1 - math.exp(-dt * 25)) or goal
	local want = math.atan2(-face.X, -face.Z)
	local diff = (want - view.yaw + math.pi) % (2 * math.pi) - math.pi
	view.yaw += diff * (1 - math.exp(-dt * 9))

	local tilt, roll, lift, slide = 0, 0, 0, 0
	if state == "walk" or state == "charge" then
		view.step += dt * (state == "charge" and 30 or 11)
		roll, lift = math.sin(view.step) * 0.07, math.abs(math.sin(view.step)) * 0.35
		tilt = state == "charge" and -0.22 or 0
	elseif state == "grab" then -- stuffs his sack
		tilt, roll = -0.15 + math.sin(now * 14) * 0.12, math.sin(now * 9) * 0.1
	elseif state == "hit" then
		roll, tilt = math.sin(now * 30) * 0.25, 0.2
	elseif state == "warn" then -- leans back and scrapes the ground
		tilt, slide = 0.2, math.sin(now * 45) * 0.18
	elseif state == "dizzy" then
		roll, tilt = math.sin(now * 5) * 0.12, math.cos(now * 5) * 0.08
	elseif state == "dead" then
		roll = math.min((clock - start) * 7, math.pi)
	end
	view.mark.Text = state == "warn" and "!" or state == "dizzy" and "?" or ""
	view.mark.TextColor3 = state == "warn" and Color3.fromRGB(255, 90, 60) or Color3.fromRGB(255, 226, 120)
	local squash = math.max(0, 1 - (now - view.hitAt) / 0.18) * 0.16
	local breath = math.sin(now * 2.2) * 0.012
	local size = view.size * Vector3.new(1 + squash, 1 - squash + breath, 1 + squash)
	view.body.Size = size
	view.body.Color = squash > 0 and Color3.fromRGB(255, 170, 150) or Color3.new(1, 1, 1)
	view.body.CFrame = CFrame.new(view.pos + Vector3.new(0, size.Y / 2 + lift, 0)) * CFrame.Angles(0, view.yaw, 0) * CFrame.new(slide, 0, 0) * CFrame.Angles(tilt, 0, roll) * CFrame.Angles(0, -math.pi / 2, 0)
	if view.loot then
		view.loot.Transparency = view.body.Transparency
		view.loot.CFrame = CFrame.new(view.pos + Vector3.new(0, size.Y + lift + view.loot.Size.Y * 0.35, 0)) * CFrame.Angles(0, view.yaw + math.pi / 2 + math.sin(now * 6) * 0.2, math.sin(now * 17) * 0.15)
	end
end

-- Is there a beetle to bite right here?
function BeetleView.near(root: BasePart, reach: number): boolean
	for _, view in views do
		if view.pos and view.tag:GetAttribute("State") ~= "dead"
			and ((root.Position - view.pos) * Vector3.new(1, 0, 1)).Magnitude < view.size.X * 0.5 + reach + 3 then return true end
	end
	return false
end

function BeetleView.start(hurt: RemoteEvent)
	holder = Instance.new("Folder")
	holder.Name = "BeetleBodies"
	holder.Parent = workspace
	local flash = Hud.make("Frame", { Name = "HurtFlash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(220, 40, 30), BackgroundTransparency = 1, ZIndex = 0 }, Hud.gui)
	hurt.OnClientEvent:Connect(function(way: Vector3)
		flash.BackgroundTransparency = 0.55
		TweenService:Create(flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local attachment = root and root:FindFirstChildOfClass("Attachment")
		if not attachment then return end
		local push = Instance.new("LinearVelocity") -- walking would cancel a plain change of speed
		push.Attachment0, push.MaxForce, push.VectorVelocity = attachment, math.huge, way * 34 + Vector3.new(0, 22, 0)
		push.Parent = root
		task.delay(0.22, push.Destroy, push)
	end)
	local folder = workspace:WaitForChild("Beetles")
	folder.ChildAdded:Connect(build)
	for _, tag in folder:GetChildren() do build(tag) end
	RunService.RenderStepped:Connect(function(dt)
		local eye = workspace.CurrentCamera.CFrame.Position
		for tag, view in views do
			if (eye - tag:GetAttribute("From")).Magnitude < 260 then draw(view, dt) end
		end
	end)
end

return BeetleView
