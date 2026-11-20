--!strict
-- Offline checks for the laser engine on the tracks a rule names (studio/club/client/Show/Laser/LaserEngine.luau and its
-- parts, brief 76 items 4 and 24), on the shared setup (studio/club/tests/show/fixtures/laserengine.luau). Each check
-- names the failure it catches:
--   - slow frames (brief 76 item 24): the stadium techno track's first drop driven at 12, 17, 30 and 60 frames a second:
--     every laser it lights shows both lit and dark frames, and none stays lit longer than a burst gap, two frames and a
--     downbeat hit (the hit runs into the burst after it; one frame is slack for a flash of about 3 frames);
--   - group_chase's lone lasers (item 24): in the first group_chase stretch of ECLIPSE's tracks that has one, a
--     laser alone in its group shows both lit and dark frames within every two chase steps;
--   - a drop's accent stays dark with its hero (item 4: "in sync with it"): in a stretch whose hero is the strobe
--     lattice with an accent, every frame where the lattice is dark by its own rule lights no beam and warns no dark
--     layer.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_engine_named.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per check, INFO lines with
-- the measurements, and the totals; it exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local BeatMap = require("../../client/Show/BeatMap")
local FlashGuard = require("../../client/Show/FlashGuard")
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserFire = require("../../client/Show/Laser/LaserFire")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserFrame = require("../../client/Show/Laser/LaserFrame")
local LaserSnapShapes = require("../../client/Show/Laser/LaserSnapShapes")
local RoomNames = require("../../client/Show/RoomNames")
local TrackData = require("../../client/Show/TrackData")
local LaserEngineSetup = require("./fixtures/laserengine")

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
local Kit, TUNING, BAR_BEATS, SNAP = S.Kit, S.TUNING, S.BAR_BEATS, S.SNAP
local VENUES, warned, compile, planOf = S.VENUES, S.warned, S.compile, S.planOf
local SHAPE = LaserNames.Shape

