--!strict
-- Offline tests for the coordinated-firing play recipes' beat judgements (ServerStorage.DalbitPlayKit.
-- PlayKitRecipeCoordBeat; brief 85 round 2), each calibrated to PASS on correct samples and FAIL on a planted fault. They
-- catch: one head left lit in the black beat (or a frame stamped just inside it) passing, or its FAIL not naming the family,
-- the head and when; the white hit passing with one head not white, or a family short of the spec's count; a white head
-- after the hit (a second show's drop flash) passing, or one excused when it isn't a moment's head, or a moment of the wrong
-- size taken as one; a strobe edge, a lit strobe, any white or no pattern at all passing
-- under REDUCE MOTION, and a window the client read REDUCE MOTION off in judged as the reduced form. Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_beat.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Beat = require("../PlayKitRecipeCoordBeat")
local Rules = require("../PlayKitRecipeCoordRules")

type Sample = Rules.Sample
type Census = Rules.Census

local STATUS = Rules.Status
local FAM = Rules.Fam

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

local CENSUS: Census = {
	venue = "eclipse",
	ids = {
		[FAM.Lasers] = { "Booth1/1", "Booth1/2" },
		[FAM.Heads] = { "H1", "H2", "H3" },
		[FAM.Strobes] = { "S1", "S2" },
		[FAM.Pars] = { "P1" },
	},
}
local FAMS = { FAM.Heads, FAM.Lasers, FAM.Pars, FAM.Strobes }
local DARK = { [FAM.Lasers] = "00", [FAM.Heads] = "000", [FAM.Strobes] = "00", [FAM.Pars] = "0" }
local LIT = { [FAM.Lasers] = "11", [FAM.Heads] = "111", [FAM.Strobes] = "11", [FAM.Pars] = "1" }
local WHITE = { [FAM.Lasers] = "22", [FAM.Heads] = "222", [FAM.Strobes] = "22", [FAM.Pars] = "2" }
local function with(base: { [string]: string }, fam: string, sig: string): { [string]: string }
	local out = table.clone(base)
	out[fam] = sig
	return out
end

test("blackBeat: a dark beat passes; one head lit in it fails naming heads, H2 and its second", function()
	local good = { at(9, LIT), at(10, DARK), at(11, WHITE) }
	local v = Beat.blackBeat(good, CENSUS, FAMS, 10, 11)
	expect(v.status == STATUS.Pass, v.evidence)
	local bad = { at(9, LIT), at(10, DARK), at(10.5, with(DARK, FAM.Heads, "010")), at(11, WHITE) }
	local f = Beat.blackBeat(bad, CENSUS, FAMS, 10, 11)
	expect(f.status == STATUS.Fail, f.evidence)
	expect(string.find(f.evidence, "heads 1 lit of 3 (first 10.500 s, last 10.500 s: H2)", 1, true) ~= nil, f.evidence)
	expect(string.find(f.evidence, "lasers 0 lit", 1, true) ~= nil, f.evidence)
	expect(string.find(f.evidence, "10.500/10.500", 1, true) ~= nil, "per-sample times missing: " .. f.evidence)
end)

test(
	"blackBeat: a lit frame stamped just inside the beat fails, and the state just before the downbeat counts",
	function()
		local tail = { at(9, LIT), at(10.01, LIT), at(10.03, DARK), at(11, WHITE) }
		expect(Beat.blackBeat(tail, CENSUS, FAMS, 10, 11).status == STATUS.Fail)
		local lateLit = { at(9, DARK), at(10.9, with(DARK, FAM.Strobes, "01")), at(11, WHITE) }
		expect(Beat.blackBeat(lateLit, CENSUS, FAMS, 10, 11).status == STATUS.Fail)
	end
)

test("whiteHit: every family white at the spec's count passes; one head not white fails naming it", function()
	local want = { [FAM.Heads] = 3, [FAM.Lasers] = 2, [FAM.Strobes] = 2 }
	local good = { at(10, DARK), at(11, WHITE), at(11.2, LIT) }
	local v = Beat.whiteHit(good, CENSUS, want, 11, 11.5)
	expect(v.status == STATUS.Pass, v.evidence)
	local bad = { at(10, DARK), at(11, with(WHITE, FAM.Heads, "212")) }
	local f = Beat.whiteHit(bad, CENSUS, want, 11, 11.5)
	expect(f.status == STATUS.Fail, f.evidence)
	expect(string.find(f.evidence, "not white at the most: H2", 1, true) ~= nil, f.evidence)
	local short = Beat.whiteHit(good, CENSUS, { [FAM.Heads] = 72 }, 11, 11.5)
	expect(short.status == STATUS.NotRun, short.evidence)
end)

test("noWhite: heads in colour after the hit pass; a white head there fails naming it and when", function()
	local good = { at(11, WHITE), at(11.25, LIT) }
	expect(Beat.noWhite(good, CENSUS, FAM.Heads, 11.25, 13).status == STATUS.Pass)
	local flash = { at(11, WHITE), at(11.25, LIT), at(12, with(LIT, FAM.Heads, "122")), at(12.5, LIT) }
	local f = Beat.noWhite(flash, CENSUS, FAM.Heads, 11.25, 13)
	expect(f.status == STATUS.Fail, f.evidence)
	expect(string.find(f.evidence, "first 12.000 s, last 12.000 s: H2, H3", 1, true) ~= nil, f.evidence)
	-- judged by each sample's stamp: the hit's white stamped before from is the hit; one stamped a frame after is a flash
	local hitEnd = { at(11, WHITE), at(11.26, LIT) }
	expect(Beat.noWhite(hitEnd, CENSUS, FAM.Heads, 11.25, 13).status == STATUS.Pass)
	local frameLate = { at(11, WHITE), at(11.26, WHITE), at(11.28, LIT) }
	expect(Beat.noWhite(frameLate, CENSUS, FAM.Heads, 11.25, 13).status == STATUS.Fail)
	-- the hit's white held with no sample stamped in the window held all of it
	expect(Beat.noWhite({ at(11, WHITE) }, CENSUS, FAM.Heads, 11.25, 13).status == STATUS.Fail)
end)

test("noWhite with a moment's heads excused: their white passes and is named; a slot head's white fails", function()
	local moment = { at(11, WHITE), at(11.26, with(LIT, FAM.Heads, "020")), at(12, with(LIT, FAM.Heads, "010")) }
	local excused = { [2] = true }
	local v = Beat.noWhite(moment, CENSUS, FAM.Heads, 11.25, 13, excused)
	expect(v.status == STATUS.Pass, v.evidence)
	expect(string.find(v.evidence, "moment heads excluded: 1 (H2)", 1, true) ~= nil, v.evidence)
	expect(Beat.noWhite(moment, CENSUS, FAM.Heads, 11.25, 13).status == STATUS.Fail)
	local slot = { at(11, WHITE), at(11.26, with(LIT, FAM.Heads, "020")), at(12, with(LIT, FAM.Heads, "012")) }
	local f = Beat.noWhite(slot, CENSUS, FAM.Heads, 11.25, 13, excused)
	expect(f.status == STATUS.Fail, f.evidence)
	expect(string.find(f.evidence, ": H3", 1, true) ~= nil, f.evidence)
end)

test(
	"momentHeads: the heads lit on the first sample from `from`, which must number want; else FAIL or NOT RUN",
	function()
		local samples = { at(11, WHITE), at(11.26, with(LIT, FAM.Heads, "010")), at(12, with(LIT, FAM.Heads, "111")) }
		local lit, v = Beat.momentHeads(samples, CENSUS, FAM.Heads, 11.25, 1)
		expect(v == nil and lit ~= nil and lit[2] == true and lit[1] == nil and lit[3] == nil)
		local none, short = Beat.momentHeads(samples, CENSUS, FAM.Heads, 11.25, 2)
		expect(none == nil and short ~= nil and short.status == STATUS.Fail)
		expect(string.find((short :: Rules.Verdict).evidence, "1 lit (its MomentPools 2): H2", 1, true) ~= nil)
		local _, late = Beat.momentHeads(samples, CENSUS, FAM.Heads, 13, 1)
		expect(late ~= nil and late.status == STATUS.NotRun)
	end
)

test(
	"calm: the reduced form passes; a strobe edge, a lit strobe, a white or no pattern fails; REDUCE MOTION off is NOT RUN",
	function()
		local x = { pattern = "riser", reduce = true }
		local calm = { at(0, with(LIT, FAM.Strobes, "00"), x), at(1, with(DARK, FAM.Strobes, "00"), x) }
		local v = Beat.calm(calm, CENSUS, FAMS, 0, 2)
		expect(v.status == STATUS.Pass, v.evidence)
		local edge = { at(0, with(LIT, FAM.Strobes, "00"), x), at(1, with(LIT, FAM.Strobes, "10"), x) }
		expect(Beat.calm(edge, CENSUS, FAMS, 0, 2).status == STATUS.Fail)
		local white =
			{ at(0, with(LIT, FAM.Strobes, "00"), x), at(1, with(with(LIT, FAM.Strobes, "00"), FAM.Pars, "2"), x) }
		expect(Beat.calm(white, CENSUS, FAMS, 0, 2).status == STATUS.Fail)
		local off = { at(0, with(LIT, FAM.Strobes, "00"), { pattern = "riser", reduce = false }) }
		expect(Beat.calm(off, CENSUS, FAMS, 0, 2).status == STATUS.NotRun)
		local none = { at(0, with(LIT, FAM.Strobes, "00"), { reduce = true }) }
		local noPattern = Beat.calm(none, CENSUS, FAMS, 0, 2)
		expect(noPattern.status == STATUS.Fail, "no pattern under REDUCE MOTION did not fail: " .. noPattern.evidence)
		expect(Beat.calm({}, CENSUS, FAMS, 0, 2).status == STATUS.NotRun)
	end
)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
