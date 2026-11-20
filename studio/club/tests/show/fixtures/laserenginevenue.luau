--!strict
-- The laser engine suites' per-venue checks (studio/club/tests/show/laser_engine.luau for the stadium and
-- laser_engine_eclipse.luau for ECLIPSE; brief 51 items 1, 22, 46, 51, 59, 69 and 92; brief 55 items 2, 3, 9, 18 and
-- 19): on one venue of the shared setup (fixtures/laserengine.luau), its beam limits, and on its sampled tracks, each
-- compiled and measured from its first downbeat to its end, a sample a fast chase step apart (Kit.LaserEngine.Score.
-- ChaseStep.Fast of a bar), and compiled and measured again for the determinism check, then its drop faults. Not a suite.
--   require("./fixtures/laserenginevenue")(setup, venue, check)
--     setup: fixtures/laserengine.luau's Setup; venue: one of its VENUES; check(ok, what): the suite's reporter
--   - beam limits: every shape's members are the layout's (the core for a roof shape), the halo's less the lasers it is
--     left out of, with the most beams one lights its members' fan (1 for a one-beam shape);
--   - clearance and the rig: every lit beam's target keeps LaserHeadroom's rule from its lens (over the crowd's
--     clearance, under the ring rig, a roof beam through a gap);
--   - the still limit: no lit beam still longer than Score.HoldBeats; a layer dark by design at any probe since the last
--     sample (the strobe lattice between flashes, LaserSnapShapes.darkByDesign, probed every DARK_PROBE_BEATS) starts its
--     runs again;
--   - high energy: every frame of a build, a drop or a high bar lights a beam, but a build's dark beat, a fired stretch's
--     frames between its bursts (LaserFire.isOn), the one off frame the engine keeps between two bursts (partedBursts) and
--     a stretch whose hero is dark by design, its accent dark with it;
--   - calm sections: every frame of a calm section, intro or rest lights a beam, at most Engine.CalmBeams, at most one
--     per laser, and every such stretch turns once in Shapes.TurnBars.Soft bars;
--   - the groove: every frame of a main section lights a fan or group shape, either at most Engine.GrooveBeams beams all
--     from one neighbour group, or, for a fan move while Engine.MainAllLasers holds, one beam per laser on lasers of every
--     group (the cap holding the count);
--   - builds: a fan or group shape, within the cap; drops alone may light a venue-wide shape on every laser, to the cap;
--   - drops: a drop's hero lights beams, its accent keeps within Engine.AccentShare of the cap, and a roof hero lights one
--     beam per laser within the cap, as a forced roof shape does;
--   - bar lines: the hero and accent shapes change only on bar lines (the burst's star to sunburst on its second beat
--     aside); Out.epoch changes only where the shapes may, and wherever they do; BeamOut.layer names the layer that lit
--     each beam;
--   - no random draw: two compiles of one track give the same frames.
local BeatMap = require("../../../client/Show/BeatMap")
local LaserDraw = require("../../../client/Show/Laser/LaserDraw")
local LaserEngine = require("../../../client/Show/Laser/LaserEngine")
local LaserFire = require("../../../client/Show/Laser/LaserFire")
local LaserField = require("../../../client/Show/Laser/LaserField")
local LaserHeadroom = require("../../../client/Show/Laser/LaserHeadroom")
local LaserNames = require("../../../client/Show/Laser/LaserNames")
local LaserSnapShapes = require("../../../client/Show/Laser/LaserSnapShapes")

local LaserEngineSetup = require("./laserengine")
local SampleTracks = require("./sampletracks")

type Engine = LaserEngine.Engine
type Rig = LaserEngine.Rig
type Venue = LaserEngineSetup.Venue

