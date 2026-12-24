-- All tuning numbers and shared world coordinates live here.
local Config = {}

-- Terrain renders 2 studs above its fill height: garden floor is y = 2, colony floor y = -54.
Config.World = {
	Spawn = Vector3.new(0, 5, 82),
	TunnelMouth = Vector3.new(0, 4, 50),
	PantryPad = Vector3.new(0, -53, -112),
	PantryRadius = 9,
	UndergroundY = -8,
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

return Config
