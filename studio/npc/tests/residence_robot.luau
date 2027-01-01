--!strict
-- luau studio/npc/tests/residence_robot.luau
local Staff = require("../../services/ReplicatedStorage/DalbitShared/ResidenceStaff")
local Service = require("../../services/ReplicatedStorage/DalbitShared/ResidenceService")
local Plan = require("../../services/ReplicatedStorage/DalbitShared/Residence93Plan")
local Vacuum = require("../../services/ReplicatedStorage/DalbitShared/ResidenceVacuum")
local Round = require("../../services/ReplicatedStorage/DalbitShared/ResidenceVacuumRound")
local Racks = require("../../build/Build/DataCentreKitRacks")
local M = require("../client/DataCentreRobotMotion")
local Motion = require("../client/ResidenceRobotMotion")
local function equal(a: number, b: number): boolean
	return math.abs(a - b) < 1e-5
end
local function same(a: Staff.Pose, b: Staff.Pose): boolean
	return equal(a.u, b.u) and equal(a.v, b.v) and equal(math.cos(a.yaw - b.yaw), 1)
end
assert(Staff.ShoulderX == Racks.TagU and #Staff.rounds == 3, "NARAE shoulder and crew")
local jobs: { [string]: number } = {}
local longest, latest = 0, 0
for _, round in Staff.rounds do
	local last = round.home
	local length = 0
	local previous = round.home
	for j, leg in round.route do
		assert(same(last, leg.a), "discontinuous route " .. round.name)
		last = leg.b
		if leg.task then
			local task = leg.task
			assert(leg.count == 0 and same(leg.a, leg.b), "work from a planted stance")
			assert(same(previous, leg.a), "missed task")
			jobs[task] = (jobs[task] or 0) + 1
			continue
		end
		length += math.sqrt((leg.b.u - leg.a.u) ^ 2 + (leg.b.v - leg.a.v) ^ 2)
		assert(leg.a.u ~= leg.b.u or leg.a.v ~= leg.b.v, "turn in place")
		local startPose = Motion.gait(leg, 0)
		assert(same(startPose, previous), "unjoined corner")
		local stance: { [number]: Staff.Pose } = { [-1] = previous, [1] = previous }
		local steps = leg.count
		for i = 0, steps - 1 do
			local _, planted, start, side, h = Motion.gait(leg, (i + 1e-5) / steps)
			assert(same(stance[side], start) and same(stance[-side], planted), "foot jump")
			assert(equal(h, 0), "heel strike")
			local _, contact, _, raised, lift = Motion.gait(leg, (i + 0.5) / steps)
			assert(side == raised and same(contact, planted) and equal(lift, M.Lift), "sliding stance")
			local _, _, nextFoot = Motion.gait(leg, (i + 1 - 1e-5) / steps)
			stance[side] = nextFoot
		end
		previous = Motion.gait(leg, 1)
		assert(same(stance[1], previous) and same(stance[-1], previous), "both boots down")
		local nextLeg = round.route[j + 1]
		if nextLeg ~= nil and nextLeg.task == nil then
			-- Both samples must be close enough that the curved portion's
			-- acceleration is below the velocity comparison's resolution.
			local dt = 1e-6
			local p = Motion.gait(leg, 1 - dt / leg.time)
			local q = Motion.gait(nextLeg, dt / nextLeg.time)
			local du, dv = previous.u - p.u, previous.v - p.v
			assert(du * (q.u - previous.u) + dv * (q.v - previous.v) > 0, "stopped or reversed at a waypoint")
			assert(equal(du / dt, (q.u - previous.u) / dt) and equal(dv / dt, (q.v - previous.v) / dt), "velocity snap")
		end
	end
	assert(same(last, round.home) and same(previous, round.home), "return to contacts")
	if round.tool == "Dust" then
		assert(
			Staff.Lane > Vacuum.RightExtent + Staff.HalfWidth and Staff.Lane + Staff.HalfWidth < Plan.ringWidth / 2,
			"separate lanes"
		)
		for _, p in Plan.ring do
			local best = math.huge
			for _, leg in round.route do
				best = math.min(best, math.sqrt((leg.b.u - p[1]) ^ 2 + (leg.b.v - p[2]) ^ 2))
			end
			assert(best <= Staff.Lane * math.sqrt(2) + 1e-5, "missed gallery corner")
		end
	end
	longest = math.max(longest, length)
	for _, start in round.starts do
		local finish = start + round.length
		assert(Staff.sample(round, start) == round.route[1], "departure")
		assert(Staff.sample(round, finish + 0.001) == nil, "parked")
		latest = math.max(latest, finish)
	end
	print(round.name, "path metres / seconds", length, round.length)
end
assert(latest <= Service.Cycle - Service.Quiet, "all docked")
assert(jobs.Skim == 4 and jobs.Dust == 4 and jobs.Dial == 3 and jobs.Valve == 2, "physical tasks")

-- Replicated routes can arrive after authored walks have begun. Preparation
-- must leave the active schedule untouched, even with missing native paths.
local visits: { [Staff.Pose]: Staff.Pose } = {}
local prepared = Staff.prepare(function(a, b)
	visits[a] = b
	if b.u > a.u and b.v == a.v then
		return { { u = (a.u + b.u) / 2, v = a.v + Staff.Margin } }
	end
	return nil
end)
local detours = 0
for i, round in Staff.rounds do
	local copy = prepared[i]
	assert(copy.length == round.length and #copy.route == #round.route, "altered work schedule")
	for j, leg in round.route do
		local nextLeg = copy.route[j]
		local length = math.sqrt((leg.b.u - leg.a.u) ^ 2 + (leg.b.v - leg.a.v) ^ 2)
		local eligible = j > 1 and j < #round.route and length >= 4 * Staff.Stride
		assert((visits[leg.a] == leg.b) == eligible, "wrong native query")
		assert(leg.path == nil and nextLeg.a == leg.a and nextLeg.b == leg.b, "mutated drawn leg")
		local path = nextLeg.path
		if path ~= nil then
			detours += 1
			local middle = Motion.gait(nextLeg, 0.5)
			assert(
				same(Motion.gait(nextLeg, 0), (Motion.gait(leg, 0)))
					and same(Motion.gait(nextLeg, 1), (Motion.gait(leg, 1))),
				"native endpoints"
			)
			assert(
				equal(middle.u, (leg.a.u + leg.b.u) / 2) and equal(middle.v, leg.a.v + Staff.Margin),
				"native midpoint"
			)
			assert(path[1].slope > 0 and path[2].slope < 0, "turn direction")
		else
			assert(nextLeg == leg, "unavailable path")
		end
	end
end
assert(detours > 0, "no prepared paths")

-- Keep the paths physically separate regardless of scheduling. Bound each
-- segment by its plan rectangle and test every combination, including turns.
local function distance(a: number, b: number, c: number, d: number): number
	return math.max(0, math.min(a, b) - math.max(c, d), math.min(c, d) - math.max(a, b))
end
local separation = math.huge
for i, round in Staff.rounds do
	for j = i + 1, #Staff.rounds do
		for _, a in round.route do
			for _, b in Staff.rounds[j].route do
				local u = distance(a.a.u, a.b.u, b.a.u, b.b.u)
				local v = distance(a.a.v, a.b.v, b.a.v, b.b.v)
				local d = math.sqrt(u * u + v * v)
				separation = math.min(separation, d)
				assert(d > Motion.clearance(a) + Motion.clearance(b) + M.Lift, "intersecting staff routes")
			end
		end
	end
end
print("Minimum staff path separation across independent phases", separation)

-- Simulate the staggered assignments with every vacuum departure lane.
local function position(round: Staff.Round, now: number): Staff.Pose
	local leg, t = Staff.sample(round, now)
	return if not leg then round.home elseif leg.count == 0 then leg.a else Motion.gait(leg, t)
end
local lanes = math.round((Vacuum.RightExtent + Vacuum.HalfWidth - 2 * Vacuum.Reach) / Vacuum.Pitch) + 1
local machines = {}
for i in Vacuum.Routes do
	table.insert(machines, Round.new(i))
end
local closest, shoe = math.huge, math.huge
local positions: { Staff.Pose } = {}
for i = 0, Service.Cycle * 10 * lanes - 1 do
	local now = i / 10
	for j, round in Staff.rounds do
		positions[j] = position(round, now)
	end
	local a, b = positions[1], positions[2]
	closest = math.min(closest, math.sqrt((a.u - b.u) ^ 2 + (a.v - b.v) ^ 2))
	for _, machine in machines do
		Round.step(machine, now, 0.1)
		local drive = machine.drive
		local route = drive.route
		local c, s = math.cos(route.yaw), math.sin(route.yaw)
		local u, v = route.u + c * drive.x - s * drive.y, route.v + s * drive.x + c * drive.y
		for _, p in positions do
			shoe = math.min(shoe, math.sqrt((u - p.u) ^ 2 + (v - p.v) ^ 2) - Vacuum.Reach)
		end
	end
end
print("Closest east passing distance and clearance to vacuum brush", closest, shoe)
assert(closest - 2 * Staff.Margin > Staff.Width and shoe - Staff.Margin > Staff.Width / 2, "overlapping rounds")
-- Reconstruct the physical tip from the two weld angles and wrist.
local fixtures: { { job: Motion.Task, depth: number, height: number } } = {
	{ job = "Skim", depth = 0.802, height = 0.255 },
	{ job = "Dust", depth = 0.565, height = 0.414 },
	{ job = "Dial", depth = 0.762, height = 1.474 },
	{ job = "Valve", depth = 0.67, height = 0.834 },
}
for _, fixture in fixtures do
	local contacts = 0
	local reach = 0
	for i = 0, 200 do
		local stroke = Motion.work(fixture.job, i / 200, fixture)
		local s, e = stroke.shoulder, stroke.shoulder + stroke.elbow
		local p = e + stroke.wrist
		local d = M.Upper * math.sin(s) + M.Fore * math.sin(e) + stroke.length * math.sin(p)
		local h = M.Shoulder - M.Upper * math.cos(s) - M.Fore * math.cos(e) - stroke.length * math.cos(p)
		assert(equal(h, stroke.height) and equal(d, stroke.depth), `unreachable {fixture.job} {i}`)
		reach = math.max(reach, d)
		if fixture.job == "Dust" or fixture.job == "Skim" then
			if d > fixture.depth then
				if fixture.job == "Dust" then
					assert(h >= fixture.height - 1e-5, "brush below table")
				end
				if h <= fixture.height + 1e-5 then
					contacts += 1
				end
			end
		elseif equal(d, fixture.depth) and equal(h, fixture.height) then
			contacts += 1
		end
	end
	assert(contacts > 0, "missing tool contact " .. fixture.job)
	print(fixture.job, "peak depth / contact samples", reach, contacts)
end
print("PASS NARAE residence rounds, planted boots, tools and returns", longest, Service.Cycle - latest)
