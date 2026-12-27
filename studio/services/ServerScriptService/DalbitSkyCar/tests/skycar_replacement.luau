--!strict
-- MOTION-49: an empty approach must release a hold without sampling the remaining route.
-- python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_replacement.luau kit studio/npc/tests/kit.luau studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau
local kitSrc, hostSrc, placeSrc = ...
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, hostSrc, require("../../../../build/Plan"))
local Path = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local V = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local Types = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local Place = require("../SkyCarPilotPlace")
type Vec = Types.Vec

local poses, chords = 0, 0
local path = table.clone(Path)
path.pose = function(plan: Path.Plan, t: number)
	poses += 1
	return Path.pose(plan, t)
end
-- Only nearChord takes a length in Place. Path uses its own unmodified vectors.
local vec = table.clone(V)
vec.len = function(v: Vec)
	chords += 1
	return V.len(v)
end
local modules: { [string]: any } = {
	SkyCarPath = path,
	SkyCarVec = vec,
	SkyCarNames = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarNames"),
	SkyCarSpots = {},
	SkyCarTypes = Types,
}
local chunk = assert(loadstring(placeSrc))
setfenv(chunk, {
	math = math,
	table = table,
	require = function(name: string)
		return assert(modules[assert(string.match(name, "[^/]+$"))], name)
	end,
})
local counted: typeof(Place) = chunk()

-- Audit fixture: synthetic pilot glue extents, a home pad at the origin facing +X.
local SIZE = V.new(8, 4, 12)
local C = Kit.SkyCar
local MARGIN = C.Pilot.ApproachMargin
local home = Place.spotPad(V.new(0, 0, 0), V.new(1, 0, 0), C)
local _, flight = Place.approach(home, C)
local finish = Path.duration(flight)
local glide = 11.5 -- audit sample between glide points
local far = V.new(-C.Pilot.SkyOut, 0, 0)

local function check(label: string, since: number, cars: { Vec }, clear: boolean)
	poses, chords = 0, 0
	local points = counted.corridor(flight, since, SIZE)
	local eager = counted.pathClear(points, cars, SIZE, MARGIN)
	local samples, checks = poses, chords
	assert(eager == clear and samples == #points and samples > 0, label .. ": eager reference")
	if clear then
		assert(checks == samples * #cars, label .. ": all chords including endpoint")
	end
	poses, chords = 0, 0
	local actual = counted.remainingClear(flight, since, cars, SIZE, MARGIN)
	assert(actual == eager, label .. ": different clearance")
	assert(poses == (if #cars == 0 then 0 else samples), label .. ": pose count")
	assert(chords == checks, label .. ": chord count")
	print(label, "eager poses", samples, "remaining poses", poses, "chords", chords)
end

local descent = finish - flight.descentTime / 2
local phases: { [string]: number } = { lift = flight.liftTime / 2, glide = glide, descent = descent, endpoint = finish }
for phase, since in phases do
	check(phase .. " empty", since, {}, true)
	check(phase .. " distant", since, { far, V.scale(far, 2) }, true)
	check(phase .. " pad", since, { far, home.pos }, false)
end
local rest = Place.corridor(flight, glide, SIZE)
local chord = V.lerp(rest[1], rest[2], 0.5)
check("behind", descent, { chord }, true)
-- Successive snapshots at the same held instant, including removal of the last blocker.
local cars = { far }
check("outside", glide, cars, true)
cars[1] = chord
check("entered", glide, cars, false)
cars[1] = far
check("left", glide, cars, true)
cars[1] = chord
check("held", glide, cars, false)
table.clear(cars)
check("removed", glide, cars, true)
table.insert(cars, chord)
check("reentered", glide, cars, false)
print("PASS skycar_replacement")
