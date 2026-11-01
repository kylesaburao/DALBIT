--!strict
-- The cloud deck below the junction and the rain (phase 5d; DECISIONS 5d-14, 5d-15; docs/detail-notes/5d/
-- time-of-day.md sections 5 and 6), on each client: from ReplicatedStorage.SkySync's Clouds and Rain (published by
-- ServerScriptService.DalbitSky.Sky, with every carrier's world frame) it creates invisible carrier parts, each with
-- a Box ParticleEmitter filling it, under a folder of its own in the current camera, so nothing replicates and
-- neither snapshot changes. Built-in textures only (rbxasset), no uploads.
-- A carrier's emitter flies its particles along the carrier's look vector (EmissionDirection Front).
-- Clouds: every bank emits at its Rate all the time, prefilled at start with a bank's worth of puffs; their colour
-- follows the sky's ClockTime (set on this client by SkyCycle) between the keys in Clouds.Colors, by each key's
-- ClockTime (Keys), round the day: from the last key's through midnight to the first's.
-- Rain: the level (RainLevel, 0..1, the same as the server's and the sounds') times each carrier's Rate. Drop
-- carriers emit only within Rain.range of the camera (to the nearest point of the carrier). Streak and Portal
-- carriers emit at any distance. A Terrain.Clouds overhead, made here unless the place has its own, takes
-- Rain.Overcast's Density and its Cover times the level.
-- It updates every UpdateInterval seconds.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.Weather. Mirror of studio/sky/client/Weather.client.luau in the
-- project folder.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./SkyNames")
local read = require("./SkyRead")
local rainLevel = require("./RainLevel")

local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local v = read(sync)
local clouds, rain = v.Clouds, v.Rain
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
type Range = { min: number, max: number }

-- a list published with its entries named by index, in order
local function list(t: { [string]: any }): { any }
	local out = {}
	while t[tostring(#out + 1)] ~= nil do
		table.insert(out, t[tostring(#out + 1)])
	end
	return out
end

-- a {min, max} as a range, and as a size that varies between them per particle
local function range(r: Range): NumberRange
	return NumberRange.new(r.min, r.max)
end
local function spread(r: Range): NumberSequence
	local mid, half = (r.min + r.max) / 2, (r.max - r.min) / 2
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, mid, half), NumberSequenceKeypoint.new(1, mid, half) })
end

-- ---------------------------------------------------------------- carriers
-- an invisible carrier part at c.CFrame of c.Size, its emitter filling it and emitting nothing yet
local function carrier(c: { CFrame: CFrame, Size: Vector3 }, name: string): (Part, ParticleEmitter)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1 -- invisible: only its particles show
	p.Size = c.Size
	p.CFrame = c.CFrame
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Front
	e.Rate = 0
	e.Parent = p
	p.Parent = folder
	return p, e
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

-- the rain's carriers: its emitter, its rate at full rain, its part when it shows only near the camera, the rate shown
type Shower = { emitter: ParticleEmitter, rate: number, near: Part?, shown: number? }
local showers: { Shower } = {}
local Dr, St = rain.Drop, rain.Streak
local function streaks(e: ParticleEmitter)
	e.Texture = St.Texture
	e.Size = spread(St.size)
	e.Squash = NumberSequence.new(St.squash)
	e.Transparency = NumberSequence.new(St.Transparency)
	e.LightInfluence = St.LightInfluence
	e.Color = ColorSequence.new(St.Color)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
end
for _, c in list(rain.Carriers) do
	local p, e = carrier(c, c.kind)
	local near: Part? = nil
	if c.kind == N.Kind.Drop then
		e.Texture = Dr.Texture
		e.Size = spread(Dr.size)
		e.Lifetime = range(Dr.life)
		e.Speed = NumberRange.new(0) -- a drop lands and sits; only the fall moves it
		e.Acceleration = Vector3.new(0, -Dr.fall, 0) -- down the glass: world up is +Y (Kit.world)
		e.Drag = Dr.Drag
		e.Squash = NumberSequence.new(0, Dr.squash) -- round when it lands, stretched as it slides
		e.Transparency = NumberSequence.new(Dr.Transparency)
		e.LightInfluence = Dr.LightInfluence
		e.Color = ColorSequence.new(Dr.Color)
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		near = p
	elseif c.kind == N.Kind.Streak then
		streaks(e)
		e.Lifetime = NumberRange.new(St.life)
		e.Speed = range(St.speed)
	else -- Portal: the streaks' look, at the carrier's own speed, living exactly the fall to the floor
		streaks(e)
		e.Lifetime = NumberRange.new(c.Lifetime)
		e.Speed = NumberRange.new(c.Speed)
	end
	table.insert(showers, { emitter = e, rate = c.Rate, near = near })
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

-- distance from world point q to the nearest point of part p's box
local function distance(p: BasePart, q: Vector3): number
	local at = p.CFrame:PointToObjectSpace(q)
	local h = p.Size / 2
	local nearest = Vector3.new(math.clamp(at.X, -h.X, h.X), math.clamp(at.Y, -h.Y, h.Y), math.clamp(at.Z, -h.Z, h.Z))
	return (at - nearest).Magnitude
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
	local r = rainLevel(sync, workspace:GetServerTimeNow())
	local camera = workspace.CurrentCamera
	local eye = if camera ~= nil then camera.CFrame.Position else nil
	for _, s in showers do
		local rate = s.rate * r
		local near = s.near
		if near ~= nil and not (eye ~= nil and distance(near, eye) <= rain.range) then
			rate = 0
		end
		if s.shown ~= rate then
			s.shown = rate
			s.emitter.Rate = rate
		end
	end
	if overcast ~= nil then
		overcast.Cover = rain.Overcast.Cover * r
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
