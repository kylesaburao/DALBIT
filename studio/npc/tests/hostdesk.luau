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
local Limiter = require("../../services/ReplicatedStorage/DalbitShared/Limiter")
local SayOnce = require("../../services/ReplicatedStorage/DalbitShared/SayOnce")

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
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
local CFG = {
	Window = 20,
	MinGroup = 2,
	ArriveTimeout = 120,
	RequestTimeout = 180,
	InviteGap = 5,
	LeadRise = 10,
	PlayerNear = 6,
	FreeTablesFloor = 2,
	SeatSlack = 0,
	DeskReach = 6,
	Desks = { Main = "Main", SkyCar = "SkyCar" },
}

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
test("release transfers a masked party and a distinct Join without exposing free seats", function()
	local a, b = {}, {}
	local kinds = HostRules.Kind
	local booking, party, join = HostRules.hold(kinds.Book), HostRules.hold(kinds.Party), HostRules.hold(kinds.Join)
	Claims.claim(a, booking)
	Claims.claim(b, booking)
	local holds = {
		{ kind = kinds.Party, key = "room", owner = party },
		{ kind = kinds.Join, key = "room", owner = join, seat = b },
	}
	local reserved = HostRules.reservations(holds, nil)
	eq(reserved[a], nil)
	eq(reserved[b], join)
	local function seatsOf()
		return { a, b }
	end
	local exposed = false
	local stop = Claims.watch(function(key)
		exposed = exposed or Claims.isFree(key)
	end)
	Claims.releaseAll(booking, HostRules.reservations(holds, seatsOf))
	stop()
	eq(exposed, false)
	eq(Claims.owner(a), party)
	eq(Claims.owner(b), join)
	table.remove(holds)
	Claims.releaseAll(join, HostRules.reservations(holds, seatsOf))
	eq(Claims.owner(b), party)
	eq(HostRules.reservations(holds, nil)[b], nil)
	Claims.releaseAll(party)
end)

test("picker refresh rejects an empty party and uses the surviving size", function()
	local request = { players = { "a", "b" }, size = 2, id = 1, party = "", at = 0, desk = "" }
	eq(
		HostRules.refreshRequest(request, function(p)
			return p == "b"
		end),
		true
	)
	eq(request.size, 1)
	eq(request.players[1], "b")
	eq(
		HostRules.refreshRequest(request, function()
			return false
		end),
		false
	)
	eq(request.size, 0)
end)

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
		{ id = "A", party = "p", at = 0 },
		{ id = "B", party = "", at = 1 },
		{ id = "C", party = "p", at = 100 },
		{ id = "D", party = "q", at = 2 },
	}, NOBODY, CFG)
	same(g, { { "A", "C" } })
end)

