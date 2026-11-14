--!strict
-- The club's and the stadium's side of the client-played NPC animation (brief 61 item 242): the one place the venues'
-- server code reaches the server's slot model (ServerScriptService.DalbitNpcs.NpcAnimSlots) and its names. With the
-- switch off (Kit.Npc.ClientAnim) the callers run the server-played path; on, they publish through here.
--   ClubAnim.on() -> boolean           -- the switch (NpcAnimSlots.enabled)
--   ClubAnim.names() -> NpcAnimNames  -- the slot, clock and priority names
--   ClubAnim.anim(C) -> DanceCrowd.Anim -- a dancing controller's hooks (DanceCrowd's env.anim): the switch, the clock
--                                      -- names, the Action priority (Action2 a drop move's), the server's clock and a
--                                      -- move's id (C.Anim's, Kit.ClubLife's; nil for none or 0)
--   ClubAnim.mark(npc, venue)          -- a body's venue (NpcAnimNames.Attr.Venue on its model: the VenueNames id whose
--                                      -- song its Music records are on) and its lag seed (the Seed slot: npc.name), set
--                                      -- again only when the venue or the name has changed
--   ClubAnim.play(npc, venue, slot, rec) -- mark, then the slot plays rec (NpcAnimSlots.play)
--   ClubAnim.shot(npc, id, opts?)      -- a one-shot now on the Server clock (NpcAnimSlots.shot)
--   ClubAnim.stop(npc, slot, fade?)    -- NpcAnimSlots.stop
--   ClubAnim.walk(npc, legs, isCurrent) -> boolean -- an anchored body's scripted walk (Leg: from and to feet, look the
--                                      -- horizontal way it faces, seconds), each leg a Path record stamped from one
--                                      -- start on the server clock, back to back: the body is set on a leg's start
--                                      -- pose as it is published and on its end pose once its time is up, and each
--                                      -- client moves it between (its gait from the leg's speed). A leg of no seconds
--                                      -- is a step onto its end. After each leg, a walk that isCurrent() no longer
--                                      -- answers true for, or one cut short (cancel), returns false; true once done.
--                                      -- An ended leg's record stays (the clients hold its end)
--   ClubAnim.cancel(npc)               -- the walk under way cut short: the body set where its path has it now, the
--                                      -- path removed (each client stops driving it), the walk's wait ended at once
--   ClubAnim.pose(npc, feet, look)     -- the pose write the client's runner makes too: the model pivoted to
--                                      -- CFrame.new(feet + (0, rootHeight, 0)) * CFrame.fromEulerAnglesYXZ(0, yaw, 0),
--                                      -- rootHeight HipHeight plus half the root's height (NpcBody.rootHeight's rule),
--                                      -- yaw = atan2(-look.X, -look.Z), so the yaw's look is look
-- State: a body's own on its record (animMark, its last venue and name marked; animWalk, its walk under way: the path
-- published and the waiting thread); the DalbitNpcs modules, required on first use (so the offline tests load the
-- modules that require this one), are cached here.
-- ModuleScript at ServerScriptService.DalbitClub.ClubAnim.
local ClubLifeNames = require("./ClubLifeNames")
local DanceCrowd = require("./DanceCrowd")

-- the slot model, the names and the place maths (types only here, required on first use)
type Slots = typeof(require(game:GetService("ServerScriptService").DalbitNpcs.NpcAnimSlots))
type Names = typeof(require(game:GetService("ServerScriptService").DalbitNpcs.NpcAnimNames))
type Place = typeof(require(game:GetService("ServerScriptService").DalbitNpcs.NpcAnimPlace))
type Record = DanceCrowd.Record
type PathRecord = typeof(assert(
	require(game:GetService("ServerScriptService").DalbitNpcs.NpcAnimRecord).decodePath(nil :: never),
	"a path"
))
type ShotOpts = { priority: string?, fade: number?, rate: number?, weight: number?, name: string? }
type Modules = { slots: Slots, names: Names, place: Place }

-- NpcBody's record, as this module reads it (NpcAnimSlots' Npc)
export type Npc = {
	name: string?,
	model: Model,
	animator: Animator,
	[string]: any,
}

-- one leg of a scripted walk
export type Leg = { from: Vector3, to: Vector3, look: Vector3, seconds: number }

-- one leg's wait: its thread and timer, done once woken (by its timer or by cancel)
type Wait = { thread: thread, timer: thread?, done: boolean }
-- a body's walk under way: its published path and its leg's wait
type Walking = { path: PathRecord?, wait: Wait? }

local ClubAnim = {}

local M = ClubLifeNames.Module

local modules: Modules? = nil

