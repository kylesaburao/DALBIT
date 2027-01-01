--!strict
-- The day (phase 5d, a 24 h day in 20 minutes; docs/detail-notes/5d/time-of-day.md), on each client: from
-- ReplicatedStorage.SkySync (ServerScriptService.DalbitSky.Sky publishes it from Kit.Atmosphere) it works out where
-- the day stands and sets Lighting, its Atmosphere, Sky and SunRaysEffect locally, so nothing replicates and the
-- saved place stays at Golden.
--
-- Where the day stands (SkyClock.skyAt): the server time since CycleStart, modulo the period (the Segments' seconds,
-- which loop), or HoldAt while a jump holds it. In a segment, every value is its `from` key's interpolated into its
-- `to` key's by how far the segment has run (numbers linearly, colours by Color3:Lerp; ClockTime with them, forward
-- through midnight, so it is the same as interpolating by ClockTime).
-- The floor: the camera's height gives a weight from 0 below LowerTop (the lower floor) to 1 above MainEye (the
-- main floor and outside); with no camera it is 1. ExposureCompensation runs from LowerExposure to the look's by
-- it, so the lower floor keeps its tuned exposure at every hour and the stair blends the two.
-- The moonrise and the moonset: the engine switches the moon's light on (and off) at once, at full strength,
-- somewhere in Moonrise's (Moonset's) early..late (ClockTimes), so Brightness is 0 across each bracket and eases
-- (smoothstep) back to the look's over `fade` either side of it. It goes by the ClockTime shown, so it holds under
-- every cue: a jump holds a key (never in a fade), and an ease through a bracket passes it softly.
-- Rain: the rain level (RainLevel, 0..1) times the floor's weight takes the look by Rain.Shift (added) and
-- Rain.Scale (multiplied at full rain), so a shower greys and dims the main floor and outside, never the club.
-- The street (brief 34 items 11 and 13): the rain's and the storm's weight is the larger of the floor's weight and
-- the street's share below the cloud deck (Outdoors, SkySync's WeatherWorld StreetTop and WeatherConfig.Street.band),
-- so a shower greys and dims the street's sky too; the exposure keeps the floor's weight.
-- The misty dawn (item 10): while SkySync's MistNight is its NightCount (DawnMist.armed), DawnMist's weight at the
-- sky's place times the floor's weight takes the look by WeatherConfig.Mist.Shift (added) and Mist.Toward (colours
-- eased toward), so fog rises round the tower through sunrise and clears by mid-morning. The fog shown follows that
-- weight by DawnMist.toward at the rain's fade pace (Rain.inS up, Rain.outS down), so a cue that moves the sky into
-- or out of the dawn fades the fog rather than showing or dropping it at once.
-- The storm's flash (item 8): StormPlan.envelope since SkySync's FlashAt, times FlashStrength (times
-- WeatherConfig.Flash.calmScale while the local player's REDUCE MOTION is on, the attribute WeatherWorld's
-- ReduceMotion names) and the rain's weight, takes the look by Flash.Shift and Flash.Toward and adds Flash.exposure to
-- ExposureCompensation. Check the camera against the residence on every frame of a strike, so entering clears
-- all three changes immediately and leaving shows only the remaining pulse.
-- No haze indoors: while the sky mask (SkyMaskLive) says something stands over the camera, the weight of the open air
-- eases (IndoorHaze, at Interiors.EaseS) to 0 and the Atmosphere takes WeatherConfig.Indoor.Scale by it, so haze and
-- mist ease out under a roof and back in outside; no mask, no change.
-- Interiors (Kit.Atmosphere.Interiors): the parts tagged Interiors.Tag are zones, each naming its entry in its
-- Interiors.Attribute, and an entry whose Shape is Interiors.Shapes.Bowl holds wherever the camera is in the
-- Hanmadang stadium's bowl (DryZoneLive's bowl, from the Seoul plan). With the camera inside a zone (the darkest
-- entry where zones overlap; Interior picks it), Ambient and OutdoorAmbient are multiplied by the entry's
-- AmbientScale, its Exposure is added to ExposureCompensation and each property its Scale names is multiplied by its
-- factor, on top of the look, the floor's exposure, the rain, the mist and the flash; Interior eases every change of
-- zone over Interiors.EaseS. A zone's CFrame is read every frame, so a zone on a lift cab rides with it.
-- Cues: when CueAt changes, the look eases from the one shown to the new one over Ease seconds (ClockTime the
-- shorter way round the day); a client that joins during an ease starts it from the look at CueFrom.
-- Each group of values is set on the instance of its name's class, the Lighting service or Lighting's first child
-- of that class, through SkyProps' typed accessor for each property; an instance that is missing is left alone.
-- Each time SkySync is read, every key's, the rain's, the weather's and each interior entry's Scale's properties must
-- have an accessor in SkyProps, or it errors naming the property. A property the rain or an interior's Scale changes
-- that no key sets rests at the instance's own value, read before the first write.
-- It updates every UpdateInterval seconds, and every frame while an ease runs, the camera moves between the
-- floors or an interior's ease runs. SkySync's values are read again after any of its attributes changes.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.SkyCycle. Mirror of studio/sky/client/SkyCycle.client.luau in
-- the project folder.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./SkyNames")
local read = require("./SkyRead")
local rainLevel = require("./RainLevel")
local Interior = require("./Interior")
local DryZoneLive = require("./DryZoneLive")
local SkyProps = require("./SkyProps")
local WeatherConfig = require("./WeatherConfig")
local StormPlan = require("./StormPlan")
local DawnMist = require("./DawnMist")
local IndoorHaze = require("./IndoorHaze")
local SkyMaskLive = require("./SkyMaskLive")
local Outdoors = require("./Outdoors")
local SkyClock = require("./SkyClock")
local TowerSound = require("../DalbitShared/TowerSound")

