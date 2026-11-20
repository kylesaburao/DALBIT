--!strict
-- LaserField: what the laser engine's shape fields share (brief 51 items 6, 7, 34, 35, 58, 62 and 93): the per-frame input,
-- the layout a venue's rig is laid out in once (its live emitters, mirror partners, neighbour groups and the output
-- buffer every shape writes), and the small helpers of timing and geometry the three level modules
-- (LaserFanMoves, LaserGroupShapes, LaserVenueShapes) build on. Every beam a shape writes goes through put or putPair,
-- which hold it to LaserHeadroom's rule, so no shape writes a target the rule hasn't seen, and light it only in front of
-- its laser (item 93: each laser draws the part of a shape it faces; a target behind it is the part another laser draws,
-- so the beam stays dark by design, unwarned).
--
-- The layout (built once per rig, read by every frame; nothing here allocates per frame):
--   emitters  -- the rig's emitters, as given; beams[i][k] is emitter i's beam k, a target point and whether it is lit
--             -- and a hit (a white hit, item 47)
--   live      -- whether emitter i's set is live (Rig.Sets[set].Live): only live emitters ever light (item 64)
--   partner   -- the index of emitter i's mirror partner when both are live and name each other; primary is true on
--             -- the lower index of a pair and on every emitter without one. A mirrored shape computes primaries and
--             -- writes each partner as the mirror image (item 6): Round turns half a turn about the floor's centre,
--             -- Across reflects across the line from the floor's centre to the stage point (Rig.Mirror.Rule)
--   groups    -- the neighbour groups (item 10: emitters sharing a cluster), live emitters only, each in azimuth order
--             -- about the floor's centre; groupOrder the groups in azimuth order of their centres; groupOf[i] and
--             -- slot[i] emitter i's group and place in it
--   order     -- the live emitters in azimuth order about the floor's centre; azimuth[i] each one's
--   facing    -- each emitter's facing yaw (facingOf below), and facingX, facingY its plan unit vector: the way the
--             -- laser draws a shape toward (item 93)
--   core      -- the venue's core, which throws the roof shapes (items 43 and 45: the stadium's Centre ring, ECLIPSE's
--             -- booth): those sets' live emitters, else as many live emitters as those sets count, nearest the stage
--             -- point in plan (and any as near as the last), standing in until the sets are built (today's rig uses
--             -- the stand-in, item 64: the expected state, so it doesn't warn); in azimuth order
--   groupTop  -- each group's highest lens
--   meetZ     -- the meeting points' height: the stage point's, raised in a venue with a ring rig to its highest live
--             -- lens under the rig's lowest underside (item 79: meeting points reached level or from below)
--   member    -- whether emitter i takes part in the shape being drawn (select below); a scratch the shapes reuse
--   windows   -- each emitter's aim window (a Window: its aim span, LaserAimWorld's Span), absent for an emitter
--             -- without one; put and putPair hold a target to it (brief 55 items 30 and 31)
--   shift     -- the frame's hold step (Frame.shift) while a shape draws, 0 otherwise; LaserDraw.draw sets it for the
--             -- call, and put and putPair slide an edge-held beam by it (brief 55 item 31)
-- A Frame is one moment of a shape: bar (bars into the shape, fractional), length (the shape's bars), beat (the beat in
-- its bar, fractional), barBeats, turnBars (bars per turn, item 34: turnBars below), chaseStep (a chase's step as a
-- share of a bar, item 27), meet (the meeting point, item 35: meetPoint below), energy (0 to 1), hold and holdBeats (the
-- hold's number from the track's first bar and its length in beats, brief 55 item 19) and shift (the hold step, brief 55
-- item 15: holdShift below, added to every beam's place across its shape by place below); flashOn and flashGap (brief
-- 76 item 24, optional: the least a laser's flash lasts and the least gap between two, in beats).
--
-- API:
--   LaserField.layout(emitters, anchors, rig, names, tuning, warn, windows?) -> Layout
--     windows: each emitter's aim window by index (LaserPlan.rig passes its spans); nil: none
--   LaserField.wrap(a) -> number                     an angle wrapped into (-pi, pi]
--   LaserField.held(window, from, x, y) -> (x, y)    a plan point held into a window's pan: turned about the lens to
--                                                    the pan's nearest edge at the same plan distance, else as given
--   LaserField.clear(layout)                         every beam unlit
--   LaserField.select(layout, members) -> { number }  marks the emitters a shape draws (members, live ones only; nil:
--                                                    every live emitter) and returns them in azimuth order or as given
--   LaserField.leads(layout, i) -> boolean           whether member i computes its own beams in a mirrored shape: it
--                                                    has no member partner, or it is its pair's primary
--   LaserField.facingOf(emitter, names, centre) -> number   an emitter's facing yaw (item 93): the bearing from its
--                                                    lens to the floor's centre for today's Out and Down classes, its
--                                                    built yaw for every other class
--   LaserField.ahead(layout, i, x, y) -> boolean     whether a plan point is in front of emitter i: not behind the line
--                                                    through its lens square to its facing
--   LaserField.fanAim(layout, i, meet) -> (yaw, pitch, distance)   a fan's aim (item 93): emitter i's facing, at the
--                                                    meeting point's elevation and distance from its lens
--   LaserField.rankIn(layout, list, i, mirrored) -> (rank, count)   member i's place 1.. among list's entries that
--                                                    draw (members; in a mirrored shape those that lead), and how
--                                                    many draw: what a chase or a stepping wave counts over
--   LaserField.reaches(layout, i, x, y, z) -> boolean   whether emitter i's beam to the point keeps LaserHeadroom's
--                                                    rule as it stands, unlifted, and its window's hold (put) leaves
--                                                    it where it is, inside the pan and between Low and High: a shape
--                                                    meeting at one point leaves out a laser that would be lifted or
--                                                    held off it (brief 55 items 25 and 32)
--   LaserField.rankAlong(layout, i, ux, uy) -> number   emitter i's place 1.. in its group, the group's live emitters
--                                                    ordered by how far each one's facing points along (ux, uy) (ties
--                                                    by slot): the share of a line shape the laser faces
--   LaserField.put(layout, i, k, x, y, z, lit, hit, roof)
--     emitter i's beam k at the target held to its window's nearest edge (brief 55 items 30, "Lift to lowest tilt", and
--     31): its plan point into the window's pan (held), then its height fitted by LaserHeadroom (roof: a roof beam,
--     item 40) within the heights the window's Low and High give at that point, so the beam stays lit at the edge.
--     A held beam slides along the edge it is held to by layout.shift times the fan's beam gap (Shapes.Fan.Spread
--     over FanBeams' gaps): turned about the lens along Low or High, raised along the pan's edge, then held and
--     fitted again, so it steps at each hold (item 19); a roof beam doesn't slide (it threads a gap). A non-roof
--     target no height holds, where a ring rig stands, is moved along its plan line to the run where its window's
--     edge meets the rig's lowest underside (pulled in where the Low rises over it, pushed out where the High stays
--     under it), so the beam ends lit on the ring steel (item 8). A target that still can't keep both the clearance
--     and the window (the clearance wins), or a dead emitter, is written unlit, the first warned (Reason.Dark) with
--     the emitter's id, unless the target is only too near its lens (a height holds where its plan line reaches the
--     stands' wall, so the line is good and the target sits short of where the clearance lets a beam on it end: a
--     point of the shape at the laser itself), which is dark with no warning; a target behind the emitter (ahead, on
--     the target as given) is written unlit
--   LaserField.putPair(layout, i, k, x, y, z, lit, hit)
--     put for primary i, and its partner's mirrored beam at the mirror image, each held, slid (the partner's the
--     mirror's way) and pulled in as put's, both at one height that holds for both (each one's clearance and
--     window), warned with Reason.PairDark when none does (not when either target is only too near its lens, as
--     put's); both unlit when either target is behind its emitter; put alone when the partner isn't a member
--   LaserField.Reason                                 the warnings' reasons: Dark (put), PairDark (putPair)
--   LaserField.fits(layout, i, x, y, z, roof) -> boolean   whether put would light emitter i's beam to the point: some
--                                                    height holds the clearance and its window there (false: put
--                                                    leaves it dark, warned as put says); a shape that would rather
--                                                    leave such a beam dark by its own rule asks first
--   LaserField.dark(layout, i, k)                     emitter i's beam k dark, and its partner's mirrored beam when the
--                                                    partner is a member (a mirrored shape's beams outside a fan)
--   LaserField.mirrorPoint(layout, x, y, z) -> (x, y, z)    the mirror image of a point by the rig's rule
--   LaserField.mirrorBeam(layout, k, n) -> number           the partner's beam for beam k of n: k under Round, the
--                                                            fan's other end under Across (a reflection turns a fan)
--   LaserField.fanBeams(layout, i) -> (first, count)        the beams of emitter i a fan lights: Tuning.FanBeams of
--                                                            them (item 7) at the middle of its own; the middle one
--                                                            alone while layout.oneBeam is set (a calm layer, brief 55
--                                                            item 9: a sheet or halo of one beam per laser)
--   LaserField.meetPoint(anchors, tuning, hop, height) -> (x, y, z)  the meeting point of a phrase hop (item 35): 0
--                                                            over the stage, 1 over the floor's centre, then Meet.Spots
--                                                            places round the bowl, all at height (nil: the stage
--                                                            point's; the engine passes the layout's meetZ)
--   LaserField.turnBars(tuning, phase, step, steps) -> number   bars per turn (item 34): Soft in calm sections, intros
--                                                            and rests (brief 55 item 9), Main in main sections, Drop
--                                                            in drops, Calm otherwise; a build's turning speed steps
--                                                            evenly from Calm's to Drop's over its steps
--   LaserField.holdShift(tuning, hold) -> number             the hold step's shift for the hold numbered hold (from the
--                                                            track's first bar): HoldStep of a beam gap, half of it
--                                                            back on even holds and half forward on odd ones, so a
--                                                            beam held still steps to its next pose at each hold's end
--   LaserField.place(frame, c) -> number                     beam c's place across its shape at the frame (c plus the
--                                                            frame's shift): what a shape spreads its beams by
--   LaserField.turn(frame) -> number                         the frame's turn angle, radians
--   LaserField.hit(frame, tuning, downbeat) -> boolean       whether the frame is in a hit: the first HitBeats of a
--                                                            beat, of the bar's first beat only when downbeat
--   LaserField.flashFloors(frame) -> (on, gap)               the least a laser's flash lasts and the least gap between
--                                                            two, in beats (Frame.flashOn and flashGap; 0 for none)
--   LaserField.flashStep(bars, frame) -> number              a step of bars bars doubled until it lasts at least the
--                                                            frame's flashOn: a self-firing shape's step, on the beat
--   LaserField.chase(frame, count, back) -> number           the chase's place 1..count at the frame, a step a
--                                                            chaseStep; back: there and back
--   LaserField.spread(k, n) -> number                        beam k of n across a fan, -1 to 1; one beam at 0, its
--                                                            place's shift (k - 1) a share of the half fan, so a lone
--                                                            beam steps at each hold's end too
--   LaserField.swing(frame, tuning) -> number                a motion's share at the frame's energy, EnergyFloor to 1
--   LaserField.toward(from, x, y, z) -> (yaw, pitch, distance)    the world direction and distance to a point
--   LaserField.along(from, yaw, pitch, distance) -> (x, y, z)     the point at a world direction and distance
-- Parts, each a strict sibling this file re-exports (callers keep LaserField.x): LaserFieldTypes the types,
-- LaserFieldLayout layout and facingOf, LaserFieldPut put, putPair and the window and mirror geometry (wrap, held,
-- ahead, fanAim, reaches, mirrorPoint, mirrorBeam, dark, Reason), LaserFieldTiming the timing and direction helpers
-- (fanBeams to along). This file holds clear, select, leads, rankIn and rankAlong.
-- Pure: no Roblox API, no Kit, no random source; the rig, names and tuning (Kit.LaserEngine.Shapes) are passed in.
-- Allocation: layout builds the layout; the rest none. State: none beyond the layout a caller holds. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserField. Mirror of studio/club/client/Show/Laser/LaserField.luau.
-- Test: studio/club/tests/show/laser_headroom.luau.
local LaserFieldLayout = require("./LaserFieldLayout")
local LaserFieldPut = require("./LaserFieldPut")
local LaserFieldTiming = require("./LaserFieldTiming")
local LaserFieldTypes = require("./LaserFieldTypes")

export type Window = LaserFieldTypes.Window
export type Beam = LaserFieldTypes.Beam
export type Frame = LaserFieldTypes.Frame
export type Tuning = LaserFieldTypes.Tuning
export type Warn = LaserFieldTypes.Warn
export type Layout = LaserFieldTypes.Layout

local LaserField = {}

LaserField.Reason = LaserFieldPut.Reason

LaserField.facingOf = LaserFieldLayout.facingOf
LaserField.layout = LaserFieldLayout.layout

function LaserField.clear(layout: Layout)
	for _, beams in layout.beams do
		for _, b in beams do
			b.lit, b.hit, b.level = false, false, nil
		end
	end
end

function LaserField.select(layout: Layout, members: { number }?): { number }
	local list: { number } = if members ~= nil then members else layout.order
	for i = 1, #layout.member do
		layout.member[i] = false
	end
	for _, i in list do
		layout.member[i] = layout.live[i] == true
	end
	return list
end

function LaserField.leads(layout: Layout, i: number): boolean
	local j = layout.partner[i]
	return j == nil or not layout.member[j] or layout.primary[i]
end

function LaserField.rankIn(layout: Layout, list: { number }, i: number, mirrored: boolean): (number, number)
	local rank, count = 0, 0
	for _, k in list do
		if layout.member[k] and (not mirrored or LaserField.leads(layout, k)) then
			count += 1
			if k == i then
				rank = count
			end
		end
	end
	return rank, count
end

function LaserField.rankAlong(layout: Layout, i: number, ux: number, uy: number): number
	local mine, slot = layout.facingX[i] * ux + layout.facingY[i] * uy, layout.slot[i]
	local rank = 1
	for _, k in layout.groups[layout.groupOf[i]] do
		local theirs = layout.facingX[k] * ux + layout.facingY[k] * uy
		if theirs < mine or (theirs == mine and layout.slot[k] < slot) then
			rank += 1
		end
	end
	return rank
end

LaserField.ahead = LaserFieldPut.ahead
LaserField.fanAim = LaserFieldPut.fanAim
LaserField.reaches = LaserFieldPut.reaches
LaserField.wrap = LaserFieldPut.wrap
LaserField.held = LaserFieldPut.held
LaserField.fits = LaserFieldPut.fits
LaserField.put = LaserFieldPut.put
LaserField.mirrorPoint = LaserFieldPut.mirrorPoint
LaserField.mirrorBeam = LaserFieldPut.mirrorBeam
LaserField.putPair = LaserFieldPut.putPair
LaserField.dark = LaserFieldPut.dark

LaserField.fanBeams = LaserFieldTiming.fanBeams
LaserField.meetPoint = LaserFieldTiming.meetPoint
LaserField.turnBars = LaserFieldTiming.turnBars
LaserField.holdShift = LaserFieldTiming.holdShift
LaserField.place = LaserFieldTiming.place
LaserField.turn = LaserFieldTiming.turn
LaserField.hit = LaserFieldTiming.hit
LaserField.flashFloors = LaserFieldTiming.flashFloors
LaserField.flashStep = LaserFieldTiming.flashStep
LaserField.chase = LaserFieldTiming.chase
LaserField.spread = LaserFieldTiming.spread
LaserField.swing = LaserFieldTiming.swing
LaserField.toward = LaserFieldTiming.toward
LaserField.along = LaserFieldTiming.along

return table.freeze(LaserField)
