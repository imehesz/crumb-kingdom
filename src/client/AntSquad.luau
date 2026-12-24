-- Draws every player's ants. They march along the scent trail their owner leaves behind.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local AntModel = require(Shared:WaitForChild("AntModel"))

local AntSquad = {}
local defs = {}
for _, def in Config.Ants do defs[def.Name] = def end

local FIRST, GAP, STEP = 5, 3.2, 0.8 -- studs behind the owner, between ants, between trail points
local GATHER_AFTER = 0.35 -- seconds of standing still before the ants gather round
local TRAIL_MAX = math.ceil((FIRST + GAP * (Config.MaxAnts + 1)) / STEP)
local squads = {} -- [player] = { ants = { [id] = ant }, order = { ant }, trail = { Vector3 } }

local holder = Instance.new("Folder")
holder.Name = "AntSquads"
holder.Parent = workspace

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include

local function reorder(squad)
	squad.order = {}
	for _, ant in squad.ants do table.insert(squad.order, ant) end
	table.sort(squad.order, function(a, b) return a.id < b.id end)
end

local function track(player)
	local squad = { ants = {}, order = {}, trail = {} }
	squads[player] = squad
	local folder = player:WaitForChild("Ants", 300)
	if not folder or squads[player] ~= squad then return end
	local function add(c)
		local def, id = defs[c:GetAttribute("Type")], tonumber(c.Name)
		if not def or squad.ants[id] then return end
		local body = AntModel.new(def)
		squad.ants[id] = { id = id, body = body, phase = id * 1.7, yaw = 0, bornAt = os.clock() }
		reorder(squad)
	end
	folder.ChildAdded:Connect(add)
	folder.ChildRemoved:Connect(function(c)
		local id = tonumber(c.Name)
		local ant = squad.ants[id]
		if ant then
			ant.body.model:Destroy()
			squad.ants[id] = nil
			reorder(squad)
		end
	end)
	for _, c in folder:GetChildren() do add(c) end
end

local function untrack(player)
	local squad = squads[player]
	if squad then
		for _, ant in squad.ants do ant.body.model:Destroy() end
		squads[player] = nil
	end
end

local function groundUnder(root)
	ray.FilterDescendantsInstances = { workspace.Terrain, workspace:FindFirstChild("World") }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -30, 0), ray)
	return hit and hit.Position or root.Position - Vector3.new(0, 3, 0)
end

