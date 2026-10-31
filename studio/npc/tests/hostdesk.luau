-- Offline tests for the host desk's rules (brief 29: party seating and private-room booking, HostRules) and how a
-- player hold reads to the NPC side (SeatGroups.view, Seating.choose and evictions) and to the Sit prompts
-- (SeatPrompt.shown), over stand-in seats and the shared Claims. Every expectation is worked by hand in its comment.
-- Run from the repo root:
--     luau studio/npc/tests/hostdesk.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HostRules = require("../HostRules")
local Claims = require("../Claims")
local SeatGroups = require("../SeatGroups")
local Seating = require("../Seating")
local SeatPrompt = require("../SeatPrompt")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	Claims.reset()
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

local function show(v): string
	if type(v) ~= "table" then
		return tostring(v)
	end
	local parts = {}
	for _, x in v do
		table.insert(parts, show(x))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function same(actual, expected, what: string?)
	if show(actual) ~= show(expected) then
		error(string.format("%s: expected %s, got %s", what or "value", show(expected), show(actual)), 2)
	end
end

-- the test's own values (Kit.Party's names), so a Kit tune does not move them
local CFG = { Window = 20, MinGroup = 2, ArriveTimeout = 120, RequestTimeout = 180, InviteGap = 5, LeadRise = 10,
	PlayerNear = 6, FreeTablesFloor = 2, SeatSlack = 0 }

local function friendsOf(pairs: { { string } })
	local set = {}
	for _, p in pairs do
		set[p[1] .. "|" .. p[2]] = true
		set[p[2] .. "|" .. p[1]] = true
	end
	return function(a, b)
		return set[a .. "|" .. b] == true
	end
end
local NOBODY = friendsOf({})

-- ---------------------------------------------------------------- player holds
test("hold: an owner made here is a player hold; an NPC party's record, a humanoid stand-in or nil is not", function()
	local h = HostRules.hold("Party", { key = "GrillTable_39_220" })
	eq(HostRules.isPlayerHold(h), true, "hold")
	eq(h.kind, "Party", "kind")
	eq(h.key, "GrillTable_39_220", "fields copied")
	eq(HostRules.isPlayerHold({ party = true }), false, "an NPC party")
	eq(HostRules.isPlayerHold(nil), false, "nil")
	eq(HostRules.isPlayerHold("Pit:12"), false, "a string")
end)

-- ---------------------------------------------------------------- groups
test("groups: a shared Roblox party is one group whatever their arrival times", function()
	-- A and C share party p (100 s apart, past the window); B has none; D is alone in q: one group {A, C}
	local g = HostRules.groups({
		{ id = "A", party = "p", at = 0 }, { id = "B", party = "", at = 1 },
		{ id = "C", party = "p", at = 100 }, { id = "D", party = "q", at = 2 },
	}, NOBODY, CFG)
	same(g, { { "A", "C" } })
end)

test("groups: friends within the window are a group; at the window's edge too; past it not", function()
	-- A-B 20 apart (= Window: linked), C-D 21 apart (not linked)
	local f = friendsOf({ { "A", "B" }, { "C", "D" } })
	local g = HostRules.groups({
		{ id = "A", at = 0 }, { id = "B", at = 20 }, { id = "C", at = 50 }, { id = "D", at = 71 },
	}, f, CFG)
	same(g, { { "A", "B" } })
end)

test("groups: strangers arriving together are no group; a lone player is none", function()
	same(HostRules.groups({ { id = "A", at = 0 }, { id = "B", at = 1 } }, NOBODY, CFG), {})
	same(HostRules.groups({ { id = "A", party = "p", at = 0 } }, NOBODY, CFG), {})
end)

test("groups: a chain of links is one group, in entry order; a party joins a friend pair", function()
	-- A-B friends 15 apart, B-C friends 15 apart (A-C 30 apart, not friends): one chain {A, B, C};
	-- D shares party p with C, so D joins it: {A, B, C, D}; E-F friends 5 apart: a second group
	local f = friendsOf({ { "A", "B" }, { "B", "C" }, { "E", "F" } })
	local g = HostRules.groups({
		{ id = "A", at = 0 }, { id = "B", at = 15 }, { id = "E", at = 200 }, { id = "C", party = "p", at = 30 },
		{ id = "F", at = 205 }, { id = "D", party = "p", at = 500 },
	}, f, CFG)
	same(g, { { "A", "B", "C", "D" }, { "E", "F" } })
end)

test("groups: MinGroup 3 leaves out a pair", function()
	local cfg = table.clone(CFG)
	cfg.MinGroup = 3
	same(HostRules.groups({ { id = "A", party = "p", at = 0 }, { id = "B", party = "p", at = 0 } }, NOBODY, cfg), {})
end)

-- ---------------------------------------------------------------- free tables
local function seats(n: number, fields: { [number]: { [string]: any } }?)
	local out = {}
	for i = 1, n do
		local s = { occupied = false, disabled = false, owner = nil }
		for k, v in (fields and fields[i]) or {} do
			s[k] = v
		end
		table.insert(out, s)
	end
	return out
