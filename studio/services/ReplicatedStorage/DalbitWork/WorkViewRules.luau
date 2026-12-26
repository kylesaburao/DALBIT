--!strict
-- WorkViewRules: a player's State as the server sends it, assembled from its parts on plain values (no game access, no
-- requires but WorkNames and the rules' types), so the offline contract test builds the State the client reads
-- (studio/services/ReplicatedStorage/DalbitWork/tests/contract.luau). ModuleScript at ReplicatedStorage.DalbitWork.WorkViewRules.
--
--   WorkViewRules.line(text, at, now, seconds) -> string?   a passing line while it is under `seconds` old, else nil
--   WorkViewRules.build(parts) -> StateView                 the State: the WORK panel's part (each chip locked for the player
--                                                           carries its lock key; `locks` the UNLOCK rows, WorkLocks.rows), the
--                                                           shift's rank word, the passing line, the job and the host
-- Parts: panel (WorkRules.view), seat (line, lineAt), now (os.clock), seconds (Client.LineSeconds),
-- locked (WorkLocks.chipLocks) and locks (WorkLocks.rows), rank (the on-shift rank word, nil for none), job, host (the
-- sub-views, nil when not shown).
-- Types: Seat, Parts, StateView.
local WorkNames = require("./WorkNames")
local WorkLocks = require("./WorkLocks")
local WorkRules = require("./WorkRules")

export type Seat = { line: string?, lineAt: number }
export type Parts = {
	acceptingWork: boolean,
	panel: WorkRules.PanelView,
	seat: Seat,
	now: number,
	seconds: number,
	locked: { [string]: string },
	locks: { WorkLocks.Row },
	rank: string?,
	job: unknown,
	host: unknown,
}
export type StateView = {
	open: boolean,
	chips: { WorkRules.PanelChip },
	locks: { WorkLocks.Row },
	shift: { chip: string, since: number, rank: string? }?,
	line: string?,
	job: unknown,
	host: unknown,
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
	local chips: { WorkRules.PanelChip } = {}
	for _, chip in panel.chips do
		if parts.acceptingWork then
			table.insert(chips, { id = chip.id, state = chip.state, lock = parts.locked[chip.id] })
		else
			table.insert(chips, { id = chip.id, state = WorkNames.State.Loading })
		end
	end
	local shift = panel.shift
	return {
		open = panel.open,
		chips = chips,
		locks = if parts.acceptingWork then parts.locks else {},
		shift = if shift ~= nil then { chip = shift.chip, since = shift.since, rank = parts.rank } else nil,
		line = WorkViewRules.line(seat.line, seat.lineAt, parts.now, parts.seconds),
		job = parts.job,
		host = parts.host,
	}
end

return WorkViewRules
