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
--       --   the crowd (Crowd.Runner on): a VenueCrowd runner on FloorSpots.ring over the geometry's Floor, through its
--       --   Entrances and Exits, at the venue's crowd level (VenueSignals.level), its bodies in Workspace.<Names.Crowd>,
--       --   walked on the navmesh (NpcWalk) and dancing one of Kit.ClubLife.Dances on arrival;
--       --   the DJs (Djs.Runner on, Rotation.Kind Kit.ShowVenueRotation.Counter): the cast named by Djs.Cast in the
--       --   DJ list (VenueRun.cast; a name not found is warned and left out), a VenueDjs runner on the geometry's
--       --   Counters, its walks on NpcWalk round the lane VenueGeometry.walk gives (Djs.Lane and Step, or the two
--       --   derived from the geometry by Djs.LaneShare and StepShare), its drop move Djs.DropMove; its track changes
--       --   are the zone player's Track (ClubLifeMusic.playerOf) and its drops the drop events of the venue's shared
--       --   beat (ClubLifeDeps.sourceFor over its values, a ClubBeat follower stepped each Tick at the player's place
--       --   in its track);
--       --   each DJ's act, once it is in: a looped Action track kept on its body (the headliner one of Kit.ClubLife.DjLoops,
--       --   a hype DJ one of its Dances, each keyed by the venue and the DJ's spawn), cleared for a walk and started again
--       --   on arrival; the drop move plays once at Action2 over it, its one track kept on the body. A body's tracks stop
--       --   when the runner removes it, and a newer move (a later walk, a place) or a removal ends its walk under way.
--       -- Each missing part (no venue names, no geometry or plan module, no look module or list, no DJ values) is warned
--       -- once and runs nothing of what needs it
-- Warnings go through one ClubWarn warner per venue (each reason and detail once). Plan points are Kit.world's (x
-- east, y north, z the height). No module state: each venue's lives in its start call.
-- Mirror of studio/club/VenueStage.luau in the project folder.
local ServerStorage = game:GetService("ServerStorage")

local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local Venue = require("./ClubLifeVenue")
local Music = require("./ClubLifeMusic")
local VenueCrowd = require("./VenueCrowd")
local VenueDjs = require("./VenueDjs")
local VenueGeometry = require("./VenueGeometry")
local VenueLooks = require("./VenueLooks")
local VenueRun = require("./VenueRun")
local VenueSignals = require("./VenueSignals")

local Kit, NpcBody, NpcWalk, ClubLooks, ClubBeat, KeyedRandom, ClubWarn, VenueCrowdRules =
	D.Kit, D.NpcBody, D.NpcWalk, D.ClubLooks, D.ClubBeat, D.KeyedRandom, D.ClubWarn, D.VenueCrowdRules
local C = Kit.ClubLife
local CL = C.Client
local SHOW = Kit.ShowCrowd
local MODULE = "VenueStage"

type Point = VenueRun.Point
type Look = VenueLooks.Look
type Npc = { [string]: any } -- NpcBody's record, loose as ClubLifeState's Npc is
type Warner = VenueSignals.Warner
-- a venue entry's Djs as the stage reads them
type DjsEntry = VenueRun.DjsEntry & VenueGeometry.WalkEntry & { Runner: boolean?, Cast: VenueRun.CastNames? }
-- the parts of a Kit.ShowVenues entry the stage reads (an entry other than ECLIPSE's names all of them)
export type Entry = Venue.Entry & {
	Crowd: VenueRun.CrowdEntry & { Runner: boolean?, Looks: string? },
	Djs: DjsEntry?,
	Geometry: { Plan: string, Path: { string }, Base: { string }?, Gates: { string }? }?,
}
-- one venue's running parts
type Stage = {
	venue: Venue.Venue,
	entry: Entry,
	geometry: VenueRun.Geometry,
	folder: Folder,
	cfg: typeof(C),
	warn: Warner,
	alive: () -> boolean,
	tick: (callback: (now: number) -> ()) -> () -> (),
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
	NoDjs = "the DJs do not run",
	CastMissing = "a Djs.Cast name is not in the DJ looks",
	MoveMissing = "a DJ's move has no animation in Kit.ClubLife.Anim: it does not play",
	MoveFailed = "a DJ's move did not load: it does not play",
	SpawnFailed = "a body could not be built",
})

local VenueStage = {}

local function world(p: Point): Vector3
	return Kit.world(p.x, p.y, p.z)
end

