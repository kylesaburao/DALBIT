--!strict
-- The one place THE LINE (brief 61 item 52) binds to a player's Cook job: g2's Line.server binds it, so JobPress, Jobs and
-- Work.server need nothing of the Line. They forward each moment of a held Cook job into the bound handlers; with none
-- bound a forward does nothing and every step is allowed, so the Cook behaves as it would without THE LINE. Every `at` is
-- workspace:GetServerTimeNow() at the moment the server saw the press.
--
--   LineHooks.bind(h: Handlers) -> () -> ()   the handlers take over, replacing any bound before; returns the unbind,
--                                 which clears them only while they are still the bound ones
--   LineHooks.began(player, info, at)   a Cook job taken with a method (info: its ticket id, method, dish (the item the method cooks) and the station
--                                 part when known); its first step is current from `at`
--   LineHooks.holdBegan(player, step, at)   the hold-begin press of the current step
--   LineHooks.holdEnded(player, at)   the server ended the current step's hold without grading it (a closing Do out of
--                                 reach, the job dropped or the shift ended mid-hold); a graded end is the step's own
--                                 press (step). Every hold the server ends is one or the other
--   LineHooks.step(player, step, at) -> boolean   asked BEFORE the step advances, only for the cook's current step; false refuses it silently and the step
--                                 stays current. true with no handler bound
--   LineHooks.finished(player, ticket) -> string?   the dish's mark when the Cook's last step finishes; nil with no handler
--   LineHooks.stopped(player)   a held Cook job left the player's hand by any path: dropped, finished, released as stale,
--                                 gone from the queue, the player clocked out or left
-- Types: Handlers, BeganInfo.
-- State (the bound handlers) lives in this module; its owner for bind and unbind is the binding system (Line.server).
-- ModuleScript at ServerScriptService.DalbitWork.LineHooks.
export type BeganInfo = { ticket: number, method: string, dish: string?, station: Instance? }
export type Handlers = {
	began: ((player: Player, info: BeganInfo, at: number) -> ())?,
	holdBegan: ((player: Player, step: string, at: number) -> ())?,
	holdEnded: ((player: Player, at: number) -> ())?,
	step: ((player: Player, step: string, at: number) -> boolean)?,
	finished: ((player: Player, ticket: number) -> string?)?,
	stopped: ((player: Player) -> ())?,
}

local LineHooks = {}

local bound: Handlers? = nil

function LineHooks.bind(h: Handlers): () -> ()
	bound = h
	return function()
		if bound == h then
			bound = nil
		end
	end
end

function LineHooks.began(player: Player, info: BeganInfo, at: number)
	local h = bound
	if h ~= nil and h.began ~= nil then
		h.began(player, info, at)
	end
end

function LineHooks.holdBegan(player: Player, step: string, at: number)
	local h = bound
	if h ~= nil and h.holdBegan ~= nil then
		h.holdBegan(player, step, at)
	end
end

function LineHooks.holdEnded(player: Player, at: number)
	local h = bound
	if h ~= nil and h.holdEnded ~= nil then
		h.holdEnded(player, at)
	end
end

function LineHooks.step(player: Player, step: string, at: number): boolean
	local h = bound
	if h ~= nil and h.step ~= nil then
		return h.step(player, step, at)
	end
	return true
end

function LineHooks.finished(player: Player, ticket: number): string?
	local h = bound
	if h ~= nil and h.finished ~= nil then
		return h.finished(player, ticket)
	end
	return nil
end

function LineHooks.stopped(player: Player)
	local h = bound
	if h ~= nil and h.stopped ~= nil then
		h.stopped(player)
	end
end

return LineHooks
