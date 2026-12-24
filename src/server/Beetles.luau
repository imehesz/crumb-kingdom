-- Beetles guard the better food fields: they wander, warn, charge, then sit dizzy for a moment.
-- Where a beetle is follows from its attributes (From, To, Start, Finish), so clients can draw it smoothly.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local B = Config.Beetles

local Beetles = {}
local all = {} -- { def, field, tag, state, from, to, start, finish, health, hits, struck, ... }
local foes = {} -- [player] = the beetle this player's ants should fight
local rng = Random.new()
local FLAT = Vector3.new(1, 0, 1)
local api

local function clock() return workspace:GetServerTimeNow() end

local function where(b)
	return b.from:Lerp(b.to, math.clamp((clock() - b.start) / math.max(b.finish - b.start, 0.01), 0, 1))
end

local function go(b, state, to, seconds, face)
	b.from = where(b)
	b.state, b.to, b.start = state, to or b.from, clock()
	b.finish = b.start + seconds
	b.face = face or b.face
	for key, value in { State = state, From = b.from, To = b.to, Start = b.start, Finish = b.finish, Face = b.face } do
		b.tag:SetAttribute(key, value)
	end
end

local function setHealth(b, health)
	b.health = health
	b.tag:SetAttribute("Health", health)
end

local function mayFight(player, b)
	return (player:GetAttribute("AntCount") or 0) >= b.field.Ants
end

-- The closest player standing in this beetle's field
local function prey(b, reach)
	local pos, best, near = where(b), nil, reach
	for _, player in Players:GetPlayers() do
		local root = mayFight(player, b) and api.rootOf(player)
		if root and math.abs(root.Position.Y - pos.Y) < 14 and ((root.Position - b.field.Center) * FLAT).Magnitude < b.field.Radius + 8 then
			local d = ((root.Position - pos) * FLAT).Magnitude
			if d < near then best, near = player, d end
		end
	end
	return best
end

local function hurt(player, b)
	local root = api.rootOf(player)
	if not root then return end
	local hum = root.Parent:FindFirstChildOfClass("Humanoid")
	hum:TakeDamage(b.def.Damage)
	api.hurt:FireClient(player, b.face)
	foes[player] = b
	if hum.Health <= 0 then
		api.setCarry(player, math.floor((player:GetAttribute("Carry") or 0) / 2))
		api.notice:FireClient(player, "Knocked out! You dropped half the food in your belly")
	end
end

local function rest(b) go(b, "rest", nil, rng:NextNumber(1.2, 3)) end

local function revive(b)
	b.hits, b.lastHit = {}, 0
	setHealth(b, b.def.Health)
	local a = rng:NextNumber(0, math.pi * 2)
	b.from = b.field.Center + Vector3.new(math.cos(a), 0, math.sin(a)) * 8
	b.to, b.start, b.finish = b.from, 0, 1
	rest(b)
end

local function nextMove(b)
	local pos = where(b)
	if b.state == "warn" then
		local root = b.target and b.target.Parent and api.rootOf(b.target)
		local way = root and (root.Position - pos) * FLAT or b.face
		way = way.Magnitude > 0.5 and way.Unit or b.face
		-- charge past the player, but never out of the field
		local goal = pos + way * B.ChargeLength
		local out = (goal - b.field.Center) * FLAT
		if out.Magnitude > b.field.Radius + 6 then goal = b.field.Center + out.Unit * (b.field.Radius + 6) end
		b.struck = {}
		go(b, "charge", goal, math.max((goal - pos).Magnitude, 4) / B.ChargeSpeed, way)
	elseif b.state == "charge" then
		go(b, "dizzy", nil, B.Dizzy)
	elseif b.state == "rest" then
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, b.field.Radius * 0.7)
		local goal = b.field.Center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local way = goal - pos
		if way.Magnitude < 3 then rest(b) else go(b, "walk", goal, way.Magnitude / B.WalkSpeed, way.Unit) end
	else
		rest(b)
	end