end

test("freeTables: free, big enough, fewest spare seats first, then by key", function()
	-- size 3: T2 (2 seats) too small; T4a, T4b (4 seats, 1 spare) before T6 (3 spare); T4a before T4b by key
	local t = {
		{ key = "T6", seats = seats(6) }, { key = "T4b", seats = seats(4) }, { key = "T2", seats = seats(2) },
		{ key = "T4a", seats = seats(4) },
	}
	same(HostRules.fits(t, 3), { "T4a", "T4b", "T6" })
	same(HostRules.fits(t, 2), { "T2", "T4a", "T4b", "T6" })
	same(HostRules.fits(t, 7), {})
end)

test("freeTables: an NPC-held, booked, player-held, occupied or disabled seat, or a held place, takes the table out", function()
	local npc, booking = { party = true }, HostRules.hold("Book", { room = "North1" })
	local t = {
		{ key = "A", seats = seats(4, { [2] = { owner = npc } }) },     -- an NPC party holds a seat
		{ key = "B", seats = seats(4, { [1] = { owner = booking } }) }, -- booked
		{ key = "C", seats = seats(4, { [3] = { occupied = true } }) }, -- someone sits there
		{ key = "D", seats = seats(4, { [4] = { disabled = true } }) },
		{ key = "E", seats = seats(4), held = true },                   -- a player's place is held there, away
		{ key = "F", seats = seats(4) },                                -- free
		{ key = "G", seats = {} },                                      -- no seats
	}
	same(HostRules.fits(t, 2), { "F" })
end)

-- ---------------------------------------------------------------- the lead
test("lead: a table within LeadRise of the desk's height is led; one a floor down (20 studs) is sent", function()
	eq(HostRules.leads(20, 20.6, CFG), true, "same floor, a seat's height over the floor")
	eq(HostRules.leads(20, 30, CFG), true, "at LeadRise exactly")
	eq(HostRules.leads(20, 0.6, CFG), false, "the lower floor")
end)

-- ---------------------------------------------------------------- holds
local function holdOf(members: { string }, at: number)
	return { key = "K", at = at, members = members, arrived = false }
end

test("hold: waits for the party, timing out ArriveTimeout after it began when nobody sat", function()
	local h = holdOf({ "A", "B" }, 0)
	local away = { A = { present = true }, B = { present = true } }
	eq(HostRules.holdStep(h, away, 120, CFG), nil, "at 120 (= ArriveTimeout): still held")
	eq(HostRules.holdStep(h, away, 121, CFG), "timeout", "at 121: given up")
end)

test("hold: a member's place at the table marks it arrived; it lasts while any member's place is there", function()
	local h = holdOf({ "A", "B" }, 0)
	eq(HostRules.holdStep(h, { A = { present = true, place = "K" }, B = { present = true } }, 10, CFG), nil, "A sat")
	eq(h.arrived, true, "arrived")
	-- long past ArriveTimeout, A still has their place (dining or away within Kit.Food.Place.Hold): held
	eq(HostRules.holdStep(h, { A = { present = true, place = "K" }, B = { present = true } }, 900, CFG), nil, "dining")
	-- A paid the check (place gone) and B never sat: the places ended
	eq(HostRules.holdStep(h, { A = { present = true }, B = { present = true } }, 901, CFG), "done", "places ended")
end)

test("hold: a member who leaves the server or takes a place at another table drops out; none left ends it", function()
	local h = holdOf({ "A", "B", "C" }, 0)
	eq(HostRules.holdStep(h, { A = { present = false }, B = { present = true, place = "Other" },
		C = { present = true } }, 5, CFG), nil, "C still coming")
	same(h.members, { "C" }, "A left, B sat elsewhere")
	eq(HostRules.holdStep(h, { C = { present = false } }, 6, CFG), "gone", "C left too")
end)

