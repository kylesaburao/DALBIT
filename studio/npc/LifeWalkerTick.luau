--!strict
-- The shared walker tick (B3 of the 2026-11-01 NPC efficiency review): a walker's thread carries out its wants and,
-- between them, parks; one shared thread every Kit.Npc.Tick idles each parked walker and wakes only the ones with a new
-- want, or whose body is gone (WalkerTick's pass). It does what LifeWalkers.walkerLoop does, the wants run on the
-- walker's own thread and the idles at the same Tick, with one thread's wake per Tick instead of one per body.
--
--   LifeWalkerTick.init()         -- at start, before any walker runs: the shared thread
--   LifeWalkerTick.run(r, idle, runWant) -- the walker's thread, in place of LifeWalkers.walkerLoop(r, idle): its newest
--                                 -- want carried out by runWant (LifeWalkers.runWant, passed in so this module requires
--                                 -- nothing above it), else idle(r) and parked till the next pass; a body lent to the
--                                 -- club (r.lent, a table while lent) parks without its idle; returns once the house
--                                 -- stops or its body is gone
-- An idle runs on the shared thread, so it must not yield (animateOnly does not).
-- State: the parked walkers are LifeState.walkerTick (WalkerTick's Book), written only here.
-- Kit values: Kit.Npc.Tick.
local D = require("./LifeDeps")
local S = require("./LifeState")
local WalkerTick = require("./WalkerTick")

local C = D.Kit.Npc

-- a walker and its want: the loose records the party and staff modules make (LifeState's Record)
type Walker = any
type WantRecord = any
type RunWant = (Walker, WantRecord) -> boolean
type Idle = (Walker) -> ()

-- a parked walker: its record, its idle and its own thread
export type Entry = { r: Walker, idle: Idle, thread: thread }

local LifeWalkerTick = {}

-- its body is gone or the house stopped (LifeWalkers.walkerLoop's own test)
local function stopped(r: Walker): boolean
	return not S.alive or r.dead == true or r.npc.model.Parent == nil
end

local function pending(r: Walker): boolean
	local want = r.want
	return want ~= nil and not want.started
end

local function idleOnce(r: Walker, idle: Idle)
	local ok: boolean, err: unknown = pcall(idle, r)
	if not ok then
		warn("Life: " .. tostring(r.name) .. ": " .. tostring(err))
	end
end

local HOOKS: WalkerTick.Hooks<Entry> = table.freeze({
	state = function(e: Entry): WalkerTick.State
		return { stopped = stopped(e.r), lent = e.r.lent ~= nil, pending = pending(e.r) }
	end,
	resume = function(e: Entry)
		task.spawn(e.thread)
	end,
	idle = function(e: Entry)
		idleOnce(e.r, e.idle)
	end,
})

function LifeWalkerTick.run(r: Walker, idle: Idle, runWant: RunWant)
	local entry: Entry = { r = r, idle = idle, thread = coroutine.running() }
	while not stopped(r) do
		local want = r.want
		if r.lent == nil and want ~= nil and not want.started then
			want.started = true
			local ok, res = pcall(runWant, r, want)
			if not ok then
				warn("Life: " .. tostring(r.name) .. ": " .. tostring(res))
			end
			want.ok, want.at, want.done = ok and res == true, os.clock(), true
		else
			if r.lent == nil then
				idleOnce(r, idle)
			end
			WalkerTick.park(S.walkerTick, entry)
			coroutine.yield()
		end
	end
end

function LifeWalkerTick.init()
	task.spawn(function()
		while S.alive do
			task.wait(C.Tick)
			WalkerTick.pass(S.walkerTick, HOOKS)
		end
		-- the house stopped: a last pass wakes every parked walker, so each caller's tail runs
		WalkerTick.pass(S.walkerTick, HOOKS)
	end)
end

return LifeWalkerTick
