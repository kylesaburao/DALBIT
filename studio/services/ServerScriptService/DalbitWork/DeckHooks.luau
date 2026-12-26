--!strict
-- The one place another system binds to the DJ decks (Decks) and the DJ's shifts, both ways: ServerScriptService.DalbitMix
-- binds it, so Work.server and Decks need nothing of the mixer or its DJ line. Work.server attaches the Decks it made and its
-- shift seam (WorkSeam: DeckSeats'), and forwards Decks' stopped hook to the bound handler; a system without a bound
-- handler loses nothing, and with no hall claim the decks and the WORK panel are exactly as without this module's claim.
--
--   DeckHooks.bind(h: Handlers) -> () -> ()   the handlers (Decks.Ctx.stopped, line and remove) take over, replacing any bound
--                                 before; returns the unbind, which clears them only while they are still the bound ones
--   DeckHooks.hype(player) -> boolean   the player's deck HYPE (Decks.hype, HypeGap included); false when no decks are
--                                 attached (a warn, once until they attach) or when the deck refuses or isn't held
--   DeckHooks.attach(decks: HypeSeam) -> () -> ()   Work.server: the decks now running; returns the detach, which the script's
--                                 Scope runs (a stale detach leaves a newer attach alone)
--   DeckHooks.voteShift(player, leave)   true if a vote controls this shift. With leave, give up the decks through the line.
--   DeckHooks.awaitWork(scope)   wait for attachment until teardown; the access check deadline only warns here
--   DeckHooks.bookings()         the optional server-only booking capability, retained by a venue at construction
--   DeckHooks.stopped(player, token?)     Work.server's forward into the bound handler (nil-safe)
--   DeckHooks.line(player) -> boolean   Work.server: a press of the line chip (the WORK panel's HALL DJ, from server start) goes
--                                 to the bound line handler; false when none is bound (a warn, once until one binds)
--   DeckHooks.remove(staffPlayer, bar, zone, tenure)   the staff tools' REMOVE DJ (bar: and bar them) into the bound remove handler; a
--                                 no-op when none is bound (a warn, once until one binds)
-- The shift seam (Work.server attaches it; the binding system calls these; each is false or a no-op with a warn, once until
-- it attaches, while nothing is attached):
--   DeckHooks.attachWork(w: WorkSeam) -> () -> ()   the detach (a stale detach leaves a newer attach alone)
--   DeckHooks.seat(player, chipId, retireNpc, apart) -> boolean   the player clocked in on the DJ chip as a DJ seat, without
--                                 the WORK panel and its role lock: retireNpc steps the chip's NPC DJ aside (the first DJ of
--                                 the hall), else it books beside it (an incoming or back-to-back DJ: the one-name chip never
--                                 reads FULL to them). apart: the seat is another venue's (its DJs never step the NPC aside),
--                                 so it never takes over the NPC's name when the DJ who stepped it aside ends (only a seat
--                                 at the NPC's own booth does). A player on another shift is clocked out of it first; already
--                                 on this chip: true. False when the chip is no line chip or the house has no NPC to step
--                                 aside
--   DeckHooks.unseat(player, line, outcome)   a line chip's DJ shift ends, line shown on the player's State; outcome a DeckHooks.Outcome:
--                                 Completed (SHIFT and a saved Dj shift whatever its length and jobs), Forfeit (no SHIFT),
--                                 Left (the plain clock-out). It calls Decks' stopped, so the bound stopped handler runs
--                                 inside it (a handler that unseats must guard its own re-entry)
--   DeckHooks.renew(player) -> boolean   a line chip's DJ shift closed as Completed (pay and save as unseat's Completed, a plain
--                                 close for a player who may not work the role) and a fresh one opened on the same chip and
--                                 booking: the NPC DJ is left as it is (no retire, no return) and Decks' stopped does not run.
--                                 False, nothing changed, when the player is not on a line chip's shift
--   DeckHooks.job(player) -> boolean   one JOB (Verb.Decks: its Job MOON and tracksPlayed) through Work's done, which also
--                                 restarts the idle clock; false off a line chip's shift or for a player who may not work the
--                                 role (a guest without the DJ unlock earns nothing, and a Completed unseat ends as Left)
--   DeckHooks.busy(player) -> boolean   the DJ's idle clock restarted, nothing paid (the mixer calls it each tick a deck is
--                                 on air with the DJ in reach); false off a line chip's shift
--   DeckHooks.active(player) -> boolean   on a line chip's shift (the hall's, whose chip seats every venue's DJs)
--   DeckHooks.may(player, role) -> boolean   WorkAccess's role lock: a player who may not work the role earns nothing. The line chip's
--                                 role is WorkNames.Role.Dj ("Dj"), the roster role of its NPC (WorkRules.chips) and the key of
--                                 Kit.Profile.RoleLocks, so the DJ unlock and this agree. Asked before Work attaches its shifts, it
--                                 yields until the attach (woken by attachWork, no polling) for at most DeckHooks.AttachWaitSeconds,
--                                 so a staff or pass holder is never refused by start-up order; false with a warn when the bound
--                                 passes, or at once from a thread that cannot yield
-- The hall claim (the binding system's; WorkRequests reads it):
--   DeckHooks.claimHall() -> () -> ()   the line chip's deck is the DJ line's: a DJ line seat that leaves the server is the
--                                 line's to end (WorkRequests); returns the unclaim (a stale unclaim leaves a newer claim
--                                 alone)
--   DeckHooks.hallClaimed() -> boolean
--   DeckHooks.Outcome             frozen { Completed, Forfeit, Left }
-- Types: Handlers, HypeSeam, WorkSeam, Outcome.
-- State (the bound handlers, the attached decks and shift seam, the threads waiting in may, the claim, the warn flags) lives in this module; its owner
-- is Work.server for the attaches and detaches, and the binding system (DalbitMix) for bind, unbind, claim and unclaim.
-- ModuleScript at ServerScriptService.DalbitWork.DeckHooks.
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")
local WorkBookings = require("./WorkBookings")
export type Handlers = {
	voteShift: ((player: Player, leave: boolean) -> boolean)?,
	stopped: ((player: Player, token: string?) -> ())?,
	line: ((player: Player) -> ())?,
	remove: ((staffPlayer: Player, bar: boolean, zone: string, tenure: number) -> ())?,
}
export type HypeSeam = { hype: (player: Player) -> boolean }
export type Outcome = string -- a DeckHooks.Outcome value
export type WorkSeam = {
	bookings: WorkBookings.Api?,
	seat: (player: Player, chipId: string, retireNpc: boolean, apart: boolean) -> boolean,
	unseat: (player: Player, line: string?, outcome: Outcome) -> (),
	renew: (player: Player) -> boolean,
	job: (player: Player) -> boolean,
	busy: (player: Player) -> boolean,
	active: (player: Player) -> boolean,
	may: (player: Player, role: string) -> boolean,
}

