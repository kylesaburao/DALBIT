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
-- item 15: holdShift below, added to every beam's place across its shape by place below).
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
--     the emitter's id; a target behind the emitter (ahead, on the target as given) is written unlit
--   LaserField.putPair(layout, i, k, x, y, z, lit, hit)
--     put for primary i, and its partner's mirrored beam at the mirror image, each held, slid (the partner's the
--     mirror's way) and pulled in as put's, both at one height that holds for both (each one's clearance and
--     window), warned with Reason.PairDark when none does; both unlit when either target is behind its emitter; put
--     alone when the partner isn't a member
--   LaserField.Reason                                 the warnings' reasons: Dark (put), PairDark (putPair)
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
--   LaserField.chase(frame, count, back) -> number           the chase's place 1..count at the frame, a step a
--                                                            chaseStep; back: there and back
--   LaserField.spread(k, n) -> number                        beam k of n across a fan, -1 to 1; one beam at 0, its
--                                                            place's shift (k - 1) a share of the half fan, so a lone
--                                                            beam steps at each hold's end too
--   LaserField.swing(frame, tuning) -> number                a motion's share at the frame's energy, EnergyFloor to 1
--   LaserField.toward(from, x, y, z) -> (yaw, pitch, distance)    the world direction and distance to a point
--   LaserField.along(from, yaw, pitch, distance) -> (x, y, z)     the point at a world direction and distance
-- Pure: no Roblox API, no Kit, no random source; the rig, names and tuning (Kit.LaserEngine.Shapes) are passed in.
-- Allocation: layout builds the layout; the rest none. State: none beyond the layout a caller holds. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserField. Mirror of studio/club/client/Show/Laser/LaserField.luau.
-- Test: studio/club/tests/show/laser_headroom.luau.
local LaserHeadroom = require("./LaserHeadroom")
local LaserNames = require("./LaserNames")
local RigTypes = require("../../RigTypes")

type Emitter = RigTypes.Emitter
type Anchors = RigTypes.Anchors
type Point = RigTypes.Point

-- an emitter's aim window in the plan frame (LaserAimWorld's Span): the world yaw at its pan's middle, the pan either
-- side, and its lowest and highest elevation, radians
export type Window = { centre: number, pan: number, low: number, high: number }
export type Beam = { x: number, y: number, z: number, lit: boolean, hit: boolean }
export type Frame = {
	bar: number,
	length: number,
	beat: number,
	barBeats: number,
	turnBars: number,
	chaseStep: number,
	meet: Point,
	energy: number,
	hold: number,
	holdBeats: number,
	shift: number,
}
-- Kit.LaserEngine.Shapes
export type Tuning = {
	FanBeams: number,
	TurnBars: { Soft: number, Calm: number, Main: number, Drop: number },
	HoldStep: number,
	Meet: { Spots: number, RadiusShare: number },
	HitBeats: number,
	EnergyFloor: number,
	Fan: {
		Spread: number,
		Narrow: number,
		Sweep: number,
		Scissor: number,
		Cone: number,
		ConeClose: number,
		Wave: number,
		Drift: number,
	},
	Group: {
		Converge: number,
		SheetShare: number,
		SheetSwing: number,
		Joined: number,
		Cross: number,
		Cage: number,
		Tunnel: number,
	},
	Venue: {
		CeilingBob: number,
		HaloSpread: number,
		HaloWave: number,
		ColumnRise: number,
		Walls: number,
		RoofLift: number,
		Sweep: number,
	},
}
export type Warn = (reason: string, detail: string?) -> ()
export type Layout = {
	emitters: { Emitter },
	beams: { { Beam } },
	live: { boolean },
	partner: { [number]: number },
	primary: { boolean },
	azimuth: { number },
	order: { number },
	facing: { number },
	facingX: { number },
	facingY: { number },
	member: { boolean },
	oneBeam: boolean,
	core: { number },
	groups: { { number } },
	groupOrder: { number },
	groupOf: { [number]: number },
	slot: { [number]: number },
	groupCentre: { Point },
	groupTop: { number },
	meetZ: number,
	windows: { [number]: Window },
	shift: number,
	anchors: Anchors,
	bounds: LaserHeadroom.Bounds,
	across: boolean,
	axisX: number,
	axisY: number,
	names: RigTypes.KitNames,
	rig: RigTypes.KitRig,
	tuning: Tuning,
	warn: Warn,
}

