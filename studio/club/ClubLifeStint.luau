--!strict
-- A dancer's stint on its spot (ClubLife's dancing, ClubLifeDancer.dance): the per-tick decision, as a pure reducer
-- over plain numbers, so the offline tests (studio/club/tests/clublifestint.luau) drive it. No Roblox API; values come
-- from cfg (Kit.ClubLife: SpotReach, WalkBackReach, DriftTimeout, SettleTime), passed in. The caller draws every
-- random time (the stint's length, the next move, the next drift) and does what each answer says.
--
--   ClubLifeStint.new(stop, nextMove, nextDrift) -> Stint
--       -- a stint ending at stop (os.clock seconds), its first move change and drift due then
--   ClubLifeStint.running(s, now, eventOn) -> boolean   -- the stint goes on: before its stop, or held by the event
--   ClubLifeStint.hold(s, eventOn) -> boolean
--       -- the event holds the stint while on; true on the tick it ends, when the caller extends s.stop (the stint
--       -- runs on part-way through a new one)
--   ClubLifeStint.step(s, now, off, held, cfg) -> Action
--       -- this tick's answer for a dancer off its spot by off studs (held: ClubDance holds it in a moment or a pair):
--       --   WalkBack  off further than WalkBackReach: walk back on the navmesh (checked first, so a drift falling due
--       --             never starts from there)
--       --   Arrive    a drift or shuffle within SpotReach: stop there
--       --   Timeout   a drift or shuffle not there by DriftTimeout: walk back
--       --   Steer     a drift or shuffle under way: keep heading for the spot
--       --   Held      held by ClubDance where it stands (a drift falling due waits a fresh gap)
--       --   Drift     its drift is due: the caller finds a spot DriftReach away, then ClubLifeStint.moving
--       --   Shuffle   pushed SpotReach off its spot for SettleTime: shuffle back
--       --   Stay      nothing to do
--   ClubLifeStint.moving(s, now)  -- a drift or shuffle starts now
--   ClubLifeStint.Action.<a>      -- step's answers
-- Mirror of studio/club/ClubLifeStint.luau in the project folder.

local ClubLifeStint = {}

export type Stint = {
	stop: number,
	nextMove: number,
	nextDrift: number,
	movingSince: number?,
	offSince: number?,
	holding: boolean,
}
export type Action = string
-- Kit.ClubLife's values step reads
export type Cfg = { SpotReach: number, WalkBackReach: number, DriftTimeout: number, SettleTime: number }

ClubLifeStint.Action = table.freeze({
	WalkBack = "WalkBack",
	Arrive = "Arrive",
	Timeout = "Timeout",
	Steer = "Steer",
	Held = "Held",
	Drift = "Drift",
	Shuffle = "Shuffle",
	Stay = "Stay",
})
local ACTION = ClubLifeStint.Action

function ClubLifeStint.new(stop: number, nextMove: number, nextDrift: number): Stint
	return {
		stop = stop,
		nextMove = nextMove,
		nextDrift = nextDrift,
		movingSince = nil,
		offSince = nil,
		holding = false,
	}
end

function ClubLifeStint.running(s: Stint, now: number, eventOn: boolean): boolean
	return now < s.stop or eventOn
end

function ClubLifeStint.hold(s: Stint, eventOn: boolean): boolean
	if eventOn then
		s.holding = true
	elseif s.holding then
		s.holding = false
		return true
	end
	return false
end

function ClubLifeStint.moving(s: Stint, now: number)
	s.movingSince, s.offSince = now, nil
end

-- a drift or shuffle under way
local function stepMoving(s: Stint, movingSince: number, now: number, off: number, cfg: Cfg): Action
	if off <= cfg.SpotReach then
		s.movingSince = nil
		return ACTION.Arrive
	elseif now - movingSince > cfg.DriftTimeout then
		s.movingSince = nil
		return ACTION.Timeout
	end
	return ACTION.Steer
end

function ClubLifeStint.step(s: Stint, now: number, off: number, held: boolean, cfg: Cfg): Action
	local movingSince = s.movingSince
	if off > cfg.WalkBackReach then
		s.movingSince, s.offSince = nil, nil
		return ACTION.WalkBack
	elseif movingSince ~= nil then
		return stepMoving(s, movingSince, now, off, cfg)
	elseif held then
		s.offSince = nil
		return ACTION.Held
	elseif now >= s.nextDrift then
		return ACTION.Drift
	elseif off > cfg.SpotReach then
		local since = if s.offSince ~= nil then s.offSince else now
		s.offSince = since
		if now - since >= cfg.SettleTime then
			ClubLifeStint.moving(s, now)
			return ACTION.Shuffle
		end
		return ACTION.Stay
	end
	s.offSince = nil
	return ACTION.Stay
end

return table.freeze(ClubLifeStint)
