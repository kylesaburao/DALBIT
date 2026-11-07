--!strict
-- LaserDraw: what the laser engine's preparation (LaserSelect), its per-track plan (LaserPlan) and its per-frame
-- evaluation (LaserFrame) share (brief 51 items 58 and 79): the prepared venue's record, a shape's key by its level,
-- the one dispatch from a level to the module that draws it, and the one test a drawn beam takes before it lights.
--
-- A drawn beam lights only when:
--   - its target is inside its emitter's aim span (LaserAimWorld.solve, no clamp). A span whose window has no Low (today's
--     stadium classes: their lowest is the old far-wall rule, LaserScan.lowest) is opened straight down by openSpans:
--     item 79 lets a ray run under that rule where its first hit is the stands band, and LaserRay holds the rest;
--   - its ray, carried on through the target to its first hit, passes LaserRay (an intended surface, clear of the crowd
--     and, in ECLIPSE, of the overhead band).
--
-- API:
--   LaserDraw.key(level, shape) -> string           a shape's key at a level (the venue sweep is the sweep at the venue
--                                                   level, item 39)
--   LaserDraw.draw(level, shape, layout, frame, members) -> boolean
--     the level's module draws the shape into the layout (LaserFanMoves, LaserGroupShapes, LaserVenueShapes); false when
--     that level doesn't draw it or the names aren't a level and a shape
--   LaserDraw.levelOf(shape) -> string?             the level a shape (by its text) plays at; nil for no shape
--   LaserDraw.openSpans(emitters, spans, rig) -> { Span? }   the spans with every window without a Low opened down
--   LaserDraw.aim(rig, i, beam) -> (ok, dx, dy, dz)  the unit world direction from emitter i's lens to the beam's
--                                                   target, and whether the beam may light (the test above)
-- Pure: no Roblox API, no Kit, no random source. Allocation: openSpans builds its list; the rest none. State: none.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserDraw. Mirror of
-- studio/club/client/Show/Laser/LaserDraw.luau. Test: studio/club/tests/show/laser_engine.luau.
local LaserAimWorld = require("./LaserAimWorld")
local LaserFanMoves = require("./LaserFanMoves")
local LaserField = require("./LaserField")
local LaserGroupShapes = require("./LaserGroupShapes")
local LaserNames = require("./LaserNames")
local LaserRay = require("./LaserRay")
local LaserVenueShapes = require("./LaserVenueShapes")
local RigTypes = require("../../RigTypes")
local SectionMap = require("./SectionMap")

type Layout = LaserField.Layout
type Frame = LaserField.Frame
type Span = LaserAimWorld.Span
type Level = LaserNames.Level
type Shape = LaserNames.Shape

-- a shape's selection on a venue: the emitters that throw it (indices, in azimuth order, mirror partners together) and
-- the most beams one of them lights at once
export type Pick = { level: string, shape: string, members: { number }, perEmitter: number }
-- Kit.LaserEngine.Engine
export type Tuning = {
	BeamCap: { [string]: number },
	AccentShare: number,
	HoldBlankBeats: number,
	IntroLevel: number,
	BetweenLevel: number,
	ReduceFadeBeats: number,
	Select: { Turns: number, Progress: number, Beats: number },
	Check: { StillDegrees: number, StepBeats: number, ClearanceBars: number },
}
-- a venue prepared once (LaserSelect.prepare): its layout, opened spans, ray obstacles, beam cap and every shape's pick
export type Rig = {
	venue: string,
	layout: Layout,
	spans: { Span? },
	rays: LaserRay.Set,
	cap: number,
	picks: { [string]: Pick },
	tuning: Tuning,
	barBeats: number,
	warn: LaserField.Warn,
}

-- one layer of a stretch: a shape at its level drawn by its members, in a colour role at a brightness (0 to 1); still
-- when its beams hold their aim (LaserPlan's STILL), so the frame blanks them at the end of each genre hold
export type Layer = {
	level: string,
	shape: string,
	members: { number },
	colour: LaserNames.Colour,
	bright: number,
	still: boolean,
}
-- one stretch of a track's plan, [startBeat, endBeat) over SectionMap bars startBar .. endBar: its layers (hero, a drop's
-- accent; nil when dark), the burst's star and sunburst (a peak drop's first bar), the narrowing sweep of a build's last
-- bar, the build's dark beat, and the frame's timing: shapeBar and shapeBars (the bar its shape counts from and its
-- length), turnBars (item 34) and holdBars (item 22)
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
	-- the stretch's shape at each level, for a force that names none
	atLevel: { [string]: Layer },
}
-- REDUCE MOTION's stretch (item 52): one still layer, its colour fading in from the last stretch's over ReduceFadeBeats
export type Reduced = { startBeat: number, endBeat: number, layer: Layer?, from: LaserNames.Colour }
-- one beam of the evaluated frame (item 1 of slice 4): its target and the unit world direction from its lens, whether
-- it is lit, its brightness, colour role (white on a flash) and whether it is in a flash
export type BeamOut = {
	lit: boolean,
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
-- count, the stretch's phase and shapes, and a REDUCE MOTION fade (blend from colourFrom to the beams' colour, 0 to 1)
export type Out = {
	beams: { { BeamOut } },
	lit: number,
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
-- a track's compiled engine (LaserPlan.compile): the prepared venue, the section map, the plan, the beats' times, the
-- flash onsets, every forceable layer by key, and the frame's buffers
export type Engine = {
	rig: Rig,
	trackKey: string,
	genre: LaserNames.Genre,
	bars: { SectionMap.Bar },
	barStarts: { number },
	endBeat: number,
	steps: { Step },
	stepStarts: { number },
	reduced: { Reduced },
	reducedStarts: { number },
	between: Layer?,
	forced: { [string]: Layer },
	sweepBars: number,
	hops: { number },
	chaseStep: number,
	hitBeats: number,
	onsetBeats: { number },
	onsetTimes: { number },
	onsetShapes: { string },
	fallbacks: { Fallback },
	out: Out,
	frame: Frame,
	owner: { Layer? },
	-- the context LaserFrame.hitAt evaluates with
	scan: Context,
}
-- a shape the venue couldn't throw and what took its place (nil: the stretch's layer stays dark)
export type Fallback = { startBar: number, phase: LaserNames.Phase, from: string, to: string? }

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
	local e = rig.layout.emitters[i]
	local yaw, pitch, clamped = LaserAimWorld.solve(span, e.position, beam.x, beam.y, beam.z)
	local dx, dy, dz = LaserAimWorld.direction(yaw, pitch)
	if clamped then
		return false, dx, dy, dz
	end
	local ok = LaserRay.passes(rig.rays, e.position, dx, dy, dz, e.stage)
	return ok, dx, dy, dz
end

return table.freeze(LaserDraw)
