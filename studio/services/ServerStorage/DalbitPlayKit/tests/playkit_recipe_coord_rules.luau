--!strict
-- Offline tests for the coordinated-firing play recipes' judgements (ServerStorage.DalbitPlayKit.
-- PlayKitRecipeCoordRules; brief 85). They catch: a pattern or variant other than the case's passing; a then pattern that
-- never follows; a family with no fixtures found reading as lit or dark rather than not run; rows that never rise passing as
-- laid; a laser lighting before the heads passing as after them; a signature that never changes passing as moving; a
-- pointer that walks by level with every head lit read as still (CAROUSEL), or a held level read as walking; a moved
-- laser end inside a pattern passing as still aims, or the handover between two patterns' figures counted as the pattern's; a lit fixture in the black beat, or just before the downbeat, passing; a family missing
-- from the white hit passing as one beat for all; a strobe edge or any white passing under REDUCE MOTION; landing lights over
-- the budget, a pool drawn under a real light, a lens light left on where a light owns it, and a window with no landing
-- light passing; and an error from a coordination script lost among others. Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Rules = require("../PlayKitRecipeCoordRules")

type Sample = Rules.Sample
type Census = Rules.Census

local STATUS = Rules.Status
local FAMILY = Rules.Family

local function expect(condition: boolean, message: string?)
	if not condition then
		error(message or "expectation failed", 2)
	end
end

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

-- a sample at t, its named fields over a dark default
local function at(t: number, over: { [string]: any }?): Sample
	local s: { [string]: any } = {
		t = t,
		stage = 0,
		lasers = 0,
		heads = 0,
		strobes = 0,
		led = 0,
		whiteLasers = 0,
		whiteHeads = 0,
		whiteStrobes = 0,
		whiteLed = 0,
		edges = 0,
		sigLasers = "000",
		sigHeads = "000",
		sigStrobes = "000",
		sigHeadPeaks = "000",
		aimMoved = 0,
		lights = 0,
		pools = 0,
		cones = 0,
		owned = 0,
	}
	if over ~= nil then
		for k, v in over do
			s[k] = v
		end
	end
	return s :: any
end

local FOUND: Census = { lasers = 12, heads = 12, strobes = 6, led = 8, pools = 0 }
local NONE_FOUND: Census = { lasers = 0, heads = 0, strobes = 0, led = 0, pools = 0 }

test(
	"pattern: the wanted pattern and variant seen in the window pass; another pattern, or another variant, fails",
	function()
		local samples = { at(0, { pattern = "runway" }), at(2, { pattern = "carousel", variant = "ROUND", stage = 1 }) }
		expect(Rules.pattern(samples, { pattern = "carousel", variant = "ROUND" }, 2, 10).status == STATUS.Pass)
		expect(Rules.pattern(samples, { pattern = "carousel", variant = "MIRROR" }, 2, 10).status == STATUS.Fail)
		expect(Rules.pattern(samples, { pattern = "kick_wave" }, 2, 10).status == STATUS.Fail)
		expect(
			Rules.pattern(samples, { pattern = "runway" }, 2, 10).status == STATUS.Fail,
			"the state before the window counts only while it holds into it"
		)
	end
)

test("pattern: the state in force at the window's start counts; a variant on a variant-less pattern fails", function()
	local samples = { at(0, { pattern = "runway" }) }
	expect(Rules.pattern(samples, { pattern = "runway" }, 3, 6).status == STATUS.Pass)
	local withVariant = { at(0, { pattern = "runway", variant = "OUT" }) }
	expect(Rules.pattern(withVariant, { pattern = "runway" }, 3, 6).status == STATUS.Fail)
end)

test("pattern: a then pattern must follow the first", function()
	local both = { at(0, { pattern = "riser" }), at(5, { pattern = "burst" }) }
	expect(Rules.pattern(both, { pattern = "riser", thenPattern = "burst" }, 0, 9).status == STATUS.Pass)
	local only = { at(0, { pattern = "riser" }) }
	expect(Rules.pattern(only, { pattern = "riser", thenPattern = "burst" }, 0, 9).status == STATUS.Fail)
	local backwards = { at(0, { pattern = "burst" }), at(5, { pattern = "riser" }) }
	expect(Rules.pattern(backwards, { pattern = "riser", thenPattern = "burst" }, 0, 9).status == STATUS.Fail)
end)

test("litIn and rises: no fixtures found is not run; a family that lights passes; rows that never rise fail", function()
	local samples = { at(0), at(1, { heads = 3 }), at(2, { heads = 6 }) }
	expect(Rules.litIn(samples, NONE_FOUND, FAMILY.Heads, 0, 5).status == STATUS.NotRun)
	expect(Rules.litIn(samples, FOUND, FAMILY.Heads, 0, 5).status == STATUS.Pass)
	expect(Rules.litIn(samples, FOUND, FAMILY.Lasers, 0, 5).status == STATUS.Fail)
	expect(Rules.rises(samples, FOUND, FAMILY.Heads, 0, 5).status == STATUS.Pass)
	local flat = { at(0, { heads = 4 }), at(1, { heads = 4 }) }
	expect(Rules.rises(flat, FOUND, FAMILY.Heads, 0, 5).status == STATUS.Fail)
	expect(Rules.rises(samples, NONE_FOUND, FAMILY.Heads, 0, 5).status == STATUS.NotRun)
end)

