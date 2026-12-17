--!strict
-- A venue's crowd runner (brief 42 answer 39 item 8, answer 50): one per venue, it holds the venue's dancer count at
-- its crowd level. Each tick it reads the level's target (CrowdLevel.target with the venue's Counts), asks CrowdFlow
-- for this tick's arrivals and leavers, spawns each arrival at a keyed entrance and walks it to a free spot, and walks
-- each leaver to the exit nearest its spot, then retires it there. Logic only: no Roblox API, no Kit and no module
-- state. The caller injects the level reader and its changed signal, the switch, the tick source, the body adapter and
-- the warner, so the offline test (studio/club/tests/venuecrowd.luau) drives it with fakes; two runners share nothing.
--
--   VenueCrowd.castCounts(fixed, event, share) -> Counts
--       -- ECLIPSE's counts (answer 50) from its fixed cast, its event dancers and the Night share of them
--       -- (Kit.ClubLife.Dancers, EventDancers and NightShare, passed in): Low the fixed cast, Night the fixed cast plus
--       -- that share of the event dancers rounded down, Full the fixed cast plus every event dancer. Off is always 0
--       -- (CrowdLevel). Kit.ShowVenues.eclipse.Crowd.Counts is the same rule (the venue test checks the two agree).
--   VenueCrowd.spots(o, warn) -> { Point }
--       -- the venue's dancing spots: o.spots (an explicit list, ECLIPSE's ClubSpots pit spots) when given, else
--       -- FloorSpots.spread(o.floor, o.spread) when o.spread is (the stadium's), else FloorSpots.ring(o.floor, o.spacing,
--       -- o.inset); empty, with a warning, when it has no floor or the floor gives none
--   VenueCrowd.new(o) -> Runner
--       -- a stopped runner for one venue (Opts below); runner:start() subscribes to the level's changed signal and
--       -- the tick source, runner:stop() disconnects both and retires every body it holds (idempotent)
--   runner:count() -> number   -- the bodies staying (arriving or dancing), the count CrowdFlow holds at the target
--   runner:bodies() -> number  -- every body spawned and not yet retired, leavers included
--   runner:lost(body)          -- a body that will never stand (its build failed off the tick, VenueBuilds): off the
--                              -- runner's lists, its spot free, so the next tick admits another; nothing when the runner
--                              -- is stopped or holds no such body. ECLIPSE's bodies are built at once and never lost
--   VenueCrowd.Reason.<r>       -- the warnings' reasons: NoSpots, NoFreeSpot, NoEntrance, NoExit, SpawnFailed, and
--                               -- CrowdLevel's Unknown (the level's value as its detail)
--
-- Opts:
--   id        -- the venue's Kit.ShowVenues key (each warning's detail)
--   levels    -- the level's value table { Off, Low, Night, Full } (Kit.ShowCrowd.Level)
--   counts    -- the venue's Counts { Low, Night, Full } (Kit.ShowVenues[id].Crowd.Counts; ECLIPSE's runner holds its
--             -- extras alone, VenueRun.extraCounts)
--   flow      -- CrowdFlow's params { ArriveRate, LeaveRate } (the venue's Crowd values)
--   spots, entrances, exits -- plan points { x, y, z }: the venue's spots (VenueCrowd.spots), Entrances and Exits
--   seed      -- the venue's key seed (VenueRun.crowdSeed of its id): arrival i takes CrowdFlow.pickEntrance(entrances,
--             -- i, seed, keyed)
--   free      -- optional (spot) -> boolean: whether a spot no body of this runner holds is free of others too (ECLIPSE's
--             -- pit spots, which the fixed cast and the house's guests claim in Claims); nil: every such spot is free
--   keyed     -- KeyedRandom.unit
--   level     -- () -> string?: the venue's resolved level (unset reads as Low); the runtime reads the attribute
--             -- VenueCrowdRules.levelAttribute(Kit.ShowCrowd, id) on ReplicatedStorage.<folder>.<name> (Kit.ShowCrowd)
--   changed   -- (callback) -> disconnect: calls back when the level changes (that attribute's changed signal)
--   enabled   -- () -> boolean: the venue's crowd switch, read each tick; while false a tick does nothing and the
--             -- bodies already held stay where they are (stop() still retires them)
--   tick      -- (callback(now)) -> disconnect: the runner's clock, now in seconds
--   adapter   -- the bodies: spawn(lookIndex, at) -> Body? (nil when it fails), walkTo(body, point, done) (a new walk
--             -- replaces the body's current one; a replaced walk's done may still fire and is ignored), retire(body)
--             -- (out of sight at the exit it stands at), look(arrival) -> lookIndex (the looks provider); optional
--             -- unseen(body) skips the exit walk for a cancelled arrival still outside the world;
--             -- at(body) -> Point?: where a body that moves off its arrival spot dances now, for its exit (nil: that spot)
--   warn      -- (reason, detail?) -> (): ClubWarn's Warner shape, which says each reason and detail once
-- Leavers go newest arrival first, so the spots nearest the list's start (a spread's first dancers, nearest the stage;
-- a ring's centre) keep their dancers; an arrival takes the first free spot in the list's order.
-- Mirror of studio/club/VenueCrowd.luau in the project folder.

local CrowdFlow = require("./CrowdFlow")
local CrowdLevel = require("./CrowdLevel")
local FloorSpots = require("./FloorSpots")

local VenueCrowd = {}

export type Point = CrowdFlow.Point
export type Levels = CrowdLevel.Levels
export type Counts = CrowdLevel.Counts
export type Floor = FloorSpots.Floor
export type Spread = FloorSpots.Spread
export type Body = unknown
export type Disconnect = () -> ()
export type Warner = (reason: string, detail: string?) -> ()
export type Adapter = {
	spawn: (lookIndex: number, at: Point) -> Body?,
	walkTo: (body: Body, point: Point, done: () -> ()) -> (),
	retire: (body: Body) -> (),
	look: (arrival: number) -> number,
	unseen: ((body: Body) -> boolean)?,
	at: ((body: Body) -> Point?)?,
}
export type SpotOpts = {
	spots: { Point }?,
	floor: Floor?,
	spacing: number,
	inset: number,
	spread: FloorSpots.SpreadOpts?,
}
export type Opts = {
	id: string,
	levels: Levels,
	counts: Counts,
	flow: CrowdFlow.Params,
	spots: { Point },
	entrances: { Point },
	exits: { Point },
	seed: number,
	keyed: CrowdFlow.Keyed,
	level: () -> string?,
	changed: (callback: () -> ()) -> Disconnect,
	enabled: () -> boolean,
	tick: (callback: (now: number) -> ()) -> Disconnect,
	adapter: Adapter,
	warn: Warner,
	free: ((spot: number) -> boolean)?,
}

VenueCrowd.Reason = table.freeze({
	NoSpots = "NoSpots",
	NoFreeSpot = "NoFreeSpot",
	NoEntrance = "NoEntrance",
	NoExit = "NoExit",
	SpawnFailed = "SpawnFailed",
	Unknown = CrowdLevel.Reason.Unknown,
})
local REASON = VenueCrowd.Reason

-- a body's states: walking in to its spot, dancing on it, walking out to its exit
local STATE = table.freeze({
	Arriving = "Arriving",
	Dancing = "Dancing",
	Leaving = "Leaving",
})

type Entry = { body: Body, spot: number, state: string }

type RunnerData = {
	o: Opts,
	flowState: CrowdFlow.Flow,
	target: number,
	arrivals: number,
	staying: { Entry },
	leaving: { Entry },
	taken: { [number]: boolean },
	building: number,
	connections: { Disconnect },
	running: boolean,
}

export type Runner = {
	start: (self: Runner) -> (),
	stop: (self: Runner) -> (),
	count: (self: Runner) -> number,
	bodies: (self: Runner) -> number,
	lost: (self: Runner, body: Body) -> (),
}

function VenueCrowd.castCounts(fixed: number, event: number, share: number): Counts
	return table.freeze({
		Low = fixed,
		Night = fixed + math.floor(event * share),
		Full = fixed + event,
	})
end

function VenueCrowd.spots(o: SpotOpts, warn: Warner): { Point }
	local list = o.spots
	local floor, spread = o.floor, o.spread
	if list == nil and floor ~= nil then
		list = if spread ~= nil then FloorSpots.spread(floor, spread) else FloorSpots.ring(floor, o.spacing, o.inset)
	end
	if list == nil or #list == 0 then
		warn(REASON.NoSpots)
		return {}
	end
	return list
end

local function readTarget(d: RunnerData)
	local level = d.o.level()
	local target, reason = CrowdLevel.target(level, d.o.counts, d.o.levels)
	if reason ~= nil then
		d.o.warn(reason, if level ~= nil then level else d.o.id)
	end
	d.target = target
end

local function freeSpot(d: RunnerData): number?
	local free = d.o.free
	for i = 1, #d.o.spots do
		if d.taken[i] == nil and (free == nil or free(i)) then
			return i
		end
	end
	return nil
end

-- removes entry from list; false when the list no longer holds it (a stop() already retired it)
local function removeEntry(list: { Entry }, entry: Entry): boolean
	local i = table.find(list, entry)
	if i == nil then
		return false
	end
	table.remove(list, i)
	return true
end

local function retireLeaver(d: RunnerData, entry: Entry)
	if not d.running or entry.state ~= STATE.Leaving or not removeEntry(d.leaving, entry) then
		return
	end
	d.o.adapter.retire(entry.body)
end

local function arrive(d: RunnerData)
	local o = d.o
	local spot = freeSpot(d)
	if spot == nil then
		o.warn(REASON.NoFreeSpot, o.id)
		return
	end
	d.arrivals += 1
	local at = CrowdFlow.pickEntrance(o.entrances, d.arrivals, o.seed, o.keyed)
	if at == nil then
		o.warn(REASON.NoEntrance, o.id)
		return
	end
	-- Reserve against other ticks during construction. A stop replaces the whole reservation set.
	local reservations = d.taken
	reservations[spot] = true
	d.building += 1
	local body = o.adapter.spawn(o.adapter.look(d.arrivals), at)
	if not d.running or reservations ~= d.taken then
		if body ~= nil then
			o.adapter.retire(body)
		end
		return
	end
	d.building -= 1
	reservations[spot] = nil
	if body == nil then
		o.warn(REASON.SpawnFailed, o.id)
		return
	end
	if #d.staying >= d.target then
		o.adapter.retire(body)
		return
	end
	local free = o.free
	if free ~= nil and not free(spot) then
		local replacement = freeSpot(d)
		if replacement == nil then
			o.warn(REASON.NoFreeSpot, o.id)
			o.adapter.retire(body)
			return
		end
		spot = replacement
	end
	d.taken[spot] = true
	local entry: Entry = { body = body, spot = spot, state = STATE.Arriving }
	table.insert(d.staying, entry)
	o.adapter.walkTo(body, o.spots[spot], function()
		if d.running and entry.state == STATE.Arriving then
			entry.state = STATE.Dancing
		end
	end)
end

local function leave(d: RunnerData)
	local entry = table.remove(d.staying)
	if entry == nil then
		return
	end
	local o = d.o
	d.taken[entry.spot] = nil
	local unseen = o.adapter.unseen
	entry.state = STATE.Leaving
	if unseen ~= nil and unseen(entry.body) then
		o.adapter.retire(entry.body)
		return
	end
	table.insert(d.leaving, entry)
	local at = o.adapter.at
	local now = if at ~= nil then at(entry.body) else nil
	local exit = CrowdFlow.pickExit(o.exits, if now ~= nil then now else o.spots[entry.spot])
	if exit == nil then
		o.warn(REASON.NoExit, o.id)
		retireLeaver(d, entry)
		return
	end
	o.adapter.walkTo(entry.body, exit, function()
		retireLeaver(d, entry)
	end)
end

local function lose(d: RunnerData, body: Body)
	if not d.running then
		return
	end
	for _, list in { d.staying, d.leaving } do
		for _, entry in list do
			if entry.body == body then
				removeEntry(list, entry)
				if entry.state ~= STATE.Leaving then
					d.taken[entry.spot] = nil
				end
				return
			end
		end
	end
end

local function step(d: RunnerData, now: number)
	if not d.running or not d.o.enabled() then
		return
	end
	-- A yielding adapter can outlive this run, including through a stop and restart.
	local reservations = d.taken
	local delta = d.flowState:step(now, #d.staying + d.building, d.target)
	for _ = 1, delta.arrive do
		if not d.running or reservations ~= d.taken then
			return
		end
		arrive(d)
	end
	for _ = 1, delta.leave do
		if not d.running or reservations ~= d.taken then
			return
		end
		leave(d)
	end
end

local function start(d: RunnerData)
	if d.running then
		return
	end
	d.running = true
	readTarget(d)
	table.insert(
		d.connections,
		d.o.changed(function()
			readTarget(d)
		end)
	)
	table.insert(
		d.connections,
		d.o.tick(function(now: number)
			step(d, now)
		end)
	)
end

local function stop(d: RunnerData)
	if not d.running then
		return
	end
	d.running = false
	for _, disconnect in d.connections do
		disconnect()
	end
	table.clear(d.connections)
	for _, list in { d.staying, d.leaving } do
		for _, entry in list do
			d.o.adapter.retire(entry.body)
		end
		table.clear(list)
	end
	d.taken = {}
	d.building = 0
	d.flowState = CrowdFlow.new(d.o.flow)
end

function VenueCrowd.new(o: Opts): Runner
	local d: RunnerData = {
		o = o,
		flowState = CrowdFlow.new(o.flow),
		target = 0,
		arrivals = 0,
		staying = {},
		leaving = {},
		taken = {},
		building = 0,
		connections = {},
		running = false,
	}
	local runner: Runner = {
		start = function(_self: Runner)
			start(d)
		end,
		stop = function(_self: Runner)
			stop(d)
		end,
		count = function(_self: Runner): number
			return #d.staying
		end,
		bodies = function(_self: Runner): number
			return #d.staying + #d.leaving
		end,
		lost = function(_self: Runner, body: Body)
			lose(d, body)
		end,
	}
	return table.freeze(runner)
end

return table.freeze(VenueCrowd)
