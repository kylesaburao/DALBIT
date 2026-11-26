--!strict
-- Offline checks for the laser engine (studio/club/client/Show/Laser/LaserEngine.luau and its parts, brief 51 items 1,
-- 22, 46, 51, 59, 61, 69 and 92; brief 55 items 2, 3, 9, 18 and 19) on its logic, one check per rule the user answered
-- (item 88), here on the stadium (LaserVenueInput.stadium on the real SeoulShowPlan and Kit; its tracks a sample of its
-- lists, fixtures/sampletracks.luau) and in the random-source scan. Each check names the failure it catches. Run from
-- the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_engine.luau kit studio/npc/tests/kit.luau \
--     studio/club/client/Show/Laser/LaserFrame.luau studio/club/client/Show/Laser/LaserDraw.luau \
--     studio/club/client/Show/Laser/LaserField.luau studio/club/client/Show/Laser/LaserNames.luau \
--     studio/club/client/Show/Laser/LaserAimWorld.luau studio/club/client/Show/Laser/LaserFanMoves.luau \
--     studio/club/client/Show/Laser/LaserGroupShapes.luau studio/club/client/Show/Laser/LaserVenueShapes.luau \
--     studio/club/client/Show/Laser/LaserHeadroom.luau studio/club/client/Show/Laser/SectionMap.luau \
--     studio/club/client/Show/BeatMap.luau studio/club/client/Show/Beat.luau studio/club/client/Show/Energy.luau \
--     studio/club/client/Show/RoomTypes.luau studio/club/client/Show/RoomNames.luau \
--     studio/club/client/Show/ShowNames.luau studio/club/client/Show/ShowTypes.luau studio/club/client/Show/Vec.luau \
--     studio/club/client/LaserScan.luau studio/club/client/RigTypes.luau \
--     studio/club/client/Show/Laser/LaserEngine.luau studio/club/client/Show/Laser/LaserPlan.luau \
--     studio/club/client/Show/Laser/LaserScore.luau studio/club/client/Show/KeyedRandom.luau \
--     studio/club/client/Show/Laser/EnergyStep.luau studio/club/client/Show/Laser/LaserFit.luau \
--     studio/club/client/Show/Laser/LaserFieldTypes.luau studio/club/client/Show/Laser/LaserFieldLayout.luau \
--     studio/club/client/Show/Laser/LaserFieldPut.luau studio/club/client/Show/Laser/LaserFieldTiming.luau \
--     studio/club/client/Show/Laser/LaserPlanRig.luau studio/club/client/Show/Laser/LaserPlanLayers.luau \
--     studio/club/client/Show/Laser/LaserPlanSteps.luau studio/club/client/Show/Laser/LaserPlanFallbacks.luau \
--     studio/club/client/Show/Laser/LaserPlanEpochs.luau studio/club/client/Show/Laser/LaserPlanOnsets.luau \
--     studio/club/client/Show/Laser/LaserChaseShapes.luau studio/club/client/Show/Laser/LaserSnapShapes.luau \
--     studio/club/client/Show/Laser/LaserFire.luau studio/club/client/Show/Laser/LaserSync.luau \
--     studio/club/client/Show/Laser/LaserChaseCommon.luau studio/club/client/Show/Laser/LaserChaseRuns.luau \
--     studio/club/client/Show/Laser/LaserChaseFalls.luau studio/club/client/Show/Laser/LaserCoordFigures.luau \
--     studio/club/client/Show/Laser/LaserCoordEclipse.luau studio/club/client/Show/Laser/LaserCoordStadium.luau \
--     studio/club/client/Show/Laser/LaserCoordEpoch.luau studio/club/client/RigRows.luau
-- The runner passes Kit's source, the Roblox stubs' host and those modules' texts in as `...` (SCANNED below names them
-- in that order). It prints one line per check, INFO lines with the measurements, and the totals; it exits with an
-- error when a check fails.
-- The per-venue checks (the beam limits, then on each sampled track the clearance, the still limit, high energy, calm
-- sections, the groove, builds, drops, bar lines and the determinism recompile) are fixtures/laserenginevenue.luau's,
-- run here on the stadium and in laser_engine_eclipse.luau on ECLIPSE; this suite adds the random-source scan of the
-- sources passed in. The flash cap, the firing rules and the force checks are in laser_engine_fire.luau, the checks on
-- the tracks a rule names in laser_engine_named.luau, and the setup they share in fixtures/laserengine.luau.
local kitSrc, stubsSrc = ...
local scanned = { select(3, ...) }
local LaserEngineSetup = require("./fixtures/laserengine")
local LaserEngineVenue = require("./fixtures/laserenginevenue")

