--!strict
-- Run from the repository root: luau studio/npc/tests/data_centre_work_idle.luau
local Idle = require("../client/DataCentreWorkIdle")

assert(Idle.active(true, false), "stationary worker should hold the pose")
assert(not Idle.active(true, true), "work gesture owns the arms and gaze")
assert(not Idle.active(false, false), "moving or acting should release the pose")

local waist, neck, shoulder, elbow = Idle.angles(0, 0)
local inhaled, compensated, arm, bend = Idle.angles(0, math.pi / 2)
assert(inhaled ~= waist and arm ~= shoulder and bend ~= elbow, "phase offsets separate workers")
assert(waist + neck == inhaled + compensated, "gaze follows the chest")
assert(elbow > 0 and bend > 0, "forearms should be flexed")
local later = Idle.angles(1, 0)
assert(later ~= waist, "posture should move on the listener clock")
assert(Idle.angles(0, 0) == waist, "sampling another worker changed the first")
print("PASS NARAE work idle")
