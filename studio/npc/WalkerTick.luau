--!strict
-- The shared walker tick's rule (B3 of the 2026-11-01 NPC efficiency review): which parked walkers a pass wakes, idles
-- or leaves. A walker parks between wants instead of waking on its own every Tick; one shared pass then idles each
-- parked walker and resumes only the ones with something to do. Pure: no Roblox API; the runtime (LifeWalkerTick) feeds
-- it the walkers and applies its outcomes.
--
--   WalkerTick.new() -> Book                  -- an empty book of parked walkers (one per house, held on LifeState)
--   WalkerTick.park(book, entry)              -- a walker parks: it waits for the next pass
--   WalkerTick.decide(state) -> Action        -- one walker's action from its state (Stop, Rest, Run, Idle)
--   WalkerTick.pass(book, hooks)              -- one pass over the walkers parked at its start, each visited once
-- Actions: Stop (its body is gone or the house stopped: resumed, so its caller's tail runs), Rest (lent to the club:
-- stays parked, no idle), Run (a new want: resumed to carry it out), Idle (idled here, stays parked).
-- State: a Book is a plain record the runtime makes once (LifeState.walkerTick); this module keeps none of its own.

local WalkerTick = {}

export type Action = "Stop" | "Rest" | "Run" | "Idle"

WalkerTick.Action = table.freeze({
	Stop = "Stop" :: Action,
	Rest = "Rest" :: Action,
	Run = "Run" :: Action,
	Idle = "Idle" :: Action,
})

-- one walker's state as the pass reads it
export type State = {
	stopped: boolean, -- its body is gone, it died, or the house stopped
	lent: boolean, -- lent to the club: its wants wait till it is back
	pending: boolean, -- a want it has not started
}

-- a parked walker, as the runtime keeps it; the pass only holds and hands it back
export type Book<E> = { parked: { E } }

-- the runtime's side of a pass: each parked walker's state, and what to do with it
export type Hooks<E> = {
	state: (E) -> State,
	resume: (E) -> (), -- wake its own thread (Stop, Run); it may park again before the pass ends
	idle: (E) -> (), -- its idle, run by the pass (Idle)
}

function WalkerTick.new<E>(): Book<E>
	return { parked = {} }
end

function WalkerTick.park<E>(book: Book<E>, entry: E)
	table.insert(book.parked, entry)
end

-- a stop first (a stopped walker that is also lent still ends), then the club's loan, then a new want, else its idle
function WalkerTick.decide(s: State): Action
	if s.stopped then
		return WalkerTick.Action.Stop
	elseif s.lent then
		return WalkerTick.Action.Rest
	elseif s.pending then
		return WalkerTick.Action.Run
	end
	return WalkerTick.Action.Idle
end

-- the walkers parked at the pass's start, each once: the book is emptied first, so one resumed walker that parks again
-- during the pass waits for the next one and is not visited twice; a walker left parked (Rest, Idle) goes back in
function WalkerTick.pass<E>(book: Book<E>, hooks: Hooks<E>)
	local due = book.parked
	book.parked = {}
	for _, entry in due do
		local action = WalkerTick.decide(hooks.state(entry))
		if action == WalkerTick.Action.Stop or action == WalkerTick.Action.Run then
			hooks.resume(entry)
		else
			if action == WalkerTick.Action.Idle then
				hooks.idle(entry)
			end
			table.insert(book.parked, entry)
		end
	end
end

return WalkerTick
