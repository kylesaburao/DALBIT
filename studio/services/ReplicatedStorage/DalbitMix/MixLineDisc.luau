--!strict
-- MixLineDisc: the DJ LINE disc's rules (brief 61 items 159 and 165; docs/detail-notes/61/dj-workflow.md section 2): who has the
-- disc, which line events mark it pending (its ring) until the player opens its panel, which events show a card of their own, and
-- what hides on a phone while its panel is open. Pure Luau, no Roblox API; requires MixLineData, MixLineNames, MixLineView (types)
-- and MixNames. Nothing is kept: the caller holds the times.
--   MixLineDisc.onDecks(state) -> boolean   the state holds a deck (OnDecks, Guest, HandingOver)
--   MixLineDisc.shown(inArea, state) -> boolean   the disc shows to a player in a music area with a DJ line who is not on its
--       decks: state is the player's MixNames.LineState name (nil for a stranger); OnDecks (the DJ, and an incoming DJ who took the
--       decks), Guest (a B2B guest) and HandingOver (the outgoing DJ, read-only) use the DJ panel instead. The server publishes
--       it as Kit.DjLine.MusicAreaAttribute, the disc's Kit.Display.EdgePresence attribute.
--   MixLineDisc.marks(line, events) -> { Mark }   the players whose disc these line events mark (the server stamps each with the
--       time, MixLineNames.PanelMine.MarkAt, and the mark's endsAt, MarkEndsAt), from the line after the events:
--         VoteStarted -> everyone in the hall but the DJ and guest (who have no disc), until the vote's end
--         VotePassed, VoteFailed for want of yes votes (Reason.TooFew: the result shows) -> the same, until seen
--         CallUp -> that player, until the call's end; InviteSent -> the guest invited, until the invite's end
--         LineClosed naming a player (their call withdrawn by the pause) -> that player's mark lapses at the pause (endsAt is its
--           time), so the ring follows the call's state and stops with the call, not at the call's original end
--         Missed, Dropped for a second miss or out of the hall (LEFT THE DJ LINE) -> that player, until seen
--         TurnEnd -> the DJ and guest, unless the turn rolls over (carryOn: the DJ carries on), until seen
--       A player marked twice in one batch keeps the mark that lasts longer (until seen beats a time); a withdrawn call's lapse
--       replaces what came before it in the batch. The player's own presses
--       (join, leave, a ballot, accept, decline) mark nobody: they saw it happen.
--   MixLineDisc.pending(markAt, markEndsAt, seenAt, isOpen, now) -> boolean   the ring: a mark newer than the last time the player
--       saw the panel, while it is shut and its news has not lapsed (an invite or a call that ran out unseen clears it). seenAt
--       is the server time the panel last opened or closed, or the disc last went (leaving the music area drops unseen news);
--       nil: never. So a mark that lands while the panel is open is seen with it, and opening clears every mark.
--   MixLineDisc.seen(seenAt, now) -> number   the new seenAt at an open, a close or the disc going: now, never earlier than before
--   MixLineDisc.cards(mine, turnResult, turnResultEndsAt, now) -> { string }   the Card names that show as cards on their own,
--       in order: CallUp while the player's call-up runs (TAKE THE DECKS), TurnEnd while their own turn's result or set word
--       shows (the DJ's own turn-end card). Every other event shows only as the ring.
--   MixLineDisc.onTop(card) -> boolean   the card stays on top of any open edge panel: the call-up, for its call (item 165.2)
--   MixLineDisc.phoneHides(isPhone, openDisc, discName) -> boolean   while the DJ LINE panel (discName, Kit.DjLine.EdgeName) is
--       the open edge panel (openDisc, the Kit.Display.EdgeOpenAttribute value) on a phone, the other edge discs, the jump
--       button and RUN hide; the thumbstick stays, so the player can walk (item 165.4)
-- Types: Mark. Names: Card (CallUp, TurnEnd).
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineDisc. Tested by tests/mix_line_disc.luau.
local MixLineData = require("./MixLineData")
local MixLineNames = require("./MixLineNames")
local MixLineView = require("./MixLineView")
local MixNames = require("./MixNames")

type Line = MixLineData.Line
type Event = MixLineData.Event
-- a player's disc mark: endsAt is when its news lapses, nil while it holds until seen
export type Mark = { id: number, endsAt: number? }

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

type Marking = { list: { Mark }, byId: { [number]: Mark } }

-- marks `id` until `endsAt` (nil: until seen); a mark already made keeps the longer of the two
local function add(m: Marking, id: number?, endsAt: number?)
	if id == nil then
		return
	end
	local mark = m.byId[id]
	if mark == nil then
		mark = { id = id, endsAt = endsAt }
		m.byId[id] = mark
		table.insert(m.list, mark)
	elseif mark.endsAt ~= nil and (endsAt == nil or endsAt > mark.endsAt) then
		mark.endsAt = endsAt
	end
end

-- `id`'s mark lapses at `at`, whatever came before it in the batch (a call withdrawn: its news is gone)
local function lapse(m: Marking, id: number, at: number)
	local mark = m.byId[id]
	if mark == nil then
		mark = { id = id, endsAt = at }
		m.byId[id] = mark
		table.insert(m.list, mark)
	else
		mark.endsAt = at
	end
end

local function addHall(line: Line, m: Marking, endsAt: number?)
	for id in line.hall do
		if not MixLineData.isPair(line, id) then
			add(m, id, endsAt)
		end
	end
end

-- a drop the player is told of: a second miss or the hall left too long
local function isToldDrop(event: Event): boolean
	return event.kind == Kind.Dropped and event.reason ~= nil and TOLD_DROPS[event.reason] == true
end

function MixLineDisc.marks(line: Line, events: { Event }): { Mark }
	local m: Marking = { list = {}, byId = {} }
	for _, event in events do
		local kind = event.kind
		if kind == Kind.VoteStarted then
			addHall(line, m, event.expiresAt)
		elseif kind == Kind.VotePassed or (kind == Kind.VoteFailed and event.reason == Reason.TooFew) then
			addHall(line, m, nil)
		elseif kind == Kind.CallUp then
			add(m, event.id, event.expiresAt)
		elseif kind == Kind.LineClosed and event.id ~= nil and event.at ~= nil then
			lapse(m, event.id, event.at)
		elseif kind == Kind.InviteSent then
			add(m, event.other, event.expiresAt)
		elseif kind == Kind.Missed or isToldDrop(event) then
			add(m, event.id, nil)
		elseif kind == Kind.TurnEnd and event.carryOn ~= true then
			add(m, event.id, nil)
			add(m, event.other, nil)
		end
	end
	return m.list
end

function MixLineDisc.pending(
	markAt: number?,
	markEndsAt: number?,
	seenAt: number?,
	isOpen: boolean,
	now: number
): boolean
	if isOpen or markAt == nil or (markEndsAt ~= nil and now >= markEndsAt) then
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

function MixLineDisc.onTop(card: string): boolean
	return card == Card.CallUp
end

function MixLineDisc.phoneHides(isPhone: boolean, openDisc: string?, discName: string): boolean
	return isPhone and openDisc == discName
end

return table.freeze(MixLineDisc)
