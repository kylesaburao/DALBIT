--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): RaveRig's lasers and overhead loop on the show's room generators (brief 41
-- item 20), through RoomLights. It builds the room's records from the venue's Plan values and the rig's cache, picks
-- the scope the lasers need, and each frame fills RoomLights' inputs from RaveRig's frame record; LaserAims (on
-- LaserSystem) and RaveRigLoop stay the only writers and read the frames from here. No Roblox API (the cache's values only) and no
-- module-level state: RaveRig passes the venue's Show values (Kit.ClubLife.Show) and Plan in.
--   RaveRigRoom.new(venue, warn) -> RoomRig
--     venue.show: the venue's Show values (Families, Rooms, Lasers, Arch, Energy, RoomClub); venue.mounts: the laser
--     units' plan points in build order (Plan.CLUB_LASERS); venue.centre: the halo's plan centre (Plan.HALO_OUTER);
--     venue.rays: each unit's beams (Kit.Detail.LASER_BEAMS); venue.ovals: each loop ring's plan oval in
--     HaloShow.RINGS' order (Plan.HALO_OUTER, HALO_INNER, CORONA); venue.fromSession: whether the venue session's
--     RoomShow drives the room (its Room values, step's frame) in place of RoomLights. warn(reason, detail?) once per
--     reason and detail
--   RaveRigRoom.scene(h, show, track, pos) -> string?
--     the heads' scene at the set's position (RaveShow's sceneAt; nil with no heads' show or no track: BASELINE)
--   RaveRigRoom.scope(h, c, level, scope, params, scene) -> string?
--     the scope to ask: Rave_OwnAll at Club while the room drives the lasers in scene (Families.Lasers on, a row for
--     the scene, the lasers' rig built and, with venue.fromSession, the session's last frame fed laser frames: h.lasersOn,
--     so a track still compiling or a frame with no room intent keeps ClubRig's fan), so ClubRig leaves the fan to
--     RaveRig; else scope as given (BASELINE at Club stays Rave_OwnLoop, ClubRig's fan, today's code)
--   RaveRigRoom.step(h, ctx, c, scene, pos, dt, track, reduceMotion, frame?)
--     this frame's room, after ClubRave.frame, its frames fed (feed below), one path a venue: with venue.fromSession,
--     the venue session's frame (VenueShow.Frame: frame.room's laser and arch frames where frame.row gives intent,
--     VenueStep.lasers, each only while its Show.Families switch, Lasers or Loop, is on, and only in a scene other
--     than BASELINE, the scene scope decides by, so the scope and the frames agree; no frame, room or row: none,
--     today's lasers and loop), RoomLights never stepped; else
--     RoomLights.step from ctx.state (RaveFrame's: the beat grid, its phrase, the section's energy by Show.Energy,
--     the room's one accent; the variation the track key's KeyedRandom hash). The records are (re)built when c is a
--     new cache
--   RaveRigRoom.feed(h, c, lasers?, arch?)
--     the seam a composer feeds (b3's RoomShow output: its lasers and arch frame lists, nil for a family with no
--     intent): maps the laser frames onto the cache's units by projector id (RoomLights.Id.Projector .. the unit's
--     place; a unit with no frame of its beam count leaves the lasers today's, warned once) and the arch frames by
--     domain id (HaloShow.RINGS' names), and sets h.lasersOn and h.loopOn. step calls it with RoomLights' frames;
--     it allocates nothing
--   h.beams: the frame's laser frames by unit (the cache's order), the beam values (the level's L at Rave and Event,
--     Show.RoomClub at Club) for LaserAims.writeRoom; h.loop: the ring frames by ring name and each corona
--     light's sample, for RaveRigLoop.write (nil while the loop is today's)
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigRoom. Mirror of studio/club/client/RaveRigRoom.luau.
local ClubRave = require("./ClubRave")
local EclipseRoom = require("./EclipseRoom")
local HaloShow = require("./HaloShow")
local RigCache = require("./RigCache")
local RaveRigState = require("./RaveRigState")
local RoomLights = require("./RoomLights")
local RoomTypes = require("./Show/RoomTypes")
local ShowNames = require("./Show/ShowNames")
local ShowTypes = require("./Show/ShowTypes")
local KeyedRandom = require("./Show/KeyedRandom")
local VenueShow = require("./VenueShow")
local VenueStep = require("./VenueStep")

type Cache = RigCache.Cache
type Ctx = RaveRigState.State
type SceneId = ShowTypes.SceneId
type LaserFrame = RoomTypes.LaserFrame
type ArchFrame = RoomTypes.ArchFrame

-- the beams' values on the room's frames (LaserAims.writeRoom)
export type BeamValues = { LaserT: number, LaserBrightness: number, LaserWidth: number, SweepScale: number }
export type Beams = { frames: { LaserFrame }, values: BeamValues }
export type Loop = { byRing: { [string]: ArchFrame }, lightSample: { number } }
-- the venue's Show values this module reads (Kit.ClubLife.Show's shape)
export type Show = {
	Families: RoomLights.Families,
	Rooms: { [string]: RoomLights.RoomRows },
	Lasers: RoomTypes.LaserParams,
	Arch: RoomTypes.ArchParams,
	Energy: { Peak: number, Drop: number, Build: number, Main: number, Break: number },
	RoomClub: BeamValues,
}
export type Venue = {
	show: Show,
	mounts: { { number } },
	centre: { number },
	rays: number,
	ovals: { { number } },
	fromSession: boolean,
}
export type SceneSource = { sceneAt: (trackKey: string, songTime: number) -> SceneId? }
export type RoomRig = {
	venue: Venue,
	warn: RoomLights.Warn,
	rows: { [string]: RoomLights.RoomRows },
	cache: Cache?,
	room: RoomLights.Room?,
	input: RoomLights.Input,
	beams: Beams,
	loop: Loop,
	unitIds: { string },
	lasersOn: boolean,
	loopOn: boolean,
	track: string?,
}

local NO_FRAME = "a laser unit has no room frame of its beam count; the lasers stay today's this frame"

-- RaveFrame's accents as the room's (ECLIPSE's: violet the first, red the second)
local ACCENTS: { [string]: RoomTypes.RoomAccent } = EclipseRoom.Accents

local RaveRigRoom = {}

function RaveRigRoom.new(venue: Venue, warn: RoomLights.Warn): RoomRig
	return {
		venue = venue,
		warn = warn,
		rows = RoomLights.rows(venue.show.Rooms, warn),
		cache = nil,
		room = nil,
		input = {
			scene = nil,
			songTime = 0,
			beat = 0,
			beatSeconds = 0,
			phraseStart = 0,
			phraseEnd = 0,
			variation = 0,
			accent = nil,
			allAccent = false,
			energy = 0,
			reduceMotion = false,
			flashMaxRate = 0,
			rampGap = 0,
			dt = 0,
		},
		beams = { frames = {}, values = { LaserT = 0, LaserBrightness = 0, LaserWidth = 0, SweepScale = 0 } },
		loop = { byRing = {}, lightSample = {} },
		unitIds = {},
		lasersOn = false,
		loopOn = false,
		track = nil,
	}
end

-- the loop's rings from the cache: each ring's segment count and its first segment's plan angle
local function ringsOf(venue: Venue, c: Cache): { RoomLights.Ring }
	local counts, origins = {}, {}
	for _, e in c.loop do
		counts[e.ring] = (counts[e.ring] or 0) + 1
		if e.i == 1 then
			origins[e.ring] = e.u
		end
	end
	local rings = {}
	for k, name in HaloShow.RINGS do
		local n = counts[name]
		if n ~= nil and origins[name] ~= nil then
			table.insert(rings, { id = name, oval = venue.ovals[k], count = n, origin = origins[name] })
		end
	end
	return rings
end

-- the room's records and RoomLights for cache c, the frames mapped onto the cache's units and lights
local function build(h: RoomRig, c: Cache)
	local venue, show = h.venue, h.venue.show
	local domains = RoomLights.domains(ringsOf(venue, c))
	local room = RoomLights.new({
		projectors = RoomLights.projectors(venue.mounts, venue.centre, venue.rays),
		domains = domains,
		rows = h.rows,
		laserParams = show.Lasers,
		archParams = show.Arch,
		gates = {},
		accents = ACCENTS,
		families = show.Families,
		warn = h.warn,
	})
	h.cache, h.room = c, room
	table.clear(h.unitIds)
	for k in c.lasers do
		h.unitIds[k] = RoomLights.Id.Projector .. k
	end
	table.clear(h.loop.lightSample)
	local corona = HaloShow.RINGS[#HaloShow.RINGS]
	for _, d in domains do
		if d.id == corona then
			for k, e in c.lights do
				h.loop.lightSample[k] = RoomLights.sampleIndex(d, e.u)
			end
		end
	end
end

function RaveRigRoom.scene(_h: RoomRig, show: SceneSource?, track: string?, pos: number): string?
	if show == nil or track == nil then
		return nil
	end
	return show.sceneAt(track, pos)
end

-- the room drives the lasers in scene: the switch, a row, every unit's frame and, from the session, its last frame's
-- laser frames
local function drivesLasers(h: RoomRig, c: Cache, scene: string?): boolean
	if h.cache ~= c then
		build(h, c)
	end
	return h.venue.show.Families.Lasers
		and scene ~= nil
		and h.rows[scene] ~= nil
		and h.room ~= nil
		and #h.room.lasers == #c.lasers
		and (not h.venue.fromSession or h.lasersOn)
end

-- the frame with projector id in frames, or nil
local function laserFrame(frames: { LaserFrame }, id: string): LaserFrame?
	for _, f in frames do
		if f.projectorId == id then
			return f
		end
	end
	return nil
end

function RaveRigRoom.feed(h: RoomRig, c: Cache, lasers: { LaserFrame }?, arch: { ArchFrame }?)
	local frames = h.beams.frames
	table.clear(frames)
	h.lasersOn = false
	if lasers ~= nil then
		h.lasersOn = true
		for k, l in c.lasers do
			local id = h.unitIds[k]
			local f = if id ~= nil then laserFrame(lasers, id) else nil
			if f == nil or #f.rays ~= #l.beams then
				h.warn(NO_FRAME, tostring(k))
				h.lasersOn = false
				table.clear(frames)
				break
			end
			frames[k] = f
		end
	end
	local byRing = h.loop.byRing
	table.clear(byRing)
	h.loopOn = arch ~= nil
	if arch ~= nil then
		for _, f in arch do
			byRing[f.domainId] = f
		end
	end
end

function RaveRigRoom.scope(
	h: RoomRig,
	c: Cache,
	level: string,
	scope: string?,
	params: ClubRave.Params,
	scene: string?
): string?
	if level == ClubRave.CLUB and drivesLasers(h, c, scene) then
		return params.OwnAll
	end
	return scope
end

-- the section's energy (Show.Energy, as the interim analysis reads it)
local function energyOf(
	E: { Peak: number, Drop: number, Build: number, Main: number, Break: number },
	s: ClubRave.State
): number
	local section = s.section
	if section == ClubRave.DROP then
		return if s.peak then E.Peak else E.Drop
	elseif section == ClubRave.BUILD then
		return E.Build
	elseif section == ClubRave.BREAK then
		return E.Break
	end
	return E.Main
end

-- the beams' values on the room's frames: the level's L at Rave and Event, Show.RoomClub at Club
local function beamValues(h: RoomRig, s: ClubRave.State)
	local L = s.L
	local V, club = h.beams.values, h.venue.show.RoomClub
	V.LaserT = if L ~= nil then L.LaserT else club.LaserT
	V.LaserBrightness = if L ~= nil then L.LaserBrightness else club.LaserBrightness
	V.LaserWidth = if L ~= nil then L.LaserWidth else club.LaserWidth
	V.SweepScale = if L ~= nil then L.SweepScale else club.SweepScale
end

-- this frame's RoomLights frames from ctx.state, fed
local function stepLights(
	h: RoomRig,
	room: RoomLights.Room,
	ctx: Ctx,
	c: Cache,
	scene: string?,
	pos: number,
	dt: number,
	track: string?,
	reduceMotion: boolean
)
	local s, input = ctx.state, h.input
	if track ~= h.track then
		h.track = track
		input.variation = if track ~= nil then KeyedRandom.hash({ track }) else 0
	end
	local start = s.b - s.beat
	input.scene, input.songTime, input.dt = scene, pos, dt
	input.beat, input.beatSeconds = s.b, s.beatLen
	input.phraseStart, input.phraseEnd = start, start + s.beatsPerPhrase
	input.accent, input.allAccent = s.accent, s.allRed == true
	input.energy, input.reduceMotion = energyOf(h.venue.show.Energy, s), reduceMotion
	input.flashMaxRate = RigCache.flashRate(c, reduceMotion)
	input.rampGap = c.slowGap
	local lasers, loop = RoomLights.step(room, input)
	RaveRigRoom.feed(h, c, if lasers then room.lasers else nil, if loop then room.arch else nil)
end

function RaveRigRoom.step(
	h: RoomRig,
	ctx: Ctx,
	c: Cache,
	scene: string?,
	pos: number,
	dt: number,
	track: string?,
	reduceMotion: boolean,
	frame: VenueShow.Frame?
)
	if h.cache ~= c then
		build(h, c)
	end
	local room = h.room
	if h.venue.fromSession then
		if frame ~= nil and scene ~= nil and scene ~= ShowNames.SceneId.Baseline then
			local lasers, arch = VenueStep.lasers(frame)
			local on = h.venue.show.Families
			RaveRigRoom.feed(h, c, if on.Lasers then lasers else nil, if on.Loop then arch else nil)
		else
			RaveRigRoom.feed(h, c, nil, nil)
		end
	elseif room == nil then
		h.lasersOn, h.loopOn = false, false
		return
	else
		stepLights(h, room, ctx, c, scene, pos, dt, track, reduceMotion)
	end
	beamValues(h, ctx.state)
end

-- the loop's frames while the room drives it, else nil (today's HaloShow)
function RaveRigRoom.loopOf(h: RoomRig): Loop?
	return if h.loopOn then h.loop else nil
end

return table.freeze(RaveRigRoom)
