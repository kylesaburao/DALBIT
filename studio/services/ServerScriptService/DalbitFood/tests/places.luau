-- Offline tests for a diner's place (brief 22 items 27-29): PlaceRules' one-place rule with its holds, and the seat
-- numbering. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/places.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expectations are
-- worked out by hand from the stand-ins, not computed by the code under test.
local PlaceRules = require("../PlaceRules")
local Limiter = require("../../../ReplicatedStorage/DalbitShared/Limiter")
local SayOnce = require("../../../ReplicatedStorage/DalbitShared/SayOnce")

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
local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- stand-ins: seats and diners are plain tables; a player's place holds 180 s, an NPC's 5 (the grace)
local seat1, seat2, seat3 = { n = 1 }, { n = 2 }, { n = 3 }
local player, npc = { who = "player" }, { who = "npc" }
local function holdOf(diner): number
	return if diner == player then 180 else 5
end

test("claim: the first seat is the place; a switch lays and moves nothing", function()
	local owners = {}
	local claims, dropped = PlaceRules.claim(owners, { [seat1] = player }, 0, holdOf)
	eq(#claims, 1, "first sit: claims")
	eq(claims[1].seat, seat1, "first sit: the seat")
	eq(#dropped, 0, "first sit: dropped")
	claims = PlaceRules.claim(owners, { [seat2] = player }, 1, holdOf)
	eq(#claims, 0, "switch: claims")
	eq(owners[player].seat, seat1, "switch: the place")
	-- an NPC sits on seat 3, then moves to seat 1: its place stays seat 3
	claims = PlaceRules.claim(owners, { [seat2] = player, [seat3] = npc }, 2, holdOf)
	eq(#claims, 1, "npc: claims")
	eq(claims[1].seat, seat3, "npc: the seat")
	claims = PlaceRules.claim(owners, { [seat2] = player, [seat1] = npc }, 3, holdOf)
	eq(#claims, 0, "npc switch: claims")
	eq(owners[npc].seat, seat3, "npc switch: the place")
end)

test("claim: a player's place holds 180 s away, an NPC's 5", function()
	local owners = {}
	PlaceRules.claim(owners, { [seat1] = player, [seat2] = npc }, 0, holdOf)
	-- both stand at 0. At 4 both still hold
	local _, dropped = PlaceRules.claim(owners, {}, 4, holdOf)
	eq(#dropped, 0, "at 4: dropped")
	-- at 5 the NPC's grace is out; the player's is not
	_, dropped = PlaceRules.claim(owners, {}, 5, holdOf)
	eq(#dropped, 1, "at 5: dropped")
	eq(dropped[1], npc, "at 5: the npc")
	eq(owners[player].seat, seat1, "at 5: the player's place")
	-- the player back on seat 2 at 179: the same diner, nothing new, the place still seat 1
	local claims = PlaceRules.claim(owners, { [seat2] = player }, 179, holdOf)
	eq(#claims, 0, "back at 179: claims")
	eq(owners[player].seat, seat1, "back at 179: the place")
	-- away again from 179: at 358 (179 + 179) still held, at 359 (180 away) gone
	_, dropped = PlaceRules.claim(owners, {}, 358, holdOf)
	eq(#dropped, 0, "at 358: dropped")
	_, dropped = PlaceRules.claim(owners, {}, 359, holdOf)
	eq(dropped[1], player, "at 359: the player")
	-- sitting down after that, on seat 2: a new first seat
	claims = PlaceRules.claim(owners, { [seat2] = player }, 360, holdOf)
	eq(claims[1].seat, seat2, "new sitting: the seat")
end)

test("claim: after the check (the owner removed) a seated diner takes their seat again", function()
	local owners = {}
	PlaceRules.claim(owners, { [seat1] = player }, 0, holdOf)
	PlaceRules.claim(owners, { [seat2] = player }, 1, holdOf)
	owners[player] = nil
	local claims = PlaceRules.claim(owners, { [seat2] = player }, 2, holdOf)
	eq(#claims, 1, "claims")
	eq(claims[1].seat, seat2, "the seat")
end)

test("claim: a diner on an away diner's held seat gets no place there until the hold ends", function()
	local owners = {}
	local guest = { who = "guest" }
	PlaceRules.claim(owners, { [seat1] = player }, 0, holdOf)
	-- the player stands at 0; the guest settles on seat 1 at 10, while the player's 180 s hold lasts: no record
	local claims = PlaceRules.claim(owners, { [seat1] = guest }, 10, holdOf)
	eq(#claims, 0, "held: claims")
	eq(owners[guest], nil, "held: no record for the guest")
	eq(owners[player].seat, seat1, "held: the player's place")
	-- still there at 179: still none
	claims = PlaceRules.claim(owners, { [seat1] = guest }, 179, holdOf)
	eq(#claims, 0, "at 179: claims")
	eq(owners[guest], nil, "at 179: no record")
	-- at 180 the hold ends (the player is dropped); at the next pass the guest claims seat 1 as their own place
	local _, dropped = PlaceRules.claim(owners, { [seat1] = guest }, 180, holdOf)
	eq(dropped[1], player, "at 180: the player dropped")
	claims = PlaceRules.claim(owners, { [seat1] = guest }, 181, holdOf)
	eq(#claims, 1, "at 181: claims")
	eq(claims[1].diner, guest, "at 181: the guest")
	eq(claims[1].seat, seat1, "at 181: seat 1")
	eq(owners[guest].seat, seat1, "at 181: the guest's place")
end)

test("placeSeatOf: a diner's own place; never another diner's held one", function()
	local owners = {}
	local guest = { who = "guest" }
	PlaceRules.claim(owners, { [seat1] = player }, 0, holdOf)
	-- the player on seat 2: their place is seat 1's
	eq(PlaceRules.placeSeatOf(owners, seat2, player), seat1, "the player's own place")
	-- the guest, placeless, on seat 1 while the player's place there is held: no place
	eq(PlaceRules.placeSeatOf(owners, seat1, guest), nil, "the guest on the held seat")
	-- the guest, placeless, on seat 3 where no diner's place is: the seat's (a place released by the CHECK stays there)
	eq(PlaceRules.placeSeatOf(owners, seat3, guest), seat3, "the guest on a free seat")
	-- nobody on seat 1: the seat's own place
	eq(PlaceRules.placeSeatOf(owners, seat1, nil), seat1, "an empty seat")
end)

test("blocked: a placeless diner settled on another diner's place, for the note; nobody else", function()
	local owners = {}
	local guest, other = { who = "guest" }, { who = "other" }
	PlaceRules.claim(owners, { [seat1] = player }, 0, holdOf)
	-- the player away; the guest on seat 1 (the player's held place), the other on seat 3 (free) and claiming it
	local settled = { [seat1] = guest, [seat3] = other }
	PlaceRules.claim(owners, settled, 10, holdOf)
	local out = PlaceRules.blocked(owners, settled)
	eq(out[guest], seat1, "the guest: seat 1")
	eq(out[other], nil, "the other has their own place")
	eq(out[player], nil, "the player is away")
	-- the player back on seat 2: their own place is elsewhere at the table, so no note for them on any seat
	out = PlaceRules.blocked(owners, { [seat1] = guest, [seat2] = player })
	eq(out[player], nil, "the player on seat 2")
	eq(out[guest], seat1, "the guest still")
	-- the player's hold over (dropped): the guest is no longer blocked
	owners[player] = nil
	out = PlaceRules.blocked(owners, { [seat1] = guest })
	eq(out[guest], nil, "the hold over")
end)

test("claim: present diners (just sat, or sliding) hold their place; one off every seat ages", function()
	local owners = {}
	PlaceRules.claim(owners, { [seat1] = player, [seat2] = npc }, 0, holdOf)
	-- at 10 the NPC is on a seat but not settled (present only): held, its lastAt 10
	local _, dropped = PlaceRules.claim(owners, { [seat1] = player }, 10, holdOf, { [npc] = true })
	eq(#dropped, 0, "present at 10: dropped")
	eq(owners[npc].lastAt, 10, "present at 10: lastAt")
	-- off every seat from 10: at 14 held, at 15 (its 5 s grace) dropped
	_, dropped = PlaceRules.claim(owners, { [seat1] = player }, 14, holdOf)
	eq(#dropped, 0, "away at 14: dropped")
	_, dropped = PlaceRules.claim(owners, { [seat1] = player }, 15, holdOf)
	eq(dropped[1], npc, "away at 15: the npc")
end)

-- item 41 (the user): a place re-taken after the CHECK, with no order since, ends as its diner stands, with no hold
test("item 41: check, stand, no order: the place is dropped at once", function()
	local owners, checked = {}, {}
	PlaceRules.claim(owners, { [seat1] = player }, 0, holdOf, nil, checked)
	-- the CHECK at 20 (Setting.release): the owner goes, the mark is set; still seated, they claim seat 1 again at 20.5
	owners[player] = nil
	checked[player] = true
	local claims = PlaceRules.claim(owners, { [seat1] = player }, 20.5, holdOf, nil, checked)
	eq(#claims, 1, "the new claim")
	eq(owners[player].checked, true, "a checked place")
	eq(checked[player], nil, "the mark goes with the claim")
	-- seated at 21: held
	local _, dropped = PlaceRules.claim(owners, { [seat1] = player }, 21, holdOf, nil, checked)
	eq(#dropped, 0, "seated at 21")
	-- they stand: at the next pass, 21.5, dropped (not 180 s later)
	_, dropped = PlaceRules.claim(owners, {}, 21.5, holdOf, nil, checked)
	eq(dropped[1], player, "dropped at 21.5")
	eq(owners[player], nil, "no place")
end)

test("item 41: check, order, stand: the place holds for the player's hold", function()
	local owners, checked = {}, { [player] = true }
	PlaceRules.claim(owners, { [seat2] = player }, 30, holdOf, nil, checked)
	eq(owners[player].checked, true, "checked at first")
	PlaceRules.ordered(owners, checked, player)
	eq(owners[player].checked, nil, "the order clears it")
	-- they stand at 31: at 210 (179 away) held, at 211 (180) dropped
	PlaceRules.claim(owners, { [seat2] = player }, 31, holdOf, nil, checked)
	local _, dropped = PlaceRules.claim(owners, {}, 210, holdOf, nil, checked)
	eq(#dropped, 0, "at 210")
	_, dropped = PlaceRules.claim(owners, {}, 211, holdOf, nil, checked)
	eq(dropped[1], player, "at 211")
	-- an order while the mark is pending (before the claim) clears it: the next claim holds as usual
	checked[player] = true
	PlaceRules.ordered(owners, checked, player)
	PlaceRules.claim(owners, { [seat2] = player }, 300, holdOf, nil, checked)
	eq(owners[player].checked, nil, "ordered before the claim")
end)

test("item 41: check, then away and back within a pass: the same place while seated", function()
	local owners, checked = {}, { [player] = true }
	PlaceRules.claim(owners, { [seat1] = player }, 40, holdOf, nil, checked)
	-- they stood and sat again, on seat 2, between the passes: on a seat at 40.5 (present, not settled yet): held
	local claims, dropped = PlaceRules.claim(owners, {}, 40.5, holdOf, { [player] = true }, checked)
	eq(#dropped, 0, "present at 40.5")
	-- settled on seat 2 at 41: no new claim, the place still seat 1's, still checked
	claims, dropped = PlaceRules.claim(owners, { [seat2] = player }, 41, holdOf, nil, checked)
	eq(#claims, 0, "no claim")
	eq(#dropped, 0, "none dropped")
	eq(owners[player].seat, seat1, "the same place")
	eq(owners[player].checked, true, "still checked")
end)

test("item 41: a released diner who stands before claiming again loses the mark", function()
	local owners, checked = {}, { [player] = true }
	PlaceRules.claim(owners, {}, 50, holdOf, nil, checked)
	eq(checked[player], nil, "off the seats at the next pass: the mark goes")
	-- sitting down later is a new place that holds as usual
	PlaceRules.claim(owners, { [seat3] = player }, 60, holdOf, nil, checked)
	eq(owners[player].checked, nil, "a usual place")
end)

test("free: a seat holding another diner's place is not free", function()
	local owners = {}
	PlaceRules.claim(owners, { [seat1] = player, [seat3] = npc }, 0, holdOf)
	eq(PlaceRules.free(owners, seat2, player), true, "an empty seat")
	eq(PlaceRules.free(owners, seat3, player), false, "the npc's place")
	eq(PlaceRules.free(owners, seat1, player), true, "the player's own")
end)

test("number: a 4-top clockwise from the seat by the plate", function()
	-- seats N (0, 2), E (2, 0), S (0, -2), W (-2, 0) round (0, 0); the plate at (0.5, 3) is nearest N. Clockwise seen
	-- from above with plan north up: N, E, S, W
	local n, e, s, w = {}, {}, {}, {}
	local out = PlaceRules.number({ { w, -2, 0 }, { s, 0, -2 }, { n, 0, 2 }, { e, 2, 0 } }, { 0, 0 }, { 0.5, 3 })
	eq(out[n], 1, "north")
	eq(out[e], 2, "east")
	eq(out[s], 3, "south")
	eq(out[w], 4, "west")
end)

test("number: a 6-top of two benches and two ends", function()
	-- bench seats (-1, 2), (1, 2), (-1, -2), (1, -2); ends (3, 0), (-3, 0); the plate at (1.2, 3) is nearest (1, 2).
	-- Bearings: (1, 2) 63.4, (3, 0) 0, (1, -2) -63.4, (-1, -2) -116.6, (-3, 0) 180, (-1, 2) 116.6 degrees; clockwise
	-- from 63.4 the turns are 0, 63.4, 126.8, 180, 243.4, 306.8
	local a, b, c, d, e, f = {}, {}, {}, {}, {}, {}
	local out = PlaceRules.number(
		{ { f, -1, 2 }, { a, 1, 2 }, { e, -3, 0 }, { d, -1, -2 }, { c, 1, -2 }, { b, 3, 0 } },
		{ 0, 0 },
		{ 1.2, 3 }
	)
	eq(out[a], 1, "(1, 2)")
	eq(out[b], 2, "(3, 0)")
	eq(out[c], 3, "(1, -2)")
	eq(out[d], 4, "(-1, -2)")
	eq(out[e], 5, "(-3, 0)")
	eq(out[f], 6, "(-1, 2)")
end)

test("number: seats on one bearing go nearer first, after the start", function()
	-- stools at (1, 0), (2, 0), (3, 0) east of the centre and one at (-2, 0); from (3, 0): it is 1, then (1, 0), (2, 0)
	-- on its bearing, nearer first, then (-2, 0) half a turn on
	local s1, s2, s3, w = {}, {}, {}, {}
	local out = PlaceRules.number({ { s1, 1, 0 }, { s2, 2, 0 }, { s3, 3, 0 }, { w, -2, 0 } }, { 0, 0 }, { 3, 0 })
	eq(out[s3], 1, "the start")
	eq(out[s1], 2, "(1, 0)")
	eq(out[s2], 3, "(2, 0)")
	eq(out[w], 4, "(-2, 0)")
end)

test("settled: the open end sat for a moment before a bench slide never settles", function()
	local openEnd, inner = { n = "open" }, { n = "inner" }
	-- pass 1: just sat on the open end (no pass before saw them): not settled
	local out = PlaceRules.settled({}, { [openEnd] = player }, {})
	eq(out[openEnd], nil, "pass 1")
	-- pass 2: on the open end still, but sliding: not settled
	out = PlaceRules.settled({ [openEnd] = player }, { [openEnd] = player }, { [player] = true })
	eq(out[openEnd], nil, "pass 2, sliding")
	-- pass 3: in the inner seat, the slide done: the pass before saw them elsewhere, not settled yet
	out = PlaceRules.settled({ [openEnd] = player }, { [inner] = player }, {})
	eq(out[inner], nil, "pass 3")
	-- pass 4: the inner seat two passes running: settled there
	out = PlaceRules.settled({ [inner] = player }, { [inner] = player }, {})
	eq(out[inner], player, "pass 4")
	-- someone else took the seat between the passes: not settled
	out = PlaceRules.settled({ [inner] = npc }, { [inner] = player }, {})
	eq(out[inner], nil, "another diner before")
end)

-- ---------------------------------------------------------------- the SWITCH remote (F1-22)
-- the place's names and gap as Kit.Food.Place gives them (the tests' own values)
local SWITCH_P = { SwitchAction = "switch", SwitchGap = 0.5 }

test("switch remote: junk is dropped before the limiter, warned once per reason, never naming the value", function()
	local gaps = PlaceRules.switchGaps(SWITCH_P)
	eq(gaps[SWITCH_P.SwitchAction], SWITCH_P.SwitchGap, "the gap")
	local said = {}
	local say = SayOnce.new(function(message: string)
		table.insert(said, message)
	end)
	local asked = 0
	local function allow(_act: string): boolean
		asked += 1
		return true
	end
	local long = string.rep("x", 100000)
	-- each case boxed, so nil is one of them
	local cases = { { v = nil }, { v = 0 / 0 }, { v = 7 }, { v = {} }, { v = true }, { v = "Switch" }, { v = "" } }
	table.insert(cases, { v = long })
	eq(#cases, 8, "every case")
	for i, case in cases do
		eq(PlaceRules.admit(case.v, gaps, allow, say), nil, "dropped: case " .. i)
	end
	eq(asked, 0, "the limiter never asked")
	eq(#said, 2, "one warning per reason (not text, no such act)")
	for _, message in said do
		eq(string.find(message, long, 1, true), nil, "the client's value is not in the warning")
		eq(string.find(message, "Switch", 1, true), nil, "nor its act")
	end
end)

test("switch remote: one SWITCH per gap per player through the shared limiter", function()
	local gaps = PlaceRules.switchGaps(SWITCH_P)
	local limiter = Limiter.new(gaps, SayOnce.new(function(_message: string) end))
	local say = SayOnce.new(function(_message: string) end)
	local function admitAt(who: string, now: number): string?
		return PlaceRules.admit(SWITCH_P.SwitchAction, gaps, function(act: string): boolean
			return limiter.allow(who, act, now)
		end, say)
	end
	eq(admitAt("A", 10), SWITCH_P.SwitchAction, "the first")
	eq(admitAt("A", 10.2), nil, "too soon")
	eq(admitAt("B", 10.2), SWITCH_P.SwitchAction, "another player's own")
	eq(admitAt("A", 10.5), SWITCH_P.SwitchAction, "a gap after the first")
end)

test("offered: a move across tables needs the offer for that very seat", function()
	local here, there = { n = "here" }, { n = "there" }
	eq(PlaceRules.offered(nil, "T14", here), false, "no offer")
	eq(PlaceRules.offered({ key = "T14", seat = here }, "T14", here), true, "the offer's seat")
	eq(PlaceRules.offered({ key = "T14", seat = here }, "T14", there), false, "another seat")
	eq(PlaceRules.offered({ key = "T12", seat = here }, "T14", here), false, "another table")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
