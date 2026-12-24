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

local function roll()
	local r = rng:NextNumber(0, totalWeight)
	for _, def in Config.Ants do
		r -= def.Chance
		if r <= 0 then return def end
	end
	return Config.Ants[1]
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
	api.refreshStats(player)
end

function Ants.setup(player, api)
	squads[player] = {}
	local folder = Instance.new("Folder")
	folder.Name = "Ants"
	folder.Parent = player
	player:SetAttribute("EggsHatched", 0)
	if Config.TestSquad and RunService:IsStudio() then
		for _, def in Config.Ants do addAnt(player, def) end
	end
	refresh(player, api)
end

function Ants.remove(player)
	squads[player], hatching[player] = nil, nil
end

local function hatch(player, api)
	if hatching[player] or not squads[player] then return end
	local cost, food = player:GetAttribute("EggCost"), player:GetAttribute("Food")
	if food < cost then
		api.notice:FireClient(player, `Need {cost - food} more food for an egg`)
		return
	end
	hatching[player] = true
	player:SetAttribute("Food", food - cost)
	player:SetAttribute("EggsHatched", player:GetAttribute("EggsHatched") + 1)

	local def = roll()
	local note, join = nil, true
	if count(player) >= Config.MaxAnts then
		local weakest
		for id, ant in squads[player] do
			if not weakest or rank[ant.def.Name] < rank[squads[player][weakest].def.Name] then weakest = id end
		end
		local old = squads[player][weakest]
		if rank[def.Name] > rank[old.def.Name] then
			old.folder:Destroy()
			squads[player][weakest] = nil
			note = `Replaced your {old.def.Name}`
		else
			local refund = math.floor(cost / 2)
			player:SetAttribute("Food", player:GetAttribute("Food") + refund)
			note, join = `Squad is full of better ants. {refund} food back`, false
		end
	end
	api.hatched:FireClient(player, def.Name, note)
	task.delay(Config.HatchTime, function()
		hatching[player] = nil
		if not squads[player] then return end
		if join then addAnt(player, def) end
		refresh(player, api)
	end)
	refresh(player, api)
end

local function work(player, id, ant, root, api)
	local node, field = Fields.pick(root.Position, Config.AntReach)
	if not node then return end
	ant.nextAt = os.clock() + ant.def.Interval * rng:NextNumber(0.9, 1.1)
	api.antWork:FireAllClients(player.UserId, id, node.pos)
	task.delay(Config.AntTravel, function()
		if not squads[player] or not squads[player][id] then return end
		local room = player:GetAttribute("Belly") - player:GetAttribute("Carry")
		if room <= 0 or not Fields.eat(node) then return end
		local gain = field.Value * ant.def.Power * (ant.def.Favorite == field.Name and 2 or 1)
		gain = math.min(gain, room)
		api.setCarry(player, player:GetAttribute("Carry") + gain)
		api.gathered:FireClient(player, gain, node.pos, node.part.Color)
	end)
end

local function oddsBoard(board)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
	gui.LightInfluence = 0
	local list = Instance.new("UIListLayout")
	list.Parent = gui
	local function row(text, color)
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency = UDim2.fromScale(1, 1 / (#Config.Ants + 1)), 1
		t.FontFace, t.TextScaled, t.Text, t.TextColor3 = Font.fromEnum(Enum.Font.FredokaOne), true, text, color
		local pad = Instance.new("UIPadding")
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
		pad.Parent = t
		t.Parent = gui
	end
	row("Hatch chances", Color3.fromRGB(255, 243, 219))
	for _, def in Config.Ants do
		row(string.format("%s  %g%%", def.Name, def.Chance / totalWeight * 100), Config.Rarity[def.Rarity])
	end
	gui.Parent = board
end

-- api: rootOf, setCarry, refreshStats, notice, hatched, antWork, gathered
function Ants.start(api)
	task.spawn(function()
		local nest = workspace:WaitForChild("World"):WaitForChild("Stations"):WaitForChild("Nest")
		oddsBoard(nest:WaitForChild("OddsBoard"))
		nest:WaitForChild("Base"):WaitForChild("Prompt").Triggered:Connect(function(player) hatch(player, api) end)
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local now = os.clock()
			for player, squad in squads do
				local root = api.rootOf(player)
				if root and (player:GetAttribute("Carry") or 0) < (player:GetAttribute("Belly") or 0) then
					for id, ant in squad do
						if now >= ant.nextAt then work(player, id, ant, root, api) end
					end
				end
			end
		end
	end)
end

return Ants
