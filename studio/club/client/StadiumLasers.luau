--!strict
-- The stadium's lasers from the laser engine (brief 51 items 1, 39, 53, 61, 64 and 82): RigStadium's per-frame glue over the
-- venue's LaserHost (SeoulRoom builds it; the room's flash plan holds its onsets). The engine draws the stadium's lasers in
-- every phase: BASELINE, the room's scenes, between tracks and under REDUCE MOTION.
--   StadiumLasers.new(host, tracks, warn, coord?) -> Lasers
--     host the venue's LaserHost (its RoomVenue's laserHost), tracks each track's analysis by key (the show's), warn
--     Roblox's warn (each reason once, ClubWarn), coord the venue's pattern slot's lasers (CoordVenue.lasersFor; nil:
--     off)
--   StadiumLasers.locate(s, key, pos) -> (LaserEngine.Engine?, BeatMap.BeatMap?, number?)
--     the track's engine, its beat map and the beat at pos (LaserHost.engine, BeatMap.beatAt), all three or none: nil
--     with no track, no analysis, no engine or no beat (each warned once by its owner). Held on s for the same key and
--     pos, so the rig session's resolve step (CoordVenue.resolve) and step this frame locate once
--   StadiumLasers.step(s, key, pos, calm, roomShow, cues) -> EngineLaserPass.Frame?
--     this frame's engine frame for EngineLaserPass.draw (StadiumRig.render's and EclipseLasers'), nil with no track,
--     no analysis or no engine for it (LaserHost warns). The beat is the track's beat map's (LaserHost.engine's,
--     BeatMap.beatAt) at pos; ctx.reduceMotion calm; ctx.force the staff's laser force (StadiumLightsCues.laserForce,
--     cues nil: none), its press times placed on the song by the server clock now against pos; the flash gate the
--     room's laser gate (roomShow.laserGate, the RoomShow playing), or with no room one that accepts no flash, so
--     nothing flashes outside the room's flash plan, and ctx.steady (brief 76 item 22), so with no room no burst chops
--     a beam dark and no white hit or flare shows: the beams stay steady; ctx.coord the pattern slot's lasers from the
--     frame the session resolved this frame (coord, which reads only; nil with no slot or no pattern playing, so the
--     engine's own frame plays). The record and its Out are the
--     same tables every frame; the record
--     carries the engine's venue and its layout's emitters, mirror partners and clearance bounds, which the hit test
--     reads (brief 51 item 92)
--     The local player's ClubLightsNames.Player.LaserForce (client only, never replicated; StadiumLasers' records its only
--     writers, the stadium's and ECLIPSE's) holds the level the force plays (LaserForce.running at the beat), unset
--     otherwise and with no track or engine; each record writes it only when its own level changes, so the last written
--     stands, for the STAFF panel's LASERS row
--   StadiumLasers.flash(frame) -> boolean
--     whether a lit beam of the frame is in a flash: the heads' hit (VenueColours.engineHits)
-- Allocation per frame: none (a compile on a track change, LaserHost's). State: each record's own; the module holds none.
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumLasers. Mirror of studio/club/client/StadiumLasers.luau.
-- Test: studio/club/tests/show/laser_stadium.luau (the engine's frames through StadiumRig).
local Players = game:GetService("Players")

local BeatMap = require("./Show/BeatMap")
local ClubLightsNames = require("./ClubLightsNames")
local ClubWarn = require("./ClubWarn")
local ListenerClock = require("../DalbitMix/ListenerClock")
local EngineLaserPass = require("./EngineLaserPass")
local LaserEngine = require("./Show/Laser/LaserEngine")
local LaserForce = require("./Show/Laser/LaserForce")
local LaserHost = require("./Show/Laser/LaserHost")
local LaserNames = require("./Show/Laser/LaserNames")
local RoomShow = require("./Show/RoomShow")
local ShowTypes = require("./Show/ShowTypes")
local StadiumLightsCues = require("./StadiumLightsCues")

local MODULE = "StadiumLasers"
local FORCE_ATTR = ClubLightsNames.Player.LaserForce

-- the pattern slot's lasers from the frame resolved this frame (CoordVenue.lasersFor); nil while no pattern drives the
-- lasers
export type CoordLasers = () -> LaserEngine.Coord?
export type Lasers = {
	host: LaserHost.Host,
	-- the venue's pattern slot's lasers (nil: off), which fill ctx.coord
	coord: CoordLasers?,
	tracks: { [string]: ShowTypes.TrackAnalysis },
	warnOnce: ClubWarn.Warner,
	ctx: LaserEngine.Context,
	frame: EngineLaserPass.Frame?,
	-- the frame's song place, for the force's beatAt
	map: BeatMap.BeatMap?,
	pos: number,
	now: number,
	engine: LaserEngine.Engine?,
	-- the last locate's key, pos and beat (nil beat: nothing located)
	locKey: string?,
	locPos: number,
	locBeat: number?,
	force: StadiumLightsCues.ForceInput,
	-- the level last written on the local player's LaserForce attribute
	shown: string?,
}

local function refuse(_time: number): boolean
	return false
end

local StadiumLasers = {}

function StadiumLasers.new(
	host: LaserHost.Host,
	tracks: { [string]: ShowTypes.TrackAnalysis },
	warn: (string) -> (),
	coord: CoordLasers?
): Lasers
	local s: Lasers
	s = {
		host = host,
		tracks = tracks,
		coord = coord,
		warnOnce = ClubWarn.new(MODULE, warn),
		ctx = { beat = 0, songTime = 0, reduceMotion = false, force = nil, steady = true },
		frame = nil,
		map = nil,
		pos = 0,
		now = 0,
		engine = nil,
		locKey = nil,
		locPos = 0,
		locBeat = nil,
		shown = nil,
		force = {
			nowBeat = 0,
			beatAt = function(serverTime: number): number?
				local map = s.map
				return if map ~= nil then BeatMap.beatAt(map, s.pos + (serverTime - s.now)) else nil
			end,
			downbeats = {},
			beatsPerBar = 0,
			bars = function(level: LaserNames.Level, shape: LaserNames.Shape?, atBeat: number): number?
				local engine = s.engine
				return if engine ~= nil then LaserEngine.forceBars(engine, level, shape, atBeat) else nil
			end,
		},
	}
	return s
end

-- the emitters' ids in the prepared venue's order, as EngineLaserPass.Frame's ids, with the venue's layout data its hit test
-- reads (the venue, the layout's emitters, mirror partners and clearance bounds)
local function framed(s: Lasers, engine: LaserEngine.Engine): EngineLaserPass.Frame
	local frame = s.frame
	if frame ~= nil and frame.out == engine.out then
		frame.pair = engine.colourPair
		return frame
	end
	local layout = engine.rig.layout
	local ids: { string } = {}
	for i, e in layout.emitters do
		ids[i] = e.id
	end
	local made: EngineLaserPass.Frame = {
		out = engine.out,
		ids = ids,
		pair = engine.colourPair,
		venue = engine.rig.venue,
		emitters = layout.emitters,
		partner = layout.partner,
		bounds = layout.bounds,
	}
	s.frame = made
	return made
end

-- the local player's LaserForce attribute, written when the level changes
local function show(s: Lasers, level: string?)
	if level == s.shown then
		return
	end
	s.shown = level
	local player = Players.LocalPlayer
	if player ~= nil then
		player:SetAttribute(FORCE_ATTR, level)
	end
end

function StadiumLasers.locate(s: Lasers, key: string?, pos: number): (LaserEngine.Engine?, BeatMap.BeatMap?, number?)
	if key ~= nil and key == s.locKey and pos == s.locPos then
		local beat = s.locBeat
		return if beat ~= nil then s.engine else nil, if beat ~= nil then s.map else nil, beat
	end
	s.locKey, s.locPos, s.locBeat = key, pos, nil
	local analysis = if key ~= nil then s.tracks[key] else nil
	if key == nil or analysis == nil then
		s.engine, s.map = nil, nil
		return nil, nil, nil
	end
	local engine, map = LaserHost.engine(s.host, key, analysis)
	s.engine, s.map = engine, map
	if engine == nil or map == nil then
		return nil, nil, nil
	end
	local beat = BeatMap.beatAt(map, pos)
	if beat == nil then
		s.warnOnce("the song's place has no beat on the track's beat map; the lasers stay dark", key)
		return nil, nil, nil
	end
	s.locBeat = beat
	return engine, map, beat
end

function StadiumLasers.step(
	s: Lasers,
	key: string?,
	pos: number,
	calm: boolean,
	roomShow: RoomShow.RoomShow?,
	cues: StadiumLightsCues.Handle?
): EngineLaserPass.Frame?
	local engine, map, beat = StadiumLasers.locate(s, key, pos)
	if key == nil or engine == nil or map == nil or beat == nil then
		if s.engine == nil or s.map == nil then
			show(s, nil)
		end
		return nil
	end
	s.pos, s.now = pos, ListenerClock.now()
	local ctx = s.ctx
	ctx.beat, ctx.songTime, ctx.reduceMotion, ctx.steady = beat, pos, calm, roomShow == nil
	local force = s.force
	force.nowBeat, force.downbeats, force.beatsPerBar = beat, engine.barStarts, engine.rig.barBeats
	ctx.force = if cues ~= nil then StadiumLightsCues.laserForce(cues, key, force) else nil
	local coord = s.coord
	ctx.coord = if coord ~= nil then coord() else nil
	show(s, LaserForce.running(ctx.force, beat))
	LaserEngine.evaluate(engine, ctx, if roomShow ~= nil then roomShow.laserGate else refuse)
	return framed(s, engine)
end

function StadiumLasers.flash(frame: EngineLaserPass.Frame?): boolean
	if frame == nil then
		return false
	end
	for _, beams in frame.out.beams do
		for _, b in beams do
			if b.lit and b.flash then
				return true
			end
		end
	end
	return false
end

return table.freeze(StadiumLasers)