local function get(): Modules
	local m = modules
	if m ~= nil then
		return m
	end
	local folder = game:GetService("ServerScriptService"):WaitForChild(M.DalbitNpcs)
	local made: Modules = {
		slots = require(folder:WaitForChild(M.NpcAnimSlots)) :: Slots,
		names = require(folder:WaitForChild(M.NpcAnimNames)) :: Names,
		place = require(folder:WaitForChild(M.NpcAnimPlace)) :: Place,
	}
	modules = made
	return made
end

function ClubAnim.on(): boolean
	return get().slots.enabled()
end

function ClubAnim.names(): Names
	return get().names
end

function ClubAnim.anim(C: { Anim: { [string]: number } }): DanceCrowd.Anim
	local names = get().names
	return {
		on = ClubAnim.on,
		clock = names.Clock,
		priority = names.Priority.Action,
		shotPriority = names.Priority.Action2,
		serverNow = function(): number
			return workspace:GetServerTimeNow()
		end,
		id = function(name: string): number?
			local id = C.Anim[name]
			return if id ~= nil and id ~= 0 then id else nil
		end,
	}
end

function ClubAnim.mark(npc: Npc, venue: string)
	local name = npc.name
	local last = npc.animMark
	if name == nil or (last ~= nil and last.venue == venue and last.name == name) then
		return
	end
	npc.animMark = { venue = venue, name = name }
	local m = get()
	npc.model:SetAttribute(m.names.Attr.Venue, venue)
	m.slots.seed(npc, name)
end

function ClubAnim.play(npc: Npc, venue: string, slot: string, rec: Record)
	ClubAnim.mark(npc, venue)
	get().slots.play(npc, slot, rec)
end

function ClubAnim.shot(npc: Npc, id: number, opts: ShotOpts?)
	get().slots.shot(npc, id, opts)
end

function ClubAnim.stop(npc: Npc, slot: string, fade: number?)
	get().slots.stop(npc, slot, fade)
end

-- ---------------------------------------------------------------- poses and walks
local function yawOf(look: Vector3): number
	return math.atan2(-look.X, -look.Z)
end

local function pivot(npc: Npc, x: number, y: number, z: number, yaw: number)
	local rootHeight = npc.humanoid.HipHeight + npc.root.Size.Y / 2
	npc.model:PivotTo(CFrame.new(x, y + rootHeight, z) * CFrame.fromEulerAnglesYXZ(0, yaw, 0))
end

function ClubAnim.pose(npc: Npc, feet: Vector3, look: Vector3)
	pivot(npc, feet.X, feet.Y, feet.Z, yawOf(look))
end

local function walkingOf(npc: Npc): Walking
	local w = npc.animWalk
	if w == nil then
		w = {}
		npc.animWalk = w
	end
	return w
end

-- the walk's thread waits until server time untilT, or until cancel wakes it
local function waitUntil(w: Walking, untilT: number)
	local wait: Wait = { thread = coroutine.running(), timer = nil, done = false }
	w.wait = wait
	wait.timer = task.delay(math.max(untilT - workspace:GetServerTimeNow(), 0), function()
		if not wait.done then
			wait.done = true
			task.spawn(wait.thread)
		end
	end)
	coroutine.yield()
end

function ClubAnim.walk(npc: Npc, legs: { Leg }, isCurrent: () -> boolean): boolean
	local m = get()
	local w = walkingOf(npc)
	local start = workspace:GetServerTimeNow()
	for _, leg in legs do
		local yaw = yawOf(leg.look)
		if leg.seconds > 0 then
			local path: PathRecord = {
				clock = m.names.Clock.Server,
				start = start,
				duration = leg.seconds,
				from = { x = leg.from.X, y = leg.from.Y, z = leg.from.Z, yaw = yaw },
				to = { x = leg.to.X, y = leg.to.Y, z = leg.to.Z, yaw = yaw },
			}
			pivot(npc, leg.from.X, leg.from.Y, leg.from.Z, yaw)
			w.path = path
			m.slots.path(npc, path)
			start += leg.seconds
			waitUntil(w, start)
			if w.path ~= path or not isCurrent() then
				return false
			end
		end
		pivot(npc, leg.to.X, leg.to.Y, leg.to.Z, yaw)
	end
	w.path = nil
	return true
end

function ClubAnim.cancel(npc: Npc)
	local w: Walking? = npc.animWalk
	if w == nil then
		return
	end
	local path, wait = w.path, w.wait
	w.path, w.wait = nil, nil
	if path ~= nil then
		local m = get()
		local at = m.place.pathAt(path, workspace:GetServerTimeNow())
		pivot(npc, at.x, at.y, at.z, at.yaw)
		m.slots.clearPath(npc)
	end
	if wait ~= nil and not wait.done then
		wait.done = true
		local timer = wait.timer
		if timer ~= nil then
			task.cancel(timer)
		end
		task.spawn(wait.thread)
	end
end

return table.freeze(ClubAnim)
