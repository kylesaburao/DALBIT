--!strict
-- Offline tests for the coordinated-firing play recipes' sample shape and count judgements (ServerStorage.DalbitPlayKit.
-- PlayKitRecipeCoordRules; brief 85 round 2). Each rule is calibrated: it must PASS on correct samples and FAIL on a planted
-- fault. They catch: a pattern or variant other than the case's passing, or a then pattern that never follows; a count
-- under the spec's passing as "at least one lit" (most, rises), a census short of the spec's count reading as a FAIL
-- rather than NOT RUN; a failing count with no fixture ids or no first and last lit second in its evidence; lasers opening
-- a bar late passing; fewer distinct sets than the spec's passing as moving; a held level read as a walking pointer; a
-- beam end shortened along its own line, or a ring's ride carrying the beam, read as a turn, and a 2 degree turn read as
-- none (carried); an error from a coordination script lost among others. Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_coord_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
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

local CENSUS: Census = {
	venue = "eclipse",
	ids = { [FAM.Lasers] = ids("L", 4), [FAM.Heads] = ids("H", 4), [FAM.Strobes] = ids("S", 2) },
}

test("pattern: the case's pattern and variant pass; another variant, or no then pattern, fails", function()
	local samples = { at(0, nil, { pattern = "runway" }), at(2, nil, { pattern = "carousel", variant = "ROUND" }) }
	expect(Rules.pattern(samples, { pattern = "carousel", variant = "ROUND" }, 2, 10).status == STATUS.Pass)
	expect(Rules.pattern(samples, { pattern = "carousel", variant = "MIRROR" }, 2, 10).status == STATUS.Fail)
	expect(Rules.pattern(samples, { pattern = "kick_wave" }, 2, 10).status == STATUS.Fail)
	local drop = { at(0, nil, { pattern = "riser" }), at(5, nil, { pattern = "burst" }) }
	expect(Rules.pattern(drop, { pattern = "riser", thenPattern = "burst" }, 0, 6).status == STATUS.Pass)
	expect(Rules.pattern({ drop[1] }, { pattern = "riser", thenPattern = "burst" }, 0, 6).status == STATUS.Fail)
end)

test("most: the spec's count passes; one fewer fails naming the lit ids and the first and last lit second", function()
	local good = { at(0, { [FAM.Heads] = "1100" }), at(1, { [FAM.Heads] = "1111" }), at(2, { [FAM.Heads] = "0000" }) }
	local v = Rules.most(good, CENSUS, FAM.Heads, 4, 0, 3)
	expect(v.status == STATUS.Pass, v.evidence)
	expect(string.find(v.evidence, "first lit 0.000 s, last lit 1.000 s", 1, true) ~= nil, v.evidence)
	local short = { at(0, { [FAM.Heads] = "1110" }) }
	local bad = Rules.most(short, CENSUS, FAM.Heads, 4, 0, 3)
	expect(bad.status == STATUS.Fail, bad.evidence)
	expect(string.find(bad.evidence, "H1, H2, H3", 1, true) ~= nil, bad.evidence)
end)

test("most: white counts as lit; a census short of the spec's count is NOT RUN, not FAIL", function()
	expect(Rules.most({ at(0, { [FAM.Heads] = "2222" }) }, CENSUS, FAM.Heads, 4, 0, 1).status == STATUS.Pass)
	local half: Census = { venue = "hanmadang", ids = { [FAM.Heads] = ids("H", 2) } }
	expect(Rules.most({ at(0, { [FAM.Heads] = "11" }) }, half, FAM.Heads, 4, 0, 1).status == STATUS.NotRun)
end)

test("rises: rows rising to the spec's count pass; stopping short, or never rising, fails", function()
	local rows = { at(0, { [FAM.Heads] = "1000" }), at(1, { [FAM.Heads] = "1100" }), at(2, { [FAM.Heads] = "1111" }) }
	expect(Rules.rises(rows, CENSUS, FAM.Heads, 4, 0, 3).status == STATUS.Pass)
	expect(Rules.rises({ rows[1], rows[2] }, CENSUS, FAM.Heads, 4, 0, 3).status == STATUS.Fail)
	expect(Rules.rises({ rows[3] }, CENSUS, FAM.Heads, 4, 0, 3).status == STATUS.Fail)
end)

