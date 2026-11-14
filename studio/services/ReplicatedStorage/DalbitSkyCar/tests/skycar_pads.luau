--!strict
-- Offline tests for the sky car's bays (ReplicatedStorage.DalbitSkyCar.SkyCarPads; runtime.md "Pads"; brief 68 items 45
-- and 46). They catch: a pad's climb not defaulting to Kit.SkyCar.Climb or its out direction not made flat and unit; a
-- malformed bay kept, or left out without its reason (each reason once); a car per pad that is not a Home pad, or in an
-- order that changes between runs; a car offered its own bay, or a car on an Arrival pad offered anything but its home;
-- a second car reserving a held Arrival pad, or a non-holder freeing it; and exit spots off the pad's lobby side, not
-- centred, not spaced, or not facing the lobby. Kit comes in as source text with the stubs' host
-- (studio/npc/tests/kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pads.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarPads = require("../SkyCarPads")
local SkyCarNames = require("../SkyCarNames")
local SkyCarTypes = require("../SkyCarTypes")
local SkyCarVec = require("../SkyCarVec")

type Vec = SkyCarTypes.Vec
type Record = SkyCarPads.Record

local C = Kit.SkyCar
local Role = SkyCarNames.Role
local Reason = SkyCarPads.Reason

-- the tests' own tolerance for a float's last bits
local EPS = 1e-9
-- the test's bays: keys and names
local MOON, GARDEN, THIRD = "Moon", "Garden", "Third"
local MOON_NAME, GARDEN_NAME, THIRD_NAME = "MOONLIGHT", "SKY GARDEN", "THIRD"
-- a pad's own climb, unlike Kit.SkyCar.Climb
local OWN_CLIMB = C.Climb + 16

-- ---------------------------------------------------------------- harness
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
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > EPS then
		error(string.format("%s: expected %.17g, got %.17g", what, expected, actual), 2)
	end
end
local v = SkyCarVec.new

-- a pad record: its id is bay .. role .. n; out is +x tilted a little, so read must flatten it
local function pad(bay: string, name: string, role: string, n: number, climb: number?): Record
	return {
		id = bay .. role .. tostring(n),
		bay = bay,
		bayName = name,
		role = role,
		pos = v(n * 20, 600, 0),
		out = v(2, 0.5, 0),
		climb = climb,
	}
end
-- a well-formed bay: two Home pads (listed out of id order) and one Arrival pad
local function bay(key: string, name: string): { Record }
	return { pad(key, name, Role.Home, 2), pad(key, name, Role.Arrival, 1, OWN_CLIMB), pad(key, name, Role.Home, 1) }
end
local function all(...: { Record }): { Record }
	local out: { Record } = {}
	for _, list in { ... } do
		table.move(list, 1, #list, #out + 1, out)
	end
	return out
end
local function ids(pads: { SkyCarTypes.Pad }): string
	local list: { string } = {}
	for _, p in pads do
		table.insert(list, p.id)
	end
	return table.concat(list, " ")
end

-- ---------------------------------------------------------------- tests
test("two good bays: Home pads by id, the Arrival pad, the name, the climb and a flat unit out", function()
	local bays, problems = SkyCarPads.read(all(bay(MOON, MOON_NAME), bay(GARDEN, GARDEN_NAME)), C)
	check(#problems == 0, "good bays have problems")
	local moon = bays[MOON]
	check(moon ~= nil and bays[GARDEN] ~= nil, "a good bay is missing")
	check(moon.name == MOON_NAME and moon.key == MOON, "the bay's name or key is wrong")
	check(ids(moon.homes) == MOON .. Role.Home .. "1 " .. MOON .. Role.Home .. "2", "the Home pads are not by id")
	check(moon.arrival.role == Role.Arrival, "the arrival is not the Arrival pad")
	check(moon.homes[1].climb == C.Climb, "a pad with no Climb does not take Kit.SkyCar.Climb")
	check(moon.arrival.climb == OWN_CLIMB, "a pad's own Climb is not kept")
	local out = moon.homes[1].out
	near(out.x, 1, "out.x")
	near(out.y, 0, "out.y")
	near(SkyCarVec.len(out), 1, "|out|")
end)

test("a malformed bay is left out with its reason, each reason once", function()
	local function badRole(): { Record }
		local list = bay(THIRD, THIRD_NAME)
		list[1].role = "Gate" -- neither Home nor Arrival
		return list
	end
	local function badOut(out: Vec): { Record }
		local list = bay(THIRD, THIRD_NAME)
		list[2].out = out
		return list
	end
	local function badNames(): { Record }
		local list = bay(THIRD, THIRD_NAME)
		list[3].bayName = GARDEN_NAME
		return list
	end
	local cases: { { records: { Record }, reason: string } } = {
		{ records = badRole(), reason = Reason.Role },
		{ records = badOut(v(0, 0, 0)), reason = Reason.Out },
		{ records = badOut(v(0, 1, 0)), reason = Reason.Out }, -- straight up: no horizontal part
		{ records = badNames(), reason = Reason.Names },
		{ records = { pad(THIRD, THIRD_NAME, Role.Arrival, 1) }, reason = Reason.NoHome },
		{ records = { pad(THIRD, THIRD_NAME, Role.Home, 1) }, reason = Reason.NoArrival },
		{
			records = all(bay(THIRD, THIRD_NAME), { pad(THIRD, THIRD_NAME, Role.Arrival, 2) }),
			reason = Reason.Arrivals,
		},
	}
	for _, case in cases do
		local bays, problems = SkyCarPads.read(all(bay(MOON, MOON_NAME), case.records), C)
		check(bays[THIRD] == nil, "a bay with " .. case.reason .. " was kept")
		check(bays[MOON] ~= nil, "a good bay was left out beside one with " .. case.reason)
		check(#problems == 1, case.reason .. ": expected one problem, got " .. #problems)
		check(
			problems[1].bay == THIRD and problems[1].reason == case.reason,
			"the problem does not name " .. case.reason
		)
	end
end)

test("homes: one car per Home pad, by bay key then pad id", function()
	local bays = SkyCarPads.read(all(bay(MOON, MOON_NAME), bay(GARDEN, GARDEN_NAME)), C)
	local want = table.concat({
		GARDEN .. Role.Home .. "1",
		GARDEN .. Role.Home .. "2",
		MOON .. Role.Home .. "1",
		MOON .. Role.Home .. "2",
	}, " ")
	check(ids(SkyCarPads.homes(bays)) == want, "homes: " .. ids(SkyCarPads.homes(bays)))
end)

test("destinations: from home every other bay by key; from an Arrival pad only home", function()
	local bays = SkyCarPads.read(all(bay(MOON, MOON_NAME), bay(GARDEN, GARDEN_NAME), bay(THIRD, THIRD_NAME)), C)
	local fromHome = table.concat(SkyCarPads.destinations(bays, MOON, MOON, false), " ")
	check(fromHome == GARDEN .. " " .. THIRD, "from home: " .. fromHome)
	local fromArrival = table.concat(SkyCarPads.destinations(bays, GARDEN, MOON, true), " ")
	check(fromArrival == MOON, "from an Arrival pad: " .. fromArrival)
end)

test("arrival: the bay's Arrival pad, nil for a bay that is not there", function()
	local bays = SkyCarPads.read(bay(MOON, MOON_NAME), C)
	local arrival = SkyCarPads.arrival(bays, MOON)
	check(arrival ~= nil and arrival.id == MOON .. Role.Arrival .. "1", "not the bay's Arrival pad")
	check(SkyCarPads.arrival(bays, GARDEN) == nil, "an unknown bay has an Arrival pad")
end)

test("reservations: one holder at a time, freed only by it", function()
	local res: SkyCarPads.Reservations = {}
	local first, second = "car1", "car2"
	check(SkyCarPads.reserve(res, GARDEN, first), "a free pad was not reserved")
	check(SkyCarPads.reserve(res, GARDEN, first), "its holder could not reserve it again")
	check(not SkyCarPads.reserve(res, GARDEN, second), "a held pad was reserved by another car")
	SkyCarPads.free(res, GARDEN, second)
	check(SkyCarPads.holder(res, GARDEN) == first, "a car that does not hold the pad freed it")
	SkyCarPads.free(res, GARDEN, first)
	check(SkyCarPads.holder(res, GARDEN) == nil, "the holder did not free it")
	check(SkyCarPads.reserve(res, GARDEN, second), "a freed pad was not reserved")
end)

test("exitPoints: a centred row on the lobby side, ExitBack behind, ExitGap apart, facing the lobby", function()
	local bays = SkyCarPads.read(bay(MOON, MOON_NAME), C)
	local p = bays[MOON].arrival
	check(#SkyCarPads.exitPoints(p, 0, C) == 0, "no riders give spots")
	local n = 3
	local spots = SkyCarPads.exitPoints(p, n, C)
	check(#spots == n, "not n spots")
	local sum = v(0, 0, 0)
	for i, s in spots do
		local rel = SkyCarVec.sub(s.pos, p.pos)
		near(SkyCarVec.dot(rel, p.out), -C.ExitBack, "spot " .. i .. " is not ExitBack behind the pad")
		near(rel.y, 0, "spot " .. i .. " is not on the deck")
		near(SkyCarVec.dot(s.look, p.out), -1, "spot " .. i .. " does not face the lobby")
		near(s.up.y, 1, "spot " .. i .. " is not upright")
		if i > 1 then
			near(SkyCarVec.len(SkyCarVec.sub(s.pos, spots[i - 1].pos)), C.ExitGap, "spots are not ExitGap apart")
		end
		sum = SkyCarVec.add(sum, s.pos)
	end
	local mid = SkyCarVec.sub(SkyCarVec.scale(sum, 1 / n), p.pos)
	near(SkyCarVec.len(SkyCarVec.add(mid, SkyCarVec.scale(p.out, C.ExitBack))), 0, "the row is not centred")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_pads: " .. table.concat(failed, ", "))
end