local FLASH, MIST, STREET = WeatherConfig.Flash, WeatherConfig.Mist, WeatherConfig.Street
local INDOOR = WeatherConfig.Indoor
local player = Players.LocalPlayer

local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local connections: { RBXScriptConnection } = {}

-- ---------------------------------------------------------------- the published values
-- a look: ClockTime and, per group (a class name), its properties' values
type Look = { [string]: any }
type Segment = { from: string, to: string, seconds: number }
local v: { [string]: any } -- SkySync's values
local segments: { Segment }, period: number, DAY: number
local mistMarks: DawnMist.Marks? -- the misty dawn's window in the cycle, from the keys' starts
local mistWarned = false -- whether its missing keys were warned of (once)
local bowlEntries: { Interior.Entry } -- the interior entries held in the stadium's bowl (Interiors.Shapes.Bowl)

-- a WeatherConfig colour table (group -> property -> { r, g, b }) as Color3s
type Rgb = { number }
local function colors(groups: { [string]: { [string]: Rgb } }): { [string]: { [string]: Color3 } }
	local out: { [string]: { [string]: Color3 } } = {}
	for group, props in groups do
		out[group] = {}
		for prop, c in props do
			out[group][prop] = Color3.fromRGB(c[1], c[2], c[3])
		end
	end
	return out
end
local flashToward, mistToward = colors(FLASH.Toward), colors(MIST.Toward)

-- every property the keys and the rain set has an accessor in SkyProps; errors naming the first that has none
local function checkProps(where: string, groups: SkyProps.Groups)
	local missing = SkyProps.missing(groups)
	if missing ~= nil then
		error(`SkyCycle: {where} sets {missing}, which SkyProps has no accessor for`)
	end
end
-- a WeatherConfig group table's properties, for `checkProps`
local function propsOf(t: { [string]: { [string]: any } }): SkyProps.Groups
	local out: SkyProps.Groups = {}
	for group, props in t do
		local names: { [string]: unknown } = {}
		for prop in props do
			names[prop] = true
		end
		out[group] = names
	end
	return out