-- a plan yaw (radians from plan +x, anticlockwise) as a world facing at feet
local function facing(feet: Vector3, yaw: number): CFrame
	local d = Kit.world(math.cos(yaw), math.sin(yaw), 0) - Kit.world(0, 0, 0)
	return CFrame.lookAt(feet, feet + d)
end

-- the venue's crowd geometry from its plan module; nil (warned) when absent
local function geometryOf(entry: Entry, warner: Warner): VenueRun.Geometry?
	local g = entry.Geometry
	if g == nil then
		warner(REASON.NoGeometryEntry, entry.Id)
		return nil
	end
	local context = ServerStorage:FindFirstChild(N.Module.DalbitContext)
	local module = if context ~= nil then context:FindFirstChild(g.Plan) else nil
	if module == nil or not module:IsA(N.Class.ModuleScript) then
		warner(REASON.NoPlan, g.Plan)
		return nil
	end
	local ok, root = pcall(require, module :: ModuleScript)
	if not ok then
		warner(REASON.NoPlan, g.Plan .. ": " .. tostring(root))
		return nil
	end
	local raw = VenueRun.find(root, g.Path)
	if g.Gates ~= nil then
		local adapted, whyPlan = VenueGeometry.fromPlan(raw, VenueRun.find(root, g.Gates))
		if adapted == nil then
			warner(REASON.NoGeometry, tostring(whyPlan))
			return nil
		end
		raw = adapted
	end
	local base = if g.Base ~= nil then VenueRun.find(root, g.Base) else nil
	local geometry, why = VenueRun.geometry(raw, if type(base) == "number" then base else 0)
	if geometry == nil then
		warner(REASON.NoGeometry, tostring(why))
	end
	return geometry
end

-- a body spawned in look, set in at feet facing face (anchored when hold), onIn called once it is in; nil, warned, when
-- it can't be built
local function spawnBody(st: Stage, look: Look, cf: CFrame, hold: boolean, onIn: ((npc: Npc) -> ())?): Npc?
	local npc, err = NpcBody.spawn(look, ClubLooks.build, st.cfg)
	if npc == nil then
		st.warn(REASON.SpawnFailed, tostring(err))
		return nil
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

-- a dance on its spot: one of Kit.ClubLife.Dances, keyed by the venue and the arrival
local function danceOn(st: Stage, npc: Npc, arrival: number)
	local name = keyedName(st, C.Dances, arrival)
	NpcBody.setAction(npc, NpcBody.loadTrack(npc.animator, C.Anim[name], Enum.AnimationPriority.Action, true))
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

-- a DJ standing still: anchored, its act playing (its idle when it has none)
local function settleDj(npc: Npc)
	NpcBody.hold(npc, true)
	if npc.act ~= nil then
		NpcBody.setAction(npc, npc.act)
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

