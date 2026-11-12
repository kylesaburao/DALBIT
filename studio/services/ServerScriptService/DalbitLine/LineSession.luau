--!strict
-- LineSession: THE LINE's per-cook state on the server (brief 61 item 52): one LineSteps state per player, fed by the
-- Cook job's LineHooks handlers. No Roblox API: the player is a generic key and every outside thing (the method's steps,
-- the dish's cook seconds, the station part, the ping, the stat bump, the remote) is a dep, so the offline test drives it.
-- ModuleScript at ServerScriptService.DalbitLine.LineSession; requires ReplicatedStorage.DalbitLine's pure modules.
--
--   LineSession.new(deps) -> Session<P>
--   session.began(player, info, at)      a state for the job's method (a warning and no state when the method has no steps);
--                                        replaces any state the player had
--   session.holdBegan(player, step, at)  the current held step's hold start
--   session.holdEnded(player, at)        the server ended the hold without grading it: its start is forgotten
--                                        (LineSteps.unhold), so a later press is not graded from it
--   session.step(player, step, at)       -> boolean  LineSteps.press with a Ring step's lead half the ping (judged at the
--                                        arrival: the press time minus half the round trip); false refuses the step silently.
--                                        true for a player with no state (the Cook behaves as without THE LINE)
--   session.finished(player, ticket)     -> string?  the dish's mark; a Perfect dish bumps deps.perfectStat once
--   session.stopped(player)              the state ends and the cook's HUD is cleared
--   session.clear(player)                the state ends with no publish (the player is leaving)
-- deps.lib: { Steps = LineSteps, Config = LineConfig, Names = LineNames }, required by the caller.
-- After began, step and stopped the cook is sent the state of the current timed step (deps.publish), nil when none is.
-- Types: Deps, Session. State lives in each Session (one per Line.server).
-- The DalbitLine modules are passed in (deps.lib): a ServerScriptService module reaches ReplicatedStorage by instance
-- path at runtime and by file path offline, so the caller requires them and these are types only.
type StepsT = typeof(require("../../ReplicatedStorage/DalbitLine/LineSteps"))
type ConfigT = typeof(require("../../ReplicatedStorage/DalbitLine/LineConfig"))
type NamesT = typeof(require("../../ReplicatedStorage/DalbitLine/LineNames"))
type StepsState = typeof(({} :: StepsT).new({ ticket = 0, steps = {} }, 0))
type StateT = {
	step: string,
	kind: string,
	since: number,
	station: Instance?,
	cookSeconds: number?,
}

export type Lib = { Steps: StepsT, Config: ConfigT, Names: NamesT }
export type Deps<P> = {
	lib: Lib,
	steps: (method: string) -> { string }?,
	cookSeconds: (dish: string?) -> number?,
	station: (method: string) -> Instance?,
	ping: (player: P) -> number, -- the round trip in seconds
	bump: (player: P, stat: string, delta: number) -> (),
	publish: (player: P, state: StateT?) -> (),
	say: (reason: string, message: string) -> (),
	perfectStat: string,
}
export type BeganInfo = { ticket: number, method: string, dish: string?, station: Instance? }
export type Session<P> = {
	began: (player: P, info: BeganInfo, at: number) -> (),
	holdBegan: (player: P, step: string, at: number) -> (),
	holdEnded: (player: P, at: number) -> (),
	step: (player: P, step: string, at: number) -> boolean,
	finished: (player: P, ticket: number) -> string?,
	stopped: (player: P) -> (),
	clear: (player: P) -> (),
}

local LineSession = {}

local HALF = 0.5 -- a one-way trip is half the round trip

type Entry = { state: StepsState, station: Instance? }

function LineSession.new<P>(deps: Deps<P>): Session<P>
	local LineSteps, LineConfig = deps.lib.Steps, deps.lib.Config
	local Kind, Mark = deps.lib.Names.Kind, deps.lib.Names.Mark
	local entries: { [P]: Entry } = {}

	local function publish(player: P)
		local entry = entries[player]
		local step, since = nil, 0
		if entry ~= nil then
			step, since = LineSteps.current(entry.state)
		end
		local kind = if step ~= nil then LineConfig.Kinds[step] else nil
		if entry == nil or step == nil or kind == nil then
			deps.publish(player, nil)
			return
		end
		deps.publish(player, {
			step = step,
			kind = kind,
			since = since,
			station = entry.station,
			cookSeconds = if kind == Kind.Gap then entry.state.cookSeconds else nil,
		})
	end

	local session = {} :: Session<P>

	function session.began(player, info, at)
		local steps = deps.steps(info.method)
		if steps == nil then
			deps.say(
				"method:" .. info.method,
				"DalbitLine.LineSession: no steps for method " .. info.method .. ", so its dish is not graded"
			)
			entries[player] = nil
			publish(player)
			return
		end
		local station = if info.station ~= nil then info.station else deps.station(info.method)
		if station == nil then
			deps.say(
				"station:" .. info.method,
				"DalbitLine.LineSession: no station part for method "
					.. info.method
					.. ", so the cook's ring has no anchor"
			)
		end
		local state =
			LineSteps.new({ ticket = info.ticket, steps = steps, cookSeconds = deps.cookSeconds(info.dish) }, at)
		entries[player] = { state = state, station = station }
		publish(player)
	end

	function session.holdBegan(player, step, at)
		local entry = entries[player]
		if entry ~= nil then
			LineSteps.hold(entry.state, step, at)
		end
	end

	function session.holdEnded(player, _at)
		local entry = entries[player]
		if entry ~= nil then
			LineSteps.unhold(entry.state)
		end
	end

	function session.step(player, step, at)
		local entry = entries[player]
		if entry == nil then
			deps.say(
				"nostate",
				"DalbitLine.LineSession: a Cook step came with no dish in hand, so it is allowed ungraded"
			)
			return true
		end
		local lead = if LineConfig.Kinds[step] == Kind.Ring then deps.ping(player) * HALF else 0
		local accepted = LineSteps.press(entry.state, step, at, lead)
		if accepted then
			publish(player)
		end
		return accepted
	end

	function session.finished(player, ticket)
		local entry = entries[player]
		if entry == nil or entry.state.ticket ~= ticket then
			deps.say(
				"finish",
				"DalbitLine.LineSession: a dish finished that was not the one in hand, so it carries no mark"
			)
			return nil
		end
		local mark = LineSteps.mark(entry.state)
		if mark == Mark.Perfect then
			deps.bump(player, deps.perfectStat, 1)
		end
		return mark
	end

	function session.stopped(player)
		entries[player] = nil
		publish(player)
	end

	function session.clear(player)
		entries[player] = nil
	end

	return session
end

return LineSession
