--!strict
-- Offline tests for the panel glass by daylight (brief 61 item 125): the pure chooser
-- studio/player/client/GlassDaylight.luau (day or night glass by the sky's ClockTime against the sun's hours and the
-- margin) on stand-in values, and Kit.Display's glass tokens (GlassTransparencyDay, GlassTransparencyNight,
-- GlassDayMarginHours) read from Kit: present, transparencies in 0..1, the margin leaving some day. Run from the repo
-- root:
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
	eq(GlassDaylight.transparency(12, SUN, GLASS), GLASS.day, "noon")
	eq(GlassDaylight.transparency(SUN.rise + GLASS.marginHours, SUN, GLASS), GLASS.day, "the margin's end after rise")
	eq(GlassDaylight.isDay(SUN.set - GLASS.marginHours, SUN, GLASS.marginHours), false, "the margin before set")
end)

test("by night and inside the margins the night glass", function()
	eq(GlassDaylight.transparency(0, SUN, GLASS), GLASS.night, "midnight")
	eq(GlassDaylight.transparency(23.5, SUN, GLASS), GLASS.night, "late")
	eq(GlassDaylight.transparency(SUN.rise + GLASS.marginHours / 2, SUN, GLASS), GLASS.night, "just after rise")
	eq(GlassDaylight.transparency(SUN.set - GLASS.marginHours / 2, SUN, GLASS), GLASS.night, "just before set")
end)

test("no margin: day is exactly while the sun is up", function()
	eq(GlassDaylight.isDay(SUN.rise, SUN, 0), true, "at rise")
	eq(GlassDaylight.isDay(SUN.set, SUN, 0), false, "at set")
end)

test("Kit.Display's glass tokens: transparencies in 0..1, a margin that leaves some day", function()
	for _, name in { "GlassTransparencyDay", "GlassTransparencyNight" } do
		local v = D[name]
		eq(type(v), "number", name)
		assert(v >= 0 and v <= 1, name .. " is no transparency")
	end
	local margin, sun = D.GlassDayMarginHours, Kit.Atmosphere.Sun
	eq(type(margin), "number", "GlassDayMarginHours")
	assert(margin >= 0 and sun.rise + margin < sun.set - margin, "GlassDayMarginHours leaves no day")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("glass_daylight: " .. table.concat(failed, "; "))
end
