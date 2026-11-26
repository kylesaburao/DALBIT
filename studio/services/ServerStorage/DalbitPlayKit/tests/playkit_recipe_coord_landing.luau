--!strict
-- Offline tests for the coordinated-firing play recipes' landing judgement (ServerStorage.DalbitPlayKit.
-- PlayKitRecipeCoordLanding; brief 85 item 12), calibrated to PASS on a correct landing light and FAIL on a planted fault.
-- They catch: fewer lights than heads lit (under the budget) passing; lights over the budget passing; a drawn pool under a
-- real light passing at the stadium; a lens light left on where a light owns it passing at ECLIPSE; ECLIPSE's canopy (its
-- head spots and the pars' own lights, PlayKitRecipeCoordData's want.landing) failing, or passing with the pars dark, a
-- head spot missing or one light too many; the stadium's pools judging ECLIPSE; a census short of the spec reading as a
-- FAIL; a FAIL with no count of broken states or their longest run; a window with no light on reading as a FAIL rather
-- than NOT RUN. Test data, except ECLIPSE's spec counts from PlayKitRecipeCoordData.
-- Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_landing.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Landing = require("../PlayKitRecipeCoordLanding")
local Data = require("../PlayKitRecipeCoordData")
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

local function ids(prefix: string, n: number): { string }
	local out = table.create(n)
	for i = 1, n do
		out[i] = prefix .. i
	end
	return out
end

local CENSUS: Census = { venue = "eclipse", ids = { [FAM.Heads] = { "H1", "H2", "H3", "H4" } } }
local BUDGET = 3
-- test data: ECLIPSE's rule with no peak over a 4 head census, and the stadium's with a budget under its heads
local ECL4: Landing.Spec = { budget = 4, drawsPools = false }
local STADIUM: Landing.Spec = { budget = BUDGET, drawsPools = true }

-- ECLIPSE's canopy as the spec has it (PlayKitRecipeCoordData): every head lit, each with a landing light, and the pars
-- lit, their own lights making up the spec's real landing lights
local CANOPY = Data.Venues.eclipse.cases[Data.Case.Canopy].want :: Data.Want
local HEADS = CANOPY.heads
local PEAK = CANOPY.landing
local PARS = PEAK - HEADS
local ECLIPSE: Census = { venue = "eclipse", ids = { [FAM.Heads] = ids("H", HEADS), [FAM.Pars] = ids("P", PARS) } }
local ECL: Landing.Spec = { budget = PEAK, drawsPools = false, peak = PEAK }
local function row(n: number, lit: number): string
	return string.rep("1", lit) .. string.rep("0", n - lit)
end
local function canopy(t: number, heads: number, pars: number, x: Extra?): Sample
	local e: Extra = x or { lights = heads, owned = heads }
	return at(t, { [FAM.Heads] = row(HEADS, heads), [FAM.Pars] = row(PARS, pars) }, e)
end

test("ECLIPSE: lights equal to the heads lit, each owning its head's lens light, pass", function()
	local samples = { at(0, { [FAM.Heads] = "1111" }, { lights = 3, owned = 3 }) }
	local v = Landing.judge(samples, CENSUS, ECL4, 0, 1)
	expect(v.status == STATUS.Fail, "4 heads lit, 3 lights under a budget of 4 passed: " .. v.evidence)
	local good = { at(0, { [FAM.Heads] = "1111" }, { lights = 4, owned = 4 }) }
	expect(Landing.judge(good, CENSUS, ECL4, 0, 1).status == STATUS.Pass)
	local lensOn = { at(0, { [FAM.Heads] = "1111" }, { lights = 4, owned = 3 }) }
	expect(Landing.judge(lensOn, CENSUS, ECL4, 0, 1).status == STATUS.Fail)
end)

test("the stadium: lights up to the budget, pools under the rest, pass; a pool under a light fails", function()
	local good = { at(0, { [FAM.Heads] = "1111" }, { lights = BUDGET, pools = 1, cones = 4 }) }
	expect(Landing.judge(good, CENSUS, STADIUM, 0, 1).status == STATUS.Pass)
	local doubled = { at(0, { [FAM.Heads] = "1111" }, { lights = BUDGET, pools = 2, cones = 4 }) }
	expect(Landing.judge(doubled, CENSUS, STADIUM, 0, 1).status == STATUS.Fail)
	local over = { at(0, { [FAM.Heads] = "1111" }, { lights = 4, pools = 0, cones = 4 }) }
	expect(Landing.judge(over, CENSUS, STADIUM, 0, 1).status == STATUS.Fail)
end)

