--!strict
-- Offline tests for the coordinated-firing play recipes' case judgement (ServerStorage.DalbitPlayKit.
-- PlayKitRecipeCoordJudge; brief 85 round 2), on PlayKitRecipeCoordData's ECLIPSE CAROUSEL case. They catch: the
-- previous pattern's last state (carried in at the run's start) counted; the next pattern's first frame (stamped inside
-- the window's end) counted; a state sampled before the seek holding into the window; the pattern lost mid-window passing,
-- or the run's scheduled end failing; the riser_burst window not running to the drop's first bar's end; no_drop_flash not
-- excusing the stadium's moment heads (Values.momentHeads), or excusing a slot head's white. Test data, except the case's times and counts from PlayKitRecipeCoordData. Run from the
-- repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_judge.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Data = require("../PlayKitRecipeCoordData")
local Judge = require("../PlayKitRecipeCoordJudge")
local Rules = require("../PlayKitRecipeCoordRules")

type Sample = Rules.Sample
type Census = Rules.Census

local STATUS = Rules.Status
local FAM = Rules.Fam
local CASE = Data.Case
local CHECK = Judge.Check

local function expect(condition: boolean, message: string?)
	if not condition then
		error(message or "expectation failed", 2)
	end
end

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> unknown)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

-- what a test sets on a sample beyond its families
type Extra = {
	pattern: string?,
	variant: string?,
	stage: number?,
	reduce: boolean?,
	peaks: string?,
	aims: { [string]: Rules.Dir }?,
	heading: { [string]: Rules.Dir }?,
	lights: number?,
	pools: number?,
	cones: number?,
	owned: number?,
}

-- a sample at t: each family's signature given, the rest dark
local function at(t: number, fixtures: { [string]: string }?, x: Extra?): Sample
	local e: Extra = x or {}
	return {
		t = t,
		at = t,
		pattern = e.pattern,
		stage = e.stage or 0,
		lead = nil,
		variant = e.variant,
		reduce = if e.reduce ~= nil then e.reduce else false,
		fixtures = fixtures or {},
		peaks = e.peaks or "",
		aims = e.aims or {},
		heading = e.heading or {},
		lights = e.lights or 0,
		pools = e.pools or 0,
		cones = e.cones or 0,
		owned = e.owned or 0,
	}
end

local function ids(prefix: string, n: number): { string }
	local out = table.create(n)
	for i = 1, n do
		out[i] = prefix .. i
	end
	return out
end

-- test data: a bar of four beats, a budget over every fixture
local VALUES: Judge.Values = { barBeats = 4, landingBudget = 64, drawsPools = false }
local CAROUSEL = Data.Venues.eclipse.cases[CASE.Carousel]
local WANT = CAROUSEL.want :: Data.Want
local LASERS = WANT.lasers
local HEADS = WANT.heads
local TO = CAROUSEL.toS :: number
-- the census: more lasers than the case lights, so a neighbour lighting them all shows
local CENSUS: Census =
	{ venue = "eclipse", ids = { [FAM.Lasers] = ids("L", LASERS + 2), [FAM.Heads] = ids("H", HEADS) } }
local FRAME = 1 / 60

local function lit(n: number, total: number): string
	return string.rep("1", n) .. string.rep("0", total - n)
end
local function state(t: number, pattern: string?, lasers: number): Sample
	return at(
		t,
		{ [FAM.Lasers] = lit(lasers, LASERS + 2), [FAM.Heads] = lit(HEADS, HEADS) },
		{ pattern = pattern, variant = CAROUSEL.variant }
	)
end
local function check(items: { Judge.Item }, name: string): Rules.Verdict
	for _, it in items do
		if it.check == name then
			return it.verdict
		end
	end
	error("no check " .. name)
end

test("the neighbouring patterns' states never count; the run's own does", function()
	local samples = {
		state(CAROUSEL.startS - FRAME, "runway", LASERS + 2),
		state(CAROUSEL.startS + FRAME / 2, CAROUSEL.pattern, LASERS),
		state(TO - FRAME / 2, "kick_wave", LASERS + 2),
	}
	local v = check(Judge.case(CASE.Carousel, CAROUSEL, samples, CENSUS, VALUES), CHECK.FenceLit)
	expect(v.status == STATUS.Pass, v.evidence)
	-- the same run lighting one beam too many fails: the rule still reads the run itself
	samples[2] = state(CAROUSEL.startS + FRAME / 2, CAROUSEL.pattern, LASERS + 1)
	local f = check(Judge.case(CASE.Carousel, CAROUSEL, samples, CENSUS, VALUES), CHECK.FenceLit)
	expect(f.status == STATUS.Fail, f.evidence)
end)

