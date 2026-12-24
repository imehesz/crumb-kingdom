-- Day turns to night and back, the same for everybody. Underground stays dim. Fireflies come out after sunset.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local Daylight = {}
local DAY, NIGHT = Config.Sky.DaySeconds, Config.Sky.NightSeconds
local AMBIENT = { day = Color3.fromRGB(70, 70, 70), night = Color3.fromRGB(52, 56, 84), under = Color3.fromRGB(70, 52, 48) }
local OUTDOOR = { day = Color3.fromRGB(130, 130, 120), night = Color3.fromRGB(78, 88, 134), under = Color3.fromRGB(40, 30, 34) }
local GLOW = 0.7
local isUnder, depth = false, 0
local skipped = 0 -- Studio only: seconds jumped ahead with the N key
local flies, nextLook = {}, 0

local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- The hour on the clock: day runs 6 to 18, night 18 to 6. The sun hurries when it is low, because the fence shades the garden then.
function Daylight.hour(seconds: number): number
	local t = seconds % (DAY + NIGHT)
	local x = 2 * t / DAY - 1
	return t < DAY and 12 + 6 * x * math.abs(x) or (18 + 12 * (t - DAY) / NIGHT) % 24
end

-- 0 by day, 1 in the middle of the night.
function Daylight.darkness(hour: number): number
	return hour > 12 and smooth((hour - 17.5) / 2) or 1 - smooth((hour - 4.5) / 2)
end

function Daylight.setUnder(under: boolean)
	isUnder = under
end

local function moveFlies(dark: number)
	local now = os.clock()
	if now > nextLook then
		nextLook = now + 1
		table.clear(flies)
		local world = workspace:FindFirstChild("World")
		local tree = world and world:FindFirstChild("AphidTree")
		for _, p in tree and tree:GetChildren() or {} do
			if p.Name == "Firefly" and p:GetAttribute("Home") then table.insert(flies, p) end
		end
	end
	for _, p in flies do
		local home = p:GetAttribute("Home")
		local seed = home.X * 1.7 + home.Y -- every fly wanders its own way
		local t = now * 0.6 + seed
		p.Position = home + Vector3.new(math.sin(t) + math.sin(t * 2.3) * 0.5, math.sin(t * 1.4) + math.sin(t * 3.1) * 0.4, math.cos(t * 0.9) + math.cos(t * 2.7) * 0.5) * 1.8
		local shine = dark * (0.75 + 0.25 * math.sin(t * 3.7))
		p.Transparency = 1 - shine
		local lamp = p:FindFirstChildOfClass("PointLight")
		if lamp then lamp.Enabled, lamp.Brightness = shine > 0.02, GLOW * shine end
	end
end

function Daylight.start()
	if RunService:IsStudio() then
		UserInputService.InputBegan:Connect(function(input, typing)
			if typing or input.KeyCode ~= Enum.KeyCode.N then return end
			-- jump to the next dusk or dawn
			local t = (workspace:GetServerTimeNow() + skipped) % (DAY + NIGHT)
			local dusk = DAY * 0.97
			skipped += t < dusk and dusk - t or DAY + NIGHT - t
		end)
	end
	local sinceSun = 1
	RunService.RenderStepped:Connect(function(dt)
		local hour = Daylight.hour(workspace:GetServerTimeNow() + skipped)
		local dark = Daylight.darkness(hour)
		depth = math.clamp(depth + (isUnder and dt or -dt) / 1.2, 0, 1)
		moveFlies(dark)
		sinceSun += dt
		if sinceSun < 0.05 then return end
		sinceSun = 0
		local u = smooth(depth)
		Lighting.ClockTime = hour
		Lighting.Brightness = 3 - 1.4 * dark
		Lighting.Ambient = AMBIENT.day:Lerp(AMBIENT.night, dark):Lerp(AMBIENT.under, u)
		Lighting.OutdoorAmbient = OUTDOOR.day:Lerp(OUTDOOR.night, dark):Lerp(OUTDOOR.under, u)
	end)
end

return Daylight
