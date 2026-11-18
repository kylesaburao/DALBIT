--!strict
-- Offline tests for the laser engine's snap, sheet and radial room shapes (studio/club/client/Show/Laser/
-- LaserSnapShapes.luau, brief 76 items 3, 12, 14 and 17) on the shape fixture's venues, the stadium's and ECLIPSE's,
-- today and built (studio/club/tests/show/fixtures/lasershapes.luau), with Kit.LaserEngine.Shapes. Each check names
-- the failure it catches: a non-finite target, a lit beam that breaks the clearance, a target behind its laser, a frame
-- drawing differently twice (the shape fixture's level suite); a laser lighting more than one beam of a shape budgeted
-- at one (OneBeam); beat snaps moving within a beat or not changing on the beat; a strobe lattice past the venue's beam
-- cap once fitted to it, or whose beams don't flash together as hits; a shockwave ring that doesn't open outward over
-- its OpenBeats, or stays lit after; a pinwheel that moves within a beat or doesn't step Steps-th of a turn on the
-- beat; a wipe that doesn't cross the floor one way over a bar and back over the next; darkByDesign wrong about where
-- the shockwave or the lattice is dark, or holding for another shape; a lattice flash under the flash floor the engine
-- gives at the club's slowest, a common and its fastest tempo, or flashes closer than the floor's gap, and a shockwave
-- opening or a hit shorter than that floor (brief 76 item 24). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_snap_shapes.luau kit studio/npc/tests/kit.luau studio/club/client/Show/Laser/LaserSnapShapes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc, moduleSrc = ...
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserFire = require("../../client/Show/Laser/LaserFire")
local LaserFit = require("../../client/Show/Laser/LaserFit")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserSnapShapes = require("../../client/Show/Laser/LaserSnapShapes")
local Shapes = require("./fixtures/lasershapes")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type Layout = LaserField.Layout
type Frame = LaserField.Frame

local SHAPE = LaserNames.Shape
local LEVEL = LaserNames.Level
local TURN = 2 * math.pi
-- studs and radians: two targets or angles agree when they differ by float rounding only
local EPS = 1e-6
-- the stadium cases' names start with this (the shape fixture's cases); the rest are ECLIPSE's
local STADIUM = "stadium"
-- samples a beat for darkByDesign's check: finer than the lattice's flash (SNAP.Lattice.OnBeats), each sample in the
-- middle of its slot so none falls on a flash's or the shockwave's edge
local DARK_SAMPLES = 32

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local TUNING = Kit.LaserEngine.Shapes
local SNAP: LaserSnapShapes.Tuning = TUNING.Room.Snap
local BAR_BEATS = Kit.LaserEngine.Sections.BarBeats

