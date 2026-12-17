--!strict
-- Run from the repo root: luau studio/lifts/tests/dispatch_stops.luau
local Dispatch = require("../Dispatch")
local Stops = require("../DispatchStops")
local halls: { [number]: { [number]: number } } = { [1] = { [1] = 2 }, [-1] = {} }
local calls: { [number]: boolean } = {}
assert(not Stops.busy(halls, 1, calls), "other car hall")
assert(Stops.busy(halls, 2, calls), "assigned hall")
calls[2] = true
assert(Stops.busy(halls, 1, calls), "own call")
local copy = Stops.copy(halls, 2, calls)
copy.calls[2] = nil
copy.halls[1][1] = nil
assert(calls[2] and halls[1][1] == 2, "copy isolation")
local d = Dispatch.new({
	floors = { "A", "B" },
	ride = function()
		return 1
	end,
	dwell = 2,
	doorTime = 1,
	reopenLimit = 1,
	strandTimeout = 5,
	arrivalLoadMax = 3,
}, { "car" }, { car = "A" })
for t = 0, 5 do
	d:step(t)
	assert(d:idleFloor("car") == "A", "idle floor")
end
d:car("car", "B", 5)
assert(d:idleFloor("car") == nil, "waiting call")
d:step(5)
assert(d:state("car").riding and d:idleFloor("car") == nil, "riding")
d:step(7)
assert(d:idleFloor("car") == nil, "opening")
d:hold("car", "rider", 12, 7)
d:step(10)
assert(d:state("car").held and d:idleFloor("car") == nil, "held open")
d:step(14)
assert(d:idleFloor("car") == "B", "arrival")
d:summon("A", 14)
assert(d:idleFloor("car") == "A", "summoned floor")
print("PASS dispatch stops and idle publication")
