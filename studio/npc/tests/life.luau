-- Offline tests for the house life's pure parts (phase 6a): HouseRules, the lifts' door and spot formulas (the
-- pure part of studio/lifts/Lifts.luau), the club's pit spots (ClubSpots), the experienced clubbers' rules (Clubbers,
-- with the sky's NightCount), and the service queue's skip, the servers' job cooldown and its give-up count (Service, Staff). Run from the repo root:
--     luau studio/npc/tests/life.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Every expected value
-- below is worked out by hand from the inputs (the plan numbers are Plan's, typed here as the tests' own), not computed
-- by the code under test.
local HouseRules = require("../HouseRules")
local Lifts = require("../../lifts/Lifts")
local ClubSpots = require("../ClubSpots")
local Clubbers = require("../Clubbers")
local NightCount = require("../../sky/client/NightCount")
local Machine = require("../Machine")
local Service = require("../Service")
local Staff = require("../Staff")
local Plan = require("../../build/Plan")

-- ---------------------------------------------------------------- harness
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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string?)
	if not v then
		error(what or "expected a truthy value", 2)
	end
end

local EPS = 1e-9

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > EPS then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- a list of plan points as text, so whole layouts compare in one line: (60,120) (60,123)
local function show(points): string
	local parts = {}
	for _, p in points do
		p = p.at or p -- a waiting spot by its place
		table.insert(parts, string.format("(%g,%g)", p[1], p[2]))
	end
	return table.concat(parts, " ")
end

local function same(points, expected: string, what: string?)
	eq(show(points), expected, what)
end

