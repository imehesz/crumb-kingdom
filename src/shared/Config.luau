-- All tuning numbers and shared world coordinates live here.
local Config = {}

-- Terrain renders 2 studs above its fill height: garden floor is y = 2, colony floor y = -54.
Config.World = {
	Spawn = Vector3.new(0, 5, 82),
	TunnelMouth = Vector3.new(0, 4, 50),
	PantryPad = Vector3.new(0, -53, -112),
	PantryRadius = 9,
	UndergroundY = -8,
	Nest = Vector3.new(-95, -53, -125),
}

Config.Fields = {
	{
		Name = "Crumb Patch", Center = Vector3.new(0, 2, 135), Radius = 34, Nodes = 110,
		Value = 1, Shape = "Block", Size = 2.6,
		Colors = { Color3.fromRGB(214, 160, 92), Color3.fromRGB(188, 128, 66), Color3.fromRGB(235, 190, 120) },
	},
	{
		Name = "Berry Bramble", Center = Vector3.new(-140, 2, 60), Radius = 34, Nodes = 100,
		Value = 2, Shape = "Ball", Size = 3,
		Colors = { Color3.fromRGB(214, 40, 70), Color3.fromRGB(150, 40, 130), Color3.fromRGB(240, 80, 90) },
	},
	{
		Name = "Sugar Spill", Center = Vector3.new(140, 2, 60), Radius = 34, Nodes = 100,
		Value = 3, Shape = "Block", Size = 2.2,
		Colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(225, 240, 255), Color3.fromRGB(255, 225, 240) },
	},
}

Config.Gather = {
	Cooldown = 0.35,
	Reach = 7,
	Stages = 3,
	RegrowDelay = 10,
	RegrowStep = 4,
}

-- Index = level. Cost is the price to reach that level.
Config.Upgrades = {
	Belly = {
		Title = "Bigger Belly",
		Levels = {
			{ Cost = 0, Value = 40 }, { Cost = 60, Value = 80 }, { Cost = 200, Value = 150 },
			{ Cost = 600, Value = 280 }, { Cost = 1600, Value = 500 }, { Cost = 4000, Value = 900 },
		},
	},
	Jaws = {
		Title = "Sharper Jaws", -- Value = pieces of food per bite
		Levels = {
			{ Cost = 0, Value = 2 }, { Cost = 80, Value = 3 }, { Cost = 280, Value = 5 },
			{ Cost = 900, Value = 7 }, { Cost = 2400, Value = 10 }, { Cost = 6000, Value = 14 },
		},
	},
}

-- Ants, most common first. Chance is in percent and is shown on the Nursery board.
Config.Rarity = {
	Common = Color3.fromRGB(225, 215, 200), Uncommon = Color3.fromRGB(120, 220, 110), Rare = Color3.fromRGB(90, 180, 255),
	Epic = Color3.fromRGB(200, 120, 255), Legendary = Color3.fromRGB(255, 205, 60),
}
local rgb = Color3.fromRGB
Config.Ants = {
	{ Name = "Worker", Rarity = "Common", Chance = 45, Power = 1, Interval = 2.4, Size = 1, BellyScale = 1, Color = rgb(140, 66, 42), BellyColor = rgb(110, 48, 34) },
	{ Name = "Runner", Rarity = "Common", Chance = 27, Power = 1, Interval = 1.5, Size = 0.85, BellyScale = 0.75, Color = rgb(206, 110, 48), LegColor = rgb(222, 118, 44), BellyColor = rgb(236, 150, 70) },
	{ Name = "Hauler", Rarity = "Uncommon", Chance = 16, Power = 2, Interval = 2.6, BellyBonus = 15, Size = 1.35, BellyScale = 1.05, Color = rgb(64, 92, 60), LegColor = rgb(108, 122, 66), BellyColor = rgb(104, 160, 82) },
	{ Name = "Sweet Tooth", Rarity = "Rare", Chance = 8, Power = 2, Interval = 1.8, Favorite = "Sugar Spill", Size = 1.05, BellyScale = 1.1, Color = rgb(245, 245, 255), LegColor = rgb(246, 176, 200), BellyColor = rgb(255, 140, 190) },
	{ Name = "Honeypot", Rarity = "Epic", Chance = 3, Power = 4, Interval = 2.2, BellyBonus = 50, Size = 1.15, BellyScale = 1.7, Color = rgb(92, 48, 110), LegColor = rgb(80, 42, 104), BellyColor = rgb(255, 176, 40) },
	{ Name = "Golden Ant", Rarity = "Legendary", Chance = 1, Power = 8, Interval = 1.6, BellyBonus = 60, Size = 1.4, BellyScale = 1.1, Color = rgb(255, 196, 50), BellyColor = rgb(255, 226, 120), Material = Enum.Material.Metal, Crown = true },
}
Config.MaxAnts = 12
-- TEMPORARY, for testing: start with one of every ant. Only works in Studio, never for real players.
Config.TestSquad = true
Config.AntReach = 20 -- how far from you ants look for food
Config.AntTravel = 0.8 -- seconds from setting off to biting
Config.HatchTime = 1.6

function Config.eggCost(hatched: number): number
	return math.floor(25 * 1.42 ^ math.min(hatched, 16))
end

return Config