-- the module draws exactly the room shapes LaserNames files under the snap, sheet and radial shapes it was given, each
-- ready and budgeted at one beam
do
	local missing: { string } = {}
	for _, shape in LaserSnapShapes.Shapes do
		if not (LaserDraw.isReady(shape) and LaserDraw.oneBeam(shape)) then
			table.insert(missing, shape)
		end
	end
	check(#missing == 0, `every snap shape is ready and budgeted at one beam a laser ({table.concat(missing, " ")})`)
end

Shapes.levelSuite(Kit, Plan, {
	label = "snap shapes",
	evaluate = LaserSnapShapes.evaluate,
	shapes = LaserSnapShapes.Shapes,
	mirrored = {},
	roof = {},
	meets = {},
	source = moduleSrc,
}, check)

-- a frame beats into a shape (whole bars and the beat in the bar), at the first meeting point, a main section's turn
local function frameAt(layout: Layout, beats: number): Frame
	local x, y, z = LaserField.meetPoint(layout.anchors, TUNING, 0, layout.meetZ)
	return {
		bar = beats // BAR_BEATS + (beats % BAR_BEATS) / BAR_BEATS,
		length = Kit.LaserEngine.Score.ShapeBars.Default,
		beat = beats % BAR_BEATS,
		barBeats = BAR_BEATS,
		turnBars = TUNING.TurnBars.Main,
		chaseStep = Kit.LaserEngine.Score.ChaseStep.Fast,
		meet = { x = x, y = y, z = z },
		energy = 1,
		hold = 0,
		holdBeats = Kit.LaserEngine.Score.HoldBeats,
		shift = 0,
	}
end

type Snapshot = { { x: number, y: number, z: number, lit: boolean } }
-- each emitter's beams drawn by a shape at a frame, flattened in order
local function draw(shape: LaserNames.Shape, layout: Layout, beats: number, members: { number }?): Snapshot
	LaserField.clear(layout)
	LaserSnapShapes.evaluate(shape, layout, frameAt(layout, beats), members)
	local out: Snapshot = {}
	for _, beams in layout.beams do
		for _, b in beams do
			table.insert(out, { x = b.x, y = b.y, z = b.z, lit = b.lit })
		end
	end
	return out
end

-- whether two snapshots light the same beams at the same targets
local function same(a: Snapshot, b: Snapshot): boolean
	for k, x in a do
		local y = b[k]
		if x.lit ~= y.lit or (x.lit and math.abs(x.x - y.x) + math.abs(x.y - y.y) + math.abs(x.z - y.z) > EPS) then
			return false
		end
	end
	return true
end

local function litCount(s: Snapshot): number
	local n = 0
	for _, b in s do
		n += if b.lit then 1 else 0
	end
	return n
end

-- the most beams one laser lights in the layout's buffer
local function mostPerLaser(layout: Layout): number
	local most = 0
	for _, beams in layout.beams do
		local n = 0
		for _, b in beams do
			n += if b.lit then 1 else 0
		end
		most = math.max(most, n)
	end
	return most
end

-- the beats the behaviour checks sample: two bars' beats, each at its start and late in it
local SAMPLE_BEATS: { number } = {}
for beat = 0, 2 * BAR_BEATS - 1 do
	table.insert(SAMPLE_BEATS, beat)
end
-- a beat's early and late moments, inside it
local EARLY, LATE = 0.05, 0.95

for _, case in Shapes.cases(Kit, Plan, function() end) do
	local layout = case.build()
	local name = case.name

	-- one beam a laser: what the venue's record budgets (OneBeam)
	do
		local most = 0
		for _, shape in LaserSnapShapes.Shapes do
			for _, beat in SAMPLE_BEATS do
				draw(shape, layout, beat + EARLY, nil)
				most = math.max(most, mostPerLaser(layout))
			end
		end
		check(most <= 1, `{name}: no laser lights more than one beam of a snap shape (most {most})`)
	end

	-- beat snaps: still within each beat, a new still on each beat
	do
		local still, changes = true, true
		for _, beat in SAMPLE_BEATS do
			local early = draw(SHAPE.BeatSnaps, layout, beat + EARLY, nil)
			still = still and same(early, draw(SHAPE.BeatSnaps, layout, beat + LATE, nil))
			changes = changes and not same(early, draw(SHAPE.BeatSnaps, layout, beat + 1 + EARLY, nil))
			changes = changes and litCount(early) > 0
		end
		check(still, `{name}: beat snaps hold each still through its beat`)
		check(changes, `{name}: beat snaps snap to a new lit still on each beat`)
	end

	-- the strobe lattice: fitted to the venue's cap at its one beam a laser, it never lights more; its lit beams flash
	-- together, every one a hit, on for OnBeats of every EveryBeats and dark between
	do
		local venue = if string.sub(name, 1, #STADIUM) == STADIUM
			then Kit.ShowVenues.hanmadang.Id
			else Kit.ShowVenues.eclipse.Id
		local cap = Kit.LaserEngine.Engine.BeamCap[venue]
		local members = LaserFit.fit(layout, LEVEL.Room, SHAPE.StrobeLattice, layout.order, cap)
		local most, together, flashes = 0, true, true
		local step = SNAP.Lattice.EveryBeats
		for k = 0, math.floor(2 * BAR_BEATS / step) - 1 do
			local on = draw(SHAPE.StrobeLattice, layout, k * step + SNAP.Lattice.OnBeats / 2, members)
			for _, beams in layout.beams do
				for _, b in beams do
					together = together and (not b.lit or b.hit)
				end
			end
			most = math.max(most, litCount(on))
			flashes = flashes and litCount(on) > 0
			local off = draw(SHAPE.StrobeLattice, layout, k * step + (SNAP.Lattice.OnBeats + step) / 2, members)
			together = together and litCount(off) == 0
		end
		check(most <= cap, `{name}: the strobe lattice fitted to the beam cap lights at most {cap} beams (most {most})`)
		check(flashes, `{name}: the strobe lattice lights in every flash`)
		check(together, `{name}: the strobe lattice's beams flash together, each a hit, dark between flashes`)
	end

	-- the shockwave: each bar, its lit ring's mean radius about the halo's centre grows over OpenBeats; dark after
	do
		local centre = layout.anchors.halo.centre
		local function meanRadius(s: Snapshot): number
			local sum, n = 0, 0
			for _, b in s do
				if b.lit then
					sum += math.sqrt((b.x - centre.x) ^ 2 + (b.y - centre.y) ^ 2)
					n += 1
				end
			end
			return if n > 0 then sum / n else -1
		end
		local opens, darkAfter = true, true
		local open = SNAP.Shockwave.OpenBeats
		for bar = 0, 1 do
			local last = -math.huge
			for k = 0, 4 do
				local r = meanRadius(draw(SHAPE.Shockwave, layout, bar * BAR_BEATS + open * k / 4, nil))
				opens = opens and r > last
				last = r
			end
			if open < BAR_BEATS then
				local after = draw(SHAPE.Shockwave, layout, bar * BAR_BEATS + (open + BAR_BEATS) / 2, nil)
				darkAfter = darkAfter and litCount(after) == 0
			end
		end
		check(opens, `{name}: the shockwave's ring opens outward from the centre over its OpenBeats, every bar`)
		check(darkAfter, `{name}: the shockwave is dark after its ring has opened, until the next bar`)
	end

	-- darkByDesign: over two bars, true exactly where the shockwave or the strobe lattice draws no lit beam, never for
	-- another shape (LaserFrame draws no fallback where it holds, so a wrong answer hides a shape or blanks the room)
	do
		local agrees, othersLit = true, true
		for k = 0, 2 * BAR_BEATS * DARK_SAMPLES - 1 do
			local beats = (k + 1 / 2) / DARK_SAMPLES
			for _, shape in LaserSnapShapes.Shapes do
				local dark = LaserSnapShapes.darkByDesign(shape, SNAP, frameAt(layout, beats))
				if shape == SHAPE.Shockwave or shape == SHAPE.StrobeLattice then
					agrees = agrees and dark == (litCount(draw(shape, layout, beats, nil)) == 0)
				else
					othersLit = othersLit and not dark
				end
			end
		end
		check(agrees, `{name}: darkByDesign holds exactly where the shockwave or the strobe lattice lights nothing`)
		check(othersLit, `{name}: darkByDesign never holds for another snap shape`)
	end

	-- the pinwheel: still within a beat; each beat every lit spoke turns a Steps-th of a turn round the stage point
	do
		local stage = layout.anchors.stage
		local still, steps, lit = true, true, 0
		local want = TURN / SNAP.Pinwheel.Steps
		for _, beat in SAMPLE_BEATS do
			local a = draw(SHAPE.Pinwheel, layout, beat + EARLY, nil)
			still = still and same(a, draw(SHAPE.Pinwheel, layout, beat + LATE, nil))
			local b = draw(SHAPE.Pinwheel, layout, beat + 1 + EARLY, nil)
			for k, x in a do
				local y = b[k]
				if x.lit and y.lit then
					lit += 1
					local turned = math.atan2(y.y - stage.y, y.x - stage.x) - math.atan2(x.y - stage.y, x.x - stage.x)
					steps = steps and math.abs((turned - want + math.pi) % TURN - math.pi) <= EPS
				end
			end
		end
		check(still, `{name}: the pinwheel holds still through each beat`)
		check(steps and lit > 0, `{name}: the pinwheel's spokes turn a Steps-th of a turn on each beat ({lit} spokes)`)
	end

	-- the wipe: its lit beams' mean offset across the stage's axis runs from one side to the other over a bar, and back
	-- over the next
	do
		local c = layout.anchors.halo.centre
		local function offset(s: Snapshot): number
			local sum, n = 0, 0
			for _, b in s do
				if b.lit then
					sum += -(b.x - c.x) * layout.axisY + (b.y - c.y) * layout.axisX
					n += 1
				end
			end
			return if n > 0 then sum / n else 0
		end
		local function at(beats: number): number
			return offset(draw(SHAPE.Wipe, layout, beats, nil))
		end
		local over = at(EARLY) < at(BAR_BEATS / 2) and at(BAR_BEATS / 2) < at(BAR_BEATS - EARLY)
		local back = at(BAR_BEATS + EARLY) > at(3 * BAR_BEATS / 2) and at(3 * BAR_BEATS / 2) > at(2 * BAR_BEATS - EARLY)
		check(over, `{name}: the wipe crosses the floor one way over a bar`)
		check(back, `{name}: the wipe crosses back over the next bar`)
	end
end

-- the flash floor (brief 76 item 24): at each club tempo, the lattice's flashes last at least the floor's on-time and
-- start at least its gap apart, dark between; a shockwave's opening and a hit last at least the on-time
do
	local FIRE: LaserFire.Tuning = Kit.LaserEngine.Engine.Fire
	local BPMS = { Kit.ClubLife.B2B.TempoRange[1], 128, Kit.ClubLife.B2B.TempoRange[2] }
	local PER_BEAT = 1024
	local bare: Frame = {
		bar = 0,
		length = 1,
		beat = 0,
		barBeats = BAR_BEATS,
		turnBars = 1,
		chaseStep = Kit.LaserEngine.Score.ChaseStep.Fast,
		meet = { x = 0, y = 0, z = 0 },
		energy = 1,
		hold = 0,
		holdBeats = 1,
		shift = 0,
	}
	for _, bpm in BPMS do
		local on, gap = LaserFire.floors(FIRE, 60 / bpm)
		local snapped = LaserFire.halving(gap)
		bare.flashOn, bare.flashGap = on, snapped
		local shortest, closest = math.huge, math.huge
		local runStart: number? = nil
		local lastStart: number? = nil
		for n = 0, 2 * BAR_BEATS * PER_BEAT - 1 do
			local beat = n / PER_BEAT
			bare.bar, bare.beat = beat // BAR_BEATS, beat % BAR_BEATS
			local lit = not LaserSnapShapes.darkByDesign(SHAPE.StrobeLattice, SNAP, bare)
			if lit and runStart == nil then
				runStart = beat
				if lastStart ~= nil then
					closest = math.min(closest, beat - lastStart)
				end
				lastStart = beat
			elseif not lit and runStart ~= nil then
				shortest = math.min(shortest, beat - runStart)
				runStart = nil
			end
		end
		check(
			shortest >= on - 1 / PER_BEAT and closest >= snapped - 1 / PER_BEAT and shortest < closest,
			`at {bpm} bpm the strobe lattice's flashes hold ({shortest} beats, floor {on}) and keep their gap ({closest} beats, floor {snapped})`
		)
		check(
			SNAP.Shockwave.OpenBeats >= on and TUNING.HitBeats >= on,
			`at {bpm} bpm the shockwave's opening and a hit last at least the floor ({on} beats)`
		)
	end
end

print(`laser snap shapes: {passed} passed, {failed} failed`)
if failed > 0 then
	error(`laser snap shapes: {failed} failed`)
end
