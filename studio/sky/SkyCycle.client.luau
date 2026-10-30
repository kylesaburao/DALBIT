-- The dusk-to-night cycle (phase 5d; docs/detail-notes/5d/time-of-day.md), on each client: from
-- ReplicatedStorage.SkySync (ServerScriptService.DalbitSky.Sky publishes it from Kit.Atmosphere) it works out where
-- the cycle stands and sets Lighting, its Atmosphere, Sky, SunRaysEffect and ColorCorrectionEffect locally, so
-- nothing replicates and the saved place stays at Golden.
--
-- Where the cycle stands: the server time since CycleStart, modulo the period (the Segments' seconds, then the
-- skip's inS + holdS + outS), or HoldAt while held. In a segment, every value is its `from` key's interpolated into
-- its `to` key's by how far the segment has run (numbers linearly, colours by Color3:Lerp; ClockTime with them, so
-- it is the same as interpolating by ClockTime). In the skip, the look is NightEnd's until the middle of the hold
-- and Golden's after it, under the cloud and the dip: the cloud rises over inS, holds for holdS and clears over
-- outS, taking Skip.Cloud's properties to their targets; the dip goes down over dipS to the switch and back over
-- dipS after it, taking Skip.Dip's.
-- The floor: the camera's height gives a weight from 0 below LowerTop (the lower floor) to 1 above MainEye (the
-- main floor and outside); with no camera it is 1. ExposureCompensation runs from LowerExposure to the look's by
-- it; the cloud is scaled by it and the dip by its complement, so the club never fogs and the main floor never
-- blinks, and the stair blends the two.
-- The moonrise: the engine switches the moon's light on at once, at full strength, somewhere in Moonrise's early..late
-- (ClockTimes), so Brightness is 0 across that bracket and eases (smoothstep) back to the look's over `fade` either
-- side of it. It goes by the ClockTime shown, so it holds under every cue: a hold inside it stays dark, a jump to
-- Night (past it) or an ease through it passes it softly, and the skip jumps the clock past it behind the cloud.
-- Rain: the rain level (RainLevel, 0..1) times the floor's weight takes the look by Rain.Shift (added) and
-- Rain.Scale (multiplied at full rain), so a shower greys and dims the main floor and outside, never the club.
-- Cues: when CueAt changes, the look eases from the one shown to the new one over Ease seconds; a client that
-- joins during an ease starts it from the look at CueFrom.
-- Each group of values is set on the instance of its name's class, the Lighting service or Lighting's first child
-- of that class; one that is missing is left alone. A property no key sets (ColorCorrection's Brightness) rests at
-- the instance's own value, read before the first write.
-- It updates every UpdateInterval seconds, and every frame while the skip or an ease runs or the camera moves
-- between the floors. SkySync's values are read again after any of its attributes changes.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.SkyCycle. Mirror of studio/sky/SkyCycle.client.luau in
-- the project folder.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local read = require(script.Parent:WaitForChild("SkyRead"))
local rainLevel = require(script.Parent:WaitForChild("RainLevel"))

local sync = ReplicatedStorage:WaitForChild("SkySync")

-- ---------------------------------------------------------------- the published values
local v -- SkySync's values
local segments, cycleS, switchS, period
local function load()
	v = read(sync)
	-- the Segments in order (their Configurations are named by index), and the cycle's times derived from them
	segments, cycleS = {}, 0
	while v.Segments[tostring(#segments + 1)] do
		local seg = v.Segments[tostring(#segments + 1)]
		table.insert(segments, seg)
		cycleS += seg.seconds
	end
	local skip = v.Skip
	switchS = cycleS + skip.inS + skip.holdS / 2 -- the switch, at the middle of the cloud's hold
	period = cycleS + skip.inS + skip.holdS + skip.outS
end
load()

local dirty = false
local function mark()
	dirty = true
end
sync.AttributeChanged:Connect(mark)
for _, d in sync:GetDescendants() do
	if d:IsA("Configuration") then
		d.AttributeChanged:Connect(mark)
	end
end

-- ---------------------------------------------------------------- looks
local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- a and b blended by k: tables entry by entry, colours by Lerp, numbers linearly
local function mix(a, b, k)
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

-- the look t seconds into the cycle: a key's ClockTime and groups, with how far in the cloud and the dip are
local function lookAt(t)
	local keys = v.Keys
	if t < cycleS then
		local into = t
		for _, seg in segments do
			if into < seg.seconds then
				local look = mix(keys[seg.from], keys[seg.to], into / seg.seconds)
				look.cloud, look.dip = 0, 0
				return look
			end
			into -= seg.seconds
		end
	end
	local skip = v.Skip
	local look = table.clone(keys[if t < switchS then segments[#segments].to else segments[1].from])
	local s = t - cycleS
	if s < skip.inS then
		look.cloud = smooth(s / skip.inS)
	else
		look.cloud = 1 - smooth((s - skip.inS - skip.holdS) / skip.outS)
	end
	look.dip = 1 - smooth(math.abs(t - switchS) / skip.dipS)
	return look
end

-- ---------------------------------------------------------------- applying a look
local function target(group)
	if group == Lighting.ClassName then
		return Lighting
	end
	return Lighting:FindFirstChildOfClass(group)
end

-- instance -> property -> its own value, read before this script first writes it
local rest = setmetatable({}, { __mode = "k" })
local function restOf(inst, prop)
	local r = rest[inst]
	if not r then
		r = {}
		rest[inst] = r
	end
	if r[prop] == nil then
		r[prop] = inst[prop]
	end
	return r[prop]
end

-- take out's values (group -> property -> value) by `changes` (group -> property -> change) with how(value,
-- change), from the instance's rest value where the look has none
local function each(out, changes, how)
	for group, props in changes do
		local inst = target(group)
		if inst then
			local values = out[group] or {}
			out[group] = values
			for prop, change in props do
				local base = values[prop]
				if base == nil then
					base = restOf(inst, prop)
				end
				values[prop] = how(base, change)
			end
		end
	end
end

-- take out's values toward `targets` (group -> property -> value) by k
local function toward(out, targets, k)
	each(out, targets, function(base, value)
		return mix(base, value, k)
	end)
end

local function apply(look, w, r)
	-- the look's groups, copied so the published tables are never written
	local out = {}
	for group, props in look do
		if type(props) == "table" then
			out[group] = table.clone(props)
		end
	end
	local skip = v.Skip
	toward(out, skip.Cloud, look.cloud * w)
	toward(out, skip.Dip, look.dip * (1 - w))
	local rain = v.Rain
	if rain and r * w > 0 then
		local k = r * w
		each(out, rain.Shift, function(base, d)
			return base + d * k
		end)
		each(out, rain.Scale, function(base, s)
			return base * (1 + (s - 1) * k)
		end)
	end
	local l = out[Lighting.ClassName]
	l.ExposureCompensation = mix(v.LowerExposure, l.ExposureCompensation, w)
	-- the moonrise: the light's strength 0 across the measured switch, eased to and from it over `fade`
	local moon = v.Moonrise
	local c = look.ClockTime
	l.Brightness *= smooth(math.max(moon.early - c, c - moon.late, 0) / moon.fade)
	Lighting.ClockTime = look.ClockTime
	for group, props in out do
		local inst = target(group)
		if inst then
			for prop, value in props do
				if prop == "StarCount" then
					value = math.round(value) -- an integer property: whole stars
				end
				inst[prop] = value
			end
		end
	end
end

-- 0 on the lower floor to 1 on the main floor and outside, by the camera's height
local function floorWeight()
	local camera = workspace.CurrentCamera
	if not camera then
		return 1 -- no camera: the main floor's look
	end
	local lo, hi = v.LowerTop, v.MainEye
	return math.clamp((camera.CFrame.Position.Y - lo) / (hi - lo), 0, 1)
end

-- ---------------------------------------------------------------- the update
local shown = nil -- the look last applied, before the floor's weight
local easeAt, easeFrom = nil, nil -- the CueAt being eased from, and the look the ease starts at
local lastAt, lastW = -math.huge, nil

RunService.Heartbeat:Connect(function()
	if dirty then
		dirty = false
		load()
	end
	local now = workspace:GetServerTimeNow()
	local hold = v.HoldAt
	local t = if type(hold) == "number" then hold else (now - v.CycleStart) % period
	-- an ease toward the look of the latest cue
	local k = nil
	local cueAt = v.CueAt
	if type(cueAt) == "number" then
		if cueAt ~= easeAt then
			easeAt = cueAt
			easeFrom = shown or lookAt(v.CueFrom)
		end
		local f = (now - cueAt) / v.Ease
		if f < 1 then
			k = smooth(f)
		end
	end
	local w = floorWeight()
	if k or t >= cycleS or w ~= lastW or os.clock() - lastAt >= v.UpdateInterval then
		local look = lookAt(t)
		if k then
			look = mix(easeFrom, look, k)
		end
		apply(look, w, rainLevel(sync, now))
		shown, lastW, lastAt = look, w, os.clock()
	end
end)
