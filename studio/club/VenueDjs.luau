--!strict
-- A show venue's DJs at its DJ sets (brief 53: the stadium's two CDJ sets): one runner per venue whose Djs.Rotation.Kind
-- is the set kind (o.rotation.Set, Kit.ShowVenueRotation's). The DJs on stage play back to back at one set, each on a
-- stand, the one playing passing at each track change; after a run of tracks (DjRotation.runAt) they walk together to
-- the next set; the hype DJs play the drop move on each drop. Pure Luau: every Roblox call goes through the adapters
-- passed in, so the offline test (studio/club/tests/venuedjs.luau) drives it with fakes. No module-level state: each
-- runner keeps its own in the closure new returns, and two runners share nothing. ECLIPSE's one-counter booth is the
-- handover kind (B2B.luau) and keeps its own runtime: new rejects it.
--
--   VenueDjs.REASON                        -- why new returned no runner, or why a runner warned (below)
--   VenueDjs.trackIndex(lists, key) -> number?
--       -- a track key's stable index: its 1-based position in the venue's lists flattened in order (the club set's
--       -- keys, then the hard set's: ClubLifeVenue's Venue.lists), the first occurrence; nil for an unknown key
--   VenueDjs.new(o) -> (Runner?, reason?)
--       -- the venue's runner, started: the DJs on stage spawned at the stands of the set DjRotation.runAt gives for the
--       -- start play, each facing its set's Facing, and the track and drop signals connected. With o.adapters.enabled()
--       -- false at new, nothing is spawned or connected and the runner's stop does nothing. nil and the reason when the
--       -- venue's data can't run (Kind not o.rotation.Set, Every not o.rotation.Track, no set with a stand, or
--       -- DjRotation.runAt's NO_SETS or BAD_RUN).
--   Runner.stop()                          -- removes the bodies and disconnects the signals; idempotent
--   Runner.state() -> State                -- the play now, the set the stage stands at and the stand playing
--   Runner.onStand(i) -> boolean           -- whether cast member i (1 the headliner) holds a stand now
--   Runner.hold(on, spot?)                 -- the house hold while a player holds the decks (DjHold's machine; below)
--   Runner.holding() -> string             -- the hold's phase now (DjHold.Phase)
--
-- Plays: the start play is o.track's index (trackIndex for a key; 1 with none, or warned when it names no track), and
-- every change of track after it is the next play, whatever its key: the playlist shuffles, so a key's index says nothing
-- of the order. The first track signal after a start with no o.track only names the track playing.
-- Stands: the DJs on stage (o.djs.OnStage, the whole cast with none; more than the cast warns and puts the whole cast on;
-- more than the sets' fewest stands warns and puts that many on) take stands 1..onStage in order: the headliner stand 1,
-- the hype DJ in slot j stand j + 1. A DJ keeps its stand index from set to set.
-- Playing: the stand DjRotation.playing gives for the play; its DJ is the one playing (adapters.role true; every other
-- DJ false), the DJ DjRoster.at names for that slot when it swaps. Spawning gives each body its role for the start.
-- The stage (brief 53 items 3 and 14, for the clients' DJ front lights): adapters.stage(set, stand) gives the set the stage
-- stands at (its DjSet's Set number) and the stand playing there, once before the start spawns and again at each track change
-- that moves either; at a change of set it moves as the walk starts, with that set's first track.
-- The group walk: when the play's run is at another set, every DJ on its stand there (a DJ swapping in may already stand
-- at the new set) walks DjRotation.bandPath from its stand to the same stand at the new set, round the side o.djs.WalkVia
-- names (o.djs.Lane and Step), then faces the new set's Facing. A change while a walk is under way finishes it at once (place onto its target, facing its set's Facing); a
-- superseded walk's late done is ignored; a failed path places the DJ on its new stand (warned once).
-- Swaps (o.swap, with a route and fewer on stage than the cast; brief 46 item 25, brief 53 item 14): the whole cast
-- spawns, the DJs DjRoster.at gives for the start at their stands and the rest at their waiting spots, and DjSwaps runs
-- each change, its ways to every slot's stand at every set made at new (DjSwapRoute.paths with that set's stands as the
-- ring, station the stand's index). A route whose paths can't be made warns and runs no swaps, as with no o.swap: the
-- rest of the cast then has no body.
-- Drops: each DJ on its stand but the one playing and those walking plays o.dropMove (a Kit value, the venue's Djs drop
-- move), adapters.play's speak telling whether it says its line (DjHold.speaks). enabled() is read again at each track
-- change and drop: off, the event is ignored.
-- The hold (brief 61 item 181; DjHold's phases and rules): hold(true, spot) finishes any walk, then the group walks to the
-- main set (o.sets[1]) as a set change does, the DJs at spot.room's stands to their stand stepped spot.back studs away
-- from the counter (against the set's Facing); the stage gives the main set and spot.stand (the player's), and the
-- rotation, its swaps and the drop lines hold: a track change names the track alone. hold(false) finishes any walk and
-- steps those DJs back onto their stands; the lines and the stage's stand playing come back at once, and the next track
-- change is the next play from the held counter, walking to its run's set. The hold is Held once no walk is under way
-- (a body with no walk adapter's done stays Holding, which behaves alike). A hold with no spot is warned and makes no room.
-- Warnings go through adapters.warn, each reason at most once per runner (they repeat every track otherwise).
-- ModuleScript at ServerScriptService.DalbitClub.VenueDjs. Mirror of studio/club/VenueDjs.luau.
local DjHold = require("./DjHold")
local DjRoster = require("./DjRoster")
local DjRotation = require("./DjRotation")
local DjSwapRoute = require("./DjSwapRoute")
local DjSwaps = require("./DjSwaps")

type Point = DjRotation.Point
type Keyed = DjRotation.Keyed

local VenueDjs = {}

local MODULE = "VenueDjs: "
local HEADLINER = 1 -- cast index 1, on stand 1
local MAIN_SET = 1 -- o.sets' first: the set the hold gathers the group at
local FIRST_TRACK = 1

VenueDjs.REASON = table.freeze({
	HANDOVER_KIND = "the handover kind is B2B's (ECLIPSE's booth), not a set rotation",
	UNKNOWN_KIND = "Djs.Rotation.Kind is not a known rotation kind",
	UNKNOWN_EVERY = "Djs.Rotation.Every is not the track cadence (the set rotation moves at each track change)",
	NO_STANDS = "no DJ set has a stand",
	FEW_STANDS = "a DJ set has fewer stands than DJs on stage: the rest are not spawned",
	STAGE_OVER_CAST = "Djs.OnStage is more than the cast: the whole cast is on stage",
	UNKNOWN_TRACK = "the start track names an unknown key or an index that is not a positive integer",
	NO_PATH = "no path for a DJ's walk to the other set: it is placed on its new stand",
	NO_SWAPS = "the swap route can't be made: no swaps, the DJs on stage stay on and the rest are not spawned",
	NO_HOLD_SPOT = "a hold named no spot: the DJs make no room and the stage keeps the stand playing",
})

-- a venue DJ set (the venue data's Sets entry, plan points): its id, number, the yaw its DJs face (radians from plan
-- +x) and its stands, left to right as they face
export type DjSet = { Id: string, Set: number, Facing: number, Stands: { Point } }
-- the DJs' walk band: radii about the floor's centre, and Via, the yaw (radians from plan +x) of the side the walk
-- between two sets passes
export type Band = { R0: number, R1: number, Via: number }
export type Cast<Look> = { Headliner: Look, Hype: { Look } }
export type Rotation = { Kind: string, Every: string | number }
-- the rotation kinds' and cadences' names (Kit.ShowVenueRotation): Handover (ECLIPSE's B2B), Set, Track
export type RotationNames = { Handover: string, Set: string, Track: string }
-- the venue's Kit.ShowVenues[id].Djs (Lane and Step: DjRotation.PathCfg's; Run: DjRotation.runAt's) and WalkVia, its
-- geometry's Walk.Via (radians)
export type Djs<Look> = {
	Cast: Cast<Look>,
	OnStage: number?,
	Rotation: Rotation,
	Lane: number,
	Step: number,
	Run: { number },
	WalkVia: number,
}
export type TrackId = number | string
export type Adapters<Look, Body> = {
	enabled: () -> boolean,
	-- a body in look at at, facing yaw; playing: whether it is the DJ playing
	spawn: (look: Look, at: Point, yaw: number, playing: boolean) -> Body,
	remove: (body: Body) -> (),
	-- walks body along points, calling done when it arrives
	walkPath: (body: Body, points: { Point }, done: () -> ()) -> (),
	-- sets body onto at, facing yaw, at once (it ends any walk the body is on)
	place: (body: Body, at: Point, yaw: number) -> (),
	face: (body: Body, yaw: number) -> (),
	-- plays moveName on body; speak: whether the DJ says its line with it
	play: (body: Body, moveName: string, speak: boolean) -> (),
	-- whether body is the DJ playing now (called only when that changes)
	role: (body: Body, playing: boolean) -> (),
	-- the set the stage stands at (its DjSet's Set number) and the stand playing there (called only when either changes)
	stage: (set: number, stand: number) -> (),
	-- each subscribes and returns its disconnect
	trackChanged: (callback: (track: TrackId) -> ()) -> () -> (),
	onDrop: (callback: () -> ()) -> () -> (),
	warn: (message: string) -> (),
}
-- a venue's swaps: the way, the seconds a held door takes, the signal of the seconds left and the walk's adapters
export type Swap<Body> = {
	route: DjSwapRoute.Route,
	doorTime: number,
	-- subscribes to the seconds to the next track's start (nil while unknown) and the seconds now, called each tick; returns
	-- its disconnect
	clock: (callback: (left: number?, now: number) -> ()) -> () -> (),
	adapters: DjSwaps.Adapters<Body>,
}
export type Opts<Look, Body> = {
	id: string, -- the venue's id: the rotation's seed, and its name in warnings
	sets: { DjSet }, -- in order, the main set first
	centre: Point, -- the venue's Floor.Centre
	djs: Djs<Look>,
	lists: { { string } }, -- the venue's track keys (ClubLifeVenue's Venue.lists), for a key start track
	dropMove: string,
	track: TrackId?, -- the show's current track on start (nil: the first)
	keyed: Keyed, -- KeyedRandom (unit, fromInt)
	rotation: RotationNames, -- Kit.ShowVenueRotation
	adapters: Adapters<Look, Body>,
	swap: Swap<Body>?,
}
export type State = { play: number, set: number, playing: number }
-- where a hold puts the stage at the main set: the stand published for the player (its DJ front light), the stands whose
-- DJs step back to make room, and how far, in studs
export type HoldSpot = { stand: number, room: { number }, back: number }
export type Runner = {
	stop: () -> (),
	state: () -> State,
	onStand: (i: number) -> boolean,
	hold: (on: boolean, spot: HoldSpot?) -> (),
	holding: () -> string,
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
	elseif rotation.Kind ~= names.Set then
		return VenueDjs.REASON.UNKNOWN_KIND
	elseif rotation.Every ~= names.Track then
		return VenueDjs.REASON.UNKNOWN_EVERY
	end
	return nil
end

-- the fewest stands a set has (0 with no sets)
local function fewestStands(sets: { DjSet }): number
	local fewest = if #sets > 0 then math.huge else 0
	for _, set in sets do
		fewest = math.min(fewest, #set.Stands)
	end
	return fewest
end

-- the start play: o.track's index, the first with none or when it names no track (warned)
local function startPlay<Look, Body>(o: Opts<Look, Body>, warnOnce: (string) -> ()): number
	if o.track == nil then
		return FIRST_TRACK
	end
	local index = indexOf(o.lists, o.track)
	if index == nil then
		warnOnce(VenueDjs.REASON.UNKNOWN_TRACK .. "; starting on the first track")
		return FIRST_TRACK
	end
	return index
end

-- a runner that runs nothing (enabled() was off at new)
local function idleRunner(state: State): Runner
	return {
		stop = function() end,
		state = function()
			return state
		end,
		onStand = function(): boolean
			return false
		end,
		hold = function() end,
		holding = function(): string
			return DjHold.Phase.Free
		end,
	}
end

-- where a DJ at stand stands at set: its stand, stepped back against the set's Facing when the hold's room names it
local function placeAt(set: DjSet, stand: number, spot: HoldSpot?): Point
	local p = set.Stands[stand]
	if spot == nil or table.find(spot.room, stand) == nil then
		return p
	end
	return { x = p.x - spot.back * math.cos(set.Facing), y = p.y - spot.back * math.sin(set.Facing), z = p.z }
end

local function samePoint(p: Point, q: Point): boolean
	return p.x == q.x and p.y == q.y and p.z == q.z
end

-- what swaps need of the data: every set's slots' ways; nil and the reason when the route can't make them
type SwapPlan =
	{ hype: number, onHype: number, ways: DjSwaps.Ways, standYaw: { [number]: number }, spotYaw: { number } }
local function swapPlan<Look, Body>(o: Opts<Look, Body>, swap: Swap<Body>, onStage: number): (SwapPlan?, string?)
	local hype, onHype = #o.djs.Cast.Hype, onStage - HEADLINER
	if not DjRoster.swaps(hype, onHype) or #swap.route.spots < hype - onHype then
		return nil, nil
	end
	local cfg: DjRotation.PathCfg = { Lane = o.djs.Lane, Step = o.djs.Step }
	local ways: DjSwaps.Ways, standYaw, spotYaw = {}, {}, {}
	for spot = 1, hype - onHype do
		spotYaw[spot] = swap.route.spots[spot].yaw
	end
	for s, set in o.sets do
		local ring: { DjRotation.Counter } = {}
		for i, p in set.Stands do
			table.insert(ring, { Station = tostring(i), Stand = p })
		end
		standYaw[s], ways[s] = set.Facing, {}
		for slot = 1, onHype do
			ways[s][slot] = {}
			for spot = 1, hype - onHype do
				local up, down, why =
					DjSwapRoute.paths(swap.route, ring, o.centre, tostring(HEADLINER + slot), spot, cfg)
				if up == nil or down == nil then
					return nil, why
				end
				ways[s][slot][spot] = { up = up, down = down }
			end
		end
	end
	return { hype = hype, onHype = onHype, ways = ways, standYaw = standYaw, spotYaw = spotYaw }, nil
end

-- the DJs on stage: Djs.OnStage, the whole cast with none or more than the cast, no more than stands
local function onStageOf<Look, Body>(o: Opts<Look, Body>, warnOnce: (string) -> ()): number
	local castSize = 1 + #o.djs.Cast.Hype
	local wanted = if o.djs.OnStage == nil then castSize else o.djs.OnStage
	if wanted > castSize then
		warnOnce(VenueDjs.REASON.STAGE_OVER_CAST)
	end
	local stands = fewestStands(o.sets)
	if math.min(wanted, castSize) > stands then
		warnOnce(VenueDjs.REASON.FEW_STANDS)
	end
	return math.min(wanted, castSize, stands)
end

-- the cast member at stand for play: the headliner at stand 1, a hype DJ by its slot (DjRoster.at when it swaps)
local function castAt(stand: number, play: number, plan: SwapPlan?): number
	if stand == HEADLINER or plan == nil then
		return stand
	end
	for _, seat in DjRoster.at(play, plan.hype, plan.onHype).on do
		if HEADLINER + seat.slot == stand then
			return seat.cast
		end
	end
	return stand
end

-- a running venue's parts, shared by its signal handlers
type Live<Body> = {
	state: State,
	onStage: number,
	plan: SwapPlan?,
	bodies: { [number]: Body },
	stands: { [number]: number },
	swaps: DjSwaps.Swaps?,
	playingCast: number,
	-- the set number and stand last given to adapters.stage
	staged: { set: number, stand: number },
	warnOnce: (string) -> (),
}
-- a DJ's walk to the other set under way: its target (a done for a walk no longer under way is stale)
type Walking = { at: Point, yaw: number }

-- the stand cast i holds now and the set it stands at, nil off stage
local function standOf<Body>(live: Live<Body>, i: number): (number?, number)
	if i == HEADLINER or live.swaps == nil then
		return live.stands[i], live.state.set
	end
	local slot, set = live.swaps.slotOf(i)
	return if slot ~= nil then HEADLINER + slot else nil, if set ~= nil then set else live.state.set
end

-- the track and drop handlers connected, and the runner over them
local function connect<Look, Body>(o: Opts<Look, Body>, live: Live<Body>): Runner
	local ad, state, swaps = o.adapters, live.state, live.swaps
	local cfg: DjRotation.PathCfg = { Lane = o.djs.Lane, Step = o.djs.Step }
	local walking: { [number]: Walking } = {}
	local stopped = false
	local lastTrack: TrackId? = o.track
	local phase = DjHold.Phase.Free
	local spot: HoldSpot? = nil -- the hold's, while it holds
	local stepped: { [number]: Point } = {} -- where a DJ stepped back from its stand stands

	-- ends every walk under way at once, on its target and facing its set's way
	local function finishWalks()
		for i, w in walking do
			ad.place(live.bodies[i], w.at, w.yaw)
		end
		table.clear(walking)
	end

	-- the hold's Arrived once no walk is under way
	local function arrivedIfStill()
		if next(walking) == nil then
			phase = DjHold.step(phase, DjHold.Event.Arrived)
		end
	end

	local function walkAlong(i: number, body: Body, path: { Point }, w: Walking)
		walking[i] = w
		ad.walkPath(body, path, function()
			if stopped or walking[i] ~= w then
				return -- superseded or stopped: the newer move owns the body
			end
			walking[i] = nil
			ad.face(body, w.yaw)
			arrivedIfStill()
		end)
	end

	-- every DJ on its stand walks to its place at set (placeAt with room): from another set round the band, at set a step
	local function walkTo(set: number, room: HoldSpot?)
		local to = o.sets[set]
		for i, body in live.bodies do
			local stand, at = standOf(live, i)
			if stand ~= nil then
				local off = stepped[i]
				local from = if off ~= nil then off else o.sets[at].Stands[stand]
				local target = placeAt(to, stand, room)
				if target ~= to.Stands[stand] then
					stepped[i] = target
				else
					stepped[i] = nil
				end
				local w: Walking = { at = target, yaw = to.Facing }
				if at ~= set then
					local path, why = DjRotation.bandPath(from, target, o.centre, cfg, o.djs.WalkVia)
					if path == nil then
						live.warnOnce(VenueDjs.REASON.NO_PATH .. " (" .. tostring(why) .. ")")
						ad.place(body, target, to.Facing)
					else
						walkAlong(i, body, path, w)
					end
				elseif not samePoint(from, target) then
					walkAlong(i, body, { target }, w)
				end
			end
		end
	end

	-- the stage for the play now (the hold's stand for the player while frozen), given when it moved
	local function passStage()
		local set, stand = o.sets[state.set].Set, state.playing
		if DjHold.frozen(phase) and spot ~= nil then
			stand = spot.stand
		end
		if set ~= live.staged.set or stand ~= live.staged.stand then
			live.staged.set, live.staged.stand = set, stand
			ad.stage(set, stand)
		end
	end

	-- the DJ playing for the play now
	local function passRole()
		local cast = castAt(state.playing, state.play, live.plan)
		if cast ~= live.playingCast then
			local was, now = live.bodies[live.playingCast], live.bodies[cast]
			if was ~= nil then
				ad.role(was, false)
			end
			if now ~= nil then
				ad.role(now, true)
			end
			live.playingCast = cast
		end
	end

	local function onTrack(track: TrackId)
		if stopped or not ad.enabled() or lastTrack == track then
			return
		end
		local changed = lastTrack ~= nil
		lastTrack = track
		if not changed then
			return -- the first signal names the track playing
		end
		local effects: DjHold.Effects
		phase, effects = DjHold.step(phase, DjHold.Event.Track)
		if not effects.rotate then
			return -- held: the track is the deck's, and the rotation waits
		end
		state.play += 1
		if swaps ~= nil then
			swaps.trackChanged()
		end
		local run, why = DjRotation.runAt(state.play, #o.sets, o.id, o.keyed, o.djs.Run)
		if run == nil then
			live.warnOnce(tostring(why))
		elseif run.set ~= state.set then
			finishWalks()
			walkTo(run.set, nil)
			state.set = run.set
			if swaps ~= nil then
				swaps.setChanged(run.set)
			end
		end
		state.playing = DjRotation.playing(state.play, live.onStage)
		passRole()
		passStage()
	end

	local function onDrop()
		if stopped or not ad.enabled() then
			return
		end
		local speak = DjHold.speaks(phase)
		for i, body in live.bodies do
			if i ~= live.playingCast and walking[i] == nil and standOf(live, i) ~= nil then
				ad.play(body, o.dropMove, speak)
			end
		end
	end

	-- the group to the main set with the hold's room made
	local function gather(at: HoldSpot?)
		spot = at
		finishWalks()
		walkTo(MAIN_SET, at)
		if state.set ~= MAIN_SET then
			state.set = MAIN_SET
			if swaps ~= nil then
				swaps.setChanged(MAIN_SET)
			end
		end
		arrivedIfStill()
	end

	local function hold(on: boolean, at: HoldSpot?)
		if stopped then
			return
		end
		if on and at == nil then
			live.warnOnce(VenueDjs.REASON.NO_HOLD_SPOT)
		end
		local effects: DjHold.Effects
		phase, effects = DjHold.step(phase, if on then DjHold.Event.Hold else DjHold.Event.Release)
		if effects.gather then
			gather(at)
		elseif effects.restore then
			finishWalks()
			walkTo(state.set, nil)
			spot = nil
		end
		passStage()
	end

	local disconnects = { ad.trackChanged(onTrack), ad.onDrop(onDrop) }
	if swaps ~= nil and o.swap ~= nil then
		local running = swaps
		table.insert(
			disconnects,
			o.swap.clock(function(left: number?, now: number)
				if lastTrack ~= nil and not DjHold.frozen(phase) then
					running.clock(left, now)
				end
			end)
		)
	end

	return {
		stop = function()
			if stopped then
				return
			end
			stopped = true
			table.clear(walking)
			if swaps ~= nil then
				swaps.stop()
			end
			for _, disconnect in disconnects do
				disconnect()
			end
			for _, body in live.bodies do
				ad.remove(body)
			end
			table.clear(live.bodies)
		end,
		state = function()
			return table.clone(state)
		end,
		onStand = function(i: number): boolean
			return live.bodies[i] ~= nil and standOf(live, i) ~= nil
		end,
		hold = hold,
		holding = function(): string
			return phase
		end,
	}
end

-- the running half of new: the bodies spawned, the signals connected
local function runVenue<Look, Body>(
	o: Opts<Look, Body>,
	state: State,
	onStage: number,
	plan: SwapPlan?,
	warnOnce: (string) -> ()
): Runner
	local ad = o.adapters
	local bodies: { [number]: Body } = {}
	local stands: { [number]: number } = {} -- the stand of each DJ on stage without swaps (cast i at stand i)
	local playingCast = castAt(state.playing, state.play, plan)
	-- given before the spawns, which may yield
	local staged = { set = o.sets[state.set].Set, stand = state.playing }
	ad.stage(staged.set, staged.stand)
	local function lookOf(i: number): Look
		return if i == HEADLINER then o.djs.Cast.Headliner else o.djs.Cast.Hype[i - HEADLINER]
	end
	local function spawnAt(cast: number, stand: number)
		local set = o.sets[state.set]
		bodies[cast] = ad.spawn(lookOf(cast), set.Stands[stand], set.Facing, cast == playingCast)
	end

	local swaps: DjSwaps.Swaps? = nil
	if plan ~= nil and o.swap ~= nil then
		local roster = DjRoster.at(state.play, plan.hype, plan.onHype)
		spawnAt(HEADLINER, HEADLINER)
		for _, seat in roster.on do
			spawnAt(seat.cast, HEADLINER + seat.slot)
		end
		for _, waiter in roster.off do
			local spot = o.swap.route.spots[waiter.spot]
			bodies[waiter.cast] = ad.spawn(lookOf(waiter.cast), spot.at, spot.yaw, false)
		end
		swaps = DjSwaps.new({
			id = o.id,
			start = state.play,
			hype = plan.hype,
			onHype = plan.onHype,
			bodies = bodies,
			ways = plan.ways,
			set = state.set,
			setOf = function(p: number): number
				local r = DjRotation.runAt(p, #o.sets, o.id, o.keyed, o.djs.Run)
				return if r ~= nil then r.set else state.set
			end,
			standYaw = plan.standYaw,
			spotYaw = plan.spotYaw,
			doorTime = o.swap.doorTime,
			adapters = o.swap.adapters,
		})
	else
		for i = 1, onStage do
			spawnAt(i, i)
			stands[i] = i
		end
	end
	if swaps ~= nil then
		stands[HEADLINER] = HEADLINER
	end
	return connect(o, {
		state = state,
		onStage = onStage,
		plan = plan,
		bodies = bodies,
		stands = stands,
		swaps = swaps,
		playingCast = playingCast,
		staged = staged,
		warnOnce = warnOnce,
	})
end

function VenueDjs.new<Look, Body>(o: Opts<Look, Body>): (Runner?, string?)
	local rejected = checkRotation(o.djs.Rotation, o.rotation)
	if rejected ~= nil then
		return nil, rejected
	elseif fewestStands(o.sets) < 1 then
		return nil, VenueDjs.REASON.NO_STANDS
	end
	local ad = o.adapters
	local warned: { [string]: boolean } = {}
	local function warnOnce(why: string)
		if not warned[why] then
			warned[why] = true
			ad.warn(MODULE .. o.id .. ": " .. why)
		end
	end
	local function runOf(play: number): (DjRotation.Run?, string?)
		return DjRotation.runAt(play, #o.sets, o.id, o.keyed, o.djs.Run)
	end
	local play = startPlay(o, warnOnce)
	local run, reason = runOf(play)
	if run == nil then
		return nil, reason
	end
	local onStage = onStageOf(o, warnOnce)
	local state: State = { play = play, set = run.set, playing = DjRotation.playing(play, onStage) }
	if not ad.enabled() then
		return idleRunner(state)
	end

	local plan: SwapPlan? = nil
	if o.swap ~= nil then
		local made, why = swapPlan(o, o.swap, onStage)
		plan = made
		if why ~= nil then
			warnOnce(VenueDjs.REASON.NO_SWAPS .. " (" .. why .. ")")
		end
	end
	return runVenue(o, state, onStage, plan, warnOnce)
end

return table.freeze(VenueDjs)
