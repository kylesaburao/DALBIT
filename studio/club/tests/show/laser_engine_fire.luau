--!strict
-- Offline checks for the laser engine's flash rules and firing (studio/club/client/Show/Laser/LaserEngine.luau and its
-- parts, brief 51 item 61; brief 55 items 6 and 7; brief 76 items 1, 2, 5, 7, 17, 21, 22 and 24), on each venue's
-- sampled first track and the shared setup (studio/club/tests/show/fixtures/laserengine.luau). Each check names the
-- failure it catches:
--   - the flash cap (item 61), on the stadium's first track: REDUCE MOTION's frames hold no flash, a gate that refuses
--     every onset leaves no flash, the onsets come in time order in the flash guard's form, a STAFF force's start and end
--     move the epoch, and a STAFF force at the room level with no shape (item 21) draws each stretch's room shape and
--     lights a beam;
--   - firing, from each venue's first bar through its first drop: the engine's flash floors are LaserFire.floors at the
--     track's fastest beat and every fired stretch's bursts hold at its own (HoldFrames, a drop's first bar
--     PeakHoldFrames) and keep the flash gap; REDUCE MOTION's frames are never chopped dark; every white drop's downbeat
--     is a white hit on every lit beam, on the whole rig's lasers that can aim (Step.hit, built whenever
--     Engine.DownbeatHitWholeRig and the stretch has a hero); no frame outside a drop flashes; through the flash
--     guard's plan of the track's onsets (FlashGuard, Kit.ClubLife.Show.Flash's MaxRate and Tolerance) and its gate,
--     frames a 1/SUB_BEATS beat apart show no laser lighting up again sooner than 1 / MaxRate after it last lit up,
--     less one frame's length (the sampling's own resolution), and a gate that refuses every onset leaves every fired
--     stretch's chopped lasers dark; with no room show (ctx.steady, brief 76 item 22) no fired stretch's laser is
--     chopped dark, flashes or flares.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_engine_fire.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per check, INFO lines with
-- the measurements, and the totals; it exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local BeatMap = require("../../client/Show/BeatMap")
local FlashGuard = require("../../client/Show/FlashGuard")
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserFire = require("../../client/Show/Laser/LaserFire")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local RoomNames = require("../../client/Show/RoomNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local LaserEngineSetup = require("./fixtures/laserengine")

type Engine = LaserEngine.Engine

type Venue = LaserEngineSetup.Venue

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

local S = LaserEngineSetup(kitSrc, stubsSrc)
local Kit, TUNING, STEP_BEATS = S.Kit, S.TUNING, S.STEP_BEATS
local VENUES, warned, compile, named, planOf = S.VENUES, S.warned, S.compile, S.named, S.planOf
local isBarStart, stepAt = S.isBarStart, S.stepAt
local LEVEL = LaserNames.Level

-- the flash cap (item 61) and a force's epoch, on the stadium's first track
do
	local venue = VENUES[1]
	local key = venue.keys[1]
	local engine = compile(venue, key)
	local flashes, refused = 0, 0
	local calm: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = true, force = nil }
	local plain: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
	local function never(_: number): boolean
		return false
	end
	local beat = engine.barStarts[1]
	while beat < engine.endBeat do
		calm.beat, plain.beat = beat, beat
		for _, beams in LaserEngine.evaluate(engine, calm, nil).beams do
			for _, b in beams do
				flashes += if b.flash then 1 else 0
			end
		end
		for _, beams in LaserEngine.evaluate(engine, plain, never).beams do
			for _, b in beams do
				refused += if b.flash then 1 else 0
			end
		end
		beat += STEP_BEATS
	end
	check(flashes == 0, `REDUCE MOTION: no beam flashes on {key} ({flashes})`)
	check(refused == 0, `a flash gate that refuses every onset leaves no beam flashing on {key} ({refused})`)
	local onsets: { ShowTypes.Onset } = {}
	local n = LaserEngine.onsets(engine, engine.barStarts[1], engine.endBeat, function(b: number): number
		return b
	end, 1, onsets)
	local ordered = true
	for k = 2, #onsets do
		ordered = ordered and onsets[k].time >= onsets[k - 1].time
	end
	check(n == #onsets and ordered, `the onsets come in time order in the flash guard's form ({n} on {key})`)

	-- a force from a downbeat to a later one: its shape throughout, a new epoch at its start, the plan's own at its end
	local forced = engine.forced[LaserDraw.key(LEVEL.Venue, LaserNames.Shape.Sweep)]
	local at, untilBeat = engine.barStarts[3], engine.barStarts[5]
	local force: LaserEngine.Force =
		{ level = LEVEL.Venue, shape = LaserNames.Shape.Sweep, atBeat = at, untilBeat = untilBeat }
	local probe: LaserEngine.Context = { beat = at - STEP_BEATS, songTime = 0, reduceMotion = false, force = force }
	local before = LaserEngine.evaluate(engine, probe, nil).epoch
	probe.beat = at
	local startOut = LaserEngine.evaluate(engine, probe, nil)
	local during, startEpoch = startOut.hero, startOut.epoch
	probe.beat = untilBeat - STEP_BEATS
	local lastEpoch = LaserEngine.evaluate(engine, probe, nil).epoch
	probe.beat = untilBeat
	local afterEpoch = LaserEngine.evaluate(engine, probe, nil).epoch
	probe.force = nil
	local planEpoch = LaserEngine.evaluate(engine, probe, nil).epoch
	check(forced ~= nil and during == forced.shape, "a force draws its shape from its downbeat")
	check(
		startEpoch ~= before and lastEpoch == startEpoch and afterEpoch ~= startEpoch and afterEpoch == planEpoch,
		"a force's start and end move the epoch, constant between, the plan's own after"
	)

	-- a STAFF force at the room level that names no shape (brief 76 item 21): from each stretch's first downbeat it draws
	-- the stretch's room-level shape (Step.atLevel) and lights a beam; catches a room force that draws nothing
	local roomBad: { string } = {}
	for _, step in engine.steps do
		if step.phase ~= LaserNames.Phase.Between and step.startBar < #engine.barStarts then
			local from = engine.barStarts[step.startBar]
			local room: LaserEngine.Force =
				{ level = LEVEL.Room, shape = nil, atBeat = from, untilBeat = engine.barStarts[step.startBar + 1] }
			local roomCtx: LaserEngine.Context = { beat = from, songTime = 0, reduceMotion = false, force = room }
			local out = LaserEngine.evaluate(engine, roomCtx, nil)
			local hero = out.hero
			if hero == nil or LaserNames.LevelOf[hero :: LaserNames.Shape] ~= LEVEL.Room or out.lit == 0 then
				table.insert(roomBad, `{step.phase} at bar {step.startBar} ({tostring(hero)}, {out.lit} lit)`)
			end
		end
	end
	check(#roomBad == 0, `a room-level force with no shape draws the stretch's room shape on {key}{named(roomBad)}`)
end

-- firing (brief 76 items 1, 2, 5, 7, 17 and 24), on each venue's first track (the header), from its first bar through its
-- first drop (the 5 s test budget: frames a 1/SUB_BEATS beat apart over the whole track are too many)
do
	local FLASH = Kit.ClubLife.Show.Flash
	-- frames per beat for the edge scan: finer than the shortest burst the firing rule makes at the tracks' tempos
	local SUB_BEATS = 64
	local function lasersLit(out: LaserEngine.Out): number
		local n = 0
		for _, beams in out.beams do
			for _, b in beams do
				if b.lit then
					n += 1
					break
				end
			end
		end
		return n
	end
	-- the lasers of a layer's members that can light at all (an aim span), so a whole-rig hit counts the rig's
	local function lasersOf(engine: Engine, members: { number }): number
		local n = 0
		for _, i in members do
			n += if engine.rig.spans[i] ~= nil then 1 else 0
		end
		return n
	end
	for _, venue in VENUES do
		local key = venue.keys[1]
		local engine = compile(venue, key)
		local map = BeatMap.fromAnalysis(TrackData[key])
		assert(map.ok, "no beat map for " .. key)
		local timeOf = function(b: number): number
			return BeatMap.timeAt(map.value, b) or 0
		end
		-- brief 76 item 24: the engine's flash floors are the track's own, and every fired stretch's bursts hold at its
		-- own fastest beat (a drop's first bar at PeakHoldFrames, every other at HoldFrames)
		do
			local function fastestBeat(from: number, to: number): number
				local fastest = math.huge
				local b = from
				while b < to do
					local t0, t1 = timeOf(b), timeOf(b + 1)
					if t1 > t0 then
						fastest = math.min(fastest, t1 - t0)
					end
					b += 1
				end
				return fastest
			end
			local FIRE = TUNING.Fire
			local trackBeat = fastestBeat(engine.barStarts[1], engine.endBeat)
			local floorOn, floorGap = LaserFire.floors(FIRE, trackBeat)
			check(
				engine.flashOn == floorOn
					and engine.flashGap == LaserFire.halving(floorGap)
					and floorOn * trackBeat >= FIRE.HoldFrames / FIRE.FramesPerSecond - 1e-9,
				`{venue.name}: the engine's flash floors are the hold at the track's fastest beat on {key}`
			)
			local short = 0
			for _, step in engine.steps do
				local fire = step.fire
				if fire ~= nil then
					local beat = fastestBeat(step.startBeat, step.endBeat)
					for k = step.startBar, step.endBar do
						local every, on = LaserFire.grid(FIRE, fire, k - step.shapeBar)
						local peak = step.dropStart and k == step.startBar
						local frames = if peak then FIRE.PeakHoldFrames else FIRE.HoldFrames
						local need = frames / FIRE.FramesPerSecond
						short += if on * beat >= need - 1e-9 and every * beat >= 1 / FLASH.MaxRate - 1e-9 then 0 else 1
					end
				end
			end
			check(
				short == 0,
				`{venue.name}: every fired stretch's bursts hold and keep the flash gap on {key} ({short})`
			)
		end
		local plan = planOf(engine, timeOf)
		check(plan.ok, `{venue.name}: the flash guard takes the track's laser onsets on {key}`)
		if plan.ok then
			local gate = FlashGuard.gate(plan.value, RoomNames.RoomFamily.Lasers, FLASH.Tolerance)
			local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
			local calm: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = true, force = nil }
			local lastOn: { [number]: number } = {}
			local wasLit: { [number]: boolean } = {}
			-- no room show (brief 76 item 22): a steady frame through a gate that refuses every onset, as StadiumLasers
			-- evaluates with no room
			local steady: LaserEngine.Context =
				{ beat = 0, songTime = 0, reduceMotion = false, force = nil, steady = true }
			local function refuse(_: number): boolean
				return false
			end
			local tooSoon, reducedDark, whiteMissed, offDrop, hitThin = 0, 0, 0, 0, 0
			local steadyDark, steadyFlash = 0, 0
			local slack = 0
			local stopBeat = engine.endBeat
			for _, step in engine.steps do
				if step.phase == LaserNames.Phase.Drop then
					stopBeat = step.endBeat
					break
				end
			end
			local beat = engine.barStarts[1]
			while beat < stopBeat do
				ctx.beat, calm.beat = beat, beat
				local t = timeOf(beat)
				slack = math.max(slack, timeOf(beat + 1 / SUB_BEATS) - t)
				local out = LaserEngine.evaluate(engine, ctx, gate)
				local step = stepAt(engine, beat)
				for i, beams in out.beams do
					local lit = false
					for _, b in beams do
						lit = lit or b.lit
						if b.flash and (step == nil or step.phase ~= LaserNames.Phase.Drop) then
							offDrop += 1
						end
					end
					if lit and not wasLit[i] then
						local before = lastOn[i]
						if before ~= nil and t - before < 1 / FLASH.MaxRate - slack then
							tooSoon += 1
						end
						lastOn[i] = t
					end
					wasLit[i] = lit
				end
				if
					step ~= nil
					and step.phase == LaserNames.Phase.Drop
					and step.whiteHits
					and isBarStart(engine, beat)
				then
					local plain: LaserEngine.Context = { beat = beat, songTime = 0, reduceMotion = false, force = nil }
					local hit = LaserEngine.evaluate(engine, plain, nil)
					local allWhite = hit.lit > 0
					for _, beams in hit.beams do
						for _, b in beams do
							allWhite = allWhite and (not b.lit or (b.flash and b.colour == LaserNames.Colour.White))
						end
					end
					whiteMissed += if allWhite then 0 else 1
					local whole = step.hit
					local missing = TUNING.DownbeatHitWholeRig and step.hero ~= nil and whole == nil
					local thin = whole ~= nil and lasersLit(hit) < lasersOf(engine, whole.members)
					hitThin += if missing or thin then 1 else 0
				end
				if step ~= nil and step.fire ~= nil then
					local reduced = LaserEngine.evaluate(engine, calm, nil)
					reducedDark += if reduced.lit == 0 then 1 else 0
					steady.beat = beat
					local held = LaserEngine.evaluate(engine, steady, refuse)
					local layout = engine.rig.layout
					for _, i in layout.order do
						local drawn, shown = false, false
						for k, beam in layout.beams[i] do
							drawn = drawn or (beam.lit and (LaserDraw.aim(engine.rig, i, beam)))
							local b = held.beams[i][k]
							shown = shown or b.lit
							steadyFlash += if b.lit and (b.flash or (b.flare or 0) > 0) then 1 else 0
						end
						steadyDark += if drawn and not shown then 1 else 0
					end
				end
				beat += 1 / SUB_BEATS
			end
			check(
				tooSoon == 0,
				`{venue.name}: no laser lights up again within 1 / MaxRate s through the gate on {key} ({tooSoon})`
			)
			check(
				whiteMissed == 0,
				`{venue.name}: every white drop downbeat is a white hit on every lit beam on {key} ({whiteMissed})`
			)
			check(hitThin == 0, `{venue.name}: a drop downbeat's hit lights the whole rig on {key} ({hitThin})`)
			check(offDrop == 0, `{venue.name}: no beam flashes outside a drop on {key} ({offDrop})`)
			check(
				reducedDark == 0,
				`{venue.name}: REDUCE MOTION is never chopped dark in a fired stretch on {key} ({reducedDark})`
			)
			check(
				steadyDark == 0 and steadyFlash == 0,
				`{venue.name}: with no room show no laser is chopped dark, flashes or flares in a fired stretch on {key} ({steadyDark}, {steadyFlash})`
			)
		end
	end
end

-- a coordination look's draw (brief 85 item 4): LaserFrame hands the figure ctx.coord's value and the look's beams through
-- the frame's coord for that draw alone; catches a figure that reads no value or no beams, and a frame that keeps the
-- coord after the draw
do
	local venue = VENUES[2]
	local engine = compile(venue, venue.keys[1])
	local count = #engine.rig.layout.emitters
	local look = LaserNames.Shape.EclipseIris
	local drawn: LaserDraw.CoordLook = { shape = look, beams = nil }
	local coord: LaserEngine.Coord = {
		looks = { drawn },
		lookCount = 1,
		lookOf = {},
		level = {},
		colour = {},
		fire = {},
		fireTime = {},
		value = {},
	}
	for i = 1, count do
		coord.lookOf[i], coord.level[i], coord.colour[i] = 1, 1, LaserNames.Colour.Hero
		coord.fire[i], coord.fireTime[i], coord.value[i] = false, 0, 1
	end
	local ctx: LaserEngine.Context =
		{ beat = engine.barStarts[1], songTime = 0, reduceMotion = false, force = nil, coord = coord }
	-- the lit beams' summed aim and count under the coord as set
	local function lit(): (number, number)
		local out = LaserEngine.evaluate(engine, ctx, nil)
		local aim, n = 0, 0
		for _, beams in out.beams do
			for _, b in beams do
				if b.lit then
					aim += b.dx + b.dy + b.dz
					n += 1
				end
			end
		end
		return aim, n
	end
	local openAim, openCount = lit()
	for i = 1, count do
		coord.value[i] = 0
	end
	local closedAim, closedCount = lit()
	check(
		openCount > 0 and openCount == closedCount,
		`a coordination look lights its beams ({openCount}, {closedCount})`
	)
	check(openAim ~= closedAim, "a coordination look's figure reads coord's value (the iris differs at 0 and 1)")
	check(engine.frame.coord == nil, "the frame's coord is cleared after a look's draw")
	drawn.beams = { 2 }
	local _, secondCount = lit()
	check(
		secondCount == 0 and closedCount > 0,
		`a look's beams limit the figure's beams (the iris has one beam a laser: {secondCount} of {closedCount})`
	)
end

for reason, n in warned do
	print(`INFO warned {n}x: {reason}`)
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
