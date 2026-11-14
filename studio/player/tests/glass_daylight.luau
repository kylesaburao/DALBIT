--!strict
-- Offline tests for the panel glass by daylight (brief 61 items 125 and 136): the pure chooser
-- studio/player/client/GlassDaylight.luau (day glass outdoors by the sky's ClockTime against the sun's hours and the
-- margin, night glass otherwise; outdoors in an outdoor area or an outdoor seat) on stand-in values, and Kit.Display's
-- glass tokens (GlassTransparencyDay, GlassTransparencyNight, GlassDayMarginHours, GlassDayAreas) read from Kit: the day
-- glass the more opaque, the margin leaving some day, Kit's glass outdoors at noon and indoors at night. Run from the
-- repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/glass_daylight.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local GlassDaylight = require("../client/GlassDaylight")
local KitArg = require("./kit_arg")

local Kit = KitArg.load(...)
local D = Kit.Display

-- stand-ins: any sun and any two distinct glass strengths (exact in binary)
local SUN: GlassDaylight.Sun = { rise = 6, set = 18 }
local GLASS: GlassDaylight.Glass = { day = 0.25, night = 0.5, marginHours = 1 }
local OUTDOORS, INDOORS = "Out", "In"
local AREAS = { OUTDOORS }

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

test("by day the day glass, from rise + margin up to set - margin", function()
	eq(GlassDaylight.transparency(12, SUN, GLASS, true), GLASS.day, "noon")
	eq(
		GlassDaylight.transparency(SUN.rise + GLASS.marginHours, SUN, GLASS, true),
		GLASS.day,
		"the margin's end after rise"
	)
	eq(GlassDaylight.isDay(SUN.set - GLASS.marginHours, SUN, GLASS.marginHours), false, "the margin before set")
end)

test("by night and inside the margins the night glass", function()
	eq(GlassDaylight.transparency(0, SUN, GLASS, true), GLASS.night, "midnight")
	eq(GlassDaylight.transparency(23.5, SUN, GLASS, true), GLASS.night, "late")
	eq(GlassDaylight.transparency(SUN.rise + GLASS.marginHours / 2, SUN, GLASS, true), GLASS.night, "just after rise")
	eq(GlassDaylight.transparency(SUN.set - GLASS.marginHours / 2, SUN, GLASS, true), GLASS.night, "just before set")
end)

test("no margin: day is exactly while the sun is up", function()
	eq(GlassDaylight.isDay(SUN.rise, SUN, 0), true, "at rise")
	eq(GlassDaylight.isDay(SUN.set, SUN, 0), false, "at set")
end)

test("indoors the night glass at every hour", function()
	eq(GlassDaylight.transparency(12, SUN, GLASS, false), GLASS.night, "noon")
	eq(GlassDaylight.transparency(0, SUN, GLASS, false), GLASS.night, "midnight")
end)

test("outdoors: only the outdoor areas; no area is not outdoors", function()
	eq(GlassDaylight.isOutdoors(OUTDOORS, AREAS, false), true, "an outdoor area")
	eq(GlassDaylight.isOutdoors(INDOORS, AREAS, false), false, "an indoor area")
	eq(GlassDaylight.isOutdoors(nil, AREAS, false), false, "no area")
end)

test("outdoors: an outdoor seat counts whatever the area; the day glass by day only", function()
	eq(GlassDaylight.isOutdoors(OUTDOORS, AREAS, true), true, "seated in an outdoor area")
	eq(GlassDaylight.isOutdoors(INDOORS, AREAS, true), true, "seated in an indoor area")
	local outdoors = GlassDaylight.isOutdoors(nil, AREAS, true)
	eq(outdoors, true, "seated outside every area")
	eq(GlassDaylight.transparency(12, SUN, GLASS, outdoors), GLASS.day, "seated at noon")
	eq(GlassDaylight.transparency(0, SUN, GLASS, outdoors), GLASS.night, "seated at midnight")
end)

test("Kit.Display's glass tokens: the day glass more opaque, a margin that leaves some day", function()
	for _, name in { "GlassTransparencyDay", "GlassTransparencyNight" } do
		local v = D[name]
		eq(type(v), "number", name)
		assert(v >= 0 and v <= 1, name .. " is no transparency")
	end
	assert(D.GlassTransparencyDay < D.GlassTransparencyNight, "the day glass is no more opaque than the night glass")
	eq(D.GlassTransparencyNight, D.GlassTransparency, "the night glass is the house glass")
	local margin, sun = D.GlassDayMarginHours, Kit.Atmosphere.Sun
	eq(type(margin), "number", "GlassDayMarginHours")
	assert(margin >= 0 and sun.rise + margin < sun.set - margin, "GlassDayMarginHours leaves no day")
end)

test("Kit's glass: the day glass outdoors at noon, the night glass indoors and at midnight", function()
	local sun = Kit.Atmosphere.Sun
	local glass: GlassDaylight.Glass =
		{ day = D.GlassTransparencyDay, night = D.GlassTransparencyNight, marginHours = D.GlassDayMarginHours }
	local areas = string.split(D.GlassDayAreas, ",")
	local noon = (sun.rise + sun.set) / 2
	for _, area in areas do
		eq(GlassDaylight.transparency(noon, sun, glass, GlassDaylight.isOutdoors(area, areas, false)), glass.day, area)
	end
	eq(GlassDaylight.transparency(0, sun, glass, true), glass.night, "outdoors at midnight")
	for _, area in Kit.Profile.VisitAreas do
		if table.find(areas, area) == nil then
			eq(
				GlassDaylight.transparency(noon, sun, glass, GlassDaylight.isOutdoors(area, areas, false)),
				glass.night,
				area
			)
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("glass_daylight: " .. table.concat(failed, "; "))
end