test("a flip stamped a frame before the run's start still opens the run", function()
	local samples = {
		state(CAROUSEL.startS - FRAME, CAROUSEL.pattern, LASERS),
		state(TO - FRAME / 2, "kick_wave", LASERS + 2),
	}
	local v = check(Judge.case(CASE.Carousel, CAROUSEL, samples, CENSUS, VALUES), CHECK.FenceLit)
	expect(v.status == STATUS.Pass, v.evidence)
end)

test("a state sampled before the seek never holds into the window", function()
	local samples = {
		state(CAROUSEL.seekS - 1, CAROUSEL.pattern, LASERS + 2),
		state(CAROUSEL.startS + FRAME, CAROUSEL.pattern, LASERS),
	}
	local v = check(Judge.case(CASE.Carousel, CAROUSEL, samples, CENSUS, VALUES), CHECK.FenceLit)
	expect(v.status == STATUS.Pass, v.evidence)
end)

test("the pattern lost mid-window fails naming when; the run's scheduled end does not", function()
	local lostT = (CAROUSEL.startS + TO) / 2
	local lost = {
		state(CAROUSEL.startS, CAROUSEL.pattern, LASERS),
		state(lostT, nil, LASERS),
		state(lostT + FRAME, CAROUSEL.pattern, LASERS),
	}
	local v = check(Judge.case(CASE.Carousel, CAROUSEL, lost, CENSUS, VALUES), CHECK.Pattern)
	expect(v.status == STATUS.Fail, v.evidence)
	expect(
		string.find(v.evidence, string.format("left %s at %.3f s", CAROUSEL.pattern, lostT), 1, true) ~= nil,
		v.evidence
	)
	-- a case whose window runs to its run's end: the next run's first frame there is the scheduled end
	local toEnd = table.clone(CAROUSEL)
	toEnd.toS = CAROUSEL.endS + 1
	local ends = { state(CAROUSEL.startS, CAROUSEL.pattern, LASERS), state(CAROUSEL.endS, "kick_wave", LASERS) }
	local e = check(Judge.case(CASE.Carousel, toEnd, ends, CENSUS, VALUES), CHECK.Pattern)
	expect(e.status == STATUS.Pass, e.evidence)
end)

test("riser_burst's window runs to the drop's first bar's end", function()
	local riser = Data.Venues.eclipse.cases[CASE.RiserBurst]
	local from, to = Judge.window(CASE.RiserBurst, riser, VALUES)
	expect(from == riser.seekS, "from " .. from)
	local want = (riser.dropS :: number) + VALUES.barBeats * riser.beatS
	expect(math.abs(to - want) < 1e-9, "to " .. to)
end)

test("no_drop_flash: with momentHeads the moment's heads are excused and a slot head's white still fails", function()
	local riser = Data.Venues.hanmadang.cases[CASE.RiserBurst]
	local hitEnd = riser.hitEndS :: number
	local heads = { venue = "hanmadang", ids = { [FAM.Heads] = ids("H", 4) } }
	local function burst(t: number, sig: string): Sample
		return at(t, { [FAM.Heads] = sig }, { pattern = riser.thenPattern, stage = 2 })
	end
	local moment =
		{ burst(riser.dropS :: number, "2222"), burst(hitEnd + FRAME, "0102"), burst(hitEnd + 4 * FRAME, "0201") }
	local pooled = table.clone(VALUES)
	pooled.momentHeads = 2
	local v = check(Judge.case(CASE.RiserBurst, riser, moment, heads, pooled), CHECK.NoDropFlash)
	expect(v.status == STATUS.Pass, v.evidence)
	expect(string.find(v.evidence, "moment heads excluded: 2 (H2, H4)", 1, true) ~= nil, v.evidence)
	local strict = check(Judge.case(CASE.RiserBurst, riser, moment, heads, VALUES), CHECK.NoDropFlash)
	expect(strict.status == STATUS.Fail, strict.evidence)
	local slot = table.clone(moment)
	table.insert(slot, burst(hitEnd + 6 * FRAME, "2101"))
	local f = check(Judge.case(CASE.RiserBurst, riser, slot, heads, pooled), CHECK.NoDropFlash)
	expect(f.status == STATUS.Fail and string.find(f.evidence, ": H1", 1, true) ~= nil, f.evidence)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