test(
	"follows: a family lighting at or after the leader's first light passes; before it fails; never lit is not run",
	function()
		local after = { at(0), at(1, { heads = 2 }), at(3, { lasers = 4 }) }
		expect(Rules.follows(after, FOUND, FAMILY.Lasers, FAMILY.Heads, 0, 9).status == STATUS.Pass)
		local before = { at(0), at(1, { lasers = 4 }), at(3, { lasers = 4, heads = 2 }) }
		expect(Rules.follows(before, FOUND, FAMILY.Lasers, FAMILY.Heads, 0, 9).status == STATUS.Fail)
		local never = { at(0), at(1, { heads = 2 }) }
		expect(Rules.follows(never, FOUND, FAMILY.Lasers, FAMILY.Heads, 0, 9).status == STATUS.NotRun)
		expect(Rules.follows(after, NONE_FOUND, FAMILY.Lasers, FAMILY.Heads, 0, 9).status == STATUS.NotRun)
	end
)

test("moves: a signature that takes two values passes; one that never changes fails", function()
	local moving = { at(0, { sigLasers = "100" }), at(1, { sigLasers = "010" }) }
	expect(Rules.moves(moving, Rules.Signature.Lasers, 0, 5).status == STATUS.Pass)
	local still = { at(0, { sigLasers = "100" }), at(1, { sigLasers = "100", edges = 1 }) }
	expect(Rules.moves(still, Rules.Signature.Lasers, 0, 5).status == STATUS.Fail)
end)

test("peakSignature: dark 0, lit at the lowest lit level 1, lit brighter 2; one held level reads all 1", function()
	expect(Rules.peakSignature({ true, true, false, true }, { 1, 0.3, 0, 0.6 }) == "2102")
	expect(Rules.peakSignature({ true, true, true }, { 0.3, 0.3, 0.3 }) == "111")
	expect(Rules.peakSignature({ false, false }, { 0, 0 }) == "00")
	expect(Rules.peakSignature({}, {}) == "")
end)

test("moves on HeadPeaks: a level pointer with every head lit walks; a held level does not", function()
	-- CAROUSEL's ROUND: every head lit, one quarter hot an eighth note at a time (the Play's lit-only signature saw one)
	local walking = {
		at(0, { heads = 4, sigHeads = "1111", sigHeadPeaks = "2111" }),
		at(1, { heads = 4, sigHeads = "1111", sigHeadPeaks = "1211" }),
		at(2, { heads = 4, sigHeads = "1111", sigHeadPeaks = "1121" }),
	}
	expect(Rules.moves(walking, Rules.Signature.HeadPeaks, 0, 5).status == STATUS.Pass)
	expect(Rules.moves(walking, Rules.Signature.Heads, 0, 5).status == STATUS.Fail)
	local held = {
		at(0, { heads = 4, sigHeads = "1111", sigHeadPeaks = "1111" }),
		at(1, { heads = 4, sigHeads = "1111", sigHeadPeaks = "1111", edges = 1 }),
	}
	expect(Rules.moves(held, Rules.Signature.HeadPeaks, 0, 5).status == STATUS.Fail)
end)

test(
	"aimsStill: a lit beam end that moved inside a pattern fails; the handover between patterns is not the pattern's",
	function()
		expect(Rules.aimsStill({ at(0), at(1, { aimMoved = 0 }) }, 0, 5).status == STATUS.Pass)
		expect(Rules.aimsStill({ at(0), at(1, { aimMoved = 2 }) }, 0, 5).status == STATUS.Fail)
		-- CAROUSEL's fence to KICK WAVE's fan on the phrase line: the Stacks lit in both, their aims replaced on that frame
		local handover = {
			at(0, { pattern = "carousel", lasers = 10 }),
			at(2, { pattern = "kick_wave", lasers = 6, aimMoved = 2 }),
			at(3, { pattern = "kick_wave", lasers = 4 }),
		}
		expect(Rules.aimsStill(handover, 2, 9).status == STATUS.Pass)
		local drift = {
			at(0, { pattern = "carousel", lasers = 10 }),
			at(2, { pattern = "kick_wave", lasers = 6, aimMoved = 2 }),
			at(3, { pattern = "kick_wave", lasers = 6, aimMoved = 1 }),
		}
		local v = Rules.aimsStill(drift, 2, 9)
		expect(v.status == STATUS.Fail and string.find(v.evidence, "^1 lit") ~= nil, v.evidence)
		-- the first sample of a recording has no state before it: its moves count
		expect(Rules.aimsStill({ at(2, { pattern = "kick_wave", aimMoved = 1 }) }, 2, 9).status == STATUS.Fail)
	end
)