local TURN = 2 * math.pi
-- a share of a distance within which two emitters stand equally near (plan rounding)
local TIE_SHARE = 1e-6
local PHASE = LaserNames.Phase

local LaserField = {}

-- the reasons put and putPair warn with when a beam is left dark
LaserField.Reason = table.freeze({
	Dark = "a beam's target can't keep both the clearance and its laser's window; it is left dark",
	PairDark = "a mirrored pair's targets can't both keep the clearance and their lasers' windows; they are left dark",
})

-- the live emitters' indices in azimuth order about a point (ties by id, so the order is the same every run)
local function byAzimuth(emitters: { Emitter }, indices: { number }, azimuth: { number })
	table.sort(indices, function(a: number, b: number): boolean
		if azimuth[a] ~= azimuth[b] then
			return azimuth[a] < azimuth[b]
		end
		return emitters[a].id < emitters[b].id
	end)
end

-- the neighbour groups: live emitters by cluster, each in azimuth order, the groups in azimuth order of their centres
local function groupsOf(layout: Layout, cx: number, cy: number)
	local byCluster: { [string]: number } = {}
	for _, i in layout.order do
		local key = layout.emitters[i].cluster
		local g = byCluster[key]
		if g == nil then
			g = #layout.groups + 1
			byCluster[key] = g
			layout.groups[g] = {}
		end
		table.insert(layout.groups[g], i)
		layout.groupOf[i] = g
		layout.slot[i] = #layout.groups[g]
	end
	local groupAzimuth: { number } = {}
	for g, members in layout.groups do
		local x, y, z, top = 0, 0, 0, -math.huge
		for _, i in members do
			local p = layout.emitters[i].position
			x, y, z, top = x + p.x, y + p.y, z + p.z, math.max(top, p.z)
		end
		layout.groupTop[g] = top
		local n = #members
		layout.groupCentre[g] = { x = x / n, y = y / n, z = z / n }
		groupAzimuth[g] = math.atan2(y / n - cy, x / n - cx) % TURN
		table.insert(layout.groupOrder, g)
	end
	table.sort(layout.groupOrder, function(a: number, b: number): boolean
		return groupAzimuth[a] < groupAzimuth[b]
	end)
end

