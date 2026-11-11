--!strict
-- ECLIPSE's player deck in the club (brief 61 item 44; 6c-design.md decision 13; the seam is ClubDeck's, ClubLife's
-- modules keep no state of their own: the deck's state is on the club's Configuration, the walk's on S). State in the
-- venue's ClubLifeState, S first in every call.
--
--   ClubLifeDeck.step(S) -> boolean
--       -- each Tick, from the B2B's controller: publishes whether the deck may be taken (not in the event, not while a
--       -- guest set holds the booth, and Hina in it), takes it back from a player when it may not be (the shift server sees
--       -- the holder gone and clocks the player out), and steps Hina aside while a player holds it: she walks off the deck
--       -- by the back line to the waiting spot by the free player and hypes there (the DjHype role), and walks back, primary
--       -- again, once it is let go. Returns whether the rotation pauses: a player holds the deck, or Hina is still on her
--       -- way back to it. The rotation resumes from now, with nothing owed for the time held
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

type DeckNames = typeof(require(ReplicatedStorage.DalbitClub.ClubDeckNames))

local Shared = ReplicatedStorage:WaitForChild(N.Module.DalbitClub)
local Names = require(Shared:WaitForChild(N.Module.ClubDeckNames)) :: DeckNames
local C = D.Kit.ClubLife
local CL = C.Client
local B = C.B2B
local PRIMARY, HYPE, DECK = CL.DjPrimary, CL.DjHype, CL.DjDeck

type S = State.State

local ClubLifeDeck = {}

-- the points of a walk between the deck and a waiting spot by the back line (B2B's sidestep route), from the deck to
-- the spot or the reverse
local function route(S: S, spot: { number }, toSpot: boolean): { Vector3 }
	local deck = B.Deck
	local pts = {
		S.geo.djSpot(deck),
		S.geo.djSpot({ B.Back, deck[2] }),
		S.geo.djSpot({ B.Back, spot[2] }),
		S.geo.djSpot(spot),
	}
	if not toSpot then
		local reversed: { Vector3 } = {}
		for i = #pts, 1, -1 do
			table.insert(reversed, pts[i])
		end
		return reversed
	end
	return pts
end

-- Hina off the deck to the free waiting spot, hyping there
local function stepAside(S: S, hina: State.Npc)
	local side = Booth.freeSide(S)
	local spot = B.Wait[side]
	Dj.setRole(hina, HYPE)
	hina.slot = side
	Dj.djWalk(S, hina, route(S, spot, true), S.geo.boothFacing)
	S.deckAside = true
	S.deckWalking = false
end

-- Hina back to the deck from the spot she stands at, primary again
local function stepBack(S: S, hina: State.Npc)
	local spot = B.Wait[hina.slot]
	if spot == nil then
		spot = B.Wait[Booth.freeSide(S)]
	end
	hina.slot = DECK
	Dj.djWalk(S, hina, route(S, spot, false), S.geo.boothFacing)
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

local function reconcile(S: S, held: boolean)
	if held == S.deckAside or S.deckWalking then
		return
	end
	local hina = S.djs[S.primary]
	if hina == nil or hina.moving then
		return
	end
	S.deckWalking = true
	task.spawn(if held then stepAside else stepBack, S, hina)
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
	local open = not S.eventOn and not Booth.guestOn(S) and S.djs[S.primary] ~= nil
	deck.setOpen(open)
	if not open and deck.held() then
		deck.clear()
		if Rules.firstTime(S.warned, N.Warn.DeckTaken) then
			warn(
				"ClubLifeDeck: the booth is needed (the event or a guest set), so the player at the deck is sent off it"
			)
		end
	end
	dropOnHype(S, deck)
	local held = deck.held()
	reconcile(S, held)
	return held or S.deckAside or S.deckWalking
end

return table.freeze(ClubLifeDeck)