-- a generator that always draws the given unit value (Random's NextNumber and NextInteger)
local function fixed(u: number)
	return {
		NextNumber = function(_, lo, hi)
			local a, b = lo or 0, hi or 1
			return a + (b - a) * u
		end,
		NextInteger = function(_, lo, hi)
			return math.min(hi, lo + math.floor((hi - lo + 1) * u))
		end,
	}
end

-- the lift lobby's Plan values
local PLAN = {
	LOBBY = { 58, 118, 78, 150 },
	LOBBY_CONSOLE_D = 1.5,
	LOBBY_WALL = 1,
	LIFT_SIZE = 10,
	LIFT_DOOR = 5,
	LIFT_PITCH = 10.5,
	LIFTS_PER_BANK = 3,
	DANCE = { 176, 134, 214, 206 },
	DANCE_STEP = 3,
	Z_LOWER = 0,
	PIT_DEPTH = 2,
	CORE = { 44, 116, 92, 164 },
	CORE_DOOR = { 62, 74 },
	LOBBY_SPAWN = { 68, 138 },
	HOST_DESK = { 76, 113.5, 82, 116 },
	INT_X = 144,
	INT_WALL = 2,
	CLUB_DOOR = { 166, 174 },
	VESTIBULE = { 146, 156, 164, 184 },
	SECURITY_PODIUM = { 149, 159, 153, 162 },
	COAT_CHECK = { 148, 178, 160, 181 },
	VIP_RISE = 1,
	DJ_CLUB = { 223, 158, 227, 182 },
	CLUB_VIP_DANCE_SPOTS = { { 180, 107 }, { 184, 107 }, { 188, 107 }, { 192, 107 }, { 180, 111 }, { 184, 111 },
		{ 188, 111 }, { 192, 111 } },
}

-- standing places checked against the plan: a 1.2x body reaches about this far from its middle
local BODY = 0.6

-- whether a plan point's body is inside rect (shrunk by BODY), or touches it (grown by BODY)
local function inside(p, r): boolean
	return p[1] >= r[1] + BODY and p[1] <= r[3] - BODY and p[2] >= r[2] + BODY and p[2] <= r[4] - BODY
end
local function touches(p, r): boolean
	return p[1] > r[1] - BODY and p[1] < r[3] + BODY and p[2] > r[2] - BODY and p[2] < r[4] + BODY
end

local CFG = {
	PartyMax = 6,
	GreetWait = 5,
	SeekTries = 3,
	OrderWait = 40,
	FoodWait = 300,
	PayWait = 40,
	StartMin = 10,
	Venues = {
		Hwa = { host = true, order = true, stay = { 300, 600 } },
		Eclipse = { host = false, order = false, stay = { 180, 360 }, club = true },
	},
	Activities = {},
	ActivityGap = { 4, 8 },
	Areas = { ["Main.Dining"] = { y = 164, south = "DiningSouth", north = "DiningNorth" } },
	Walla = { Dining = { "A", "B" }, Umbra = { "U" }, Empty = { "Z" } },
	WallaFull = 0.5,
}

-- ---------------------------------------------------------------- Lifts
test("Lifts.doors: three a bank, west then east, south to north, as Build/Core builds them", function()
	local d = Lifts.doors(PLAN)
	eq(#d, 6, "six doors")
	-- west bank: wall x 57-58 (its middle 57.5), lobby face 58, into the lobby along +x
	eq(d[1].index, 1)
	near(d[1].x, 57.5, "west wall middle")
	eq(d[1].face, 58)
	eq(d[1].inward, 1)
	near(d[1].a0, 120.5, "door 1 from 118 + jamb 2.5")
	near(d[1].a1, 125.5)
	near(d[1].mid, 123)
	near(d[2].a0, 131, "door 2 a pitch on")
	near(d[2].mid, 133.5)
	near(d[3].a0, 141.5)
	near(d[3].a1, 146.5)
	-- east bank: wall x 78-79 (78.5), face 78, into the lobby along -x
	near(d[4].x, 78.5, "east wall middle")
	eq(d[4].face, 78)
	eq(d[4].inward, -1)
	near(d[4].mid, 123, "door 4 faces door 1")
	near(d[6].mid, 144)
	eq(d[6].index, 6)
end)

test("Lifts.pick: a random closed door, else the one that closes soonest", function()
	local open = { 0, 5, 0, 9, 9, 9 }
	eq(Lifts.pick(open, 3, fixed(0)), 1, "closed doors 1 and 3: the lowest draw")
	eq(Lifts.pick(open, 3, fixed(0.999)), 3, "the highest draw")
	eq(Lifts.pick(open, 5, fixed(0.5)), 2, "door 2 closes at 5: the middle draw of doors 1, 2 and 3")
	eq(Lifts.pick({ 7, 4, 9, 9, 9, 9 }, 1, fixed(0)), 2, "all open: door 2 closes first")
end)

test("Lifts.front: rows of three in front of the door, the first FrontStep in, the next a spot gap further in", function()
	local d = Lifts.doors(PLAN)
	-- FrontStep 3.5: the value Kit derives (Kit.Lifts.FrontStep = Kit.ClubLife.AgentRadius + Kit.Lifts.SpotGap / 2)
	local cfg = { Step = 2, SpotGap = 3, SpotRow = 3, FrontStep = 3.5 }
	same(Lifts.front(d[1], 6, cfg), "(61.5,120) (61.5,123) (61.5,126) (64.5,120) (64.5,123) (64.5,126)", "west door 1, six")
	same(Lifts.front(d[1], 4, cfg), "(61.5,120) (61.5,123) (61.5,126) (64.5,123)", "four: the odd one centred behind")
	same(Lifts.front(d[4], 2, cfg), "(74.5,124.5) (74.5,121.5)", "east door 4, a couple")
	same(Lifts.front(d[2], 1, cfg), "(61.5,133.5)", "a single, on the door's middle")
end)

-- ---------------------------------------------------------------- HouseRules
test("regroup: all done, a few seconds after the first, or failed", function()
	local W = 4
	eq(HouseRules.regroup({}, 3, 0, W), nil, "nobody there yet")
	eq(HouseRules.regroup({ { ok = true, at = 10 } }, 3, 13.9, W), nil, "one there, under the wait")
	eq(HouseRules.regroup({ { ok = true, at = 10 } }, 3, 14, W), "Arrived", "one there, the wait over")
	eq(HouseRules.regroup({ { ok = false, at = 10 } }, 3, 99, W), nil, "a failure alone does not start the wait")
	eq(HouseRules.regroup({ { ok = false, at = 1 }, { ok = true, at = 2 }, { ok = false, at = 3 } }, 3, 3, W), "Arrived",
		"all done, one there")
	eq(HouseRules.regroup({ { ok = false, at = 1 }, { ok = false, at = 2 } }, 2, 3, W), "Failed", "all failed")
	eq(HouseRules.regroup({}, 0, 0, W), "Arrived", "no members: nothing to wait for")
	eq(HouseRules.regroup({ { ok = true, at = 0 } }, 2, 1e6, math.huge), nil, "an endless wait holds for everyone")
	eq(HouseRules.regroup({ nil, { ok = true, at = 5 } } :: any, 2, 9, W), "Arrived", "the first there need not be member 1")
end)

test("lateGuests: none before the limit; at it the members still walking, whether or not anyone got there", function()
	local L = 90
	local gathered: { any } = {}
	for i = 1, 12 do
		gathered[i] = if i == 7 then nil else { ok = true, at = 20 }
	end
	eq(#HouseRules.lateGuests(gathered, 12, 10, 99.9, L), 0, "under the limit: the party still waits")
	local late = HouseRules.lateGuests(gathered, 12, 10, 100, L)
	eq(#late, 1, "at the limit: one late")
	eq(late[1], 7, "the member still walking (a seated one never started)")
	late = HouseRules.lateGuests({}, 3, 0, 90, L)
	eq(table.concat(late, ","), "1,2,3", "nobody there and the limit up: all late, so the party never waits for ever")
	late = HouseRules.lateGuests({ { ok = false, at = 5 }, nil, { ok = true, at = 6 } } :: any, 3, 0, 1e6, L)
	eq(table.concat(late, ","), "2", "a failed walk is done, not late")
	eq(#HouseRules.lateGuests({}, 0, 0, 1e6, L), 0, "no members: none late")
	eq(HouseRules.regroup({ gathered[1] }, 1, 100, math.huge), "Arrived", "the rest, all done, go on")
end)

test("spread: rows across the direction, each next row further along it", function()
	same(HouseRules.spread({ 0, 0 }, { 0, 2 }, 5, 2, 3), "(2,0) (0,0) (-2,0) (1,2) (-1,2)",
		"facing north: across runs west; the second row of two centred")
	same(HouseRules.spread({ 10, 10 }, { 1, 0 }, 1, 3, 3), "(10,10)", "one on the centre")
end)

test("guardsBehind: the others spread from the centre, the bodyguards in rows of their own past the last", function()
	-- facing north (dir 0,2), gap 3, rows of 3: five others in two rows, the second three along; the guards a row on
	same(
		HouseRules.guardsBehind({ false, false, false, false, false, true, true }, { 0, 0 }, { 0, 2 }, 3, 3),
		"(3,0) (0,0) (-3,0) (1.5,3) (-1.5,3) (1.5,6) (-1.5,6)",
		"two guards a row behind the others' second row"
	)
	-- guards anywhere in the order: each member keeps its own place, the guards' row after one row of others
	same(
		HouseRules.guardsBehind({ true, false, false, true }, { 0, 0 }, { 0, 2 }, 3, 3),
		"(1.5,3) (1.5,0) (-1.5,0) (-1.5,3)",
		"guards first and last in the order"
	)
	same(
		HouseRules.guardsBehind({ false, false }, { 10, 10 }, { 1, 0 }, 3, 3),
		show(HouseRules.spread({ 10, 10 }, { 1, 0 }, 2, 3, 3)),
		"no guards: the party's spread"
	)
	-- the greeting's numbers (Plan's greeting spot, rows stepping south, a gap of 3 in rows of 3): every guard south of
	-- every other member, and no two places nearer than half a gap
	local guards = { false, false, false, false, false, true, true, true, true }
	local pts = HouseRules.guardsBehind(guards, { 73.5, 111 }, { 0, -1 }, 3, 3)
	for i, a in pts do
		for j, b in pts do
			if i ~= j then
				local d = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
				truthy(d >= 1.5, string.format("places %d and %d apart (%.2f)", i, j, d))
				if guards[i] and not guards[j] then
					truthy(a[2] < b[2], string.format("guard %d south of member %d", i, j))
				end
			end
		end
	end
end)

test("clearStands: the stands on clear floor kept by index, the others dropped in order", function()
	local stands = { [4] = { ok = true }, [6] = { ok = false }, [5] = { ok = true }, [3] = { ok = false } }
	local kept, dropped = HouseRules.clearStands(stands, function(st)
		return st.ok
	end)
	eq(kept[4], stands[4], "a clear stand kept at its index")
	eq(kept[5], stands[5], "another")
	eq(kept[3], nil, "a stand on a bench dropped")
	eq(kept[6], nil, "a stand past the glass dropped")
	eq(table.concat(dropped, ","), "3,6", "the dropped indices, sorted")
	local none, empty = HouseRules.clearStands({}, function()
		return true
	end)
	eq(next(none), nil, "no stands: none kept")
	eq(#empty, 0, "and none dropped")
end)

test("post: beside each side of a rect, facing it", function()
	-- the host desk { 76, 113.5, 82, 116 }, 0.9 south of it
	local p = HouseRules.post({ 76, 113.5, 82, 116 }, "S", 0.9)
	same({ p.at, p.toward }, "(79,112.6) (79,113.5)", "south, in the middle")
	-- the kitchen's west counter { 6, 134, 10, 168 }, a third of the way along its east side
	p = HouseRules.post({ 6, 134, 10, 168 }, "E", 0.9, 1 / 3)
	near(p.at[1], 10.9, "east of x 10")
	near(p.at[2], 134 + 34 / 3, "a third along y")
	near(p.toward[1], 10)
	p = HouseRules.post({ 170, 64, 206, 67 }, "N", 0.9)
	same({ p.at, p.toward }, "(188,67.9) (188,67)", "north")
	p = HouseRules.post({ 149, 159, 153, 162 }, "W", 0.9)
	same({ p.at, p.toward }, "(148.1,160.5) (149,160.5)", "west")
	eq(pcall(HouseRules.post, { 0, 0, 1, 1 }, "Up", 1), false, "an unknown side is refused")
	near(HouseRules.slot(1, 2), 1 / 3, "slot 1 of 2")
	near(HouseRules.slot(2, 2), 2 / 3, "slot 2 of 2")
	near(HouseRules.slot(1, 1), 0.5, "a lone slot in the middle")
	-- the lower service lift's strip (19 long) with four servers: k / 5 puts them 3.8 apart, under the path agent's 4,
	-- so they take the four shares' middles, 4.75 apart; two servers there keep slot's thirds (6.33 apart)
	near(HouseRules.slotApart(1, 4, 19, 4), 1 / 8, "the first of four: its share's middle")
	near(HouseRules.slotApart(4, 4, 19, 4), 7 / 8, "the last of four")
	near((HouseRules.slotApart(2, 4, 19, 4) - HouseRules.slotApart(1, 4, 19, 4)) * 19, 4.75, "four apart: 19 / 4")
	near(HouseRules.slotApart(1, 2, 19, 4), 1 / 3, "two with room: slot's")
	near(HouseRules.slotApart(1, 1, 3, 4), 0.5, "a lone place in the middle either way")
end)

test("postRooms: the agent's room then a body's off a side; a body's alone nearer; none at a work top's stand", function()
	-- an agent radius and a body's room of 2 each: a gap below 1 (half a body's room) is a work top's stand
	eq(table.concat(HouseRules.postRooms(3, 2, 2), ","), "4,2", "gap 3: the agent's room, then a body's")
	eq(table.concat(HouseRules.postRooms(1.5, 2, 2), ","), "2", "gap 1.5: a body's alone")
	eq(table.concat(HouseRules.postRooms(1, 2, 2), ","), "2", "gap 1 (StandRoom / 2): a body's alone")
	eq(#HouseRules.postRooms(0.9, 2, 2), 0, "a work top's stand: spacing alone")
end)

test("area: a split zone by its plan y, any other zone its own", function()
	eq(HouseRules.area("Main.Dining", 155, CFG), "DiningSouth", "a core-side table")
	eq(HouseRules.area("Main.Dining", 182, CFG), "DiningNorth", "a north table")
	eq(HouseRules.area("Main.Dining", 164, CFG), "DiningNorth", "on the split: north")
	eq(HouseRules.area("Lower.Rooms", 50, CFG), "Lower.Rooms", "an unsplit zone")
end)

test("walla: seated over the full share of seats, capped at 1", function()
	local w = HouseRules.walla({ A = 10, B = 5, U = 40 }, { A = 40, B = 20, U = 60 }, CFG)
	near(w.Dining, 0.5, "15 seated of 60 seats, full at 30")
	eq(w.Umbra, 1, "40 seated, full at 30: capped")
	eq(w.Empty, 0, "a zone with no seats is quiet")
end)

test("visits: started and ended sittings, the open set follows", function()
	local open = {}
	local started, ended = HouseRules.visits(open, { b = true, a = true })
	eq(table.concat(started, ","), "a,b", "both start, sorted")
	eq(#ended, 0)
	started, ended = HouseRules.visits(open, { b = true, c = true })
	eq(table.concat(started, ","), "c", "only c is new")
	eq(table.concat(ended, ","), "a", "a stood up")
	eq(open.b and open.c and not open.a, true, "open is now b and c")
	started, ended = HouseRules.visits(open, { b = true, c = true })
	eq(#started + #ended, 0, "nothing new while they stay")
end)

test("floorAt: the nearest floor by height", function()
	local floors = { Main = { z = 20 }, Lower = { z = 0 } }
	eq(HouseRules.floorAt(-2, floors), "Lower", "the dance pit")
	eq(HouseRules.floorAt(1, floors), "Lower", "the VIP ledge")
	eq(HouseRules.floorAt(20, floors), "Main")
	eq(HouseRules.floorAt(11, floors), "Main")
	eq(HouseRules.floorAt(9, floors), "Lower")
end)

test("takeLook: the least worn at random, then the least near; none with no looks", function()
	eq(HouseRules.takeLook(3, { [1] = 1, [3] = 1 }, fixed(0.5)), 2, "the only unworn one")
	eq(HouseRules.takeLook(3, { [1] = 1 }, fixed(0)), 2, "lowest draw of 2 and 3")
	eq(HouseRules.takeLook(3, { [1] = 1 }, fixed(0.999)), 3, "highest draw")
	eq(HouseRules.takeLook(2, { [1] = 1, [2] = 1 }, fixed(0)), 1, "all worn: worn again")
	eq(HouseRules.takeLook(3, { [1] = 2, [2] = 1, [3] = 1 }, fixed(0.999)), 3, "the least worn of the worn")
	eq(HouseRules.takeLook(3, { [1] = 1, [2] = 1, [3] = 1 }, fixed(0), { [1] = 1, [2] = 1 }), 3,
		"all worn once: the one not worn nearby")
	eq(HouseRules.takeLook(2, { [1] = 1 }, fixed(0), { [1] = 1, [2] = 1 }), 2, "unworn before near counts")
	eq(HouseRules.takeLook(2, { [1] = 1, [2] = 2 }, fixed(0), { [1] = 1 }), 1, "worn less beats near")
	eq(HouseRules.takeLook(3, { [1] = 1, [2] = 1, [3] = 1 }, nil, { [1] = 2, [2] = 1 }), 3, "no rng: the lowest index")
	eq(HouseRules.takeLook(3, { [1] = 1, [2] = 1, [3] = 1 }, nil, { [1] = 2, [2] = 1, [3] = 1 }), 2,
		"no rng, a tie: the lowest index")
	eq(HouseRules.takeLook(0, {}, fixed(0)), nil, "no looks yet")
end)

test("addWorn: a copy with the VIP dancers' looks counted, so an event dancer takes a look not yet on the VIP floor", function()
	local uses = { [1] = 1 }
	local pick = HouseRules.addWorn(uses, { [2] = 1, [1] = 1 })
	eq(pick[1], 2, "summed")
	eq(pick[2], 1, "added")
	eq(uses[1], 1, "the original untouched")
	eq(uses[2], nil, "the original untouched")
	-- looks 1 and 2 are on the VIP floor: of 3 looks the unworn 3 is taken, then (all worn once) the VIP party, with
	-- near on the VIP floor's looks, takes the one not near
	eq(HouseRules.takeLook(3, pick, fixed(0)), 3, "the unworn one")
	pick[3] = 1
	eq(HouseRules.takeLook(3, pick, fixed(0), { [1] = 1, [2] = 1 }), 3, "worn alike: not near the VIP floor's looks")
end)

test("takeLook: 47 guests from 40 looks, every look once before any twice", function()
	local uses = {}
	for _ = 1, 47 do
		local k = HouseRules.takeLook(40, uses, fixed(0.3)) :: number
		uses[k] = (uses[k] or 0) + 1
	end
	local twice, once = 0, 0
	for i = 1, 40 do
		if uses[i] == 2 then
			twice += 1
		elseif uses[i] == 1 then
			once += 1
		end
	end
	eq(once + twice, 40, "every look worn")
	eq(twice, 7, "seven worn twice")
end)

-- a look list of n women ("W1"..) then m men ("M1"..), each kind its own head
local function pool(n: number, m: number)
	local out = {}
	for i = 1, n do
		table.insert(out, { name = "W" .. i, head = "Woman" })
	end
	for i = 1, m do
		table.insert(out, { name = "M" .. i, head = "Man" })
	end
	return out
end
local function headOf(l)
	return l.head
end
local function tally(looks)
	local kinds, names = {}, {}
	for _, l in looks do
		kinds[l.head] = (kinds[l.head] or 0) + 1
		names[l.name] = (names[l.name] or 0) + 1
	end
	return kinds, names
end

test("roster: 16 dancers from 8 women's and 4 men's looks keep the 2:1 share, each look once before twice", function()
	local out = HouseRules.roster(pool(8, 4), 16, headOf, fixed(0.5))
	eq(#out, 16, "dancers")
	local kinds, names = tally(out)
	eq(kinds.Woman, 11, "women: 16 x 8/12 = 10.67, the larger remainder")
	eq(kinds.Man, 5, "men: 16 x 4/12 = 5.33")
	for i = 1, 8 do
		truthy((names["W" .. i] or 0) >= 1 and names["W" .. i] <= 2, "W" .. i .. " worn once or twice")
	end
	for i = 1, 4 do
		truthy((names["M" .. i] or 0) >= 1 and names["M" .. i] <= 2, "M" .. i .. " worn once or twice")
	end
end)

test("roster: n within the pool takes no look twice; n of 0 is none", function()
	local _, names = tally(HouseRules.roster(pool(8, 4), 12, headOf, fixed(0.2)))
	for name, n in names do
		eq(n, 1, name .. " once")
	end
	eq(#HouseRules.roster(pool(8, 4), 0, headOf, fixed(0)), 0, "none")
	local kinds = tally(HouseRules.roster(pool(8, 4), 9, headOf, fixed(0)))
	eq(kinds.Woman, 6, "nine: six women")
	eq(kinds.Man, 3, "nine: three men")
end)

test("staffLooks: each uniform in roster order, then again by the staff furthest from the wearers", function()
	local FLOORS = { Station = "Main", ServiceLift = "Lower", GlassBar = "Lower", ServiceBar = "Lower",
		CoatCheck = "Lower", VipStand = "Lower", Kitchen = "Main" }
	local roster = {
		{ name = "S1", look = "Front", post = "Station" },
		{ name = "S2", look = "Front", post = "Station" },
		{ name = "L1", look = "Front", post = "ServiceLift" },
		{ name = "G1", look = "Front", post = "GlassBar" },
		{ name = "Cook", look = "Chef", post = "Kitchen" },
		{ name = "B1", look = "Club", post = "ServiceBar" },
		{ name = "C1", look = "Club", post = "CoatCheck" },
		{ name = "S3", look = "Front", post = "Station" },
		{ name = "L2", look = "Front", post = "ServiceLift" },
		{ name = "G2", look = "Front", post = "GlassBar" },
		{ name = "B2", look = "Club", post = "ServiceBar" },
		{ name = "Nobody", look = "None", post = "Station" },
	}
	local sizes = { Front = 4, Chef = 1, Club = 2, None = 0 }
	local out = HouseRules.staffLooks(roster, function(key)
		return sizes[key]
	end, function(e)
		return { post = e.post, floor = FLOORS[e.post] }
	end)
	eq(out[1], 1, "S1: the first look")
	eq(out[2], 2, "S2: the second")
	eq(out[3], 3, "L1: the third")
	eq(out[4], 4, "G1: the fourth")
	eq(out[5], 1, "the cook: its own uniform's first")
	eq(out[6], 1, "B1: the club's first")
	eq(out[7], 2, "C1: the club's second")
	eq(out[8], 3, "S3 at the station: a lower-floor look (L1's), not S1's or S2's")
	eq(out[9], 1, "L2 at the service lift: a main-floor look (S1's)")
	eq(out[10], 2, "G2 at the glass bar: the other main-floor look (S2's)")
	eq(out[11], 2, "B2 at the service bar: C1's look, from another post, not B1's beside it")
	eq(out[12], nil, "a uniform with no looks: none")
end)

test("pickOther: never the current one while another has weight", function()
	eq(HouseRules.pickOther({ A = 1, B = 1, C = 1 }, "A", fixed(0)), "B", "B and C left: lowest draw")
	eq(HouseRules.pickOther({ A = 1, B = 1, C = 1 }, "A", fixed(0.999)), "C")
	eq(HouseRules.pickOther({ A = 1 }, "A", fixed(0)), "A", "nothing else: the same again")
	eq(HouseRules.pickOther({ A = 1, B = 0 }, "A", fixed(0)), "A", "zero weight is nothing else")
	eq(HouseRules.pickOther({ A = 1, B = 1 }, nil, fixed(0)) ~= nil, true, "the first pick, with no current one")
end)

test("warm: to the stay by the machine's events, part-way through it", function()
	-- HWA (host, order): the stay drawn at 0.5 of 300-600 is 450; what's left at 0.5 of 10-450 is 230
	local p = Machine.new(1, 2, { "Hwa" }, 0, CFG)
	HouseRules.warm(p, 100, CFG, fixed(0.5))
	eq(p.state, "Stay")
	near(p.deadline, 100 + 230, "230 s left")
	-- the lowest draw: a 300 s stay, StartMin left
	p = Machine.new(2, 4, { "Hwa", "Eclipse" }, 0, CFG)
	HouseRules.warm(p, 0, CFG, fixed(0))
	near(p.deadline, 10, "StartMin left")
	eq(Machine.venue(p), "Hwa", "still the first leg")
	-- the club (no host, no order): stay 270 at 0.5 of 180-360; left 10 + 0.5 * 260 = 140
	p = Machine.new(3, 3, { "Eclipse" }, 0, CFG)
	HouseRules.warm(p, 50, CFG, fixed(0.5))
	eq(p.state, "Stay")
	near(p.deadline, 50 + 140, "club stay")
	-- a stay shorter than StartMin keeps all of it
	local short = table.clone(CFG)
	short.StartMin = 1000
	p = Machine.new(4, 1, { "Eclipse" }, 0, short)
	HouseRules.warm(p, 0, short, fixed(0))
	near(p.deadline, 180, "the whole 180 s stay")
end)

test("greetSpot: the party stops in the hall between the core door and the host, clear of the core and the desk", function()
	local host = HouseRules.post(PLAN.HOST_DESK, "S", 0.9).at -- (79, 112.6)
	local centre, dir = HouseRules.greetSpot(PLAN, host, 5)
	same({ centre }, "(73.5,111)", "midway between the door's middle 68 and the host's 79, 5 south of the core at 116")
	same({ dir }, "(0,-1)", "rows step south")
	-- the core wall south face y 116 (with the door passage between its jambs), the desk { 76, 113.5, 82, 116 }
	for n = 1, 6 do
		for k, p in HouseRules.spread(centre, dir, n, 3, 3) do
			eq(p[2] < PLAN.CORE[2] - BODY, true, "guest " .. k .. " of " .. n .. " south of the core")
			eq(touches(p, PLAN.HOST_DESK), false, "guest " .. k .. " of " .. n .. " clear of the desk")
			eq(math.sqrt((p[1] - host[1]) ^ 2 + (p[2] - host[2]) ^ 2) >= 2 * BODY, true, "clear of the host")
		end
	end
	same(HouseRules.spread(centre, dir, 6, 3, 3), "(70.5,111) (73.5,111) (76.5,111) (70.5,108) (73.5,108) (76.5,108)")
end)

test("ahead: a Plan post's yaw to the point it faces (counter-clockwise from north)", function()
	local function near(a, b, what)
		eq(math.abs(a - b) < 1e-9, true, what)
	end
	local cases = { { Plan.FACE_N, 0, 1 }, { Plan.FACE_W, -1, 0 }, { Plan.FACE_S, 0, -1 }, { Plan.FACE_E, 1, 0 } }
	for _, c in cases do
		local p = HouseRules.ahead({ 10, 20, c[1] })
		near(p[1], 10 + c[2], "yaw " .. c[1] .. ": x")
		near(p[2], 20 + c[3], "yaw " .. c[1] .. ": y")
	end
	local post = HouseRules.ahead(Plan.CART_BAR_POST)
	truthy(post[1] < Plan.CART_BAR_POST[1], "the cart's bartender faces west, over the counter")
end)

test("rejoin: a star back from a walk away or the club: its party's newer want, else its seat, its club stay or stand",
	function()
	eq(HouseRules.rejoin(false, true, false), "Party", "its party moved on meanwhile: that walk")
	eq(HouseRules.rejoin(false, false, true), "Party", "even in the club")
	eq(HouseRules.rejoin(true, true, false), "Seat", "back to its seat")
	eq(HouseRules.rejoin(true, false, true), "Club", "back to dancing in the club")
	eq(HouseRules.rejoin(true, true, true), "Seat", "a seat first")
	eq(HouseRules.rejoin(true, false, false), "Stand", "else it stands")
end)

test("regroupSpot: a club party gathers in the vestibule, clear of the podium and the coat check", function()
	local centre, dir = HouseRules.regroupSpot(PLAN, 3)
	same({ centre }, "(149,170)", "3 east of the bar-lounge wall's club face (146), on the door's middle")
	same({ dir }, "(1,0)", "rows step east, into the vestibule")
	-- the largest party that regroups: the whole idol group's visit (Kit.Celeb.Groups.UNBROKEN), its five members, two
	-- managers, a stylist and four bodyguards. The guards follow their leader (Visit.withGuards), the points are laid
	-- out for every member all the same, so each must stand in the vestibule
	local LARGEST_VISIT = 5 + 2 + 1 + 4
	for n = 1, LARGEST_VISIT do
		for k, p in HouseRules.spread(centre, dir, n, 3, 3) do
			eq(inside(p, PLAN.VESTIBULE), true, "guest " .. k .. " of " .. n .. " in the vestibule")
			eq(touches(p, PLAN.SECURITY_PODIUM), false, "guest " .. k .. " of " .. n .. " clear of the podium")
			eq(touches(p, PLAN.COAT_CHECK), false, "guest " .. k .. " of " .. n .. " clear of the coat check")
		end
	end
end)

-- a lift hall as HouseRules.liftHall gives it, typed: the lobby (no cladding), the six doors (Lifts.doors), the
-- core door's span as its middle walking line, the west bank's call panel only (y 127.75 to 128.75) and one piece
local function hall(pieces)
	return {
		rect = PLAN.LOBBY,
		doors = Lifts.doors(PLAN),
		at = Lifts.at,
		lane = PLAN.CORE_DOOR,
		pieces = pieces or {},
		panels = { { axis = "x", face = 58, inward = 1, a0 = 127.75, a1 = 128.75 } },
	}
end
-- Kit.Npc.Waiting's values (Back: Kit.Lifts.FrontStep), typed
local WAITING = { Back = 3.5, Body = 1, Clear = 2 }

test("lobbySpots: each door flanked: two spots 3.5 off its wall on its jamb lines, facing its opening's middle", function()
	local byDoor = HouseRules.lobbySpots(hall(), WAITING)
	-- the west doors' openings 120.5..125.5, 131..136, 141.5..146.5 (Lifts.doors), the row at x 61.5 (58 + 3.5, out of
	-- the core door's span 62..74); the call panel (127.75..128.75) is clear of every body (125.5 + 1, 131 - 1); the
	-- end walls 2.5 and 3.5 from the outer jambs, past Clear; a tie on the middle: the lower first
	same(byDoor[1].spots, "(61.5,120.5) (61.5,125.5)", "door 1 (mid 123)")
	same(byDoor[2].spots, "(61.5,131) (61.5,136)", "door 2 (mid 133.5)")
	same(byDoor[3].spots, "(61.5,141.5) (61.5,146.5)", "door 3 (mid 144)")
	same({ byDoor[1].toward, byDoor[3].spots[1].toward }, "(58,123) (58,144)", "each faces its opening's middle")
	same(byDoor[4].spots, "(74.5,120.5) (74.5,125.5)", "door 4: the east wall at 78 - 3.5")
	same(byDoor[6].spots, "(74.5,141.5) (74.5,146.5)", "door 6")
end)

test("lobbySpots: a jamb's body in front of a sign moves just clear toward the middle; never past it", function()
	-- the directory board between doors 2 and 3 (136.45..141.05): door 2's north jamb 136 moves to 136.45 - 1, door
	-- 3's south jamb 141.5 to 141.05 + 1; each now nearer its door's middle, so first; the lanes 4.45 - 2 = 2.45
	local signed = hall()
	table.insert(signed.panels, { axis = "x", face = 58, inward = 1, a0 = 136.45, a1 = 141.05 })
	local byDoor = HouseRules.lobbySpots(signed, WAITING)
	same(byDoor[2].spots, "(61.5,135.45) (61.5,131)", "door 2")
	same(byDoor[3].spots, "(61.5,142.05) (61.5,146.5)", "door 3")
	same(byDoor[1].spots, "(61.5,120.5) (61.5,125.5)", "door 1 as it was")
	-- a sign across door 1's whole flank (120 to 127): each jamb would pass the middle (128 and 119): none
	local wide = hall()
	wide.panels = { { axis = "x", face = 58, inward = 1, a0 = 120, a1 = 127 } }
	eq(#HouseRules.lobbySpots(wide, WAITING)[1].spots, 0, "no spot past the middle")
end)

test("lobbySpots: a bench on a pier moves its wall's row out; a piece within Clear takes a spot, its door keeping the other", function()
	-- the bench against the west wall (58..59.6, 136.5..141, between the doors): the west row stands its depth plus
	-- Clear off the wall (3.6), where door 2's (61.6,136) is sqrt(2^2 + 0.5^2) = 2.06 from it, past Clear; the east
	-- row stays at 3.5
	local byDoor = HouseRules.lobbySpots(hall({ { 58, 136.5, 59.6, 141 } }), WAITING)
	same(byDoor[2].spots, "(61.6,131) (61.6,136)", "door 2 at 61.6, both kept")
	same(byDoor[5].spots, "(74.5,131) (74.5,136)", "the east wall as it was")
	-- a piece standing in the hall by door 1's south jamb (62..63, 119..121): (61.5,120.5) is 0.5 from it
	same(HouseRules.lobbySpots(hall({ { 62, 119, 63, 121 } }), WAITING)[1].spots, "(61.5,125.5)", "door 1 keeps its north jamb")
	-- a lane across both rows (61 to 75): no spots at all
	local open = hall()
	open.lane = { 61, 75 }
	local count = 0
	for _, d in HouseRules.lobbySpots(open, WAITING) do
		count += #d.spots
	end
	eq(count, 0, "every row in the walking line")
end)

-- a pick list as text, door:k
local function showPicks(list): string
	local out = {}
	for _, o in list do
		table.insert(out, o.door .. ":" .. o.k)
	end
	return table.concat(out, " ")
end

test("waitSpots: round the assigned car's door, else the nearest door with room, then the nearest others; never shared", function()
	local byDoor = HouseRules.lobbySpots(hall(), WAITING)
	local taken = {}
	local function free(door, k)
		return not taken[door .. ":" .. k]
	end
	-- car 3's door: its two, then by distance from its middle (58, 144): door 2's 136 (8.7), door 2's 131 (13.5),
	-- door 6's 141.5 and 146.5 (16.7 each; the lower k first)
	eq(showPicks(HouseRules.waitSpots(byDoor, 3, 5, nil, free)), "3:1 3:2 2:2 2:1 6:1", "five round door 3")
	-- no car: the nearest door with room for all from the core door (68, 118): door 1 and door 4 tie on distance; the
	-- lower index first
	eq(showPicks(HouseRules.waitSpots(byDoor, nil, 2, { 68, 118 }, free)), "1:1 1:2", "two: door 1")
	-- with one of door 1's taken, door 4 has the room
	taken["1:1"] = true
	eq(showPicks(HouseRules.waitSpots(byDoor, nil, 2, { 68, 118 }, free)), "4:1 4:2", "two: door 4, the one with room")
	taken["1:1"] = nil
	-- from the north end: door 3
	eq(showPicks(HouseRules.waitSpots(byDoor, nil, 2, { 61, 149 }, free)), "3:1 3:2", "two from the north: door 3")
	-- taken spots are skipped
	taken["3:1"] = true
	eq(showPicks(HouseRules.waitSpots(byDoor, 3, 2, nil, free)), "3:2 2:2", "door 3 with its first taken")
end)

test("lobbySpots and waitSpots: one row per door; no spot shared; overflow returns fewer", function()
	-- the lift hall's six doors, two spots each: twelve spots, and nothing past them (no second row)
	local byDoor = HouseRules.lobbySpots(hall(), WAITING)
	local total = 0
	for _, d in byDoor do
		total += #d.spots
	end
	eq(total, 12, "two spots per door")
	-- a party of 20 in an empty hall: every spot once, then no more
	local taken = {}
	local function free(door, k)
		return not taken[door .. ":" .. k]
	end
	local picks = HouseRules.waitSpots(byDoor, 3, 20, nil, free)
	eq(#picks, total, "20 guests: as many picks as spots")
	local seen = {}
	for _, o in picks do
		local id = o.door .. ":" .. o.k
		eq(seen[id], nil, "spot " .. id .. " picked once")
		seen[id] = true
		taken[id] = true
	end
	-- the next party finds the hall full: none for it
	eq(#HouseRules.waitSpots(byDoor, nil, 3, { 68, 118 }, free), 0, "a full hall: no picks")
	-- one spot freed: that one alone, though three want one
	taken["2:1"] = nil
	eq(showPicks(HouseRules.waitSpots(byDoor, 3, 3, nil, free)), "2:1", "one free: it alone")
end)

test("Lifts.front: every spot of every door inside the lobby, for parties of 1 to 6", function()
	-- FrontStep 3.5: the value Kit derives (Kit.Lifts.FrontStep = Kit.ClubLife.AgentRadius + Kit.Lifts.SpotGap / 2)
	local cfg = { Step = 2, SpotGap = 3, SpotRow = 3, FrontStep = 3.5 }
	for _, d in Lifts.doors(PLAN) do
		for n = 1, 6 do
			for k, p in Lifts.front(d, n, cfg) do
				eq(inside(p, PLAN.LOBBY), true, "door " .. d.index .. ", spot " .. k .. " of " .. n)
			end
		end
	end
end)

test("covered: the areas some roster entry serves; posted staff serve none", function()
	local roster = {
		{ name = "A", role = "Server", zones = { "DiningSouth", "Portal.Terrace" } },
		{ name = "B", role = "Server", zones = { "DiningSouth", "Lower.Umbra" } },
		{ name = "Cook", role = "Cook", work = "Cook" },
	}
	local c = HouseRules.covered(roster)
	eq(c.DiningSouth and c["Portal.Terrace"] and c["Lower.Umbra"], true, "every server's areas")
	eq(c["Lower.Eclipse"], nil, "nobody serves the club")
	eq(next(HouseRules.covered({ { name = "Cook", work = "Cook" } })), nil, "no servers: nothing covered")
end)

test("covered: a post left empty (no body built) covers none, unless another covers the same area", function()
	local a = { name = "A", role = "Server", zones = { "DiningSouth", "Portal.Terrace" } }
	local b = { name = "B", role = "Server", zones = { "DiningSouth" } }
	local c = HouseRules.covered({ a, b }, { [a] = true })
	eq(c.DiningSouth, true, "B still covers DiningSouth")
	eq(c["Portal.Terrace"], nil, "only A covered the terrace, and A has no body")
	eq(next(HouseRules.covered({ a, b }, { [a] = true, [b] = true })), nil, "every server empty: nothing covered")
	eq(HouseRules.covered({ a }, {})["Portal.Terrace"], true, "an empty set removes nobody")
end)

test("interleave: by turns, the longer list's rest after", function()
	eq(table.concat(HouseRules.interleave({ "b1", "b2", "b3" }, { "s1" }), ","), "b1,s1,b2,b3", "behind first")
	eq(table.concat(HouseRules.interleave({}, { "s1", "s2" }), ","), "s1,s2", "no points behind: the approaches")
	eq(#HouseRules.interleave({}, {}), 0)
end)

-- ---------------------------------------------------------------- Service and Staff
test("Service.take: skip passes over jobs; without it the oldest is taken as before", function()
	local q = Service.new()
	local old = Service.post(q, "Order", 1, "Dining", 0)
	local new = Service.post(q, "Bill", 2, "Dining", 5)
	local taken = Service.take(q, "s", { Dining = true }, 10, function(job)
		return job == old
	end)
	eq(taken, new, "the skipped oldest is passed over")
	eq(old.staff, nil, "the skipped job stays open")
	eq(Service.take(q, "t", { Dining = true }, 10), old, "no skip: the oldest open job")
end)

test("Staff: a server leaves a job it could not reach to others for JobCooldown, then takes it again", function()
	local cfg = { ActTime = { Order = 6, Carry = 3, Bill = 4, Visit = 5, Lift = 4 }, JobCooldown = 30,
		JobRoles = { Order = { Server = true }, Bill = { Server = true }, Visit = { Server = true },
			Carry = { Server = true } } }
	local q = Service.new()
	local a = Staff.newServer("a", { Dining = true }, 0)
	local b = Staff.newServer("b", { Dining = true }, 0)
	local far = Service.post(q, "Order", 1, "Dining", 0)
	Staff.update(a, q, 1, cfg)
	eq(a.job, far, "a takes the oldest")
	Staff.handle(a, "Failed", 5, q, cfg)
	Staff.handle(a, "Arrived", 8, q, cfg) -- back at its post
	eq(a.state, "AtPost")
	local near = Service.post(q, "Bill", 2, "Dining", 9)
	Staff.update(a, q, 10, cfg)
	eq(a.job, near, "a passes over the job it could not reach and takes the newer one")
	Staff.update(b, q, 10, cfg)
	eq(b.job, far, "another server takes the passed-over job")
	-- a fresh server with the cooldown ending: a takes the job again once 30 s have passed since its failure at 5
	local q2 = Service.new()
	local c = Staff.newServer("c", { Dining = true }, 0)
	local j = Service.post(q2, "Order", 3, "Dining", 0)
	Staff.update(c, q2, 0, cfg)
	Staff.handle(c, "Failed", 5, q2, cfg)
	Staff.handle(c, "Arrived", 6, q2, cfg)
	Staff.update(c, q2, 34.9, cfg)
	eq(c.job, nil, "still cooling down at 34.9")
	Staff.update(c, q2, 35, cfg)
	eq(c.job, j, "taken again at 35")
	-- no JobCooldown in cfg: the old behaviour, the same server may retake it at once
	local q3 = Service.new()
	local d = Staff.newServer("d", { Dining = true }, 0)
	local k = Service.post(q3, "Order", 4, "Dining", 0)
	local plain = { ActTime = cfg.ActTime, JobRoles = cfg.JobRoles }
	Staff.update(d, q3, 0, plain)
	Staff.handle(d, "Failed", 1, q3, plain)
	Staff.handle(d, "Arrived", 2, q3, plain)
	Staff.update(d, q3, 2, plain)
	eq(d.job, k, "without a cooldown the server retakes it")
end)

test("Staff: every failed walk on a job counts on it; at JobGiveUp its next taker must reach it", function()
	local roles = { Order = { Server = true }, Carry = { Server = true } }
	local cfg = { ActTime = { Order = 6, Carry = 3 }, JobGiveUp = 3, JobRoles = roles }
	local q = Service.new()
	local far = Service.post(q, "Order", 1, "Dining", 0)
	eq(far.fails, 0, "a new job has no failures")
	eq(Staff.mustReach(far, cfg), false, "a new job is walked as usual")
	-- three servers fail it in turn: each failure counts, whoever walked
	for i, name in { "a", "b", "c" } do
		local s = Staff.newServer(name, { Dining = true }, 0)
		Staff.update(s, q, i, cfg)
		eq(s.job, far, name .. " takes it")
		Staff.handle(s, "Failed", i + 0.5, q, cfg)
		eq(far.staff, nil, "given back after " .. name .. "'s failure")
		eq(far.fails, i, "failures after " .. name)
		eq(Staff.mustReach(far, cfg), i >= 3, "must reach after " .. i .. " failures")
	end
	-- the fourth taker is told to reach it (its walk is set onto the table when it gives up) and finishes it
	local d = Staff.newServer("d", { Dining = true }, 0)
	Staff.update(d, q, 5, cfg)
	eq(d.job, far, "d takes it")
	eq(Staff.mustReach(d.job, cfg), true, "d's walk to it is the reset walk")
	Staff.handle(d, "Arrived", 6, q, cfg)
	Staff.update(d, q, 6 + cfg.ActTime.Order, cfg)
	eq(far.done, true, "the job is finished, not dropped")
	-- without JobGiveUp in cfg nothing must be reached
	eq(Staff.mustReach(far, { ActTime = cfg.ActTime, JobRoles = roles }), false, "no JobGiveUp: never")
end)

test("Staff: of two trays, the one whose table failed counts the failure; the other does not", function()
	local cfg = { ActTime = { Carry = 3 }, JobGiveUp = 3, JobRoles = { Carry = { Server = true } } }
	local q = Service.new()
	local s = Staff.new("s", "Server", { Dining = true }, 0, nil, 2)
	local a = Service.post(q, "Carry", "t1", "Dining", 0, { ticket = 1 })
	local b = Service.post(q, "Carry", "t2", "Dining", 0, { ticket = 2 })
	Staff.update(s, q, 1, cfg)
	Staff.handle(s, "Arrived", 2, q, cfg)
	eq(s.job, a)
	Staff.handle(s, "Failed", 5, q, cfg)
	eq(a.fails, 1, "the unreachable tray's failure")
	eq(b.fails, 0, "the other tray is still on its way")
	eq(s.job, b)
end)

-- ---------------------------------------------------------------- ClubSpots
test("ClubSpots.grid: column by column from the west, each from the south, inside the oval", function()
	-- a 12 x 8 rect, inset 1, spacing 2: semi-axes 5 and 3; columns dx -4..4, rows dy -2..2; the corners
	-- (+-4, +-2) fall outside (0.64 + 0.444 > 1)
	same(ClubSpots.grid({ 0, 0, 12, 8 }, 1, 2),
		"(2,4) (4,2) (4,4) (4,6) (6,2) (6,4) (6,6) (8,2) (8,4) (8,6) (10,4)")
end)

-- Kit.ClubLife's pit spot values, typed: SpotInset is the path agent's radius (2) plus a navmesh voxel (4)
local PIT_CFG = { SpotInset = 6, SpotSpacing = 4 }

test("ClubSpots: ECLIPSE's pit and its 57 spots, as ClubLife lays them out", function()
	local pit = ClubSpots.pit(PLAN)
	eq(pit.x, 195, "DANCE's middle x")
	eq(pit.y, 170, "DANCE's middle y")
	eq(pit.z, -2, "PIT_DEPTH under the lower floor")
	same({ pit.floor }, "(179,137)", "the floor's corner inside the step")
	eq(pit.floor[3], 211)
	eq(pit.floor[4], 203)
	-- semi-axes 10 and 27 at spacing 4: columns i -2..2 hold 9, 13, 13, 13, 9 spots (the outer columns at dx 8 reach
	-- dy 16: 0.64 + 256 / 729 <= 1; the inner ones dy 24)
	local spots = ClubSpots.spots(PLAN, function(x, y, z)
		return { x, y, z }
	end, PIT_CFG)
	eq(#spots, 57, "the pit's spots")
	same({ spots[1] }, "(187,154)", "the first: the west column's southmost")
	eq(spots[1][3], -2, "on the pit floor")
	same({ spots[10] }, "(191,146)", "the second column starts two rows south")
	same({ spots[57] }, "(203,186)", "the last: the east column's northmost")
	eq(ClubSpots.key("eclipse", 12), "eclipse:Pit:12", "the venue-prefixed pit key")
end)

-- the walks' timing values (Kit.Npc's, typed here as the tests' own)
local WALK = { BlockedTime = 2.5, StuckTime = 8, SpotReach = 1.5, WalkBackReach = 9.5, SettleTime = 1.5, DriftTimeout = 6 }

test("retryWait: a walk with no path tries again BlockedTime later, doubled each try, and gives up at StuckTime", function()
	-- a walker that never finds a path, its tries taking no time: tries at 0, 2.5, 7.5 (2.5 + 5) and 8 (5 capped to
	-- the 0.5 left), then it gives up
	local at, tries, starts = 0, 0, {}
	while true do
		table.insert(starts, at)
		tries += 1
		local wait = HouseRules.retryWait(tries, at, WALK)
		if not wait then
			break
		end
		at += wait
	end
	eq(table.concat(starts, " "), "0 2.5 7.5 8", "the tries' starts")
	eq(at, WALK.StuckTime, "given up at StuckTime, when its caller sets it onto its place once")
	near(HouseRules.retryWait(1, 0, WALK), 2.5, "the first gap is BlockedTime")
	near(HouseRules.retryWait(2, 2.5, WALK), 5, "the second doubles it")
	near(HouseRules.retryWait(3, 7.5, WALK), 0.5, "capped to what is left of StuckTime")
	eq(HouseRules.retryWait(1, 8, WALK), nil, "nothing left: no more tries")
	eq(HouseRules.retryWait(99, 100, WALK), nil, "long past StuckTime: no more tries")
	-- the cap holds for any timing: a try that takes a whole BlockedTime itself still ends by StuckTime
	at, tries = 0, 0
	repeat
		at += WALK.BlockedTime
		tries += 1
		local wait = HouseRules.retryWait(tries, at, WALK)
		at += wait or 0
	until not wait
	truthy(tries <= 3, "slow tries: at most three, got " .. tries)
end)

test("walkBack: a dancer off its spot walks back at most once every BlockedTime; lost when it gives up again soon", function()
	local never = math.huge
	eq(HouseRules.walkBack(1, nil, never, WALK), false, "within SpotReach: not due")
	eq(HouseRules.walkBack(4, 3, never, WALK), false, "drifting under SettleTime + DriftTimeout: shuffle, not due")
	eq(HouseRules.walkBack(4, 7.6, never, WALK), true, "drifted past SettleTime + DriftTimeout")
	eq(HouseRules.walkBack(10, nil, never, WALK), true, "pushed past WalkBackReach")
	eq(HouseRules.walkBack(10, nil, 2, WALK), false, "walked back under BlockedTime ago: waits")
	eq(HouseRules.walkBack(10, nil, 2.5, WALK), true, "BlockedTime since the last walk back")
	eq(HouseRules.walkBack(10, nil, 3, WALK), true, "due again 3 s after a set onto the spot: walks back (a push)")
	eq(HouseRules.lostOnReset(3, WALK), true, "gave up again 3 s after a reset: lost")
	eq(HouseRules.lostOnReset(8, WALK), false, "StuckTime after a reset: a fresh reset")
	eq(HouseRules.lostOnReset(never, WALK), false, "never reset: a first reset")
	-- the dance's loop, every Tick, as Life runs it, a body something else keeps far off its spot and every walk back
	-- finding no path at once: one reset onto the spot (one warning), then lost on the next walk back, BlockedTime on;
	-- never a warning a tick
	local tick, now, backAt, setAt, warnings, lostAt = 0.2, 0, -never, -never, 0, nil
	for _ = 1, 600 do
		if HouseRules.walkBack(2000, nil, now - backAt, WALK) then
			backAt = now
			if HouseRules.lostOnReset(backAt - setAt, WALK) then
				lostAt = now
				break
			end
			setAt, warnings = now, warnings + 1
		end
		now += tick
	end
	eq(warnings, 1, "one reset onto the spot warned")
	truthy(lostAt ~= nil, "then lost, the loop over")
	truthy(lostAt >= WALK.BlockedTime and lostAt < WALK.BlockedTime + tick, "lost at the next walk back, at " .. tostring(lostAt))
	-- a player's push walked back each time (it arrives): never lost, a walk back at most once every BlockedTime
	now, backAt = 0, -never
	local backs = 0
	for _ = 1, 100 do
		if HouseRules.walkBack(2000, nil, now - backAt, WALK) then
			backAt, backs = now, backs + 1
		end
		now += tick
	end
	truthy(backs <= math.ceil(now / WALK.BlockedTime), "walk backs " .. backs .. " in " .. now .. " s")
end)

test("floorNear: a floor within the band, else nil (a body fallen out of the house leads nobody to G)", function()
	local floors = { G = { z = -2000 }, ["150"] = { z = 0 }, ["151"] = { z = 22 } }
	local band = 22
	eq(HouseRules.floorNear(3, floors, band), "150", "standing on the lower floor")
	eq(HouseRules.floorNear(25, floors, band), "151", "standing on the main floor")
	eq(HouseRules.floorNear(-1997, floors, band), "G", "in the street lobby")
	eq(HouseRules.floorNear(-1e6, floors, band), nil, "the void: no floor (floorAt alone says G)")
	eq(HouseRules.floorAt(-1e6, floors), "G", "floorAt's nearest, for contrast")
	eq(HouseRules.floorNear(-1000, floors, band), nil, "halfway down a shaft: no floor")
end)

test("unblock: a guest holding the lift's doors: to its cab spot if aboard, else its lobby point", function()
	eq(HouseRules.unblock(false, true), nil, "aboard, clear of the door line: left alone")
	eq(HouseRules.unblock(false, false), nil, "a straggler clear of the door line: left to walk back")
	eq(HouseRules.unblock(true, true), "Cab", "aboard and holding the doors: onto its spot in the car")
	eq(HouseRules.unblock(true, false), "Lobby", "a straggler holding the doors: onto its lobby point")
end)

test("ClubSpots: the VIP floor's 8 spots, the dance inlay's tile centres in Plan's order, on the ledge", function()
	local spots = ClubSpots.vipSpots(PLAN, function(x, y, z)
		return { x, y, z }
	end)
	eq(#spots, 8, "the VIP floor's spots")
	same(spots, "(180,107) (184,107) (188,107) (192,107) (180,111) (184,111) (188,111) (192,111)", "Plan's order")
	for i, p in spots do
		eq(p[3], 1, "spot " .. i .. " on the ledge, VIP_RISE up")
	end
	eq(ClubSpots.vipKey("eclipse", 7), "eclipse:Vip:7", "the venue-prefixed VIP key")
end)

test("ClubSpots.nearBooth: the share of the pit's spots nearest the club console's centre, ties to the lower index", function()
	local b = ClubSpots.booth(PLAN)
	same({ b }, "(225,170)", "DJ_CLUB's centre")
	local cfg = PIT_CFG
	local function list(set)
		local out = {}
		for i in set do
			table.insert(out, i)
		end
		table.sort(out)
		return table.concat(out, ",")
	end
	-- ceil(57 * 0.1) = 6: the east column (x 203, spots 49 to 57) from its middle (203,170) at 22 (spot 53), then
	-- y 166 and 174 at 22.4 (52, 54), 162 and 178 at 23.4 (51, 55), then 158 or 182 at 25.1, before the next column's
	-- (199,170) at 26: the lower, 50
	eq(list(ClubSpots.nearBooth(PLAN, cfg, 0.1)), "50,51,52,53,54,55", "a tenth")
	eq(list(ClubSpots.nearBooth(PLAN, cfg, 0)), "53", "one at least: the east column's middle, (203,170)")
	local all = 0
	for _ in ClubSpots.nearBooth(PLAN, cfg, 1) do
		all += 1
	end
	eq(all, 57, "the whole share: every spot")
end)

-- ---------------------------------------------------------------- Clubbers
test("Clubbers.isClubber: an even spread whose first n slots hold round(n * share)", function()
	local picked = {}
	for k = 1, 16 do
		if Clubbers.isClubber(k, 1 / 3) then
			table.insert(picked, k)
		end
	end
	eq(table.concat(picked, ","), "2,5,8,11,14", "a third of ClubLife's 16 slots")
	eq(Clubbers.count(16, 1 / 3), 5)
	for _, share in { 1 / 3, 1 / 8, 0.1, 0, 1 } do
		local n = 0
		for k = 1, 100 do
			if Clubbers.isClubber(k, share) then
				n += 1
			end
			eq(n, math.round(k * share), "the first " .. k .. " at " .. share)
		end
	end
end)

test("Clubbers.clubLeg, prefer and umbraClubber", function()
	local venues = { Hwa = {}, Umbra = {}, Eclipse = { club = true } }
	eq(Clubbers.clubLeg({ "Hwa", "Umbra", "Eclipse" }, venues), 3)
	eq(Clubbers.clubLeg({ "Eclipse" }, venues), 1)
	eq(Clubbers.clubLeg({ "Hwa", "Umbra" }, venues), nil)
	eq(table.concat(Clubbers.prefer({ 5, 2, 9, 4 }, { [9] = true, [4] = true, [1] = true }), ","), "9,4", "near ones")
	local free = { 5, 2 }
	eq(Clubbers.prefer(free, { [9] = true }), free, "none near: free itself")
	local umbra = { venue = "Umbra", chance = 0.1 }
	truthy(Clubbers.umbraClubber({ "Umbra" }, 0.05, umbra), "UMBRA alone, under the chance")
	truthy(Clubbers.umbraClubber({ "Umbra", "Eclipse" }, 0.05, umbra), "UMBRA first, then the club")
	truthy(not Clubbers.umbraClubber({ "Umbra" }, 0.1, umbra), "at the chance: not")
	truthy(not Clubbers.umbraClubber({ "Hwa", "Eclipse" }, 0, umbra), "no UMBRA leg")
	-- clubbers skip dinner: a party that dines at HWA first never wears a clubber look, whatever the roll
	for _, roll in { 0, 0.05, 0.5 } do
		truthy(not Clubbers.umbraClubber({ "Hwa", "Umbra" }, roll, umbra), `HWA then UMBRA, roll {roll}: not`)
		truthy(not Clubbers.umbraClubber({ "Hwa", "Umbra", "Eclipse" }, roll, umbra),
			`HWA, UMBRA, ECLIPSE, roll {roll}: not`)
	end
end)

test("Clubbers.partition: the dancers' k looks by gender share, the guests the rest, none in both", function()
	-- 10 women then 5 men, as ClubberLookData's
	local looks = {}
	for i = 1, 15 do
		table.insert(looks, { name = "L" .. i, gender = if i <= 10 then "F" else "M" })
	end
	local dancers, guests = Clubbers.partition(looks, 5)
	-- 5 of 15: women 10 * 5 / 15 = 3.33, men 1.67; the larger remainder (men) takes the fifth
	local names = {}
	for _, l in dancers do
		table.insert(names, l.name)
	end
	eq(table.concat(names, ","), "L1,L2,L3,L11,L12", "the dancers: the first 3 women and the first 2 men")
	names = {}
	for _, l in guests do
		table.insert(names, l.name)
	end
	eq(table.concat(names, ","), "L4,L5,L6,L7,L8,L9,L10,L13,L14,L15", "the guests: the rest in the pool's order")
	local none, all = Clubbers.partition(looks, 0)
	eq(#none, 0, "k 0: no dancers")
	eq(#all, 15, "k 0: every look the guests'")
end)

-- the sky's day as Kit.Atmosphere lays it out (the tests' own seconds): Blue at 150, Dawn at 570, 1200 a cycle
local ATMOSPHERE = {
	Segments = {
		{ from = "Golden", to = "Sunset", seconds = 90 },
		{ from = "Sunset", to = "Blue", seconds = 60 },
		{ from = "Blue", to = "Night", seconds = 150 },
		{ from = "Night", to = "NightEnd", seconds = 120 },
		{ from = "NightEnd", to = "Dawn", seconds = 150 },
		{ from = "Dawn", to = "Sunrise", seconds = 90 },
		{ from = "Sunrise", to = "Noon", seconds = 240 },
		{ from = "Noon", to = "Golden", seconds = 300 },
	},
	Night = { from = "Blue", to = "Dawn" },
}

test("Clubbers.untilDawn: NightCount's night, the seconds to its dawn while dark, nil by day", function()
	local period, dusk, dawn = NightCount.cycle(ATMOSPHERE)
	eq(period, 1200)
	eq(dusk, 150)
	eq(dawn, 570)
	local function left(at)
		return Clubbers.untilDawn(at, period, NightCount.dark(at, period, dusk, dawn), dawn)
	end
	eq(left(200), 370, "Blue (150) to Dawn (570)")
	eq(left(150), 420, "from dusk")
	eq(left(569), 1, "a second before dawn")
	eq(left(570), nil, "dawn: day")
	eq(left(100), nil, "before dusk")
	-- a night round the cycle's end (dusk 900, dawn 90)
	eq(Clubbers.untilDawn(1100, period, NightCount.dark(1100, period, 900, 90), 90), 190)
	eq(Clubbers.untilDawn(50, period, NightCount.dark(50, period, 900, 90), 90), 40)
	eq(Clubbers.untilDawn(100, period, NightCount.dark(100, period, 900, 90), 90), nil)
end)

test("Clubbers.nightLeft: through NightCount from SkySync's attributes; never night without the sky or NightCount",
	function()
	eq(Clubbers.nightLeft(NightCount, { CycleStart = 1000 }, 1000 + 2 * 1200 + 200, ATMOSPHERE), 370,
		"two days and 200 s on")
	eq(Clubbers.nightLeft(NightCount, { CycleStart = 1000, HoldAt = 300 }, 5000, ATMOSPHERE), 270, "held at 300")
	eq(Clubbers.nightLeft(NightCount, { CycleStart = 1000, HoldAt = 900 }, 1200, ATMOSPHERE), nil, "held by day")
	eq(Clubbers.nightLeft(NightCount, {}, 5000, ATMOSPHERE), nil, "no sky running")
	eq(Clubbers.nightLeft(nil, { CycleStart = 1000 }, 1200, ATMOSPHERE), nil, "no NightCount")
end)

test("Clubbers.stay: a clubber stays through the night, never less than the usual stay", function()
	eq(Clubbers.stay(200, nil), 200, "by day: the usual stay")
	eq(Clubbers.stay(200, 370), 370, "at night: till dawn")
	eq(Clubbers.stay(400, 30), 400, "near dawn: the usual stay still")
end)

test("clubRoom: a visit's dancers on the VIP tiles, stars first; its guards on the standing places; the pit last",
	function()
	local S, G, F = { star = "s", guard = false }, { guard = true }, { guard = false }
	local function joined(room)
		return if room then table.concat(room, ",") else "nil"
	end
	-- HEXA's party outside the club event: two tiles free of eight (ClubLife's VIP dancers and a lounging DJ)
	local hexa = { G, S, F, G, F }
	eq(joined(HouseRules.clubRoom(hexa, { Vip = 2, Stand = 5, Pit = 20 })), "Stand,Vip,Vip,Stand,Stand",
		"the star and a follower dance on the tiles, the guards and the other follower stand beside")
	-- in the event every tile is taken: the whole party on the standing places
	eq(joined(HouseRules.clubRoom(hexa, { Vip = 0, Stand = 5, Pit = 20 })), "Stand,Stand,Stand,Stand,Stand",
		"the ledge's standing places")
	-- UNBROKEN with HEXA's party already on the ledge: the pit for whoever has no place there
	local unbroken = { S, S, G, S, G, F, F }
	eq(joined(HouseRules.clubRoom(unbroken, { Vip = 1, Stand = 1, Pit = 20 })), "Vip,Pit,Stand,Pit,Pit,Pit,Pit",
		"a tile for the first star, a standing place for the first guard, the pit for the rest")
	-- guards left once the standing places are gone take tiles before the pit
	eq(joined(HouseRules.clubRoom({ S, G, G }, { Vip = 4, Stand = 1, Pit = 0 })), "Vip,Stand,Vip", "a guard on a tile")
	-- too few anywhere: nil and the shortfall
	local room, short = HouseRules.clubRoom(unbroken, { Vip = 0, Stand = 2, Pit = 3 })
	eq(room, nil, "no room")
	eq(short, 2, "two short")
	eq(joined(HouseRules.clubRoom({}, { Vip = 0, Stand = 0, Pit = 0 })), "", "nobody needs nothing")
end)

test("lobbyPlaces: each fan at its lobby spot's point (not the { at, face } record), the photographer at its post",
	function()
	-- the points stand for world points (Life passes Vector3s): planOf is given one of these, never a record
	local a, b, c, photo = { "A" }, { "B" }, { "C" }, { "Photo post" }
	local spots = { { at = a, face = {} }, { at = b, face = {} }, { at = c, face = {} } }
	local places = HouseRules.lobbyPlaces({ "Lobby", "Photo", "Lobby", "Lobby" }, spots, photo)
	eq(places[1], a, "the first fan")
	eq(places[2], photo, "the photographer, wherever it stands in the party")
	eq(places[3], b, "the second fan")
	eq(places[4], c, "the third fan")
	eq(#places, 4, "a place each")
	local short = HouseRules.lobbyPlaces({ "Lobby", "Photo", "Lobby" }, { spots[1] }, photo)
	eq(short[1], a, "the first fan at the one spot")
	eq(short[2], photo, "the photographer at its post")
	eq(short[3], nil, "a fan past the last spot has no place: it stands")
end)

test("lentToReclaim: only bodies lent past the limit at the injected clock are returned", function()
	local limit = 100 -- the test's own limit: the decision takes it as an argument
	local lentAt = 5000
	local over = { star = "over", lent = { at = lentAt } }
	local fresh = { star = "fresh", lent = { at = lentAt + 10 } }
	local home = { star = "home" }
	local members = { over, fresh, home }
	local justOver = lentAt + limit + 1
	local due = HouseRules.lentToReclaim(members, justOver, limit)
	eq(#due, 1, "only the body lent past the limit")
	eq(due[1], over, "the long-lent star")
	eq(#HouseRules.lentToReclaim(members, lentAt + limit, limit), 0, "none at the limit: not returned early")
	eq(#HouseRules.lentToReclaim(members, lentAt + limit - 1, limit), 0, "none under the limit")
	eq(#HouseRules.lentToReclaim({ home }, justOver + 9999, limit), 0, "a body not lent is never returned")
end)

-- ---------------------------------------------------------------- totals
test("roomAt: the private room whose rect holds the point, edges included; nil outside every room", function()
	local rooms = { { key = "N4", rect = { 94, 204, 144, 240 } }, { key = "W3", rect = { 0, 136, 36, 166 } } }
	eq(HouseRules.roomAt({ 102, 220 }, rooms), "N4", "a north room's table")
	eq(HouseRules.roomAt({ 138, 220 }, rooms), "N4", "its second table")
	eq(HouseRules.roomAt({ 20, 166 }, rooms), "W3", "on the edge")
	eq(HouseRules.roomAt({ 60, 150 }, rooms), nil, "the hall")
end)

test("lentOver: a body lent to the club is taken back only once lent longer than the limit; not lent: never", function()
	local limit = 100 -- the test's own limit: the decision takes it as an argument
	eq(HouseRules.lentOver(1000, 1000 + limit - 1, limit), false, "lent for less than the limit stays held")
	eq(HouseRules.lentOver(1000, 1000 + limit, limit), false, "at the limit exactly")
	eq(HouseRules.lentOver(1000, 1000 + limit + 1, limit), true, "past the limit it returns")
	eq(HouseRules.lentOver(nil, 5000, limit), false, "a body already back (no lend time) has no timer")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
