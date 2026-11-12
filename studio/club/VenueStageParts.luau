--!strict
-- The shared parts of a show venue's stage (VenueStage's contract): the Stage record one venue's running parts live in,
-- the entry types the stage reads, its warning reasons, and the helpers every part uses (plan points as world points
-- and facings, a listener list's subscribe, a body spawned into the venue's folder).
--
--   VenueStageParts.REASON: the stage's warning reasons, each warned through the venue's one ClubWarn warner
--   VenueStageParts.world(p) -> Vector3: a plan point (Kit.world's: x east, y north, z the height) in the world
--   VenueStageParts.facing(feet, yaw) -> CFrame: a plan yaw (radians from plan +x, anticlockwise) as a facing at feet
--   VenueStageParts.subscribe(list) -> (callback) -> remove: a listener list's subscribe
--   VenueStageParts.spawnBody(st, look, cf, hold, onIn?, prepare?) -> Npc?: a body spawned in look, prepare called on its
--       record, set in at cf in the stage's folder on a thread of its own (anchored when hold), onIn called once it is
--       in; nil, warned, when it can't be built
--   VenueStageParts.waitIn(npc): yields until the body is in or gone
-- No module state.
local D = require("./ClubLifeDeps")
local DjSwapRoute = require("./DjSwapRoute")
local Venue = require("./ClubLifeVenue")
local VenueDance = require("./VenueDance")
local VenueDjs = require("./VenueDjs")
local VenueGeometry = require("./VenueGeometry")
local VenueLooks = require("./VenueLooks")
local VenueRun = require("./VenueRun")
local VenueSignals = require("./VenueSignals")

local Kit, NpcBody, ClubLooks = D.Kit, D.NpcBody, D.ClubLooks
local C = Kit.ClubLife

export type Point = VenueRun.Point
export type Look = VenueLooks.Look
export type Npc = { [string]: any } -- NpcBody's record, loose as ClubLifeState's Npc is
export type Warner = VenueSignals.Warner
-- the Seoul names the stage reads (SeoulNames, in ServerStorage.DalbitContext)
export type SeoulNames = { Root: string, Models: { Below: string }, Rows: DjSwapRoute.Rows }
-- a venue entry's Djs as the stage reads them
export type DjsEntry =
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
export type Stage = {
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
	djs: VenueDjs.Runner?,
	held: boolean, -- a player holds the decks: no hype line is said
	connections: { RBXScriptConnection },
	stops: { () -> () },
}

local VenueStageParts = {}

VenueStageParts.REASON = table.freeze({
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
	NoAir = "a hold named no music on air: the beat follows the zone player",
})

function VenueStageParts.world(p: Point): Vector3
	return Kit.world(p.x, p.y, p.z)
end

-- a plan yaw (radians from plan +x, anticlockwise) as a world facing at feet
function VenueStageParts.facing(feet: Vector3, yaw: number): CFrame
	local d = Kit.world(math.cos(yaw), math.sin(yaw), 0) - Kit.world(0, 0, 0)
	return CFrame.lookAt(feet, feet + d)
end

-- a listener list's subscribe: adds callback, returns its removal
function VenueStageParts.subscribe<T>(list: { T }): (T) -> () -> ()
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

-- a body spawned in look, prepare called on its record, set in at feet facing face (anchored when hold), onIn called once
-- it is in; nil, warned, when it can't be built
function VenueStageParts.spawnBody(
	st: Stage,
	look: Look,
	cf: CFrame,
	hold: boolean,
	onIn: ((npc: Npc) -> ())?,
	prepare: ((npc: Npc) -> ())?
): Npc?
	local npc, err = NpcBody.spawn(look, ClubLooks.build, st.cfg)
	if npc == nil then
		st.warn(VenueStageParts.REASON.SpawnFailed, tostring(err))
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

function VenueStageParts.waitIn(npc: Npc)
	while npc.entered ~= true and npc.model.Parent ~= nil do
		task.wait(C.Tick)
	end
end

return table.freeze(VenueStageParts)
