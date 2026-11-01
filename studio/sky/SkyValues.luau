--!strict
-- The sky's values as ServerScriptService.DalbitSky.Sky publishes them on SkySync (phase 5d; docs/detail-notes/5d/
-- time-of-day.md section 7), checked and derived from Kit, Plan, ContextPlan and Context as passed in. It asserts at
-- the server's start what the clients rely on, and returns the tables Sky publishes:
--   SkyValues.cycle(Kit) -> Cycle
--     every key carries Golden's groups and properties and no others (so a client can interpolate any two), the
--     segments loop (each starts where the last ended) and their keys' ClockTimes go once round the day. keyAt: each
--     segment's start, seconds into the cycle, by its `from` key; period: the segments' whole length. moonrise and
--     moonset (Kit.Atmosphere.Moonrise and its mirror about noon, by Sun): each bracket's early and late ClockTimes
--     and fadeS turned into ClockTime at the pace of the segment the bracket falls in, every fade inside that segment
--     (so a jump to its keys never lands in one). rainFrom and rainBy: Rain.night's keys' starts, a shower's window
--     (the longest asserted to fit). dusk and dawn: Kit.Atmosphere.Night's keys' starts, as NightCount.cycle reads
--     them (asserted), with the staff event's sky (Event.sky) in the night.
--   SkyValues.city(Kit, CP, Context) -> the City table: ContextPlan.CITY with Towers (each skyline tower's tier by its
--     name) and Glow (Context.Finish.NightGlow's colour, the Kit.Atmosphere.CityGlow keys' ClockTimes as from and to,
--     and steps); each window is checked to end by the full_by key's ClockTime.
--   SkyValues.dayNight(Kit, CP) -> the DayNight table: Kit.Atmosphere.DayNight with `off` as Off (its Material by
--     name, its Color and its Reflectance); the street's hour is checked to be no earlier than City's full_by key, so
--     the city wakes down to the street.
--   SkyValues.clouds(Kit, CP) -> the Clouds table without its Carriers: ContextPlan.CLOUDS's look (the texture
--     Kit.Detail.HAZE_TEXTURE, Colors as Color3 by key).
--   SkyValues.rain(Kit) -> the Rain table without its Carriers: Kit.Atmosphere.Rain with Drop's texture
--     Kit.Detail.HAZE_TEXTURE.
-- ModuleScript at ServerScriptService.DalbitSky.SkyValues. Mirror of studio/sky/SkyValues.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local NightCount = require(ReplicatedStorage.DalbitSky.NightCount)

-- the modules passed in, typed from their fixed places (types only; Sky requires them)
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type Atmosphere = typeof(require(ServerStorage.DalbitBuild.Kit).Atmosphere)
type ContextPlanApi = typeof(require(ServerStorage.DalbitContext.ContextPlan))
type ContextApi = typeof(require(ServerStorage.DalbitContext.Context))

local SkyValues = {}

export type Bracket = { early: number, late: number, fade: number }
export type Cycle = {
	keyAt: { [string]: number },
	period: number,
	moonrise: Bracket,
	moonset: Bracket,
	rainFrom: number,
	rainBy: number,
	dusk: number,
	dawn: number,
}

-- every group and property of key `a` is in key `b`
local function sameShape(a: { [string]: any }, b: { [string]: any }, name: string)
	for group, props in a do
		if type(props) == "table" then
			for prop in props do
				assert(
					type(b[group]) == "table" and b[group][prop] ~= nil,
					"Kit.Atmosphere.Keys." .. name .. ": " .. group .. "." .. prop .. " differs from Golden's"
				)
			end
		end
	end
end