local function crowdAdapter(st: Stage, looks: { Look }): VenueCrowd.Adapter
	return {
		spawn = function(lookIndex: number, at: Point): VenueCrowd.Body?
			local npc = spawnBody(st, looks[(lookIndex - 1) % #looks + 1], CFrame.new(world(at)), false)
			if npc ~= nil then
				npc.arrival, npc.walks = lookIndex, 0
			end
			return npc
		end,
		walkTo = function(body: VenueCrowd.Body, point: Point, done: () -> ())
			local npc = body :: Npc
			npc.walks += 1
			local mine = npc.walks
			task.spawn(function()
				waitIn(npc)
				if npc.retired == true then
					return
				end
				NpcBody.setAction(npc, nil)
				npc.walking = true
				NpcWalk.walkTo(npc, world(point), C.SpotReach)
				npc.walking = false
				if npc.walks ~= mine or npc.model.Parent == nil or npc.retired == true then
					return
				end
				if mine == 1 then
					danceOn(st, npc, npc.arrival)
				end
				done()
			end)
		end,
		retire = function(body: VenueCrowd.Body)
			local npc = body :: Npc
			npc.retired = true
			task.spawn(function()
				-- a walk under way ends first: its body is never destroyed under it
				while npc.walking == true do
					task.wait(C.Tick)
				end
				npc.model:Destroy()
			end)
		end,
		look = function(arrival: number): number
			return arrival
		end,
	}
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
	local level = VenueSignals.level({
		id = entry.Id,
		folder = SHOW.folder,
		name = SHOW.name,
		attribute = VenueCrowdRules.levelAttribute(SHOW, entry.Id),
		warn = st.warn,
		connections = st.connections,
	})
	local runner = VenueCrowd.new({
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
		adapter = crowdAdapter(st, looks),
		warn = st.warn,
	})
	runner:start()
	table.insert(st.stops, function()
		runner:stop()
	end)
end

-- the venue's music each Tick: its zone player's track changes and its shared beat's drops, to the DJs' listeners
local function music(st: Stage, dalbit: Instance, onTrack: { (VenueDjs.TrackId) -> () }, onDrop: { () -> () })
	local v = st.venue
	local source = D.sourceFor({
		name = v.id,
		tracks = D.TrackData,
		tempo = C.Tempo,
		beatsPerBar = C.BarBeats,
		energyStep = v.beat.energyStep,
		maxLate = v.beat.maxLate,
		config = v.names.config,
		cueMapAttribute = C.CueMapAttribute,
	})
	local follower = ClubBeat.follow()
	local current: string? = nil
	return st.tick(function()
		local p = Music.playerOf(dalbit, v)
		local playing = if p ~= nil then Music.playingOf(p) else nil
		if playing == nil then
			return
		end
		if playing.key ~= current then
			current = playing.key
			for _, fn in table.clone(onTrack) do
				fn(playing.key)
			end
		end
		local track = source:track(playing.key)
		for _, e in follower:step(track, playing.pos, playing.now, playing.paused, CL.SeekJump) do
			if ClubBeat.isDrop(e) then
				for _, fn in table.clone(onDrop) do
					fn()
				end
			end
		end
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

local function djAdapters(st: Stage, headliner: string, onTrack, onDrop): VenueDjs.Adapters<Look, Npc>
	local spawned = 0
	return {
		enabled = st.alive,
		spawn = function(look: Look, at: Point, yaw: number): Npc
			spawned += 1
			local names = if VenueLooks.nameOf(look) == headliner then C.DjLoops else C.Dances
			local index = spawned
			local npc = spawnBody(st, look, facing(world(at), yaw), true, function(body: Npc)
				if body.model.Parent ~= nil then
					body.act = djMove(st, body, keyedName(st, names, index), Enum.AnimationPriority.Action, true)
					settleDj(body)
				end
			end)
			if npc == nil then
				return { model = Instance.new(N.Class.Folder), missing = true }
			end
			npc.walks, npc.moves = 0, {}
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
				for _, p in points do
					NpcWalk.walkTo(npc, world(p), C.SpotReach, nil, nil, isCurrent)
					if not isCurrent() then
						return
					end
				end
				settleDj(npc)
				done()
			end)
		end,
		place = function(npc: Npc, at: Point, yaw: number)
			if npc.missing ~= true then
				npc.walks += 1
				npc.model:PivotTo(facing(world(at), yaw) + Vector3.new(0, NpcBody.rootHeight(npc), 0))
				if npc.entered == true then
					settleDj(npc)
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
					track:Play(C.Fade)
				end
			end
		end,
		trackChanged = subscribe(onTrack),
		onDrop = subscribe(onDrop),
		warn = function(message: string)
			st.warn(message)
		end,
	}
end

local function startDjs(st: Stage, dalbit: Instance, looks: { Look }, djs: DjsEntry)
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
	local onTrack: { (VenueDjs.TrackId) -> () } = {}
	local onDrop: { () -> () } = {}
	local stopMusic = music(st, dalbit, onTrack, onDrop)
	local runner, reason = VenueDjs.new({
		id = data.id,
		counters = data.counters,
		centre = data.centre,
		djs = data.djs,
		lists = data.lists,
		dropMove = data.dropMove,
		track = nil,
		keyed = KeyedRandom,
		rotation = data.rotation,
		adapters = djAdapters(st, names.Headliner, onTrack, onDrop),
	})
	if runner == nil then
		stopMusic()
		st.warn(REASON.NoDjs, tostring(reason))
		return
	end
	table.insert(st.stops, function()
		runner.stop()
		stopMusic()
	end)
end

-- the venue's stage, its crowd folder made; nil (warned) when the venue or its geometry can't be made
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
	local geometry = geometryOf(entry, warner)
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
	cfg.WalkFail = Kit.Npc.WalkFail
	local function alive(): boolean
		return owner.Parent ~= nil
	end
	return {
		venue = venue,
		entry = entry,
		geometry = geometry,
		folder = folder,
		cfg = cfg,
		warn = warner,
		alive = alive,
		tick = VenueSignals.clock(alive, C.Tick),
		connections = {},
		stops = {},
	}
end

function VenueStage.start(owner: Script, entry: Entry)
	local warner = ClubWarn.new(MODULE .. " " .. entry.Id, warn)
	local st = stageOf(owner, entry, warner)
	if st == nil then
		return
	end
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
			startDjs(st, workspace:WaitForChild(N.Inst.Dalbit), looks, djs)
		end
	end
end

return table.freeze(VenueStage)
