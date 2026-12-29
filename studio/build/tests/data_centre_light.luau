--!strict
-- luau studio/build/tests/data_centre_light.luau
local L = require("../Build/DataCentreLightLayout")
local A = require("../Build/DataCentreLayout")
local names = L.Name
local counts: { [string]: number } = {}
local apron = A.landing -- exercise the injected shuttle footprint
local lights = L.build(apron)
for _, f in lights do
	assert(f.width > 0 and f.depth > 0 and f.h > 0 and f.h < A.heights.trusses[1], f.name)
	counts[f.name] = (counts[f.name] or 0) + 1
	if f.name == names.day then
		assert(f.cool and f.preset == L.Preset.hall and f.h == 13.35, "GUST daylight")
	elseif f.name == names.aisle then
		assert(f.cool and f.h > A.heights.rows[2] and f.h < A.walkwayLevels.lowest, "inspection clearance")
	elseif f.name == names.canopy then
		assert(not f.cool and f.h > A.walkwayLevels.top, "warm lounge")
	end
end
assert(counts[names.day] == 30 and counts[names.machine] == 4, "hall pools")
assert(counts[names.bench] == #A.engineering and counts[names.canopy] == #A.cafes, "task areas")
assert(counts[names.aisle] == #A.rows and counts[names.under] > 0, "service runs and suspended paths")
assert(counts[names.stair] == 2 and counts[names.lift] == 3 and counts[names.room] == 1, "public route")
print("PASS GUST local area lights", #lights, "walk edges", counts[names.under])