end
local function checkAllProps()
	for name, key in v.Keys do
		checkProps(`Keys.{name}`, key)
	end
	local rain = v.Rain
	if rain ~= nil then
		checkProps("Rain.Shift", rain.Shift)
		checkProps("Rain.Scale", rain.Scale)
	end
	checkProps("WeatherConfig.Flash.Shift", propsOf(FLASH.Shift))
	checkProps("WeatherConfig.Flash.Toward", propsOf(FLASH.Toward))
	checkProps("WeatherConfig.Mist.Shift", propsOf(MIST.Shift))
	checkProps("WeatherConfig.Mist.Toward", propsOf(MIST.Toward))
	checkProps("WeatherConfig.Indoor.Scale", propsOf(INDOOR.Scale))
	for name, entry in v.Interiors.Entries do
		if entry.Scale ~= nil then
			checkProps(`Interiors.Entries.{name}.Scale`, entry.Scale)
		end
	end
end

local function load()
	v = read(sync)
	checkAllProps()
	-- the Segments in order (their Configurations are named by index), and the period, their whole length
	segments, period = {}, 0
	local keyAt: { [string]: number }, seconds: { [string]: number } = {}, {}
	while v.Segments[tostring(#segments + 1)] ~= nil do
		local seg = v.Segments[tostring(#segments + 1)]
		table.insert(segments, seg)
		keyAt[seg.from], seconds[seg.from] = period, seg.seconds
		period += seg.seconds
	end
	DAY = v.Sun.day
	bowlEntries = Interior.shaped(v.Interiors.Entries, v.Interiors.Shapes.Bowl)
	local morning = seconds[MIST.fullAt]
	mistMarks = if morning ~= nil then DawnMist.marks(keyAt, morning, MIST) else nil
	if mistMarks == nil and not mistWarned then
		mistWarned = true
		warn(`SkyCycle: no sky key {MIST.riseFrom} or {MIST.fullAt} for the misty dawn; no fog at dawn`)
	end
end
load()

local dirty = false
local function mark()
	dirty = true
end
table.insert(connections, sync.AttributeChanged:Connect(mark))
for _, d in sync:GetDescendants() do
	if d:IsA("Configuration") then
		table.insert(connections, d.AttributeChanged:Connect(mark))
	end
end

-- ---------------------------------------------------------------- looks
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- a and b blended by k: tables entry by entry, colours by Lerp, numbers linearly
local function mix(a: any, b: any, k: number): any
	if type(a) == "table" then
		local out = {}
		for name, x in a do
			out[name] = mix(x, b[name], k)
		end
		return out
	elseif type(a) == "number" then
		return a + (b - a) * k
	end
	return a:Lerp(b, k) -- a Color3, the only other kind of value
end

-- ClockTime a carried by k toward b: forward through midnight, or (nearer) the shorter way round; in 0..DAY
local function forward(a: number, b: number, k: number): number
	return (a + (b - a) % DAY * k) % DAY
end
local function nearer(a: number, b: number, k: number): number
	local d = (b - a) % DAY
	if d > DAY / 2 then
		d -= DAY
	end
	return (a + d * k) % DAY
end

-- the look t seconds into the cycle: a key's ClockTime and groups
local function lookAt(t: number): Look
	local keys = v.Keys
	local into = t
	for _, seg in segments do
		if into < seg.seconds then
			local a, b = keys[seg.from], keys[seg.to]
			local k = into / seg.seconds
			local look: Look = mix(a, b, k)
			look.ClockTime = forward(a.ClockTime, b.ClockTime, k)
			return look
		end
		into -= seg.seconds
	end
	return table.clone(keys[segments[1].from]) -- the period's end is its start
end

-- ---------------------------------------------------------------- applying a look
local function target(group: string): Instance?
	if group == Lighting.ClassName then
		return Lighting
	end
	return Lighting:FindFirstChildOfClass(group)
end

-- instance -> property -> its own value, read before this script first writes it
local rest: { [Instance]: { [string]: SkyProps.Value } } = {}
setmetatable(rest, { __mode = "k" })
local function restOf(inst: Instance, group: string, prop: string): SkyProps.Value
	local r = rest[inst]
	if r == nil then
		r = {}
		rest[inst] = r
	end
	local value = r[prop]
	if value == nil then
		value = SkyProps.GROUPS[group][prop].get(inst)
		r[prop] = value
	end
	return value
end

-- take out's values (group -> property -> value) by `changes` (group -> property -> change) with how(value,
-- change), from the instance's rest value where the look has none
local function each(out: Look, changes: { [string]: { [string]: any } }, how: (any, any) -> any)
	for group, props in changes do
		local inst = target(group)
		if inst ~= nil then
			local values = out[group] or {}
			out[group] = values
			for prop, change in props do
				local base = values[prop]
				if base == nil then
					base = restOf(inst, group, prop)
				end
				values[prop] = how(base, change)
			end
		end
	end
end

-- base multiplied by f: a number, or a Color3 channel by channel (Color3 has no arithmetic)
local function scaled(base: any, f: number): any
	if type(base) == "number" then
		return base * f
	end
	local color = base :: Color3
	return Color3.new(color.R * f, color.G * f, color.B * f)
end

-- the weather's weights on the look: the rain (its level times its weight), the misty dawn's and the flash's
type Weather = { rain: number, mist: number, flash: number, outdoor: number }

-- take out by a Shift (added) and a Toward (colours eased toward) at weight k
local function shiftBy(
	out: Look,
	shift: { [string]: { [string]: any } },
	toward: { [string]: { [string]: Color3 } },
	k: number
)
	if k <= 0 then
		return
	end
	each(out, shift, function(base: any, d: any): any
		return base + d * k
	end)
	each(out, toward, function(base: any, c: any): any
		return (base :: Color3):Lerp(c, k)
	end)
end

-- the interior's values shown (Interior.step's): the ambients' factor, the exposure step and the Scale factors
type Indoor = { scale: number, exposure: number, scales: Interior.Scales }

-- the look shown with the floor's weight w, the weather's weights and the interior's values
local function apply(look: Look, w: number, weather: Weather, indoor: Indoor)
	-- the look's groups, copied so the published tables are never written
	local out: Look = {}
	for group, props in look do
		if type(props) == "table" then
			out[group] = table.clone(props)
		end
	end
	local rain = v.Rain
	if rain ~= nil and weather.rain > 0 then
		local k = weather.rain
		each(out, rain.Shift, function(base: any, d: any): any
			return base + d * k
		end)
		each(out, rain.Scale, function(base: any, s: any): any
			return scaled(base, 1 + (s - 1) * k)
		end)
	end
	shiftBy(out, MIST.Shift, mistToward, weather.mist)
	shiftBy(out, FLASH.Shift, flashToward, weather.flash)
	-- under a roof (the sky mask) the haze and the mist in it ease out
	each(out, INDOOR.Scale, function(base: any, s: any): any
		return scaled(base, IndoorHaze.factor(s, weather.outdoor))
	end)
	-- the interior, after the weather so its factors hold under it: both ambients scaled (Ambient from its own value,
	-- as no key sets it), then its Scale's properties (from their own values where no key sets them)
	local scale = indoor.scale
	each(out, { [Lighting.ClassName] = { Ambient = scale, OutdoorAmbient = scale } }, scaled)
	each(out, indoor.scales, scaled)
	local l = out[Lighting.ClassName]
	l.ExposureCompensation = mix(v.LowerExposure, l.ExposureCompensation, w)
		+ indoor.exposure
		+ FLASH.exposure * weather.flash
	-- the moonrise and the moonset: the light's strength 0 across each switch, eased to and from it over `fade`
	local c: number = look.ClockTime
	for _, moon in { v.Moonrise, v.Moonset } do
		l.Brightness *= smooth(math.max(moon.early - c, c - moon.late, 0) / moon.fade)
	end
	Lighting.ClockTime = c
	for group, props in out do
		local inst = target(group)
		if inst ~= nil then
			local accessors = SkyProps.GROUPS[group]
			for prop, value in props do
				accessors[prop].set(inst, value) -- StarCount's setter rounds to whole stars
			end
		end
	end
end

-- 0 on the lower floor to 1 on the main floor and outside, by the camera's height
local function floorWeight(): number
	local camera = workspace.CurrentCamera
	if camera == nil then
		return 1 -- no camera: the main floor's look
	end
	local lo, hi = v.LowerTop, v.MainEye
	return math.clamp((camera.CFrame.Position.Y - lo) / (hi - lo), 0, 1)
end

-- the misty dawn's fog shown (before the floor's weight) and the server time it was last stepped (DawnMist.toward)
local mistShown: number?, weatherUpdatedAt: number? = nil, nil
local outdoorShown: number? = nil -- the outdoor weight shown (IndoorHaze.toward)
local mask = SkyMaskLive.get()

-- Only the residence screens the flash. The data centre also silences thunder but keeps the sky's light.
local function flashAt(now: number): number
	local at, strength = v[N.Attr.FlashAt], v[N.Attr.FlashStrength]
	if type(at) ~= "number" or type(strength) ~= "number" then
		return 0
	end
	local flash = StormPlan.envelope(now - at, FLASH) * strength
	if flash > 0 then
		local camera = workspace.CurrentCamera
		if camera ~= nil and TowerSound.at(camera.CFrame.Position).residence then
			return 0
		end
	end
	return flash
end

-- the weather's weights at server time `now`, the sky's place t and the floor's weight w
local function weatherAt(now: number, t: number, w: number, flash: number): Weather
	local camera = workspace.CurrentCamera
	local world = v[N.Inst.WeatherWorld]
	local outside = w
	if camera ~= nil and world ~= nil then
		outside = Outdoors.weight(w, camera.CFrame.Position.Y, world.StreetTop, STREET.band)
	end
	local mistTarget = 0
	if mistMarks ~= nil and DawnMist.armed(v[N.Attr.MistNight], v[N.Attr.NightCount]) then
		mistTarget = DawnMist.weight(t, mistMarks)
	end
	local rain = v.Rain -- the rain's fades set the fog's pace
	local weatherDt = if weatherUpdatedAt ~= nil then now - weatherUpdatedAt else 0
	local fog = if rain ~= nil
		then DawnMist.toward(mistShown, mistTarget, weatherDt, rain.inS, rain.outS)
		else mistTarget
	mistShown, weatherUpdatedAt = fog, now
	local rainShown = rainLevel(sync, now)
	local mist = DawnMist.clearOf(fog, rainShown) * w
	if flash > 0 then
		local calm = world ~= nil and player ~= nil and player:GetAttribute(world.ReduceMotion) == true
		flash = flash * (if calm then FLASH.calmScale else 1) * outside
	end
	local covered = false -- no mask yet (SkyMaskLive.ready false): the haze stays as it is
	if camera ~= nil and mask.ready() then
		local eye = camera.CFrame.Position
		covered = mask.covered(eye.X, eye.Y, eye.Z)
	end
	local outdoor = IndoorHaze.toward(outdoorShown, covered, weatherDt, v.Interiors.EaseS)
	outdoorShown = outdoor
	return { rain = rainShown * outside, mist = mist, flash = flash, outdoor = outdoor }
end

-- ---------------------------------------------------------------- the interior zones
local zones: { [BasePart]: true } = {} -- the tagged zone parts, as a set
local function addZone(inst: Instance)
	if inst:IsA("BasePart") then
		zones[inst] = true
	end
end
local function removeZone(inst: Instance)
	if inst:IsA("BasePart") then
		zones[inst] = nil
	end
end
local zoneTag: string = v.Interiors.Tag
for _, part in CollectionService:GetTagged(zoneTag) do
	addZone(part)
end
table.insert(connections, CollectionService:GetInstanceAddedSignal(zoneTag):Connect(addZone))
table.insert(connections, CollectionService:GetInstanceRemovedSignal(zoneTag):Connect(removeZone))

-- the Seoul plan's zones: the stadium's bowl
local roof = DryZoneLive.new("SkyCycle")

-- the entry of the darkest zone holding the camera, or nil
local function interiorEntry(): Interior.Entry?
	local camera = workspace.CurrentCamera
	if camera == nil then
		return nil
	end
	local at = camera.CFrame.Position
	local held = if #bowlEntries > 0 and roof.bowl(at.X, at.Y, at.Z) then bowlEntries else nil
	local I = v.Interiors
	local list: { Interior.Zone } = {}
	for part in zones do
		local cf = part.CFrame
		local name = part:GetAttribute(I.Attribute)
		local zone: Interior.Zone = {
			pos = cf.Position,
			x = cf.XVector,
			y = cf.YVector,
			z = cf.ZVector,
			size = part.Size,
			name = if type(name) == "string" then name else nil,
		}
		table.insert(list, zone)
	end
	return Interior.pick(at, list, I.Entries, held)
end
local inside = Interior.new()

-- ---------------------------------------------------------------- the update
local shown: Look? = nil -- the look last applied, before the floor's weight
local easeAt: number?, easeFrom: Look? = nil, nil -- the CueAt being eased from, and the look the ease starts at
local lastAt, lastW = -math.huge, nil :: number?
local lastScale: number?, lastExposure: number? = nil, nil
local lastEasing = false -- whether the interior's ease ran at the last update (its Scale factors moved)
local wasFlashing = false -- reapply the unlit look on the first frame after entry or expiry
local warnedClock = false -- a SkySync without CycleStart is warned of once

-- the ease toward the latest cue's look at `now`: its weight while it runs (nil once it is done or with no cue)
local function easeWeight(now: number): number?
	local cueAt = v.CueAt
	if type(cueAt) ~= "number" then
		return nil
	end
	if cueAt ~= easeAt then
		easeAt = cueAt
		easeFrom = if shown ~= nil then shown else lookAt(v.CueFrom)
	end
	local f = (now - cueAt) / v.Ease
	return if f < 1 then smooth(f) else nil
end

local function update(dt: number)
	if dirty then
		dirty = false
		load()
	end
	local now = workspace:GetServerTimeNow()
	local t = SkyClock.skyAt(v, period, now)
	if t == nil then
		if not warnedClock then
			warnedClock = true
			warn("SkyCycle: SkySync has no CycleStart; the sky keeps its look until it has")
		end
		return
	end
	local k = easeWeight(now)
	local w = floorWeight()
	local scale, exposure, easing, scales = Interior.step(inside, interiorEntry(), dt, v.Interiors.EaseS)
	-- the ease's last step (easing just ended) still moved the Scale factors
	local moved = w ~= lastW or scale ~= lastScale or exposure ~= lastExposure or easing or lastEasing
	lastEasing = easing
	local flash = flashAt(now)
	if k ~= nil or moved or flash > 0 or wasFlashing or os.clock() - lastAt >= v.UpdateInterval then
		local look = lookAt(t)
		if k ~= nil and easeFrom ~= nil then
			local clock = nearer(easeFrom.ClockTime, look.ClockTime, k)
			look = mix(easeFrom, look, k)
			look.ClockTime = clock
		end
		apply(look, w, weatherAt(now, t, w, flash), { scale = scale, exposure = exposure, scales = scales })
		wasFlashing = flash > 0
		shown, lastW, lastAt = look, w, os.clock()
		lastScale, lastExposure = scale, exposure
	end
end
table.insert(connections, RunService.Heartbeat:Connect(update))

-- this script's connections end with it
table.insert(
	connections,
	script.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
	end)
)
