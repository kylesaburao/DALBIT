--!strict
-- Offline tests of ECLIPSE's booth while a player DJ holds its decks (the pure module studio/club/ClubLifeAside.luau): the
-- rules over the line's hold and the EclipseDj chip's (with nothing handed, exactly the chip's rules before the line), an
-- event during a line player's turn, Hina's spot beside the booth against the real Kit and Plan (clear of both monitors, both
-- waiting spots, the deck, the lane and the LED wall) and the walk to and from it; under the line's hold both waiting spots
-- free for the event's B2B DJs or a guest set's DJ, and a guest set's DJ waiting until Hina is back on the deck (item
-- 192.2). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/clublifeaside.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local Aside = require("../ClubLifeAside")
local Rules = require("../ClubLifeRules")
local GuestSet = require("../GuestSet")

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
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end
local function truthy(v: unknown, what: string)
	if not v then
		error(what, 2)
	end
end

local B = Kit.ClubLife.B2B
local BOOLS = { false, true }

-- every input with the given hand, as the chip's and the event's states run through them
local function eachInput(handed: boolean, fn: (input: Aside.Input) -> ())
	for _, chip in BOOLS do
		for _, eventOn in BOOLS do
			for _, guestOn in BOOLS do
				for _, hina in BOOLS do
					fn({ handed = handed, chip = chip, eventOn = eventOn, guestOn = guestOn, hina = hina })
				end
			end
		end
	end
end

test("nothing handed: the chip's rules as before the line (open, clear, held after the clear), never the line", function()
	eachInput(false, function(input)
		local rule = Aside.rule(input)
		local open = not input.eventOn and not input.guestOn and input.hina
		local what = string.format(
			"chip %s event %s guest %s hina %s",
			tostring(input.chip),
			tostring(input.eventOn),
			tostring(input.guestOn),
			tostring(input.hina)
		)
		eq(rule.open, open, "open, " .. what)
		eq(rule.clear, not open and input.chip, "clear, " .. what)
		eq(rule.aside, input.chip and open, "aside, " .. what)
		eq(rule.line, false, "line, " .. what)
	end)
end)

test("handed: Hina aside and the line's hold whatever else holds; the chip's open and clear unchanged by it", function()
	eachInput(true, function(input)
		local rule = Aside.rule(input)
		local alone = Aside.rule({
			handed = false,
			chip = input.chip,
			eventOn = input.eventOn,
			guestOn = input.guestOn,
			hina = input.hina,
		})
		eq(rule.aside, true, "aside")
		eq(rule.line, true, "line")
		eq(rule.open, alone.open, "open")
		eq(rule.clear, alone.clear, "clear")
	end)
end)

test("an event starting during a line player's turn: the turn goes on (aside, nothing cleared, the chip closed)", function()
	local rule = Aside.rule({ handed = true, chip = false, eventOn = true, guestOn = false, hina = true })
	eq(rule.aside, true, "still aside: the rotation pauses, the guest DJs wait")
	eq(rule.clear, false, "nothing is cleared")
	eq(rule.open, false, "the chip is closed in the event")
	eq(rule.line, true, "Hina at her spot, silent")
end)

test("under the chip alone Hina stands at the free side's waiting spot, as before the line", function()
	for side in B.Wait do
		eq(Aside.standAt(B, side, false), B.Wait[side], "side " .. side)
	end
end)

-- a body facing the crowd at plan point p: { x0, y0, x1, y1 } (its depth across x, its span across y)
local function body(p: { number }): { number }
	local span, depth = B.BodySpan, B.BodyDepth
	return { p[1] - depth / 2, p[2] - span / 2, p[1] + depth / 2, p[2] + span / 2 }
