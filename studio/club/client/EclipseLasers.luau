--!strict
-- ECLIPSE's lasers on the laser engine (brief 51 items 83 and 92; brief 55 items 5, 8, 12 and 13): RigClub's per-frame
-- glue once the engine takes ECLIPSE's lasers over (LaserVenueInput.eclipseLive), as StadiumLasers and StadiumRig's
-- lasers are RigStadium's. The engine's frame comes from StadiumLasers over the room's LaserHost (EclipseRoom's); each
-- emitter's beams go on the built laser whose model is named its id (the booth's, the walls' and the stacks':
-- RigRows.eclipseId), bound by LaserFan (its BuildNames.Rig.Lens, Origin and targets StadiumRigNames.TargetPrefix .. k).
--   EclipseLasers.new(deps) -> Lasers
--     deps.host the room's LaserHost, deps.tracks each track's analysis by key (the show's), deps.values the lasers'
--     values (LaserFan.Values, with their levels' looks: RigStadiumSetup.values over the venue), deps.palette and
--     deps.roles the colours' (VenueColours.new: RigStadiumSetup.paletteOf, the venue bus's ROLE), deps.rootZ the world
--     height of the plan's z 0 (Kit.Y0, ECLIPSE's plan frame), deps.warn Roblox's warn (each reason once, ClubWarn)
--   EclipseLasers.bind(l, rig)
--     the lasers are found again under rig (the rig model) at the next frame: the model named each emitter's id
--     (LaserFan.bind, which keeps a rebound lens's built values). An id with no laser model under rig stays dark,
--     warned once with the id
--   EclipseLasers.watch(l, scope)
--     the stops' list follows players and characters (EclipseLaserStops.watch)
--   EclipseLasers.step(l, key, pos, calm, roomShow, accent, wash, level, dt)
--     one frame: the engine's frame (StadiumLasers.step: the playing track key, its TimePosition pos, the player's
--     reduce motion calm, the room's laser gate roomShow, nil: no flash; no staff force), the colours' accent (accent,
--     the session frame's room accent; nil keeps the last) and wash (the bus's), the lasers' look (LaserFan.look of
--     level, the rave's level), then the hit test before any beam shows (item 92): every bound laser not dark casts
--     (LaserFan.castEngine), each beam drawn to its first hit (EclipseLaserStops), and a drawn beam, the lens to its end
--     in the plan frame, that dips under the crowd clearance (LaserHeadroom.dips by the frame's bounds and the
--     emitter's stage flag) darkens that laser and its mirror partner until the engine's next shape (LaserLatch). Then
--     each laser shows (LaserFan.showEngine) or is dark (LaserFan.dark); a bound laser no emitter names is dark. A layer
--     every laser of which that lit it this shape is dark warns once (the layer's shape and the venue). With no frame
--     (no track, analysis or engine) every laser is dark
--   EclipseLasers.dark(l)
--     every bound laser dark, the ends kept (LaserFan.dark)
--   EclipseLasers.rest(l)
--     every bound laser as built (LaserFan.rest), the binding cleared
-- Allocation per frame: none but the raycasts, a NumberSequence per new level step and full transparency and a
-- ColorSequence per laser colour, each made once; a bind builds its records. State: each record's own; the module holds
-- none. ModuleScript at ReplicatedStorage.DalbitClub.EclipseLasers. Mirror of studio/club/client/EclipseLasers.luau.
local ClubWarn = require("./ClubWarn")
local ConeShape = require("./ConeShape")
local EclipseLaserStops = require("./EclipseLaserStops")
local LaserEngine = require("./Show/Laser/LaserEngine")
local LaserFan = require("./LaserFan")
local LaserHeadroom = require("./Show/Laser/LaserHeadroom")
local LaserHost = require("./Show/Laser/LaserHost")
local LaserLatch = require("./LaserLatch")
local RaveBuses = require("./RaveBuses")
local RigTypes = require("./RigTypes")
local RoomShow = require("./Show/RoomShow")
local RoomTypes = require("./Show/RoomTypes")
local ShowTypes = require("./Show/ShowTypes")
local StadiumLasers = require("./StadiumLasers")
local StadiumRig = require("./StadiumRig")
local VenueColours = require("./VenueColours")
local Scope = require("../DalbitShared/Scope")

type Laser = LaserFan.Laser
type Frame = StadiumRig.Lasers

local MODULE = "EclipseLasers"
local LAYERS = LaserEngine.Layers
-- the layers whose all-dark state warns (BeamOut.layer's lit values)
local DARK_LAYERS = table.freeze({ LAYERS.Hero, LAYERS.Accent })

export type Deps = {
	host: LaserHost.Host,
	tracks: { [string]: ShowTypes.TrackAnalysis },
	values: LaserFan.Values,
	palette: VenueColours.Palette,
	roles: RaveBuses.Roles,
	rootZ: number,
	warn: (message: string) -> (),
}
export type Lasers = {
	feed: StadiumLasers.Lasers,
	fan: LaserFan.Fan,
	stops: EclipseLaserStops.Stops,
	colours: VenueColours.Colours,
	latch: LaserLatch.Latch,
	-- the rig model the lasers are found under, and whether they are to be found again at the next frame
	rig: Instance?,
	stale: boolean,
	-- the bound lasers by emitter id, and the frame each was last written at
	lasers: { [string]: Laser },
	written: { [string]: number },
	renders: number,
	lit: boolean,
	-- the engine frame and emitter being cast, read by the hit test; the lens in the plan frame, reused
	casting: Frame?,
	castIndex: number,
	lens: RigTypes.Point,
	rootZ: number,
	warnOnce: ClubWarn.Warner,
}

local EclipseLasers = {}

-- one engine beam's cast heard (item 92, brief 55 items 8 and 13): a drawn beam dipping under the crowd clearance darkens
-- the laser being cast and its mirror partner; every other first hit ends the beam lit
local function hitTest(l: Lasers, from: Vector3, dir: Vector3, length: number)
	local frame, i = l.casting, l.castIndex
	if frame == nil then
		return
	end
	local lens, rootZ = l.lens, l.rootZ
	lens.x, lens.y, lens.z = from.X, -from.Z, from.Y - rootZ
	local tx, ty, tz = from.X + dir.X * length, -(from.Z + dir.Z * length), from.Y + dir.Y * length - rootZ
	if LaserHeadroom.dips(frame.bounds, lens, tx, ty, tz, frame.emitters[i].stage) then
		LaserLatch.dip(l.latch, i, frame.partner[i])
	end
end

function EclipseLasers.new(deps: Deps): Lasers
	local seqs: { [number]: { [number]: NumberSequence } } = {}
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local function seq(t: number, level: number): NumberSequence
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
	local stops = EclipseLaserStops.new()
	local l: Lasers
	local function onHit(_: Laser, _: number, _: RaycastResult?, from: Vector3, dir: Vector3, length: number)
		hitTest(l, from, dir, length)
	end
	l = {
		feed = StadiumLasers.new(deps.host, deps.tracks, deps.warn),
		fan = LaserFan.new({
			values = deps.values,
			seq = seq,
			paramsFor = function(_name: string): RaycastParams
				return EclipseLaserStops.params(stops)
			end,
			limit = nil,
			ringOf = nil,
			plan = { Root = { z = deps.rootZ } },
			warn = function(key: string, message: string)
				warnOnce(message, key)
			end,
			hit = onHit,
		}),
		stops = stops,
		colours = VenueColours.new(deps.palette, deps.roles, deps.warn),
		latch = LaserLatch.new(),
		rig = nil,
		stale = false,
		lasers = {},
		written = {},
		renders = 0,
		lit = false,
		casting = nil,
		castIndex = 0,
		lens = { x = 0, y = 0, z = 0 },
		rootZ = deps.rootZ,
		warnOnce = warnOnce,
	}
	if deps.values.refresh == nil then
		warnOnce("the lasers have no refresh seconds; a still beam casts only on a change")
	end
	return l
end

function EclipseLasers.bind(l: Lasers, rig: Instance)
	l.rig, l.stale = rig, true
end

function EclipseLasers.watch(l: Lasers, scope: Scope.Scope)
	EclipseLaserStops.watch(l.stops, scope)
end

-- the lasers the frame's emitters name, found under the rig; each one bound before kept, a missing one warned
local function bindAll(l: Lasers, frame: Frame)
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

-- every laser not dark casts its lit beams, each cast heard by hitTest, with each lit beam's layer recorded first
local function cast(l: Lasers, frame: Frame, dt: number)
	local latch, beams = l.latch, frame.out.beams
	LaserLatch.begin(latch, frame.out, frame.out.epoch)
	l.casting = frame
	for i, id in frame.ids do
		for _, b in beams[i] do
			if b.lit and b.layer ~= LAYERS.None then
				LaserLatch.lights(latch, i, b.layer)
			end
		end
		local laser = l.lasers[id]
		if laser ~= nil and not LaserLatch.isDark(latch, i) then
			l.castIndex = i
			LaserFan.castEngine(l.fan, laser, beams[i], frame.pair, l.colours, dt)
		end
	end
	l.casting = nil
end

-- a layer every laser of which that lit it this shape is dark: warned once, with its shape and the venue
local function warnDarkLayers(l: Lasers, frame: Frame)
	local out = frame.out
	for _, layer in DARK_LAYERS do
		if LaserLatch.layerDark(l.latch, layer) then
			local shape = if layer == LAYERS.Hero then out.hero else out.accent
			l.warnOnce(
				"every laser that lit a layer went dark under the crowd clearance; the layer stays dark until the "
					.. "next shape",
				if shape ~= nil then shape .. " at " .. frame.venue else frame.venue
			)
		end
	end
end

function EclipseLasers.dark(l: Lasers)
	if not l.lit then
		return
	end
	l.lit = false
	for _, laser in l.lasers do
		LaserFan.dark(l.fan, laser)
	end
end

function EclipseLasers.step(
	l: Lasers,
	key: string?,
	pos: number,
	calm: boolean,
	roomShow: RoomShow.RoomShow?,
	accent: RoomTypes.RoomAccent?,
	wash: RaveBuses.Wash?,
	level: string?,
	dt: number
)
	local frame = StadiumLasers.step(l.feed, key, pos, calm, roomShow, nil)
	if accent ~= nil then
		VenueColours.frame(l.colours, accent, wash, true)
	end
	LaserFan.look(l.fan, level)
	if frame == nil then
		EclipseLasers.dark(l)
		return
	end
	if l.stale then
		bindAll(l, frame)
	end
	l.lit = true
	l.renders += 1
	cast(l, frame, dt)
	local renders, written, beams, latch = l.renders, l.written, frame.out.beams, l.latch
	for i, id in frame.ids do
		local laser = l.lasers[id]
		if laser ~= nil then
			if LaserLatch.isDark(latch, i) then
				LaserFan.dark(l.fan, laser)
			else
				LaserFan.showEngine(l.fan, laser, beams[i], frame.pair, l.colours)
			end
			written[id] = renders
		end
	end
	for id, laser in l.lasers do
		if written[id] ~= renders then
			LaserFan.dark(l.fan, laser)
		end
	end
	warnDarkLayers(l, frame)
end

function EclipseLasers.rest(l: Lasers)
	for _, laser in l.lasers do
		LaserFan.rest(l.fan, laser)
	end
	l.lasers, l.lit, l.stale = {}, false, l.rig ~= nil
	EclipseLaserStops.setLasers(l.stops, {})
end

return table.freeze(EclipseLasers)