test("groups: friends within the window are a group; at the window's edge too; past it not", function()
	-- A-B 20 apart (= Window: linked), C-D 21 apart (not linked)
	local f = friendsOf({ { "A", "B" }, { "C", "D" } })
	local g = HostRules.groups({
		{ id = "A", at = 0 },
		{ id = "B", at = 20 },
		{ id = "C", at = 50 },
		{ id = "D", at = 71 },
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
		{ id = "A", at = 0 },
		{ id = "B", at = 15 },
		{ id = "E", at = 200 },
		{ id = "C", party = "p", at = 30 },
		{ id = "F", at = 205 },
		{ id = "D", party = "p", at = 500 },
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
		local overrides = if fields ~= nil then fields[i] else nil
		for k, v in overrides or {} do
			s[k] = v
		end
		table.insert(out, s)
	end
	return out
end

test("freeTables: free, big enough, fewest spare seats first, then by key", function()
	-- size 3: T2 (2 seats) too small; T4a, T4b (4 seats, 1 spare) before T6 (3 spare); T4a before T4b by key
	local t = {
		{ key = "T6", seats = seats(6) },
		{ key = "T4b", seats = seats(4) },
		{ key = "T2", seats = seats(2) },
		{ key = "T4a", seats = seats(4) },
	}
	same(HostRules.fits(t, 3), { "T4a", "T4b", "T6" })
	same(HostRules.fits(t, 2), { "T2", "T4a", "T4b", "T6" })
	same(HostRules.fits(t, 7), {})
end)

test(
	"freeTables: an NPC-held, booked, player-held, occupied or disabled seat, or a held place, takes the table out",
	function()
		local npc, booking = { party = true }, HostRules.hold("Book", { room = "North1" })
		local t = {
			{ key = "A", seats = seats(4, { [2] = { owner = npc } }) }, -- an NPC party holds a seat
			{ key = "B", seats = seats(4, { [1] = { owner = booking } }) }, -- booked
			{ key = "C", seats = seats(4, { [3] = { occupied = true } }) }, -- someone sits there
			{ key = "D", seats = seats(4, { [4] = { disabled = true } }) },
			{ key = "E", seats = seats(4), held = true }, -- a player's place is held there, away
			{ key = "F", seats = seats(4) }, -- free
			{ key = "G", seats = {} }, -- no seats
		}
		same(HostRules.fits(t, 2), { "F" })
	end
)

test("freeTables: a room the request's own member booked counts as free for them, and comes first", function()
	-- K's booking holds R (a 6-top: 2 spare for 4) and X books S; T is a free 4-top (0 spare)
	local mine, theirs =
		HostRules.hold("Book", { room = "North1", booker = "K" }), HostRules.hold("Book", { booker = "X" })
	local t = {
		{ key = "R", seats = seats(6, { [1] = { owner = mine }, [2] = { owner = mine } }) },
		{ key = "S", seats = seats(4, { [1] = { owner = theirs } }) },
		{ key = "T", seats = seats(4) },
	}
	same(HostRules.fits(t, 4, { "J", "K" }), { "R", "T" }, "K's party: K's room first though it has more spare seats")
	same(HostRules.fits(t, 4, { "J" }), { "T" }, "without K: R is booked")
	same(HostRules.fits(t, 4), { "T" }, "no members: R is booked")
	-- an NPC party's or another hold's seat in the booker's room still takes the table out
	t[1].seats[3].owner = { party = true }
	same(HostRules.fits(t, 4, { "K" }), { "T" }, "an NPC party sits in K's room")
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
	-- long past ArriveTimeout (120 after 0), A still has their place (dining or away within Kit.Food.Place.Hold): held;
	-- B, never seated, has run out of time and drops out
	eq(HostRules.holdStep(h, { A = { present = true, place = "K" }, B = { present = true } }, 900, CFG), nil, "dining")
	same(h.members, { "A" }, "B dropped at the wait's end")
	-- A paid the check (place gone): A finished, nobody left, someone sat: done
	eq(HostRules.holdStep(h, { A = { present = true } }, 901, CFG), "done", "places ended")
end)

test("hold: each member alone; one who pays drops out while another still walking keeps the table", function()
	local h = holdOf({ "A", "B" }, 0)
	-- at 10 A sits, B is on the way
	eq(HostRules.holdStep(h, { A = { present = true, place = "K" }, B = { present = true } }, 10, CFG), nil, "A sat")
	-- at 20 A has paid (place gone after sitting): A is finished and drops out alone; B, within ArriveTimeout, keeps it
	eq(HostRules.holdStep(h, { A = { present = true }, B = { present = true } }, 20, CFG), nil, "B still coming")
	same(h.members, { "B" }, "A dropped, B kept")
	-- at 30 B sits; at 40 B's place has ended: every seated member finished, nobody on the way: done
	eq(HostRules.holdStep(h, { B = { present = true, place = "K" } }, 30, CFG), nil, "B sat")
	eq(HostRules.holdStep(h, { B = { present = true } }, 40, CFG), "done", "B finished")
end)

test("hold: a member who leaves the server or takes a place at another table drops out; none left ends it", function()
	local h = holdOf({ "A", "B", "C" }, 0)
	eq(
		HostRules.holdStep(
			h,
			{ A = { present = false }, B = { present = true, place = "Other" }, C = { present = true } },
			5,
			CFG
		),
		nil,
		"C still coming"
	)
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

test("expiry: requests past RequestTimeout are listed to drop whether or not a picker is set", function()
	-- at 200: request 1 (at 10) has waited 190 > 180; request 2 (at 100) 100
	local pending = { { id = 1, at = 10 }, { id = 2, at = 100 } }
	local gone = HostRules.expiredOf(pending, 200, CFG)
	eq(#gone, 1, "one")
	eq(gone[1].id, 1, "the old one")
	-- expiredOf ignores the picker (a picker set hands nothing over, but the old request still goes)
	same(HostRules.handover(pending, function() end), {}, "nothing handed over")
end)

-- the Party remote's verbs and gap: the test's own (Kit.Party.Verbs' client-to-server names, a gap of 0.5), plus the
-- server-to-client verbs Kit.Party.Verbs also names, which a client may not send
local VERBS = {
	Table = "table",
	Book = "book",
	Release = "release",
	Invite = "invite",
	Join = "join",
	Decline = "decline",
	Desk = "desk",
	Lead = "lead",
}
local GAP = 0.5

-- a limiter whose allow calls are counted, and a say that records each reason and message it is given
local function remote()
	local gaps = HostRules.requestGaps(VERBS, GAP)
	local limiterSaid = {}
	local limiter = Limiter.new(gaps, function(reason: string, message: string)
		table.insert(limiterSaid, reason .. " " .. message)
	end)
	local r = { gaps = gaps, limiter = limiter, limiterSaid = limiterSaid, allows = 0, said = {} }
	function r.admit(who: string, action: unknown, now: number): string?
		return HostRules.admit(
			action,
			gaps,
			function(verb: string): boolean
				r.allows += 1
				return limiter.allow(who, verb, now)
			end,
			SayOnce.new(function(message: string)
				table.insert(r.said, message)
			end)
		)
	end
	return r
end

test(
	"party remote: the gaps name the six client-to-server verbs, each with the gap; desk and lead have none",
	function()
		local gaps = HostRules.requestGaps(VERBS, GAP)
		local n = 0
		for verb, gap in gaps do
			n += 1
			eq(gap, GAP, verb)
		end
		eq(n, 6, "six verbs")
		eq(gaps[VERBS.Desk], nil, "desk is the server's")
		eq(gaps[VERBS.Lead], nil, "lead is the server's")
		eq(table.isfrozen(gaps), true, "frozen")
	end
)

test(
	"party remote: nil, NaN, a number, a table, an unknown, a server verb or a 100k-char string never reach the limiter",
	function()
		local r = remote()
		local long = string.rep("x", 100000)
		local cases: { { value: unknown, reason: string } } = {
			{ value = nil, reason = HostRules.Dropped.NotText },
			{ value = 0 / 0, reason = HostRules.Dropped.NotText },
			{ value = 3, reason = HostRules.Dropped.NotText },
			{ value = {}, reason = HostRules.Dropped.NotText },
			{ value = "nope", reason = HostRules.Dropped.NoVerb },
			{ value = VERBS.Lead, reason = HostRules.Dropped.NoVerb },
			{ value = long, reason = HostRules.Dropped.NoVerb },
		}
		for i, case in cases do
			local verb, reason = HostRules.partyVerb(case.value, r.gaps)
			eq(verb, nil, "case " .. i .. " verb")
			eq(reason, case.reason, "case " .. i .. " reason")
			-- many messages of each: none is allowed, none is counted by the limiter
			for k = 1, 100 do
				eq(r.admit("A", case.value, 10 + k), nil, "case " .. i .. " admitted")
			end
		end
		eq(r.allows, 0, "the limiter is never asked, so it records nothing")
		same(r.limiterSaid, {}, "the limiter warns of no unknown act")
		-- each admit above made its own say, so each said its reason's message once; none carries the client's value
		for _, message in r.said do
			eq(string.find(message, long, 1, true), nil, "no client string in a warning")
			eq(string.find(message, "nope", 1, true), nil, "no unknown verb in a warning")
		end
		-- a real verb from the same player afterwards is the first of its kind: nothing above was recorded for them
		eq(r.admit("A", VERBS.Book, 1000), VERBS.Book, "BOOK after the junk")
	end
)

test("party remote: one say warns a reason once, however many messages drop", function()
	local said = {}
	local say = SayOnce.new(function(message: string)
		table.insert(said, message)
	end)
	local gaps = HostRules.requestGaps(VERBS, GAP)
	local function never(_: string): boolean
		error("a dropped message reached the limiter")
	end
	for k = 1, 50 do
		HostRules.admit(nil, gaps, never, say)
		HostRules.admit("junk" .. k, gaps, never, say)
		HostRules.admit({}, gaps, never, say)
	end
	eq(#said, 2, "one warning per reason (NotText, NoVerb)")
end)

test("party remote: a verb passes, its repeat within the gap is refused, after the gap it passes; per verb", function()
	local r = remote()
	eq(r.admit("A", VERBS.Book, 10), VERBS.Book, "BOOK")
	eq(r.admit("A", VERBS.Release, 10.1), VERBS.Release, "RELEASE right after: its own gap")
	eq(r.admit("A", VERBS.Release, 10.3), nil, "RELEASE again within the gap")
	eq(r.admit("A", VERBS.Release, 10.6), VERBS.Release, "RELEASE the gap after the last taken")
	eq(r.admit("B", VERBS.Release, 10.6), VERBS.Release, "another player keeps their own")
	eq(r.allows, 5, "each real verb asked the limiter")
	same(r.said, {}, "no drop warning")
end)

test("party remote: forget clears a leaving player's record", function()
	local r = remote()
	eq(r.admit("A", VERBS.Table, 10), VERBS.Table, "TABLE")
	eq(r.admit("A", VERBS.Table, 10.1), nil, "TABLE within the gap")
	r.limiter.forget("A")
	eq(r.admit("A", VERBS.Table, 10.2), VERBS.Table, "TABLE again once forgotten")
end)

test("invites: one pending per invitee, the newest replacing; none to a player already at the table", function()
	local inv = {}
	same(HostRules.addInvite(inv, 1, { from = "A", to = "C" }), {}, "first")
	same(HostRules.addInvite(inv, 2, { from = "B", to = "D" }), {}, "another invitee")
	same(HostRules.addInvite(inv, 3, { from = "B", to = "C" }), { 1 }, "C's newer invite replaces 1")
	eq(inv[1], nil, "1 dropped")
	eq(inv[3].from, "B", "3 kept")
	eq(inv[2].to, "D", "D's untouched")
	eq(HostRules.inviteRefusal("K", "K"), "There", "their place is at that table")
	eq(HostRules.inviteRefusal("Other", "K"), nil, "at another table")
	eq(HostRules.inviteRefusal(nil, "K"), nil, "no place")
end)

test("accept: refused while waiting or held for, or with a place, so one hold leads each player", function()
	eq(HostRules.acceptRefusal(true, nil), "Busy", "busy")
	eq(HostRules.acceptRefusal(false, "K"), "Place", "a place somewhere")
	eq(HostRules.acceptRefusal(true, "K"), "Busy", "busy first")
	eq(HostRules.acceptRefusal(false, nil), nil, "free to join")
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

test("release: after BOOK then RELEASE the booker holds no table or place of the room; others keep theirs", function()
	-- North1 has tables R1 and R2; A books it. A's party hold with C is at R1, A's join hold alone at R2, B's hold
	-- (without A) at R2 too, and A's hold at X outside the room
	local b = {}
	HostRules.book(b, "A", "North1", ROOMS)
	local shared = { key = "R1", members = { "A", "C" } }
	local alone = { key = "R2", members = { "A" } }
	local others = { key = "R2", members = { "B" } }
	local away = { key = "X", members = { "A" } }
	local holds = { shared, alone, others, away }
	local dropped, unassigned = {}, {}
	local function dropOut(h, empty: boolean)
		table.insert(dropped, h.key .. ":" .. tostring(empty))
		if empty then
			table.remove(holds, table.find(holds, h))
		end
	end
	local function unassign(key: string, who: any): boolean
		table.insert(unassigned, key .. ":" .. tostring(who))
		return true
	end
	local function membersAt(h): (string, { any })
		return h.key, h.members
	end
	eq(HostRules.release(b, "A"), "North1", "A releases")
	HostRules.clearRoom({ "R1", "R2" }, "A", holds, membersAt, dropOut, unassign)
	same(dropped, { "R1:false", "R2:true" }, "A dropped at R1 (C keeps it) and at R2 (nobody left: it ends)")
	same(shared.members, { "C" }, "C is still held for at R1")
	same(others.members, { "B" }, "B's hold in the room is untouched")
	same(holds, { shared, others, away }, "only the emptied hold went; B's and A's outside the room stay")
	same(away.members, { "A" }, "A's hold outside the room is untouched")
	same(unassigned, { "R1:A", "R2:A" }, "A's place goes at every table of the room, and nobody else's")
end)

test("door plate: a name that fits keeps the line; a wider one shrinks to fit; past the minimum it is cut", function()
	-- line 12, minimum 9 (three quarters), room 100: a 90-wide name fits at 12
	same({ HostRules.plateLine(90, 100, 12, 9) }, { 12, false }, "fits")
	-- 120 wide at 12: shrinks to 12 * 100 / 120 = 10 (over 9), now exactly 100 wide: not cut
	same({ HostRules.plateLine(120, 100, 12, 9) }, { 10, false }, "shrunk")
	-- 200 wide at 12: 6 would fit but the minimum is 9, 150 wide at 9: cut
	same({ HostRules.plateLine(200, 100, 12, 9) }, { 9, true }, "cut")
	-- whole px: 130 wide at 12 shrinks to 12 * 100 / 130 = 9.23, floored to 9 (117 wide at 9 * 130 / 12 = 97.5):
	-- not cut; a fractional line that fits is floored too (12.6 -> 12)
	same({ HostRules.plateLine(130, 100, 12, 9) }, { 9, false }, "floored")
	same({ HostRules.plateLine(90, 100, 12.6, 9) }, { 12, false }, "line floored")
end)

-- ---------------------------------------------------------------- the NPC side and the Sit prompts
local PLACE = {}
local function seat()
	return { ClassName = "Seat", Occupant = nil, Disabled = false, Parent = PLACE }
end
local function groupOf(key, x, s)
	return { key = key, zone = "Lower.Rooms", venue = "Hwa", seats = s, capacity = #s, centre = { X = x, Y = 0, Z = 0 } }
end

test("NPC side: a reserved table is taken to NPC parties, which pick another; it never uses up the reserve", function()
	-- three 2-tops in one zone, FreeTablesFloor 2: with all three free an NPC party may take one (3 - 1 >= 2)
	local a, b, c = { seat(), seat() }, { seat(), seat() }, { seat(), seat() }
	local groups = { groupOf("A", 0, a), groupOf("B", 20, b), groupOf("C", 40, c) }
	local isParty = function(owner)
		return owner.party == true
	end
	local pick = {
		NextInteger = function(_, lo)
			return lo
		end,
	}
	-- the control: all three free, an NPC party of 2 is given a table (3 - 1 = 2 free stay, the floor)
	local v = SeatGroups.view(groups, {}, isParty, CFG)
	truthy(Seating.choose(v, "Hwa", 2, CFG, pick) ~= nil, "all free: a table for the NPC party")
	-- A held for a party on its way (nobody seated): taken to NPCs (free 0, kept 2, no NPC party's)
	local hold = HostRules.hold("Party", {})
	for _, s in a do
		Claims.claim(s, hold)
	end
	v = SeatGroups.view(groups, {}, isParty, CFG)
	eq(v[1].free, 0, "A's seats held")
	eq(v[1].kept, 2, "both kept for players")
	eq(v[1].npc, false, "not an NPC party's")
	-- A still counts free for the reserve (3 free, floor 2): an NPC party of 2 is seated, at B or C, never A
	local g = Seating.choose(v, "Hwa", 2, CFG, pick)
	truthy(g ~= nil and g.key ~= "A", "the NPC party picks another table")
	-- an NPC party at B, C free, A held: the reserve counts A and C (2, the floor): nobody is sent home
	local party = { party = true }
	Claims.claim(b[1], party)
	Claims.claim(b[2], party)
	v = SeatGroups.view(groups, {}, isParty, CFG)
	eq(Seating.evictions(v, CFG)["Lower.Rooms"], nil, "a fresh hold evicts nobody")
	-- a player sat at C counts as today: the reserve has A alone (1 for a floor of 2), so B's party is asked to leave
	c[1].Occupant = { Parent = "PlayerCharacter" }
	v = SeatGroups.view(groups, {}, isParty, CFG)
	eq(Seating.evictions(v, CFG)["Lower.Rooms"], 1, "a sat player table still evicts")
	-- C empty again: nobody sent home; then a player sat at the held table A makes it a sat table: the reserve has C
	-- alone (1 for 2), so B's party is asked to leave
	c[1].Occupant = nil
	v = SeatGroups.view(groups, {}, isParty, CFG)
	eq(Seating.evictions(v, CFG)["Lower.Rooms"], nil, "C empty again")
	a[1].Occupant = { Parent = "PlayerCharacter" }
	v = SeatGroups.view(groups, {}, isParty, CFG)
	eq(Seating.evictions(v, CFG)["Lower.Rooms"], 1, "the held table sat: counted as sat")
end)

test("Sit prompts: a player hold leaves the seat's Sit shown to everyone; an NPC's claim hides it", function()
	local s, t = seat(), seat()
	Claims.claim(s, HostRules.hold("Book", { room = "North1" }))
	Claims.claim(t, { party = true })
	eq(SeatPrompt.shown(s, HostRules.isPlayerHold), true, "booked: shown")
	eq(SeatPrompt.shown(t, HostRules.isPlayerHold), false, "an NPC party's: hidden")
	eq(SeatPrompt.shown(s), false, "without the predicate any owner hides it")
	s.Occupant = {}
	eq(SeatPrompt.shown(s, HostRules.isPlayerHold), false, "sat on: hidden")
end)

test(
	"bench slide: a player hold on the way or at the end lets the slide pass; an NPC's claim or a sitter stops it",
	function()
		local me = {}
		local a, b, c = seat(), seat(), seat()
		Claims.claim(b, HostRules.hold("Party", {}))
		eq(SeatPrompt.pathFree({ a, b, c }, me, HostRules.isPlayerHold), true, "over a held seat")
		eq(SeatPrompt.pathFree({ a, b, c }, me), false, "without the predicate any claim stops it")
		Claims.claim(c, { party = true })
		eq(SeatPrompt.pathFree({ a, b, c }, me, HostRules.isPlayerHold), false, "onto an NPC party's seat")
		Claims.release(c)
		a.Occupant = {}
		eq(SeatPrompt.pathFree({ a, b, c }, me, HostRules.isPlayerHold), false, "someone sits on the way")
	end
)

test(
	"vipBound: the requests whose asker holds the VIP pass, in arrival order; a request with no player is none",
	function()
		local a, b, c = { vip = true }, { vip = false }, { vip = true }
		local pending = {
			{ id = 1, players = { a, b } },
			{ id = 2, players = { b } },
			{ id = 3, players = { c } },
			{ id = 4, players = {} },
		}
		local got = HostRules.vipBound(pending, function(p)
			return p.vip
		end)
		eq(#got, 2, "two VIP requests")
		eq(got[1].id, 1, "the first asker decides: request 1 (a VIP with a guest)")
		eq(got[2].id, 3, "then request 3; request 2 (not a VIP) and 4 (nobody) are not")
	end
)

-- ---------------------------------------------------------------- two desks (brief 68 (a))
-- the main desk at the origin and the sky car's bay desk 100 studs east on the same floor
local MAIN, BAY = CFG.Desks.Main, CFG.Desks.SkyCar
local SPOTS = { { key = MAIN, x = 0, y = 20, z = 0 }, { key = BAY, x = 100, y = 20, z = 0 } }

test(
	"desks: a player is at the nearest desk within DeskReach on its floor; at none between them or a floor down",
	function()
		eq(HostRules.deskAt(SPOTS, 3, 23, 4, CFG), MAIN, "5 flat from the main desk")
		eq(HostRules.deskAt(SPOTS, 96, 23, 0, CFG), BAY, "4 flat from the bay desk")
		eq(HostRules.deskAt(SPOTS, 50, 23, 0, CFG), nil, "between the two, out of both reaches")
		eq(HostRules.deskAt(SPOTS, 2, 0, 0, CFG), nil, "under the main desk, a floor down")
		-- two desks 8 apart: a player 3 from one and 5 from the other is at the nearer
		local close = { { key = MAIN, x = 0, y = 20, z = 0 }, { key = BAY, x = 8, y = 20, z = 0 } }
		eq(HostRules.deskAt(close, 5, 20, 0, CFG), BAY, "the nearer of two in reach")
		eq(HostRules.deskKey(nil, CFG), MAIN, "no desk named: the main desk")
		eq(HostRules.deskKey(BAY, CFG), BAY, "a named desk")
	end
)

test("desks: a group at each desk, never across them, each led by its own desk's leader", function()
	-- A, B friends at the main desk; C, D friends at the bay; A and C are friends and share a party, at the same moment,
	-- but at two desks they are not linked: two groups {A, B} and {C, D}
	local f = friendsOf({ { "A", "B" }, { "C", "D" }, { "A", "C" } })
	local entries = {
		{ id = "A", party = "p", at = 0, desk = MAIN },
		{ id = "C", party = "p", at = 0, desk = BAY },
		{ id = "B", at = 5, desk = MAIN },
		{ id = "D", at = 5, desk = BAY },
	}
	same(HostRules.groups(entries, f, CFG), { { "A", "B" }, { "C", "D" } })
	-- each desk's leader leads its own group to a table on the desk's floor; the main desk's leader is the default
	local function mainHost() end
	local function bayHost() end
	local leaders = { [MAIN] = mainHost, [BAY] = bayHost }
	eq(HostRules.leaderFor(leaders, MAIN, 20, 20.6, CFG), mainHost, "{A, B}: the main desk's host")
	eq(HostRules.leaderFor(leaders, BAY, 20, 20.6, CFG), bayHost, "{C, D}: the bay's host")
	eq(HostRules.leaderFor(leaders, nil, 20, 20.6, CFG), mainHost, "no desk named: the main desk's host")
	eq(HostRules.leaderFor(leaders, BAY, 20, 0.6, CFG), nil, "a table a floor down: sent, not led")
	eq(HostRules.leaderFor({ [MAIN] = mainHost }, BAY, 20, 20.6, CFG), nil, "a desk with no leader: sent")
end)

test("desks: one booking is seen from both desks", function()
	-- A books North1 at the main desk; C at the bay finds it booked; A's party asking at the bay is led to it
	local b = {}
	same({ HostRules.book(b, "A", "North1", ROOMS) }, { true }, "A books at the main desk")
	same({ HostRules.book(b, "C", "North1", ROOMS) }, { false, "Booked" }, "C at the bay: booked")
	eq(HostRules.bookingOf(b, "A"), "North1", "A's booking, whichever desk asks")
	local mine = HostRules.hold("Book", { room = "North1", booker = "A" })
	local t = { { key = "R", seats = seats(4, { [1] = { owner = mine } }) }, { key = "T", seats = seats(4) } }
	same(HostRules.fits(t, 2, { "A", "B" }), { "R", "T" }, "A's party at either desk: A's room first")
	same(HostRules.fits(t, 2, { "C", "D" }), { "T" }, "C's party at either desk: R is booked")
end)

test("desks: an unknown desk key is known only once a desk has it; Kit's keys are always known", function()
	eq(HostRules.knownDesk(MAIN, CFG, {}), true, "the main desk")
	eq(HostRules.knownDesk(BAY, CFG, {}), true, "the bay's key, before its site is built")
	eq(HostRules.knownDesk("Roof", CFG, {}), false, "a key no desk has: HostDesk warns")
	eq(HostRules.knownDesk("Roof", CFG, { Roof = true }), true, "a site keyed Roof stands now")
end)

test(
	"desks: of sites sharing a key the first by name is the desk whatever their order; the rest are skipped",
	function()
		local S = HostRules.SiteSkip
		-- b and a share the bay's key (a first by name); c has the main desk's key; d is no Attachment; e has no key
		local sites = {
			{ name = "W.b", attachment = true, key = BAY },
			{ name = "W.c", attachment = true, key = MAIN },
			{ name = "W.a", attachment = true, key = BAY },
			{ name = "W.d", attachment = false, key = "Roof" },
			{ name = "W.e", attachment = true, key = 7 },
		}
		local chosen, skipped = HostRules.deskSites(sites, CFG)
		eq(chosen[BAY], 3, "W.a is the bay's desk")
		eq(chosen[MAIN], nil, "no site is the main desk")
		eq(chosen.Roof, nil, "W.d is no Attachment")
		local why = {}
		for _, skip in skipped do
			why[skip.name] = skip.reason .. (if skip.other ~= nil then " " .. skip.other else "")
		end
		same(
			{ why["W.b"], why["W.c"], why["W.d"], why["W.e"] },
			{ S.Twice .. " W.a", S.MainKey, S.NotAttachment, S.NoKey },
			"why each is skipped"
		)
		eq(why["W.a"], nil, "W.a, the desk, is not skipped")
		-- the same two in the other order: still W.a
		local swapped = { sites[3], sites[1] }
		local again = HostRules.deskSites(swapped, CFG)
		eq(again[BAY], 1, "W.a again, now first in the list")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hostdesk: " .. table.concat(failed, "; "))
end
