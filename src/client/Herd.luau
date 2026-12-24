-- Draws your own herd in the Aphid Farm and keeps every aphid (wild ones too) breathing and wiggling.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local player = game:GetService("Players").LocalPlayer
local A = Config.Aphids

local Herd = {}
local mine = {} -- [slot] = { data, body, size, home, label, prompt, tickled }
local folder

local function pose(body, size, home, phase, wiggle)
	local t = os.clock() * 2.4 + phase
	local breath = math.sin(t) * 0.03 + math.sin(os.clock() * 38) * 0.06 * wiggle
	local s = size * Vector3.new(1 - breath * 0.6, 1 + breath, 1 - breath * 0.4)
	body.Size = s
	body.CFrame = home * CFrame.Angles(0, math.sin(t * 0.31) * 0.5, math.sin(t * 0.7) * 0.03 + math.sin(os.clock() * 30) * 0.12 * wiggle) * CFrame.new(0, s.Y / 2, 0)
end

local function remove(slot)
	if mine[slot] then mine[slot].body:Destroy() mine[slot] = nil end
end

local function add(slot, data, stall, milk)
	local def = A.Kinds[data.Kind]
	local template = ReplicatedStorage:WaitForChild("Characters"):WaitForChild(def.Model)
	local body = template:Clone()
	body.Name, body.Anchored, body.CanCollide, body.CanTouch, body.CanQuery = "MyAphid", true, false, false, false
	local size = template.Size * (def.Length / template.Size.Z)
	local bb = Hud.make("BillboardGui", { Size = UDim2.fromScale(7, 1.4), StudsOffset = Vector3.new(0, 3.4, 0), MaxDistance = 60, LightInfluence = 0 }, body)
	local label = Hud.label({ Size = UDim2.fromScale(1, 1), TextScaled = true, TextColor3 = Hud.AMBER }, bb)
	Hud.make("UIStroke", { Color = Hud.INK, Thickness = 2 }, label)
	local prompt = Hud.make("ProximityPrompt", { ObjectText = def.Title, ActionText = "Tickle for honeydew", HoldDuration = 0.5, MaxActivationDistance = 9, RequiresLineOfSight = false, Enabled = false }, body)
	local one = { data = data, body = body, size = size, home = stall.CFrame, label = label, prompt = prompt, tickled = 0 }
	prompt.Triggered:Connect(function()
		one.tickled = os.clock() + 0.9
		milk:FireServer(slot)
	end)
	body.Parent = folder
	mine[slot] = one
end

function Herd.start(remotes)
	local milk, drop = remotes:WaitForChild("Milk"), remotes:WaitForChild("DropAphid")
	folder = Instance.new("Folder")
	folder.Name = "MyHerd"
	folder.Parent = workspace
	local function dropIt() if player:GetAttribute("HoldingAphid") then drop:FireServer() end end
	local farm = workspace:WaitForChild("World"):WaitForChild("AphidFarm")
	local function refresh()
		local herd = HttpService:JSONDecode(player:GetAttribute("Herd") or "[]")
		for slot = 1, A.HerdSize do
			local data = herd[slot]
			if mine[slot] and (not data or data.Kind ~= mine[slot].data.Kind) then remove(slot) end
			if data and data.Stolen then remove(slot) data = nil end
			if data and mine[slot] then mine[slot].data = data end
			if data and not mine[slot] then add(slot, data, farm:WaitForChild("Stall" .. slot), milk) end
		end
	end
	player:GetAttributeChangedSignal("Herd"):Connect(refresh)
	refresh()

	local nextText = 0
	RunService.RenderStepped:Connect(function()
		local eye, now = workspace.CurrentCamera.CFrame.Position, os.clock()
		for slot, a in mine do
			if (eye - a.home.Position).Magnitude < 120 then
				pose(a.body, a.size, a.home, slot * 1.9, now < a.tickled and 1 or 0)
			end
		end
		local wild = workspace:FindFirstChild("WildAphids")
		for _, body in wild and wild:GetChildren() or {} do
			local home, size = body:GetAttribute("Home"), body:GetAttribute("FullSize")
			if home and size and (eye - home.Position).Magnitude < 160 then pose(body, size, home, home.Position.Y, 0) end
		end
		if now < nextText then return end
		nextText = now + 0.25
		local clock = workspace:GetServerTimeNow()
		for _, a in mine do
			local drops = Config.aphidDrops(a.data, clock)
			a.label.Text = drops > 0 and `{drops} honeydew` or "..."
			a.prompt.Enabled = drops > 0
		end
		Hud.feast((player:GetAttribute("FeastUntil") or 0) - clock)
	end)
	return dropIt
end

return Herd
