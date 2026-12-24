-- Aphids: wild ones sit in the big tree. Carry one home to the Aphid Farm, milk it for honeydew,
-- and spend honeydew on a feast that makes your ants work faster.
-- The herd is mirrored to the client in the player's "Herd" attribute (JSON); clients draw their own herd.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage.Shared.Config)
local A = Config.Aphids

local Aphids = {}
local herds = {} -- [player] = { { Kind = "Normal", Milked = os.time() }, ... }
local held = {} -- [player] = { kind, perch, body }
local wild -- folder in workspace
local api

local function newBody(kind)
	local def = A.Kinds[kind]
	local template = ReplicatedStorage.Characters:FindFirstChild(def.Model)
	local body = template and template:Clone() or Instance.new("Part")
	body.Name = "Aphid"
	body.Size = template and template.Size * (def.Length / template.Size.Z) or Vector3.new(2.4, 3, def.Length)
	body.CanCollide, body.CanTouch, body.CanQuery, body.Massless = false, false, false, true
	body:SetAttribute("FullSize", body.Size)
	return body
end

local function settle(perch) -- put a wild aphid on its perch
	if not perch.Parent or perch:GetAttribute("Busy") then return end
	perch:SetAttribute("Busy", true)
	local kind = perch:GetAttribute("Kind")
	local body = newBody(kind)
	body.Anchored = true
	body.CFrame = perch.CFrame * CFrame.new(0, body.Size.Y / 2, 0)
	body:SetAttribute("Home", perch.CFrame)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText, prompt.ActionText = A.Kinds[kind].Title, "Pick up"
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 0.3, 10, false
	prompt.Triggered:Connect(function(player) Aphids.pick(player, body, perch, kind) end)
	prompt.Parent = body
	body.Parent = wild
end

local function comeBack(perch, delay)
	task.delay(delay, function()
		perch:SetAttribute("Busy", nil)
		settle(perch)
	end)
end

local function mirror(player)
	player:SetAttribute("Herd", HttpService:JSONEncode(herds[player] or {}))
end

local function walk(player, speed)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.WalkSpeed = speed end
end

-- Stop holding the aphid. Returns what was held.
local function release(player)
	local h = held[player]
	if not h then return nil end
	held[player] = nil
	player:SetAttribute("HoldingAphid", nil)
	walk(player, A.WalkSpeed)
	return h
end

local function roomFor(player, kind)
	local herd = herds[player]
	if #herd < A.HerdSize then return true end
	if kind ~= "Rare" then return false end
	for i, a in herd do -- a rare one may take a normal one's place
		if a.Kind ~= "Rare" then return true, i end
	end
	return false
end

function Aphids.pick(player, body, perch, kind)
	local root = api.rootOf(player)
	local head = root and root.Parent:FindFirstChild("Head")
	if not head or not herds[player] or not body.Parent then return end
	if held[player] then api.notice:FireClient(player, "You can only carry one aphid at a time") return end
	if not roomFor(player, kind) then api.notice:FireClient(player, "Your Aphid Farm is full!") return end
	body:Destroy()
	local carried = newBody(kind)
	carried.Size *= A.CarryScale
	carried.Anchored = false
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = head, carried
	weld.C0 = CFrame.new(0, (head.Parent:GetAttribute("HeadTop") or head.Size.Y / 2) + carried.Size.Y / 2 + 0.15, 0.1)
	weld.Parent = carried
	carried.CFrame = head.CFrame * weld.C0
	carried.Parent = root.Parent
	held[player] = { kind = kind, perch = perch, body = carried }
	player:SetAttribute("HoldingAphid", kind)
	walk(player, A.CarrySpeed)
	api.notice:FireClient(player, kind == "Rare" and "A golden aphid! Carry it home!" or "Got one! Carry it to the Aphid Farm")
end

-- Let go: it runs off towards the tree and climbs back up
function Aphids.drop(player)
	local h = release(player)
	if not h then return end
	local from = h.body.Parent and h.body.Position
	h.body:Destroy()
	if from then
		local body = newBody(h.kind)
		local tree = Vector3.new(h.perch.Position.X, from.Y - 5, h.perch.Position.Z)
		local start = from - Vector3.yAxis * 5
		local way = tree - start
		way = way.Magnitude > 1 and way.Unit or Vector3.zAxis
		body.Anchored = true
		body.CFrame = CFrame.lookAlong(start, way)
		body.Parent = workspace
		TweenService:Create(body, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.lookAlong(start + way * 26, way), Transparency = 1 }):Play()
		task.delay(1.7, body.Destroy, body)
	end
	comeBack(h.perch, 5)
end

