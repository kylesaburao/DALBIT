--!strict
-- ECLIPSE's booth while the DJ line holds its decks (brief 61 items 146.3, 190 and 192.2): Hina steps aside for the player DJ
-- and back. ClubLife's modules keep no state of their own: the walk's is on S, the venue's ClubLifeState, S first in every
-- call.
--
--   ClubLifeDeck.step(S) -> boolean
--       -- each Tick, from the B2B's controller (and at once on a change of the line's hand, ClubLifeHold.start), by
--       -- ClubLifeAside.hold over the one hold, the line's (ClubLifeHold.handed: DalbitSound's SoundSync Handed_<zone>),
--       -- and Hina's own walk: while a player holds the decks she walks off the deck by the back line to her spot beside
--       -- the booth (ClubLifeAside.spot), marked aside so her DjSlot reads DjWalking (the mark kept until she is back on
--       -- the deck), and animates there (the DjHype role); once the hold is let go she walks back, primary again. Nothing
--       -- here ends a player's turn: an event's guest DJs, or a guest set's DJ, wait at B2B.Wait. Returns whether the
--       -- rotation pauses: a player holds the decks, or Hina is still away or on her way back. The rotation resumes from
--       -- now, with nothing owed for the time held
--   ClubLifeDeck.lineAway(S) -> boolean
--       -- whether Hina is away from the deck for the line's hold: on her way to her spot beside the booth, at it, or on
--       -- her way back after the release (her aside mark, set as she steps aside and cleared once she is back on the
--       -- deck). A guest set's DJ waits for her (ClubLifeAside.guestWaits), and the waiting spot her slot names counts as
--       -- free meanwhile (ClubLifeAside.heldSlots)
-- Mirror of studio/club/ClubLifeDeck.luau in the project folder.
local D = require("./ClubLifeDeps")
local State = require("./ClubLifeState")
local Booth = require("./ClubLifeBooth")
local Dj = require("./ClubLifeDj")
local Aside = require("./ClubLifeAside")
local Hold = require("./ClubLifeHold")

local C = D.Kit.ClubLife
local CL = C.Client
local B = C.B2B
local PRIMARY, HYPE, DECK = CL.DjPrimary, CL.DjHype, CL.DjDeck
local MOVE = Aside.Move

type S = State.State

local ClubLifeDeck = {}

-- the points of a walk between the deck and where Hina stands aside by the back line (B2B's sidestep route,
-- ClubLifeAside.route), from the deck to the spot or the reverse
local function route(S: S, spot: { number }, toSpot: boolean): { Vector3 }
	local pts: { Vector3 } = {}
	for _, p in Aside.route(B, spot, toSpot) do
		table.insert(pts, S.geo.djSpot(p))
	end
	return pts
end

-- Hina off the deck to her spot beside the booth behind the free side, hyping there
local function stepAside(S: S, hina: State.Npc)
	local side = Booth.freeSide(S)
	Dj.setRole(hina, HYPE)
	hina.slot = side
	hina.aside = true
	Dj.djWalk(S, hina, route(S, Aside.spot(B, side), true), S.geo.boothFacing)
	S.deckAside = true
	S.deckWalking = false
end

-- Hina back to the deck from the spot she stands at, primary again
local function stepBack(S: S, hina: State.Npc)
	local side = if B.Wait[hina.slot] ~= nil then hina.slot else Booth.freeSide(S)
	hina.slot = DECK
	Dj.djWalk(S, hina, route(S, Aside.spot(B, side), false), S.geo.boothFacing)
	-- the aside mark kept through the walk back, so a waiting guest set's DJ takes the deck from her only once she is on it
	hina.aside = nil
	Dj.showSlot(hina)
	Dj.setRole(hina, PRIMARY)
	S.deckAside = false
	S.deckWalking = false
end

function ClubLifeDeck.step(S: S): boolean
	local hina = S.djs[S.primary]
	local hold = Aside.hold({
		handed = Hold.handed(S),
		aside = S.deckAside,
		walking = S.deckWalking,
		ready = hina ~= nil and not hina.moving,
	})
	if hina ~= nil and hold.move ~= nil then
		S.deckWalking = true
		if hold.move == MOVE.Aside then
			task.spawn(stepAside, S, hina)
		else
			task.spawn(stepBack, S, hina)
		end
	end
	return hold.paused
end

function ClubLifeDeck.lineAway(S: S): boolean
	local hina = S.djs[S.primary]
	return hina ~= nil and hina.aside == true and (S.deckAside or S.deckWalking)
end

return table.freeze(ClubLifeDeck)
