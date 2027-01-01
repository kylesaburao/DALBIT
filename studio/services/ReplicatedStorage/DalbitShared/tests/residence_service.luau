--!strict
-- luau studio/services/ReplicatedStorage/DalbitShared/tests/residence_service.luau
local Service = require("../ResidenceService")
local endWork = Service.Cycle - Service.Quiet
assert(endWork > 0 and endWork < Service.Cycle, "shared quiet period")
for _, start in { 0, Service.Cycle, 1000 * Service.Cycle } do
	local first, parked = Service.clock(start)
	assert(first == 0 and not parked, "new round")
	local last, early = Service.clock(start + endWork - 0.5)
	assert(last == endWork - 0.5 and not early, "last half second")
	local at, quiet = Service.clock(start + endWork)
	assert(at == endWork and quiet, "all stations parked")
end
print("PASS residence_service shared round and quiet period")