-- the venue's core (the layout's header)
local function coreOf(layout: Layout)
	local count = 0
	for _, name in { layout.names.Set.Centre, layout.names.Set.Booth } do
		local set = layout.rig.Sets[name]
		if set ~= nil then
			count += if set.Count ~= nil then set.Count else 0
			for _, i in layout.order do
				if layout.emitters[i].set == name then
					table.insert(layout.core, i)
				end
			end
		end
	end
	if #layout.core > 0 or count == 0 then
		return
	end
	if #layout.order == 0 then
		layout.warn("the venue has no live emitters; its core is empty")
		return
	end
	-- the core sets aren't live (item 64: today's rig): the stand-in of the header, the expected state, not a fault
	local stage = layout.anchors.stage
	local near = table.clone(layout.order)
	local function distance(i: number): number
		local p = layout.emitters[i].position
		return (p.x - stage.x) ^ 2 + (p.y - stage.y) ^ 2
	end
	table.sort(near, function(a: number, b: number): boolean
		local da, db = distance(a), distance(b)
		if da ~= db then
			return da < db
		end
		return layout.emitters[a].id < layout.emitters[b].id
	end)
	-- every emitter as near as the last one counted joins, so a ring of equals stands in whole and keeps its symmetry
	local reach = distance(near[math.min(count, #near)]) * (1 + TIE_SHARE)
	for _, i in near do
		if distance(i) <= reach then
			table.insert(layout.core, i)
		end
	end
	byAzimuth(layout.emitters, layout.core, layout.azimuth)
end

-- each live emitter's partner by index, where both are live and name each other
local function partnersOf(layout: Layout)
	local index: { [string]: number } = {}
	for i, e in layout.emitters do
		index[e.id] = i
	end
	for i, e in layout.emitters do
		local j = if e.partner ~= nil then index[e.partner] else nil
		local paired = j ~= nil and j ~= i and layout.live[i] and layout.live[j]
		if paired and j ~= nil and layout.emitters[j].partner == e.id then
			layout.partner[i] = j
			layout.primary[i] = i < j
		else
			layout.primary[i] = true
		end
	end
end

-- the meeting points' height (item 79: reached level or from below): the stage point's, raised in a venue with a ring
-- rig to its highest live lens under the rig's lowest underside, so every such lens reaches it level or from below and
-- its ray carries on up
local function meetHeight(layout: Layout): number
	local z, under = layout.anchors.stage.z, layout.bounds.rigLow
	if under == nil then
		return z
	end
	for _, i in layout.order do
		local lens = layout.emitters[i].position.z
		if lens < under and not layout.emitters[i].stage then
			z = math.max(z, lens)
		end
	end
	return z
end

-- brief 51 item 93: Out and Down lenses are built facing out and fire inward (LaserScan), so they face the bowl's
-- centre; every other class faces its built yaw
function LaserField.facingOf(emitter: Emitter, names: RigTypes.KitNames, centre: Point): number
	local aim = emitter.aim
	if aim == names.Aim.Out or aim == names.Aim.Down then
		local p = emitter.position
		return math.atan2(centre.y - p.y, centre.x - p.x)
	end
	return emitter.yaw
end

function LaserField.layout(
	emitters: { Emitter },
	anchors: Anchors,
	rig: RigTypes.KitRig,
	names: RigTypes.KitNames,
	tuning: Tuning,
	warn: Warn,
	windows: { [number]: Window }?
): Layout
	local cx, cy = anchors.floorCentre.x, anchors.floorCentre.y
	local ax, ay = anchors.stage.x - cx, anchors.stage.y - cy
	local axis = math.sqrt(ax * ax + ay * ay)
	local across = rig.Mirror.Rule == names.Mirror.Across
	if across and axis <= 0 then
		warn("the rig mirrors Across but its stage point stands over the floor's centre; its pairs turn Round instead")
		across = false
	end
	local layout: Layout = {
		emitters = emitters,
		beams = {},
		live = {},
		partner = {},
		primary = {},
		azimuth = {},
		order = {},
		facing = {},
		facingX = {},
		facingY = {},
		member = {},
		oneBeam = false,
		core = {},
		groups = {},
		groupOrder = {},
		groupOf = {},
		slot = {},
		groupCentre = {},
		groupTop = {},
		meetZ = anchors.stage.z,
		windows = if windows ~= nil then windows else {},
		shift = 0,
		anchors = anchors,
		bounds = LaserHeadroom.bounds(anchors, rig.Clearance),
		across = across,
		axisX = if axis > 0 then ax / axis else 1,
		axisY = if axis > 0 then ay / axis else 0,
		names = names,
		rig = rig,
		tuning = tuning,
		warn = warn,
	}
	for i, e in emitters do
		local set = rig.Sets[e.set]
		layout.live[i] = set ~= nil and set.Live
		layout.member[i] = false
		layout.azimuth[i] = math.atan2(e.position.y - cy, e.position.x - cx) % TURN
		local facing = LaserField.facingOf(e, names, anchors.floorCentre)
		layout.facing[i], layout.facingX[i], layout.facingY[i] = facing, math.cos(facing), math.sin(facing)
		local beams: { Beam } = {}
		for k = 1, e.beams do
			local p = e.position
			beams[k] = { x = p.x, y = p.y, z = p.z, lit = false, hit = false }
		end
		layout.beams[i] = beams
		if layout.live[i] then
			table.insert(layout.order, i)
		end
	end
	byAzimuth(emitters, layout.order, layout.azimuth)
	partnersOf(layout)
	groupsOf(layout, cx, cy)
	coreOf(layout)
	layout.meetZ = meetHeight(layout)
	return layout
end

function LaserField.clear(layout: Layout)
	for _, beams in layout.beams do
		for _, b in beams do
			b.lit, b.hit = false, false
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

-- the heights a window's Low and High give at the plan point (x, y), seen from the lens at from
local function windowHeights(w: Window, from: Point, x: number, y: number): (number, number)
	local run = math.sqrt((x - from.x) ^ 2 + (y - from.y) ^ 2)
	return from.z + math.tan(w.low) * run, from.z + math.tan(w.high) * run
end

local function write(b: Beam, x: number, y: number, z: number, lit: boolean, hit: boolean)
	b.x, b.y, b.z, b.lit, b.hit = x, y, z, lit, hit
end

function LaserField.ahead(layout: Layout, i: number, x: number, y: number): boolean
	local p = layout.emitters[i].position
	return (x - p.x) * layout.facingX[i] + (y - p.y) * layout.facingY[i] >= 0
end

function LaserField.fanAim(layout: Layout, i: number, meet: Point): (number, number, number)
	local _, pitch, reach = LaserField.toward(layout.emitters[i].position, meet.x, meet.y, meet.z)
	return layout.facing[i], pitch, reach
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

function LaserField.reaches(layout: Layout, i: number, x: number, y: number, z: number): boolean
	local e = layout.emitters[i]
	if not LaserHeadroom.holds(layout.bounds, e.position, x, y, z, e.stage, false) then
		return false
	end
	local w = layout.windows[i]
	if w == nil then
		return true
	end
	-- the window's hold (target) leaves a point inside its pan and between its Low and High where it is
	local hx, hy = LaserField.held(w, e.position, x, y)
	if hx ~= x or hy ~= y then
		return false
	end
	local wLow, wHigh = windowHeights(w, e.position, x, y)
	return z >= wLow and z <= wHigh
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

function LaserField.wrap(a: number): number
	local w = a % TURN
	return if w > math.pi then w - TURN else w
end

function LaserField.held(window: Window, from: Point, x: number, y: number): (number, number)
	local dx, dy = x - from.x, y - from.y
	local offset = LaserField.wrap(math.atan2(dy, dx) - window.centre)
	local inside = math.clamp(offset, -window.pan, window.pan)
	if inside == offset then
		return x, y
	end
	local run, yaw = math.sqrt(dx * dx + dy * dy), window.centre + inside
	return from.x + run * math.cos(yaw), from.y + run * math.sin(yaw)
end

-- the heights emitter i's beam to the plan point (x, y) may end at: LaserHeadroom's range met with the heights its
-- window's Low and High give there (wLow, wHigh, also returned); ok false when none
local function heights(
	layout: Layout,
	i: number,
	x: number,
	y: number,
	roof: boolean
): (number, number, boolean, number, number)
	local e = layout.emitters[i]
	local low, high, ok = LaserHeadroom.range(layout.bounds, e.position, x, y, e.stage, roof)
	local w = layout.windows[i]
	local wLow, wHigh = -math.huge, math.huge
	if w ~= nil then
		wLow, wHigh = windowHeights(w, e.position, x, y)
		low, high = math.max(low, wLow), math.min(high, wHigh)
	end
	return low, high, ok and low <= high, wLow, wHigh
end

-- the slide of a held beam along its window's edge at the frame's hold step (brief 55 item 31): the hold step's shift
-- (layout.shift, LaserField.holdShift) times the fan's beam gap, radians; sign -1 turns it the mirror's way
local function slideAngle(layout: Layout, sign: number): number
	local t = layout.tuning
	return sign * layout.shift * math.rad(t.Fan.Spread) / math.max(t.FanBeams - 1, 1)
end

-- a non-roof target no height holds (brief 55 item 31, the rule's "non-roof beams end at or under the rig"): moved
-- along its plan line to the run where its window's edge meets the ring rig's lowest underside, pulled in where the
-- Low rises over it before the target, pushed out where the High stays under it past the target, with that edge's
-- height taken as the underside itself, so the beam ends on the ring steel (item 8); as given (no move) otherwise
local function toRig(layout: Layout, i: number, x: number, y: number): (number, number, number, number, boolean)
	local e, w, rigLow = layout.emitters[i], layout.windows[i], layout.bounds.rigLow
	local p = e.position
	local run = math.sqrt((x - p.x) ^ 2 + (y - p.y) ^ 2)
	if w ~= nil and rigLow ~= nil and p.z < rigLow and run > 0 then
		local tanLow, tanHigh = math.tan(w.low), math.tan(w.high)
		local edge = if tanLow > 0 and p.z + tanLow * run > rigLow then tanLow else nil
		if edge == nil and tanHigh > 0 and p.z + tanHigh * run < rigLow then
			edge = tanHigh
		end
		if edge ~= nil then
			local share = (rigLow - p.z) / edge / run
			local px, py = p.x + (x - p.x) * share, p.y + (y - p.y) * share
			local low, high, ok = LaserHeadroom.range(layout.bounds, p, px, py, e.stage, false)
			local wLow = if edge == tanLow then rigLow else p.z + tanLow * run * share
			local wHigh = if edge == tanHigh then rigLow else p.z + tanHigh * run * share
			low, high = math.max(low, wLow), math.min(high, wHigh)
			return px, py, low, high, ok and low <= high
		end
	end
	local low, high, ok = heights(layout, i, x, y, false)
	return x, y, low, high, ok
end

-- emitter i's target held to its window's nearest edge (brief 55 items 30 and 31): its plan point into the pan
-- (held); a target held by the window (past the pan, Low or High, or no height holding it) turned along the Low or
-- High edge by the slide, and one held past the pan raised along that edge (rise: the height may slide), so a held
-- beam steps at each hold; a non-roof target no height holds moved to the rig (toRig); returns the plan point, its
-- height (z, slid) and the heights it may take
local function target(
	layout: Layout,
	i: number,
	x: number,
	y: number,
	z: number,
	roof: boolean,
	sign: number,
	rise: boolean
): (number, number, number, number, number, boolean)
	local w = layout.windows[i]
	if w == nil then
		local low, high, ok = heights(layout, i, x, y, roof)
		return x, y, z, low, high, ok
	end
	local p = layout.emitters[i].position
	local hx, hy = LaserField.held(w, p, x, y)
	local panHeld = hx ~= x or hy ~= y
	local low, high, ok, wLow, wHigh = heights(layout, i, hx, hy, roof)
	-- a roof beam threads a gap window (LaserHeadroom.threads), which a slide could leave, so it doesn't slide
	local slide = if roof then 0 else slideAngle(layout, sign)
	if slide ~= 0 and (panHeld or not ok or z < wLow or z > wHigh) then
		local yaw = math.atan2(hy - p.y, hx - p.x) + slide
		local run = math.sqrt((hx - p.x) ^ 2 + (hy - p.y) ^ 2)
		local sx, sy = LaserField.held(w, p, p.x + run * math.cos(yaw), p.y + run * math.sin(yaw))
		local sLow, sHigh, sOk = heights(layout, i, sx, sy, roof)
		-- the slide never darkens a beam the edge alone holds lit
		if sOk or not ok then
			hx, hy, low, high, ok = sx, sy, sLow, sHigh, sOk
		end
	end
	local run = math.sqrt((hx - p.x) ^ 2 + (hy - p.y) ^ 2)
	if slide ~= 0 and rise and panHeld and run > 0 then
		z = p.z + run * math.tan(math.atan2(z - p.z, run) + slide)
	end
	if not ok and not roof then
		hx, hy, low, high, ok = toRig(layout, i, hx, hy)
	end
	return hx, hy, z, low, high, ok
end

function LaserField.put(
	layout: Layout,
	i: number,
	k: number,
	x: number,
	y: number,
	z: number,
	lit: boolean,
	hit: boolean,
	roof: boolean
)
	local e = layout.emitters[i]
	local b = layout.beams[i][k]
	if b == nil then
		return
	end
	local hx, hy, slid, low, high, ok = target(layout, i, x, y, z, roof, 1, true)
	if not ok then
		layout.warn(LaserField.Reason.Dark, e.id)
	end
	local fitted = if ok then math.clamp(slid, low, high) else z
	local front = LaserField.ahead(layout, i, x, y)
	write(b, hx, hy, fitted, lit and ok and front and layout.live[i], hit and ok and front)
end

function LaserField.mirrorPoint(layout: Layout, x: number, y: number, z: number): (number, number, number)
	local c = layout.anchors.floorCentre
	local dx, dy = x - c.x, y - c.y
	if not layout.across then
		return c.x - dx, c.y - dy, z
	end
	local along = dx * layout.axisX + dy * layout.axisY
	return c.x + 2 * along * layout.axisX - dx, c.y + 2 * along * layout.axisY - dy, z
end

function LaserField.mirrorBeam(layout: Layout, k: number, n: number): number
	return if layout.across then n + 1 - k else k
end

function LaserField.putPair(
	layout: Layout,
	i: number,
	k: number,
	x: number,
	y: number,
	z: number,
	lit: boolean,
	hit: boolean
)
	local j = layout.partner[i]
	if j == nil or not layout.member[j] then
		LaserField.put(layout, i, k, x, y, z, lit, hit, false)
		return
	end
	local e = layout.emitters[i]
	local mx, my = LaserField.mirrorPoint(layout, x, y, z)
	-- a reflection (Across) turns the partner's slide the other way, a half turn (Round) keeps it; the pair shares one
	-- height, so the partner raises it only when the primary's didn't
	local hx1, hy1, z1, low1, high1, ok1 = target(layout, i, x, y, z, false, 1, true)
	local hx2, hy2, z2, low2, high2, ok2 =
		target(layout, j, mx, my, z1, false, if layout.across then -1 else 1, z1 == z)
	local low, high = math.max(low1, low2), math.min(high1, high2)
	local ok = ok1 and ok2 and low <= high
	if not ok then
		layout.warn(LaserField.Reason.PairDark, e.id)
	end
	local fitted = if ok then math.clamp(z2, low, high) else z
	ok = ok and LaserField.ahead(layout, i, x, y) and LaserField.ahead(layout, j, mx, my)
	local mine, theirs = layout.beams[i][k], layout.beams[j][LaserField.mirrorBeam(layout, k, e.beams)]
	if mine ~= nil then
		write(mine, hx1, hy1, fitted, lit and ok, hit and ok)
	end
	if theirs ~= nil then
		write(theirs, hx2, hy2, fitted, lit and ok, hit and ok)
	end
end

function LaserField.dark(layout: Layout, i: number, k: number)
	local b = layout.beams[i][k]
	if b ~= nil then
		b.lit, b.hit = false, false
	end
	local j = layout.partner[i]
	if j ~= nil and layout.member[j] then
		local other = layout.beams[j][LaserField.mirrorBeam(layout, k, #layout.beams[i])]
		if other ~= nil then
			other.lit, other.hit = false, false
		end
	end
end

function LaserField.fanBeams(layout: Layout, i: number): (number, number)
	local n = layout.emitters[i].beams
	local count = math.min(n, layout.tuning.FanBeams)
	local first = (n - count) // 2 + 1
	if layout.oneBeam and count > 0 then
		return first + (count - 1) // 2, 1
	end
	return first, count
end

function LaserField.meetPoint(anchors: Anchors, tuning: Tuning, hop: number, height: number?): (number, number, number)
	local stage, centre = anchors.stage, anchors.floorCentre
	local z = if height ~= nil then height else stage.z
	local place = hop % (tuning.Meet.Spots + 2)
	if place == 0 then
		return stage.x, stage.y, z
	elseif place == 1 then
		return centre.x, centre.y, z
	end
	local a = TURN * (place - 2) / tuning.Meet.Spots
	local halo, share = anchors.halo, tuning.Meet.RadiusShare
	return halo.centre.x + share * halo.rx * math.cos(a), halo.centre.y + share * halo.ry * math.sin(a), z
end

function LaserField.turnBars(tuning: Tuning, phase: LaserNames.Phase, step: number?, steps: number?): number
	local bars = tuning.TurnBars
	if phase == PHASE.Drop then
		return bars.Drop
	elseif phase == PHASE.Calm or phase == PHASE.Intro or phase == PHASE.Rest then
		return bars.Soft
	elseif phase == PHASE.Main then
		return bars.Main
	elseif phase == PHASE.Build and step ~= nil and steps ~= nil and steps > 0 then
		local share = math.clamp(step / steps, 0, 1)
		return 1 / (1 / bars.Calm + share * (1 / bars.Drop - 1 / bars.Calm))
	end
	return bars.Calm
end

function LaserField.holdShift(tuning: Tuning, hold: number): number
	return tuning.HoldStep * (if hold % 2 == 0 then -1 else 1) / 2
end

function LaserField.place(frame: Frame, c: number): number
	return c + frame.shift
end

function LaserField.turn(frame: Frame): number
	return TURN * frame.bar / frame.turnBars
end

function LaserField.hit(frame: Frame, tuning: Tuning, downbeat: boolean): boolean
	local into = if downbeat then frame.beat else frame.beat % 1
	return into < tuning.HitBeats
end

function LaserField.chase(frame: Frame, count: number, back: boolean): number
	if count <= 1 then
		return 1
	end
	local step = math.floor(frame.bar / frame.chaseStep)
	if not back then
		return step % count + 1
	end
	local period = 2 * (count - 1)
	local at = step % period
	return (if at < count then at else period - at) + 1
end

function LaserField.spread(k: number, n: number): number
	return if n > 1 then 2 * (k - 1) / (n - 1) - 1 else k - 1
end

function LaserField.swing(frame: Frame, tuning: Tuning): number
	local floor = tuning.EnergyFloor
	return floor + (1 - floor) * math.clamp(frame.energy, 0, 1)
end

function LaserField.toward(from: Point, x: number, y: number, z: number): (number, number, number)
	local dx, dy, dz = x - from.x, y - from.y, z - from.z
	local level = math.sqrt(dx * dx + dy * dy)
	return math.atan2(dy, dx), math.atan2(dz, level), math.sqrt(level * level + dz * dz)
end

function LaserField.along(from: Point, yaw: number, pitch: number, distance: number): (number, number, number)
	local level = distance * math.cos(pitch)
	return from.x + level * math.cos(yaw), from.y + level * math.sin(yaw), from.z + distance * math.sin(pitch)
end

return table.freeze(LaserField)