-- slow frames (brief 76 item 24): a client drawing fewer frames a second than the drop has bursts still sees every laser
-- go off between its bursts: at each frame rate, each laser that lights in the stadium techno track's first drop shows
-- both lit and dark frames, and no lit run outlasts one burst gap, two frames and a downbeat hit
do
	local FLASH = Kit.ClubLife.Show.Flash
	local FPS = { 12, 17, 30, 60 }
	local venue = VENUES[1]
	local key = "StadiumPeakTimeTechno"
	local engine = compile(venue, key)
	local map = BeatMap.fromAnalysis(TrackData[key])
	assert(map.ok, "no beat map for " .. key)
	local timeOf = function(b: number): number
		return BeatMap.timeAt(map.value, b) or 0
	end
	local drop: LaserDraw.Step? = nil
	for _, step in engine.steps do
		if drop == nil and step.phase == LaserNames.Phase.Drop and step.dropStart and step.fire ~= nil then
			drop = step
		end
	end
	local plan = planOf(engine, timeOf)
	check(drop ~= nil and plan.ok, `{venue.name}: {key} has a fired drop to drive at slow frame rates`)
	if drop ~= nil and plan.ok then
		local gate = FlashGuard.gate(plan.value, RoomNames.RoomFamily.Lasers, FLASH.Tolerance)
		local fire = drop.fire
		assert(fire ~= nil, "a fired drop has its record")
		local start, stop = timeOf(drop.startBeat), timeOf(drop.endBeat)
		-- the longest gap between bursts in the stretch, in seconds
		local longestBeat = 0
		for b = drop.startBeat, drop.endBeat - 1 do
			longestBeat = math.max(longestBeat, timeOf(b + 1) - timeOf(b))
		end
		local longestEvery = 0
		for k = drop.startBar, drop.endBar do
			local every = LaserFire.grid(TUNING.Fire, fire, k - drop.shapeBar)
			longestEvery = math.max(longestEvery, every)
		end
		local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
		for _, fps in FPS do
			local frame = 1 / fps
			local ever: { [number]: boolean } = {}
			local seenOn: { [number]: boolean } = {}
			local seenOff: { [number]: boolean } = {}
			local run: { [number]: number } = {}
			local longest, longestAt = 0, ""
			for n = 0, math.floor((stop - start) * fps) - 1 do
				local beat = BeatMap.beatAt(map.value, start + n * frame)
				if beat == nil then
					continue
				end
				ctx.beat = beat
				local out = LaserEngine.evaluate(engine, ctx, gate)
				for i, beams in out.beams do
					local lit = false
					for _, b in beams do
						lit = lit or b.lit
					end
					ever[i] = ever[i] or lit
					if lit then
						seenOn[i] = true
						run[i] = (run[i] or 0) + frame
						if run[i] > longest then
							longest = run[i]
							longestAt =
								`laser {i} at beat {string.format("%.2f", beat)}, hero {tostring(out.hero)}, accent {tostring(
									out.accent
								)}`
						end
					else
						seenOff[i] = true
						run[i] = 0
					end
				end
			end
			local steady = 0
			for i in ever do
				steady += if seenOn[i] == true and seenOff[i] == true then 0 else 1
			end
			check(
				steady == 0,
				`{venue.name}: at {fps} frames a second every laser lit in {key}'s first drop also shows an off frame ({steady} stay lit)`
			)
			-- a lit run is at most one burst gap and a frame, and a downbeat's white hit (HitBeats), shown on top, may run
			-- into the burst that follows it; plus one frame's slack (item 24: a flash is "about 3 frames on", so a run
			-- may land a frame long at the frame rate)
			local bound = longestEvery * longestBeat + 2 * frame + engine.hitBeats * longestBeat
			print(`INFO {fps} frames a second: the longest lit run is {longest} s ({longestAt}), bound {bound}`)
			check(
				longest <= bound + 1e-9,
				`{venue.name}: at {fps} frames a second no laser stays lit longer than a burst gap, two frames and a downbeat hit ({longest} s, bound {bound})`
			)
		end
	end
end