-- each segment's start by its `from` key, and the period; the segments loop and go once round the day
local function segments(A: Atmosphere): ({ [string]: number }, number)
	local DAY = A.Sun.day
	local keyAt: { [string]: number }, period = {}, 0
	for i, seg in A.Segments do
		assert(A.Keys[seg.from] ~= nil and A.Keys[seg.to] ~= nil, "Kit.Atmosphere.Segments: a key is missing")
		local nextSeg = A.Segments[i % #A.Segments + 1]
		assert(seg.to == nextSeg.from, "Kit.Atmosphere.Segments: " .. seg.to .. " doesn't lead on to " .. nextSeg.from)
		keyAt[seg.from] = period
		period += seg.seconds
	end
	local hours = 0
	for _, seg in A.Segments do
		hours += (A.Keys[seg.to].ClockTime - A.Keys[seg.from].ClockTime) % DAY
	end
	assert(math.abs(hours - DAY) < 1e-6, "Kit.Atmosphere.Segments: the keys' ClockTimes don't go once round the day")
	return keyAt, period
end

-- the bracket from ClockTime early to late, with its fade in ClockTime, inside the one segment it falls in
local function bracket(A: Atmosphere, name: string, early: number, late: number): Bracket
	local DAY = A.Sun.day
	-- the hours from ClockTime a forward to b, through midnight
	local function ahead(a: number, b: number): number
		return (b - a) % DAY
	end
	for _, seg in A.Segments do
		local c0 = A.Keys[seg.from].ClockTime
		local span = ahead(c0, A.Keys[seg.to].ClockTime)
		local a, b = ahead(c0, early), ahead(c0, late)
		if a <= b and b <= span then
			local fade = A.Moonrise.fadeS * span / seg.seconds
			assert(
				a - fade >= 0 and b + fade <= span,
				"Kit.Atmosphere.Moonrise: the "
					.. name
					.. "'s fade reaches past the "
					.. seg.from
					.. " to "
					.. seg.to
					.. " segment"
			)
			return { early = early, late = late, fade = fade }
		end
	end
	error("Kit.Atmosphere.Moonrise: the " .. name .. "'s bracket falls in no one segment")
end

function SkyValues.cycle(Kit: KitApi): Cycle
	local A = Kit.Atmosphere
	local R = A.Rain
	local golden = A.Keys[A.Segments[1].from]
	for name, key in A.Keys do
		sameShape(golden, key, name)
		sameShape(key, golden, name)
	end
	local keyAt, period = segments(A)
	local sun = A.Sun
	local moonrise = bracket(A, "moonrise", A.Moonrise.early, A.Moonrise.late)
	local moonset = bracket(A, "moonset", sun.rise + sun.set - A.Moonrise.late, sun.rise + sun.set - A.Moonrise.early)
	-- the night, seconds into the cycle: a shower fades in from its start at the earliest and is dry by its end; the
	-- longest must fit
	local night = R.night
	local rainFrom, rainBy = keyAt[night.from], keyAt[night.to]
	assert(
		rainFrom ~= nil and rainBy ~= nil and rainFrom < rainBy,
		"Kit.Atmosphere.Rain.night: its keys don't run forward within the cycle"
	)
	assert(rainFrom + R.length.max + R.outS <= rainBy, "Kit.Atmosphere.Rain: the longest shower doesn't fit the night")
	-- the event nights' dusk and dawn, seconds into the cycle
	local cyclePeriod, dusk, dawn = NightCount.cycle(A)
	assert(
		cyclePeriod == period and dusk == keyAt[A.Night.from] and dawn == keyAt[A.Night.to],
		"NightCount.cycle doesn't read Kit.Atmosphere's cycle as the server does"
	)
	assert(
		dusk ~= nil and dawn ~= nil and dusk < dawn,
		"Kit.Atmosphere.Night: its keys don't run forward within the cycle"
	)
	-- the staff event's held sky is in the night, so an event night held there keeps going
	assert(
		NightCount.dark(keyAt[A.Event.sky], period, dusk, dawn),
		"Kit.Atmosphere.Event.sky: its key isn't in the night"
	)
	return {
		keyAt = keyAt,
		period = period,
		moonrise = moonrise,
		moonset = moonset,
		rainFrom = rainFrom,
		rainBy = rainBy,
		dusk = dusk,
		dawn = dawn,
	}
end

function SkyValues.city(Kit: KitApi, CP: ContextPlanApi, Context: ContextApi): { [string]: any }
	local A = Kit.Atmosphere
	local city: { [string]: any } = table.clone(CP.CITY)
	local fullBy = A.Keys[city.full_by]
	assert(fullBy ~= nil, "ContextPlan.CITY.full_by: no key " .. tostring(city.full_by))
	for tier, w in city.windows do
		assert(w.last <= fullBy.ClockTime, "ContextPlan.CITY.windows." .. tier .. " ends after " .. city.full_by)
	end
	local towers: { [string]: { tier: string } } = {}
	for _, t in CP.TOWERS do
		towers[t.name] = { tier = t.tier }
	end
	city.Towers = towers
	-- the lit panels' night glow: Context.Finish.NightGlow's colour, taken from the CityGlow keys' ClockTimes
	local g = A.CityGlow
	local from, to = A.Keys[g.from], A.Keys[g.to]
	assert(
		from ~= nil and to ~= nil and from.ClockTime < to.ClockTime,
		"Kit.Atmosphere.CityGlow: its keys don't run forward"
	)
	city.Glow = { Color = Context.Finish.NightGlow[2], from = from.ClockTime, to = to.ClockTime, steps = g.steps }
	return city
end

function SkyValues.dayNight(Kit: KitApi, CP: ContextPlanApi): { [string]: any }
	local A = Kit.Atmosphere
	local DN = A.DayNight
	local fullByKey = CP.CITY.full_by
	assert(
		DN.kinds[DN.street] >= A.Keys[fullByKey].ClockTime,
		"Kit.Atmosphere.DayNight: the street lights before ContextPlan.CITY." .. fullByKey
	)
	local reflectance = DN.off.Reflectance
	return {
		tag = DN.tag,
		attribute = DN.attribute,
		kinds = DN.kinds,
		sound = DN.sound,
		fade = DN.fade,
		Off = {
			Material = DN.off[1].Name,
			Color = DN.off[2],
			Reflectance = if reflectance ~= nil then reflectance else 0,
		},
	}
end

function SkyValues.clouds(Kit: KitApi, CP: ContextPlanApi): { [string]: any }
	local A = Kit.Atmosphere
	local C = CP.CLOUDS
	local colors: { [string]: Color3 } = {}
	local byKey: { [string]: { number } } = C.colors
	for key, c in byKey do
		assert(A.Keys[key] ~= nil, "ContextPlan.CLOUDS.colors: no sky key " .. key)
		colors[key] = Color3.fromRGB(c[1], c[2], c[3])
	end
	return {
		Texture = Kit.Detail.HAZE_TEXTURE,
		size = C.size,
		life = C.life,
		speed = C.speed,
		transparency = C.transparency,
		light_influence = C.light_influence,
		Colors = colors,
	}
end

function SkyValues.rain(Kit: KitApi): { [string]: any }
	local R = Kit.Atmosphere.Rain
	local rain: { [string]: any } = table.clone(R)
	local drop = table.clone(R.Drop)
	drop.Texture = Kit.Detail.HAZE_TEXTURE
	rain.Drop = drop
	return rain
end

return table.freeze(SkyValues)
