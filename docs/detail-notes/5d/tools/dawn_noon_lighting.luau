-- dawn_noon_lighting.luau (b3, phase 5d test tool; not shipped, nothing requires it)
-- Datamodel: Edit (execute_luau datamodel_type "Edit"). Transient: it changes only Lighting.ClockTime and
-- restores every recorded value before it returns.
-- What it does: records Lighting and every child of Lighting (Atmosphere, Sky, the post-effects) by a fixed
-- property list; steps ClockTime over DAWN, NOON and DUSK (the parameters below), reading the sun's
-- and the moon's bearing and altitude (bearing atan2(x, -z) from north, clockwise; altitude asin(y)); bisects the
-- sun's rise and the moon's set (altitude crossing 0) inside DAWN and the sun's set and moon's rise inside DUSK; restores and
-- re-reads every recorded value and returns one line saying whether each came back exactly.
-- Output: "t sunB sunA moonB moonA" rows (degrees, 2 dp), then the crossings, then the restore line.
-- Parameters (edit here):
local DAWN = { from = 4.5, to = 7.0, step = 0.05 }
local NOON = { from = 11.5, to = 12.5, step = 0.25 }
local DUSK = { from = 17.5, to = 19.5, step = 0.05 } -- the measured side, to compare its crossings with the switches
local BISECT_TOL = 1e-5 -- hours: stop bisecting when the bracket is narrower than this (about 0.04 s of game time)
-- --------------------------------------------------------------------------------------------------------------

local Lighting = game:GetService("Lighting")

-- the properties recorded per class (pcall'd: one the capability level can't read is reported, not fatal)
local PROPS = {
	Lighting = {
		"ClockTime", "GeographicLatitude", "Brightness", "Ambient", "OutdoorAmbient", "ExposureCompensation",
		"ColorShift_Top", "ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "GlobalShadows",
		"ShadowSoftness", "FogStart", "FogEnd", "FogColor", "LightingStyle", "PrioritizeLightingQuality",
	},
	Atmosphere = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" },
	Sky = {
		"CelestialBodiesShown", "MoonAngularSize", "SunAngularSize", "StarCount", "SkyboxOrientation", "SkyboxBk",
		"SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SunTextureId", "MoonTextureId",
	},
	BloomEffect = { "Enabled", "Intensity", "Size", "Threshold" },
	SunRaysEffect = { "Enabled", "Intensity", "Spread" },
	ColorCorrectionEffect = { "Enabled", "Brightness", "Contrast", "Saturation", "TintColor" },
	DepthOfFieldEffect = { "Enabled", "FarIntensity", "FocusDistance", "InFocusRadius", "NearIntensity" },
	BlurEffect = { "Enabled", "Size" },
}

-- record: { inst, prop, value } for every readable property
local record, unread = {}, {}
local function take(inst)
	local list = PROPS[inst.ClassName]
	if not list then
		return
	end
	for _, prop in list do
		local ok, value = pcall(function()
			return (inst :: any)[prop]
		end)
		if ok then
			table.insert(record, { inst = inst, prop = prop, value = value })
		else
			table.insert(unread, inst.Name .. "." .. prop)
		end
	end
end
take(Lighting)
for _, child in Lighting:GetChildren() do
	take(child)
end
local clock0 = Lighting.ClockTime

local function dirAt(t)
	Lighting.ClockTime = t
	return Lighting:GetSunDirection(), Lighting:GetMoonDirection()
end

-- does GetSunDirection follow a ClockTime write at once, or only after a frame? (checked, not assumed)
local settle = false
do
	local a = dirAt(DAWN.from)
	local b = dirAt(NOON.from)
	if (a - b).Magnitude < 1e-6 then
		settle = true
	end
end
local function read(t)
	Lighting.ClockTime = t
	if settle then
		task.wait()
	end
	return Lighting:GetSunDirection(), Lighting:GetMoonDirection()
end

local function bearing(d)
	return math.deg(math.atan2(d.X, -d.Z)) % 360
end
local function altitude(d)
	return math.deg(math.asin(math.clamp(d.Y, -1, 1)))
end

local out = { ("settle=%s"):format(tostring(settle)), "t sunB sunA moonB moonA" }
local samples = {}
local function sweep(r)
	local n = math.floor((r.to - r.from) / r.step + 0.5)
	for i = 0, n do
		local t = r.from + i * r.step
		local s, m = read(t)
		table.insert(samples, { t = t, sun = altitude(s), moon = altitude(m) })
		table.insert(out, ("%.2f %.2f %.2f %.2f %.2f"):format(t, bearing(s), altitude(s), bearing(m), altitude(m)))
	end
end
local dawnCount = 0

-- bisect a sign change of f between a (f < 0 side `neg`) and b
local function bisect(a, b, f)
	local fa = f(a)
	for _ = 1, 60 do
		if b - a < BISECT_TOL then
			break
		end
		local mid = (a + b) / 2
		local fm = f(mid)
		if (fm < 0) == (fa < 0) then
			a, fa = mid, fm
		else
			b = mid
		end
	end
	return (a + b) / 2
end
local function crossing(name, key, upward, pick, lo, hi)
	for i = lo, hi - 1 do
		local p, q = samples[i], samples[i + 1]
		local rising = p[key] < 0 and q[key] >= 0
		local falling = p[key] >= 0 and q[key] < 0
		if (upward and rising) or (not upward and falling) then
			local t = bisect(p.t, q.t, function(x)
				local s, m = read(x)
				return altitude(pick(s, m))
			end)
			local s, m = read(t)
			local d = pick(s, m)
			table.insert(out, ("%s %.5f bearing %.2f alt %.4f"):format(name, t, bearing(d), altitude(d)))
			return
		end
	end
	table.insert(out, name .. " none in " .. samples[lo].t .. ".." .. samples[hi].t)
end
-- the measurement, in a pcall so an error still restores everything below
local measured, failure = pcall(function()
	sweep(DAWN)
	dawnCount = #samples
	sweep(NOON)
	local duskFrom = #samples + 1
	sweep(DUSK)
	local sun = function(s, _)
		return s
	end
	local moon = function(_, m)
		return m
	end
	crossing("sunrise", "sun", true, sun, 1, dawnCount)
	crossing("moonset", "moon", false, moon, 1, dawnCount)
	crossing("sunset", "sun", false, sun, duskFrom, #samples)
	crossing("moonrise", "moon", true, moon, duskFrom, #samples)
end)
if not measured then
	table.insert(out, "ERROR " .. tostring(failure))
end

-- restore every recorded value (ClockTime last, so nothing above can move it again), then re-read
for _, r in record do
	if not (r.inst == Lighting and r.prop == "ClockTime") then
		pcall(function()
			(r.inst :: any)[r.prop] = r.value
		end)
	end
end
Lighting.ClockTime = clock0
local bad = {}
for _, r in record do
	local ok, now = pcall(function()
		return (r.inst :: any)[r.prop]
	end)
	if not ok or now ~= r.value then
		table.insert(bad, ("%s.%s=%s want %s"):format(r.inst.Name, r.prop, tostring(now), tostring(r.value)))
	end
end
table.insert(out, ("restore: %d recorded, %d differ%s; ClockTime %s; unreadable: %s"):format(
	#record, #bad, #bad > 0 and (" [" .. table.concat(bad, "; ") .. "]") or "", tostring(Lighting.ClockTime),
	#unread > 0 and table.concat(unread, ",") or "none"))
return table.concat(out, "\n")