-- newest point is last
local function updateTrail(squad, root)
	local trail, foot = squad.trail, groundUnder(root)
	local last = trail[#trail]
	if last and (foot - last).Magnitude > 40 then -- respawned or teleported
		table.clear(trail)
		for _, ant in squad.ants do ant.pos = nil end
		last = nil
	end
	if not last or (foot - last).Magnitude >= STEP then
		table.insert(trail, foot)
		if #trail > TRAIL_MAX then table.remove(trail, 1) end
	end
end

-- Spots around the owner's feet, kept inside tunnel walls. Each ant takes the free spot nearest to it.
local function pickSpots(squad, root)
	local foot, n = groundUnder(root), #squad.order
	local inner = n > 7 and 5 or n
	local spots = {}
	ray.FilterDescendantsInstances = { workspace.Terrain }
	for i = 1, n do
		local outer = i > inner
		local count = outer and n - inner or inner
		local angle = ((outer and i - inner or i) + 0.25 * math.sin(i * 5)) * 2 * math.pi / count
		local radius = (outer and 10.5 or math.max(5.5, inner * 0.95)) + 0.6 * math.sin(i * 9)
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local wall = workspace:Raycast(root.Position, dir * (radius + 2), ray)
		if wall then radius = math.max(2.5, wall.Distance - 2) end
		local ground = workspace:Raycast(root.Position + dir * radius, Vector3.new(0, -12, 0), ray)
		spots[i] = ground and ground.Position or foot + dir * 2.5
	end
	for _, ant in squad.order do
		local from, best = ant.pos or foot, nil
		for k, spot in spots do
			if not best or (spot - from).Magnitude < (spots[best] - from).Magnitude then best = k end
		end
		ant.spot = spots[best]
		table.remove(spots, best)
	end
	squad.spotFor = squad.order
end

-- true once the owner has stood still for a moment
local function updateGather(squad, root)
	local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local now = os.clock()
	if speed > 2 or not squad.stillSince then
		if squad.gathered then squad.leftAt = now end
		squad.stillSince, squad.gathered = now, false
	elseif now - squad.stillSince > GATHER_AFTER and (not squad.gathered or squad.spotFor ~= squad.order) then
		squad.gathered = true
		pickSpots(squad, root)
	end
	return squad.gathered
end

local function step(dt)
	local parts, frames = {}, {}
	local camera = workspace.CurrentCamera.CFrame.Position
	for player, squad in squads do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local visible = root ~= nil and (root.Position - camera).Magnitude < 220
		local gathered = false
		if visible then
			updateTrail(squad, root)
			gathered = updateGather(squad, root)
		end
		local regroup = squad.leftAt and os.clock() - squad.leftAt < 1.2
		local trail = squad.trail
		for i, ant in squad.order do
			local model = ant.body.model
			if not visible or #trail == 0 then
				if model.Parent then model.Parent = nil end
				ant.pos = nil
				continue
			end
			local working = ant.work and os.clock() < ant.work.untilTime
			local target
			if working then
				target = ant.work.pos
			else
				ant.work = nil
			end
			local resting = gathered and not working and ant.spot ~= nil
			if resting then
				target = ant.spot
			elseif not working then
				local index = #trail - math.floor((FIRST + GAP * (i - 1)) / STEP)
				target = trail[math.max(index, 1)]
				-- zigzag a little so the line looks alive, and fan out where the trail is still short
				local side = (i % 2 == 0 and 1 or -1) * (index < 1 and 1.5 + i * 0.6 or 0.7)
				target += Vector3.new(math.cos(i * 2.4) * side, 0, math.sin(i * 2.4) * side)
			end
			ant.pos = ant.pos or target
			local delta = target - ant.pos
			local move = delta * (1 - math.exp(-dt * (resting and 4 or 7)))
			local cap = (working and 48 or resting and 22 or regroup and 38 or 60) * dt
			if move.Magnitude > cap then move = move.Unit * cap end
			ant.pos += move
			local toOwner = (root.Position - ant.pos) * Vector3.new(1, 0, 1)
			if resting and toOwner.Magnitude < 2.4 and toOwner.Magnitude > 0.01 then -- walk around the owner, not through
				ant.pos -= toOwner.Unit * (2.4 - toOwner.Magnitude)
			end
			local speed = move.Magnitude / math.max(dt, 1e-3)
			local flat = move * Vector3.new(1, 0, 1)
			local face = speed > 1.5 and flat or resting and toOwner -- once settled, look at the owner
			if face and face.Magnitude > 1e-3 then
				local want = math.atan2(-face.X, -face.Z)
				local diff = (want - ant.yaw + math.pi) % (2 * math.pi) - math.pi
				ant.yaw += diff * (1 - math.exp(-dt * (face == flat and 10 or 4)))
			end
			ant.phase += dt * math.clamp(speed, 0, 40) * 0.9
			local munch = working and delta.Magnitude < 2 and math.abs(math.sin(os.clock() * 16)) * 0.3 or 0
			local cf = CFrame.new(ant.pos) * CFrame.Angles(0, ant.yaw, 0) * CFrame.Angles(-munch, 0, 0)
			if not model.Parent then model.Parent = holder end
			local p, f = ant.body:pose(cf, ant.phase, math.clamp(speed / 8, 0, 1))
			table.move(p, 1, #p, #parts + 1, parts)
			table.move(f, 1, #f, #frames + 1, frames)
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
end

function AntSquad.start(antWork)
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(untrack)
	for _, p in Players:GetPlayers() do task.spawn(track, p) end
	antWork.OnClientEvent:Connect(function(userId, id, pos)
		local player = Players:GetPlayerByUserId(userId)
		local ant = player and squads[player] and squads[player].ants[id]
		if ant then ant.work = { pos = pos - Vector3.new(0, 0.8, 0), untilTime = os.clock() + Config.AntTravel + 0.4 } end
	end)
	RunService.RenderStepped:Connect(step)
end

return AntSquad
