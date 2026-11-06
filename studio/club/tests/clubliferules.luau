-- Offline tests for the club life's rules and names (the pure modules studio/club/ClubLifeRules.luau and
-- studio/club/ClubLifeNames.luau): free dancing spots, the DJ's next loop, where a trip's body is wanted and its next
-- move, the held sides, the B2B schedule's next handover and base, the player on air and a warning said once. Run from
-- the repo root:
--     luau studio/club/tests/clubliferules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The cfg is the
-- tests' own (Kit.ClubLife's shape, not its numbers), so the expectations don't move when Kit is tuned.
local Rules = require("../ClubLifeRules")
local Names = require("../ClubLifeNames")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a, b, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function list(t: { any }): string
	local out = {}
	for _, v in t do
		table.insert(out, tostring(v))
	end
	return table.concat(out, ",")
end

local CFG = { SpotSpacing = 4, DriftReach = { 3, 6 } }
-- five spots on a line, 4 apart
local SPOTS = {
	{ x = 0, z = 0 },
	{ x = 4, z = 0 },
	{ x = 8, z = 0 },
	{ x = 12, z = 0 },
	{ x = 16, z = 0 },
}
local function allFree(_: number): boolean
	return true
end

local W, A = Names.Want, Rules.Action

test("names are frozen and each table's values are unique", function()
	eq(table.isfrozen(Names), true, "Names frozen")
	for key, sub in Names do
		eq(table.isfrozen(sub), true, key .. " frozen")
		local seen = {}
		for _, v in sub do
			eq(seen[v], nil, key .. " duplicate " .. tostring(v))
			seen[v] = true
		end
	end
end)

test("freeSpots: free, clear of players, first spots taken before the rest", function()
	eq(list(Rules.freeSpots(SPOTS, allFree, {}, nil, nil, CFG)), "1,2,3,4,5", "all free")
	eq(
		list(Rules.freeSpots(SPOTS, function(i)
			return i ~= 2
		end, {}, nil, nil, CFG)),
		"1,3,4,5",
		"a claimed spot"
	)
	eq(list(Rules.freeSpots(SPOTS, allFree, { { x = 8.5, z = 1 } }, nil, nil, CFG)), "1,2,4,5", "a player on 3")
	eq(list(Rules.freeSpots(SPOTS, allFree, {}, nil, { 4, 5 }, CFG)), "4,5", "first spots")
	eq(
		list(Rules.freeSpots(SPOTS, function(i)
			return i < 4
		end, {}, nil, { 4, 5 }, CFG)),
		"1,2,3",
		"first spots taken: the rest"
	)
end)

test("freeSpots near a point: DriftReach from it, first spots ignored", function()
	eq(list(Rules.freeSpots(SPOTS, allFree, {}, { x = 8, z = 0 }, { 1 }, CFG)), "2,4", "4 away only")
end)

test("pickLoop never repeats the current loop unless it is the only one", function()
	local function first(lo: number, _: number): number
		return lo
	end
	eq(Rules.pickLoop({ "A", "B", "C" }, "A", first), "B", "skips current")
	eq(Rules.pickLoop({ "A" }, "A", first), "A", "only one")
	eq(
		Rules.pickLoop({ "A", "B" }, nil, function(_, hi)
			return hi
		end),
		"B",
		"no current"
	)
end)

test("wanted: the guest, a benched DJ, the event and the early arrivals", function()
	eq(Rules.wanted(true, true, false, false, false), W.Booth, "guest in its set")
	eq(Rules.wanted(true, false, false, true, true), W.Gone, "guest after its set")
	eq(Rules.wanted(false, false, true, true, false), W.Gone, "benched")
	eq(Rules.wanted(false, false, false, true, true), W.Booth, "event")
	eq(Rules.wanted(false, false, false, false, true), W.Lounge, "early")
	eq(Rules.wanted(false, false, false, false, false), W.Gone, "neither")
end)

