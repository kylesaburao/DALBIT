--!strict
-- A show venue's DJs on their counters (brief 42 answer 39 item 8: the stadium's DJs): one runner per venue whose
-- Djs.Rotation.Kind is the counter kind (o.rotation.Counter, Kit.ShowVenueRotation's). It spawns the cast at the counters DjRotation gives, walks the
-- headliner round the ring to a new counter at each track change, and plays the hype DJs' drop move on each drop.
-- Pure Luau: every Roblox call goes through the adapters passed in, so the offline test (studio/club/tests/venuedjs.luau)
-- drives it with fakes. No module-level state: each runner keeps its own in the closure new returns, and two runners
-- share nothing. ECLIPSE's one-counter booth is the handover kind (B2B.luau) and keeps its own runtime: new rejects
-- it.
--
--   VenueDjs.REASON                        -- why new returned no runner, or why a runner warned (below)
--   VenueDjs.trackIndex(lists, key) -> number?
--       -- a track key's stable index: its 1-based position in the venue's lists flattened in order (the club set's
--       -- keys, then the hard set's: ClubLifeVenue's Venue.lists), the first occurrence; nil for an unknown key
--   VenueDjs.new(o) -> (Runner?, reason?)
--       -- the venue's runner, started: the cast spawned at its counters for o.track (DjRotation.assign for track 1,
--       -- DjRotation.at for a later one, so a restarted server lands on the same counters), each at its counter's
--       -- Stand facing its Facing, and the track and drop signals connected. With o.adapters.enabled() false at new,
--       -- nothing is spawned or connected and the runner's stop does nothing. nil and the reason when the venue's
--       -- data can't run (Kind not o.rotation.Counter, Every not o.rotation.Track, or DjRotation.assign's TOO_FEW_COUNTERS,
--       -- DUPLICATE_STATION, EMPTY_CAST).
--   Runner.stop()                          -- removes the bodies and disconnects both signals; idempotent
--   Runner.assignment() -> Assignment      -- the counters the DJs hold now (or are walking to)
--
-- Track identity: trackChanged gives a number (the track's index in the show's sequence, 1 the first) or a string
-- (a track key, turned into trackIndex(o.lists, key)). The index after the current one moves by DjRotation.next; any
-- other index lands on DjRotation.at(index), the same counters a server restarted at that index finds, and the
-- headliner walks there from the counter it holds. The current index again is ignored; an unknown key or an index
-- that is not a positive integer warns and is ignored.
-- The walk: DjRotation.ringPath from the headliner's counter to its new one (o.djs.Lane, o.djs.Step), then face its
-- Facing. A track change while a walk is under way finishes that walk at once (place onto its target, facing its
-- Facing) and starts the new one from there; the superseded walk's late done is ignored. A failed ringPath places the
-- headliner on its new Stand.
-- On stage: o.djs.OnStage DJs spawn and rotate, the first of the cast (the headliner, then the hype DJs in Cast's order);
-- the rest of the cast has no body or counter. nil puts the whole cast on stage. More than the cast warns and spawns the
-- whole cast.
-- Drops: each hype DJ plays o.dropMove (a Kit value, the venue's Djs drop move); the headliner keeps mixing.
-- enabled() is read again at each track change and drop: off, the event is ignored.
-- Warnings go through adapters.warn, each reason at most once per runner (they repeat every track otherwise).
-- ModuleScript at ServerScriptService.DalbitClub.VenueDjs. Mirror of studio/club/VenueDjs.luau.
local DjRotation = require("./DjRotation")

type Point = DjRotation.Point
type Assignment = DjRotation.Assignment
type Keyed = DjRotation.Keyed

local VenueDjs = {}

local MODULE = "VenueDjs: "
local HEADLINER = 1 -- cast index 1, DjRotation's seats[1]
local FIRST_TRACK = 1

VenueDjs.REASON = table.freeze({
	HANDOVER_KIND = "the handover kind is B2B's (ECLIPSE's booth), not a counter rotation",
	UNKNOWN_KIND = "Djs.Rotation.Kind is not a known rotation kind",
	UNKNOWN_EVERY = "Djs.Rotation.Every is not the track cadence (the counter rotation moves at each track change)",
	UNSEATED = "a hype DJ has no counter and is not spawned",
	STAGE_OVER_CAST = "Djs.OnStage is more than the cast: the whole cast is on stage",
	UNKNOWN_TRACK = "a track change names an unknown key or an index that is not a positive integer",
	NO_PATH = "no ring path for the headliner's walk: it is placed on its new counter",
})

-- a venue counter (the venue data's Counters entry, plan points): its station, the DJ's stand and the yaw it faces
export type Counter = { Station: string, Stand: Point, Facing: number }
export type Cast<Look> = { Headliner: Look, Hype: { Look } }
export type Rotation = { Kind: string, Every: string | number }
-- the rotation kinds' and cadences' names (Kit.ShowVenueRotation): Handover (ECLIPSE's B2B), Counter, Track
export type RotationNames = { Handover: string, Counter: string, Track: string }
-- the venue's Kit.ShowVenues[id].Djs (Lane and Step: DjRotation.PathCfg's)
export type Djs<Look> = { Cast: Cast<Look>, OnStage: number?, Rotation: Rotation, Lane: number, Step: number }
export type TrackId = number | string
export type Adapters<Look, Body> = {
	enabled: () -> boolean,
	spawn: (look: Look, at: Point, yaw: number) -> Body,
	remove: (body: Body) -> (),
	-- walks body along points, calling done when it arrives
	walkPath: (body: Body, points: { Point }, done: () -> ()) -> (),
	-- sets body onto at, facing yaw, at once (it ends any walk the body is on)
	place: (body: Body, at: Point, yaw: number) -> (),
	face: (body: Body, yaw: number) -> (),
	play: (body: Body, moveName: string) -> (),
	-- each subscribes and returns its disconnect
	trackChanged: (callback: (track: TrackId) -> ()) -> () -> (),
	onDrop: (callback: () -> ()) -> () -> (),
	warn: (message: string) -> (),
}
export type Opts<Look, Body> = {
	id: string, -- the venue's id: the rotation's seed, and its name in warnings
	counters: { Counter }, -- in ring order
	centre: Point, -- the venue's Floor.Centre
	djs: Djs<Look>,
	lists: { { string } }, -- the venue's track keys (ClubLifeVenue's Venue.lists), for key track ids
	dropMove: string,
	track: TrackId?, -- the show's current track on start (nil: the first)
	keyed: Keyed, -- KeyedRandom (unit, fromInt)
	rotation: RotationNames, -- Kit.ShowVenueRotation
	adapters: Adapters<Look, Body>,
}
export type Runner = {
	stop: () -> (),
	assignment: () -> Assignment,
}

function VenueDjs.trackIndex(lists: { { string } }, key: string): number?
	local index = 0
	for _, list in lists do
		for _, k in list do
			index += 1
			if k == key then
				return index
			end
		end
	end
	return nil
end

-- the track's index, or nil when it names no track
local function indexOf(lists: { { string } }, track: TrackId): number?
	if type(track) == "string" then
		return VenueDjs.trackIndex(lists, track)
	end
	if track >= FIRST_TRACK and track == math.floor(track) then
		return track
	end
	return nil
end

local function checkRotation(rotation: Rotation, names: RotationNames): string?
	if rotation.Kind == names.Handover then
		return VenueDjs.REASON.HANDOVER_KIND
	elseif rotation.Kind ~= names.Counter then
		return VenueDjs.REASON.UNKNOWN_KIND
	elseif rotation.Every ~= names.Track then
		return VenueDjs.REASON.UNKNOWN_EVERY
	end
	return nil
end

-- the stations in ring order, each station's counter, and the counters as DjRotation reads them
local function counterMap(counters: { Counter }): ({ string }, { [string]: Counter }, { DjRotation.Counter })
	local stations, byStation, ring = {}, {}, {}
	for _, c in counters do
		table.insert(stations, c.Station)
		byStation[c.Station] = c
		table.insert(ring, { Station = c.Station, Stand = c.Stand })
	end
	return stations, byStation, ring
end

-- the DJs on stage: Djs.OnStage, the whole cast with none or with more than the cast
local function onStage<Look>(djs: Djs<Look>): number
	local castSize = 1 + #djs.Cast.Hype
	return if djs.OnStage == nil then castSize else math.min(djs.OnStage, castSize)
end

-- the assignment for the start track: nil and the reason when DjRotation can't seat the DJs on stage
local function startAssignment<Look, Body>(o: Opts<Look, Body>, stations: { string }): (Assignment?, string?)
	local castSize = onStage(o.djs)
	local start = FIRST_TRACK
	if o.track ~= nil then
		local index = indexOf(o.lists, o.track)
		if index == nil then
			o.adapters.warn(MODULE .. o.id .. ": " .. VenueDjs.REASON.UNKNOWN_TRACK .. "; starting on the first track")
		else
			start = index
		end
	end
	local a, _, reason = DjRotation.at(stations, castSize, start, o.id, o.keyed, o.rotation.Counter)
	return a, reason
end

-- a runner that runs nothing (enabled() was off at new)
local function idleRunner(a: Assignment): Runner
	return {
		stop = function() end,
		assignment = function()
			return a
		end,
	}
end

function VenueDjs.new<Look, Body>(o: Opts<Look, Body>): (Runner?, string?)
	local rejected = checkRotation(o.djs.Rotation, o.rotation)
	if rejected ~= nil then
		return nil, rejected
	end
	local stations, byStation, ring = counterMap(o.counters)
	local start, reason = startAssignment(o, stations)
	if start == nil then
		return nil, reason
	end
	local ad = o.adapters
	local warned: { [string]: boolean } = {}
	local function warnOnce(why: string)
		if not warned[why] then
			warned[why] = true
			ad.warn(MODULE .. o.id .. ": " .. why)
		end
	end
	if reason ~= nil then
		warnOnce(reason)
	end
	if o.djs.OnStage ~= nil and o.djs.OnStage > start.castSize then
		warnOnce(VenueDjs.REASON.STAGE_OVER_CAST)
	end
	if not ad.enabled() then
		return idleRunner(start)
	end

	local current: Assignment = start
	local bodies: { [number]: Body } = {}
	for i = 1, start.castSize do
		local station = start.seats[i]
		if station == nil then
			warnOnce(VenueDjs.REASON.UNSEATED)
		else
			local look = if i == HEADLINER then o.djs.Cast.Headliner else o.djs.Cast.Hype[i - HEADLINER]
			local c = byStation[station]
			bodies[i] = ad.spawn(look, c.Stand, c.Facing)
		end
	end
	local headliner = bodies[HEADLINER]
	local cfg: DjRotation.PathCfg = { Lane = o.djs.Lane, Step = o.djs.Step }
	local walk = 0 -- the walk under way's number (0: none); a done for another number is stale
	local walkTo: Counter? = nil -- the walk under way's target
	local stopped = false

	-- ends a walk under way at once, on its target and facing its Facing
	local function finishWalk()
		if walkTo ~= nil then
			ad.place(headliner, walkTo.Stand, walkTo.Facing)
		end
		walkTo = nil
	end

	local function walkHeadliner(from: string, to: string)
		local target = byStation[to]
		local path, why = DjRotation.ringPath(ring, o.centre, from, to, cfg)
		if path == nil then
			warnOnce(VenueDjs.REASON.NO_PATH .. " (" .. tostring(why) .. ")")
			ad.place(headliner, target.Stand, target.Facing)
			return
		end
		walk += 1
		local mine = walk
		walkTo = target
		ad.walkPath(headliner, path, function()
			if stopped or mine ~= walk or walkTo ~= target then
				return -- superseded or stopped: the newer move owns the body
			end
			walkTo = nil
			ad.face(headliner, target.Facing)
		end)
	end

	local function onTrack(track: TrackId)
		if stopped or not ad.enabled() then
			return
		end
		local index = indexOf(o.lists, track)
		if index == nil then
			warnOnce(VenueDjs.REASON.UNKNOWN_TRACK)
			return
		elseif index == current.track then
			return
		end
		local after: Assignment?, why: string? = nil, nil
		if index == current.track + 1 then
			local nextA, _, nextWhy = DjRotation.next(current, index, o.id, o.keyed)
			after, why = nextA, nextWhy
		else
			local atA, _, atWhy = DjRotation.at(stations, current.castSize, index, o.id, o.keyed, current.kind)
			after, why = atA, atWhy
		end
		if why ~= nil then
			warnOnce(why)
		end
		if after == nil then
			return
		end
		if after.track ~= index then
			-- no free counter: the seats stand, and the runner is on this track all the same
			after = table.clone(after)
			after.track = index
		end
		finishWalk()
		local from, to = current.seats[HEADLINER], after.seats[HEADLINER]
		current = after
		if from ~= to then
			walkHeadliner(from, to)
		end
	end

	local function onDrop()
		if stopped or not ad.enabled() then
			return
		end
		for i, body in bodies do
			if i ~= HEADLINER then
				ad.play(body, o.dropMove)
			end
		end
	end

	local disconnects = { ad.trackChanged(onTrack), ad.onDrop(onDrop) }

	return {
		stop = function()
			if stopped then
				return
			end
			stopped = true
			walk += 1
			walkTo = nil
			for _, disconnect in disconnects do
				disconnect()
			end
			for _, body in bodies do
				ad.remove(body)
			end
			table.clear(bodies)
		end,
		assignment = function()
			return current
		end,
	}
end

return table.freeze(VenueDjs)
