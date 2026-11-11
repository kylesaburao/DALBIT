--!strict
-- A show venue's crowd and DJs other than ECLIPSE's (brief 42 answer 39 item 8: the stadium), on the server: thin
-- glue over VenueRun, VenueCrowd and VenueDjs, every Roblox call in the adapters here. ClubLifeVenues starts one per
-- Kit.ShowVenues entry with crowd data that is not the default venue.
--
--   VenueStage.start(owner, entry)
--       -- the venue's runners for the ClubLife Script owner, each stopped (its bodies removed) when owner goes:
--       --   the venue (ClubLifeVenue.new: its names, zone player and lists);
--       --   its geometry (entry.Geometry: the module Plan in ServerStorage.DalbitContext, the table at Path in it,
--       --   every z raised by the number at Base when the entry names one; VenueRun.geometry), in the plan's own shape
--       --   when the entry names Gates (the path to the plan's gate records: VenueGeometry.fromPlan);
--       --   its looks (entry.Crowd.Looks, VenueLooks.list: the crowd list for the dancers, the DJ list for the cast);
--       --   the crowd (Crowd.Runner on): a VenueCrowd runner on the geometry's Floor (VenueRun.crowd's spots), through its
--       --   Entrances and Exits, at the venue's crowd level (VenueSignals.level), its bodies in Workspace.<Names.Crowd>,
--       --   each built on a thread of its own so the venue's tick never waits on a build (VenueBuilds), walked on the
--       --   navmesh (NpcWalk; through the stadium's sliding doors, held open for the pass: StadiumDoorPass) and dancing
--       --   through the venue's controller from its arrival (VenueDance):
--       --   its moves by ClubDance's draw at the music's tempo and on its beat, a new one every Kit.ClubLife.MoveChange,
--       --   moments, pairs and glowsticks at ECLIPSE's shares, its sticks gone as it walks out; its drift over the floor's
--       --   spots (VenueFloor, up to Crowd.DriftRoom spots a dancer), pushed off its spot it walks back, all on ECLIPSE's one
--       --   rule (DanceStint); on a peak some throw their sticks (ClubCrowdThrow), on ClubThrow's one floor;
--       --   the DJs (Djs.Runner on, Rotation.Kind Kit.ShowVenueRotation.Set): the cast named by Djs.Cast in the
--       --   DJ list (VenueRun.cast; a name not found is warned and left out), a VenueDjs runner at the geometry's
--       --   Sets, its walks between them on NpcWalk round the lane VenueGeometry.walk gives (Djs.Lane and Step, or the
--       --   two derived from the geometry by Djs.LaneShare and StepShare), its drop move Djs.DropMove; its track changes
--       --   are the zone player's Track (ClubLifeMusic.playerOf) and its drops the peaks of the venue's shared beat;
--       --   each DJ's DjRole attribute while it stands, none on a walk or a swap (ClubLifeDj.setRole's attribute): the
--       --   DJ playing's DjPrimary, for the clients' hands-up (DjHandsUp) and gear (DjGear), any other's DjHype;
--       --   the DJ playing's DjSlot for DjGear: DjDeck at the stand it stands at (its deck), DjWalking on a walk; any
--       --   other DJ has no slot, so no gear acts. The role passes at each track (VenueDjs' role): the DJ taking it
--       --   plays one of Kit.ClubLife.DjLoops, the DJ leaving it one of its Dances, each set going as it stands;
--       --   the stage on the venue's Configuration for the DJ front lights (VenueDjs' stage): Kit.ShowVenueAttr's DjStand
--       --   (the stand playing) then DjSet (the set's plan number), set on a change (warned with no Configuration);
--       --   the mix's state on the venue's Configuration for DjGear, on the music tick: DjOnAir and DjMixEnd (DjMix over
--       --   its own cue clock and ClubLifeMusic.swapAt, as ClubLifeMusic's drop tick does for ECLIPSE; with no
--       --   Configuration, warned, no mix state, so the headliner's mix never reads a player);
--       --   each DJ's act, once it is in: a looped Action track kept on its body (the DJ playing one of Kit.ClubLife.DjLoops,
--       --   any other one of its Dances, each keyed by the venue and the DJ's spawn), its draw this module's, its speed and
--       --   beat lock its own controller's, on ShowBeatDjs (VenueDance.enlist and perform), cleared for a walk and started again on arrival; the
--       --   drop move plays once at Action2 over it at the track's rate, from the drop's beat plus ClubDance.lag
--       --   (VenueDance.dropMove), its one track kept on the body, the DJ saying its hype line as the move starts
--       --   (ClubLifeSpeech.hype, booked on the stage's speech and warned). A body's tracks stop
--       --   when the runner removes it, and a newer move (a later walk, a place) or a removal ends its walk under way.
--       --   A DJ's hype moves differ while Dances has enough (DjRoster.pickMove); a walk skips a point the body stands on,
--       --   and a leg of a walk between the sets that fails sets the body on its end (warned once) and goes on;
--       --   the swaps (brief 46 item 25, VenueDjs' o.swap): the route from the plan's Below (DjSwapRoute, warned once with
--       --   no swaps when it can't be made), the green room's door leaf found once by its Hinge attribute at the gate row
--       --   and held open through HoldOpen for a pass (warned once and walked unheld when not found), the seconds left the
--       --   zone player's NextStart less now; a swapping DJ's body is moved each frame along the route (DjSwapWalk), anchored
--       --   and upright, its root its hip height over the plan's feet, facing along the leg, its gait the walk track at the
--       --   speed's rate with no act over it;
--       --   its one controller and its one music tick, running with the crowd or the DJs alone (VenueDance.start; the
--       --   tick starts once the runners have subscribed, as spawning their bodies yields, so no track signal is lost);
--       -- Each missing part (no venue names, no geometry or plan module, no look module or list, no DJ values) is warned
--       -- once and runs nothing of what needs it
-- Warnings go through one ClubWarn warner per venue (each reason and detail once). Plan points are Kit.world's (x
-- east, y north, z the height). No module state: each venue's lives in its start call.
-- Mirror of studio/club/VenueStage.luau in the project folder.
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Spots = require("./ClubLifeSpots")
local ClubThrow = require("./ClubThrow")
local DjMix = require("./DjMix")
local DjRoster = require("./DjRoster")
local DjSwapRoute = require("./DjSwapRoute")
local DjSwaps = require("./DjSwaps")
local DjSwapWalk = require("./DjSwapWalk")
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local Speech = require("./ClubLifeSpeech")
local Venue = require("./ClubLifeVenue")
local Music = require("./ClubLifeMusic")
local VenueBuilds = require("./VenueBuilds")
local VenueConfig = require("./VenueConfig")
local VenueCrowd = require("./VenueCrowd")
local VenueDance = require("./VenueDance")
local VenueDjs = require("./VenueDjs")
local VenueFloor = require("./VenueFloor")
local VenueGeometry = require("./VenueGeometry")
local VenueLooks = require("./VenueLooks")
local VenueRun = require("./VenueRun")
local VenueSignals = require("./VenueSignals")
local StadiumDoorPass = require("./StadiumDoorPass")

local Kit, NpcBody, NpcWalk, ClubLooks, KeyedRandom, ClubWarn, VenueCrowdRules =
	D.Kit, D.NpcBody, D.NpcWalk, D.ClubLooks, D.KeyedRandom, D.ClubWarn, D.VenueCrowdRules
local DOOR = D.BuildNames.Doors.Attr
local C = Kit.ClubLife
local SHOW = Kit.ShowCrowd
local MODULE = "VenueStage"

type Point = VenueRun.Point
type Look = VenueLooks.Look
type Npc = { [string]: any } -- NpcBody's record, loose as ClubLifeState's Npc is
type Warner = VenueSignals.Warner
-- the Seoul names this module reads (SeoulNames, in ServerStorage.DalbitContext)
type SeoulNames = { Root: string, Models: { Below: string }, Rows: DjSwapRoute.Rows }
-- a venue entry's Djs as the stage reads them
type DjsEntry =
	VenueRun.DjsEntry
	& VenueGeometry.WalkEntry
	& { Runner: boolean?, Cast: VenueRun.CastNames?, HypeAction: string? }
-- the parts of a Kit.ShowVenues entry the stage reads (an entry other than ECLIPSE's names all of them)
export type Entry = Venue.Entry & {
	Crowd: VenueRun.CrowdEntry & { Runner: boolean?, Looks: string?, DriftRoom: number? },
	Djs: DjsEntry?,
	Geometry: { Plan: string, Path: { string }, Base: { string }?, Gates: { string }? }?,
}
-- one venue's running parts
type Stage = {
	venue: Venue.Venue,
	entry: Entry,
	geometry: VenueRun.Geometry,
	config: Configuration?, -- the venue's published Configuration
	plan: unknown, -- the root of the entry's plan module
	folder: Folder,
	cfg: typeof(C),
	warn: Warner,
	speech: D.SpeechLookup, -- with warned, what ClubLifeSpeech reads of a venue
	warned: { [string]: boolean },
	hypeAction: string?, -- the entry's Djs.HypeAction: the action of its hype DJs' line (ClubLifeSpeech.hype)
	alive: () -> boolean,
	tick: (callback: (now: number) -> ()) -> () -> (),
	dance: VenueDance.Dance,
	connections: { RBXScriptConnection },
	stops: { () -> () },
}

local REASON = table.freeze({
	NoGeometryEntry = "the entry has no Geometry: no crowd or DJs run there",
	NoPlan = "the venue's plan module is not in ServerStorage.DalbitContext, or failed to load: no crowd or DJs run",
	NoGeometry = "no crowd geometry in the venue's plan",
	NoVenue = "the venue's entry can't make a venue",
	NoLooks = "no looks: the crowd or the DJs do not run",
	NoCrowd = "the crowd does not run",
	NoDriftRoom = "the entry's Crowd has no DriftRoom",
	NoDjs = "the DJs do not run",
	CastMissing = "a Djs.Cast name is not in the DJ looks",
	MoveMissing = "a DJ's move has no animation in Kit.ClubLife.Anim: it does not play",
	MoveFailed = "a DJ's move did not load: it does not play",
	SpawnFailed = "a body could not be built",
	LegFailed = "a DJ's walk failed a leg: it is set on the leg's end and walks on",
	NoRoute = "the DJ swap route can't be built from the plan: no swaps, the DJs on stage stay as they are",
	NoDoor = "the green room's door leaf was not found: swapping DJs walk without holding it",
	NoMix = "the venue has no published Configuration: the DJs' gear gets no mix state",
	NoStage = "the venue's Configuration is not published: its DJ front lights get no stage, and every one plays",
})

-- a quiet walk: this module warns a failed leg once and sets the body on its end
local QUIET = table.freeze({ quiet = true })
-- the mix's cue clock counts tracks alone
local NO_CUES: D.Cues = table.freeze({})

local VenueStage = {}

local function world(p: Point): Vector3
	return Kit.world(p.x, p.y, p.z)
end

-- a plan yaw (radians from plan +x, anticlockwise) as a world facing at feet
local function facing(feet: Vector3, yaw: number): CFrame
	local d = Kit.world(math.cos(yaw), math.sin(yaw), 0) - Kit.world(0, 0, 0)
	return CFrame.lookAt(feet, feet + d)
end

-- the venue's crowd geometry and its plan module's root; nil (warned) when absent
local function geometryOf(entry: Entry, warner: Warner): (VenueRun.Geometry?, unknown)
	local g = entry.Geometry
	if g == nil then
		warner(REASON.NoGeometryEntry, entry.Id)
		return nil, nil
	end
	local context = ServerStorage:FindFirstChild(N.Module.DalbitContext)
	local module = if context ~= nil then context:FindFirstChild(g.Plan) else nil
	if module == nil or not module:IsA(N.Class.ModuleScript) then
		warner(REASON.NoPlan, g.Plan)
		return nil, nil
	end
	local ok, root = pcall(require, module :: ModuleScript)
	if not ok then
		warner(REASON.NoPlan, g.Plan .. ": " .. tostring(root))
		return nil, nil
	end
	local raw = VenueRun.find(root, g.Path)
	if g.Gates ~= nil then
		local adapted, whyPlan = VenueGeometry.fromPlan(raw, VenueRun.find(root, g.Gates))
		if adapted == nil then
			warner(REASON.NoGeometry, tostring(whyPlan))
			return nil, nil
		end
		raw = adapted
	end
	local base = if g.Base ~= nil then VenueRun.find(root, g.Base) else nil
	local geometry, why = VenueRun.geometry(raw, if type(base) == "number" then base else 0)
	if geometry == nil then
		warner(REASON.NoGeometry, tostring(why))
	end
	return geometry, root
end

-- a body spawned in look, prepare called on its record, set in at feet facing face (anchored when hold), onIn called once
-- it is in; nil, warned, when it can't be built
local function spawnBody(
	st: Stage,
	look: Look,
	cf: CFrame,
	hold: boolean,
	onIn: ((npc: Npc) -> ())?,
	prepare: ((npc: Npc) -> ())?
): Npc?
	local npc, err = NpcBody.spawn(look, ClubLooks.build, st.cfg)
	if npc == nil then
		st.warn(REASON.SpawnFailed, tostring(err))
		return nil
	end
	if prepare ~= nil then
		prepare(npc)
	end
	task.spawn(function()
		NpcBody.enter(npc, cf, st.folder)
		NpcBody.hold(npc, hold)
		npc.entered = true
		if onIn ~= nil then
			onIn(npc)
		end
	end)
	return npc
end

local function waitIn(npc: Npc)
	while npc.entered ~= true and npc.model.Parent ~= nil do
		task.wait(C.Tick)
	end
end

-- one of names, keyed by the venue and index
local function keyedName(st: Stage, names: { string }, index: number): string
	local u = KeyedRandom.unit({ st.venue.id, KeyedRandom.fromInt(index) })
	return names[math.clamp(math.floor(u * #names) + 1, 1, #names)]
end

-- a DJ's move loaded on its body; nil, warned once a move, when the move has no animation or does not load
local function djMove(
	st: Stage,
	npc: Npc,
	name: string,
	priority: Enum.AnimationPriority,
	looped: boolean
): AnimationTrack?
	local id = C.Anim[name]
	if id == nil or id == 0 then
		st.warn(REASON.MoveMissing, name)
		return nil
	end
	local track = NpcBody.loadTrack(npc.animator, id, priority, looped)
	if track == nil then
		st.warn(REASON.MoveFailed, name)
	end
	return track
end

-- whether a body already stands on feet: a walk there has nowhere to go
local function standsOn(npc: Npc, feet: Vector3): boolean
	local up = Vector3.new(0, NpcBody.rootHeight(npc), 0)
	return (npc.root.Position - up - feet).Magnitude <= C.SpotReach
end

-- sets a walking body on a leg's end, its walk going on from there
local function setOnLeg(st: Stage, npc: Npc, feet: Vector3, why: unknown)
	st.warn(REASON.LegFailed, tostring(why))
	npc.model:PivotTo(CFrame.new(feet) + Vector3.new(0, NpcBody.rootHeight(npc), 0))
end

-- loads npc's act name (one load a move per body), makes it its act; a move that won't load leaves it no act
local function setAct(st: Stage, npc: Npc, name: string?)
	npc.actName = name
	if name == nil then
		npc.act = nil
		return
	end
	local track = npc.acts[name]
	if track == nil then
		local loaded = djMove(st, npc, name, Enum.AnimationPriority.Action, true)
		track = if loaded ~= nil then loaded else false
		npc.acts[name] = track
		npc.dances[name] = loaded
	end
	npc.act = if track ~= false then track else nil
end

-- a DJ's move, free of used while names has enough: keyed by the venue, the DJ's spawn and its picks so far
local function drawAct(st: Stage, npc: Npc, names: { string }, used: { [string]: boolean }): string?
	npc.picks += 1
	local key = { st.venue.id, KeyedRandom.fromInt(npc.index), KeyedRandom.fromInt(npc.picks) }
	return DjRoster.pickMove(names, used, npc.actName, KeyedRandom.unit(key))
end

-- a DJ's DjRole attribute for the clients: while it stands, DjPrimary on the DJ playing (DjHandsUp's pick on a peak),
-- DjHype on any other; none on a walk or a swap (the stage's controller reads npc.role). The DJ playing's DjSlot too: the
-- stand it stands at is its deck (DjGear); any other has none
local function markRole(npc: Npc, standing: boolean)
	npc.standing = standing
	local role = if npc.isHead == true then C.Client.DjPrimary else C.Client.DjHype
	npc.model:SetAttribute(C.Client.DjRole, if standing then role else nil)
	local deck = if standing then C.Client.DjDeck else C.Client.DjWalking
	npc.model:SetAttribute(C.Client.DjSlot, if npc.isHead == true then deck else nil)
end

-- a DJ standing still: anchored, its act playing (its idle when it has none)
local function settleDj(st: Stage, npc: Npc)
	NpcBody.hold(npc, true)
	markRole(npc, true)
	if npc.act ~= nil then
		st.dance.perform(npc, npc.actName)
	else
		NpcBody.animate(npc)
	end
end

-- stops every track on a DJ's body and ends its walk under way: nothing plays on it again
local function stopDj(npc: Npc)
	npc.walks += 1
	npc.act = nil
	NpcBody.setAction(npc, nil)
	NpcBody.setBase(npc, nil)
	for _, track in npc.moves do
		if track ~= false then
			track:Stop(C.Fade)
		end
	end
	table.clear(npc.moves)
end

local function crowdFloor(st: Stage, looks: { Look }, spots: { Point }, room: number): VenueFloor.Floor
	local doors = StadiumDoorPass.new({ tick = st.tick, wait = task.wait })
	table.insert(st.stops, doors.stop)
	return VenueFloor.new({
		spots = spots,
		world = world,
		key = st.venue.keys.pit,
		room = room,
		claims = D.Claims,
		release = Spots.release,
		body = function(lookIndex: number, at: Point, onIn: (npc: Npc) -> (), prepare: (npc: Npc) -> ()): Npc?
			local look = looks[(lookIndex - 1) % #looks + 1]
			return spawnBody(st, look, CFrame.new(world(at)), false, onIn, prepare)
		end,
		dance = st.dance,
		walkTo = function(npc: Npc, feet: Vector3): boolean
			return doors.walk(npc.root, feet, function(): boolean
				return (NpcWalk.walkTo(npc, feet, C.SpotReach))
			end)
		end,
		setOnto = function(npc: Npc, feet: Vector3)
			NpcWalk.setOnto(npc, feet)
		end,
		setAction = function(npc: Npc, track: nil)
			NpcBody.setAction(npc, track)
		end,
		spawn = function(fn: () -> ())
			task.spawn(fn)
		end,
		wait = function()
			task.wait(C.Tick)
		end,
		waitIn = waitIn,
		warn = st.warn,
	})
end

local function startCrowd(st: Stage, looks: { Look })
	local entry = st.entry
	local data, why = VenueRun.crowd({
		id = entry.Id,
		crowd = entry.Crowd,
		geometry = st.geometry,
		spacing = C.SpotSpacing,
		inset = C.SpotInset,
		keyed = KeyedRandom,
		warn = st.warn,
	})
	if data == nil then
		st.warn(REASON.NoCrowd, tostring(why))
		return
	end
	local room = entry.Crowd.DriftRoom
	if room == nil then
		st.warn(REASON.NoCrowd, REASON.NoDriftRoom)
		return
	end
	local floor = crowdFloor(st, looks, data.spots, room)
	local level = VenueSignals.level({
		id = entry.Id,
		folder = SHOW.folder,
		name = SHOW.name,
		attribute = VenueCrowdRules.levelAttribute(SHOW, entry.Id),
		warn = st.warn,
		connections = st.connections,
	})
	local runner: VenueCrowd.Runner? = nil
	-- each body built on its own thread: the tick never waits on a build
	local adapter = VenueBuilds.wrap(floor.adapter, {
		spawn = function(fn: () -> ())
			task.spawn(fn)
		end,
		lost = function(body: VenueCrowd.Body)
			if runner ~= nil then
				runner:lost(body)
			end
		end,
		warn = st.warn,
	})
	local crowd = VenueCrowd.new({
		id = data.id,
		levels = SHOW.Level,
		counts = data.counts,
		flow = data.flow,
		spots = data.spots,
		entrances = data.entrances,
		exits = data.exits,
		seed = data.seed,
		keyed = KeyedRandom.unit,
		level = level.read,
		changed = level.changed,
		enabled = st.alive,
		tick = st.tick,
		free = floor.free,
		adapter = adapter,
		warn = st.warn,
	})
	runner = crowd
	crowd:start()
	local stopSteps = st.tick(st.dance.step)
	table.insert(st.stops, function()
		crowd:stop()
		stopSteps()
	end)
end

-- a listener list's subscribe: adds callback, returns its removal
local function subscribe<T>(list: { T }): (T) -> () -> ()
	return function(callback: T): () -> ()
		table.insert(list, callback)
		return function()
			local i = table.find(list, callback)
			if i ~= nil then
				table.remove(list, i)
			end
		end
	end
end

-- the act of a DJ playing (one of DjLoops) or not (one of Dances, free of used while it has enough)
local function roleAct(st: Stage, npc: Npc, playing: boolean, used: { [string]: boolean }): string?
	if playing then
		return keyedName(st, C.DjLoops, npc.index)
	end
	npc.actName = nil
	local name = drawAct(st, npc, C.Dances, used)
	if name ~= nil then
		used[name] = true
	end
	return name
end

local function djAdapters(st: Stage): VenueDjs.Adapters<Look, Npc>
	local spawned = 0
	local usedHype: { [string]: boolean } = {}
	return {
		enabled = st.alive,
		spawn = function(look: Look, at: Point, yaw: number, playing: boolean): Npc
			spawned += 1
			local isHead = playing
			local index = spawned
			local npc = spawnBody(st, look, facing(world(at), yaw), true, function(body: Npc)
				if body.model.Parent ~= nil then
					st.dance.enlist(body)
					setAct(st, body, body.actName)
					settleDj(st, body)
				end
			end, function(body: Npc)
				body.walks, body.moves, body.acts, body.index, body.picks = 0, {}, {}, index, 0
				body.dances = {}
				body.isHead = isHead
				body.actName = roleAct(st, body, isHead, usedHype)
			end)
			if npc == nil then
				return { model = Instance.new(N.Class.Folder), missing = true }
			end
			return npc
		end,
		remove = function(npc: Npc)
			if npc.missing ~= true then
				stopDj(npc)
			end
			npc.model:Destroy()
		end,
		walkPath = function(npc: Npc, points: { Point }, done: () -> ())
			if npc.missing == true then
				return
			end
			npc.walks += 1
			local mine = npc.walks
			local function isCurrent(): boolean
				return npc.walks == mine
			end
			task.spawn(function()
				waitIn(npc)
				if not isCurrent() then
					return
				end
				NpcBody.hold(npc, false)
				NpcBody.setAction(npc, nil)
				markRole(npc, false)
				for _, p in points do
					local feet = world(p)
					if not standsOn(npc, feet) then
						local arrived, why = NpcWalk.walkTo(npc, feet, C.SpotReach, nil, nil, isCurrent, nil, QUIET)
						if not isCurrent() then
							return
						end
						if not arrived then
							setOnLeg(st, npc, feet, why)
						end
					end
				end
				settleDj(st, npc)
				done()
			end)
		end,
		place = function(npc: Npc, at: Point, yaw: number)
			if npc.missing ~= true then
				npc.walks += 1
				npc.model:PivotTo(facing(world(at), yaw) + Vector3.new(0, NpcBody.rootHeight(npc), 0))
				if npc.entered == true then
					settleDj(st, npc)
				end
			end
		end,
		face = function(npc: Npc, yaw: number)
			if npc.missing ~= true then
				local feet = npc.root.Position
				npc.model:PivotTo(facing(feet, yaw))
			end
		end,
		play = function(npc: Npc, moveName: string)
			if npc.missing ~= true and npc.entered == true then
				local track = npc.moves[moveName]
				if track == nil then
					-- one load a move: false keeps a failed one from loading (and warning) again at each drop
					local loaded = djMove(st, npc, moveName, Enum.AnimationPriority.Action2, false)
					track = if loaded ~= nil then loaded else false
					npc.moves[moveName] = track
				end
				if track ~= false then
					-- VenueDjs plays this on its hype DJs alone
					st.dance.dropMove(npc, track, moveName, function()
						Speech.hype(st, npc, st.hypeAction)
					end)
				end
			end
		end,
		role = function(npc: Npc, playing: boolean)
			if npc.missing == true then
				return
			end
			npc.isHead = playing
			npc.actName = roleAct(st, npc, playing, usedHype)
			if npc.entered == true then
				setAct(st, npc, npc.actName)
				if npc.standing == true then
					settleDj(st, npc)
				else
					markRole(npc, false) -- on a walk: its slot follows the role
				end
			end
		end,
		stage = function(set: number, stand: number)
			local config = st.config
			if config == nil then
				st.warn(REASON.NoStage, st.entry.Id)
				return
			end
			config:SetAttribute(Kit.ShowVenueAttr.DjStand, stand)
			config:SetAttribute(Kit.ShowVenueAttr.DjSet, set)
		end,
		trackChanged = subscribe(st.dance.onTrack),
		onDrop = subscribe(st.dance.onDrop),
		warn = function(message: string)
			st.warn(message)
		end,
	}
end

-- the swing door at the plan's hinge among the Seoul section's descendants, found once
local function findDoor(st: Stage, gate: DjSwapRoute.Gate, names: SeoulNames): Instance?
	local root = workspace:FindFirstChild(names.Root)
	local section = if root ~= nil then root:FindFirstChild(names.Models.Below) else nil
	if section ~= nil then
		local hinge = world(gate.hinge)
		for _, d in section:GetDescendants() do
			local at = d:GetAttribute(DOOR.Hinge)
			if typeof(at) == "Vector3" and (at - hinge).Magnitude <= gate.width then
				return d
			end
		end
	end
	st.warn(REASON.NoDoor)
	return nil
end

-- the door's hold and the seconds a hold takes (none with no door)
local function doorOf(door: Instance?)
	local time = 0
	if door ~= nil then
		local swing = door:GetAttribute(DOOR.SwingTime)
		time = (if type(swing) == "number" then swing else 0) + Kit.Npc.DoorSettle
	end
	return time,
		function()
			if door ~= nil then
				door:SetAttribute(DOOR.HoldOpen, true)
			end
		end,
		function()
			if door ~= nil then
				door:SetAttribute(DOOR.HoldOpen, nil)
			end
		end
end

-- a swapping DJ moved along its route, at the frame's feet; its walk ends with its record's npc.walks moved on
type Moving = { npc: Npc, mine: number, height: number, walk: DjSwapWalk.Walk, done: () -> () }

-- moves each walk under way on dt seconds; those arrived or superseded leave the list
local function moveWalks(moving: { Moving }, dt: number)
	for i = #moving, 1, -1 do
		local m = moving[i]
		local w = m.walk
		if m.npc.walks ~= m.mine or m.npc.model.Parent == nil then
			table.remove(moving, i)
		else
			local arrived = DjSwapWalk.step(w, dt)
			local feet = Kit.world(w.x, w.y, w.z)
			m.npc.model:PivotTo(facing(feet, w.yaw) + Vector3.new(0, m.height, 0))
			if arrived then
				table.remove(moving, i)
				m.done()
			end
		end
	end
end

-- the body anchored with no act, its gait for speed playing
local function startGait(npc: Npc, speed: number)
	NpcBody.setAction(npc, nil)
	NpcBody.hold(npc, true)
	local cfg = npc.cfg
	local name, rate =
		NpcBody.gait(speed, npc.humanoid.HipHeight / cfg.StrideHipHeight, npc.baseTracks[NpcBody.Track.Run] ~= nil, cfg)
	NpcBody.setBase(npc, name)
	local track = npc.baseTracks[name]
	if track ~= nil then
		track:AdjustSpeed(rate)
	end
end

-- a swap walk's adapters and the door's: VenueDjs' o.swap
local function swapAdapters(st: Stage, holdDoor, releaseDoor): DjSwaps.Adapters<Npc>
	local moving: { Moving } = {}
	table.insert(
		st.connections,
		RunService.Heartbeat:Connect(function(dt: number)
			moveWalks(moving, dt)
		end)
	)
	return {
		speedOf = function(npc: Npc): number
			if npc.missing == true then
				return st.cfg.WalkSpeed
			end
			return NpcBody.walkSpeed(npc, npc.humanoid.WalkSpeed)
		end,
		walk = function(npc: Npc, points: { Point }, from: number, upto: number, speed: number, done: () -> ())
			if npc.missing == true then
				done()
				return
			end
			npc.walks += 1
			local mine = npc.walks
			task.spawn(function()
				waitIn(npc)
				if npc.walks == mine then
					markRole(npc, false)
					startGait(npc, speed)
					table.insert(moving, {
						npc = npc,
						mine = mine,
						height = NpcBody.rootHeight(npc),
						walk = DjSwapWalk.new(points, from, upto, speed),
						done = done,
					})
				end
			end)
		end,
		delay = function(seconds: number, fn: () -> ())
			task.delay(seconds, fn)
		end,
		settle = function(npc: Npc, yaw: number)
			if npc.missing ~= true then
				settleDj(st, npc)
				npc.model:PivotTo(facing(npc.root.Position, yaw))
			end
		end,
		pickAct = function(npc: Npc, others: { Npc })
			if npc.missing == true or npc.isHead == true then
				return -- the DJ playing keeps its DjLoops act
			end
			local used: { [string]: boolean } = {}
			for _, other in others do
				if other.actName ~= nil then
					used[other.actName] = true
				end
			end
			setAct(st, npc, drawAct(st, npc, C.Dances, used))
		end,
		holdDoor = holdDoor,
		releaseDoor = releaseDoor,
		warn = function(message: string)
			st.warn(message)
		end,
	}
end

-- the number the entry's Geometry.Base names in its plan, 0 when none
local function baseOf(st: Stage): number
	local g = st.entry.Geometry
	local base = if g ~= nil and g.Base ~= nil then VenueRun.find(st.plan, g.Base) else nil
	return if type(base) == "number" then base else 0
end

-- the swaps of the venue's entry: nil (warned) when the plan's route can't be built
local function swapOf(st: Stage, cast: VenueRun.Cast<Look>, onStage: number?): VenueDjs.Swap<Npc>?
	local context = ServerStorage:FindFirstChild(N.Module.DalbitContext)
	local module = if context ~= nil then context:FindFirstChild(DjSwapRoute.PLAN.Names) else nil
	if module == nil or not module:IsA(N.Class.ModuleScript) then
		st.warn(REASON.NoRoute, DjSwapRoute.PLAN.Names)
		return nil
	end
	local ok, loaded = pcall(require, module :: ModuleScript)
	if not ok then
		st.warn(REASON.NoRoute, tostring(loaded))
		return nil
	end
	local names = loaded :: SeoulNames
	local route, why = DjSwapRoute.fromPlan(VenueRun.find(st.plan, { DjSwapRoute.PLAN.Below }), names.Rows, {
		base = baseOf(st),
		spots = 1 + #cast.Hype - (if onStage ~= nil then onStage else 1 + #cast.Hype),
		spacing = C.SpotSpacing,
		inset = C.AgentRadius,
		body = C.StandRoom / 2,
		standStep = C.StandStep,
		agentHeight = C.AgentHeight,
	})
	if route == nil then
		st.warn(REASON.NoRoute, tostring(why))
		return nil
	end
	local doorTime, holdDoor, releaseDoor = doorOf(findDoor(st, route.gate, names))
	return {
		route = route,
		doorTime = doorTime,
		clock = subscribe(st.dance.onClock),
		adapters = swapAdapters(st, holdDoor, releaseDoor),
	}
end

-- the mix's state on the venue's Configuration, on the music tick; warned with no Configuration
local function startMix(st: Stage)
	local config = st.config
	if config == nil then
		st.warn(REASON.NoMix, st.entry.Id)
		return
	end
	local client = C.Client
	local mix = DjMix.new({
		players = Music.PLAYERS,
		onAir = Music.PLAYERS[1],
		names = { OnAir = client.DjOnAir, MixEnd = client.DjMixEnd },
		set = function(name: string, value: string | number)
			config:SetAttribute(name, value)
		end,
	})
	local venue: Music.MixVenue = { config = config, beatSource = st.dance.source, cues = {}, warned = {} }
	local clock = D.CueClock.new()
	table.insert(
		st.stops,
		subscribe(st.dance.onPlaying)(function(p: Music.Playing)
			local _, change = D.CueClock.step(clock, p.key, p.pos, p.now, p.paused, NO_CUES, client.SeekJump)
			if DjMix.step(mix, change, p.start, p.paused) then
				local _, mixEnd = Music.swapAt(venue, p)
				DjMix.publishEnd(mix, p.start, mixEnd)
			end
		end)
	)
end

local function startDjs(st: Stage, looks: { Look }, djs: DjsEntry)
	local entry = st.entry
	local names = djs.Cast
	if names == nil then
		st.warn(REASON.NoDjs, entry.Id)
		return
	end
	local cast, missing = VenueRun.cast(names, looks, VenueLooks.nameOf)
	for _, name in missing do
		st.warn(REASON.CastMissing, name)
	end
	if cast == nil then
		st.warn(REASON.NoDjs, entry.Id)
		return
	end
	local walk, whyWalk = VenueGeometry.walk(djs, st.geometry)
	if walk == nil then
		st.warn(REASON.NoDjs, tostring(whyWalk))
		return
	end
	local values = table.clone(djs)
	values.Lane, values.Step = walk.Lane, walk.Step
	local data, why = VenueRun.djs({
		id = entry.Id,
		djs = values,
		geometry = st.geometry,
		cast = cast,
		lists = st.venue.lists,
		rotation = Kit.ShowVenueRotation,
	})
	if data == nil then
		st.warn(REASON.NoDjs, tostring(why))
		return
	end
	local runner, reason = VenueDjs.new({
		id = data.id,
		sets = data.sets,
		centre = data.centre,
		djs = data.djs,
		lists = data.lists,
		dropMove = data.dropMove,
		track = nil,
		keyed = KeyedRandom,
		rotation = data.rotation,
		adapters = djAdapters(st),
		swap = swapOf(st, cast, djs.OnStage),
	})
	if runner == nil then
		st.warn(REASON.NoDjs, tostring(reason))
		return
	end
	table.insert(st.stops, runner.stop)
	startMix(st)
end

-- the venue's stage, its crowd folder and its dancing made; nil (warned) when the venue or its geometry can't be made
local function stageOf(owner: Script, entry: Entry, warner: Warner): Stage?
	local venue, why = Venue.new({
		entry = entry,
		sound = Kit.Sound,
		defaultVenue = D.VenueNames.Default,
		defaultConfig = D.ClubNames.Inst.ClubLife,
		seatZone = {},
		claimKey = D.ClubSpots.claimKey,
		kinds = D.ClubSpots.KIND,
	})
	if venue == nil then
		warner(REASON.NoVenue, tostring(why))
		return nil
	end
	local geometry, plan = geometryOf(entry, warner)
	if geometry == nil then
		return nil
	end
	local old = workspace:FindFirstChild(venue.names.crowd)
	if old ~= nil then
		old:Destroy()
	end
	local folder = Instance.new(N.Class.Folder) :: Folder
	folder.Name = venue.names.crowd
	folder.Parent = workspace
	local cfg = table.clone(C)
	cfg.FloorExclude = { folder }
	cfg.CrowdFolders = { folder } -- the bodies a failed walk's line counts (NpcSense.bodies)
	cfg.WalkFail = Kit.Npc.WalkFail
	local function alive(): boolean
		return owner.Parent ~= nil
	end
	local connections: { RBXScriptConnection } = {}
	return {
		venue = venue,
		entry = entry,
		geometry = geometry,
		config = nil,
		plan = plan,
		folder = folder,
		cfg = cfg,
		warn = warner,
		speech = { found = nil, failed = false },
		warned = {},
		hypeAction = if entry.Djs ~= nil then entry.Djs.HypeAction else nil,
		alive = alive,
		tick = VenueSignals.clock(alive, C.Tick),
		dance = VenueDance.start({
			D = D,
			Music = Music,
			Signals = VenueSignals,
			loadDances = Spots.loadDances,
			storage = ServerStorage,
			owner = owner,
			venue = venue,
			dalbit = workspace:WaitForChild(N.Inst.Dalbit),
			warn = warner,
			connections = connections,
			spots = Spots,
			faces = world(geometry.Floor.Centre),
			throwFrom = ClubThrow.throwFrom,
		}),
		connections = connections,
		stops = {},
	}
end

function VenueStage.start(owner: Script, entry: Entry)
	local warner = ClubWarn.new(MODULE .. " " .. entry.Id, warn)
	local st = stageOf(owner, entry, warner)
	if st == nil then
		return
	end
	local stopConfig, config = VenueConfig.publish(st.venue, st.geometry, D)
	st.config = config
	table.insert(st.stops, stopConfig)
	table.insert(
		st.connections,
		owner.Destroying:Connect(function()
			for _, stop in st.stops do
				stop()
			end
			for _, c in st.connections do
				c:Disconnect()
			end
			st.folder:Destroy()
		end)
	)
	local looksName = entry.Crowd.Looks
	if looksName == nil then
		warner(REASON.NoLooks, entry.Id)
		return
	end
	local folder = owner.Parent :: Instance
	if entry.Crowd.Runner == true then
		local looks = VenueLooks.list(folder, looksName, N.LookList.Crowd, warner)
		if looks ~= nil then
			startCrowd(st, looks)
		end
	end
	local djs = entry.Djs
	if djs == nil then
		warner(REASON.NoDjs, entry.Id)
	elseif djs.Runner == true then
		local looks = VenueLooks.list(folder, looksName, N.LookList.Djs, warner)
		if looks ~= nil then
			startDjs(st, looks, djs)
		end
	end
	table.insert(st.stops, st.dance.music(st.tick))
end

return table.freeze(VenueStage)
