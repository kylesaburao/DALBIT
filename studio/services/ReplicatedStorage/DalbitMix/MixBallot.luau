--!strict
-- One venue's candidate SKIP ballot. Subject identity survives all controller changes.
-- The line owns seats and the electorate. Only opaque Work handles cross this boundary.
-- A voted booking goes Active -> Detached at work end. Staff can settle its own
-- active booking. Expiry releases active work and settles only detached results.
local Names = require("./MixLineNames")

local Phase = table.freeze({ Active = "active", Detached = "detached", Settled = "settled" })
export type Subject = { id: number, token: string }
export type State = {
	subjects: { Subject },
	phase: { [string]: string },
}
export type Close = { id: number, token: string, pending: boolean, release: boolean }
export type Verdict = { id: number, token: string, detached: boolean }
local Ballot = {}

function Ballot.start(host: Subject, guest: Subject?): State
	local subjects = { table.freeze(host) }
	if guest ~= nil then
		table.insert(subjects, table.freeze(guest))
	end
	local phase: { [string]: string } = {}
	for _, subject in subjects do
		phase[subject.token] = Phase.Active
	end
	return { subjects = table.freeze(subjects), phase = phase }
end

function Ballot.pending(state: State?, id: number): boolean
	if state ~= nil then
		for _, member in state.subjects do
			if member.id == id then
				return state.phase[member.token] ~= Phase.Settled
			end
		end
	end
	return false
end

function Ballot.detach(state: State?, id: number, token: string, outcome: string?): Close
	local pending, release = false, false
	if state ~= nil and state.phase[token] == Phase.Active then
		pending = outcome ~= Names.Outcome.Forfeit
		release = not pending
		state.phase[token] = if pending then Phase.Detached else Phase.Settled
	end
	return { id = id, token = token, pending = pending, release = release }
end

function Ballot.finish(state: State): { Verdict }
	local verdicts: { Verdict } = {}
	for _, member in state.subjects do
		local phase = state.phase[member.token]
		if phase ~= Phase.Settled then
			state.phase[member.token] = Phase.Settled
			table.insert(verdicts, { id = member.id, token = member.token, detached = phase == Phase.Detached })
		end
	end
	return verdicts
end

return table.freeze(Ballot)
