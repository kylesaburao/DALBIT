--!strict
-- LaserSnapShapes: the coordinated shapes that snap, sheet and burst across the whole venue on the beat (brief
-- 76 items 3, 6, 14 and 15). Every one lights one beam per laser (OneBeam: its fan's middle, LaserField.fanBeams under
-- layout.oneBeam, set for the call), so a venue's record budgets it at one beam a laser (LaserPlanRig) and the beam cap
-- holds with every member lit. A beam's timing is the frame's: the beat in its bar (frame.beat) and the bar into the
-- shape (frame.bar's whole part). Tuning is Kit.LaserEngine.Shapes.Room.Snap (Tuning below), read off the layout.
--   beat_snaps     -- no sweeping: every laser snaps to a new still shape on each beat, the sequence's next frame: a fan
--                  -- (joined_fan), a cross (cross_x), a star, a sheet, round again (Poses). Each pose is its own
--                  -- shape's still (LaserGroupShapes, LaserVenueShapes at bar 0, no hold step), so nothing moves
--                  -- within a beat; the star's drawers take turns by the pose's round (main and drops)
--   strobe_lattice -- crossing sheets of beams over the crowd that flash together: the grid ceiling's two crossed sheets
--                  -- (LaserVenueShapes' grid_ceiling, no hold step), every beam on for Lattice.OnBeats at the start of
--                  -- every Lattice.EveryBeats and dark between, each flash a hit (white where the stretch has white
--                  -- hits; only a drop's peak moments). A flash lasts at least the frame's flashOn and the gap is at
--                  -- least its flashGap (brief 76 item 24: LaserField.flashFloors), so beams hold at any tempo
--   shockwave      -- on each bar's downbeat a ring of beams bursts outward from the room's centre: each laser's beam
--                  -- on the halo's ellipse scaled from Shockwave.From to Shockwave.To of its radii over OpenBeats, at
--                  -- the azimuth half a turn round from the laser (so each ring point opens away from its laser), at
--                  -- the clearance plane; dark for the rest of the bar; a hit on the downbeat (drops)
--   pinwheel       -- every laser's beam meets the stage point's wheel: a rim Pinwheel.Radius round it at its height,
--                  -- the live lasers' spokes evenly round it in azimuth order, the wheel turning a Pinwheel.Steps-th
--                  -- of a turn on each beat and still between; a laser whose beam the clearance would lift off its
--                  -- spoke, or its window hold off it (LaserField.reaches), stays dark (main and drops)
--   wipe           -- a sheet of beams along the stage's axis, Wipe.Along either way, crossing the floor at the
--                  -- clearance plane from Wipe.Across one side of its centre to the other over each bar and back
--                  -- over the next; the live lasers' beams lie evenly along it in the order their lenses stand along
--                  -- the axis (main and drops)
-- A beam whose target no height holds (LaserField.fits: the clearance and the laser's window leave none) stays dark by
-- the shape's own rule, with no warning, in the shockwave, pinwheel and wipe.
-- A laser's place in a shape is its place among the live lasers, so a thinned layer draws the same shape with fewer
-- beams. No shape mirrors (a wipe moving across the axis has no mirror image in itself; the rest are drawn by their
-- own rule for every laser) and no shape reads frame.sync.
--
-- API:
--   LaserSnapShapes.Shapes: { Shape }          the shapes this module draws (LaserDraw dispatches each here by shape)
--   LaserSnapShapes.Ready: { [Shape]: true }   the shapes it draws in full: a venue's record holds their members
--                                              (LaserDraw.isReady) and the aim windows' derivation counts their beams
--   LaserSnapShapes.OneBeam: { [Shape]: true } the shapes it lights at one beam per laser: every one
--   LaserSnapShapes.Poses: { Pose }            beat_snaps' stills in order, each a level and a shape
--   LaserSnapShapes.darkByDesign(shape, tuning, frame) -> boolean
--     whether a shape is dark at the frame by its own rule (brief 76 item 14): the shockwave past OpenBeats into its
--     bar, the strobe lattice between its flashes; false for every other shape. LaserFrame draws no fallback for such a
--     frame and warns nothing
--   LaserSnapShapes.evaluate(shape, layout, frame, members) -> boolean
--     writes every member's beams for the frame (members: emitter indices, nil every live one); false, writing nothing,
--     for a shape it doesn't draw
-- Types: Tuning (Kit.LaserEngine.Shapes.Room.Snap), Pose.
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none (a pose's still is the caller's frame,
-- its fields set for the call and restored). ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserSnapShapes.
-- Mirror of studio/club/client/Show/Laser/LaserSnapShapes.luau. Test: studio/club/tests/show/laser_snap_shapes.luau.
local LaserField = require("./LaserField")
local LaserGroupShapes = require("./LaserGroupShapes")
local LaserNames = require("./LaserNames")
local LaserVenueShapes = require("./LaserVenueShapes")

type Shape = LaserNames.Shape
type Layout = LaserField.Layout
type Frame = LaserField.Frame

-- Kit.LaserEngine.Shapes.Room.Snap
export type Tuning = {
	Lattice: { EveryBeats: number, OnBeats: number },
	Shockwave: { OpenBeats: number, From: number, To: number },
	Pinwheel: { Radius: number, Steps: number },
	Wipe: { Across: number, Along: number },
}
-- one of beat_snaps' stills: a shape at its level
export type Pose = { level: LaserNames.Level, shape: Shape }

local SHAPE = LaserNames.Shape
local LEVEL = LaserNames.Level
local TURN = 2 * math.pi

local function pose(level: LaserNames.Level, shape: Shape): Pose
	return table.freeze({ level = level, shape = shape })
end
-- item 3's words in order: "a fan, a cross, a star, a sheet"
local POSES: { Pose } = {
	pose(LEVEL.Group, SHAPE.JoinedFan),
	pose(LEVEL.Group, SHAPE.CrossX),
	pose(LEVEL.Venue, SHAPE.Star),
	pose(LEVEL.Group, SHAPE.Sheet),
}

local function tuningOf(layout: Layout): Tuning
	return layout.tuning.Room.Snap
end

-- the beats into the shape at the frame: whole bars and the beat in the bar
local function beatsInto(frame: Frame): number
	return math.floor(frame.bar) * frame.barBeats + frame.beat
end

-- draws a still shape: the frame at bar 0 with no hold step, its hold set to hold (the star's drawers' turn), then the
-- frame and the layout's shift as they were
local function still(
	level: LaserNames.Level,
	shape: Shape,
	layout: Layout,
	frame: Frame,
	members: { number }?,
	hold: number
)
	local bar, shift, held, layoutShift = frame.bar, frame.shift, frame.hold, layout.shift
	frame.bar, frame.shift, frame.hold, layout.shift = 0, 0, hold, 0
	if level == LEVEL.Venue then
		LaserVenueShapes.evaluate(shape, layout, frame, members)
	else
		LaserGroupShapes.evaluate(shape, layout, frame, members)
	end
	frame.bar, frame.shift, frame.hold, layout.shift = bar, shift, held, layoutShift
end

-- one beam's target by a shape's own rule for emitter i -> target, lit and hit. A laser's place in a shape is its place
-- among the venue's live lasers, not among the members drawing, so a thinned layer draws the same shape with fewer
-- beams
type Field = (layout: Layout, frame: Frame, i: number) -> (number, number, number, boolean, boolean)

-- the plan point s of the halo's radii from its centre at azimuth a
local function onHalo(layout: Layout, a: number, s: number): (number, number)
	local halo = layout.anchors.halo
	return halo.centre.x + s * halo.rx * math.cos(a), halo.centre.y + s * halo.ry * math.sin(a)
end

-- how far emitter k's lens stands along the stage's axis
local function alongAxis(layout: Layout, k: number): number
	local p = layout.emitters[k].position
	return p.x * layout.axisX + p.y * layout.axisY
end

-- emitter i's place along the stage's axis among the live lasers, 1.. (ties by index)
local function rankAlongAxis(layout: Layout, i: number): number
	local mine, rank = alongAxis(layout, i), 1
	for _, k in layout.order do
		if k ~= i then
			local theirs = alongAxis(layout, k)
			if theirs < mine or (theirs == mine and k < i) then
				rank += 1
			end
		end
	end
	return rank
end

-- whether a shape is dark at the frame by its own rule (the API's darkByDesign)
local function darkByDesign(shape: string, tuning: Tuning, frame: Frame): boolean
	if shape == SHAPE.Shockwave then
		return frame.beat > tuning.Shockwave.OpenBeats
	elseif shape == SHAPE.StrobeLattice then
		local on, gap = LaserField.flashFloors(frame)
		return beatsInto(frame) % math.max(tuning.Lattice.EveryBeats, gap) >= math.max(tuning.Lattice.OnBeats, on)
	end
	return false
end

local FIELDS: { [Shape]: Field } = {
	[SHAPE.Shockwave] = function(layout, frame, i)
		local tuning = tuningOf(layout)
		local wave = tuning.Shockwave
		local open = math.clamp(frame.beat / wave.OpenBeats, 0, 1)
		local x, y = onHalo(layout, layout.azimuth[i] + math.pi, wave.From + open * (wave.To - wave.From))
		local lit = not darkByDesign(SHAPE.Shockwave, tuning, frame)
		return x, y, layout.bounds.low, lit, LaserField.hit(frame, layout.tuning, true)
	end,
	[SHAPE.Pinwheel] = function(layout, frame, i)
		local wheel = tuningOf(layout).Pinwheel
		local step = math.floor(beatsInto(frame))
		local spoke = (table.find(layout.order, i) or 1) - 1
		local a = TURN * (spoke / #layout.order + step / wheel.Steps)
		local s = layout.anchors.stage
		local x, y = s.x + wheel.Radius * math.cos(a), s.y + wheel.Radius * math.sin(a)
		return x, y, s.z, LaserField.reaches(layout, i, x, y, s.z), false
	end,
	[SHAPE.Wipe] = function(layout, frame, i)
		local wipe = tuningOf(layout).Wipe
		local halo = layout.anchors.halo
		local r = math.min(halo.rx, halo.ry)
		local way = if math.floor(frame.bar) % 2 == 0 then 1 else -1
		local d = way * wipe.Across * r * (2 * frame.beat / frame.barBeats - 1)
		local v = LaserField.spread(rankAlongAxis(layout, i), #layout.order) * wipe.Along * r
		local ax, ay = layout.axisX, layout.axisY
		local x = halo.centre.x - ay * d + ax * v
		local y = halo.centre.y + ax * d + ay * v
		return x, y, layout.bounds.low, true, false
	end,
}

-- the shapes drawn by a field, over the members: each one's one beam by the field, the rest dark
local function drawField(field: Field, layout: Layout, frame: Frame, members: { number }?)
	for _, i in LaserField.select(layout, members) do
		if not layout.member[i] then
			continue
		end
		local first, n = LaserField.fanBeams(layout, i)
		for k, b in layout.beams[i] do
			if k >= first and k < first + n then
				local x, y, z, lit, hit = field(layout, frame, i)
				-- a target no height holds leaves the beam dark by the shape's own rule, with no warning
				if LaserField.fits(layout, i, x, y, z, false) then
					LaserField.put(layout, i, k, x, y, z, lit, hit, false)
				else
					b.lit, b.hit = false, false
				end
			else
				b.lit, b.hit = false, false
			end
		end
	end
end

-- the strobe lattice: the grid ceiling's still, every beam in the flash or dark, each lit beam a hit
local function lattice(layout: Layout, frame: Frame, members: { number }?)
	local on = not darkByDesign(SHAPE.StrobeLattice, tuningOf(layout), frame)
	local shift, layoutShift = frame.shift, layout.shift
	frame.shift, layout.shift = 0, 0
	LaserVenueShapes.evaluate(SHAPE.GridCeiling, layout, frame, members)
	frame.shift, layout.shift = shift, layoutShift
	for _, i in LaserField.select(layout, members) do
		if layout.member[i] then
			for _, b in layout.beams[i] do
				b.lit = b.lit and on
				b.hit = b.lit
			end
		end
	end
end

-- beat_snaps: the pose of the beat, its round the star's turn
local function beatSnaps(layout: Layout, frame: Frame, members: { number }?)
	local step = math.floor(beatsInto(frame))
	local p = POSES[step % #POSES + 1]
	still(p.level, p.shape, layout, frame, members, step // #POSES)
end

local SHAPES: { Shape } = { SHAPE.BeatSnaps, SHAPE.StrobeLattice, SHAPE.Shockwave, SHAPE.Pinwheel, SHAPE.Wipe }
table.sort(SHAPES)
-- every shape draws in full, at one beam per laser
local READY: { [Shape]: true } = {
	[SHAPE.BeatSnaps] = true,
	[SHAPE.StrobeLattice] = true,
	[SHAPE.Shockwave] = true,
	[SHAPE.Pinwheel] = true,
	[SHAPE.Wipe] = true,
}
local ONE_BEAM: { [Shape]: true } = table.clone(READY)

local LaserSnapShapes = {}

LaserSnapShapes.Shapes = table.freeze(SHAPES)
LaserSnapShapes.Ready = table.freeze(READY)
-- the shapes it lights at one beam per laser (LaserDraw.oneBeam): a venue's record budgets them at one
LaserSnapShapes.OneBeam = table.freeze(ONE_BEAM)
LaserSnapShapes.Poses = table.freeze(POSES)
LaserSnapShapes.darkByDesign = darkByDesign

function LaserSnapShapes.evaluate(shape: Shape, layout: Layout, frame: Frame, members: { number }?): boolean
	local field = FIELDS[shape]
	if field == nil and shape ~= SHAPE.BeatSnaps and shape ~= SHAPE.StrobeLattice then
		return false
	end
	local oneBeam = layout.oneBeam
	layout.oneBeam = true
	if field ~= nil then
		drawField(field, layout, frame, members)
	elseif shape == SHAPE.BeatSnaps then
		beatSnaps(layout, frame, members)
	else
		lattice(layout, frame, members)
	end
	layout.oneBeam = oneBeam
	return true
end

return table.freeze(LaserSnapShapes)
