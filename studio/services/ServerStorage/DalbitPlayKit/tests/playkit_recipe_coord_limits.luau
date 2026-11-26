--!strict
-- Offline tests for the coordinated-firing play recipes' precondition (ServerStorage.DalbitPlayKit.
-- PlayKitRecipeCoordLimits; brief 85 round 2, coord.limits), calibrated on the checkout itself: the committed
-- SeoulShowPlan HeadLimits page against the limits Kit's head inputs make, and Kit's inputs against themselves, both PASS;
-- a planted fault FAILs. They catch: the page's limits drifting from Kit's inputs (a stale page) with the page still
-- passing; a stale cap, a missing field or a field that is not a number passing, or its FAIL not naming the field; a
-- rounding inside the page's last place failing; the inputs read from Kit leaving a field out. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_limits.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`; kitload loads Kit
-- from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local KitLoad = require("../../../../npc/tests/kitload")
local Limits = require("../PlayKitRecipeCoordLimits")
local Plan = require("../../../../build/Plan")
local Rules = require("../PlayKitRecipeCoordRules")
local SeoulShowPlan = require("../../../ReplicatedStorage/DalbitShared/SeoulShowPlan")
local kitSrc, stubsHostSrc = ...
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)

local STATUS = Rules.Status
local PAGE_LABEL = "the page"
local INPUTS_LABEL = "the inputs"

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

local function has(evidence: string, text: string): boolean
	return string.find(evidence, text, 1, true) ~= nil
end

local INPUTS = Limits.inputs(Kit)
local PAGE: { [string]: any } = SeoulShowPlan.Production.HeadLimits
local WANT = Limits.stadium(INPUTS)

-- the fields each table must hold, by the module's contract (PlayKitRecipeCoordLimits' header): a Kit key renamed reads
-- nil, which compare would never see, since it walks only the fields want holds
local FIELDS = {
	inputs = {
		"panHalfTurns",
		"panSpeed",
		"tiltSpeed",
		"accel",
		"tiltPastDown",
		"headPanSpeed",
		"headTiltSpeed",
		"headTiltMax",
		"momentSpeed",
	},
	stadium = { "PanMin", "PanMax", "TiltMin", "PanVelocity", "TiltVelocity", "PanAcceleration", "TiltAcceleration" },
	eclipse = { "PanHalfTurns", "HeadPanSpeed", "HeadTiltSpeed", "HeadTiltMax", "MomentSpeed", "MomentAccel" },
}

-- every named field a number, and no other field
local function exactly(label: string, t: { [string]: any }, names: { string })
	for _, name in names do
		expect(type(t[name]) == "number", string.format("%s %s is %s, not a number", label, name, tostring(t[name])))
	end
	local count = 0
	for _ in t do
		count += 1
	end
	expect(count == #names, string.format("%s holds %d fields, the contract %d", label, count, #names))
end

test(
	"Kit's inputs, the stadium limits and ECLIPSE's: every contract field read from the real Kit, each a number",
	function()
		exactly("inputs", INPUTS :: any, FIELDS.inputs)
		exactly("stadium", WANT, FIELDS.stadium)
		exactly("eclipse", Limits.eclipse(INPUTS), FIELDS.eclipse)
	end
)

test("a Kit with a head input renamed fails the field check (the planted fault)", function()
	local renamed = table.clone(INPUTS) :: any
	renamed.headTiltMax = nil
	local ok = pcall(exactly, "inputs", renamed, FIELDS.inputs)
	expect(not ok, "a missing headTiltMax passed the field check")
end)

test("the committed page matches Kit's inputs to the page's rounding and passes", function()
	local v = Limits.compare(PAGE_LABEL, PAGE, WANT, Limits.PageRound)
	expect(v.status == STATUS.Pass, v.evidence)
	for name in WANT do
		expect(has(v.evidence, name .. " "), "the evidence names " .. name .. ": " .. v.evidence)
	end
end)

test("a value inside the page's last place passes", function()
	local name = next(WANT) :: string
	local got = table.clone(WANT)
	got[name] = WANT[name] + Limits.PageRound * 0.5
	expect(Limits.compare(PAGE_LABEL, got, WANT, Limits.PageRound).status == STATUS.Pass)
end)

test("a stale cap on the page fails, naming the field", function()
	for name in WANT do
		local got = table.clone(PAGE)
		got[name] = WANT[name] + Limits.PageRound * 4
		local v = Limits.compare(PAGE_LABEL, got, WANT, Limits.PageRound)
		expect(v.status == STATUS.Fail, name .. " stale passed: " .. v.evidence)
		expect(has(v.evidence, name .. " ") and has(v.evidence, "!= Kit's"), v.evidence)
	end
end)

test("a page made from a stale Kit input fails", function()
	local stale = table.clone(INPUTS) :: any
	stale.panSpeed = INPUTS.panSpeed * 0.5
	local v = Limits.compare(PAGE_LABEL, Limits.stadium(stale), WANT, Limits.PageRound)
	expect(v.status == STATUS.Fail, "a page from half the pan speed passed: " .. v.evidence)
	expect(has(v.evidence, "PanVelocity") and has(v.evidence, "!= Kit's"), v.evidence)
end)

test("a missing field and a field that is not a number fail, naming the field", function()
	local name = next(WANT) :: string
	local missing = table.clone(PAGE)
	missing[name] = nil
	local m = Limits.compare(PAGE_LABEL, missing, WANT, Limits.PageRound)
	expect(m.status == STATUS.Fail and has(m.evidence, name .. " missing"), m.evidence)
	local text = table.clone(PAGE)
	text[name] = tostring(PAGE[name])
	local t = Limits.compare(PAGE_LABEL, text, WANT, Limits.PageRound)
	expect(t.status == STATUS.Fail and has(t.evidence, name .. " missing"), t.evidence)
end)

test("ECLIPSE: the client's inputs equal to Kit's pass; one changed input fails, naming it", function()
	local want = Limits.eclipse(INPUTS)
	expect(Limits.compare(INPUTS_LABEL, Limits.eclipse(INPUTS), want, 0).status == STATUS.Pass)
	local stale = table.clone(INPUTS) :: any
	stale.headTiltMax = INPUTS.headTiltMax + 1
	local v = Limits.compare(INPUTS_LABEL, Limits.eclipse(stale), want, 0)
	expect(v.status == STATUS.Fail and has(v.evidence, "HeadTiltMax") and has(v.evidence, "!= Kit's"), v.evidence)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
