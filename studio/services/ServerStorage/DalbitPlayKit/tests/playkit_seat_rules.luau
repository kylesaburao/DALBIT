--!strict
-- Offline tests for the PlayKit's seat-response rules (ServerStorage.DalbitPlayKit.PlayKitSeatRules; brief 70 item 2).
-- They catch: a vent whose posts moved instead of lengthening from fixed bottoms, or whose risen top reaches the head; a
-- hood whose rod moved instead of lengthening from its fixed top, or that dropped the wrong distance; a part that did not
-- return to rest; a hood light that did not warm or cool; snapshots that list different parts; and a settle wait shorter
-- than the tween. The values are test data. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_seat_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PlayKitSeatRules = require("../PlayKitSeatRules")

type PartRec = PlayKitSeatRules.PartRec
type Snapshot = PlayKitSeatRules.Snapshot
type Verdict = PlayKitSeatRules.Verdict

local Check = PlayKitSeatRules.NAMES.Check

local RISE, DROP = 0.3, 0.8
local HEAD = 4.5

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
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function part(name: string, y: number, halfY: number, stretch: boolean): PartRec
	return { name = name, y = y, halfY = halfY, stretch = stretch }
end

-- a vent: a moving slab 3 to 3.5 and a post from 0 to 3
local function vent(rise: number, postGrows: boolean): Snapshot
	local postHalf = if postGrows then (3 + rise) / 2 else 1.5
	return {
		parts = {
			part("Slab", 3.25 + rise, 0.25, false),
			part("Post", postHalf, postHalf, true),
		},
	}
end

-- a hood: a moving body 8 to 12 and a rod from 12 down to 0
local function hood(drop: number, rodGrows: boolean, light: { number }?): Snapshot
	local rodHalf = if rodGrows then (12 + drop) / 2 else 6
	return {
		parts = {
			part("Body", 10 - drop, 2, false),
			part("Rod", 12 - rodHalf, rodHalf, true),
		},
		light = light,
	}
end

local function get(v: Verdict, name: string): PlayKitSeatRules.Check
	for _, c in v.checks do
		if c.name == name then
			return c
		end
	end
	error("no check " .. name, 2)
end

local function ventVerdict(seated: Snapshot, back: Snapshot, headBottom: number?): Verdict
	return PlayKitSeatRules.judge({ shift = RISE, hood = false, headBottom = headBottom }, vent(0, false), seated, back)
end

test("a vent that rises with its posts lengthening passes", function()
	local v = ventVerdict(vent(RISE, true), vent(0, false), HEAD)
	check(v.pass, "vent fails")
	check(math.abs(get(v, Check.Shift).value - RISE) < 1e-9, "the union top did not rise by the shift")
	check(math.abs(get(v, Check.Clearance).value - (HEAD - 3.5 - RISE)) < 1e-9, "clearance wrong")
end)

test("a vent whose posts move instead of lengthening fails moved", function()
	local v = ventVerdict(vent(RISE, false), vent(0, false), HEAD)
	check(not v.pass and not get(v, Check.Moved).pass, "unlengthened posts passed")
end)

test("a vent that reaches the head fails clearance", function()
	local v = ventVerdict(vent(RISE, true), vent(0, false), 3.5 + RISE)
	check(not v.pass and not get(v, Check.Clearance).pass, "a touching head passed")
end)

test("a vent with no head measurement has no clearance row", function()
	local v = ventVerdict(vent(RISE, true), vent(0, false), nil)
	local found = false
	for _, c in v.checks do
		found = found or c.name == Check.Clearance
	end
	check(v.pass and not found, "clearance judged with no head")
end)

test("a part that does not return fails returned", function()
	local v = ventVerdict(vent(RISE, true), vent(RISE, true), HEAD)
	check(not v.pass and not get(v, Check.Returned).pass and get(v, Check.Moved).pass, "a stuck vent passed")
end)

test("a hood that drops with its rod lengthening from the top passes", function()
	local v = PlayKitSeatRules.judge({ shift = -DROP, hood = true }, hood(0, false), hood(DROP, true), hood(0, false))
	check(v.pass, "hood fails")
	check(math.abs(get(v, Check.Shift).value + DROP) < 1e-9, "the union bottom did not drop by the shift")
end)

test("a hood whose rod moves instead of lengthening fails moved", function()
	local v = PlayKitSeatRules.judge({ shift = -DROP, hood = true }, hood(0, false), hood(DROP, false), hood(0, false))
	check(not v.pass and not get(v, Check.Moved).pass, "an unlengthened rod passed")
end)

test("a hood that drops the wrong distance fails shift", function()
	local v = PlayKitSeatRules.judge({ shift = -DROP, hood = true }, hood(0, false), hood(0.5, true), hood(0, false))
	check(not get(v, Check.Shift).pass, "a short drop passed")
end)

local REST_LIGHT, SEATED_LIGHT = { 1, 1, 1 }, { 1, 0.69, 0.44 }
local function lit(seated: { number }, back: { number }): Verdict
	local params: PlayKitSeatRules.Params = {
		shift = -DROP,
		hood = true,
		light = { seated = SEATED_LIGHT, rest = REST_LIGHT },
	}
	return PlayKitSeatRules.judge(params, hood(0, false, REST_LIGHT), hood(DROP, true, seated), hood(0, false, back))
end

test("a hood light that warms and returns passes", function()
	check(lit(SEATED_LIGHT, REST_LIGHT).pass, "the lit hood fails")
end)

test("a hood light that stays at rest fails lightSeated, one that stays warm fails lightBack", function()
	check(not get(lit(REST_LIGHT, REST_LIGHT), Check.LightSeated).pass, "an unwarmed light passed")
	check(not get(lit(SEATED_LIGHT, SEATED_LIGHT), Check.LightBack).pass, "a light that stayed warm passed")
end)

test("a hood light missing from a snapshot fails", function()
	local params: PlayKitSeatRules.Params = {
		shift = -DROP,
		hood = true,
		light = { seated = SEATED_LIGHT, rest = REST_LIGHT },
	}
	local v = PlayKitSeatRules.judge(params, hood(0, false), hood(DROP, true), hood(0, false))
	check(not v.pass and not get(v, Check.LightSeated).pass, "a missing colour passed")
end)

test("snapshots listing different parts fail parts", function()
	local seated = vent(RISE, true)
	table.remove(seated.parts)
	local v = ventVerdict(seated, vent(0, false), HEAD)
	check(not get(v, Check.Parts).pass, "a missing part passed")
end)

test("the settle wait outlasts the tween", function()
	check(PlayKitSeatRules.settle(2.5) > 2.5, "settle is not past the tween")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