return function(S: LaserEngineSetup.Setup, venue: Venue, check: (ok: boolean, what: string) -> ())
	local ENGINE, TUNING, STEP_BEATS, SNAP = S.ENGINE, S.TUNING, S.STEP_BEATS, S.SNAP
	local compile, named = S.compile, S.named
	local ROOF, ONE_BEAM, isBarStart, stepAt = S.ROOF, S.ONE_BEAM, S.isBarStart, S.stepAt
	-- the still check's probe step for a layer dark by design between samples, in beats: half the strobe lattice's least
	-- dark span, the share of its least gap (Lattice.EveryBeats) a flash leaves off (1 - Engine.Fire.OnShare: brief 76
	-- item 24's hold lengthens a flash to at most OnShare of its gap), so no dark span falls between two probes
	local DARK_PROBE_BEATS: number = SNAP.Lattice.EveryBeats * (1 - TUNING.Fire.OnShare) / 2
	local LAYERS = LaserEngine.Layers
	local LEVEL = LaserNames.Level
	local SHAPE = LaserNames.Shape

	-- beam limits (items 1, 51 and 92): every shape's members are the layout's (the core for a roof shape), the halo's
	-- less the lasers it is left out of, the most beams one lights its members' fan (1 for a one-beam shape). The left-out
	-- rule, from the anchors here: a laser is left out of the halo when the halo's point opposite it (its fan's middle)
	-- stands behind it (LaserField.ahead); the failure it catches is a halo candidate that can never light it, which the
	-- calm rule's thinning can pick so the halo stretch stays dark, or a laser left out that can light it
	local function haloAhead(layout: LaserField.Layout, i: number): boolean
		local halo, a = layout.anchors.halo, layout.azimuth[i] + math.pi
		return LaserField.ahead(layout, i, halo.centre.x + halo.rx * math.cos(a), halo.centre.y + halo.ry * math.sin(a))
	end
	do
		local layout, ok, shapes = venue.rig.layout, true, 0
		local leftOut: { string } = {}
		for _, i in layout.order do
			if not haloAhead(layout, i) then
				table.insert(leftOut, layout.emitters[i].id)
			end
		end
		print(`INFO {venue.name}: left out of the halo, its point opposite behind them: {table.concat(leftOut, " ")}`)
		for _, found in venue.rig.members do
			shapes += 1
			local atVenue = found.level == LEVEL.Venue
			local want: { number } = if atVenue and ROOF[found.shape] then layout.core else layout.order
			if atVenue and found.shape == SHAPE.Halo then
				local kept: { number } = {}
				for _, i in want do
					if haloAhead(layout, i) then
						table.insert(kept, i)
					end
				end
				want = kept
			end
			local most = 0
			for _, i in want do
				local _, n = LaserField.fanBeams(layout, i)
				most = math.max(most, n)
			end
			-- a room shape lights one beam per laser too (brief 76 item 12: LaserDraw.oneBeam)
			if (atVenue and ONE_BEAM[found.shape]) or LaserDraw.oneBeam(found.shape) then
				most = math.min(most, 1)
			end
			ok = ok and table.concat(found.members, " ") == table.concat(want, " ") and found.perEmitter == most
		end
		check(
			ok and shapes > 0,
			`{venue.name}: every shape's members are the layout's, less the halo's left-out lasers, with its beams per laser`
		)
	end

	-- whether a beat is past the beam cap by rule: in a peak drop's burst bar, or a drop downbeat's whole-rig hit (brief 76
	-- item 17: the stretch's hit layer, for its first HitBeats of a bar)
	local function inBurst(engine: Engine, step: LaserDraw.Step?, beat: number): boolean
		if step == nil then
			return false
		end
		if step.star ~= nil and beat < engine.bars[step.startBar].endBeat then
			return true
		end
		local bar = engine.bars[BeatMap.bisectRight(engine.barStarts, beat)]
		return step.hit ~= nil and bar ~= nil and beat - bar.startBeat < engine.hitBeats
	end

	-- whether the frame just evaluated falls between a fired stretch's bursts (brief 76 item 2), its frame engine.frame
	local function betweenBursts(engine: Engine, step: LaserDraw.Step): boolean
		return step.fire ~= nil and not LaserFire.isOn(TUNING.Fire, step.fire, engine.frame)
	end

	-- whether the frame just evaluated is the off frame the engine's shown-burst rule keeps between two bursts (brief 76
	-- item 24: beams fire and cut off, so an off frame parts two bursts at any frame rate; LaserFrame's burstOn): the
	-- previous frame showed a burst (shownBefore, Engine.lastBurst before the evaluate) and this fired frame shows none.
	-- The rule clears after one off frame, so it allows exactly one between two bursts
	local function partedBursts(engine: Engine, step: LaserDraw.Step?, shownBefore: number?): boolean
		return step ~= nil and step.fire ~= nil and shownBefore ~= nil and engine.lastBurst == nil
	end

	-- whether a shape is dark by its own rule (brief 76 items 3 and 14: the shockwave past its opening, the strobe lattice
	-- between flashes; LaserSnapShapes.darkByDesign) at the frame just drawn, or back beats before it in its bar
	local function darkByDesign(shape: string?, frame: LaserField.Frame, back: number): boolean
		if shape == nil or frame.beat < back then
			return false
		end
		local before = table.clone(frame)
		before.beat -= back
		return LaserSnapShapes.darkByDesign(shape, SNAP, before)
	end

	-- whether a shape went dark by its own rule at some point in the window beats before the frame just drawn, probed every
	-- DARK_PROBE_BEATS (brief 76 item 24: a held lattice flash can outlast half a sample step, so one probe at the
	-- midpoint misses the dark between two flashes)
	local function darkWithin(shape: string?, frame: LaserField.Frame, window: number): boolean
		local back = DARK_PROBE_BEATS
		while back < window do
			if darkByDesign(shape, frame, back) then
				return true
			end
			back += DARK_PROBE_BEATS
		end
		return false
	end

	-- one track's measures over its samples
	type Measure = {
		samples: number,
		maxBeams: number,
		overCap: number,
		stillOver: number,
		offBar: number,
		epochOffBar: number,
		epochMissed: number,
		epochs: number,
		badLayer: number,
		breaks: number,
		darkHigh: number,
		darkCalm: number,
		overCalm: number,
		groove: number,
		digest: { string },
	}
	-- a still run per beam: its direction, the beat it began and the hold it began under
	type Still = { dx: number, dy: number, dz: number, beat: number, hold: number }

	-- whether a lit beam keeps the clearance rule from its lens (a roof beam: one rising through a gap)
	local function keeps(rig: Rig, i: number, b: LaserEngine.BeamOut): boolean
		local layout = rig.layout
		local e = layout.emitters[i]
		local p = e.position
		local roof = b.z > p.z and LaserHeadroom.threads(layout.bounds, p, b.x, b.y, b.z)
		return LaserHeadroom.holds(layout.bounds, p, b.x, b.y, b.z, e.stage, roof)
	end

	-- the frame's beams into the measure: the layers, the clearance, the holds and the frame's digest
	local function beamsInto(
		m: Measure,
		engine: Engine,
		out: LaserEngine.Out,
		beat: number,
		hold: number,
		runs: { [string]: Still }
	)
		local rig = engine.rig
		-- a layer whose shape went dark by design since the last sample (the lattice between its flashes, finer than the
		-- samples) starts its beams' still runs again
		local heroOff = darkWithin(out.hero, engine.frame, STEP_BEATS)
		local accentOff = darkWithin(out.accent, engine.frame, STEP_BEATS)
		for i, beams in out.beams do
			for k, b in beams do
				local id = `{i}:{k}`
				local run = runs[id]
				local layered = b.layer == LAYERS.Hero or (b.layer == LAYERS.Accent and out.accent ~= nil)
				if b.lit ~= layered then
					m.badLayer += 1
				end
				if not b.lit then
					runs[id] = nil
				else
					m.breaks += if keeps(rig, i, b) then 0 else 1
					-- still means exactly the same direction (item 22): no tolerance
					local off = if b.layer == LAYERS.Accent then accentOff else heroOff
					if run == nil or off or run.dx ~= b.dx or run.dy ~= b.dy or run.dz ~= b.dz then
						runs[id] = { dx = b.dx, dy = b.dy, dz = b.dz, beat = beat, hold = hold }
					elseif beat - run.beat > math.max(hold, run.hold) then
						m.stillOver += 1
						runs[id] = { dx = b.dx, dy = b.dy, dz = b.dz, beat = beat, hold = hold }
					end
					table.insert(m.digest, string.format("%d:%d:%.6f:%.6f:%.6f:%s", i, k, b.dx, b.dy, b.dz, b.colour))
				end
			end
		end
	end

	-- the phases of calm sections, intros and rests (brief 55 items 3 and 9)
	local CALM_SET = { LaserNames.Phase.Calm, LaserNames.Phase.Intro, LaserNames.Phase.Rest }
	local HIGH_SET = { LaserNames.Phase.Build, LaserNames.Phase.Drop }

	-- whether some laser lights more than one beam in the frame
	local function doubledIn(out: LaserEngine.Out): boolean
		for _, beams in out.beams do
			local lit = 0
			for _, b in beams do
				lit += if b.lit then 1 else 0
			end
			if lit > 1 then
				return true
			end
		end
		return false
	end

	-- the frame's lit beams into the measure: dark high-energy frames outside a dark beat, dark or crowded calm frames;
	-- parted whether the engine's shown-burst rule kept the frame off between two bursts (partedBursts)
	local function lightsInto(
		m: Measure,
		engine: Engine,
		step: LaserDraw.Step?,
		out: LaserEngine.Out,
		beat: number,
		parted: boolean
	)
		if step == nil then
			return
		end
		local bar = engine.bars[BeatMap.bisectRight(engine.barStarts, beat)]
		local darkBeat = step.darkBeat
		local inDarkBeat = darkBeat ~= nil and beat >= darkBeat and beat < darkBeat + 1
		local high = table.find(HIGH_SET, step.phase) ~= nil or (step.phase == LaserNames.Phase.Main and bar.high)
		-- brief 76 items 3 and 14: a stretch whose every layer is dark by design (the shockwave past its opening) is dark;
		-- an accent goes dark with a hero dark by design, in sync (brief 76 item 4; LaserFrame's drawStep)
		local designed = darkByDesign(out.hero, engine.frame, 0)
		if
			high
			and not inDarkBeat
			and out.lit == 0
			and not betweenBursts(engine, step)
			and not designed
			and not parted
		then
			m.darkHigh += 1
		end
		if table.find(CALM_SET, step.phase) ~= nil then
			m.darkCalm += if out.lit == 0 then 1 else 0
			m.overCalm += if out.lit > TUNING.CalmBeams or doubledIn(out) then 1 else 0
		end
		if step.phase == LaserNames.Phase.Main then
			local layout = engine.rig.layout
			local group: number? = nil
			local spread = false
			for i, beams in out.beams do
				for _, b in beams do
					if b.lit then
						spread = spread or (group ~= nil and group ~= layout.groupOf[i])
						group = layout.groupOf[i]
					end
				end
			end
			local hero = step.hero
			local venueLevel = hero ~= nil and hero.level == LEVEL.Venue
			local oneGroup = not spread and out.lit <= TUNING.GrooveBeams
			local everyLaser = TUNING.MainAllLasers and hero ~= nil and hero.level == LEVEL.Fan and not doubledIn(out)
			m.groove += if venueLevel or not (oneGroup or everyLaser) then 1 else 0
		end
	end

	-- brief 76 item 16: a main section's fan move takes every laser that can draw it, one beam each, up to the cap; the
	-- main fan steps that don't, and how many main fan steps there are
	local function mainFaults(rig: LaserDraw.Rig, engine: Engine): (number, number)
		local faults, count = 0, 0
		for _, step in engine.steps do
			local hero = step.hero
			if step.phase == LaserNames.Phase.Main and hero ~= nil and hero.level == LEVEL.Fan then
				count += 1
				local found = rig.members[LaserDraw.key(hero.level, hero.shape)]
				local want = math.min(#found.members, rig.cap)
				faults += if hero.oneBeam and #hero.members == want then 0 else 1
			end
		end
		return faults, count
	end

	-- a build's steps whose shape is at the venue level
	local function buildFaults(engine: Engine): number
		local faults = 0
		for _, step in engine.steps do
			local hero = step.hero
			if step.phase == LaserNames.Phase.Build and hero ~= nil and hero.level == LEVEL.Venue then
				faults += 1
			end
		end
		return faults
	end

	local function measure(engine: Engine): Measure
		local m: Measure = {
			samples = 0,
			maxBeams = 0,
			overCap = 0,
			stillOver = 0,
			offBar = 0,
			epochOffBar = 0,
			epochMissed = 0,
			epochs = 0,
			badLayer = 0,
			breaks = 0,
			darkHigh = 0,
			darkCalm = 0,
			overCalm = 0,
			groove = 0,
			digest = {},
		}
		local runs: { [string]: Still } = {}
		local lastShapes: string? = nil
		local lastEpoch: number? = nil
		local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
		local beat = engine.barStarts[1]
		while beat < engine.endBeat do
			ctx.beat = beat
			local shownBefore = engine.lastBurst
			local out = LaserEngine.evaluate(engine, ctx, nil)
			local step = stepAt(engine, beat)
			local parted = partedBursts(engine, step, shownBefore)
			m.samples += 1
			m.maxBeams = math.max(m.maxBeams, out.lit)
			if out.lit > venue.rig.cap and not inBurst(engine, step, beat) then
				m.overCap += 1
			end
			lightsInto(m, engine, step, out, beat, parted)
			local hold = engine.holdBeats
			beamsInto(m, engine, out, beat, hold, runs)
			local burstTurn = step ~= nil and step.star ~= nil and beat == engine.bars[step.startBar].startBeat + 1
			local onBar = isBarStart(engine, beat)
			local shapes = `{out.hero or ""}|{out.accent or ""}`
			local changed = out.hero ~= nil and lastShapes ~= nil and shapes ~= lastShapes
			if changed and not onBar and not burstTurn then
				m.offBar += 1
			end
			local mayChange = onBar or burstTurn
			if lastEpoch ~= nil and out.epoch ~= lastEpoch then
				m.epochs += 1
				m.epochOffBar += if mayChange then 0 else 1
			elseif changed and mayChange then
				-- the shapes changed (on a bar line or at the burst's turn) with the epoch held
				m.epochMissed += 1
			end
			if out.hero ~= nil then
				lastShapes = shapes
			end
			lastEpoch = out.epoch
			beat += STEP_BEATS
		end
		return m
	end

	-- each sampled track's engine as the measure loop compiled it, for the checks that read only its plan
	local MEASURED: { [string]: Engine } = {}
	do
		local bad = {
			cap = {},
			still = {},
			bar = {},
			epoch = {},
			layer = {},
			clear = {},
			same = {},
			high = {},
			calm = {},
			sweep = {},
			groove = {},
			build = {},
			main = {},
		}
		local maxBeams, mainFans = 0, 0
		for _, key in venue.keys do
			local engine = compile(venue, key)
			MEASURED[venue.name .. key] = engine
			local m = measure(engine)
			maxBeams = math.max(maxBeams, m.maxBeams)
			if m.overCap > 0 then
				table.insert(bad.cap, `{key} ({m.overCap})`)
			end
			if m.stillOver > 0 then
				table.insert(bad.still, `{key} ({m.stillOver})`)
			end
			if m.offBar > 0 then
				table.insert(bad.bar, `{key} ({m.offBar})`)
			end
			if m.epochOffBar > 0 or m.epochMissed > 0 or m.epochs == 0 then
				table.insert(
					bad.epoch,
					`{key} ({m.epochOffBar} where the shapes may not change, {m.epochMissed} missed, {m.epochs} changes)`
				)
			end
			if m.badLayer > 0 then
				table.insert(bad.layer, `{key} ({m.badLayer})`)
			end
			if m.breaks > 0 then
				table.insert(bad.clear, `{key} ({m.breaks})`)
			end
			if m.darkHigh > 0 then
				table.insert(bad.high, `{key} ({m.darkHigh})`)
			end
			if m.darkCalm > 0 or m.overCalm > 0 then
				table.insert(bad.calm, `{key} ({m.darkCalm} dark, {m.overCalm} over)`)
			end
			if m.groove > 0 then
				table.insert(bad.groove, `{key} ({m.groove})`)
			end
			local mains, fans = mainFaults(venue.rig, engine)
			mainFans += fans
			if mains > 0 then
				table.insert(bad.main, `{key} ({mains} of {fans})`)
			end
			local builds = buildFaults(engine)
			if builds > 0 then
				table.insert(bad.build, `{key} ({builds})`)
			end
			local calmSteps, slow = 0, 0
			for _, step in engine.steps do
				if table.find(CALM_SET, step.phase) ~= nil then
					calmSteps += 1
					slow += if step.turnBars == ENGINE.Shapes.TurnBars.Soft then 1 else 0
				end
			end
			if slow ~= calmSteps then
				table.insert(bad.sweep, `{key} ({calmSteps - slow} of {calmSteps})`)
			end
			local again = measure(compile(venue, key))
			if table.concat(again.digest, ";") ~= table.concat(m.digest, ";") or #m.digest == 0 then
				table.insert(bad.same, key)
			end
			print(
				`INFO {venue.name} {key}: {engine.genre}, {m.samples} frames, {#m.digest} lit beam samples, {m.epochs} epoch changes`
			)
		end
		print(`INFO {venue.name}: most beams lit at once {maxBeams}, cap {venue.rig.cap}`)
		check(
			#venue.keys == SampleTracks.PER_VENUE,
			`{venue.name}: the sampled tracks are checked ({table.concat(venue.keys, ", ")})`
		)
		check(#bad.cap == 0, `{venue.name}: beams lit at once stay within the cap outside a burst{named(bad.cap)}`)
		check(#bad.clear == 0, `{venue.name}: every lit beam keeps the crowd's clearance and the rig{named(bad.clear)}`)
		check(
			#bad.still == 0,
			`{venue.name}: no lit beam stays still past {ENGINE.Score.HoldBeats} beats: each hold ends by a step{named(
				bad.still
			)}`
		)
		check(#bad.high == 0, `{venue.name}: high energy is never dark but for a build's dark beat{named(bad.high)}`)
		check(
			#bad.calm == 0,
			`{venue.name}: calm sections are lit with at most {TUNING.CalmBeams} beams, one per laser{named(bad.calm)}`
		)
		check(
			#bad.groove == 0,
			`{venue.name}: a groove lights one group's fan or group shape, at most {TUNING.GrooveBeams} beams, or a fan move on every laser at one beam each{named(
				bad.groove
			)}`
		)
		check(#bad.build == 0, `{venue.name}: a build draws a fan or group shape{named(bad.build)}`)
		if TUNING.MainAllLasers then
			check(
				mainFans > 0 and #bad.main == 0,
				`{venue.name}: a main section's fan move takes every laser at one beam each, up to the cap ({mainFans} stretches){named(
					bad.main
				)}`
			)
		end
		check(
			#bad.sweep == 0,
			`{venue.name}: calm sections sweep once in {ENGINE.Shapes.TurnBars.Soft} bars{named(bad.sweep)}`
		)
		check(#bad.bar == 0, `{venue.name}: shapes change only on bar lines (the burst's turn aside){named(bad.bar)}`)
		check(
			#bad.epoch == 0,
			`{venue.name}: the epoch changes only where and wherever the shapes do{named(bad.epoch)}`
		)
		check(#bad.layer == 0, `{venue.name}: every lit beam names its layer and every dark one none{named(bad.layer)}`)
		check(
			#bad.same == 0,
			`{venue.name}: two compiles of a track give the same frames (no random draw){named(bad.same)}`
		)
	end

	-- a drop's layers (items 1 and 29, brief 55 item 25), on the venue's sampled tracks: the hero lights beams, the
	-- accent keeps within AccentShare of the cap, and a roof hero (a whole-core shape) lights one beam per laser within
	-- the cap; a drop step that breaks one is named
	local function dropFaults(rig: Rig, engine: Engine, key: string, out: { string }): number
		local roofHeroes = 0
		for _, step in engine.steps do
			local hero, accent = step.hero, step.accent
			if step.phase == LaserNames.Phase.Drop and hero ~= nil then
				local accentBeams = 0
				if accent ~= nil then
					accentBeams = #accent.members * rig.members[LaserDraw.key(accent.level, accent.shape)].perEmitter
				end
				local roof = hero.level == LEVEL.Venue and ROOF[hero.shape] == true
				roofHeroes += if roof then 1 else 0
				local roofOk = not roof or (hero.oneBeam and #hero.members <= rig.cap)
				if #hero.members == 0 or accentBeams > TUNING.AccentShare * rig.cap or not roofOk then
					table.insert(
						out,
						`{key} {hero.shape}+{if accent ~= nil then accent.shape else "-"} @{step.startBeat}`
					)
				end
			end
		end
		return roofHeroes
	end

	do
		local bad: { string } = {}
		local drops, roofHeroes = 0, 0
		for _, key in venue.keys do
			local engine = MEASURED[venue.name .. key]
			roofHeroes += dropFaults(venue.rig, engine, key, bad)
			-- a forced roof shape (brief 55 item 27) is one beam per laser of its core, within the cap
			for shape in ROOF do
				local forced = engine.forced[LaserDraw.key(LEVEL.Venue, shape)]
				if forced == nil or not forced.oneBeam or #forced.members == 0 or #forced.members > venue.rig.cap then
					table.insert(bad, `{key} forced {shape}`)
				end
			end
			for _, step in engine.steps do
				drops += if step.phase == LaserNames.Phase.Drop then 1 else 0
			end
		end
		print(`INFO {venue.name}: {drops} drop stretches, {roofHeroes} with a roof hero`)
		check(
			#bad == 0,
			`{venue.name}: a drop's hero lights beams, its accent within AccentShare of the cap, a roof hero or force one beam per laser{named(
				bad
			)}`
		)
	end
end
