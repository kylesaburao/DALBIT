--!strict
-- ECLIPSE's player deck in the club (brief 61 item 44; 6c-design.md decision 13; the seam is ClubDeck's, ClubLife's
-- modules keep no state of their own: the deck's state is on the club's Configuration, the walk's on S). State in the
-- venue's ClubLifeState, S first in every call.
--
--   ClubLifeDeck.step(S) -> boolean
--       -- each Tick, from the B2B's controller (and at once on a change of the line's hand, ClubLifeHold.start), by
--       -- ClubLifeAside.rule over the two holds (the line's, ClubLifeHold.handed; the EclipseDj chip's, ClubDeck's held()):
--       -- publishes whether the chip may be taken (not in the event, not while a guest set holds the booth, and Hina in
--       -- it), takes the chip back from a player when it may not be (the shift server sees the holder gone and clocks the
--       -- player out; a line player's turn is never ended here: the event's guest DJs, or a guest set's DJ, wait at
--       -- B2B.Wait), and steps Hina aside while a player holds the decks: she walks off the deck by the back line to where
--       -- she stands aside (ClubLifeAside.standAt: her spot beside the booth under the line's hold, marked aside so her DjSlot reads
--       -- DjWalking, the mark kept until she is back on the deck; the waiting spot by the free player under the chip) and
--       -- hypes there (the DjHype role), and walks back, primary again, once it is let go. Returns whether the rotation
--       -- pauses: a player holds the decks, or Hina is still on her way back to the deck. The rotation resumes from now,
--       -- with nothing owed for the time held
--   ClubLifeDeck.lineAway(S) -> boolean
--       -- whether Hina is away from the deck for the line's hold: on her way to her spot beside the booth, at it, or on
--       -- her way back after the release (her aside mark, set as she steps aside under the line's hold and cleared once
--       -- she is back on the deck). A guest set's DJ waits for her (ClubLifeAside.guestWaits), and the waiting spot her
--       -- slot names counts as free meanwhile (ClubLifeAside.heldSlots)
-- Mirror of studio/club/ClubLifeDeck.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")
local Booth = require("./ClubLifeBooth")
local Music = require("./ClubLifeMusic")
local Dj = require("./ClubLifeDj")
local ClubDeck = require("./ClubDeck")
local Aside = require("./ClubLifeAside")
local Hold = require("./ClubLifeHold")

type DeckNames = typeof(require(ReplicatedStorage.DalbitClub.ClubDeckNames))

local Shared = ReplicatedStorage:WaitForChild(N.Module.DalbitClub)
local Names = require(Shared:WaitForChild(N.Module.ClubDeckNames)) :: DeckNames
local C = D.Kit.ClubLife
local CL = C.Client
local B = C.B2B
local PRIMARY, HYPE, DECK = CL.DjPrimary, CL.DjHype, CL.DjDeck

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

-- Hina off the deck to where she stands aside by the free player (line: the line's hold), hyping there
local function stepAside(S: S, hina: State.Npc, line: boolean)
	local side = Booth.freeSide(S)
	Dj.setRole(hina, HYPE)
	hina.slot = side
	hina.aside = if line then true else nil
	Dj.djWalk(S, hina, route(S, Aside.standAt(B, side, line), true), S.geo.boothFacing)
	S.deckAside = true
	S.deckWalking = false
end

-- Hina back to the deck from the spot she stands at, primary again
local function stepBack(S: S, hina: State.Npc)
	local side = if B.Wait[hina.slot] ~= nil then hina.slot else Booth.freeSide(S)
	local line = hina.aside == true
	local spot = Aside.standAt(B, side, line)
	hina.slot = DECK
	Dj.djWalk(S, hina, route(S, spot, false), S.geo.boothFacing)
	if line then
		-- the line's mark kept through the walk back, so a waiting guest set's DJ takes the deck from her only once she is on it
		hina.aside = nil
		Dj.showSlot(hina)
	end
	Dj.setRole(hina, PRIMARY)
	S.deckAside = false
	S.deckWalking = false
end

-- a player DJ's HYPE brings the dancers' drop moment: the club's own drop signal, fired here (its owner), for the track
-- playing at the place it has reached
local function dropOnHype(S: S, deck: ClubDeck.Deck)
	local at = deck.hypeAt()
	if at == nil or at == S.deckHypeAt then
		return
	end
	S.deckHypeAt = at
	local p = Music.playing(S)
	if p ~= nil then
		S.dropSignal:Fire({ track = p.key, kind = D.ClubCues.KIND.drop, time = p.pos, peak = true })
	end
end

local function reconcile(S: S, held: boolean, line: boolean)
	if held == S.deckAside or S.deckWalking then
		return
	end
	local hina = S.djs[S.primary]
	if hina == nil or hina.moving then
		return
	end
	S.deckWalking = true
	if held then
		task.spawn(stepAside, S, hina, line)
	else
		task.spawn(stepBack, S, hina)
	end
end

-- the venue's deck seam, made on first use over the club's Configuration
local function deckOf(S: S): ClubDeck.Deck
	local made = S.deck
	if made ~= nil then
		return made
	end
	local config = S.config
	local deck = ClubDeck.new(Names, {
		get = function(name: string): unknown
			return config:GetAttribute(name)
		end,
		set = function(name: string, value: unknown)
			config:SetAttribute(name, value)
		end,
	})
	S.deck = deck
	S.deckHypeAt = deck.hypeAt() or 0 -- a HYPE before this club started is not answered
	return deck
end

function ClubLifeDeck.step(S: S): boolean
	local deck = deckOf(S)
	local rule = Aside.rule({
		handed = Hold.handed(S),
		chip = deck.held(),
		eventOn = S.eventOn,
		guestOn = Booth.guestOn(S),
		hina = S.djs[S.primary] ~= nil,
	})
	deck.setOpen(rule.open)
	if rule.clear then
		deck.clear()
		if Rules.firstTime(S.warned, N.Warn.DeckTaken) then
			warn(
				"ClubLifeDeck: the booth is needed (the event or a guest set), so the player at the deck is sent off it"
			)
		end
	end
	dropOnHype(S, deck)
	reconcile(S, rule.aside, rule.line)
	return rule.aside or S.deckAside or S.deckWalking
end

function ClubLifeDeck.lineAway(S: S): boolean
	local hina = S.djs[S.primary]
	return hina ~= nil and hina.aside == true and (S.deckAside or S.deckWalking)
end

return table.freeze(ClubLifeDeck)
