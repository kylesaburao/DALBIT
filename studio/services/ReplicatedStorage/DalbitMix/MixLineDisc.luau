--!strict
-- MixLineDisc: the DJ LINE disc's rules (brief 61 item 159; docs/detail-notes/61/dj-workflow.md section 2): who has the disc, which
-- line events mark it pending (its ring) until the player opens its panel, and which events still show a card of their own. Pure
-- Luau, no Roblox API; requires MixLineData, MixLineNames, MixLineView (types) and MixNames. Nothing is kept: the caller holds the
-- times.
--   MixLineDisc.shown(inArea, state) -> boolean   the disc shows to a player in a music area with a DJ line who is not on its
--       decks: state is the player's MixNames.LineState name (nil for a stranger); OnDecks (the DJ, and an incoming DJ who took the
--       decks), Guest (a B2B guest) and HandingOver (the outgoing DJ, read-only) use the DJ panel instead. The server publishes
--       it as Kit.DjLine.MusicAreaAttribute, the disc's Kit.Display.EdgePresence attribute.
--   MixLineDisc.onDecks(state) -> boolean   the state holds a deck (OnDecks, Guest, HandingOver)
--   MixLineDisc.marks(line, events) -> { number }   the players whose disc these line events mark (the server stamps each with the
--       time, MixLineNames.PanelMine.MarkAt), from the line after the events:
--         VoteStarted, VotePassed, VoteFailed for want of yes votes (Reason.TooFew: the result shows) -> everyone in the hall but the
--             DJ and guest (who have no disc)
--         CallUp, Missed -> that player; Dropped for a second miss or out of the hall -> that player (LEFT THE DJ LINE)
--         InviteSent -> the guest invited
--         TurnEnd -> the DJ and guest, unless the turn rolls over (carryOn: the DJ carries on)
--       The player's own presses (join, leave, a ballot, accept, decline) mark nobody: they saw it happen.
--   MixLineDisc.pending(markAt, seenAt, isOpen) -> boolean   the ring: a mark newer than the last time the player saw the panel,
--       while it is shut. seenAt is the server time the panel last opened or closed (nil: never), so a mark that lands while it is
--       open is seen with it, and opening clears every mark.
--   MixLineDisc.seen(seenAt, now) -> number   the new seenAt at an open or a close: now, never earlier than before
--   MixLineDisc.cards(mine, turnResult, turnResultEndsAt, now) -> { string }   the Card names that show as cards on their own,
--       in order: CallUp while the player's call-up runs (TAKE THE DECKS), TurnEnd while their own turn's result or set word
--       shows. Every other event shows only as the ring.
-- Names: Card (CallUp, TurnEnd).
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineDisc. Tested by tests/mix_line_disc.luau.
local MixLineData = require("./MixLineData")
local MixLineNames = require("./MixLineNames")
local MixLineView = require("./MixLineView")
local MixNames = require("./MixNames")

type Line = MixLineData.Line
type Event = MixLineData.Event

local Kind, Reason = MixLineNames.Kind, MixLineNames.Reason
local LineState = MixNames.LineState
local Card = table.freeze({ CallUp = "CallUp", TurnEnd = "TurnEnd" })

-- the Dropped reasons the player is told of (LEFT THE DJ LINE); a bar's drop comes with the turn's end
local TOLD_DROPS: { [string]: boolean } = table.freeze({ [Reason.Missed] = true, [Reason.OutOfHall] = true })

local MixLineDisc = {}
MixLineDisc.Card = Card

-- the line states that hold a deck, so use the DJ panel
function MixLineDisc.onDecks(state: string?): boolean
	return state == LineState.OnDecks or state == LineState.Guest or state == LineState.HandingOver
end

function MixLineDisc.shown(inArea: boolean, state: string?): boolean
	return inArea and not MixLineDisc.onDecks(state)
end

local function add(ids: { number }, seen: { [number]: boolean }, id: number?)
	if id ~= nil and not seen[id] then
		seen[id] = true
		table.insert(ids, id)
	end
end

local function addHall(line: Line, ids: { number }, seen: { [number]: boolean })
	for id in line.hall do
		if not MixLineData.isPair(line, id) then
			add(ids, seen, id)
		end
	end
end

-- a drop the player is told of: a second miss or the hall left too long
local function isToldDrop(event: Event): boolean
	return event.kind == Kind.Dropped and event.reason ~= nil and TOLD_DROPS[event.reason] == true
end

function MixLineDisc.marks(line: Line, events: { Event }): { number }
	local ids: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, event in events do
		local kind = event.kind
		if
			kind == Kind.VoteStarted
			or kind == Kind.VotePassed
			or (kind == Kind.VoteFailed and event.reason == Reason.TooFew)
		then
			addHall(line, ids, seen)
		elseif kind == Kind.CallUp or kind == Kind.Missed or isToldDrop(event) then
			add(ids, seen, event.id)
		elseif kind == Kind.InviteSent then
			add(ids, seen, event.other)
		elseif kind == Kind.TurnEnd and event.carryOn ~= true then
			add(ids, seen, event.id)
			add(ids, seen, event.other)
		end
	end
	return ids
end

function MixLineDisc.pending(markAt: number?, seenAt: number?, isOpen: boolean): boolean
	if isOpen or markAt == nil then
		return false
	end
	return seenAt == nil or markAt > seenAt
end

function MixLineDisc.seen(seenAt: number?, now: number): number
	if seenAt ~= nil and seenAt > now then
		return seenAt
	end
	return now
end

local function running(endsAt: number?, now: number): boolean
	return endsAt ~= nil and now < endsAt
end

function MixLineDisc.cards(
	mine: MixLineView.Mine,
	turnResult: string?,
	turnResultEndsAt: number?,
	now: number
): { string }
	local cards: { string } = {}
	if mine.state == LineState.CalledUp and running(mine.calledEndsAt, now) then
		table.insert(cards, Card.CallUp)
	end
	local result = turnResult ~= nil and running(turnResultEndsAt, now)
	local setWord = mine.setWord ~= nil and running(mine.setWordEndsAt, now)
	if result or setWord then
		table.insert(cards, Card.TurnEnd)
	end
	return cards
end

return table.freeze(MixLineDisc)
