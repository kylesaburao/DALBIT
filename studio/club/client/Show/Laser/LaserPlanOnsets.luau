--!strict
-- LaserPlanOnsets: the engine's firing records and flash onsets, their contract LaserPlan's header (Flash onsets and
-- onsets) and brief 76 items 1, 2, 5, 7, 17 and 24. findOnsets runs last at compile: first the engine's flash floors
-- (Engine.flashOn and flashGap: LaserFire.floors at the track's fastest beat), each stretch's firing record
-- (Step.fire, LaserFire.record at the stretch's fastest beat) and a white drop's whole-rig hit layer (Step.hit: the venue
-- sweep on every one of its members, one beam per laser, in the hero's colour, when
-- Kit.LaserEngine.Engine.DownbeatHitWholeRig; the sweep is the shape whose own rule lights every laser), then
-- the onsets, each one flash on each laser it names (FlashGuard limits each laser on its own):
--   - every burst start of a fired stretch (LaserFrame's chop) on each laser a chopped layer lights there, an on-edge or
--     not (a drop downbeat's shared hit starts with its bar's first burst);
--   - every laser newly showing a lit beam since the scan's last sample, on a grid of half a hit plus each burst's start
--     and end, in a stretch any of whose layers fires its own beams (LaserFrame.isChopped false);
--   - in a stretch with white hits, every beat where a drawn beam's hit starts or moves to another beam
--     (LaserFrame.hitAt on the grid of half a hit).
-- Onsets at one beat (the id's rounding, ONSET_BEAT) are one onset over all their lasers, at its first-found beat (a
-- burst's own, which LaserFrame's gate looks up exactly). onsets appends a window of them in the flash guard's form.
-- LaserPlan re-exports onsets, so callers name it LaserPlan.onsets. Allocation: findOnsets the records, hit layers and
-- onsets; onsets the rows it appends. State: none. Pure: no Roblox API, no Kit. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserPlanOnsets. Mirror of studio/club/client/Show/Laser/LaserPlanOnsets.luau.
-- Test: studio/club/tests/show/laser_engine.luau.
local BeatMap = require("../BeatMap")
local LaserDraw = require("./LaserDraw")
local LaserFire = require("./LaserFire")
local LaserFrame = require("./LaserFrame")
local LaserNames = require("./LaserNames")
local LaserPlanLayers = require("./LaserPlanLayers")
local ShowTypes = require("../ShowTypes")

type Engine = LaserDraw.Engine
type Layer = LaserDraw.Layer
type Step = LaserDraw.Step

local SHAPE = LaserNames.Shape
local PHASE = LaserNames.Phase
local LEVEL = LaserNames.Level
local LAYERS = LaserDraw.Layers
local ONSET_ID = "%s:%.4f"
-- an onset's beat as its id writes it: onsets that write one beat are one onset
local ONSET_BEAT = "%.4f"
-- the onset grid as a share of a hit's length: half, so every hit's start and every chase step lands on it
local GRID_SHARE = 1 / 2

-- one onset as it is found: its beat, shape and lasers (each once)
type Found = { beat: number, shape: string, emitters: { string }, has: { [string]: boolean } }
type Onsets = { byBeat: { [string]: Found }, list: { Found } }
-- one scan sample: its beat, and whether a burst starts there
type Sample = { beat: number, start: boolean }

local LaserPlanOnsets = {}

-- the fastest beat in seconds from startBeat to endBeat (nil: no finite beat in it)
local function fastestBeat(map: BeatMap.BeatMap, startBeat: number, endBeat: number): number?
	local fastest: number? = nil
	local beat = startBeat
	while beat < endBeat do
		local t0, t1 = BeatMap.timeAt(map, beat), BeatMap.timeAt(map, beat + 1)
		if t0 ~= nil and t1 ~= nil and t1 > t0 and (fastest == nil or t1 - t0 < fastest) then
			fastest = t1 - t0
		end
		beat += 1
	end
	return fastest
end

-- a white drop's whole-rig hit layer (the header), nil for none
local function wholeRig(engine: Engine, step: Step): Layer?
	local hero = step.hero
	if hero == nil or step.phase ~= PHASE.Drop or not step.whiteHits then
		return nil
	end
	local all = engine.rig.members[LaserDraw.key(LEVEL.Venue, SHAPE.Sweep)]
	if all == nil or #all.members == 0 then
		return nil
	end
	local members = table.clone(all.members)
	return LaserPlanLayers.newLayer(LEVEL.Venue, SHAPE.Sweep, members, hero.colour, hero.bright, LAYERS.Hero, true)
end

local function fireSteps(engine: Engine, map: BeatMap.BeatMap)
	local tuning = engine.rig.tuning
	-- the flash floors every frame carries (item 24): at the track's fastest beat, so the hold holds throughout
	local fastest = fastestBeat(map, engine.barStarts[1], engine.endBeat)
	if fastest ~= nil then
		local on, gap = LaserFire.floors(tuning.Fire, fastest)
		engine.flashOn, engine.flashGap = on, LaserFire.halving(gap)
	end
	-- the stretches are frozen by now (LaserPlanEpochs): each takes a frozen copy with its record and hit layer
	for k, frozen in engine.steps do
		local step = table.clone(frozen)
		local secondsPerBeat = fastestBeat(map, step.startBeat, step.endBeat)
		step.fire = if secondsPerBeat ~= nil
			then LaserFire.record(
				tuning.Fire,
				step.phase,
				step.shapeBars,
				secondsPerBeat,
				step.dropStart,
				engine.rig.barBeats
			)
			else nil
		step.hit = if tuning.DownbeatHitWholeRig then wholeRig(engine, step) else nil
		engine.steps[k] = table.freeze(step)
	end
end

-- adds lasers to the onset at a beat
local function add(onsets: Onsets, beat: number, shape: string, emitters: { string })
	if #emitters == 0 then
		return
	end
	local key = string.format(ONSET_BEAT, beat)
	local found = onsets.byBeat[key]
	if found == nil then
		found = { beat = beat, shape = shape, emitters = {}, has = {} }
		onsets.byBeat[key] = found
		table.insert(onsets.list, found)
	end
	for _, id in emitters do
		if not found.has[id] then
			found.has[id] = true
			table.insert(found.emitters, id)
		end
	end
end

-- whether any of a stretch's layers fires its own beams
local function selfFiring(step: Step): boolean
	for _, layer in { step.hero, step.accent, step.sweep, step.star, step.sunburst } :: { Layer? } do
		if layer ~= nil and not LaserFrame.isChopped(layer.shape) then
			return true
		end
	end
	for _, list in { step.heroFallbacks, step.accentFallbacks } do
		for _, layer in list do
			if not LaserFrame.isChopped(layer.shape) then
				return true
			end
		end
	end
	return false
end

-- a fired stretch's samples in beat order: each burst's start and end, and with self-firing layers the hit grid
local function samplesOf(engine: Engine, step: Step, fire: LaserFire.Fire): { Sample }
	local samples: { Sample } = {}
	local tuning = engine.rig.tuning.Fire
	for k = step.startBar, step.endBar do
		local bar = engine.bars[k]
		local every, on = LaserFire.grid(tuning, fire, k - step.shapeBar)
		local n = 0
		while every * n < bar.endBeat - bar.startBeat do
			local at = bar.startBeat + every * n
			if at >= step.startBeat and at < step.endBeat then
				table.insert(samples, { beat = at, start = true })
				table.insert(samples, { beat = at + on, start = false })
			end
			n += 1
		end
	end
	if selfFiring(step) then
		local grid = engine.hitBeats * GRID_SHARE
		for beat = step.startBeat, step.endBeat - grid / 2, grid do
			table.insert(samples, { beat = beat, start = false })
		end
	end
	table.sort(samples, function(a: Sample, b: Sample): boolean
		if a.beat ~= b.beat then
			return a.beat < b.beat
		end
		return a.start and not b.start
	end)
	return samples
end

-- a fired stretch's onsets (the header's first two)
local function burstOnsets(engine: Engine, step: Step, onsets: Onsets)
	local fire = step.fire
	if fire == nil then
		return
	end
	local before: { [string]: boolean } = {}
	for _, sample in samplesOf(engine, step, fire) do
		if sample.beat < step.endBeat then
			local chopped, free = {}, {}
			LaserFrame.litAt(engine, sample.beat, chopped, free)
			local new = {}
			local now: { [string]: boolean } = {}
			for _, list in { chopped, free } do
				for _, id in list do
					now[id] = true
					if (sample.start and list == chopped) or not before[id] then
						table.insert(new, id)
					end
				end
			end
			add(onsets, sample.beat, engine.out.hero or SHAPE.Star, new)
			before = now
		end
	end
end

-- the hit signature at a beat (0: no hit): which beam's hit leads, so a chase moving to another beam is a new onset;
-- emitters takes the ids of the lasers in the hit
local function signature(engine: Engine, beat: number, emitters: { string }): number
	if not LaserFrame.hitAt(engine, beat, emitters) then
		return 0
	end
	local layout = engine.rig.layout
	for _, i in layout.order do
		for k, beam in layout.beams[i] do
			if beam.lit and beam.hit then
				return i * #layout.beams[i] + k + 1
			end
		end
	end
	return 1
end

-- a white-hit stretch's hit onsets (the header's third)
local function hitOnsets(engine: Engine, step: Step, onsets: Onsets)
	if not step.whiteHits then
		return
	end
	local grid = engine.hitBeats * GRID_SHARE
	local last = 0
	for beat = step.startBeat, step.endBeat - grid / 2, grid do
		local emitters = {}
		local sig = signature(engine, beat, emitters)
		if sig ~= 0 and sig ~= last then
			add(onsets, beat, engine.out.hero or SHAPE.Star, emitters)
		end
		last = sig
	end
end

local function findOnsets(engine: Engine, map: BeatMap.BeatMap)
	fireSteps(engine, map)
	local onsets: Onsets = { byBeat = {}, list = {} }
	for _, step in engine.steps do
		burstOnsets(engine, step, onsets)
		hitOnsets(engine, step, onsets)
	end
	table.sort(onsets.list, function(a: Found, b: Found): boolean
		return a.beat < b.beat
	end)
	for _, found in onsets.list do
		local t = BeatMap.timeAt(map, found.beat)
		if t ~= nil then
			table.insert(engine.onsetBeats, found.beat)
			table.insert(engine.onsetTimes, t)
			table.insert(engine.onsetShapes, found.shape)
			table.insert(engine.onsetEmitters, table.freeze(found.emitters))
		end
	end
end

function LaserPlanOnsets.onsets(
	engine: Engine,
	startBeat: number,
	endBeat: number,
	beatTime: (beat: number) -> number,
	priority: number,
	out: { ShowTypes.Onset }
): number
	local before = #out
	for k, beat in engine.onsetBeats do
		if beat >= startBeat and beat < endBeat then
			local id = string.format(ONSET_ID, engine.onsetShapes[k], beat)
			table.insert(
				out,
				{ id = id, time = beatTime(beat), priority = priority, emitters = engine.onsetEmitters[k] }
			)
		end
	end
	return #out - before
end

LaserPlanOnsets.findOnsets = findOnsets

return table.freeze(LaserPlanOnsets)
