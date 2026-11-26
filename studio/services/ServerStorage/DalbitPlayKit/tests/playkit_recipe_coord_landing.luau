--!strict
-- Offline tests for the coordinated-firing play recipes' landing judgement (ServerStorage.DalbitPlayKit.
-- PlayKitRecipeCoordLanding; brief 85 item 12), calibrated to PASS on a correct landing light and FAIL on a planted fault.
-- They catch: fewer lights than heads lit (under the budget) passing; lights over the budget passing; a drawn pool under a
-- real light passing at the stadium; a lens light left on where a light owns it passing at ECLIPSE; ECLIPSE's canopy (a
-- landing light per head and par lit, PlayKitRecipeCoordData's want.landing) failing, or passing with the pars lit by
-- their own lights alone, the pars dark, a light missing or one too many; a light not of the form (a par's own Angle 90
-- unshadowed light, a narrow lens light, a dark light) counting; a par with its own light off and no landing light
-- passing; the stadium's pools
-- judging ECLIPSE; a census short of the spec reading as a FAIL; a FAIL with no count of broken states or their longest
-- run; a window with no light on reading as a FAIL rather than NOT RUN. Test data, except ECLIPSE's spec counts from
-- PlayKitRecipeCoordData.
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

-- ECLIPSE's canopy as the spec has it (PlayKitRecipeCoordData): every head and par lit, each with a landing light of the
-- form, its lights the spec's count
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
	local e: Extra = x or { lights = heads + pars, owned = heads + pars }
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

test("ECLIPSE: a landing light for every head and par lit reaches the spec's count and passes", function()
	local samples = { canopy(0, HEADS - 1, PARS), canopy(0.5, HEADS, PARS) }
	local v = Landing.judge(samples, ECLIPSE, ECL, 0, 1)
	expect(v.status == STATUS.Pass, v.evidence)
	expect(
		string.find(v.evidence, string.format("lights %d of budget %d and the spec's %d", PEAK, PEAK, PEAK), 1, true)
			~= nil,
		v.evidence
	)
end)

test("ECLIPSE: planted faults against the spec's landing lights fail", function()
	-- the pars lit with no landing light of the form (today's own par lights): the head spots alone
	local parsUnformed =
		Landing.judge({ canopy(0, HEADS, PARS, { lights = HEADS, owned = HEADS }) }, ECLIPSE, ECL, 0, 1)
	expect(parsUnformed.status == STATUS.Fail, "the pars with no landing light passed: " .. parsUnformed.evidence)
	local parsDark = Landing.judge({ canopy(0, HEADS, 0, { lights = HEADS, owned = HEADS }) }, ECLIPSE, ECL, 0, 1)
	expect(parsDark.status == STATUS.Fail, "the pars dark all window passed: " .. parsDark.evidence)
	local spotsShort =
		Landing.judge({ canopy(0, HEADS, PARS, { lights = PEAK - 1, owned = PEAK - 1 }) }, ECLIPSE, ECL, 0, 1)
	expect(spotsShort.status == STATUS.Fail, "a landing light missing passed: " .. spotsShort.evidence)
	local lensOn = Landing.judge({ canopy(0, HEADS, PARS, { lights = PEAK, owned = PEAK - 1 }) }, ECLIPSE, ECL, 0, 1)
	expect(lensOn.status == STATUS.Fail, "a lens light left on passed: " .. lensOn.evidence)
end)

test("ECLIPSE: a par whose own light is off with no landing light on its spot fails", function()
	local v = Landing.judge({ canopy(0, HEADS, PARS, { lights = PEAK - 1, owned = PEAK }) }, ECLIPSE, ECL, 0, 1)
	expect(v.status == STATUS.Fail and string.find(v.evidence, "landing lights for", 1, true) ~= nil, v.evidence)
end)

test("ECLIPSE: more landing lights than the spec's (a par too many) fail", function()
	local extra: Census = {
		venue = "eclipse",
		ids = { [FAM.Heads] = ids("H", HEADS), [FAM.Pars] = ids("P", PARS + 1) },
	}
	local over = at(0, { [FAM.Heads] = row(HEADS, HEADS), [FAM.Pars] = row(PARS + 1, PARS + 1) }, {
		lights = PEAK + 1,
		owned = HEADS,
	})
	local v = Landing.judge({ over }, extra, { budget = PEAK + 1, drawsPools = false, peak = PEAK }, 0, 1)
	expect(v.status == STATUS.Fail and string.find(v.evidence, "over the spec's", 1, true) ~= nil, v.evidence)
end)

test("ECLIPSE: the stadium's pools in the sample never judge ECLIPSE by the stadium's rule", function()
	local samples = { canopy(0, HEADS, PARS, { lights = PEAK, owned = PEAK, pools = HEADS, cones = 0 }) }
	local v = Landing.judge(samples, ECLIPSE, ECL, 0, 1)
	expect(v.status == STATUS.Pass, v.evidence)
end)

test("ECLIPSE: a census short of the spec's landing lights is NOT RUN", function()
	local short: Census = { venue = "eclipse", ids = { [FAM.Heads] = ids("H", HEADS) } }
	expect(Landing.judge({ canopy(0, HEADS, 0) }, short, ECL, 0, 1).status == STATUS.NotRun)
end)

-- the landing light's form: test data around a form read from a Kit-shaped table
local FORM = Landing.form({ Angle = 60, Shadows = true })
local function light(angle: number, shadows: boolean): Landing.Light
	return { lit = true, angle = angle, shadows = shadows }
end

test("form: a shadowed SpotLight at the form's Angle or wider is a landing light", function()
	expect(Landing.formed(light(FORM.angle, true), FORM) == nil)
	expect(Landing.formed(light(FORM.angle + 15, true), FORM) == nil, "a light opened wider (LandingLights.stand)")
end)

test("form: a par's own light at Angle 90 unshadowed is no landing light, so the pars' count FAILs", function()
	local why = Landing.formed(light(90, false), FORM)
	expect(why == "unshadowed", tostring(why))
	-- the sampler counts formed lights only: the pars' own lights add none
	local parsOwn = Landing.judge({ canopy(0, HEADS, PARS, { lights = HEADS, owned = HEADS }) }, ECLIPSE, ECL, 0, 1)
	expect(parsOwn.status == STATUS.Fail, parsOwn.evidence)
end)

test("form: narrow or dark is no landing light", function()
	expect(Landing.formed(light(FORM.angle - 40, true), FORM) ~= nil, "a narrow lens light passed")
	local dark = light(FORM.angle, true)
	dark.lit = false
	expect(Landing.formed(dark, FORM) == "dark")
end)

test("no landing light on is NOT RUN", function()
	expect(Landing.judge({ at(0, { [FAM.Heads] = "1111" }) }, CENSUS, ECL4, 0, 1).status == STATUS.NotRun)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
