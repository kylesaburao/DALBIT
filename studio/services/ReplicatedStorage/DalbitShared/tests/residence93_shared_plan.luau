--!strict
-- luau studio/services/ReplicatedStorage/DalbitShared/tests/residence93_shared_plan.luau
-- Edit constructors and client listeners must reference one frozen plan.
local Plan = require("../Residence93Plan")
local Structure = require("../Residence93StructurePlan")
local Build = require("../../../../build/Build/Residence93Plan")
local Upper = require("../../../../build/Build/Residence93StructurePlan")

assert(Build.rooms == Plan.rooms and table.isfrozen(Plan.rooms), "room bounds diverged")
assert(Build.ring == Plan.ring and Build.ringWidth == Plan.ringWidth and table.isfrozen(Plan.ring), "separate route")
assert(Build.faceU == Plan.faceU and Build.faceV == Plan.faceV and Build.typical == Plan.typical, "partition offsets")
assert(Upper == Structure and table.isfrozen(Structure), "separate basin or upper floor geometry")
print("PASS residence clients and Build use one room, route, basin and mezzanine plan")