end

local function step()
	local now = clock()
	for _, b in all do
		if b.state == "dead" then
			if now >= b.finish then revive(b) end
			continue
		end
		if b.state == "charge" then
			local pos = where(b)
			for _, player in Players:GetPlayers() do
				local root = not b.struck[player] and mayFight(player, b) and api.rootOf(player)
				if root and ((root.Position - pos) * FLAT).Magnitude < b.def.Length * 0.5 + 1.5 and math.abs(root.Position.Y - pos.Y) < 6 then
					b.struck[player] = true
					hurt(player, b)
				end
			end
		elseif b.state == "walk" or b.state == "rest" then
			local angry = now - b.lastHit < 6
			local target = prey(b, angry and 60 or B.Sight)
			if target then
				local way = (api.rootOf(target).Position - where(b)) * FLAT
				b.target = target
				go(b, "warn", where(b), B.Warning, way.Magnitude > 0.5 and way.Unit or b.face)
			elseif b.health < b.def.Health and now - b.lastHit > 12 then
				b.hits = {}
				setHealth(b, b.def.Health)
			end
		end
		if now >= b.finish then nextMove(b) end
	end
end

local function defeat(b)
	local pos = where(b)
	go(b, "dead", pos, B.Respawn)
	for player in b.hits do
		if player.Parent and player:GetAttribute("Loaded") then
			local gems = rng:NextNumber() < B.GemChance and b.def.Gems or 0
			player:SetAttribute("Food", player:GetAttribute("Food") + b.def.Food)
			player:SetAttribute("Gems", player:GetAttribute("Gems") + gems)
			api.gathered:FireClient(player, b.def.Food, pos + Vector3.new(0, 4, 0), Color3.fromRGB(255, 176, 40))
			api.notice:FireClient(player, `Beetle beaten! +{b.def.Food} food` .. (gems > 0 and ` and +{gems} gems` or ""))
		end
	end
	for player, foe in foes do if foe == b then foes[player] = nil end end
end

function Beetles.hit(player, b, damage)
	if b.state == "dead" then return end
	b.lastHit = clock()
	b.hits[player] = true
	foes[player] = b
	setHealth(b, math.max(b.health - damage, 0))
	if b.health <= 0 then defeat(b) end
end

-- The beetle a bite at `pos` would land on
function Beetles.near(player, pos)
	for _, b in all do
		if b.state ~= "dead" and mayFight(player, b) and math.abs(pos.Y - where(b).Y) < 9
			and ((pos - where(b)) * FLAT).Magnitude < b.def.Length * 0.5 + B.BiteReach then return b end
	end
	return nil
end

-- The beetle this player's ants fight, and where it is
function Beetles.foe(player, root)
	local b = foes[player]
	if not b then return nil end
	local pos = where(b)
	if b.state == "dead" or not mayFight(player, b) or (root.Position - pos).Magnitude > 45 or clock() - b.lastHit > 8 and b.target ~= player then
		foes[player] = nil
		return nil
	end
	return b, pos
end

function Beetles.remove(player)
	foes[player] = nil
	for _, b in all do
		b.hits[player] = nil
		if b.target == player then b.target = nil end
	end
end

function Beetles.start(serverApi)
	api = serverApi
	local folder = Instance.new("Folder")
	folder.Name = "Beetles"
	for i, def in B.Guards do
		local tag = Instance.new("Configuration")
		tag.Name = "Beetle" .. i
		tag:SetAttribute("Length", def.Length)
		tag:SetAttribute("MaxHealth", def.Health)
		local field
		for _, f in Config.Fields do if f.Name == def.Field then field = f end end
		local b = { def = def, field = field, tag = tag, face = Vector3.zAxis, struck = {} }
		revive(b)
		tag.Parent = folder
		table.insert(all, b)
	end
	folder.Parent = workspace
	RunService.Heartbeat:Connect(step)
end

return Beetles
