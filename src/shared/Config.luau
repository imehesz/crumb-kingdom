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
	Queen = Vector3.new(0, -51, -141),
	Farm = Vector3.new(-58, -53, -70),
}

-- One full day in the garden, in seconds.
Config.Sky = { DaySeconds = 360, NightSeconds = 120 }
-- The hour on the clock: day runs 6 to 18, night 18 to 6. The sun hurries when it is low, because the fence shades the garden then.
function Config.skyHour(seconds: number): number
	local day, night = Config.Sky.DaySeconds, Config.Sky.NightSeconds
	local t = seconds % (day + night)
	local x = 2 * t / day - 1
	return t < day and 12 + 6 * x * math.abs(x) or (18 + 12 * (t - day) / night) % 24
end
-- SkySkip is only ever set in Studio, by the N key
function Config.skyNow(): number
	return workspace:GetServerTimeNow() + (workspace:GetAttribute("SkySkip") or 0)
end
function Config.isNight(): boolean
	local hour = Config.skyHour(Config.skyNow())
	return hour > 19 or hour < 5
end

Config.Fields = {
	{
		Name = "Crumb Patch", Center = Vector3.new(0, 2, 135), Radius = 34, Nodes = 110, Ants = 0, -- Ants = squad size that opens it
		Value = 1, Shape = "Block", Size = 2.6,
		Colors = { Color3.fromRGB(214, 160, 92), Color3.fromRGB(188, 128, 66), Color3.fromRGB(235, 190, 120) },
	},
	{
		Name = "Berry Bramble", Center = Vector3.new(-140, 2, 60), Radius = 34, Nodes = 100, Ants = 3,
		Value = 2, Shape = "Ball", Size = 3,
		Colors = { Color3.fromRGB(214, 40, 70), Color3.fromRGB(150, 40, 130), Color3.fromRGB(240, 80, 90) },
	},
	{
		Name = "Sugar Spill", Center = Vector3.new(140, 2, 60), Radius = 34, Nodes = 100, Ants = 6,
		Value = 3, Shape = "Block", Size = 2.2,
		Colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(225, 240, 255), Color3.fromRGB(255, 225, 240) },
	},
	{
		Name = "Picnic Blanket", Center = Vector3.new(0, 2, -165), Radius = 36, Nodes = 110, Ants = 9,
		Value = 5, Shape = "Block", Size = 3,
		Colors = { Color3.fromRGB(255, 205, 70), Color3.fromRGB(240, 120, 90), Color3.fromRGB(150, 205, 90) },
	},
	{
		Name = "Honey Puddle", Center = Vector3.new(-150, 2, -130), Radius = 34, Nodes = 100, Ants = 12,
		Value = 9, Shape = "Ball", Size = 3,
		Colors = { Color3.fromRGB(255, 176, 40), Color3.fromRGB(255, 205, 80), Color3.fromRGB(235, 140, 30) },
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
	Claws = {
		Title = "Stronger Claws", Currency = "Gems", -- Value = tunnel radius; level n digs layer n
		Levels = {
			{ Cost = 0, Value = 5.6 }, { Cost = 20, Value = 6 }, { Cost = 90, Value = 6.4 },
			{ Cost = 320, Value = 6.8 }, { Cost = 900, Value = 7.6 },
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
	{ Name = "Worker", Fight = 1, Rarity = "Common", Chance = 45, Power = 1, Interval = 2.4, Size = 1, BellyScale = 1, Color = rgb(140, 66, 42), BellyColor = rgb(110, 48, 34) },
	{ Name = "Runner", Fight = 1, Rarity = "Common", Chance = 27, Power = 1, Interval = 1.5, Size = 0.85, BellyScale = 0.75, Color = rgb(206, 110, 48), LegColor = rgb(222, 118, 44), BellyColor = rgb(236, 150, 70) },
	{ Name = "Hauler", Fight = 5, Rarity = "Uncommon", Chance = 16, Power = 2, Interval = 2.6, BellyBonus = 15, Size = 1.35, BellyScale = 1.05, Color = rgb(64, 92, 60), LegColor = rgb(108, 122, 66), BellyColor = rgb(104, 160, 82) },
	{ Name = "Sweet Tooth", Fight = 2, Rarity = "Rare", Chance = 8, Power = 2, Interval = 1.8, Favorite = "Sugar Spill", Size = 1.05, BellyScale = 1.1, Color = rgb(245, 245, 255), LegColor = rgb(246, 176, 200), BellyColor = rgb(255, 140, 190) },
	{ Name = "Honeypot", Fight = 3, Rarity = "Epic", Chance = 3, Power = 4, Interval = 2.2, BellyBonus = 50, Size = 1.15, BellyScale = 1.7, Color = rgb(92, 48, 110), LegColor = rgb(80, 42, 104), BellyColor = rgb(255, 176, 40) },
	{ Name = "Golden Ant", Fight = 8, Rarity = "Legendary", Chance = 1, Power = 8, Interval = 1.6, BellyBonus = 60, Size = 1.4, BellyScale = 1.1, Color = rgb(255, 196, 50), BellyColor = rgb(255, 226, 120), Material = Enum.Material.Metal, Crown = true },
}
Config.MaxAnts = 12
-- TEMPORARY, for testing: start with one of every ant. Only works in Studio, never for real players.
Config.TestSquad = false
Config.AntReach = 20 -- how far from you ants look for food
Config.AntTravel = 0.8 -- seconds from setting off to biting
Config.HatchTime = 1.6

function Config.eggCost(hatched: number): number
	return math.floor(25 * 1.42 ^ math.min(hatched, 16))
end

-- Royal eggs cost gems and only hold the three rarest ants. Chances are in percent and shown on the board.
Config.RoyalEgg = {
	{ Name = "Sweet Tooth", Chance = 60 }, { Name = "Honeypot", Chance = 30 }, { Name = "Golden Ant", Chance = 10 },
}
function Config.royalCost(hatched: number): number
	return math.floor(40 * 1.3 ^ math.min(hatched, 12))
end

-- Aphids live in the big tree and give honeydew on the farm. A drop forms every DropSeconds until MaxDrops.
Config.Aphids = {
	HerdSize = 6, FarmRadius = 19,
	WalkSpeed = 24, CarrySpeed = 17,
	CarryScale = 0.6, -- size on your head, compared to on the tree
	DropSeconds = 40, MaxDrops = 5,
	Kinds = {
		Normal = { Title = "Aphid", Model = "Aphid", Length = 4.4, Yield = 1, Respawn = 30 },
		Rare = { Title = "Golden aphid", Model = "RareAphid", Length = 5, Yield = 4, Respawn = 120 },
	},
	FeastCost = 10, FeastSeconds = 90, FeastMax = 300, FeastSpeed = 2,
}
-- Honeydew ready to milk. It builds up from the clock, so it also grows while you are away.
function Config.aphidDrops(aphid, now: number): number
	local drops = math.clamp(math.floor((now - aphid.Milked) / Config.Aphids.DropSeconds), 0, Config.Aphids.MaxDrops)
	return drops * Config.Aphids.Kinds[aphid.Kind].Yield
end

-- Beetles guard every field but the first. Seconds and studs; Fight on each ant is its damage per hit.
Config.Beetles = {
	Sight = 17, Warning = 0.9, ChargeSpeed = 44, ChargeLength = 30, Dizzy = 1.8, WalkSpeed = 7,
	BiteReach = 6, Respawn = 45, GemChance = 0.35,
	Guards = {
		{ Field = "Berry Bramble", Health = 60, Damage = 15, Food = 40, Gems = 2, Length = 8 },
		{ Field = "Sugar Spill", Health = 150, Damage = 20, Food = 110, Gems = 4, Length = 9 },
		{ Field = "Picnic Blanket", Health = 350, Damage = 25, Food = 300, Gems = 8, Length = 10 },
		{ Field = "Honey Puddle", Health = 750, Damage = 30, Food = 800, Gems = 15, Length = 11.5 },
	},
}

-- Night raids on the Aphid Farm. Raiders get tougher with your jaws and your squad.
Config.Raids = {
	Chance = 0.65, Head = 5, -- seconds before the first one sets off
	WalkSpeed = 11, CarrySpeed = 9, GrabSeconds = 2.5, Patience = 90, Length = 6,
	Health = 18, HealthPerJaw = 5, HealthPerAnt = 6,
	Honeydew = 5, SafeGems = 6,
	Path = { -- through the middle of the tunnels
		Vector3.new(0, 8, 58), Vector3.new(0, 6, 44), Vector3.new(0, -2, 20), Vector3.new(0, -47, -95),
		Vector3.new(-14, -48, -112), Vector3.new(-34, -48, -118), Vector3.new(-46, -48, -98), Vector3.new(-51, -48, -86),
	},
}

-- The spider boss in the far corner. Her health grows with everyone who is there when she wakes.
Config.Spider = {
	Center = Vector3.new(168, 2, 168), Radius = 32, Edge = 46, WakeRadius = 24, Front = Vector3.new(-1, 0, -1).Unit,
	Length = 20, BiteReach = 5, WalkSpeed = 14,
	Health = 350, HealthPerJaw = 50, HealthPerAnt = 40, AngryBelow = 0.45,
	WebWarning = 0.95, WebRadius = 5.5, WebSeconds = 2.2, WebSpeed = 8,
	PounceWarning = 1.1, LeapSeconds = 0.55, PounceRadius = 10, PounceDamage = 30, Dizzy = 3,
	Patience = 25, -- seconds she waits for you to come back before she heals and sleeps
	Respawn = 240, Food = 400, Gems = 20, -- and a Royal Egg the first time
}

-- Roblox ids of the music and sound effects. 0 = stays silent.
Config.Sounds = {
	garden = 79797261479130, night = 112462422790926, anthill = 103911799384328, raid = 115322723758151, boss = 107510024828138,
	bite = 101131014820172, full = 100935923545497, pantry = 126477546639763, honeydew = 94712328013630, aphid = 102414567350710,
	dig = 72030330285863, gem = 121759969470267, chamber = 73074528977606, hatch = 81398737454272, fanfare = 73914485614964,
	upgrade = 88337602667851, quest = 101727013601764, warn = 76346485530858, charge = 121840563373333, hurt = 90682758532838,
	wake = 102886402955080, spit = 86158616747664, land = 82275313443431, victory = 112945376539621, talk = 96236871617417,
}

-- The Dig Site: a box of layered earth east of its room. Bottom = where a layer ends.
Config.Dig = {
	Min = Vector3.new(96, -200, -244), Max = Vector3.new(244, -24, -4),
	Room = Vector3.new(95, -44, -125), Home = Vector3.new(90, -50, -125),
	Layers = {
		{ Name = "Soil", Bottom = -76, Bites = 3, Material = Enum.Material.Ground, Color = rgb(112, 82, 56),
			Gems = { { Name = "Amber", Value = 1, Weight = 75, Color = rgb(255, 160, 40) }, { Name = "Quartz", Value = 3, Weight = 25, Color = rgb(255, 120, 190) } } },
		{ Name = "Clay", Bottom = -108, Bites = 3, Material = Enum.Material.Sandstone, Color = rgb(170, 110, 76),
			Gems = { { Name = "Quartz", Value = 3, Weight = 65, Color = rgb(255, 120, 190) }, { Name = "Topaz", Value = 7, Weight = 35, Color = rgb(255, 225, 50) } } },
		{ Name = "Stone", Bottom = -150, Bites = 4, Material = Enum.Material.Slate, Color = rgb(110, 114, 124),
			Gems = { { Name = "Sapphire", Value = 10, Weight = 65, Color = rgb(50, 120, 255) }, { Name = "Ruby", Value = 22, Weight = 35, Color = rgb(255, 40, 70) } } },
		{ Name = "Crystal rock", Bottom = -200, Bites = 5, Material = Enum.Material.Basalt, Color = rgb(70, 60, 90),
			Gems = { { Name = "Emerald", Value = 30, Weight = 75, Color = rgb(40, 230, 110) }, { Name = "Diamond", Value = 80, Weight = 25, Color = rgb(170, 240, 255) } } },
	},
	Cooldown = 0.3, -- seconds per bite; each claws level above the layer saves one bite
	VeinEvery = 1000, -- cubic studs dug per vein of gems, on average
	Chambers = { 1, 1, 2, 2, 3, 3, 4 }, -- which layer each hidden chamber is in
	GeodeBonus = 10, SenseRange = 60,
	ResetTime = 15 * 60, ResetWarning = 20, ResetShare = 0.3,
}

function Config.digLayer(y: number)
	for i, layer in Config.Dig.Layers do
		if y > layer.Bottom then return layer, i end
	end
	return Config.Dig.Layers[#Config.Dig.Layers], #Config.Dig.Layers
end
-- Where a bite lands. Level digging keeps the tunnel floor under your feet; aiming down makes a ramp.
function Config.digCenter(from: Vector3, dir: Vector3, radius: number): Vector3
	return from + dir * radius * 0.6 + Vector3.new(0, (radius - 5.5) * math.clamp(1 + dir.Y * 2.5, 0, 1), 0)
end
function Config.inDigZone(pos: Vector3): boolean
	local lo, hi = Config.Dig.Min, Config.Dig.Max
	return pos.X > 98 and pos.X < hi.X + 5 and pos.Y > lo.Y - 5 and pos.Y < hi.Y and pos.Z > lo.Z - 5 and pos.Z < hi.Z + 5
end

-- Quests. Goals: Bring (hand over food from Target, straight from the belly), Gather (Target = field), Stock, Hatch, Gems, Chamber count up; Ants and Level look at what you own.
Config.Quests = {
	Order = { "Queen", "Dot", "Digby" },
	Givers = {
		Queen = { Name = "The Queen", Color = rgb(255, 205, 60), Marker = 17.5, Finished = "You built a kingdom out of crumbs. I could not be prouder! More adventures are coming." },
		Dot = { Name = "Dot the Ladybug", Color = rgb(255, 110, 100), Marker = 10,
			More = "Nom nom nom! Still a little hungry, though.",
			Wrong = "Smells nice, but that's not what I'm craving! Empty your belly at the pantry first.",
			Alibi = { -- the day after a raid
				"Ladybugs? Last night? Never seen them in my life. I was asleep. Ask anyone. Actually, don't ask anyone.",
				"An eye patch, you say? No, that's not my cousin. I don't have a cousin. He's doing fine, by the way.",
				"Your aphids are so round and juicy. I mean cute! I only look at them. From very close.",
			},
			Lines = {
			"Oh, hello! I counted my spots and now I'm hungry. Could you help?", "Rumour says you have the best jaws in the garden. Show me!",
			"I'm throwing a party. Nobody told me parties need snacks!", "One more tiny favour? Well... tiny for a ladybug.",
		} },
		Digby = { Name = "Digby the Beetle", Color = rgb(120, 190, 255), Marker = 10, Lines = {
			"Hard hat on? Good. There's shiny stuff in these walls!", "I dropped my lunch down there. Bring gems, I'll buy a new one.",
			"I've dug here for forty days. That's six hundred in beetle years!", "My antennae say there's a hidden chamber out there. Yours should tingle too.",
		} },
	},
	Queen = {
		{ Goal = "Gather", Amount = 30, Food = 30, Line = "Welcome, little one! Our pantry is empty. Gather some crumbs up in the garden." },
		{ Goal = "Stock", Amount = 50, Food = 40, Line = "Lovely! Food only counts once it's home. Stand on the leaf and stock the pantry." },
		{ Goal = "Hatch", Amount = 1, Food = 60, Line = "A kingdom of one is a lonely place. Hatch an egg in the Nursery!" },
		{ Goal = "Level", Target = "Belly", Amount = 2, Food = 80, Line = "Your belly is far too small for a royal gatherer. Grow it at the station." },
		{ Goal = "Ants", Amount = 3, Gems = 5, Line = "Three ants are strong enough to tear down the webs around the Berry Bramble." },
		{ Goal = "Gather", Target = "Berry Bramble", Amount = 150, Food = 200, Line = "Berries! I haven't tasted berries since I was an egg." },
		{ Goal = "Gems", Amount = 25, Gems = 15, Line = "I hear something sparkling under us. Take the tunnel to the Dig Site." },
		{ Goal = "Level", Target = "Claws", Amount = 2, Food = 300, Line = "Soil is easy. For clay you will need stronger claws." },
		{ Goal = "Ants", Amount = 6, Gems = 25, Line = "Six ants can open the Sugar Spill. Think of the sugar!" },
		{ Goal = "Chamber", Amount = 1, Gems = 40, Line = "The old queens hid treasure in secret chambers. Follow your antennae." },
		{ Goal = "Gather", Target = "Sugar Spill", Amount = 600, Food = 900, Line = "Sugar for everyone! And a little extra for me." },
		{ Goal = "Ants", Amount = 9, Gems = 60, Line = "The giants left a picnic behind our hill. Nine ants can claim it." },
		{ Goal = "Gather", Target = "Picnic Blanket", Amount = 1500, Egg = "Royal", Line = "Cheese! Ham! Bring it all home, and one of my own eggs is yours." },
		{ Goal = "Gems", Amount = 300, Food = 3000, Line = "A true kingdom needs a treasury. Dig deep, little one." },
		{ Goal = "Ants", Amount = 12, Gems = 150, Line = "A full squad! Then even the sticky Honey Puddle is ours." },
		{ Goal = "Gather", Target = "Honey Puddle", Amount = 6000, Egg = "Golden Ant", Line = "Bring me honey, and I will give you my finest child." },
	},
}
function Config.questText(q): string
	if q.Goal == "Gather" then return q.Target and `Gather in the {q.Target}` or "Gather food in the garden" end
	if q.Goal == "Bring" then return `Bring food from the {q.Target}` end
	if q.Goal == "Level" then return `{Config.Upgrades[q.Target].Title} level {q.Amount}` end
	return ({ Stock = "Stock the pantry", Hatch = "Hatch an egg", Gems = "Dig up gems", Chamber = "Find a hidden chamber", Ants = "Grow your squad" })[q.Goal]
end
function Config.rewardText(q): string
	local t = {}
	if q.Food then table.insert(t, q.Food .. " food") end
	if q.Gems then table.insert(t, q.Gems .. " gems") end
	if q.Egg then table.insert(t, q.Egg == "Royal" and "a Royal Egg" or "a " .. q.Egg) end
	return table.concat(t, " + ")
end

return Config
