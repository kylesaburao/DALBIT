--!strict
-- luau studio/npc/tests/data_centre_robot.luau
local M = require("../client/DataCentreRobotMotion")
local Rounds = require("../DataCentreStaffRounds")
local Stations = require("../DataCentreRobotStations")
local Racks = require("../../build/Build/DataCentreKitRacks")
local Plan = require("../../build/Build/DataCentreLayout")

local row = Plan.rows[Rounds.EAST_RUN]
local stations = Stations.make(Plan, Racks)
local station = stations[1]
local run = Racks.run(row, Plan.counts[Rounds.EAST_RUN])
assert(Racks.id(Rounds.EAST_RUN) == "B10" and station.u == run.start + Racks.Pitch / 2, "first B10 cabinet")
assert(station.v > row[4] and station.v < Plan.targets.stair_east[2], "station beside the technician route")
assert(station.u > Plan.aprons[3][3] and station.shoulderX == Racks.TagU, "clear apron, left arm at the tags")
print("PASS  B10 service station outside the stair apron")

-- Bound the entire rotating gripper by the knuckle circle plus the
-- straightened digit and its widest corner. At nonnegative waist yaw
-- the left shoulder recedes, so a square body gives the longest reach.
local knuckle = math.sqrt(M.Knuckle ^ 2 + M.Spacing ^ 2)
local digit = M.Finger + math.sqrt(M.Tip ^ 2 + (M.PadWidth / 2 + M.Insert) ^ 2 + (M.PadWidth / 2) ^ 2)
local function sweep(a: M.Arm, b: M.Arm)
	-- The welds share an easing curve. Sample fractions of the arc.
	local samples = 100
	for i = 0, samples do
		local t = i / samples
		local upper = a.shoulder + t * (b.shoulder - a.shoulder)
		local fore = upper + a.elbow + t * (b.elbow - a.elbow)
		local hand = fore + a.wrist + t * (b.wrist - a.wrist)
		local depth = M.Upper * math.sin(upper) + M.Fore * math.sin(fore)
		local tip = depth + M.Palm * math.sin(hand) + knuckle * math.abs(math.cos(hand)) + digit
		assert(station.v - tip > row[4], "hand crosses the finished aisle line")
	end
end

local function checkTarget(index: number, gaze: M.Gaze, arm: M.Arm)
	local height = Racks.drawer(index)
	local depth = station.v - (run.middle + Racks.plane(index))
	local fore = arm.shoulder + arm.elbow
	local wrist = M.Shoulder - M.Upper * math.cos(arm.shoulder) - M.Fore * math.cos(fore)
	local function matches(a: number, b: number)
		return math.abs(a - b) < Racks.Plate
	end
	assert(matches(wrist, height) and matches(math.cos(fore + arm.wrist), 0), "level gripper at tag")
	local ray = depth * math.cos(gaze.yaw) + Racks.TagU * math.sin(gaze.yaw)
	local offset = Racks.TagU * math.cos(gaze.yaw) - depth * math.sin(gaze.yaw)
	assert(matches(offset, M.LensOffset) and matches(M.Eye + ray * math.tan(gaze.pitch), height), "optic misses tag")
end

local targets: { M.Target } = {}
for _, drawer in M.Drawers do
	table.insert(
		targets,
		M.target(station.shoulderX, station.v - station.middle, Racks.plane(drawer), Racks.drawer(drawer))
	)
end
local cycle = M.cycle(targets)
local previous = assert(cycle[1].arm, "initial arm")
local gaze = assert(cycle[1].gaze, "initial gaze")
local waist = assert(cycle[1].waist, "initial waist")
local count = 0
local scanned = false
for _, step in cycle do
	waist = step.waist or waist
	if step.gaze ~= nil then
		gaze = step.gaze
		if gaze.yaw < 0 then
			scanned = true
		end
	end
	local arm = step.arm
	if arm ~= nil then
		assert(waist >= 0, "left shoulder turns away on withdrawal")
		sweep(previous, arm)
		if arm.grip < previous.grip then
			assert(waist == 0 and arm.roll ~= previous.roll and step.hold ~= nil, "square, roll, close and dwell")
			count += 1
			checkTarget(M.Drawers[count], gaze, arm)
		end
		previous = arm
	end
