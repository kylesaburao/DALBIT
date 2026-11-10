--!strict
-- LaserDraw: what the laser engine's venue record and per-track plan (LaserPlan) and its per-frame evaluation
-- (LaserFrame) share (brief 51 items 58, 79 and 92): the venue's record, a shape's key by its level, the one dispatch
-- from a level to the module that draws it, the one test a drawn beam takes before it lights, and the renderer's
-- contract (Out, BeamOut).
--
-- The engine selects nothing (item 92): a layer's members are the lasers the layout assigns to its level (LaserPlan),
-- and a drawn beam lights only when its target is inside its emitter's aim span (LaserAimWorld.solve, no clamp). A span
-- whose window has no Low (today's stadium classes: their lowest is the old far-wall rule, LaserScan.lowest) is opened
-- straight down by openSpans: item 79 lets a ray run under that rule where its first hit is the stands band. No ray is
-- traced here: the renderer's per-beam cast (BeamCast) draws each lit beam to its first hit and is the hit test.
--
-- The renderer's contract (item 92), on Out every frame:
--   Out.epoch      -- a number that changes exactly when any layer's shape changes: a new stretch or step shape (a
--                  -- build's last-bar sweep included), a peak burst's star and its sunburst on the burst's second
--                  -- beat (item 41), the start or end of a STAFF force, a REDUCE MOTION stretch change, entering or
--                  -- leaving between tracks. It is constant within a shape (hold blanks and a build's dark beat don't
--                  -- move it). A renderer draws each beam to its first hit, the rig's frame steel and a pylon
--                  -- included (brief 55 item 8), and darkens a laser and its mirror partner whose drawn beam dips
--                  -- under item 69's clearance, until epoch changes: the dark flag belongs to a shape
--   BeamOut.layer  -- the layer that lit the beam: Layers.Hero (the hero, or the only layer), Layers.Accent (a drop's
--                  -- accent), Layers.None when unlit
--   Out.hero, Out.accent -- the layers' shape names
--
-- API:
--   LaserDraw.Layers                                 { None, Hero, Accent }: BeamOut.layer's values
--   LaserDraw.key(level, shape) -> string           a shape's key at a level (the venue sweep is the sweep at the venue
--                                                   level, item 39)
--   LaserDraw.draw(level, shape, layout, frame, members) -> boolean
--     the level's module draws the shape into the layout (LaserFanMoves, LaserGroupShapes, LaserVenueShapes); false when
--     that level doesn't draw it or the names aren't a level and a shape
--   LaserDraw.levelOf(shape) -> string?             the level a shape (by its text) plays at; nil for no shape
--   LaserDraw.openSpans(emitters, spans, rig) -> { Span? }   the spans with every window without a Low opened down
--   LaserDraw.aim(rig, i, beam) -> (ok, dx, dy, dz)  the unit world direction from emitter i's lens to the beam's
--                                                   target, and whether the beam may light (inside its span)
-- Pure: no Roblox API, no Kit, no random source. Allocation: openSpans builds its list; the rest none. State: none.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserDraw. Mirror of
-- studio/club/client/Show/Laser/LaserDraw.luau. Test: studio/club/tests/show/laser_engine.luau.
local LaserAimWorld = require("./LaserAimWorld")
local LaserFanMoves = require("./LaserFanMoves")
local LaserField = require("./LaserField")
local LaserGroupShapes = require("./LaserGroupShapes")
local LaserNames = require("./LaserNames")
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
	HoldBlankBeats: number,
	IntroLevel: number,
	BetweenLevel: number,
	ReduceFadeBeats: number,
}
-- a venue's input (LaserPlan.rig): its emitters, anchors, Kit rig and names, each emitter's span by its index
-- (LaserAimWorld.spans; windows without a Low are opened here), the shape fields' and the engine's tuning, the bar's beats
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
}
-- one stretch of a track's plan, [startBeat, endBeat) over SectionMap bars startBar .. endBar: its layers (hero, a drop's
-- accent; nil when dark), the burst's star and sunburst (a peak drop's first bar), the narrowing sweep of a build's last
-- bar, the build's dark beat, and the frame's timing: shapeBar and shapeBars (the bar its shape counts from and its
-- length), turnBars (item 34) and holdBars (item 22). epoch is Out.epoch while its hero and accent draw, starEpoch over
-- the burst's star beat, sunburstEpoch over the rest of its bar, and sweepEpoch over the narrowing sweep's bar (each set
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
	holdBars: number,
	hero: Layer?,
	accent: Layer?,
	star: Layer?,
	sunburst: Layer?,
	sweep: Layer?,
	darkBeat: number?,
	dropStart: boolean,
	whiteHits: boolean,
	epoch: number,
	starEpoch: number?,
	sunburstEpoch: number?,
	sweepEpoch: number?,
	-- the stretch's shape at each level, for a force that names none
	atLevel: { [string]: Layer },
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
export type Context = { beat: number, songTime: number, reduceMotion: boolean, force: Force? }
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
	-- the hold a force blanks on (Score.HoldBars.Edm)
	forceHold: number,
	hops: { number },
	chaseStep: number,
	hitBeats: number,
	onsetBeats: { number },
	onsetTimes: { number },
	onsetShapes: { string },
	out: Out,
	frame: Frame,
	owner: { Layer? },
	-- the context LaserFrame.hitAt evaluates with
	scan: Context,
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

local LaserDraw = {}

LaserDraw.Layers = table.freeze({ None = 0, Hero = 1, Accent = 2 })

function LaserDraw.key(level: string, shape: string): string
	return string.format(KEY, level, shape)
end

function LaserDraw.draw(level: string, shape: string, layout: Layout, frame: Frame, members: { number }?): boolean
	local draw, typed = DRAW[level], SHAPE_OF[shape]
	if draw == nil or typed == nil then
		return false
	end
	return draw(typed :: Shape, layout, frame, members)
end

-- the level a shape plays at by its text (LaserNames.LevelOf), nil for no shape
function LaserDraw.levelOf(shape: string): string?
	local typed = SHAPE_OF[shape]
	return if typed ~= nil then LaserNames.LevelOf[typed :: Shape] else nil
end

function LaserDraw.openSpans(emitters: { RigTypes.Emitter }, spans: { Span? }, rig: RigTypes.KitRig): { Span? }
	local out: { Span? } = {}
	for i, e in emitters do
		local s = spans[i]
		local window = rig.Aims[e.aim]
		if s ~= nil and window ~= nil and window.Low == nil then
			out[i] = table.freeze({ centre = s.centre, pan = s.pan, low = -math.pi / 2, high = s.high })
		else
			out[i] = s
		end
	end
	return out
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