-- group_chase's lone lasers (brief 76 item 24): on the first stretch of ECLIPSE's tracks (in list order) whose
-- hero is group_chase with a leading laser alone in its group among the hero's drawing members, that laser and its
-- mirrored partner show both lit and dark frames within every two chase steps (it steps on and off on alternate steps
-- instead of staying lit), outside a build's last bar and dark beat
do
	local venue = VENUES[2]
	local SAMPLES_PER_STEP = 4
	local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
	local lone, windows, stuck = 0, 0, 0
	local found = "no track"
	local lists = Kit.ShowVenues.eclipse.Lists
	local keys: { string } = {}
	for _, list in { Kit.Sound.Playlists[lists.Club], Kit.Sound.Party[lists.Hard] } do
		for _, key in list do
			if TrackData[key] ~= nil then
				table.insert(keys, key)
			end
		end
	end
	for _, key in keys do
		if windows > 0 then
			break
		end
		found = key
		local engine = compile(venue, key)
		local layout = engine.rig.layout
		for _, step in engine.steps do
			local hero = step.hero
			if hero == nil or hero.shape ~= SHAPE.GroupChase or windows > 0 then
				continue
			end
			-- the drawing members, and the leaders among them (a mirrored shape draws each pair from one laser, the primary,
			-- or the only one drawing): a leader alone in its group leads one beam, and its partner mirrors it
			local inLayer: { [number]: boolean } = {}
			for _, i in hero.members do
				inLayer[i] = true
			end
			local function leads(i: number): boolean
				local j = layout.partner[i]
				return j == nil or not inLayer[j] or layout.primary[i]
			end
			local counts: { [number]: number } = {}
			for _, i in hero.members do
				if leads(i) then
					local g = layout.groupOf[i]
					counts[g] = (counts[g] or 0) + 1
				end
			end
			local alone: { number } = {}
			for _, i in hero.members do
				if leads(i) and counts[layout.groupOf[i]] == 1 then
					table.insert(alone, i)
					local j = layout.partner[i]
					if j ~= nil and inLayer[j] then
						table.insert(alone, j)
					end
				end
			end
			lone += #alone
			local base = engine.bars[step.shapeBar].startBeat
			local stepBeats = engine.chaseStep * BAR_BEATS
			local span = 2 * stepBeats
			local isBuild = step.phase == LaserNames.Phase.Build
			local lastBar = if isBuild then engine.bars[step.endBar].startBeat else step.endBeat
			local lo, hi = step.startBeat, math.min(lastBar, step.endBeat)
			local seen: { [string]: { on: boolean, off: boolean, n: number } } = {}
			local beat = lo
			while beat < hi do
				ctx.beat = beat
				local fbBefore = warned[LaserFrame.Reason.Fallback] or 0
				local out = LaserEngine.evaluate(engine, ctx, nil)
				local fbDelta = (warned[LaserFrame.Reason.Fallback] or 0) - fbBefore
				local window = math.floor((beat - base) / span)
				-- a frame where the layer lights nothing draws a fallback instead (the header), and isn't counted
				if fbDelta == 0 and base + window * span >= lo and base + (window + 1) * span <= hi then
					for _, i in alone do
						local lit = false
						for _, b in out.beams[i] do
							lit = lit or b.lit
						end
						local id = `{i}:{window}`
						local mark = seen[id]
						if mark == nil then
							mark = { on = false, off = false, n = 0 }
							seen[id] = mark
						end
						mark.on, mark.off, mark.n = mark.on or lit, mark.off or not lit, mark.n + 1
					end
				end
				beat += stepBeats / SAMPLES_PER_STEP
			end
			-- only windows sampled whole, with the layer lighting in each frame, count (the build's edges cut some)
			for id, mark in seen do
				if mark.n < 2 * SAMPLES_PER_STEP then
					continue
				end
				windows += 1
				if not (mark.on and mark.off) then
					stuck += 1
					print(`INFO lone-group stuck: window {id} in {step.phase} bars {step.startBar} to {step.endBar}`)
				end
			end
		end
	end
	check(
		lone > 0 and windows > 0,
		`{venue.name}: a group_chase stretch ({found}) has lone-group lasers to check ({lone}, {windows} windows)`
	)
	check(stuck == 0, `{venue.name}: a lone-group laser steps on and off within every two chase steps ({stuck} stuck)`)
end

-- a drop's accent stays dark with its hero (brief 76 item 4: "in sync with it"): in a stretch whose hero is the strobe
-- lattice with an accent, every frame where the lattice is dark by its own rule lights no beam and warns no dark layer
do
	local venue = VENUES[1]
	local key = "StadiumEtherealHardstyle"
	local engine = compile(venue, key)
	local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
	local darkFrames, lit, warnedDark = 0, 0, 0
	for _, step in engine.steps do
		local hero = step.hero
		if
			hero == nil
			or hero.shape ~= SHAPE.StrobeLattice
			or step.accent == nil
			or step.phase ~= LaserNames.Phase.Drop
		then
			continue
		end
		local beat = step.startBeat
		while beat < step.endBeat do
			ctx.beat = beat
			local before = warned[LaserFrame.Reason.Dark] or 0
			local out = LaserEngine.evaluate(engine, ctx, nil)
			if LaserSnapShapes.darkByDesign(hero.shape, SNAP, engine.frame) then
				darkFrames += 1
				lit += out.lit
				warnedDark += (warned[LaserFrame.Reason.Dark] or 0) - before
			end
			beat += 1 / 4
		end
	end
	check(
		darkFrames > 0 and lit == 0 and warnedDark == 0,
		`{venue.name}: a drop's accent stays dark with its lattice hero between flashes on {key} ({darkFrames} frames, {lit} beams lit, {warnedDark} warned)`
	)
end

for reason, n in warned do
	print(`INFO warned {n}x: {reason}`)
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