end
-- the gap from a point to a box, 0 inside it (Kit's B2B clearance measure)
local function toBox(px: number, py: number, b: { number }): number
	local dx, dy = math.max(b[1] - px, 0, px - b[3]), math.max(b[2] - py, 0, py - b[4])
	return math.sqrt(dx * dx + dy * dy)
end
-- the gap between two boxes, 0 when they touch or overlap
local function boxGap(a: { number }, b: { number }): number
	local dx = math.max(b[1] - a[3], a[1] - b[3], 0)
	local dy = math.max(b[2] - a[4], a[2] - b[4], 0)
	return math.max(dx, dy)
end

test("Hina's spot under the line clears both monitors, both waiting spots, the deck, the lane and the LED wall", function()
	for side in B.Wait do
		local spot = Aside.standAt(B, side, true)
		local me = body(spot)
		local what = "side " .. side
		for i, m in B.Monitors do
			truthy(toBox(m[1], m[2], me) - B.MonitorReach >= 0, what .. ": monitor " .. i)
		end
		for i, w in B.Wait do
			truthy(boxGap(me, body(w)) > 0, what .. ": waiting spot " .. i)
		end
		truthy(boxGap(me, body(B.Deck)) > 0, what .. ": the deck")
		-- on the back line, which Kit's clearances measure against the lane and the LED wall
		eq(spot[1], B.Back, what .. ": on the back line")
		eq(spot[2], B.Wait[side][2], what .. ": behind the free side's waiting spot")
		truthy(B.Clearance.backLane >= 0, what .. ": the lane")
		truthy(B.Clearance.back >= 0, what .. ": the LED wall")
	end
end)

local function same(a: { number }, b: { number }): boolean
	return a[1] == b[1] and a[2] == b[2]
end

test("the walk to a waiting spot is the back line's four points; to the spot on it, three; back is the reverse", function()
	local wait = B.Wait[1]
	local toWait = Aside.route(B, wait, true)
	eq(#toWait, 4, "four points to the waiting spot")
	truthy(same(toWait[1], B.Deck), "from the deck")
	truthy(same(toWait[2], { B.Back, B.Deck[2] }), "the back line at the deck")
	truthy(same(toWait[3], { B.Back, wait[2] }), "the back line at the spot")
	truthy(same(toWait[4], wait), "the spot")
	local spot = Aside.spot(B, 2)
	local there, back = Aside.route(B, spot, true), Aside.route(B, spot, false)
	eq(#there, 3, "three points to the spot on the back line")
	truthy(same(there[3], spot), "ends at the spot")
	eq(#back, 3, "three back")
	for i = 1, 3 do
		truthy(same(back[i], there[4 - i]), "reversed at " .. i)
	end
end)

-- each booth-bound trip in turn takes a side as ClubLifeB2BLoop's startTrips does: its own when free, else the other
-- (GuestSet.freeSide over the sides held), the booth's slots counted through heldSlots with aside left out
local function tripSides(slots: { Aside.Slot }, aside: number?, wants: { number }): { number? }
	local pending: { number } = {}
	local got: { number? } = {}
	for i, want in wants do
		local side = GuestSet.freeSide(Rules.heldSides(Aside.heldSlots(slots, aside), pending), want, #B.Wait)
		got[i] = side
		if side ~= nil then
			table.insert(pending, side)
		end
	end
	return got
end

test("heldSlots: nothing left out with none aside; the aside DJ's slot left out, the rest kept", function()
	local slots: { Aside.Slot } = { 1, 2, Kit.ClubLife.Client.DjDeck }
	local all = Aside.heldSlots(slots, nil)
	eq(#all, 3, "none aside: every slot")
	local held = Rules.heldSides(Aside.heldSlots(slots, 1), {})
	eq(held[1], nil, "the aside DJ's side is free")
	eq(held[2], true, "another DJ's side stays held")
end)

test("handed and the event: both B2B DJs get trips, to B.Wait[1] and B.Wait[2], while Hina is aside", function()
	for side in B.Wait do
		local got = tripSides({ side }, 1, { 1, 2 })
		eq(got[1], 1, "Hina aside behind side " .. side .. ": the first B2B DJ to B.Wait[1]")
		eq(got[2], 2, "Hina aside behind side " .. side .. ": the second B2B DJ to B.Wait[2]")
	end
end)

test("under the chip alone Hina's waiting spot stays held, as before the line (one B2B side, then none)", function()
	local got = tripSides({ 1 }, nil, { 1, 2 })
	eq(got[1], 2, "the first takes the other side")
	eq(got[2], nil, "the second finds none")
end)

test("a guest set during a held turn: its DJ gets the free side's waiting spot and waits until Hina is back", function()
	for side in B.Wait do
		local got = tripSides({ side }, 1, { side })
		eq(got[1], side, "the guest on the waiting spot in front of Hina's spot (side " .. side .. ")")
	end
	eq(Aside.guestWaits(true, true), true, "handed: the guest waits")
	eq(Aside.guestWaits(false, true), true, "released, Hina on her way back: the guest still waits")
	eq(Aside.guestWaits(false, false), false, "Hina back on the deck: the guest takes it")
	eq(Aside.guestWaits(true, false), true, "handed before Hina has stepped aside: the guest waits")
end)

test("a guest set during a held turn clears nothing: the turn runs on, Hina aside", function()
	local rule = Aside.rule({ handed = true, chip = false, eventOn = false, guestOn = true, hina = true })
	eq(rule.clear, false, "nothing cleared")
	eq(rule.aside, true, "Hina stays aside, the rotation paused")
	eq(rule.line, true, "the line's hold: Hina at her spot, silent")
	eq(rule.open, false, "the chip closed while the guest holds the booth")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