local function deliver(player)
	local h = held[player]
	local ok, replace = roomFor(player, h.kind)
	if not ok then return end
	release(player)
	h.body:Destroy()
	comeBack(h.perch, A.Kinds[h.kind].Respawn)
	local herd = herds[player]
	local new = { Kind = h.kind, Milked = 0 } -- arrives full of honeydew
	if replace then herd[replace] = new else table.insert(herd, new) end
	mirror(player)
	api.notice:FireClient(player, `Welcome to the farm! ({#herd} of {A.HerdSize} aphids)`)
end

local function atFarm(player)
	local root = api.rootOf(player)
	if not root then return nil end
	local d = root.Position - Config.World.Farm
	return Vector2.new(d.X, d.Z).Magnitude < A.FarmRadius and math.abs(d.Y) < 14 and root or nil
end

local function milk(player, slot)
	local a = type(slot) == "number" and herds[player] and herds[player][slot]
	local root = a and not a.Stolen and atFarm(player)
	if not root then return end
	local now = os.time()
	local drops = Config.aphidDrops(a, now)
	if drops < 1 then return end
	a.Milked = now
	mirror(player)
	player:SetAttribute("Honeydew", player:GetAttribute("Honeydew") + drops)
	api.gathered:FireClient(player, drops, root.Position + root.CFrame.LookVector * 4, Color3.fromRGB(255, 190, 60))
end

local function feast(player)
	if not player:GetAttribute("Loaded") then return end
	local have = player:GetAttribute("Honeydew")
	if player:GetAttribute("AntCount") == 0 then api.notice:FireClient(player, "Hatch an ant first, then throw it a feast") return end
	if have < A.FeastCost then api.notice:FireClient(player, `Need {A.FeastCost - have} more honeydew`) return end
	local now = workspace:GetServerTimeNow()
	local ends = math.max(player:GetAttribute("FeastUntil") or 0, now)
	if ends - now > A.FeastMax - A.FeastSeconds then api.notice:FireClient(player, "Your ants are stuffed! Let them work it off") return end
	player:SetAttribute("Honeydew", have - A.FeastCost)
	player:SetAttribute("FeastUntil", ends + A.FeastSeconds)
	api.notice:FireClient(player, "Honeydew feast! Your ants work twice as fast")
end

function Aphids.resetWalk(player) walk(player, held[player] and A.CarrySpeed or A.WalkSpeed) end

function Aphids.isFeasting(player)
	return (player:GetAttribute("FeastUntil") or 0) > workspace:GetServerTimeNow()
end

-- Safe to call again to start over
function Aphids.load(player, honeydew, saved)
	Aphids.drop(player)
	local herd = {}
	for i, a in saved or {} do
		if A.Kinds[a.Kind] and i <= A.HerdSize then table.insert(herd, { Kind = a.Kind, Milked = a.Milked or 0 }) end
	end
	herds[player] = herd
	player:SetAttribute("Honeydew", honeydew or 0)
	player:SetAttribute("FeastUntil", 0)
	mirror(player)
end

function Aphids.data(player) return herds[player] end

-- For raids: which aphid to go for, and whether a raider is running off with it
function Aphids.pickPrey(player)
	local options = {}
	for slot, a in herds[player] or {} do if not a.Stolen then table.insert(options, slot) end end
	if #options == 0 then return nil end
	local slot = options[math.random(#options)]
	return herds[player][slot], slot
end
function Aphids.setStolen(player, a, stolen)
	if not herds[player] or not table.find(herds[player], a) then return false end
	a.Stolen = stolen or nil
	mirror(player)
	return true
end
function Aphids.lose(player, a)
	local slot = herds[player] and table.find(herds[player], a)
	if slot then table.remove(herds[player], slot) mirror(player) end
end

function Aphids.remove(player)
	Aphids.drop(player)
	herds[player] = nil
end

function Aphids.start(serverApi, milkRemote, dropRemote)
	api = serverApi
	wild = Instance.new("Folder")
	wild.Name = "WildAphids"
	wild.Parent = workspace
	milkRemote.OnServerEvent:Connect(milk)
	dropRemote.OnServerEvent:Connect(Aphids.drop)
	task.spawn(function()
		local world = workspace:WaitForChild("World")
		for _, p in world:WaitForChild("AphidTree"):GetChildren() do
			if p.Name == "Perch" then settle(p) end
		end
		world:WaitForChild("Stations"):WaitForChild("Feast"):WaitForChild("Base"):WaitForChild("Prompt").Triggered:Connect(feast)
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			for player in held do
				if not api.rootOf(player) then Aphids.drop(player) -- fell asleep, left or reset
				elseif atFarm(player) then deliver(player) end
			end
		end
	end)
	Players.PlayerRemoving:Connect(Aphids.drop)
end

return Aphids