test("a broken state's evidence counts the broken states and their longest run", function()
	local samples = {
		at(0, { [FAM.Heads] = "1111" }, { lights = 4, owned = 4 }),
		at(1, { [FAM.Heads] = "1111" }, { lights = 2, owned = 2 }),
		at(1.5, { [FAM.Heads] = "1111" }, { lights = 4, owned = 4 }),
	}
	local f = Landing.judge(samples, CENSUS, ECL4, 0, 2)
	expect(f.status == STATUS.Fail, f.evidence)
	expect(
		string.find(f.evidence, "1 of 3 lit states broke the rule, the longest run 0.500 s", 1, true) ~= nil,
		f.evidence
	)
end)

test("ECLIPSE: every head spot lit and the pars lit reach the spec's real landing lights and pass", function()
	local samples = { canopy(0, HEADS - 1, PARS), canopy(0.5, HEADS, PARS) }
	local v = Landing.judge(samples, ECLIPSE, ECL, 0, 1)
	expect(v.status == STATUS.Pass, v.evidence)
	expect(
		string.find(v.evidence, string.format("real landing lights %d of the spec's %d", PEAK, PEAK), 1, true) ~= nil
	)
end)

test("ECLIPSE: planted faults against the spec's real landing lights fail", function()
	local parsDark = Landing.judge({ canopy(0, HEADS, 0) }, ECLIPSE, ECL, 0, 1)
	expect(parsDark.status == STATUS.Fail, "the pars dark passed: " .. parsDark.evidence)
	local spotsShort =
		Landing.judge({ canopy(0, HEADS, PARS, { lights = HEADS - 1, owned = HEADS - 1 }) }, ECLIPSE, ECL, 0, 1)
	expect(spotsShort.status == STATUS.Fail, "a head spot missing passed: " .. spotsShort.evidence)
	local lensOn = Landing.judge({ canopy(0, HEADS, PARS, { lights = HEADS, owned = HEADS - 1 }) }, ECLIPSE, ECL, 0, 1)
	expect(lensOn.status == STATUS.Fail, "a lens light left on passed: " .. lensOn.evidence)
	local over =
		Landing.judge({ canopy(0, HEADS, PARS, { lights = HEADS + 1, owned = HEADS + 1 }) }, ECLIPSE, ECL, 0, 1)
	expect(over.status == STATUS.Fail, "a landing light over the heads lit passed: " .. over.evidence)
end)

test("ECLIPSE: more real landing lights than the spec's (a par too many) fail", function()
	local extra: Census = {
		venue = "eclipse",
		ids = { [FAM.Heads] = ids("H", HEADS), [FAM.Pars] = ids("P", PARS + 1) },
	}
	local over = at(0, { [FAM.Heads] = row(HEADS, HEADS), [FAM.Pars] = row(PARS + 1, PARS + 1) }, {
		lights = HEADS,
		owned = HEADS,
	})
	local v = Landing.judge({ over }, extra, ECL, 0, 1)
	expect(v.status == STATUS.Fail and string.find(v.evidence, "over the spec's", 1, true) ~= nil, v.evidence)
end)

test("ECLIPSE: the stadium's pools in the sample never judge ECLIPSE by the stadium's rule", function()
	local samples = { canopy(0, HEADS, PARS, { lights = HEADS, owned = HEADS, pools = HEADS, cones = 0 }) }
	local v = Landing.judge(samples, ECLIPSE, ECL, 0, 1)
	expect(v.status == STATUS.Pass, v.evidence)
end)

test("ECLIPSE: a census short of the spec's real landing lights is NOT RUN", function()
	local short: Census = { venue = "eclipse", ids = { [FAM.Heads] = ids("H", HEADS) } }
	expect(Landing.judge({ canopy(0, HEADS, 0) }, short, ECL, 0, 1).status == STATUS.NotRun)
end)

test("no landing light on is NOT RUN", function()
	expect(Landing.judge({ at(0, { [FAM.Heads] = "1111" }) }, CENSUS, ECL4, 0, 1).status == STATUS.NotRun)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
