--!strict
-- WorkViewRules: a player's State as the server sends it, assembled from its parts on plain values (no game access, no
-- requires but WorkRules', WorkLocks' and DeckRules' types), so the offline contract test builds the State the client reads
-- (studio/services/ReplicatedStorage/DalbitWork/tests/contract.luau). ModuleScript at ReplicatedStorage.DalbitWork.WorkViewRules.
--
--   WorkViewRules.line(text, at, now, seconds) -> string?   a passing line while it is under `seconds` old, else nil
--   WorkViewRules.build(parts) -> StateView                 the State: the WORK panel's part (each chip locked for the player
--                                                           carries its lock key; `locks` the UNLOCK rows, WorkLocks.rows), the
--                                                           shift's rank word, the passing line, the job, the host and the deck
--                                                           (its own passing line, the refused press's word)
-- Parts: panel (WorkRules.view), seat (line, lineAt, deckLine, deckLineAt), now (os.clock), seconds (Client.LineSeconds),
-- locked (WorkLocks.chipLocks) and locks (WorkLocks.rows), rank (the on-shift rank word, nil for none), job, host (the
-- sub-views, nil when not shown), deck (DeckRules.view, nil off the decks).
-- Types: Seat, Parts, StateView.
local DeckRules = require("./DeckRules")
local WorkLocks = require("./WorkLocks")
local WorkRules = require("./WorkRules")

export type Seat = { line: string?, lineAt: number, deckLine: string?, deckLineAt: number }
export type Parts = {
	panel: WorkRules.PanelView,
	seat: Seat,
	now: number,
	seconds: number,
	locked: { [string]: string },
	locks: { WorkLocks.Row },
	rank: string?,
	job: unknown,
	host: unknown,
	deck: DeckRules.View?,
}
export type StateView = {
	open: boolean,
	chips: { WorkRules.PanelChip },
	locks: { WorkLocks.Row },
	shift: { chip: string, since: number, rank: string? }?,
	line: string?,
	job: unknown,
	host: unknown,
	deck: DeckRules.View?,
}

local WorkViewRules = {}

function WorkViewRules.line(text: string?, at: number, now: number, seconds: number): string?
	if text ~= nil and now - at < seconds then
		return text
	end
	return nil
end

function WorkViewRules.build(parts: Parts): StateView
	local seat, panel = parts.seat, parts.panel
	local deck = parts.deck
	if deck ~= nil then
		deck.line = WorkViewRules.line(seat.deckLine, seat.deckLineAt, parts.now, parts.seconds)
	end
	local chips: { WorkRules.PanelChip } = {}
	for _, chip in panel.chips do
		table.insert(chips, { id = chip.id, state = chip.state, lock = parts.locked[chip.id] })
	end
	local shift = panel.shift
	return {
		open = panel.open,
		chips = chips,
		locks = parts.locks,
		shift = if shift ~= nil then { chip = shift.chip, since = shift.since, rank = parts.rank } else nil,
		line = WorkViewRules.line(seat.line, seat.lineAt, parts.now, parts.seconds),
		job = parts.job,
		host = parts.host,
		deck = deck,
	}
end

return WorkViewRules
