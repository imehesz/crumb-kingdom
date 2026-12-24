-- The spider boss sleeps on its web in the garden corner. Every attack shows a circle on the ground first.
-- Like the beetles, where it is follows from its attributes, so the clients can draw it smoothly.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local S = Config.Spider

local Spider = {}
local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()
local api
local tag = Instance.new("Configuration")
local boss = { spider = true, spread = 8, state = "sleep", from = S.Center, to = S.Center, start = 0, finish = 0, face = S.Front, health = S.Health, hits = {}, turn = 0, seen = 0 }
local webbed = {} -- [player] = until when

local function clock() return workspace:GetServerTimeNow() end

local function where()
	return boss.from:Lerp(boss.to, math.clamp((clock() - boss.start) / math.max(boss.finish - boss.start, 0.01), 0, 1))
end

local function go(state, seconds, to, face)
	boss.from = where()
	boss.state, boss.to, boss.start = state, to or boss.from, clock()
	boss.finish = boss.start + seconds
	boss.face = face or boss.face
	for key, value in { State = state, From = boss.from, To = boss.to, Start = boss.start, Finish = boss.finish, Face = boss.face } do
		tag:SetAttribute(key, value)
	end
end

local function setHealth(health, max)
	boss.health = health
	if max then tag:SetAttribute("MaxHealth", max) end
	tag:SetAttribute("Health", health)
end

local function leash(pos, radius)
	local out = (pos - S.Center) * FLAT
	if out.Magnitude > radius then out = out.Unit * radius end
	return S.Center + out
end

local function visitors(radius)
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = player:GetAttribute("Loaded") and api.rootOf(player)
		if root and math.abs(root.Position.Y - S.Center.Y) < 30 and ((root.Position - S.Center) * FLAT).Magnitude < radius then
			table.insert(list, { player = player, root = root })
		end
	end
	return list
end

local function closest()
	local pos, best, near = where(), nil, math.huge
	for _, v in visitors(S.Edge) do
		local d = ((v.root.Position - pos) * FLAT).Magnitude
		if d < near then best, near = v, d end
	end
	return best, near
end

local function towards(root)
	local way = (root.Position - where()) * FLAT
	return way.Magnitude > 0.5 and way.Unit or boss.face
end

local function hurt(player, root, damage, way)
	local hum = root.Parent:FindFirstChildOfClass("Humanoid")
	hum:TakeDamage(damage)
	api.hurt:FireClient(player, way)
	if hum.Health <= 0 then
		api.setCarry(player, math.floor((player:GetAttribute("Carry") or 0) / 2))
		api.notice:FireClient(player, "Knocked out! You dropped half the food in your belly")
	end
end

-- Only players she can reach may hurt her
local function inLair(pos) return ((pos - S.Center) * FLAT).Magnitude < S.Edge end

local function angry() return boss.health <= tag:GetAttribute("MaxHealth") * S.AngryBelow end

local function sleep()
	boss.hits = {}
	setHealth(S.Health, S.Health)
	go("sleep", 0, S.Center, S.Front)
end

local function wake()
	local health = S.Health
	for _, v in visitors(S.Radius + 12) do
		health += v.player:GetAttribute("Jaws") * S.HealthPerJaw + v.player:GetAttribute("AntCount") * S.HealthPerAnt
		api.notice:FireClient(v.player, "You woke the Spider!")
	end
	boss.hits, boss.turn, boss.seen = {}, 0, clock()
	setHealth(health, health)
	go("wake", 1.5)
end

local function catch(player)
	local root = api.rootOf(player)
	local hum = root and root.Parent:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local till = clock() + S.WebSeconds
	webbed[player] = till
	hum.WalkSpeed = S.WebSpeed
	api.notice:FireClient(player, "Stuck in web!")
	task.delay(S.WebSeconds, function()
		if webbed[player] ~= till then return end
		webbed[player] = nil
		api.resetWalk(player)
	end)
end

-- Spits at where the player is heading; when angry also to both sides
local function spit(target)
	local root = target.root
	local aim = root.Position + root.AssemblyLinearVelocity * FLAT * 0.35
	aim = Vector3.new(aim.X, S.Center.Y, aim.Z)
	local way = towards(root)
	local side = Vector3.new(-way.Z, 0, way.X) * (S.WebRadius * 2.2)
	local spots = angry() and { aim, aim + side, aim - side } or { aim }
	go("web", S.WebWarning + 0.4, nil, way)
	local from = where()
	api.spiderFx:FireAllClients("web", spots, S.WebWarning, S.WebRadius, from)
	task.delay(S.WebWarning, function()
		if boss.state == "dead" then return end
		for _, v in visitors(S.Radius + 30) do
			for _, p in spots do
				if ((v.root.Position - p) * FLAT).Magnitude < S.WebRadius and v.root.Position.Y - p.Y < 6 then catch(v.player) break end
			end
		end
	end)
