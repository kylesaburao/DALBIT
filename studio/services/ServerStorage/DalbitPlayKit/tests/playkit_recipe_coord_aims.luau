--!strict
-- Offline tests for the coordinated-firing play recipes' aim judgements (ServerStorage.DalbitPlayKit.
-- PlayKitRecipeCoordAims; brief 85 items 18 and 28), calibrated to PASS on still aims and FAIL on a planted turn. They
-- catch: a 2 degree turn of one beam passing, or its FAIL not naming the beam, the degrees and the second; a slow drift in
-- 0.1 degree steps passing as still frame to frame; a beam relit at another aim in the same stage passing; the handover
-- between two patterns or stages read as a turn; heads that never turn, or one head held still the whole stretch, passing
-- as today's head motion; a pattern shown in a no-pattern stretch passing. Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_aims.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Aims = require("../PlayKitRecipeCoordAims")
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
	local ok, err = pcall(fn)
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

local CENSUS: Census = {
	venue = "hanmadang",
	ids = { [FAM.Lasers] = { "HoopOuter01/1", "HoopOuter02/1" }, [FAM.Heads] = { "Cone1", "Cone2" } },
}
-- a unit direction turned `deg` degrees from straight down toward +X
local function down(deg: number): Rules.Dir
	local r = math.rad(deg)
	return { math.sin(r), -math.cos(r), 0 }
end
local KW = { pattern = "kick_wave", stage = 1 }
local function aimed(t: number, aims: { [string]: Rules.Dir }, pattern: string?, stage: number?): Sample
	return at(t, { [FAM.Lasers] = "11" }, { pattern = pattern or KW.pattern, stage = stage or KW.stage, aims = aims })
end

test("still: beams lit once and relit at the same aim pass", function()
	local samples = { aimed(0, { ["1"] = down(10), ["2"] = down(20) }), aimed(1, {}), aimed(2, { ["1"] = down(10) }) }
	local v = Aims.still(samples, CENSUS, 0, 3)
	expect(v.status == STATUS.Pass, v.evidence)
end)

test("still: one beam turned 2 degrees fails naming it, its degrees and second", function()
	local samples = { aimed(0, { ["1"] = down(10), ["2"] = down(20) }), aimed(1.5, { ["2"] = down(22) }) }
	local f = Aims.still(samples, CENSUS, 0, 3)
	expect(f.status == STATUS.Fail, f.evidence)
	expect(string.find(f.evidence, "HoopOuter02/1 2.00 deg at 1.500 s", 1, true) ~= nil, f.evidence)
end)

test("still: a drift written in record steps adds up against the first aim and fails", function()
	local samples = {}
	for i = 0, 10 do
		table.insert(samples, aimed(i * 0.1, { ["1"] = down(10 + i * Rules.AimRecordDeg) }))
	end
	expect(Aims.still(samples, CENSUS, 0, 2).status == STATUS.Fail)
end)

test(
	"still: a beam relit at another aim in the same stage fails; a new stage or pattern starts its aim again",
	function()
		local relit = { aimed(0, { ["1"] = down(10) }), aimed(1, { ["1"] = down(25) }) }
		expect(Aims.still(relit, CENSUS, 0, 2).status == STATUS.Fail)
		local handover = { aimed(0, { ["1"] = down(10) }, "carousel", 1), aimed(1, { ["1"] = down(25) }) }
		expect(Aims.still(handover, CENSUS, 0, 2).status == STATUS.Pass)
		local stage = { aimed(0, { ["1"] = down(10) }, nil, 1), aimed(1, { ["1"] = down(25) }, nil, 2) }
		expect(Aims.still(stage, CENSUS, 0, 2).status == STATUS.Pass)
	end
)

test("still: no lit beam's aim read is NOT RUN", function()
	expect(Aims.still({ aimed(0, {}) }, CENSUS, 0, 1).status == STATUS.NotRun)
end)

test("heads: every head turning passes; one head held still, or none turning, fails", function()
	local function headed(t: number, heading: { [string]: Rules.Dir }): Sample
		return at(t, { [FAM.Heads] = "11" }, { heading = heading })
	end
	local moving =
		{ headed(0, { ["1"] = down(0), ["2"] = down(0) }), headed(1, { ["1"] = down(30), ["2"] = down(15) }) }
	local v = Aims.heads(moving, CENSUS, 0, 2)
	expect(v.status == STATUS.Pass, v.evidence)
	local oneStill = { headed(0, { ["1"] = down(0), ["2"] = down(0) }), headed(1, { ["1"] = down(30) }) }
	local f = Aims.heads(oneStill, CENSUS, 0, 2)
	expect(f.status == STATUS.Fail and string.find(f.evidence, "Cone2", 1, true) ~= nil, f.evidence)
	expect(Aims.heads({ headed(0, { ["1"] = down(0) }) }, CENSUS, 0, 2).status == STATUS.Fail)
end)

test("slotOff: no pattern passes; a pattern shown fails", function()
	expect(Aims.slotOff({ at(0), at(1) }, 0, 2).status == STATUS.Pass)
	expect(Aims.slotOff({ at(0), at(1, nil, { pattern = "runway" }) }, 0, 2).status == STATUS.Fail)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
