-- Each player's squad: hatching, stat bonuses and automatic gathering.
-- Squad data lives in player.Ants (one Configuration per ant), so every client can draw every squad.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Fields = require(script.Parent.Fields)

local Ants = {}
local squads = {} -- [player] = { [id] = { def, folder, nextAt } }
local hatching = {}
local nextId = 0
local rng = Random.new()

local defs, rank, totalWeight = {}, {}, 0
for i, def in Config.Ants do
	defs[def.Name], rank[def.Name] = def, i
	totalWeight += def.Chance
end

local function roll(list, total)
	local r = rng:NextNumber(0, total)
	for _, entry in list do
		r -= entry.Chance
		if r <= 0 then return defs[entry.Name] end
	end
	return defs[list[1].Name]
end

local function count(player)
	local n = 0
	for _ in squads[player] do n += 1 end
	return n
end

local function addAnt(player, def)
	nextId += 1
	local c = Instance.new("Configuration")
	c.Name = tostring(nextId)
	c:SetAttribute("Type", def.Name)
	squads[player][nextId] = { def = def, folder = c, nextAt = os.clock() + 2 }
	c.Parent = player.Ants
end

local function refresh(player, api)
	local bonus = 0
	for _, ant in squads[player] do bonus += ant.def.BellyBonus or 0 end
	player:SetAttribute("AntCount", count(player))
	player:SetAttribute("BellyBonus", bonus)
	player:SetAttribute("EggCost", Config.eggCost(player:GetAttribute("EggsHatched")))
	player:SetAttribute("RoyalCost", Config.royalCost(player:GetAttribute("RoyalHatched")))
	api.refreshStats(player)
end

-- saved: list of ant names. Safe to call again to replace the whole squad.
function Ants.setup(player, api, saved, eggs, royals)
	for _, ant in squads[player] or {} do ant.folder:Destroy() end
	squads[player], hatching[player] = {}, nil
	if not player:FindFirstChild("Ants") then
		local folder = Instance.new("Folder")
		folder.Name = "Ants"
		folder.Parent = player
	end
	player:SetAttribute("EggsHatched", eggs or 0)
	player:SetAttribute("RoyalHatched", royals or 0)
	for i, name in saved or {} do
		if defs[name] and i <= Config.MaxAnts then addAnt(player, defs[name]) end
	end
	if Config.TestSquad and RunService:IsStudio() then
		for _, def in Config.Ants do addAnt(player, def) end
	end
	refresh(player, api)
end

function Ants.list(player)
	local ids, names = {}, {}
	for id in squads[player] or {} do table.insert(ids, id) end
	table.sort(ids)
	for _, id in ids do table.insert(names, squads[player][id].def.Name) end
	return names
end

function Ants.remove(player)
	squads[player], hatching[player] = nil, nil
end

-- Makes room when the squad is full. Returns whether the new ant joins, and a note for the hatch card.
local function makeRoom(player, def)
	if count(player) < Config.MaxAnts then return true, nil end
	local weakest
	for id, ant in squads[player] do
		if not weakest or rank[ant.def.Name] < rank[squads[player][weakest].def.Name] then weakest = id end
	end
	local old = squads[player][weakest]
	if rank[def.Name] <= rank[old.def.Name] then return false, nil end
	old.folder:Destroy()
	squads[player][weakest] = nil
	return true, `Replaced your {old.def.Name}`
end

local function reveal(player, api, def, note, join)
	hatching[player] = true
	api.hatched:FireClient(player, def.Name, note)
	local squad = squads[player]
	task.delay(Config.HatchTime, function()
		if not squad or squads[player] ~= squad then return end -- left, or started over
		hatching[player] = nil
		if join then addAnt(player, def) end
		refresh(player, api)
	end)
	refresh(player, api)
end

-- A gift: "Royal" rolls the royal egg, anything else is that exact ant
function Ants.give(player, kind, api)
	while hatching[player] do task.wait(0.1) end -- let the current egg finish first
	if not squads[player] then return end
	local def = if kind == "Royal" then roll(Config.RoyalEgg, 100) else defs[kind]
	local join, note = makeRoom(player, def)
	if not join then
		note = "Squad is full of better ants. 100 gems instead"
		player:SetAttribute("Gems", player:GetAttribute("Gems") + 100)
	end
	reveal(player, api, def, note, join)
end