-- a trip's fields a test sets; the rest take trip's defaults
type TripOver = {
	lounging: boolean?,
	want: Rules.Want?,
	pos: number?,
	inBooth: boolean?,
	busy: boolean?,
	lent: boolean?,
}

local function pick<T>(value: T?, default: T): T
	return if value ~= nil then value else default
end

local function trip(over: TripOver)
	local t: Rules.TripState = {
		lounging = pick(over.lounging, false),
		want = pick(over.want, W.Booth),
		pos = pick(over.pos, 2),
		last = 6,
		inBooth = pick(over.inBooth, false),
		busy = pick(over.busy, false),
		lent = pick(over.lent, false),
		handover = 4,
		vestibule = 3,
	}
	return Rules.tripAction(t)
end

test("tripAction: each branch in order", function()
	eq(trip({ lounging = true, want = W.Lounge }), A.Lounge, "lounging")
	eq(trip({ lounging = true, want = W.Booth }), A.LeaveLounge, "off the lounge")
	eq(trip({ pos = 6 }), A.Booth, "at the booth")
	eq(trip({ want = W.Gone, inBooth = true, busy = true }), A.Hold, "at the deck")
	eq(trip({ want = W.Gone, lent = true, pos = 4 }), A.GiveBack, "lent, back at the hand-over point")
	eq(trip({ want = W.Gone, pos = 1 }), A.Exit, "out at the lift")
	eq(trip({ want = W.Lounge, pos = 3 }), A.TryLounge, "at the vestibule for the lounge")
	eq(trip({}), A.Leg, "on its way")
	eq(trip({ want = W.Gone, inBooth = true }), A.Leg, "leaving the booth")
end)

test("inward: to the booth, or the lounge before the vestibule", function()
	eq(Rules.inward(W.Booth, 5, 3), true, "booth")
	eq(Rules.inward(W.Lounge, 2, 3), true, "lounge before")
	eq(Rules.inward(W.Lounge, 4, 3), false, "lounge past")
	eq(Rules.inward(W.Gone, 1, 3), false, "gone")
end)

test("heldSides: numeric slots and pending trips", function()
	local held = Rules.heldSides({ "deck", 2 }, { 1 })
	eq(held[1], true, "pending side")
	eq(held[2], true, "slot side")
	local sides = 0
	for side in held do
		eq(type(side), "number", "every held side a number")
		sides += 1
	end
	eq(sides, 2, "the deck is no side")
end)

test("the schedule: next handover, base, player on air, free side", function()
	eq(Rules.nextHandoverAt({ 10, 20, 30 }, 15, 1000), 1005, "next")
	eq(Rules.nextHandoverAt({ 10, 20 }, 25, 1000), nil, "none left")
	eq(Rules.scheduleBase(1, 2, 3), 2, "base wraps")
	eq(Rules.scheduleBase(3, 0, 3), 3, "no handover passed")
	eq(Rules.otherPlayer({ "A", "B" }, "A"), "B", "A to B")
	eq(Rules.otherPlayer({ "A", "B" }, "B"), "A", "B to A")
	eq(Rules.freeSide({ "A", "B" }, "A"), 2, "A on air")
	eq(Rules.freeSide({ "A", "B" }, "B"), 1, "B on air")
end)

test("throughDoor: only the leg between the door's outside and the vestibule, either way", function()
	eq(Rules.throughDoor(2, 3, 3), true, "in")
	eq(Rules.throughDoor(3, 2, 3), true, "out")
	eq(Rules.throughDoor(1, 2, 3), false, "the lift front to the door")
	eq(Rules.throughDoor(3, 4, 3), false, "the vestibule on into the club")
end)

test("firstTime: once per reason", function()
	local book = {}
	eq(Rules.firstTime(book, "x"), true, "first")
	eq(Rules.firstTime(book, "x"), false, "again")
	eq(Rules.firstTime(book, "y"), true, "another")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " club life rules test(s) failed: " .. table.concat(failed, "; "))
end
