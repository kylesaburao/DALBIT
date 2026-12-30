--!strict
-- Run from the repository root: luau studio/npc/tests/data_centre_work_idle.luau
local Idle = require("../DataCentreWorkIdle")
local Gait = require("../NpcGait")

assert(Idle.active(Gait.Track.Idle, false), "stationary worker should hold the pose")
assert(not Idle.active(Gait.Track.Idle, true), "work gesture owns the arms and gaze")
assert(not Idle.active(nil, false), "no base during a whole-body action")
for _, gait in { Gait.Track.Walk, Gait.Track.Run, Gait.Track.Sit } do
	assert(not Idle.active(gait, false), "unexpected pose over " .. gait)
end

local waist, neck, shoulder, elbow = Idle.angles(0, 0)
local inhaled, compensated, arm, bend = Idle.angles(0, math.pi / 2)
assert(inhaled ~= waist and arm ~= shoulder and bend ~= elbow, "phase offsets separate workers")
assert(waist + neck == inhaled + compensated, "gaze follows the chest")
assert(elbow > 0 and bend > 0, "forearms should be flexed")
local later = Idle.angles(1, 0)
assert(later ~= waist, "posture should move on the listener clock")
assert(Idle.angles(0, 0) == waist, "sampling another worker changed the first")
print("PASS NARAE work idle")