local DeckHooks = {
	warn = function(message: string) -- where a refusal is said; a test swaps it
		warn(message)
	end,
	-- the bound's timer and the waiters' wake (the task library, which plain luau lacks; a test swaps them)
	delay = function(seconds: number, fn: () -> ())
		task.delay(seconds, fn)
	end,
	wake = function(thread: thread, w: WorkSeam?)
		task.defer(thread, w)
	end,
	-- Work.server attaches within its start-up, after the NPC, food and profile modules it waits on: this covers a slow
	-- start, and a press asked that early still gets its answer rather than a refusal
	AttachWaitSeconds = 30,
	Outcome = table.freeze({ Completed = "Completed", Forfeit = "Forfeit", Left = "Left" }),
}

local MODULE = "DalbitWork.DeckHooks: "

local bound: Handlers? = nil
local attached: HypeSeam? = nil
local warned = false
local work: WorkSeam? = nil
local warnedWork: { [string]: boolean } = {} -- per call, until a shift seam attaches
local waiting: { thread } = {} -- the threads in may waiting for a shift seam, woken by attachWork
local warnedBound: { [string]: boolean } = {} -- per handler, until handlers bind
local claim: number? = nil -- the claim in force
local claims = 0 -- each claim's token

-- a call refused for want of what it forwards to, warned once per call until that attaches
local function refuse(flags: { [string]: boolean }, call: string, why: string)
	if flags[call] ~= true then
		flags[call] = true
		DeckHooks.warn(MODULE .. call .. " " .. why)
	end
end

local function seam(call: string): WorkSeam?
	local w = work
	if w == nil then
		refuse(warnedWork, call, "asked before Work attached its shifts; refused")
	end
	return w
end

function DeckHooks.bind(h: Handlers): () -> ()
	bound = h
	table.clear(warnedBound)
	return function()
		if bound == h then
			bound = nil
		end
	end
end

function DeckHooks.attach(decks: HypeSeam): () -> ()
	attached = decks
	warned = false
	return function()
		if attached == decks then
			attached = nil
		end
	end
end