end
assert(count == #M.Drawers and M.Drawers[1] < M.Drawers[2] and scanned, "alternate high and low, then scan west")
assert(previous == cycle[1].arm and gaze == cycle[1].gaze and waist == cycle[1].waist, "return to ready")
print("PASS  alternating comb sight lines, wrist poses, swept gripper clearance and return")

-- A hands-down watch leaves and returns directly from ready. Between
-- keys the client blends every bearing and both ankle slides together.
local watch = M.cycle({})
local pivot = M.frames(watch)
local outbound = true
local locked = false
for i = 2, #pivot do
	local a, b = pivot[i - 1], pivot[i]
	local direction = if outbound then -1 else 1
	local target = if outbound then M.AISLE else M.HOME.yaw
	local foot = assert(watch[i].foot, "step throughout the pivot")
	local old = if foot.side < 0 then a.left else a.right
	local support = if foot.side < 0 then a.right else a.left
	assert(support == (if foot.side < 0 then b.right else b.left) and support.lift == 0, "stationary supporting leg")
	assert(foot.lift >= 0 and foot.lift <= M.Lift and old.lift + foot.lift > 0, "swing clears the floor")
	assert((foot.yaw - old.yaw) * direction > 0 and b.pelvis == (foot.yaw + support.yaw) / 2, "pivot between hips")
	assert((b.waist - a.waist) * direction > 0 and b.arm == M.READY, "continuous sweep with folded arm")
	assert(a.gaze.yaw == target or (b.gaze.yaw - a.gaze.yaw) * direction > 0, "sensor tracks the turn")
	local index, progress = M.sample(pivot, b.start + b.seconds / 4, 0)
	assert(index == i and math.round(progress * 100) == 25, "no repeated easing between pivot keys")
	if b.pelvis == target then
		assert(locked and b.gaze.yaw == target, "gaze locks ahead of the body")
		assert(b.left.yaw == target and b.right.yaw == target and foot.lift == 0, "land together")
		if outbound then
			assert(b.waist == M.AISLE and watch[i].hold ~= nil, "glance down the aisle")
			outbound, locked = false, false
		else
			assert(i == #pivot and b.waist == M.TURN and b.gaze == M.HOME, "return to ready")
		end
	else
		assert(watch[i].hold == nil, "no pause during a turn")
		locked = b.gaze.yaw == target
	end
end
assert(not outbound and pivot[#pivot].pelvis == 0, "complete turn and return")
print("PASS  flowing half turns, early sensor lock and anchored support through every stride")

-- Seek into every stroke and pause without first playing earlier frames.
local frames = M.frames(cycle)
local total = frames[#frames].finish
local first = frames[1]
local seenGrip, seenLift = false, false
for index, step in cycle do
	local frame = frames[index]
	if step.seconds > 0 then
		local midpoint = frame.start + step.seconds / 2
		local sample, alpha = M.sample(frames, midpoint, 0)
		assert(sample == index and math.round(alpha * 100) == 50, "half stroke at midpoint")
		assert(M.sample(frames, midpoint + total, 0) == sample, "same stroke after wrap")
		local phase = 1 / #stations
		assert(M.sample(frames, midpoint - phase * total, phase) == sample, "station offset")
	end
	if step.hold ~= nil then
		local sample, alpha = M.sample(frames, frame.finish - step.hold / 2, 0)
		assert(sample == index and alpha == 1, "late arrival inside hold")
		if frame.arm.grip == M.CLOSED then
			seenGrip = true
			assert(frame.waist == 0 and frame.gaze ~= first.gaze, "hold keeps earlier waist and gaze")
		end
	end
	if frame.left.lift > 0 or frame.right.lift > 0 then
		seenLift = true
		assert(frame.arm == first.arm, "stride keeps folded arm")
	end
end
assert(seenGrip and seenLift and M.sample(frames, total, 0) == 1, "grip, lift and cycle boundary")
print("PASS  late join, phase offset, pose inheritance and wrap")

local keep, visible = M.visibility(0, 1, false)
assert(keep and visible == 1 and not M.visibility(0, -1, true), "visible above the floor only")
local band, fade = false, false
for distance = 0, 100 do
	local enter, amount = M.visibility(distance, 1, false)
	local stay, heldAmount = M.visibility(distance, 1, true)
	if not enter and stay then
		band = true
		assert(heldAmount == 0, "held outside visible range")
	end
	if amount > 0 and amount < 1 then
		fade = true
	end
end
assert(band and fade and not M.visibility(math.huge, 1, true), "fade, retain briefly and release")
print("PASS  nearby reveal, hysteresis and hidden floor")