test("opens: lasers first lit within a beat of the pattern's open pass; a bar late, or never, fails", function()
	local onTime = { at(0, { [FAM.Lasers] = "0000" }), at(8.7, { [FAM.Lasers] = "1100" }) }
	expect(Rules.opens(onTime, CENSUS, FAM.Lasers, 8.626, 0.462, 1.241, 10).status == STATUS.Pass)
	local late = { at(0, { [FAM.Lasers] = "0000" }), at(10.5, { [FAM.Lasers] = "1100" }) }
	expect(Rules.opens(late, CENSUS, FAM.Lasers, 8.626, 0.462, 1.241, 12).status == STATUS.Fail)
	expect(Rules.opens({ late[1] }, CENSUS, FAM.Lasers, 8.626, 0.462, 1.241, 12).status == STATUS.Fail)
end)

test("moves: at least the spec's distinct lit sets pass; fewer fail; a dark set is no set", function()
	local wave = {
		at(0, { [FAM.Lasers] = "1000" }),
		at(1, { [FAM.Lasers] = "0100" }),
		at(2, { [FAM.Lasers] = "0010" }),
		at(3, { [FAM.Lasers] = "0001" }),
		at(4, { [FAM.Lasers] = "0000" }),
	}
	expect(Rules.moves(wave, Rules.family(FAM.Lasers), 4, 0, 5).status == STATUS.Pass)
	expect(Rules.moves(wave, Rules.family(FAM.Lasers), 5, 0, 5).status == STATUS.Fail)
end)

test("pointer: a walking peak counts its sets; every head at one level is no pointer", function()
	local lit = { true, true, true, true }
	local held = Rules.peakSignature(lit, { 0.3, 0.3, 0.3, 0.3 })
	expect(held == "1111", held)
	local walk = {
		at(0, nil, { peaks = held }),
		at(1, nil, { peaks = Rules.peakSignature(lit, { 1, 0.3, 0.3, 0.3 }) }),
		at(2, nil, { peaks = Rules.peakSignature(lit, { 0.3, 1, 0.3, 0.3 }) }),
	}
	expect(Rules.moves(walk, Rules.pointer, 2, 0, 3).status == STATUS.Pass)
	expect(Rules.moves({ walk[1] }, Rules.pointer, 1, 0, 3).status == STATUS.Fail)
end)

test("carried: a shortened beam and a ride along with its ring keep the direction; a 2 degree turn does not", function()
	local axes = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
	local base = Rules.carried({ 0, 10, 0 }, { 30, 0, 0 }, axes) :: { number }
	local stopped = Rules.carried({ 0, 10, 0 }, { 15, 5, 0 }, axes) :: { number }
	expect(Rules.angleDeg(base, stopped) < Rules.AimToleranceDeg, "an occlusion stop on the line turned the aim")
	local ridden = Rules.carried({ 0, 4, 0 }, { 30, -6, 0 }, axes) :: { number }
	expect(Rules.angleDeg(base, ridden) < Rules.AimToleranceDeg, "the ring's ride turned the aim")
	local r = math.rad(2)
	local turnedEnd = { 30 * math.cos(r), 10 - 10 * math.cos(r) - 30 * math.sin(r), 0 }
	local turned = Rules.carried({ 0, 10, 0 }, turnedEnd, axes) :: { number }
	expect(Rules.angleDeg(base, turned) > Rules.AimToleranceDeg, "a 2 degree turn read as still")
	-- a carrier turned a quarter about Y: the same world beam reads in its own frame
	local yawed = Rules.carried({ 0, 0, 0 }, { 1, 0, 0 }, { { 0, 0, -1 }, { 0, 1, 0 }, { 1, 0, 0 } }) :: { number }
	expect(math.abs(yawed[3] - 1) < 1e-9, "the carrier's axes were not applied")
	expect(Rules.carried({ 1, 1, 1 }, { 1, 1, 1 }, axes) == nil, "a zero-length beam has a direction")
end)

test("console: an error from a coordination script fails; others pass", function()
	local errors = { { message = "ReplicatedStorage.DalbitClub.CoordVenue:12: boom" }, { message = "Other: fine" } }
	expect(Rules.console(errors, { "CoordVenue" }).status == STATUS.Fail)
	expect(Rules.console({ errors[2] }, { "CoordVenue" }).status == STATUS.Pass)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