function DeckHooks.hype(player: Player): boolean
	local decks = attached
	if decks == nil then
		if not warned then
			warned = true
			DeckHooks.warn("DalbitWork.DeckHooks: hype asked before the decks are attached; refused")
		end
		return false
	end
	return decks.hype(player)
end

function DeckHooks.voteShift(player: Player, leave: boolean): boolean
	local h = bound
	return h ~= nil and h.voteShift ~= nil and h.voteShift(player, leave)
end

function DeckHooks.bookings(): WorkBookings.Api?
	return if work ~= nil then work.bookings else nil
end

function DeckHooks.stopped(player: Player, token: string?)
	local h = bound
	if h ~= nil and h.stopped ~= nil then
		h.stopped(player, token)
	end
end

function DeckHooks.line(player: Player): boolean
	local h = bound
	if h == nil or h.line == nil then
		refuse(warnedBound, "line", "pressed with no DJ line bound; nothing joined")
		return false
	end
	h.line(player)
	return true
end

function DeckHooks.remove(staffPlayer: Player, bar: boolean, zone: string, tenure: number)
	local h = bound
	if h == nil or h.remove == nil then
		refuse(warnedBound, "remove", "asked with no DJ line bound; nobody removed")
		return
	end
	h.remove(staffPlayer, bar, zone, tenure)
end

function DeckHooks.attachWork(w: WorkSeam): () -> ()
	work = w
	table.clear(warnedWork)
	local ready = table.clone(waiting)
	table.clear(waiting)
	for _, thread in ready do
		DeckHooks.wake(thread, w)
	end
	return function()
		if work == w then
			work = nil
		end
	end
end

function DeckHooks.seat(player: Player, chipId: string, retireNpc: boolean, apart: boolean): boolean
	if DeckHooks.voteShift(player, false) then
		return false
	end
	local w = seam("seat")
	return w ~= nil and w.seat(player, chipId, retireNpc, apart)
end

function DeckHooks.unseat(player: Player, line: string?, outcome: Outcome)
	local w = seam("unseat")
	if w ~= nil then
		w.unseat(player, line, outcome)
	end
end

function DeckHooks.renew(player: Player): boolean
	local w = seam("renew")
	return w ~= nil and w.renew(player)
end

function DeckHooks.job(player: Player): boolean
	local w = seam("job")
	return w ~= nil and w.job(player)
end

function DeckHooks.busy(player: Player): boolean
	local w = seam("busy")
	return w ~= nil and w.busy(player)
end

function DeckHooks.active(player: Player): boolean
	local w = seam("active")
	return w ~= nil and w.active(player)
end

-- One access request can expire. Venue startup stays subscribed until attachment or teardown.
local function awaitSeam(call: string, scope: Scope.Scope?): WorkSeam?
	if work ~= nil then
		return work
	end
	if not coroutine.isyieldable() then
		return seam(call)
	end
	local thread = coroutine.running()
	table.insert(waiting, thread)
	local cancelled = false
	if scope ~= nil then
		scope:add(function()
			cancelled = true
			local at = table.find(waiting, thread)
			if at ~= nil then
				table.remove(waiting, at)
			end
		end)
	end
	DeckHooks.delay(DeckHooks.AttachWaitSeconds, function()
		local at = table.find(waiting, thread)
		if at ~= nil and scope ~= nil then
			refuse(warnedWork, call, "still waiting for DJ shifts to attach")
		elseif at ~= nil then -- else attachWork woke it already
			table.remove(waiting, at)
			DeckHooks.wake(thread, nil)
		end
	end)
	local w: WorkSeam? = coroutine.yield()
	if scope ~= nil then
		-- A deferred wake reports an attachment that may already have gone. Select at
		-- construction, rejoining the same wait list if the next Work has yet to attach.
		while not cancelled and work == nil do
			table.insert(waiting, thread)
			coroutine.yield()
		end
		return if cancelled then nil else work
	end
	if w == nil or work ~= w then
		refuse(
			warnedWork,
			call,
			"no current Work attachment after waiting up to " .. DeckHooks.AttachWaitSeconds .. " s; refused"
		)
		return nil
	end
	return w
end

function DeckHooks.awaitWork(scope: Scope.Scope): WorkSeam?
	return awaitSeam("awaitWork", scope)
end

function DeckHooks.may(player: Player, role: string): boolean
	local w = awaitSeam("may")
	return w ~= nil and w.may(player, role)
end

function DeckHooks.claimHall(): () -> ()
	claims += 1
	local token = claims
	claim = token
	return function()
		if claim == token then
			claim = nil
		end
	end
end

function DeckHooks.hallClaimed(): boolean
	return claim ~= nil
end

return DeckHooks
