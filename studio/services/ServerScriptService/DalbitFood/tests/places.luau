-- Offline tests for a diner's place (brief 22 items 27-29): PlaceRules' one-place rule with its holds, and the seat
-- numbering. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/places.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expectations are
-- worked out by hand from the stand-ins, not computed by the code under test.
local PlaceRules = require("../PlaceRules")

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
	local out = PlaceRules.number({ { f, -1, 2 }, { a, 1, 2 }, { e, -3, 0 }, { d, -1, -2 }, { c, 1, -2 }, { b, 3, 0 } },
		{ 0, 0 }, { 1.2, 3 })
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
