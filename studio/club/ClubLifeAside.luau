--!strict
-- ECLIPSE's booth while a player DJ holds its decks (brief 61 items 44, 146.3 and 190): the rules ClubLifeDeck applies each
-- Tick, and where Hina stands aside. Pure Luau, no Roblox API and no module state; the booth's values (Kit.ClubLife.B2B) are
-- passed in, so the offline test (studio/club/tests/clublifeaside.luau) drives it over the real Kit and Plan.
-- The one hold is the DJ line's: handed, DalbitSound's SoundSync Handed_<the club's zone> is true (ClubLifeHold.handed).
-- Nothing else moves Hina off the deck or brings her back: an event or a guest set starting during a held turn clears
-- nothing and ends no turn (item 146.3: the player finishes their turn; the event's B2B DJs, or a guest set's DJ, wait at
-- B2B.Wait, heldSlots and guestWaits below).
--   ClubLifeAside.hold(input) -> Hold
--       input: handed (the line's hold), aside (Hina stands aside for it, S.deckAside), walking (her walk to or from her
--       spot is under way, S.deckWalking), ready (she is in the booth and not already moving);
--       Hold: move   ClubLifeAside.Move.Aside when handed and she is not aside (she walks to her spot, below, and animates
--                    only: no spoken lines from her or any DJ), Move.Back when not handed and she is aside (she walks back
--                    to the deck, primary again); nil while she walks, is not ready, or stands where the hold puts her;
--             paused whether the B2B rotation pauses: handed, aside or walking (she is still on her way back to the deck)
--   ClubLifeAside.spot(B, side) -> { number }
--       where Hina stands aside, plan (x, y): her spot beside the booth under the line's hold (item 190.1; the director's
--       ruling): the back line behind the free side's waiting spot, { B.Back, B.Wait[side][2] }. It clears both booth
--       monitors, both waiting spots (the event's two guest DJs wait there, item 190.3), the deck, the lane and the LED
--       wall (Kit's B2B.Clearance: back, backLane). It is the north waiting DJ's load stand-aside point when the free side
--       is north (ClubLifeB2BLoop), which never fires while handed: the deck on air has no NextStart
--   ClubLifeAside.route(B, spot, toSpot) -> { { number } }
--       the plan points of a walk between the deck and a spot by the back line: B.Deck, the back line at the deck's y, the
--       back line at the spot's y, the spot, each point that equals the one before it left out; reversed when not toSpot
--   ClubLifeAside.heldSlots(slots, aside) -> { Slot }
--       the booth's DJs' slots (S.djs' order) that count toward the waiting spots held (ClubLifeRules.heldSides), with the slot
--       of the DJ at index aside left out: Hina standing aside for the line's hold (nil with none), who stands at her spot on
--       the back line and not on the waiting spot her slot names, so both waiting spots stay free for the event's B2B DJs or a
--       guest set's DJ (item 190.3)
--   ClubLifeAside.guestWaits(handed, away) -> boolean
--       whether a guest set's DJ in the booth waits at its waiting spot rather than take the deck (item 192.2): while the
--       line holds the decks (handed), and until Hina is back on the deck after the release (away: she is aside for the
--       line's hold, or walking back from it). The guest takes the deck from her then
-- Types: Booth (Kit.ClubLife.B2B's fields read here), Input, Hold, Slot (ClubLifeRules.Slot).
-- Mirror of studio/club/ClubLifeAside.luau in the project folder.
local Rules = require("./ClubLifeRules")

export type Slot = Rules.Slot
export type Booth = { Deck: { number }, Wait: { { number } }, Back: number }
export type Input = { handed: boolean, aside: boolean, walking: boolean, ready: boolean }
export type Hold = { move: string?, paused: boolean }

local ClubLifeAside = {}

-- Hold.move's values
ClubLifeAside.Move = table.freeze({ Aside = "Aside", Back = "Back" })

function ClubLifeAside.hold(input: Input): Hold
	local move: string? = nil
	if input.ready and not input.walking and input.handed ~= input.aside then
		move = if input.handed then ClubLifeAside.Move.Aside else ClubLifeAside.Move.Back
	end
	return { move = move, paused = input.handed or input.aside or input.walking }
end

function ClubLifeAside.spot(B: Booth, side: number): { number }
	return { B.Back, B.Wait[side][2] }
end

local function same(a: { number }, b: { number }): boolean
	return a[1] == b[1] and a[2] == b[2]
end

function ClubLifeAside.route(B: Booth, spot: { number }, toSpot: boolean): { { number } }
	local deck = B.Deck
	local pts: { { number } } = {}
	for _, p in { deck, { B.Back, deck[2] }, { B.Back, spot[2] }, spot } do
		if #pts == 0 or not same(pts[#pts], p) then
			table.insert(pts, p)
		end
	end
	if toSpot then
		return pts
	end
	local reversed: { { number } } = {}
	for i = #pts, 1, -1 do
		table.insert(reversed, pts[i])
	end
	return reversed
end

function ClubLifeAside.heldSlots(slots: { Slot }, aside: number?): { Slot }
	local held: { Slot } = {}
	for i, slot in slots do
		if i ~= aside then
			table.insert(held, slot)
		end
	end
	return held
end

function ClubLifeAside.guestWaits(handed: boolean, away: boolean): boolean
	return handed or away
end

return table.freeze(ClubLifeAside)
