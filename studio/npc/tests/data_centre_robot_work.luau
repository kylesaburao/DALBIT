--!strict
-- From root: luau studio/npc/tests/data_centre_robot_work.luau
local Motion = require("../client/DataCentreRobotMotion")
local Work = require("../client/DataCentreRobotWork")
local Stations = require("../DataCentreRobotStations")
local Racks = require("../../build/Build/DataCentreKitRacks")
local Plan = require("../../build/Build/DataCentreLayout")

-- Read the visible actions from the poses, ignoring speed. A and B are
-- the first and second tags, M the separator between them, C a close,
-- S a hands-down square stance and T a turn into the aisle.
local BOTH_ORDERS = table.freeze({ "AMBA", "ASB", "AMBC", "ACBC", "ACBAC", "ACCB", "ACMBA", "ACTBAC" })
local function atRest(frame: Motion.Frame)
	assert(frame.waist == Motion.TURN and frame.arm == Motion.READY and frame.gaze == Motion.HOME, "ready for next job")
	assert(frame.pelvis == 0 and frame.left.yaw == 0 and frame.right.yaw == 0, "face rack between jobs")
	assert(frame.left.lift == 0 and frame.right.lift == 0, "both feet down")
end

local function describe(frames: { Motion.Frame }, targets: { Motion.Target }): string
	local tags: { [number]: number } = {}
	for i, target in targets do
		tags[Motion.sight(target.depth, target.x, target.height).pitch] = i
	end
	local jobs: { string } = {}
	local starts: { number } = {}
	for i, frame in frames do
		local last = frames[i - 1] or frames[#frames]
		if frame.seconds == 0 then
			atRest(last)
			atRest(frame)
			table.insert(jobs, "")
			continue
		end
		assert(frame.seconds > 0 and frame.finish >= frame.start + frame.seconds, "forward clock")
		local tag = tags[frame.gaze.pitch]
		if frame.gaze ~= last.gaze and frame.gaze ~= Motion.HOME and frame.gaze.yaw > 0 then
			if tag == nil then
				assert(frame.arm == Motion.READY, "middle separator is sight only")
				jobs[#jobs] ..= "M"
			else
				starts[#jobs] = starts[#jobs] or tag
				jobs[#jobs] ..= if starts[#jobs] == tag then "A" else "B"
			end
		end
		if frame.arm.grip == Motion.CLOSED then
			assert(frame.waist == 0 and tag ~= nil, "square under sensor lock")
			local target = targets[tag]
			local reach = Motion.reach(target.depth, target.height)
			assert(frame.arm.shoulder == reach.shoulder and frame.arm.elbow == reach.elbow, "correct tag reach")
			assert(last.arm.grip == Motion.OPEN and frame.arm.roll == 0, "close from open")
			jobs[#jobs] ..= "C"
		elseif frame.waist == Motion.AISLE and last.waist ~= Motion.AISLE then
			assert(frame.arm == Motion.READY, "turn with arm stowed")
			jobs[#jobs] ..= "T"
		elseif frame.waist == 0 and last.waist ~= frame.waist and frame.arm == Motion.READY and tag ~= nil then
			jobs[#jobs] ..= "S"
		end
	end
	local expected: { [string]: boolean } = { ["1ACBCT"] = true, ["2TAB"] = true }
	for _, family in BOTH_ORDERS do
		for tag in targets do
			expected[tostring(tag) .. family] = true
		end
	end
	for i, family in jobs do
		local previous = if i == 1 then #jobs else i - 1
		assert(starts[i] ~= starts[previous], "alternate first tag across refills and wrap")
		assert(family ~= jobs[previous], "no adjacent repeat")
		local key = tostring(starts[i]) .. family
		assert(expected[key], "unexpected or repeated inspection " .. key)
		expected[key] = nil
	end
	assert(next(expected) == nil, "every inspection performed")
	return table.concat(jobs, "/")
end

local seen: { [string]: boolean } = {}
local durations: { [number]: boolean } = {}
for ordinal, station in Stations.make(Plan, Racks) do
	local targets: { Motion.Target } = {}
	for _, drawer in Motion.Drawers do
		local offset = station.v - station.middle
		table.insert(targets, Motion.target(station.shoulderX, offset, Racks.plane(drawer), Racks.drawer(drawer)))
	end
	local frames = Motion.frames(Work.make(targets, ordinal))
	local order = describe(frames, targets)
	local duration = frames[#frames].finish
	assert(seen[order] == nil and durations[duration] == nil, "independent job order and dwell by station")
	seen[order] = true
	durations[duration] = true
	local replay = Motion.frames(Work.make(targets, ordinal))
	assert(describe(replay, targets) == order and replay[#replay].finish == duration, "same work after streaming")
end
print("PASS  staggered robot work, distinct gestures, guarded reaches, return to ready and deterministic replay")
