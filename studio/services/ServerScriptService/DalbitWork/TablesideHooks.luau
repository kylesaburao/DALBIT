--!strict
-- The one place TABLESIDE GRILL (brief 61 item 57) binds to a staff player's GRILL FOR GUESTS visit: DalbitTableside's
-- binding system (the food side) binds it, so JobPress, JobOffers, Jobs and Work.server need nothing of the grills. They
-- ask and tell the bound handlers; with none bound nothing is offered and every answer is false or nil, so a player on shift
-- behaves as without TABLESIDE GRILL. A table is named by its grill key.
--
--   TablesideHooks.bind(h: Handlers) -> () -> ()   the handlers take over, replacing any bound before; returns the unbind,
--                                 which clears them only while they are still the bound ones
--   TablesideHooks.offerable(player, key) -> boolean   an unrequested GRILL FOR GUESTS may start at that table now
--   TablesideHooks.start(player, key) -> boolean   a GRILL FOR GUESTS job is open at the table for the player to take (the
--                                 binder posts one at player priority when none is)
--   TablesideHooks.turn(player, key) -> boolean / TablesideHooks.take(player, key) -> boolean   the player's TURN or TAKE
--                                 at the table: the binder picks the piece and acts; true when it did
--   TablesideHooks.can(key) -> Can   which held offers to show at the table now
--   TablesideHooks.finished(player, key) -> (boolean, boolean)   (done, paid): the visit is over, and counts as a job. Asked
--                                 after each turn or take, after a DONE press and on each Jobs.step pass while the visit is held
--   TablesideHooks.pressedDone(player, key)   the player's DONE press at the held visit's table, told before finished is
--                                 asked; nothing with no handler
--   TablesideHooks.stopped(player, key)   the held visit left the player's hand by any path: finished, dropped, released
--                                 as stale, gone from the queue, the player clocked out or left
--   TablesideHooks.attachOnShift(fn) -> () -> ()   Work.server: whether a player holds a shift seat; returns the detach (a
--                                 stale detach leaves a newer attach alone)
--   TablesideHooks.onShift(player) -> boolean   the food side's question (FoodMeals.setOnShift); false before an attach
--   TablesideHooks.attachGrillStaff(fn) -> () -> ()   Work.server: whether any player on shift holds a chip whose jobs
--                                 include the Grill verb; returns the detach (a stale detach leaves a newer attach alone)
--   TablesideHooks.grillStaff() -> boolean   the NPC side's question (a young GrillFor is left to the players while
--                                 true); false before an attach
-- Types: Handlers, Can.
-- State (the bound handlers, the attached onShift and grillStaff) lives in this module; its owner is Work.server for the attach and the
-- binding system for bind and unbind.
-- ModuleScript at ServerScriptService.DalbitWork.TablesideHooks.
export type Can = { turn: boolean, take: boolean }
export type Handlers = {
	offerable: ((player: Player, key: string) -> boolean)?,
	start: ((player: Player, key: string) -> boolean)?,
	turn: ((player: Player, key: string) -> boolean)?,
	take: ((player: Player, key: string) -> boolean)?,
	can: ((key: string) -> Can)?,
	finished: ((player: Player, key: string) -> (boolean, boolean))?,
	done: ((player: Player, key: string) -> ())?,
	stopped: ((player: Player, key: string) -> ())?,
}

local TablesideHooks = {}

local bound: Handlers? = nil
local onShiftFn: ((player: Player) -> boolean)? = nil
local grillStaffFn: (() -> boolean)? = nil

function TablesideHooks.bind(h: Handlers): () -> ()
	bound = h
	return function()
		if bound == h then
			bound = nil
		end
	end
end

function TablesideHooks.attachOnShift(fn: (player: Player) -> boolean): () -> ()
	onShiftFn = fn
	return function()
		if onShiftFn == fn then
			onShiftFn = nil
		end
	end
end

function TablesideHooks.onShift(player: Player): boolean
	local fn = onShiftFn
	return fn ~= nil and fn(player)
end

function TablesideHooks.attachGrillStaff(fn: () -> boolean): () -> ()
	grillStaffFn = fn
	return function()
		if grillStaffFn == fn then
			grillStaffFn = nil
		end
	end
end

function TablesideHooks.grillStaff(): boolean
	local fn = grillStaffFn
	return fn ~= nil and fn()
end

function TablesideHooks.offerable(player: Player, key: string): boolean
	local h = bound
	return h ~= nil and h.offerable ~= nil and h.offerable(player, key)
end

function TablesideHooks.start(player: Player, key: string): boolean
	local h = bound
	return h ~= nil and h.start ~= nil and h.start(player, key)
end

function TablesideHooks.turn(player: Player, key: string): boolean
	local h = bound
	return h ~= nil and h.turn ~= nil and h.turn(player, key)
end

function TablesideHooks.take(player: Player, key: string): boolean
	local h = bound
	return h ~= nil and h.take ~= nil and h.take(player, key)
end

function TablesideHooks.can(key: string): Can
	local h = bound
	if h ~= nil and h.can ~= nil then
		return h.can(key)
	end
	return { turn = false, take = false }
end

function TablesideHooks.finished(player: Player, key: string): (boolean, boolean)
	local h = bound
	if h ~= nil and h.finished ~= nil then
		return h.finished(player, key)
	end
	return false, false
end

function TablesideHooks.pressedDone(player: Player, key: string)
	local h = bound
	if h ~= nil and h.done ~= nil then
		h.done(player, key)
	end
end

function TablesideHooks.stopped(player: Player, key: string)
	local h = bound
	if h ~= nil and h.stopped ~= nil then
		h.stopped(player, key)
	end
end

return TablesideHooks