end

local function nextMove()
	local state = boss.state
	if state == "crouch" then
		go("leap", S.LeapSeconds, boss.goal)
		return
	elseif state == "leap" then
		for _, v in visitors(S.Radius + 30) do
			local way = (v.root.Position - boss.to) * FLAT
			if way.Magnitude < S.PounceRadius and v.root.Position.Y - boss.to.Y < 9 then
				hurt(v.player, v.root, S.PounceDamage, way.Magnitude > 0.5 and way.Unit or boss.face)
			end
		end
		go("dizzy", angry() and S.Dizzy * 0.75 or S.Dizzy)
		return
	end
	local target, distance = closest()
	if not target then
		if clock() - boss.seen > S.Patience then
			if (where() - S.Center).Magnitude > 2 then
				local way = (S.Center - where()) * FLAT
				go("walk", way.Magnitude / S.WalkSpeed, S.Center, way.Unit)
			else
				sleep()
			end
		else
			go("rest", 0.5)
		end
		return
	end
	boss.seen = clock()
	if (state == "dizzy" or state == "wake") and distance > 14 or distance > 34 and state ~= "walk" then -- stalk a little
		local way = towards(target.root)
		local goal = leash(where() + way * math.min(distance - 10, 12), S.Radius - 4)
		go("walk", math.max((goal - where()).Magnitude, 1) / S.WalkSpeed, goal, way)
		return
	end
	boss.turn += 1
	if boss.turn % 2 == 1 then
		spit(target)
	else
		local p = target.root.Position
		local warning = S.PounceWarning * (angry() and 0.8 or 1)
		boss.goal = leash(Vector3.new(p.X, S.Center.Y, p.Z), S.Edge - 4)
		go("crouch", warning, nil, towards(target.root))
		api.spiderFx:FireAllClients("pounce", { boss.goal }, warning + S.LeapSeconds, S.PounceRadius)
	end
end

local function step()
	if boss.state == "sleep" then
		if #visitors(S.WakeRadius) > 0 then wake() end
	elseif clock() >= boss.finish then
		if boss.state == "dead" then
			boss.from, boss.to = S.Center, S.Center
			sleep()
		else
			nextMove()
		end
	end
end

local function defeat()
	local pos = where()
	go("dead", S.Respawn)
	for player in boss.hits do
		if not player.Parent or not player:GetAttribute("Loaded") then continue end
		player:SetAttribute("Food", player:GetAttribute("Food") + S.Food)
		player:SetAttribute("Gems", player:GetAttribute("Gems") + S.Gems)
		api.gathered:FireClient(player, S.Food, pos + Vector3.new(0, 8, 0), Color3.fromRGB(255, 176, 40))
		api.notice:FireClient(player, `You beat the Spider! +{S.Food} food and +{S.Gems} gems`)
		local wins = (player:GetAttribute("SpiderWins") or 0) + 1
		player:SetAttribute("SpiderWins", wins)
		if wins == 1 then
			task.delay(2.5, function()
				if not player.Parent then return end
				api.notice:FireClient(player, "One of her cocoons is moving... it's a Royal Egg!")
				task.wait(2)
				api.giveAnt(player, "Royal")
			end)
		end
	end
end

function Spider.hit(player, _, damage)
	if boss.state == "dead" or boss.state == "sleep" then return end
	if boss.state == "dizzy" then damage *= 2 end
	boss.hits[player] = true
	setHealth(math.max(boss.health - damage, 0))
	if boss.health <= 0 then defeat() end
end

function Spider.near(_, pos)
	if boss.state == "dead" or boss.state == "sleep" or boss.state == "leap" or not inLair(pos) then return nil end
	local p = where()
	return math.abs(pos.Y - p.Y) < 14 and ((pos - p) * FLAT).Magnitude < S.Length * 0.5 + S.BiteReach and boss or nil
end

-- Ants join in as soon as it is awake and their player is around
function Spider.foe(_, root)
	if boss.state == "dead" or boss.state == "sleep" or boss.state == "leap" or not inLair(root.Position) then return nil end
	local p = where()
	if (root.Position - p).Magnitude < 40 then return boss, p end
	return nil
end

function Spider.remove(player)
	boss.hits[player], webbed[player] = nil, nil
end

function Spider.start(serverApi)
	api = serverApi
	tag.Name = "Spider"
	sleep()
	tag.Parent = workspace
	RunService.Heartbeat:Connect(step)
end

return Spider
