-- Offline tests for a visiting DJ's guest set in ECLIPSE (the pure module studio/club/GuestSet.luau, with B2B and
-- CueClock as ClubLife drives them): the board the celebrity runtime asks on with the star's own body (lent, shown
-- and given back), the B2B DJ a guest takes the place of, the waiting spot it takes, the booth's slots through a set
-- (outside the event and in it, never a fourth body), the hand-back after its tracks, the hand-over point against
-- B2B.route, the rail spots against the real Kit and Plan, and the flag the DJ line reads (GuestSetFlag: on by the
-- phase, written only on a change). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/guest.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim (beside this test) loads Kit behind those stubs and
-- gives back studio/build/Plan.luau, the Plan Kit requires. It prints one line per test and ends with the totals; it exits with an error when a test fails. The B2B cfg is the
-- tests' own (Kit.ClubLife.B2B's shape, not its numbers), so the expectations don't move when Kit is tuned.
local GuestSet = require("../GuestSet")
local B2B = require("../B2B")
local CueClock = require("../CueClock")
local ClubSpots = require("../../npc/ClubSpots")
local GuestSetFlag = require("../GuestSetFlag")
local ClubLifeNames = require("../ClubLifeNames")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("./KitShim")(kitSrc, stubsHostSrc)

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	GuestSet.reset()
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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local CFG = { PhraseBeats = 32, HandoverPhrases = 2, TempoRange = { 100, 200 }, NominalBpm = 120 }
local MIX = 2 -- phrases a track is mixed in for (Gear.MixPhrases' role)
local D = "deck"

-- every body in the booth on its own spot: the deck or a waiting side (1, 2), at most three
local function oneEach(slots, what: string)
	truthy(#slots <= 3, what .. ": " .. #slots .. " bodies in the booth")
	local seen = {}
	for i, s in slots do
		truthy(s == D or s == 1 or s == 2, what .. ": DJ " .. i .. " on no spot")
		truthy(not seen[s], what .. ": two DJs on " .. tostring(s))
		seen[s] = true
	end
end

-- ---------------------------------------------------------------- the board
-- the house's body for a star (an NpcBody record's shape)
local function body(name: string)
	return { name = name, model = { Name = name } }
end

test(
	"the board: one ask per star with its body; next takes the oldest; a stop drops an untaken ask, ends a taken one",
	function()
		local hexa = body("HEXA")
		local invalidBody: any = "Hexa" -- untyped caller at the adapter boundary
		truthy(not pcall(GuestSet.start, invalidBody, "hexa"), "a look key instead of a body is refused")
		eq(GuestSet.start(hexa, "hexa"), true, "asked")
		eq(GuestSet.start(hexa, "hexa"), false, "asked already")
		eq(GuestSet.stop("hexa"), true, "stopped before the club took it")
		eq(GuestSet.next(), nil, "dropped: nothing to end")
		eq(GuestSet.stop("hexa"), false, "nothing left to stop")
		GuestSet.start(hexa, "hexa")
		local req = GuestSet.next() :: any
		eq(req.star, "hexa", "the club takes it")
		eq(req.body, hexa, "with the house's own body")
		eq(GuestSet.stop("hexa"), true, "stopped while taken")
		eq(GuestSet.next(), req, "still the club's to end (it hands the deck back first)")
		eq(req.stopped, true, "marked stopped")
		eq(GuestSet.start(hexa, "hexa"), true, "a new ask while the old one ends")
		eq(GuestSet.next(), req, "the ending one first")
		GuestSet.finish(req)
		eq(GuestSet.showing("hexa"), true, "the new loan still owns its request")
		local again = GuestSet.next() :: any
		truthy(again ~= req and again.star == "hexa" and not again.stopped, "then the new one")
	end
)

test(
	"showing: the club has the star's body from start till it gives it back; a stop before it took it gives it back",
	function()
		eq(GuestSet.showing("hexa"), false, "none at first")
		GuestSet.start(body("HEXA"), "hexa")
		eq(GuestSet.showing("hexa"), true, "lent at the hand-over point: the club's")
		GuestSet.stop("hexa")
		eq(GuestSet.showing("hexa"), false, "dropped untaken: given back where it stands")
		GuestSet.start(body("HEXA"), "hexa")
		local req = GuestSet.next() :: any
		GuestSet.stop("hexa")
		eq(GuestSet.showing("hexa"), true, "a taken set stopped: the club's till it walks it back out")
		GuestSet.finish(req)
		eq(GuestSet.showing("hexa"), false, "given back at the hand-over point")
		eq(GuestSet.next(), nil, "the board empty")
	end
)

test("the hand-over point (Kit.ClubLife.GuestSet.Front): B2B.route's last navmesh point, on both sides", function()
	local B, front = Kit.ClubLife.B2B, Kit.ClubLife.GuestSet.Front
	for side = 1, #B.Wait do
		local route = B2B.route({ 0, 0 }, side, Plan, B)
		local last
		for i, p in route do
			last = if p.walk then i else last
		end
		eq(route[last].x, front[1], "side " .. side .. ": x")
		eq(route[last].y, front[2], "side " .. side .. ": y")
		truthy(not route[last + 1].walk, "side " .. side .. ": the scripted gap legs follow it")
	end
	local G = Kit.Celeb.GuestSet
	eq(G.front.at, front, "the house walks the star to it")
	eq(G.floor, Kit.Lifts.LOWER, "on the club's floor")
	truthy(Kit.Npc.Venues[G.venue] and Kit.Npc.Venues[G.venue].club, "the rail walks go into the club's venue")
end)

-- ---------------------------------------------------------------- the booth
test("replaced: the next B2B DJ due, never Hina nor the one at the deck", function()
	eq(GuestSet.replaced(1, 3), 2, "Hina at the deck: the first B2B DJ")
	eq(GuestSet.replaced(2, 3), 3, "the first at the deck: the second")
	eq(GuestSet.replaced(3, 3), 2, "the second at the deck: Hina is next, so the first")
	eq(GuestSet.replaced(1, 2), 2, "one B2B DJ in: it")
	eq(GuestSet.replaced(2, 2), nil, "the only B2B DJ at the deck: none")
	eq(GuestSet.replaced(1, 1), nil, "Hina alone: none")
end)

test("freeSide: the preferred side when free, else the other, else none", function()
	eq(GuestSet.freeSide({}, 2, 2), 2, "both free")
	eq(GuestSet.freeSide({ [2] = true }, 2, 2), 1, "the other")
	eq(GuestSet.freeSide({ [1] = true, [2] = true }, 1, 2), nil, "both held")
end)

test("outside the event: the guest on a free spot takes the deck from Hina and hands it back to her", function()
	-- Hina alone at the deck; the guest walks to the free side and is appended (index 2)
	local slots = { D }
	local side = GuestSet.freeSide({}, 2, 2) :: number
	table.insert(slots, side)
	oneEach(slots, "the guest in")
	eq(B2B.upcoming(false, 1, #slots, 2), 2, "the guest preps")
	-- the handover (ClubLife's, B2B.handoverSlots with the next after the guest: Hina)
	slots = B2B.handoverSlots(slots, 2, 1, B2B.nextPrimary(2, #slots), 1, D)
	oneEach(slots, "the guest at the deck")
	eq(slots[2], D, "the guest at the deck")
	eq(B2B.primaryFor(false, 1, #slots, 2), 2, "the guest primary off the event, every tick")
	-- the hand-back: to Hina
	slots = B2B.handoverSlots(slots, 1, 2, B2B.nextPrimary(1, #slots), 2, D)
	oneEach(slots, "handed back")
	eq(slots[1], D, "Hina at the deck")
	eq(B2B.primaryFor(false, 2, #slots, nil), 1, "set over: Hina's rule again")
end)

test("in the event: the guest takes the next B2B DJ due's spot; the booth never holds a fourth", function()
	-- Hina at the deck, Yena (2) south, Riku (3) north: full
	local slots = { D, 1, 2 }
	eq(GuestSet.freeSide({ [1] = true, [2] = true }, 1, 2), nil, "no free spot")
	local k = GuestSet.replaced(1, #slots) :: number
	eq(k, 2, "Yena is next due")
	local side = slots[k]
	table.remove(slots, k) -- Yena walks out (benched)
	table.insert(slots, side) -- HEXA in on her spot
	oneEach(slots, "HEXA in")
	local hexa = #slots
	-- the guest takes the deck at once; the rotation holds
	slots = B2B.handoverSlots(slots, hexa, 1, B2B.nextPrimary(hexa, #slots), 1, D)
	oneEach(slots, "HEXA at the deck")
	eq(slots[hexa], D, "HEXA at the deck")
	eq(B2B.primaryFor(true, 2, #slots, hexa), hexa, "the guest, not the schedule's")
	-- the event ends mid-set: Riku leaves, HEXA keeps the deck, Hina stays on her spot
	local off = B2B.eventOff(slots, D, hexa)
	eq(off[hexa], D, "HEXA keeps the deck")
	eq(B2B.primaryFor(false, 1, #off, hexa), hexa, "off the event, still the guest's")
	-- or the set ends in the event: the deck to the next in the rotation (Hina), and Yena back to the free spot
	local to = B2B.nextPrimary(hexa, #slots)
	slots = B2B.handoverSlots(slots, to, hexa, B2B.nextPrimary(to, #slots), 2, D)
	oneEach(slots, "handed back")
	eq(slots[to], D, "the next in the rotation at the deck")
	local hexaSide = slots[hexa]
	table.remove(slots, hexa) -- HEXA walks out
	local held = {}
	for _, s in slots do
		if type(s) == "number" then
			held[s] = true
		end
	end
	local back = GuestSet.freeSide(held, 1, 2)
	eq(back, hexaSide, "Yena walks back in to the spot HEXA left")
	table.insert(slots, back)
	oneEach(slots, "Yena back")
end)

-- ---------------------------------------------------------------- the set's length
test("the hand-back: after the tracks-th new track, at its swap (the mix done)", function()
	local tracks = 2
	local clock = CueClock.new()
	local changes = 0
	local seek = 2
	-- the guest takes the deck 100 s into track A (300 s); B and C follow, each 300 s
	local plays = { { "A", 100, 300 }, { "B", 0, 300 }, { "C", 0, 300 } }
	local now, handBackAt = 0, nil
	for _, p in plays do
		local key, from, length = p[1], p[2], p[3]
		local swap = B2B.swapAt(length, nil, nil, CFG, MIX)
		for pos = from, length - 1 do
			local _, change = CueClock.step(clock, key, pos, now, false, {}, seek)
			if change == "new" then
				changes += 1
			end
			if not handBackAt and GuestSet.handBack(changes, tracks, pos, swap) then
				handBackAt = { key, pos }
			end
			now += 1
		end
	end
	truthy(handBackAt, "handed back")
	local h = handBackAt :: { any }
	eq(h[1], "C", "in the track after its two (A's rest, then B and C mixed in)")
	eq(h[2], B2B.swapAt(300, nil, nil, CFG, MIX), "at C's swap")
	eq(GuestSet.handBack(1, tracks, 1000, nil), false, "one change: not yet")
	eq(GuestSet.handBack(2, tracks, 0, nil), true, "a track ending before its mix: at once")
end)

-- ---------------------------------------------------------------- the rail
test(
	"the rail spots (Kit.ClubLife.GuestSet.Rail): one per rail member, behind the stools, clear of the inlay",
	function()
		local G, CL = Kit.ClubLife.GuestSet, Kit.ClubLife
		local set = Kit.Celeb.Stars.hexa.guestSet
		local group = Kit.Celeb.Groups[set.rail]
		truthy(set.tracks >= 1, "HEXA's set has tracks")
		truthy(#G.Rail >= #group.members, #G.Rail .. " rail spots for " .. #group.members .. " members")
		local stoolEdge = Plan.VIP_RAIL_STOOL_Y - Plan.STOOL_HALF
		local inlay = Plan.CLUB_VIP_DANCE
		for i, p in G.Rail do
			-- behind the stools' approaches by a body's room, and between the inlay's dancers and them
			truthy(stoolEdge - CL.ApproachGap - p[2] >= G.Room, "spot " .. i .. " off the stools' approaches")
			truthy(p[2] - G.Room >= inlay[4], "spot " .. i .. " off the inlay")
			local onTable = false
			for _, t in Plan.VIP_RAIL_TABLE do
				onTable = onTable or (p[1] > t[1] and p[1] < t[3])
			end
			truthy(onTable, "spot " .. i .. " behind a rail table")
			for j, q in G.Rail do
				truthy(
					j == i or math.abs(p[1] - q[1]) >= CL.SpotSpacing,
					"spots " .. i .. " and " .. j .. " a body apart"
				)
			end
		end
		for _, name in G.RailMoves do
			truthy((Kit.Npc.Anim[name] or 0) ~= 0, "RailMoves " .. name .. " uploaded (Kit.Npc.Anim)")
		end
		local key = Kit.Celeb.GuestSet.railKey .. 1
		eq(Kit.Celeb.GuestSet.railKey, G.RailKey, "the house claims the club's rail keys")
		local venue = Kit.ClubLife.Venue
		eq(key, ClubSpots.railKey(venue, 1), "the house's rail key is ClubSpots.railKey's for ECLIPSE")
		truthy(
			key ~= ClubSpots.vipKey(venue, 1) and key ~= ClubSpots.key(venue, 1),
			"the rail's Claims keys apart from the VIP inlay's and the pit's"
		)
		for i, spot in Kit.Celeb.GuestSet.rail do
			eq(spot.at, G.Rail[i], "the house's rail spot " .. i)
			eq(spot.face, Kit.ClubLife.B2B.Deck, "spot " .. i .. " faces the deck")
		end
	end
)

test("GuestSetFlag.on: on from the take-up to the hand-back (Wait, In, Deck), off at Out and with none", function()
	local P = ClubLifeNames.Phase
	eq(GuestSetFlag.on(P.Wait), true, "Wait: taken up, the line pauses before the guest is in")
	eq(GuestSetFlag.on(P.In), true, "In: on its way in, or waiting out a player's turn")
	eq(GuestSetFlag.on(P.Deck), true, "Deck: at the deck")
	eq(GuestSetFlag.on(P.Out), false, "Out: handed back (or never began), the line resumes")
	eq(GuestSetFlag.on(nil), false, "none under way")
end)

test(
	"GuestSetFlag.write: true while on, cleared when off, written only on a change (catches a write every Tick)",
	function()
		local attrs: { [string]: unknown } = {}
		local writes = 0
		local access = {
			get = function(name: string): unknown
				return attrs[name]
			end,
			set = function(name: string, value: unknown)
				writes += 1
				attrs[name] = value
			end,
		}
		GuestSetFlag.write(access, false)
		eq(writes, 0, "off over nothing: no write")
		GuestSetFlag.write(access, true)
		eq(attrs[GuestSetFlag.Attr], true, "on: the attribute is true")
		GuestSetFlag.write(access, true)
		eq(writes, 1, "on again: no second write")
		GuestSetFlag.write(access, false)
		eq(attrs[GuestSetFlag.Attr], nil, "off: the attribute is cleared, not false")
		attrs[GuestSetFlag.Attr] = false
		GuestSetFlag.write(access, false)
		eq(attrs[GuestSetFlag.Attr], nil, "a stale false is cleared")
	end
)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " guest set test(s) failed: " .. table.concat(failed, "; "))
end
