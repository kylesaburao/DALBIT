--!strict
-- ECLIPSE's booth while a player DJ holds its decks (brief 61 items 44, 146.3 and 190): the rules ClubLifeDeck applies each
-- Tick, and where Hina stands aside. Pure Luau, no Roblox API and no module state; the booth's values (Kit.ClubLife.B2B) are
-- passed in, so the offline test (studio/club/tests/clublifeaside.luau) drives it over the real Kit and Plan.
-- There are two holds: the line's (handed: DalbitSound's SoundSync Handed_<the club's zone> is true, ClubLifeHold.handed) and
-- the EclipseDj chip's (chip: ClubDeck's held(), until E5 retires the chip).
--   ClubLifeAside.rule(input) -> Rule
--       input: handed, chip, eventOn (the club's event), guestOn (a guest set holds the booth), hina (Hina is in the booth);
--       Rule: open   the chip may be taken: not the event, not a guest set, and Hina in the booth (the line changes nothing);
--             clear  the chip's player is sent off: the chip held while it may not be. Nothing here ends a line player's
--                    turn, event or not (item 146.3: the player finishes their turn; the guest DJs wait);
--             aside  Hina stands aside and the B2B rotation pauses: the line's hold, or the chip held and not sent off;
--             line   the line's hold (item 190): Hina stands at spot (below) and animates only (no spoken lines from her or
--                    any DJ), the music is read off the deck on air, and an event's end leaves the booth to the release.
--                    Under the chip alone she stands at her free side's waiting spot and speaks, as before the line
--   ClubLifeAside.standAt(B, side, line) -> { number }
--       where Hina stands aside, plan (x, y): ClubLifeAside.spot under the line's hold, else B.Wait[side]
--   ClubLifeAside.spot(B, side) -> { number }
--       her spot beside the booth under the line's hold (item 190.1; the director's ruling): the back line behind the free
--       side's waiting spot, { B.Back, B.Wait[side][2] }. It clears both booth monitors, both waiting spots (the event's two
--       guest DJs wait there, item 190.3), the deck, the lane and the LED wall (Kit's B2B.Clearance: back, backLane). It is
--       the north waiting DJ's load stand-aside point when the free side is north (ClubLifeB2BLoop), which never fires while
--       handed: the deck on air has no NextStart
--   ClubLifeAside.route(B, spot, toSpot) -> { { number } }
--       the plan points of a walk between the deck and a spot by the back line: B.Deck, the back line at the deck's y, the
--       back line at the spot's y, the spot, each point that equals the one before it left out; reversed when not toSpot
--   ClubLifeAside.heldSlots(slots, aside) -> { Slot }
--       the booth's DJs' slots (S.djs' order) that count toward the waiting spots held (ClubLifeRules.heldSides), with the slot
--       of the DJ at index aside left out: Hina standing aside for the line's hold (nil with none), who stands at her spot on
--       the back line and not on the waiting spot her slot names, so both waiting spots stay free for the event's B2B DJs or a
--       guest set's DJ (item 190.3). Under the chip alone nothing is left out
--   ClubLifeAside.guestWaits(handed, away) -> boolean
--       whether a guest set's DJ in the booth waits at its waiting spot rather than take the deck (item 192.2): while the
--       line holds the decks (handed), and until Hina is back on the deck after the release (away: she is aside for the
--       line's hold, or walking back from it). The guest takes the deck from her then. Nothing under the chip alone waits
-- Types: Booth (Kit.ClubLife.B2B's fields read here), Input, Rule, Slot (ClubLifeRules.Slot).
-- Mirror of studio/club/ClubLifeAside.luau in the project folder.
local Rules = require("./ClubLifeRules")

export type Slot = Rules.Slot
export type Booth = { Deck: { number }, Wait: { { number } }, Back: number }
export type Input = { handed: boolean, chip: boolean, eventOn: boolean, guestOn: boolean, hina: boolean }
export type Rule = { open: boolean, clear: boolean, aside: boolean, line: boolean }

local ClubLifeAside = {}

function ClubLifeAside.rule(input: Input): Rule
	local open = not input.eventOn and not input.guestOn and input.hina
	local clear = not open and input.chip
	return {
		open = open,
		clear = clear,
		aside = input.handed or (input.chip and not clear),
		line = input.handed,
	}
end

function ClubLifeAside.spot(B: Booth, side: number): { number }
	return { B.Back, B.Wait[side][2] }
end

function ClubLifeAside.standAt(B: Booth, side: number, line: boolean): { number }
	return if line then ClubLifeAside.spot(B, side) else B.Wait[side]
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
