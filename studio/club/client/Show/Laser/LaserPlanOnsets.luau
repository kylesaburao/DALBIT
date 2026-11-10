--!strict
-- LaserPlanOnsets: the engine's flash onsets, their contract LaserPlan's header (Flash onsets and onsets): findOnsets
-- finds them at compile, and onsets appends a window of them in the flash guard's form. LaserPlan re-exports onsets, so
-- callers name it LaserPlan.onsets. Allocation: findOnsets the onsets; onsets the rows it appends. State: none.
-- Pure: no Roblox API, no Kit. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserPlanOnsets. Mirror of
-- studio/club/client/Show/Laser/LaserPlanOnsets.luau. Test: studio/club/tests/show/laser_engine.luau.
local BeatMap = require("../BeatMap")
local LaserDraw = require("./LaserDraw")
local LaserFrame = require("./LaserFrame")
local LaserNames = require("./LaserNames")
local ShowTypes = require("../ShowTypes")

type Engine = LaserDraw.Engine

local SHAPE = LaserNames.Shape
local ONSET_ID = "%s:%.4f"
-- the onset grid as a share of a hit's length: half, so every hit's start and every chase step lands on it
local GRID_SHARE = 1 / 2

local LaserPlanOnsets = {}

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

local function findOnsets(engine: Engine, map: BeatMap.BeatMap)
	local grid = engine.hitBeats * GRID_SHARE
	for _, step in engine.steps do
		if step.whiteHits then
			local last = 0
			for beat = step.startBeat, step.endBeat - grid / 2, grid do
				local emitters = {}
				local sig = signature(engine, beat, emitters)
				local t = BeatMap.timeAt(map, beat)
				if sig ~= 0 and sig ~= last and t ~= nil then
					table.insert(engine.onsetBeats, beat)
					table.insert(engine.onsetTimes, t)
					table.insert(engine.onsetShapes, engine.out.hero or SHAPE.Star)
					table.insert(engine.onsetEmitters, table.freeze(emitters))
				end
				last = sig
			end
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
