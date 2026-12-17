--!strict
-- Run from the repo root: luau studio/build/tests/door_clearance.luau
local Clearance = require("../DoorClearance")
local span = { low = math.huge, high = -math.huge }
Clearance.include(span, 4, 0, 8, 0)
Clearance.include(span, 9, -2, 0, 0)
assert(Clearance.near(span, 3, 7, 8), "same-floor root")
assert(Clearance.near(span, 10, 8, 8), "rotated top piece")
assert(not Clearance.near(span, 23, 7, 8), "upstairs")
assert(not Clearance.near(span, -3, 0, 8), "downstairs")
assert(not Clearance.near(span, 3, 9, 8), "outside swing")
print("PASS door clearance")
