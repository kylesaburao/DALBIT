--!strict
-- MOTION-49: compare each airborne clearance and visited chord with the eager remaining route.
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
local times: { number } = {}
local distances: { number } = {}
local path = table.clone(Path)
path.pose = function(plan: Path.Plan, t: number)
	poses += 1
	times[poses] = t
	return Path.pose(plan, t)
end
-- Only nearChord takes a length in Place. Path uses its own unmodified vectors.
local vec = table.clone(V)
vec.len = function(v: Vec)
	chords += 1
	distances[chords] = V.len(v)
	return distances[chords]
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

type Cache = Place.CorridorCache
local function check(
	label: string,
	since: number,
	cars: { Vec },
	clear: boolean,
	cache: Cache?,
	warm: boolean?,
	plan: Path.Plan?,
	size: Vec?,
	margin: number?
): Cache?
	local route = if plan ~= nil then plan else flight
	local hull = if size ~= nil then size else SIZE
	local gap = if margin ~= nil then margin else MARGIN
	poses, chords = 0, 0
	times, distances = {}, {}
	local points = counted.corridor(route, since, hull)
	local eager = counted.pathClear(points, cars, hull, gap)
	local samples, checks = poses, chords
	local expectedTimes, expectedDistances = times, distances
	assert(eager == clear and samples == #points and samples > 0, label .. ": eager reference")
	if clear then
		assert(checks == samples * #cars, label .. ": all chords including endpoint")
	end
	poses, chords = 0, 0
	times, distances = {}, {}
	local actual, updated = counted.remainingClear(route, since, cars, hull, gap, cache)
	assert(actual == eager, label .. ": different clearance")
	assert(poses == (if #cars == 0 then 0 elseif warm then 1 else samples), label .. ": pose count")
	if #cars > 0 then
		assert(updated ~= nil and (updated == cache) == (warm == true), label .. ": cache reuse")
	end
	for i, t in times do
		assert(t == expectedTimes[i], label .. ": pose time")
	end
	assert(chords == checks, label .. ": chord count")
	for i, d in distances do
		assert(d == expectedDistances[i], label .. ": chord distance")
	end
	if since == glide or warm ~= true then
		print(label, "eager poses", samples, "remaining poses", poses, "chords", chords)
	end
	return updated
end

local descent = finish - flight.descentTime / 2
local phases: { [string]: number } =
	{ lift = flight.liftTime / 2, glide = glide, descent = descent, endpoint = finish, beyond = finish * 2 }
local distant = { far, V.scale(far, 2) }
for phase, since in phases do
	check(phase .. " empty", since, {}, true)
	local cold = check(phase .. " cold", since, distant, true)
	check(phase .. " warm", since, distant, true, cold, true)
	check(phase .. " pad", since, { far, home.pos }, false, cold, true)
end

local rest = Place.corridor(flight, glide, SIZE)
local chord = V.lerp(rest[1], rest[2], 0.5)
local cars = { far }
local held = check("outside", glide, cars, true)
cars[1] = chord
held = check("entered partial chord", glide, cars, false, held, true)
cars[1] = far
held = check("left", glide, cars, true, held, true)
cars[1] = chord
held = check("held", glide, cars, false, held, true)
table.clear(cars)
held = check("removed", glide, cars, true, held, true)
table.insert(cars, chord)
held = check("reentered", glide, cars, false, held, true)
held = check("behind after resume", descent, cars, true, held, true)
held = check("rewind to hold", glide, cars, false, held, true)
local early = check("before cache start", phases.lift, distant, true, held)

-- Take scheduled instants from the eager walker, including the explicit glide end.
local scheduled = times
for i = 2, #scheduled do
	local t = scheduled[i]
	local between = (scheduled[i - 1] + t) / 2
	early = check("between " .. i, between, distant, true, early, true)
	early = check("scheduled " .. i, t, distant, true, early, true)
end
local edge = V.add(flight.landTo, V.new(0, 0, math.sqrt(SIZE.x * SIZE.x + SIZE.z * SIZE.z) + MARGIN))
check("strict tube boundary", finish, { edge }, true, early, true)

local _, other = Place.approach(Place.spotPad(far, home.out, C), C)
local second = check("changed plan", glide, { far }, false, early, false, other)
check("first replacement", glide, { far }, true, early, true)
check("second replacement", glide, { far }, false, second, true, other)
local hull = table.clone(SIZE)
local resized = check("same dimensions", glide, distant, true, early, true, flight, hull)
hull.x *= 2
resized = check("width", glide, distant, true, resized, false, flight, hull)
hull.y *= 2
resized = check("height", glide, distant, true, resized, false, flight, hull)
hull.z *= 2
resized = check("length", glide, distant, true, resized, false, flight, hull)
check("margin", glide, distant, true, resized, false, flight, hull, MARGIN * 2)
print("PASS skycar_replacement")
