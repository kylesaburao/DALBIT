--!strict
-- ProfileShift: the shift rules of the player profile (brief 61 items 44 and 45), pure Luau with no Roblox API. A shift is
-- the session's clock-in for a role (Kit.Npc.Staff's role names): jobs done on it earn Job MOON and count their stat, and
-- clocking out earns SHIFT MOON when the shift ran MinMinutes with MinJobs jobs at least (a profile with no shift saved
-- yet is held to FirstShift's lower bar). The shift lives in the session's memory (`memory.shift`).
--
--   ProfileShift.new(deps) -> Shift
--     deps.credit(session, entry, R)  adds an entry with its points multiplied by the session's factor
--     deps.newId(session, kind)       a session-unique grant id
--     deps.view(session, R)           the session's merged view
--     deps.stat(view, name)           a stat of a view
--   shift.clockIn(session, role, now) -> (boolean, reason?)
--   shift.job(session, ev, now, R) / shift.clockOut(session, now, R, how?) -> (true, entry) or (false, reason)
--     how (ProfileShift.How, nil for a plain clock-out): Completed (a player DJ's completed turn, brief 61 item 78) pays
--     SHIFT and saves the role's shift whatever its length and jobs; Forfeit (a turn voted off or removed) ends the shift
--     with no SHIFT (reason Forfeit)
-- Reasons: ProfileShift.Why, Shift (clocked in already, or not clocked in), Stat, Short, Jobs, Forfeit. Types: Deps, Shift.
-- FirstShift's lower bar holds only for a session whose stored profile is known (loaded) and shows no saved shift in any
-- role: a session whose load failed sees a blank profile, so it is held to the normal bar.
-- Owner: ProfileRules (re-exports clockIn, job and clockOut). Values: Kit.Profile (through R). Offline test:
-- tests/profile.luau.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileShift. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau.
local ProfileKinds = require("./ProfileKinds")

local ProfileShift = {}

local KIND = ProfileKinds.Kind
-- seconds in a minute: Kit.Profile.Shift.MinMinutes against os.time's seconds
ProfileShift.Time = table.freeze({ SecondsPerMinute = 60 })
ProfileShift.Why = table.freeze({ Shift = "shift", Stat = "stat", Short = "short", Jobs = "jobs", Forfeit = "forfeit" })
ProfileShift.How = table.freeze({ Completed = "completed", Forfeit = "forfeit" })
local Why = ProfileShift.Why

type Memory = { role: string, start: number, jobs: number }

export type Deps = {
	credit: (session: any, e: any, R: any) -> (boolean, any),
	newId: (session: any, kind: string) -> string,
	view: (session: any, R: any) -> any,
	stat: (view: any, name: string) -> number,
}
export type Shift = {
	clockIn: (session: any, role: string, now: number) -> (boolean, any?),
	job: (session: any, ev: any, now: number, R: any) -> (boolean, any),
	clockOut: (session: any, now: number, R: any, how: string?) -> (boolean, any),
}

function ProfileShift.new(deps: Deps): Shift
	-- clocking in for a role (Kit.Npc.Staff's role names)
	local function clockIn(session, role: string, now: number): (boolean, any?)
		if session.memory.shift ~= nil then
			return false, Why.Shift
		end
		session.memory.shift = { role = role, start = now, jobs = 0 }
		return true
	end

	-- a job done on shift: Job MOON, and its stat (a counter: traysCarried, drinksMixed, guestsSeated, tracksPlayed) when
	-- ev.stat names one
	local function job(session, ev, _now: number, R)
		local shift: Memory? = session.memory.shift
		if shift == nil then
			return false, Why.Shift
		end
		local stat = if type(ev) == "table" then ev.stat else nil
		if stat ~= nil and not R.counters[stat] then
			return false, Why.Stat
		end
		shift.jobs += 1
		return deps.credit(session, {
			id = deps.newId(session, "job"),
			kind = KIND.Job,
			role = shift.role,
			points = R.earn.Job,
			stats = if stat ~= nil then { [stat] = 1 } else nil,
		}, R)
	end

	-- clocking out (or the idle clock-out): SHIFT (decision 18) when clocked in MinMinutes with MinJobs jobs at least,
	-- counted for the role; a profile with no shift saved yet is held to FirstShift's lower bar (brief 61 item 44). A
	-- Completed turn skips the bar, a Forfeit one pays nothing. The jobs' points have counted already either way.
	local function clockOut(session, now: number, R, how: string?)
		local shift: Memory? = session.memory.shift
		if shift == nil then
			return false, Why.Shift
		end
		session.memory.shift = nil
		if how == ProfileShift.How.Forfeit then
			return false, Why.Forfeit
		end
		if how ~= ProfileShift.How.Completed then
			-- the lower bar needs the stored profile known: a blind session (failed load) views a blank one
			local first = session.ledger.loaded and deps.stat(deps.view(session, R), "shifts") == 0
			local bar = if first then R.firstShift else R.shift
			if now - shift.start < bar.MinMinutes * ProfileShift.Time.SecondsPerMinute then
				return false, Why.Short
			end
			if shift.jobs < bar.MinJobs then
				return false, Why.Jobs
			end
		end
		return deps.credit(session, {
			id = deps.newId(session, "shift"),
			kind = KIND.Shift,
			points = R.earn.Shift,
			shifts = { [shift.role] = 1 },
		}, R)
	end
	return { clockIn = clockIn, job = job, clockOut = clockOut }
end

return ProfileShift
