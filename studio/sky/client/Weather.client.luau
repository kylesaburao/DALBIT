--!strict
-- The cloud deck below the junction and the rain's overcast (phase 5d; DECISIONS 5d-14, 5d-15; docs/detail-notes/5d/
-- time-of-day.md sections 5 and 6), on each client: from ReplicatedStorage.SkySync's Clouds (published by
-- ServerScriptService.DalbitSky.Sky, with every bank's world frame) it creates invisible carrier parts (RainParts),
-- each with a Box ParticleEmitter filling it, under a folder of its own in the current camera, so nothing replicates
-- and neither snapshot changes. Built-in textures only (rbxasset), no uploads.
-- A carrier's emitter flies its particles along the carrier's look vector (EmissionDirection Front).
-- Clouds: every bank emits at its Rate all the time, prefilled at start with a bank's worth of puffs; their colour
-- follows the sky's ClockTime (set on this client by SkyCycle) between the keys in Clouds.Colors, by each key's
-- ClockTime (Keys), round the day: from the last key's through midnight to the first's.
-- Overcast: a Terrain.Clouds overhead, made here unless the place has its own, takes SkySync's Rain.Overcast Density
-- and its Cover times the rain's level (RainLevel, 0..1, the same as the server's and the sounds'); while SkySync's
-- Storm is true (brief 34) its Cover is WeatherConfig.Storm.cover times the level. The rain itself is StreetRain's.
-- It updates every UpdateInterval seconds.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.Weather. Mirror of studio/sky/client/Weather.client.luau in the
-- project folder.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./SkyNames")
local read = require("./SkyRead")
local rainLevel = require("./RainLevel")
local RainParts = require("./RainParts")
local WeatherConfig = require("./WeatherConfig")

local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local v = read(sync)
local clouds, rain = v.Clouds, v[N.Inst.Rain]
local STORM = WeatherConfig.Storm
local connections: { RBXScriptConnection } = {}

local folder = Instance.new("Folder")
folder.Name = script.Name
folder.Parent = workspace.CurrentCamera
table.insert(
	connections,
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		folder.Parent = workspace.CurrentCamera
	end)
)

-- ---------------------------------------------------------------- values
-- a list published with its entries named by index, in order
local function list(t: { [string]: any }): { any }
	local out = {}
	while t[tostring(#out + 1)] ~= nil do
		table.insert(out, t[tostring(#out + 1)])
	end
	return out
end
local range, spread = RainParts.range, RainParts.spread
local function carrier(c: RainParts.Frame, name: string): (Part, ParticleEmitter)
	return RainParts.carrier(folder, c, name)
end

-- the cloud deck's banks
local banks: { ParticleEmitter } = {}
for _, c in list(clouds.Carriers) do
	local _, e = carrier(c, N.Inst.Cloud)
	e.Texture = clouds.Texture
	e.Size = spread(clouds.size)
	e.Lifetime = range(clouds.life)
	e.Speed = NumberRange.new(clouds.speed)
	local tr = clouds.transparency
	-- in from the edge value to mid by the middle of a puff's life, and out again
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, tr.edge),
		NumberSequenceKeypoint.new(0.5, tr.mid),
		NumberSequenceKeypoint.new(1, tr.edge),
	})
	e.Rotation = NumberRange.new(0, 360) -- any turn, so the puffs don't repeat
	e.LightInfluence = clouds.light_influence
	e.Rate = c.Rate
	e:Emit(math.round(c.Rate * (clouds.life.min + clouds.life.max) / 2)) -- a bank's worth, so the deck is there at once
	table.insert(banks, e)
end

-- the cloud colour by ClockTime: the keys with a colour, in ClockTime order
type Tint = { t: number, color: Color3 }
local tints: { Tint } = {}
for key, color in clouds.Colors do
	table.insert(tints, { t = v.Keys[key].ClockTime, color = color })
end
table.sort(tints, function(a: Tint, b: Tint): boolean
	return a.t < b.t
end)
local DAY: number = v.Sun.day -- hours in ClockTime's loop
local function tintAt(t: number): Color3
	for i = 2, #tints do
		local a, b = tints[i - 1], tints[i]
		if t >= a.t and t <= b.t then
			return a.color:Lerp(b.color, (t - a.t) / (b.t - a.t))
		end
	end
	-- between the last key and the first, through midnight
	local a, b = tints[#tints], tints[1]
	local span = (b.t - a.t) % DAY
	return a.color:Lerp(b.color, ((t - a.t) % DAY) / span)
end

-- Terrain.Clouds overhead while it rains, unless the place has its own
local overcast: Clouds? = nil
if workspace.Terrain:FindFirstChildOfClass(N.Class.Clouds) == nil then
	local made = Instance.new("Clouds")
	made.Cover = 0
	made.Density = rain.Overcast.Density
	made.Parent = workspace.Terrain
	overcast = made
end

-- ---------------------------------------------------------------- the update
local lastAt = -math.huge
local tint: Color3? = nil
local function update()
	if os.clock() - lastAt < v.UpdateInterval then
		return
	end
	lastAt = os.clock()
	local c = tintAt(Lighting.ClockTime)
	if c ~= tint then
		tint = c
		local seq = ColorSequence.new(c)
		for _, e in banks do
			e.Color = seq
		end
	end
	if overcast ~= nil then
		local r = rainLevel(sync, workspace:GetServerTimeNow())
		local storm = sync:GetAttribute(N.Attr.Storm) == true
		overcast.Cover = (if storm then STORM.cover else rain.Overcast.Cover) * r
	end
end
table.insert(connections, RunService.Heartbeat:Connect(update))

-- this script's connections and carriers end with it
table.insert(
	connections,
	script.Destroying:Connect(function()
		for _, conn in connections do
			conn:Disconnect()
		end
		folder:Destroy()
	end)
)