local function hatch(player, api, royal)
	if hatching[player] or not squads[player] then return end
	local currency, counter = royal and "Gems" or "Food", royal and "RoyalHatched" or "EggsHatched"
	local cost, have = player:GetAttribute(royal and "RoyalCost" or "EggCost"), player:GetAttribute(currency)
	if have < cost then
		api.notice:FireClient(player, `Need {cost - have} more {currency:lower()} for {royal and "a royal" or "an"} egg`)
		return
	end
	player:SetAttribute(currency, have - cost)
	player:SetAttribute(counter, player:GetAttribute(counter) + 1)

	local def = if royal then roll(Config.RoyalEgg, 100) else roll(Config.Ants, totalWeight)
	local join, note = makeRoom(player, def)
	if not join then
		local refund = math.floor(cost / 2)
		player:SetAttribute(currency, player:GetAttribute(currency) + refund)
		note = `Squad is full of better ants. {refund} {currency:lower()} back`
	end
	reveal(player, api, def, note, join)
	api.quest(player, "Hatch", 1)
end

local function work(player, id, ant, root, api)
	local node, field = Fields.pick(root.Position, Config.AntReach, player:GetAttribute("AntCount") or 0)
	if not node then return end
	ant.nextAt = os.clock() + ant.def.Interval * rng:NextNumber(0.9, 1.1) / (api.isFeasting(player) and Config.Aphids.FeastSpeed or 1)
	api.antWork:FireAllClients(player.UserId, id, node.pos)
	task.delay(Config.AntTravel, function()
		if not squads[player] or not squads[player][id] then return end
		local room = player:GetAttribute("Belly") - player:GetAttribute("Carry")
		if room <= 0 or not Fields.eat(node) then return end
		local gain = field.Value * ant.def.Power * (ant.def.Favorite == field.Name and 2 or 1)
		gain = math.min(gain, room)
		api.setCarry(player, player:GetAttribute("Carry") + gain, field.Name)
		api.gathered:FireClient(player, gain, node.pos, node.part.Color)
		api.quest(player, "Gather", gain, field.Name)
	end)
end

local function fight(player, id, ant, foe, pos, api)
	ant.nextAt = os.clock() + ant.def.Interval * rng:NextNumber(0.9, 1.1) / (api.isFeasting(player) and Config.Aphids.FeastSpeed or 1)
	local side = rng:NextNumber(0, math.pi * 2)
	api.antWork:FireAllClients(player.UserId, id, pos + Vector3.new(math.cos(side), 0, math.sin(side)) * (foe.spread or 3.5) + Vector3.new(0, 0.8, 0))
	task.delay(Config.AntTravel * 0.6, function()
		if squads[player] and squads[player][id] then api.hitFoe(player, foe, ant.def.Fight) end
	end)
end

local function oddsBoard(board, title, entries, total)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
	gui.LightInfluence = 0
	local list = Instance.new("UIListLayout")
	list.Parent = gui
	local function row(text, color)
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency = UDim2.fromScale(1, 1 / (#entries + 1)), 1
		t.FontFace, t.TextScaled, t.Text, t.TextColor3 = Font.fromEnum(Enum.Font.FredokaOne), true, text, color
		local pad = Instance.new("UIPadding")
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
		pad.Parent = t
		t.Parent = gui
	end
	row(title, Color3.fromRGB(255, 243, 219))
	for _, entry in entries do
		row(string.format("%s  %g%%", entry.Name, entry.Chance / total * 100), Config.Rarity[defs[entry.Name].Rarity])
	end
	gui.Parent = board
end

-- api: rootOf, setCarry, refreshStats, notice, hatched, antWork, gathered
function Ants.start(api)
	task.spawn(function()
		local stations = workspace:WaitForChild("World"):WaitForChild("Stations")
		local nest, royal = stations:WaitForChild("Nest"), stations:WaitForChild("RoyalNest")
		oddsBoard(nest:WaitForChild("OddsBoard"), "Hatch chances", Config.Ants, totalWeight)
		oddsBoard(royal:WaitForChild("OddsBoard"), "Royal egg chances", Config.RoyalEgg, 100)
		royal:WaitForChild("Base"):WaitForChild("Prompt").Triggered:Connect(function(player) hatch(player, api, true) end)
		nest:WaitForChild("Base"):WaitForChild("Prompt").Triggered:Connect(function(player) hatch(player, api) end)
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local now = os.clock()
			for player, squad in squads do
				local root = api.rootOf(player)
				local foe, foePos
				if root then foe, foePos = api.foeOf(player, root) end
				local hungry = (player:GetAttribute("Carry") or 0) < (player:GetAttribute("Belly") or 0)
				if root and (foe or hungry) then
					for id, ant in squad do
						if now < ant.nextAt then continue end
						if foe then fight(player, id, ant, foe, foePos, api) else work(player, id, ant, root, api) end
					end
				end
			end
		end
	end)
end

return Ants
