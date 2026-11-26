--!strict
-- LaserDraw: what the laser engine's venue record and per-track plan (LaserPlan) and its per-frame evaluation
-- (LaserFrame) share (brief 51 items 58, 79 and 92): the venue's record, a shape's key by its level, the one dispatch
-- to the module that draws a shape (by the shape first, brief 76's coordinated shapes; else by its level), the one test
-- a drawn beam takes before it lights, and the renderer's contract (Out, BeamOut).
--
-- The engine selects nothing (item 92): a layer's members are the lasers the layout assigns to its level (LaserPlan),
-- and a drawn beam lights only when its target is inside its emitter's aim span (LaserAimWorld.solve, no clamp). No ray
-- is traced here: the renderer's per-beam cast (BeamCast) draws each lit beam to its first hit and is the hit test.
--
-- The renderer's contract (item 92), on Out every frame:
--   Out.epoch      -- a number that changes exactly when any layer's shape changes: a new stretch or step shape (a
--                  -- build's last-bar sweep included), a peak burst's star and its sunburst on the burst's second
--                  -- beat (item 41), the start or end of a STAFF force, a REDUCE MOTION stretch change, entering or
--                  -- leaving between tracks, a change of the coordination looks a ctx.coord frame draws
--                  -- (LaserCoordEpoch: below every other epoch). It is constant within a shape (a build's dark beat and a frame drawn by
--                  -- a layer's fallback, LaserFrame, don't move it). A beam whose cast meets the rig's frame steel or a
--                  -- pylon ends there and stays lit (brief 55 item 8); a renderer darkens a laser and its mirror partner
--                  -- only when its cast dips under item 69's clearance, until epoch changes: the dark flag belongs to
--                  -- a shape
--   BeamOut.layer  -- the layer that lit the beam: Layers.Hero (the hero, or the only layer), Layers.Accent (a drop's
--                  -- accent), Layers.None when unlit
--   Out.hero, Out.accent -- the layers' shape names
--   BeamOut.flare  -- brief 76 item 9: 0 to 1, how far into a downbeat hit's flare the beam is (brighter by
--                  -- Kit.LaserEngine.Flare.Bright and thicker by its WidthScale at 1); nil reads as 0, no flare
--   BeamOut.level  -- brief 76 items 9 and 15: 0 to 1, the beam's own intensity on top of bright (a calm fade, a starfield
--                  -- flicker); nil reads as 1, full
--
-- API:
--   LaserDraw.Layers                                 { None, Hero, Accent }: BeamOut.layer's values
--   LaserDraw.key(level, shape) -> string           a shape's key at a level (the venue sweep is the sweep at the venue
--                                                   level, item 39)
--   LaserDraw.draw(level, shape, layout, frame, members, oneBeam?) -> boolean
--     the shape's own module draws it when it has one (LaserChaseShapes, LaserSnapShapes, brief 85's
--     LaserCoordFigures: BY_SHAPE below), else the
--     level's module (LaserFanMoves, LaserGroupShapes, LaserVenueShapes); false when neither draws it or the names aren't
--     a level and a shape; with oneBeam each member lights its fan's
--     middle beam alone (LaserField.fanBeams under layout.oneBeam, set for the call only); the frame's hold step goes
--     to layout.shift for the call, so put slides an edge-held beam by it (brief 55 item 31)
--   LaserDraw.levelOf(shape) -> string?             the level a shape (by its text) plays at; nil for no shape
--   LaserDraw.drawsByShape(shape) -> boolean        whether a shape (by its text) has its own module in the dispatch
--   LaserDraw.oneBeam(shape) -> boolean             whether a shape-dispatched shape lights one beam per laser
--   LaserDraw.inFigure(shape, layout, i, beams?) -> boolean   whether emitter i lights a beam of the shape (by its
--                                                   text) as a brief 85 figure (LaserCoordFigures.lights, beams the
--                                                   plan's list); false for a shape that is no figure
--   LaserDraw.isStill(shape) -> boolean             whether a shape (by its text) is a figure that holds its targets
--                                                   (LaserCoordFigures.Still)
--   LaserDraw.isReady(shape) -> boolean             whether a shape is drawn in full: every level-dispatched shape, and
--                                                   each shape-dispatched one its module lists in Ready; a venue's record
--                                                   holds only ready shapes' members (LaserPlanRig)
--   LaserDraw.aim(rig, i, beam) -> (ok, dx, dy, dz)  the unit world direction from emitter i's lens to the beam's
--                                                   target, and whether the beam may light (inside its span)
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserDraw. Mirror of
-- studio/club/client/Show/Laser/LaserDraw.luau. Test: studio/club/tests/show/laser_engine.luau.
local LaserAimWorld = require("./LaserAimWorld")
local LaserChaseShapes = require("./LaserChaseShapes")
local LaserCoordEpoch = require("./LaserCoordEpoch")
local LaserCoordFigures = require("./LaserCoordFigures")
local LaserFanMoves = require("./LaserFanMoves")
local LaserField = require("./LaserField")
local LaserFire = require("./LaserFire")
local LaserGroupShapes = require("./LaserGroupShapes")
local LaserNames = require("./LaserNames")
local LaserSnapShapes = require("./LaserSnapShapes")
local LaserVenueShapes = require("./LaserVenueShapes")
local RigTypes = require("../../RigTypes")
local SectionMap = require("./SectionMap")

type Layout = LaserField.Layout
type Frame = LaserField.Frame
type Span = LaserAimWorld.Span
type Level = LaserNames.Level
type Shape = LaserNames.Shape

-- a shape's members on a venue (item 92: the layout's, no selection): the lasers its level draws with (indices, in
-- azimuth order, mirror partners together) and the most beams one of them lights at once (the beam cap's divisor)
export type Members = { level: string, shape: string, members: { number }, perEmitter: number }
-- Kit.LaserEngine.Engine
export type Tuning = {
	BeamCap: { [string]: number },
	AccentShare: number,
	CalmBeams: number,
	GrooveBeams: number,
	IntroLevel: number,
	BetweenLevel: number,
	ReduceFadeBeats: number,
	MainAllLasers: boolean,
	DownbeatHitWholeRig: boolean,
	Fire: LaserFire.Tuning,
	Flare: { Bright: number, WidthScale: number, Beats: number },
}
-- a venue's input (LaserPlan.rig): its emitters, anchors, Kit rig and names, each emitter's span by its index
-- (LaserAimWorld.spans), the shape fields' and the engine's tuning, the bar's beats
export type RigInput = {
	venue: string,
	emitters: { RigTypes.Emitter },
	anchors: RigTypes.Anchors,
	rig: RigTypes.KitRig,
	names: RigTypes.KitNames,
	spans: { Span? },
	shapes: LaserField.Tuning,
	tuning: Tuning,
	barBeats: number,
	warn: LaserField.Warn,
}
-- a venue's record (LaserPlan.rig, cheap and pure: no cast, no sampling): its layout, opened spans, beam cap and every
-- shape's members by key
export type Rig = {
	venue: string,
	layout: Layout,
	spans: { Span? },
	cap: number,
	members: { [string]: Members },
	tuning: Tuning,
	barBeats: number,
	warn: LaserField.Warn,
}

-- one layer of a stretch: a shape at its level drawn by its members, in a colour role at a brightness (0 to 1), and
-- which layer it is (Layers.Hero or Layers.Accent: BeamOut.layer)
export type Layer = {
	level: string,
	shape: string,
	members: { number },
	colour: LaserNames.Colour,
	bright: number,
	index: number,
	-- whether each member lights its fan's middle beam alone (a calm layer, brief 55 item 9; a roof hero, item 25)
	oneBeam: boolean,
}
-- one stretch of a track's plan, [startBeat, endBeat) over SectionMap bars startBar .. endBar: its layers (hero, a drop's
-- accent; nil when dark), the burst's star and sunburst (a peak drop's first bar), the narrowing sweep of a build's last
-- bar, the build's dark beat, and the frame's timing: shapeBar and shapeBars (the bar its shape counts from and its
-- length) and turnBars (item 34). heroFallbacks and accentFallbacks are each layer's fallbacks (brief 55 item 15): the
-- earlier shapes of its index, latest first, refitted to its budget; in a frame where the layer's own shape lights
-- nothing, the first that lights is drawn. epoch is Out.epoch while its hero and accent draw, starEpoch over the burst's
-- star beat, sunburstEpoch over the rest of its bar, and sweepEpoch over the narrowing sweep's bar (each set
-- only with its layers)
export type Step = {
	phase: LaserNames.Phase,
	startBeat: number,
	endBeat: number,
	startBar: number,
	endBar: number,
	shapeBar: number,
	shapeBars: number,
	turnBars: number,
	hero: Layer?,
	accent: Layer?,
	heroFallbacks: { Layer },
	accentFallbacks: { Layer },
	star: Layer?,
	sunburst: Layer?,
	sweep: Layer?,
	-- brief 76 item 17: a drop downbeat's whole-rig hit layer, the venue sweep on every laser (LaserPlanOnsets), nil
	-- for none
	hit: Layer?,
	darkBeat: number?,
	dropStart: boolean,
	whiteHits: boolean,
	epoch: number,
	starEpoch: number?,
	sunburstEpoch: number?,
	sweepEpoch: number?,
	-- the stretch's shape at each level, for a force that names none
	atLevel: { [string]: Layer },
	-- brief 76 items 1 and 14: how its lasers move together (nil: together, LaserSync)
	sync: LaserNames.Sync?,
	-- brief 76 item 2: its firing record (LaserFire.isOn; nil: steady, every drawn beam lit throughout)
	fire: LaserFire.Fire?,
}
-- REDUCE MOTION's stretch (item 52): one still layer, its colour fading in from the last stretch's over ReduceFadeBeats;
-- epoch its Out.epoch
export type Reduced = { startBeat: number, endBeat: number, layer: Layer?, from: LaserNames.Colour, epoch: number }
-- one beam of the evaluated frame (item 1 of slice 4): its target and the unit world direction from its lens, whether
-- it is lit, its brightness, colour role (white on a flash), whether it is in a flash and the layer that lit it (the
-- header's contract)
export type BeamOut = {
	lit: boolean,
	layer: number,
	bright: number,
	colour: LaserNames.Colour,
	flash: boolean,
	x: number,
	y: number,
	z: number,
	dx: number,
	dy: number,
	dz: number,
	-- brief 76 item 9 (the header's contract): the flare's share, nil reading as 0
	flare: number?,
	-- brief 76 items 9 and 15 (the header's contract): the beam's own intensity, nil reading as 1
	level: number?,
	-- brief 85 item 28: true when a coordination look whose figure holds its targets drew the beam
	-- (LaserCoordFigures.Still), so a ring laser's aim holds in its ring's frame (LaserFan); nil or false: the beam's
	-- own aim. LaserFrame rewrites it every frame
	ride: boolean?,
}
-- the evaluated frame, the same tables every frame: beams[i][k] emitter i's beam k (the rig's emitters' order), the lit
-- count, the shapes' epoch (the header's contract), the stretch's phase and shapes, and a REDUCE MOTION fade (blend from
-- colourFrom to the beams' colour, 0 to 1)
export type Out = {
	beams: { { BeamOut } },
	lit: number,
	epoch: number,
	phase: LaserNames.Phase,
	hero: string?,
	accent: string?,
	colourFrom: LaserNames.Colour,
	blend: number,
}
-- ctx.force: a STAFF force (items 39 and 53) as Show/Laser/LaserForce.read gives it: from the downbeat atBeat to
-- untilBeat, its shape (nil: the stretch's own shape at that level)
export type Force = { level: Level, shape: Shape?, atBeat: number, untilBeat: number }
-- ctx.steady (brief 76 item 22): true when no room show plays, so the frame is as it was before brief 76: no burst chops
-- a beam (Step.fire is ignored), no white hit and no flare; nil or false fires by the stretch's record
-- ctx.coord (brief 85 items 4 and 7): the coordination layer's lasers this frame, by emitter index (the rig's order),
-- filled from Show/Coord/CoordResolve's Lasers layer by the venue's glue; nil (Kit.ShowCoord.Pattern.Enabled off, or no
-- pattern playing) keeps every frame as it is without it. looks[1 .. lookCount]: the figures drawn this frame in place
-- of the stretch's layers (none: the stretch's own layers are drawn), each a shape (its text) and the figure's beams it
-- lights (1-based; nil: every beam), each drawn on the rig's members for its shape that hold it (lookOf: each laser's
-- look, the shown plan's, an index into looks, 0 for none; LaserFrame draws a laser with a plan the look whose figure
-- holds it, lookOf's first, so every figure draws on its own lasers); level: each laser's level (0:
-- dark); colour: each laser's colour role; fire: whether the laser is in a fire (a flash, shown only where the flash
-- gate accepts fireTime, the song time its fire began); value: the look's moving value by laser, which the figure
-- modules read
-- the record LaserFrame sets as the frame's coord around each look's draw: coord's value and the look's beams
export type CoordInput = { value: { number }, beams: { number }? }
export type CoordLook = { shape: string, beams: { number }? }
export type Coord = {
	looks: { CoordLook },
	lookCount: number,
	lookOf: { number },
	level: { number },
	colour: { LaserNames.Colour },
	fire: { boolean },
	fireTime: { number },
	value: { number },
}
-- one coordination-layer laser fire over a track (LaserEngine.coordOnsets): its beat and the emitters (indices in the
-- rig's order) whose fire begins there; and a beat span in which the coordination layer drives the lasers
export type CoordFire = { beat: number, emitters: { number } }
export type CoordSpan = { startBeat: number, endBeat: number }
export type Context = {
	beat: number,
	songTime: number,
	reduceMotion: boolean,
	force: Force?,
	steady: boolean?,
	coord: Coord?,
}
-- a track's compiled engine (LaserPlan.compile): the venue's record, its colour pair, the section map, the plan, the
-- beats' times, the flash onsets, every forceable layer by key with its epoch, between's epoch, and the frame's
-- buffers
export type Engine = {
	rig: Rig,
	trackKey: string,
	genre: LaserNames.Genre,
	-- the track's colour pair (LaserScore's): the hero and accent colours a renderer shows for the roles
	colourPair: LaserNames.ColourPair,
	bars: { SectionMap.Bar },
	barStarts: { number },
	endBeat: number,
	steps: { Step },
	stepStarts: { number },
	reduced: { Reduced },
	reducedStarts: { number },
	between: Layer?,
	betweenEpoch: number,
	forced: { [string]: Layer },
	forcedEpoch: { [string]: number },
	sweepBars: number,
	-- the hold every layer steps on (brief 55 item 19: the score's holdBeats)
	holdBeats: number,
	hops: { number },
	chaseStep: number,
	hitBeats: number,
	-- brief 76 item 24: the least a laser's flash lasts and the least gap between two, in beats at the track's fastest
	-- beat (LaserFire.floors; LaserPlanOnsets sets them at compile, 0 until then), copied to every frame
	flashOn: number,
	flashGap: number,
	onsetBeats: { number },
	-- brief 76: the last beat LaserFrame evaluated, so a fired pulse shorter than a frame still shows (nil: none yet)
	lastBeat: number?,
	-- brief 76 item 24: the beat the burst shown by the last frame LaserFrame evaluated started at (nil: that frame
	-- showed none, or none yet), so an off frame lies between any two bursts shown
	lastBurst: number?,
	-- brief 85: the epoch record of the frames a ctx.coord look draws (LaserCoordEpoch; made on the first such frame)
	coordEpoch: LaserCoordEpoch.State?,
	onsetTimes: { number },
	onsetShapes: { string },
	-- each onset's lasers with a lit beam in its hit, by emitter id (the flash limit's keys)
	onsetEmitters: { { string } },
	out: Out,
	frame: Frame,
	owner: { Layer? },
	-- the context LaserFrame.hitAt evaluates with
	scan: Context,
	-- brief 85: the layer records LaserFrame draws a ctx.coord look with, by its key (made on its first draw; its members
	-- rewritten each draw: the rig's members for the shape that draw it, LaserFrame's lookFor)
	coordLayers: { [string]: Layer }?,
	-- brief 85: the one record LaserFrame sets as engine.frame.coord around each look's draw (made on the first look drawn;
	-- its value and beams rewritten per look)
	coordInput: CoordInput?,
}
local LEVEL = LaserNames.Level
local KEY = "%s:%s"
-- every shape and level by its text, so a name held as text (a Layer's) reaches its typed value
local SHAPE_OF: { [string]: Shape } = {}
for shape: string in LaserNames.LevelOf do
	SHAPE_OF[shape] = shape :: Shape
end
table.freeze(SHAPE_OF)
type Draw = (shape: Shape, layout: Layout, frame: Frame, members: { number }?) -> boolean
local DRAW: { [string]: Draw } = {}
DRAW[LEVEL.Fan] = LaserFanMoves.evaluate
DRAW[LEVEL.Group] = LaserGroupShapes.evaluate
DRAW[LEVEL.Venue] = LaserVenueShapes.evaluate
table.freeze(DRAW)
-- the shapes drawn by their own module (brief 76's coordinated shapes), before the dispatch by level; and which of
-- them each module draws in full
-- OneBeam: the shapes the module lights at one beam per laser, so a venue's record budgets them at one
type ShapeModule = { Shapes: { Shape }, Ready: { [Shape]: true }, OneBeam: { [Shape]: true }, evaluate: Draw }
local SHAPE_MODULES: { ShapeModule } = { LaserChaseShapes, LaserSnapShapes, LaserCoordFigures }
local BY_SHAPE: { [string]: Draw } = {}
local READY: { [string]: boolean } = {}
local ONE_BEAM: { [string]: boolean } = {}
for _, module in SHAPE_MODULES do
	for _, shape in module.Shapes do
		BY_SHAPE[shape] = module.evaluate
		READY[shape] = false
	end
	for shape in module.Ready do
		READY[shape] = true
	end
	for shape in module.OneBeam do
		ONE_BEAM[shape] = true
	end
end
table.freeze(BY_SHAPE)
table.freeze(READY)
table.freeze(ONE_BEAM)

local LaserDraw = {}

LaserDraw.Layers = table.freeze({ None = 0, Hero = 1, Accent = 2 })

function LaserDraw.key(level: string, shape: string): string
	return string.format(KEY, level, shape)
end

function LaserDraw.draw(
	level: string,
	shape: string,
	layout: Layout,
	frame: Frame,
	members: { number }?,
	oneBeam: boolean?
): boolean
	local byShape, typed = BY_SHAPE[shape], SHAPE_OF[shape]
	local draw = if byShape ~= nil then byShape else DRAW[level]
	if draw == nil or typed == nil then
		return false
	end
	layout.oneBeam, layout.shift = oneBeam == true, frame.shift
	local drawn = draw(typed :: Shape, layout, frame, members)
	layout.oneBeam, layout.shift = false, 0
	return drawn
end

-- the level a shape plays at by its text (LaserNames.LevelOf), nil for no shape
function LaserDraw.levelOf(shape: string): string?
	local typed = SHAPE_OF[shape]
	return if typed ~= nil then LaserNames.LevelOf[typed :: Shape] else nil
end

function LaserDraw.drawsByShape(shape: string): boolean
	return BY_SHAPE[shape] ~= nil
end

-- whether a shape-dispatched shape lights one beam per laser (its module's OneBeam)
function LaserDraw.oneBeam(shape: string): boolean
	return ONE_BEAM[shape] == true
end

function LaserDraw.inFigure(shape: string, layout: Layout, i: number, beams: { number }?): boolean
	local typed = SHAPE_OF[shape]
	return typed ~= nil and LaserCoordFigures.lights(typed :: Shape, layout, i, beams)
end

function LaserDraw.isStill(shape: string): boolean
	local typed = SHAPE_OF[shape]
	return typed ~= nil and LaserCoordFigures.Still[typed :: Shape] == true
end

function LaserDraw.isReady(shape: string): boolean
	local ready = READY[shape]
	return if ready ~= nil then ready else SHAPE_OF[shape] ~= nil
end

function LaserDraw.aim(rig: Rig, i: number, beam: LaserField.Beam): (boolean, number, number, number)
	local span = rig.spans[i]
	if span == nil then
		return false, 0, 0, 0
	end
	local yaw, pitch, clamped = LaserAimWorld.solve(span, rig.layout.emitters[i].position, beam.x, beam.y, beam.z)
	local dx, dy, dz = LaserAimWorld.direction(yaw, pitch)
	return not clamped, dx, dy, dz
end

return table.freeze(LaserDraw)