-- the modules passed in after Kit and the stubs, in the command's order, by their path under studio/club/client
local SCANNED = {
	"Show/Laser/LaserFrame",
	"Show/Laser/LaserDraw",
	"Show/Laser/LaserField",
	"Show/Laser/LaserNames",
	"Show/Laser/LaserAimWorld",
	"Show/Laser/LaserFanMoves",
	"Show/Laser/LaserGroupShapes",
	"Show/Laser/LaserVenueShapes",
	"Show/Laser/LaserHeadroom",
	"Show/Laser/SectionMap",
	"Show/BeatMap",
	"Show/Beat",
	"Show/Energy",
	"Show/RoomTypes",
	"Show/RoomNames",
	"Show/ShowNames",
	"Show/ShowTypes",
	"Show/Vec",
	"LaserScan",
	"RigTypes",
	"Show/Laser/LaserEngine",
	"Show/Laser/LaserPlan",
	"Show/Laser/LaserScore",
	"Show/KeyedRandom",
	"Show/Laser/EnergyStep",
	"Show/Laser/LaserFit",
	"Show/Laser/LaserFieldTypes",
	"Show/Laser/LaserFieldLayout",
	"Show/Laser/LaserFieldPut",
	"Show/Laser/LaserFieldTiming",
	"Show/Laser/LaserPlanRig",
	"Show/Laser/LaserPlanLayers",
	"Show/Laser/LaserPlanSteps",
	"Show/Laser/LaserPlanFallbacks",
	"Show/Laser/LaserPlanEpochs",
	"Show/Laser/LaserPlanOnsets",
	"Show/Laser/LaserChaseShapes",
	"Show/Laser/LaserSnapShapes",
	"Show/Laser/LaserFire",
	"Show/Laser/LaserSync",
	"Show/Laser/LaserChaseCommon",
	"Show/Laser/LaserChaseRuns",
	"Show/Laser/LaserChaseFalls",
	"Show/Laser/LaserCoordFigures",
	"Show/Laser/LaserCoordEclipse",
	"Show/Laser/LaserCoordStadium",
	"Show/Laser/LaserCoordEpoch",
	"RigRows",
}
-- the text a random source needs; the keyed pick (KeyedRandom) is allowed in compile's graph only (item 59)
local RANDOM_TEXT = { "math%.random", "Random%.new" }
local KEYED = "Show/KeyedRandom"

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
local warned = S.warned

-- no random draw (item 59): the require graphs
do
	local texts: { [string]: string } = {}
	for k, path in SCANNED do
		texts[path] = scanned[k]
	end
	local function resolve(from: string, rel: string): string
		local parts = string.split(from, "/")
		table.remove(parts)
		for _, piece in string.split(rel, "/") do
			if piece == ".." then
				table.remove(parts)
			elseif piece ~= "." then
				table.insert(parts, piece)
			end
		end
		return table.concat(parts, "/")
	end
	-- every module reachable from root (paths), and the ones whose text wasn't passed in
	local function graph(root: string): ({ string }, { string })
		local seen, list, missing = {}, {}, {}
		local stack = { root }
		while #stack > 0 do
			local path = table.remove(stack) :: string
			if not seen[path] then
				seen[path] = true
				table.insert(list, path)
				local text = texts[path]
				if text == nil then
					table.insert(missing, path)
				else
					for rel in string.gmatch(text, 'require%("([^"]+)"%)') do
						table.insert(stack, resolve(path, rel))
					end
				end
			end
		end
		return list, missing
	end
	-- the modules of a graph holding a random source (the keyed pick counting as one unless allowed)
	local function random(list: { string }, keyed: boolean): { string }
		local out = {}
		for _, path in list do
			local found = path == KEYED and not keyed
			for _, pattern in RANDOM_TEXT do
				found = found or string.find(texts[path] or "", pattern) ~= nil
			end
			if found then
				table.insert(out, path)
			end
		end
		return out
	end
	local frameGraph, frameMissing = graph(SCANNED[1])
	local engineGraph, engineMissing = graph("Show/Laser/LaserEngine")
	local inFrame, inEngine = random(frameGraph, false), random(engineGraph, true)
	check(#frameMissing == 0, `every module LaserFrame requires is scanned {table.concat(frameMissing, ", ")}`)
	check(#engineMissing == 0, `every module LaserEngine requires is scanned {table.concat(engineMissing, ", ")}`)
	check(#inFrame == 0, `no random source in LaserFrame's require graph (item 59) {table.concat(inFrame, ", ")}`)
	check(
		#inEngine == 0,
		`no random draw in LaserEngine's graph but LaserScore's keyed pick (item 59) {table.concat(inEngine, ", ")}`
	)
end

-- beam limits and the measure loop, on the stadium
LaserEngineVenue(S, S.VENUES[1], check)

for reason, n in warned do
	print(`INFO warned {n}x: {reason}`)
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
