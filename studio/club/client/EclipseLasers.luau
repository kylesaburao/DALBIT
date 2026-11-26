--!strict
-- ECLIPSE's lasers on the laser engine (brief 51 items 82, 83 and 92; brief 55 items 5, 8, 12 and 13): RigClub's per-frame
-- glue once the engine takes ECLIPSE's lasers over (LaserVenueInput.eclipseLive), as StadiumLasers and StadiumRig's
-- lasers are RigStadium's. The engine's frame comes from StadiumLasers over the room's LaserHost (EclipseRoom's), with the
-- staff's laser force from the venue's LIGHTS cues; it is drawn by EngineLaserPass, the pass the stadium's lasers share.
-- Each emitter's beams go on the built laser whose model is named its id (the booth's, the walls' and the stacks':
-- RigRows.eclipseId), bound by LaserFan (its BuildNames.Rig.Lens, Origin and targets StadiumRigNames.TargetPrefix .. k).
--   EclipseLasers.new(deps) -> Lasers
--     deps.host the room's LaserHost, deps.tracks each track's analysis by key (the show's), deps.values the lasers'
--     values (LaserFan.Values, with their levels' looks: RigStadiumSetup.values over the venue), deps.palette and
--     deps.roles the colours' (VenueColours.new: RigStadiumSetup.paletteOf, the venue bus's ROLE), deps.place ECLIPSE's
--     frame (VenueFrame.place over the building frame, Kit.Building: RigClub's), deps.cues the venue's staff LIGHTS cues
--     (StadiumLightsCues over ECLIPSE's Configuration, RigClub's; nil: no staff force), deps.coord the venue's pattern
--     slot's lasers (CoordVenue.lasersFor over the venue session's handle's; nil: off), deps.warn Roblox's warn (each reason once, ClubWarn)
--   EclipseLasers.bind(l, rig)
--     the lasers are found again under rig (the rig model) at the next frame: the model named each emitter's id
--     (LaserFan.bind, which keeps a rebound lens's built values). An id with no laser model under rig stays dark,
--     warned once with the id
--   EclipseLasers.watch(l, scope)
--     the stops' list follows players and characters (EclipseLaserStops.watch)
--   EclipseLasers.step(l, input)
--     one frame (Input, the caller's record, reused): the engine's frame (StadiumLasers.step: the playing track key, its
--     TimePosition pos, the player's reduce motion calm, the room's laser gate roomShow, nil: no flash and steady beams,
--     with no chop, white hit or flare (brief 76 item 22); and deps.cues, so
--     the staff's STAFF LASERS press (FAN, GROUP or VENUE) and LIGHTS LASER SWEEP play as the stadium's do, LaserForce
--     snapping each in on the next downbeat, and the local player's ClubLightsNames.Player.LaserForce shows the level
--     forced). With hold (ClubRig's Hold cue) that is all: no laser is written, so each beam stays exactly as it stands,
--     its end, level and colour, as StadiumRig's held cue. Else the colours' accent (accent, the session frame's room
--     accent; nil keeps the last) and wash (the bus's), the lasers' look (LaserFan.look of level, the rave's level), and
--     the frame drawn (EngineLaserPass.draw): every bound laser not dark casts (LaserFan.castEngine), each beam drawn to
--     its first hit (EclipseLaserStops), and a drawn beam that dips under the crowd clearance darkens that laser and its
--     mirror partner until the engine's next shape (LaserLatch); then each laser shows (LaserFan.showEngine) or is dark
--     (LaserFan.dark), and a bound laser no emitter names is dark. A layer every laser of which that lit it this shape
--     is dark warns once (the layer's shape and the venue). With no frame (no track, analysis or engine) every laser is
--     dark
--   EclipseLasers.locate(l, key, pos) -> (LaserEngine.Engine?, BeatMap.BeatMap?, number?)
--     the track's engine, beat map and beat at pos (StadiumLasers.locate over the feed: all three or none), held for
--     step at the same key and pos; the rig session's resolve step reads it (RigClub)
--   EclipseLasers.dark(l)
--     every bound laser dark, the ends kept (LaserFan.dark)
--   EclipseLasers.rest(l)
--     every bound laser as built (LaserFan.rest), the binding cleared
-- Allocation per frame: none but the raycasts, a NumberSequence per new level step and full transparency and a
-- ColorSequence per laser colour, each made once; a bind builds its records. State: each record's own; the module holds
-- none. ModuleScript at ReplicatedStorage.DalbitClub.EclipseLasers. Mirror of studio/club/client/EclipseLasers.luau.
-- Test: studio/club/tests/eclipse_lasers.luau (a stubbed raycast).
local BeatMap = require("./Show/BeatMap")
local ClubWarn = require("./ClubWarn")
local ConeShape = require("./ConeShape")
local EclipseLaserStops = require("./EclipseLaserStops")
local EngineLaserPass = require("./EngineLaserPass")
local LaserEngine = require("./Show/Laser/LaserEngine")
local LaserFan = require("./LaserFan")
local LaserHost = require("./Show/Laser/LaserHost")
local RaveBuses = require("./RaveBuses")
local RoomShow = require("./Show/RoomShow")
local RoomTypes = require("./Show/RoomTypes")
local ShowTypes = require("./Show/ShowTypes")
local StadiumLasers = require("./StadiumLasers")
local StadiumLightsCues = require("./StadiumLightsCues")
local VenueColours = require("./VenueColours")
local VenueFrame = require("./VenueFrame")
local Scope = require("../DalbitShared/Scope")

type Laser = LaserFan.Laser
type Colours = VenueColours.Colours

local MODULE = "EclipseLasers"

export type Deps = {
	host: LaserHost.Host,
	tracks: { [string]: ShowTypes.TrackAnalysis },
	values: LaserFan.Values,
	palette: VenueColours.Palette,
	roles: RaveBuses.Roles,
	place: VenueFrame.Place,
	cues: StadiumLightsCues.Handle?,
	-- the venue's pattern slot (brief 85; nil: off), which the engine's frame reads (StadiumLasers' coord)
	coord: StadiumLasers.CoordLasers?,
	warn: (message: string) -> (),
}
-- one frame's input (step's)
export type Input = {
	key: string?,
	pos: number,
	calm: boolean,
	roomShow: RoomShow.RoomShow?,
	accent: RoomTypes.RoomAccent?,
	wash: RaveBuses.Wash?,
	level: string?,
	dt: number,
	hold: boolean,
}
export type Lasers = {
	feed: StadiumLasers.Lasers,
	fan: LaserFan.Fan,
	stops: EclipseLaserStops.Stops,
	colours: Colours,
	cues: StadiumLightsCues.Handle?,
	pass: EngineLaserPass.Pass,
	writers: EngineLaserPass.Writers<Laser, Colours>,
	-- the rig model the lasers are found under, and whether they are to be found again at the next frame
	rig: Instance?,
	stale: boolean,
	-- the bound lasers by emitter id
	lasers: { [string]: Laser },
	warnOnce: ClubWarn.Warner,
}

local EclipseLasers = {}

-- a beam's Transparency at a level step, made once per full transparency and step
local function seqMaker(): (t: number, level: number) -> NumberSequence
	local seqs: { [number]: { [number]: NumberSequence } } = {}
	return function(t: number, level: number): NumberSequence
		local byLevel = seqs[t]
		if byLevel == nil then
			byLevel = {}
			seqs[t] = byLevel
		end
		local found: NumberSequence? = byLevel[level]
		if found ~= nil then
			return found
		end
		local made = NumberSequence.new(ConeShape.transparency(t, level))
		byLevel[level] = made
		return made
	end
end

-- the fan's three engine writers, for EngineLaserPass
local function writersOf(fan: LaserFan.Fan): EngineLaserPass.Writers<Laser, Colours>
	return {
		cast = function(laser: Laser, beams, pair, colours: Colours, dt: number)
			LaserFan.castEngine(fan, laser, beams, pair, colours, dt)
		end,
		show = function(laser: Laser, beams, pair, colours: Colours)
			LaserFan.showEngine(fan, laser, beams, pair, colours)
		end,
		dark = function(laser: Laser)
			LaserFan.dark(fan, laser)
		end,
	}
end

function EclipseLasers.new(deps: Deps): Lasers
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local stops = EclipseLaserStops.new()
	local pass = EngineLaserPass.new(deps.place, warnOnce)
	local fan = LaserFan.new({
		values = deps.values,
		seq = seqMaker(),
		paramsFor = function(_name: string): RaycastParams
			return EclipseLaserStops.params(stops)
		end,
		limit = nil,
		ringOf = nil,
		place = deps.place,
		warn = function(key: string, message: string)
			warnOnce(message, key)
		end,
		hit = function(_: Laser, _: number, _: RaycastResult?, from: Vector3, dir: Vector3, length: number)
			EngineLaserPass.hit(pass, from, dir, length)
		end,
	})
	if deps.values.refresh == nil then
		warnOnce("the lasers have no refresh seconds; a still beam casts only on a change")
	end
	return {
		feed = StadiumLasers.new(deps.host, deps.tracks, deps.warn, deps.coord),
		fan = fan,
		stops = stops,
		colours = VenueColours.new(deps.palette, deps.roles, deps.warn),
		cues = deps.cues,
		pass = pass,
		writers = writersOf(fan),
		rig = nil,
		stale = false,
		lasers = {},
		warnOnce = warnOnce,
	}
end

function EclipseLasers.bind(l: Lasers, rig: Instance)
	l.rig, l.stale = rig, true
end

function EclipseLasers.watch(l: Lasers, scope: Scope.Scope)
	EclipseLaserStops.watch(l.stops, scope)
end

-- the lasers the frame's emitters name, found under the rig; each one bound before kept, a missing one warned
local function bindAll(l: Lasers, frame: EngineLaserPass.Frame)
	l.stale = false
	local rig = l.rig
	local bound: { [string]: Laser } = {}
	local models: { Instance } = {}
	for _, id in frame.ids do
		local model = if rig ~= nil then rig:FindFirstChild(id, true) else nil
		local laser = if model ~= nil and model:IsA("Model") then LaserFan.bind(l.fan, model, l.lasers[id]) else nil
		if laser ~= nil and model ~= nil then
			bound[id] = laser
			table.insert(models, model)
		else
			l.warnOnce("an engine emitter has no built laser (a model with a lens and targets) under the rig", id)
		end
	end
	for id, old in l.lasers do
		if bound[id] == nil then
			LaserFan.rest(l.fan, old)
		end
	end
	l.lasers = bound
	EclipseLaserStops.setLasers(l.stops, models)
end

function EclipseLasers.locate(l: Lasers, key: string?, pos: number): (LaserEngine.Engine?, BeatMap.BeatMap?, number?)
	return StadiumLasers.locate(l.feed, key, pos)
end

function EclipseLasers.dark(l: Lasers)
	EngineLaserPass.dark(l.pass, l.lasers, l.writers)
end

function EclipseLasers.step(l: Lasers, input: Input)
	local frame = StadiumLasers.step(l.feed, input.key, input.pos, input.calm, input.roomShow, l.cues)
	if input.hold then
		return
	end
	local accent: RoomTypes.RoomAccent? = input.accent
	if accent ~= nil then
		VenueColours.frame(l.colours, accent, input.wash, true)
	end
	LaserFan.look(l.fan, input.level)
	if frame ~= nil and l.stale then
		bindAll(l, frame)
	end
	EngineLaserPass.draw(l.pass, l.lasers, frame, l.writers, l.colours, input.dt)
end

function EclipseLasers.rest(l: Lasers)
	for _, laser in l.lasers do
		LaserFan.rest(l.fan, laser)
	end
	l.lasers, l.stale = {}, l.rig ~= nil
	EngineLaserPass.rested(l.pass)
	EclipseLaserStops.setLasers(l.stops, {})
end

return table.freeze(EclipseLasers)
