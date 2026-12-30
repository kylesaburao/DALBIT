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

local Visits = require("../DataCentreVisits")
local epoch = 1876421812.125
local function checkCue(beat: Visits.Beat)
	local packed = Idle.encode(epoch, 2, beat, -1)
	local cue = assert(Idle.decode(packed), "lost cue")
	assert(cue.start == epoch and cue.yaw == -beat.yaw, "stream-in timestamp or side lost")
	for _, at in { -1, 0, 2, 3 } do
		for _, delta in { Idle.offsets(epoch + at, cue) } do
			assert(delta == 0, "lingering work pose")
		end
	end
	local dip, turn, nod, glance, lLift, rLift, lFlex, rFlex = Idle.offsets(epoch + 1, cue)
	if beat.left then
		assert(lLift > rLift and lFlex > rFlex, "tablet forearm should lead")
	else
		assert(rLift >= lLift and rFlex >= lFlex, "equipment reach")
	end
	assert(math.abs(dip + nod - math.rad(beat.pitch)) < 1e-8, "chest changed gaze")
	assert(math.abs(turn + glance + math.rad(beat.yaw)) < 1e-8, "split turn")
	local _, _, start = Idle.offsets(epoch + 0.1, cue)
	local _, _, finish = Idle.offsets(epoch + 1.9, cue)
	assert(math.abs(start - finish) < 1e-6 and math.abs(start) <= math.abs(nod), "ease edges")
	assert(math.abs(dip - math.rad(beat.lean)) < 1e-8, "waist lean")
	assert(math.abs(math.max(lLift, rLift) - math.rad(beat.raise)) < 1e-8, "shoulder lift")
	assert(math.abs(math.max(lFlex, rFlex) - math.rad(beat.bend)) < 1e-8, "elbow flex")
	local peak = { Idle.offsets(epoch + 1, cue) }
	for _, elapsed in { 0.125, 0.25, 0.5, 1.5, 1.75, 1.875 } do
		for i, value in { Idle.offsets(epoch + elapsed, cue) } do
			assert(math.abs(value) <= math.abs(peak[i]), "joint overshoot")
		end
	end
end
assert(Idle.decode("missing") == nil and Idle.decode("1,0,0,0,0,0,0,0") == nil, "invalid cue")
for _, pool in { Visits.Operations, Visits.Racks, Visits.Facilities } do
	for _, pile in { pool.reads, pool.records } do
		for _, card in pile do
			for _, beat in card do
				if not beat.shot then
					checkCue(beat)
				end
			end
		end
	end
end
print("PASS atomic work cues, mirrored turns, ease and release across every inspection")