test("blackBeat: a dark last beat passes; a fixture lit inside it, or just before the downbeat, fails", function()
	local dark = { at(0, { lasers = 5 }), at(4, { pattern = "riser" }), at(5, { pattern = "burst", lasers = 5 }) }
	expect(Rules.blackBeat(dark, 4.5, 5).status == STATUS.Pass, "the dark state at 4 holds to the downbeat")
	local litInside = { at(0), at(4.6, { strobes = 1 }) }
	expect(Rules.blackBeat(litInside, 4.5, 5).status == STATUS.Fail)
	local litBefore = { at(0, { heads = 3 }) }
	expect(Rules.blackBeat(litBefore, 4.5, 5).status == STATUS.Fail, "a lit state held across the whole beat")
	expect(Rules.blackBeat({}, 4.5, 5).status == STATUS.NotRun)
end)

test(
	"whiteHit: white from lasers, heads and strobes in the beat passes; one family missing fails; none found is not run",
	function()
		local all = { at(0), at(5.1, { whiteLasers = 4, whiteHeads = 2, whiteStrobes = 1 }) }
		expect(Rules.whiteHit(all, FOUND, 5, 5.45).status == STATUS.Pass)
		local noStrobes = { at(0), at(5.1, { whiteLasers = 4, whiteHeads = 2 }) }
		expect(Rules.whiteHit(noStrobes, FOUND, 5, 5.45).status == STATUS.Fail)
		local late = { at(0), at(6, { whiteLasers = 4, whiteHeads = 2, whiteStrobes = 1 }) }
		expect(Rules.whiteHit(late, FOUND, 5, 5.45).status == STATUS.Fail, "white a beat later is not on the downbeat")
		expect(Rules.whiteHit(all, NONE_FOUND, 5, 5.45).status == STATUS.NotRun)
	end
)

test("calm: no edges, strobes or white passes; any of them fails; no pattern shown is not run", function()
	local quiet = { at(0, { pattern = "burst", lasers = 5, heads = 2 }) }
	expect(Rules.calm(quiet, 0, 9).status == STATUS.Pass)
	expect(Rules.calm({ at(0, { pattern = "burst", edges = 1 }) }, 0, 9).status == STATUS.Fail)
	expect(Rules.calm({ at(0, { pattern = "burst", strobes = 1 }) }, 0, 9).status == STATUS.Fail)
	expect(Rules.calm({ at(0, { pattern = "burst", whiteLed = 1 }) }, 0, 9).status == STATUS.Fail)
	expect(Rules.calm({ at(0) }, 0, 9).status == STATUS.NotRun)
	local carried = { at(0, { pattern = "burst", edges = 3 }), at(5, { pattern = "burst" }) }
	expect(Rules.calm(carried, 4, 9).status == STATUS.Pass, "an edge before the window is not in it")
end)

test("landing: lights over the budget fail; a pool under a real light fails; a lens light left on fails", function()
	local pooled: Census = { lasers = 0, heads = 72, strobes = 0, led = 0, pools = 72 }
	local fine = { at(0), at(1, { lights = 3, pools = 5, cones = 8 }) }
	expect(Rules.landing(fine, pooled, 64, 0, 5).status == STATUS.Pass)
	local over = { at(1, { lights = 65, pools = 0, cones = 72 }) }
	expect(Rules.landing(over, pooled, 64, 0, 5).status == STATUS.Fail)
	local under = { at(1, { lights = 3, pools = 6, cones = 8 }) }
	expect(Rules.landing(under, pooled, 64, 0, 5).status == STATUS.Fail, "9 drawn or lit of 8 heads")
	local lensCensus: Census = { lasers = 0, heads = 12, strobes = 0, led = 0, pools = 0 }
	expect(Rules.landing({ at(1, { lights = 4, owned = 4 }) }, lensCensus, 64, 0, 5).status == STATUS.Pass)
	expect(Rules.landing({ at(1, { lights = 4, owned = 3 }) }, lensCensus, 64, 0, 5).status == STATUS.Fail)
	expect(Rules.landing({ at(1) }, lensCensus, 64, 0, 5).status == STATUS.NotRun)
	local darkLights = Rules.landing({ at(1, { heads = 7 }) }, lensCensus, 64, 0, 5)
	expect(
		darkLights.status == STATUS.NotRun
			and string.find(darkLights.evidence, "most heads lit 7 of 12", 1, true) ~= nil,
		"a window with heads lit but no light names the heads, so a dark light reads apart from no spot"
	)
end)

test("console: an error whose text names a coordination script fails; others pass", function()
	local fragments = { "Show.Coord", "CoordVenue", "LandingRig" }
	local noise = { { message = "Workspace.Other:5: boom", count = 1 } }
	expect(Rules.console(noise, fragments).status == STATUS.Pass)
	local ours = { { message = "x" }, { message = "ReplicatedStorage.DalbitClub.CoordVenueHeads:9: bad", count = 2 } }
	local result = Rules.console(ours, fragments)
	expect(result.status == STATUS.Fail and string.find(result.evidence, "CoordVenueHeads", 1, true) ~= nil)
	expect(Rules.console({}, fragments).status == STATUS.Pass)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
