--!strict
-- MixLineHolds: who holds the decks and how they are locked, as a projection of the line (brief 61 item 174, the state audit's
-- finding 6). Pure Luau, no Roblox API; requires MixLineData and MixNames. The server applies the whole projection after every
-- change (MixDecks' apply sets what differs), so no handover outcome has to remember to lock or unlock anything.
-- One rule over the line's turn, its incoming turn, the handover and the cap:
--   no turn                    nobody owns a deck, nobody is locked (the house, or nobody called yet)
--   a turn, no incoming DJ     the turn's DJ owns both decks; with a guest dealt a deck (deal), the guest owns that deck and the
--                              DJ the other. While a handover goes on the pair is locked Idle (MixNames.Lock), and once the turn
--                              is MixLineData.capSeconds old they are cap locked too (transport and loop-in)
--   an incoming DJ took over   the incoming DJ owns both decks and the turn's pair is locked ReadOnly
--   MixLineHolds.decksOf(line, now) -> Holds
--   MixLineHolds.deal(line, guest, deck)   the glue records the deck the turn's guest holds as they join (the one the held-deck
--       rule does not pick then); nothing for a player who is not the turn's guest
--   MixLineHolds.guestDeck(line) -> string?   the deck the turn's guest was dealt, nil with no guest or none dealt
-- Types: Holds. ModuleScript at ReplicatedStorage.DalbitMix.MixLineHolds. Tested by tests/mix_line_holds.luau.
local MixLineData = require("./MixLineData")
local MixNames = require("./MixNames")

type Line = MixLineData.Line

export type Holds = {
	owners: { [MixNames.DeckId]: number }, -- by MixNames.Deck id: the player who owns that deck (absent: nobody)
	locked: { [number]: MixNames.LockName },
	capLocked: { [number]: boolean },
}

local Deck, Lock = MixNames.Deck, MixNames.Lock

local MixLineHolds = {}

function MixLineHolds.deal(line: Line, guest: number, deck: MixNames.DeckId)
	local t = line.turn
	if t ~= nil and t.guest == guest then
		t.dealt = { guest = guest, deck = deck }
	end
end

function MixLineHolds.guestDeck(line: Line): MixNames.DeckId?
	local t = line.turn
	local dealt = if t ~= nil then t.dealt else nil
	if t == nil or dealt == nil or t.guest ~= dealt.guest then
		return nil
	end
	return dealt.deck
end

local function other(deck: MixNames.DeckId): MixNames.DeckId
	return if deck == Deck.A then Deck.B else Deck.A
end

function MixLineHolds.decksOf(line: Line, now: number): Holds
	local holds: Holds = { owners = {}, locked = {}, capLocked = {} }
	local t = line.turn
	if t == nil then
		return holds
	end
	local pair: { number } = { t.dj }
	if t.guest ~= nil then
		table.insert(pair, t.guest)
	end
	local incoming = line.incoming
	if incoming ~= nil then
		holds.owners[Deck.A], holds.owners[Deck.B] = incoming.dj, incoming.dj
		for _, id in pair do
			holds.locked[id] = Lock.ReadOnly
		end
		return holds
	end
	local guestDeck = MixLineHolds.guestDeck(line)
	if guestDeck ~= nil and t.guest ~= nil then
		holds.owners[guestDeck], holds.owners[other(guestDeck)] = t.guest, t.dj
	else
		holds.owners[Deck.A], holds.owners[Deck.B] = t.dj, t.dj
	end
	if t.handover then
		local capped = now - t.startedAt >= MixLineData.capSeconds(line)
		for _, id in pair do
			holds.locked[id] = Lock.Idle
			if capped then
				holds.capLocked[id] = true
			end
		end
	end
	return holds
end

return table.freeze(MixLineHolds)