-- ---------------------------------------------------------------- requests and the picker
test("handover: with no picker every pending request goes to the NPC host in order; with one, none", function()
	local pending = { { id = 1 }, { id = 2 }, { id = 3 } }
	same(HostRules.handover(pending, nil), pending, "picker nil")
	same(HostRules.handover(pending, function() end), {}, "a picker set")
	-- the picker going nil hands everything over at once, and the list itself is left for the caller to clear
	local got = HostRules.handover(pending, nil)
	eq(#got, 3, "all three")
	eq(#pending, 3, "a copy")
end)

test("requests expire past RequestTimeout; invites wait InviteGap", function()
	eq(HostRules.expired({ at = 10 }, 190, CFG), false, "180 waited (= RequestTimeout)")
	eq(HostRules.expired({ at = 10 }, 191, CFG), true, "181 waited")
	eq(HostRules.mayInvite(nil, 0, CFG), true, "first invite")
	eq(HostRules.mayInvite(100, 104, CFG), false, "4 s on")
	eq(HostRules.mayInvite(100, 105, CFG), true, "5 s on (= InviteGap)")
end)

-- ---------------------------------------------------------------- bookings
local ROOMS = { North1 = true, North2 = true, West2 = true }

test("book: one booking per player; a booked room refuses; an unknown room refuses", function()
	local b = {}
	same({ HostRules.book(b, "A", "North1", ROOMS) }, { true }, "A books North1")
	same({ HostRules.book(b, "A", "North2", ROOMS) }, { false, "HaveOne" }, "A again")
	same({ HostRules.book(b, "B", "North1", ROOMS) }, { false, "Booked" }, "B on A's room")
	same({ HostRules.book(b, "B", "Kitchen", ROOMS) }, { false, "NoRoom" }, "not a room")
	same({ HostRules.book(b, "B", "West2", ROOMS) }, { true }, "B books the soban room")
	eq(HostRules.bookingOf(b, "A"), "North1", "A's")
	eq(HostRules.bookingOf(b, "C"), nil, "C has none")
end)

test("release: RELEASE or leaving frees the room for anyone, and the player may book again", function()
	local b = {}
	HostRules.book(b, "A", "North1", ROOMS)
	eq(HostRules.release(b, "A"), "North1", "A releases (or leaves)")
	eq(HostRules.release(b, "A"), nil, "nothing left to release")
	same({ HostRules.book(b, "B", "North1", ROOMS) }, { true }, "B takes it")
	same({ HostRules.book(b, "A", "North2", ROOMS) }, { true }, "A books another")
end)

test("door plate: a name that fits keeps the line; a wider one shrinks to fit; past the minimum it is cut", function()
	-- line 12, minimum 9 (three quarters), room 100: a 90-wide name fits at 12
	same({ HostRules.plateLine(90, 100, 12, 9) }, { 12, false }, "fits")
	-- 120 wide at 12: shrinks to 12 * 100 / 120 = 10 (over 9), now exactly 100 wide: not cut
	same({ HostRules.plateLine(120, 100, 12, 9) }, { 10, false }, "shrunk")
	-- 200 wide at 12: 6 would fit but the minimum is 9, 150 wide at 9: cut
	same({ HostRules.plateLine(200, 100, 12, 9) }, { 9, true }, "cut")
end)

-- ---------------------------------------------------------------- the NPC side and the Sit prompts
local PLACE = {}
local function seat()
	return { ClassName = "Seat", Occupant = nil, Disabled = false, Parent = PLACE }
end
local function groupOf(key, x, s)
	return { key = key, zone = "Lower.Rooms", venue = "Hwa", seats = s, capacity = #s, centre = { X = x, Y = 0, Z = 0 } }
end

test("NPC side: a player-held table is taken (free 0) and no NPC party's, so Seating.choose skips it", function()
	-- three 2-tops in one zone, FreeTablesFloor 2: with all three free an NPC party may take one (3 - 1 >= 2)
	local a, b, c = { seat(), seat() }, { seat(), seat() }, { seat(), seat() }
	local groups = { groupOf("A", 0, a), groupOf("B", 20, b), groupOf("C", 40, c) }
	local isParty = function(owner)
		return owner.party == true
	end
	local hold = HostRules.hold("Party", {})
	for _, s in a do
		Claims.claim(s, hold)
	end
	local v = SeatGroups.view(groups, {}, isParty, CFG)
	eq(v[1].free, 0, "A's seats held")
	eq(v[1].npc, false, "not an NPC party's")
	-- A held: 2 free tables left, and taking one would leave 1 < 2: no NPC party is seated in the zone
	eq(Seating.choose(v, "Hwa", 2, CFG, { NextInteger = function(_, lo) return lo end }), nil, "NPC parties keep out")
	-- the held table counts as a taken table for the reserve, as a sat one does: with an NPC party at B the zone has
	-- one free table (C) for a floor of 2, so one NPC party is asked to leave (Seating.evictions)
	local party = { party = true }
	Claims.claim(b[1], party)
	Claims.claim(b[2], party)
	v = SeatGroups.view(groups, {}, isParty, CFG)
	eq(Seating.evictions(v, CFG)["Lower.Rooms"], 1, "a hold evicts as a sat table does")
end)

test("Sit prompts: a player hold leaves the seat's Sit shown to everyone; an NPC's claim hides it", function()
	local s, t = seat(), seat()
	Claims.claim(s, HostRules.hold("Book", { room = "North1" }))
	Claims.claim(t, { party = true })
	eq(SeatPrompt.shown(s, HostRules.isPlayerHold), true, "booked: shown")
	eq(SeatPrompt.shown(t, HostRules.isPlayerHold), false, "an NPC party's: hidden")
	eq(SeatPrompt.shown(s), false, "without the predicate any owner hides it (as before)")
	s.Occupant = {}
	eq(SeatPrompt.shown(s, HostRules.isPlayerHold), false, "sat on: hidden")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hostdesk: " .. table.concat(failed, "; "))
end
