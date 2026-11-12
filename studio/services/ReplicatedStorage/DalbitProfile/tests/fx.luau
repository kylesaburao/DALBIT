-- Offline test for the worn pieces' moving looks, pure module ProfileFxRules, on its own stand-in values (the maths,
-- not Kit's tuning; tests/parts.luau holds the real Kit.Profile.Effects to the same shape). It catches: a Pulse that
-- moves outside ECLIPSE (no beat) or doesn't peak on the beat; a glow level that leaves 1 - Depth..1; a Shimmer that
-- doesn't follow the beat or stands still; a Breathe or Drift that doesn't start at rest, reach its other end at half
-- its period and return at the period; a drifting colour mix outside 0..1; a transparency that is not the rest value
-- at level 1 and fully clear at level 0. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitProfile/tests/fx.luau
local ProfileFxRules = require("../ProfileFxRules")

local Fx = { Pulse = "Pulse", Shimmer = "Shimmer", Breathe = "Breathe", Drift = "Drift" }
local E = {
	Pulse = { Depth = 0.5 },
	Shimmer = { PeriodA = 2, PeriodB = 3, Depth = 0.4, BeatDepth = 0.5 },
	Breathe = { Period = 4, Depth = 0.5 },
	Drift = { Period = 10 },
}
local EPS = 1e-9

local passed, failed = 0, {}
local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name)
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end
local function near(a, b, msg)
	assert(math.abs(a - b) < EPS, `{msg}: {a} vs {b}`)
end

test("Pulse is steady without a beat and dips Depth between beats", function()
	for _, t in { 0, 1.3, 7 } do
		near(ProfileFxRules.level(Fx, E, Fx.Pulse, t, nil), 1, "no beat")
	end
	near(ProfileFxRules.level(Fx, E, Fx.Pulse, 3, 1), 1, "on the beat")
	near(ProfileFxRules.level(Fx, E, Fx.Pulse, 3, 0), 1 - E.Pulse.Depth, "between beats")
	near(ProfileFxRules.level(Fx, E, Fx.Pulse, 3, 5), 1, "a beat above 1 is clamped")
end)

test("Shimmer stays in range, moves with time, and follows the beat in ECLIPSE", function()
	local lo, hi = math.huge, -math.huge
	for i = 0, 600 do
		local v = ProfileFxRules.level(Fx, E, Fx.Shimmer, i * 0.05, nil)
		lo, hi = math.min(lo, v), math.max(hi, v)
	end
	assert(lo >= 1 - E.Shimmer.Depth - EPS and hi <= 1 + EPS, `range {lo}..{hi}`)
	assert(hi - lo > E.Shimmer.Depth / 2, "stands nearly still")
	local with = ProfileFxRules.level(Fx, E, Fx.Shimmer, 0.7, 0)
	local without = ProfileFxRules.level(Fx, E, Fx.Shimmer, 0.7, nil)
	near(with, without * (1 - E.Shimmer.BeatDepth), "beat factor")
	near(ProfileFxRules.level(Fx, E, Fx.Shimmer, 0.7, 1), without, "on the beat")
end)

test("Breathe starts lit, dips Depth at half its period and returns", function()
	near(ProfileFxRules.level(Fx, E, Fx.Breathe, 0, nil), 1, "start")
	near(ProfileFxRules.level(Fx, E, Fx.Breathe, E.Breathe.Period / 2, nil), 1 - E.Breathe.Depth, "half")
	near(ProfileFxRules.level(Fx, E, Fx.Breathe, E.Breathe.Period, nil), 1, "period")
end)

test("Drift's mix runs 0 to 1 and back over its period", function()
	near(ProfileFxRules.mix(E, 0), 0, "start")
	near(ProfileFxRules.mix(E, E.Drift.Period / 2), 1, "half")
	near(ProfileFxRules.mix(E, E.Drift.Period), 0, "period")
	for i = 0, 200 do
		local m = ProfileFxRules.mix(E, i * 0.37)
		assert(m >= -EPS and m <= 1 + EPS, "mix out of range")
	end
end)

test("isGlow names the glow effects and not Drift; an unknown effect is steady", function()
	assert(
		ProfileFxRules.isGlow(Fx, Fx.Pulse)
			and ProfileFxRules.isGlow(Fx, Fx.Shimmer)
			and ProfileFxRules.isGlow(Fx, Fx.Breathe),
		"a glow effect is not a glow"
	)
	assert(
		not ProfileFxRules.isGlow(Fx, Fx.Drift) and not ProfileFxRules.isGlow(Fx, "Other"),
		"Drift or an unknown glows"
	)
	near(ProfileFxRules.level(Fx, E, "Other", 1, 0), 1, "unknown")
end)

test("transparency is the rest value at level 1 and clear at level 0", function()
	near(ProfileFxRules.transparency(0.3, 1), 0.3, "lit")
	near(ProfileFxRules.transparency(0.3, 0), 1, "dark")
	near(ProfileFxRules.transparency(0, 0.5), 0.5, "half")
end)

test("a lightstick reads ClubRig's beat in ECLIPSE, the hall's pulse in the hall, and nothing elsewhere", function()
	assert(ProfileFxRules.beatAt(0.6, true, 0.2, false) == 0.6, "in ECLIPSE")
	assert(ProfileFxRules.beatAt(0.6, false, 0.2, true) == 0.2, "in the hall")
	assert(ProfileFxRules.beatAt(0.6, false, 0.2, false) == nil, "elsewhere")
	assert(ProfileFxRules.beatAt(nil, true, nil, false) == nil, "in ECLIPSE with the rig not streamed in")
	assert(ProfileFxRules.beatAt(nil, false, nil, true) == nil, "in the hall with its lights idle")
	assert(ProfileFxRules.beatAt(0.6, true, 0.2, true) == 0.6, "both: ECLIPSE's rig wins")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("fx tests failed: " .. table.concat(failed, "; "))
end
