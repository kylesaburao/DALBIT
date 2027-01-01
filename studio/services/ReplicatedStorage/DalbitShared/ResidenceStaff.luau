--!strict
-- Apartment staff drawing in upper GUST metres. The boot datum faces +V
-- at yaw zero. Both the fitted joinery and the travelling shells use it.
-- Tests in studio/npc/tests/residence_robot.luau.
local Plan = require("./Residence93Plan")
local Structure = require("./Residence93StructurePlan")
local Service = require("./ResidenceService")

export type Pose = { u: number, v: number, yaw: number }
export type Point = { u: number, v: number }
export type Provider = (Pose, Pose) -> { Point }?
type Station = { u: number, v: number, t: number, slope: number }
type Turn = { u: number, v: number, time: number }
export type Task = "Skim" | "Dust" | "Dial" | "Valve"
export type Segment = {
	a: Pose,
	b: Pose,
	start: number,
	time: number,
	count: number,
	heading: number,
	launch: boolean,
	arrive: boolean,
	into: Turn?,
	out: Turn?,
	task: Task?,
	path: { Station }?,
}
export type Round = { name: string, tool: Task, home: Pose, route: { Segment }, length: number, starts: { number } }

local Staff = {
	ShoulderX = 0.249, -- NARAE yoke to the working arm centre
	Lane = 1.48, -- clockwise side of the walk, outside the vacuum runs
	Contact = 0.139, -- from the waist axis to the back of the power terminal
	Terminal = 1.244,
	Width = 1.32,
	HalfWidth = 0.85 / 2, -- swept shoulder envelope, including the stowed tool
	Stride = 0.3, -- metres per step
	Back = 0.213, -- terminal axis to the outer plane of the walnut panel
}
-- Tightest moving clearance in the fitted apartment is at the garden bank.
Staff.Margin = math.min(0.475, Plan.ringWidth / 2 - Staff.Lane) - Staff.HalfWidth
local HALF = math.pi / 2
local BEAT = 0.36
local function pose(u: number, v: number, yaw: number): Pose
	return { u = u, v = v, yaw = yaw }
end

local function distance(a: Point, b: Point): number
	return math.sqrt((b.u - a.u) ^ 2 + (b.v - a.v) ^ 2)
end

local function angle(d: number): number
	return math.atan2(math.sin(d), math.cos(d))
end

-- The two halves of a quadratic arc share the same position and velocity.
-- Its peak displacement from the straight walks is delta velocity * time / 4.
local function join(a: Segment, b: Segment)
	local u = (b.b.u - b.a.u) / b.time - (a.b.u - a.a.u) / a.time
	local v = (b.b.v - b.a.v) / b.time - (a.b.v - a.a.v) / a.time
	local change = math.sqrt(u * u + v * v)
	if change == 0 then
		return
	end
	local time = math.min(a.time / 2, b.time / 2, 4 * Staff.Margin / change, BEAT)
	local turn = { u = u * time / 4, v = v * time / 4, time = time }
	a.out, b.into = turn, turn
end

-- Each transit has a cruising heading, independent of travel for side
-- steps and backing into a berth. Share the halfway yaw at a corner and
-- leave the whole straight inside each charging bay square to its plate.
local function draw(name: string, tool: Task, home: Pose, starts: { number })
	local route: { Segment } = {}
	local round: Round = { name = name, tool = tool, home = home, route = route, length = 0, starts = starts }
	local last = home
	local function add(to: Pose, steps: number, time: number, task: Task?)
		local previous = route[#route]
		local launch = previous == nil or previous.task ~= nil
		if not launch then
			if task ~= nil then
				previous.arrive = true
			elseif #route > 1 then
				last.yaw += (to.yaw - last.yaw) / 2
			end
		end
		table.insert(route, {
			a = last,
			b = to,
			start = round.length,
			time = time,
			count = steps,
			task = task,
			heading = to.yaw,
			launch = launch,
			arrive = false,
		})
		round.length += time
		last = to
	end
	local function walk(u: number, v: number, yaw: number)
		local to = pose(u, v, last.yaw + angle(yaw - last.yaw))
		local steps = 2 * math.ceil(distance(last, to) / (2 * Staff.Stride))
		add(to, steps, steps * BEAT)
	end
	local function work(task: Task, seconds: number, yaw: number?)
		if yaw ~= nil then
			last.yaw += angle(yaw - last.yaw)
		end
		add(last, 0, seconds, task)
	end
	local function dock(): Round
		walk(home.u, home.v, home.yaw)
		local final = route[#route]
		final.a.yaw = final.heading
		final.arrive = true
		for i = 2, #route do
			if route[i].task == nil and not route[i].launch then
				join(route[i - 1], route[i])
			end
		end
		for i, start in starts do
			local limit = starts[i + 1] or Service.Cycle - Service.Quiet
			assert(start + round.length < limit, "late service return " .. name)
		end
		return round
	end
	return walk, work, dock
end

local function garden(): Round
	-- The blank bay between the ceramic cabinet and the prep portal.
	-- Follow the west bank between the prep wall and the kerb. The
	-- housekeeper has the east walk throughout the pond round.
	local wall = Plan.rooms.Prep.v0 - Plan.typical / 2
	local home = pose(29.44, wall - Staff.Back, math.pi)
	local walk, work, dock = draw("Gardener", "Skim", home, { 10, 186, 335 })
	local cross, bank = 2.18, 37.61
	walk(home.u, cross, home.yaw)
	walk(bank, cross, -HALF)
	walk(bank, 7.96, 0)
	for i, u in { 43.21, 42.61, 42.01, 41.41 } do
		walk(u - Staff.ShoulderX, 7.96, if i == 1 then -HALF else math.pi)
		work("Skim", 10, math.pi)
	end
	walk(bank, 7.96, HALF)
	walk(bank, cross, math.pi)
	walk(home.u, cross, HALF)
	return dock()
end

local function plant(): Round
	-- Use the equipment wall inside the dry return. Approach the open
	-- maintenance arch squarely and leave the filter bank on the left.
	local wall = Plan.rooms.Plant.u1 - Plan.typical / 2
	local home = pose(wall - Staff.Back, 3.71, HALF)
	local walk, work, dock = draw("Technician", "Dial", home, { 90, 259, 408 })
	local aisle = -56.95
	walk(Structure.riser.u, home.v, home.yaw)
	walk(Structure.riser.u, 2.12, math.pi)
	for _, v in { 1.89, -0.19, -2.27 } do
		walk(aisle, v + Staff.ShoulderX, HALF)
		work("Dial", 6)
	end
	local v = Structure.riser.v + 0.88
	walk(aisle, v, HALF)
	for _, x in { -0.315, 0.315 } do
		walk(Structure.riser.u + x - Staff.ShoulderX, v, math.pi)
		work("Valve", 5)
	end
	walk(Structure.riser.u, home.v, 0)
	return dock()
end

-- Intersection of successive parallels to the finished circulation line.
-- The mitre keeps the right-hand lane continuous through the chamfers.
local function corners(): { Pose }
	local ring = Plan.ring
	local normals: { { number } } = {}
	for i, a in ring do
		local b = ring[i % #ring + 1]
		local x, y = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(x * x + y * y)
		normals[i] = { y / len, -x / len }
	end
	local result: { Pose } = {}
	for i, p in ring do
		local a, b = normals[(i - 2) % #ring + 1], normals[i]
		local d = Staff.Lane / (1 + a[1] * b[1] + a[2] * b[2])
		result[i] = pose(p[1] + (a[1] + b[1]) * d, p[2] + (a[2] + b[2]) * d, math.atan2(b[2], b[1]))
	end
	return result
end

local function gallery(): Round
	local wall = Plan.rooms.StudioA.v0 - Plan.typical / 2
	local home = pose(-33.9, wall - Staff.Back, math.pi)
	local walk, work, dock = draw("Housekeeper", "Dust", home, { 23 })
	local route = corners()
	local north = route[1]
	walk(home.u, north.v, home.yaw)
	for _, x in { -12.86, -7.22, 6.05, 11.42 } do
		local u = x - Staff.ShoulderX
		walk(u, north.v, north.yaw)
		walk(u, 22.05, math.pi)
		work("Dust", 8)
		walk(u, north.v, math.pi)
	end
	for i = 2, #route do
		local corner = route[i]
		walk(corner.u, corner.v, route[i - 1].yaw)
	end
	local west = route[#route].yaw
	walk(north.u, north.v, west)
	walk(home.u, north.v, west)
	walk(home.u, 24.9, west)
	return dock()
end

Staff.rounds = table.freeze({ garden(), gallery(), plant() })

-- Travel at the scheduled rate along the lane. Ease the lateral offset
-- through native stations only between the two corner arcs so their
-- clearances never add. Slope is transverse travel per metre forward.
local function path(leg: Segment, points: { Point }): { Station }
	local a, b = leg.a, leg.b
	local length = distance(a, b)
	local du, dv = (b.u - a.u) / length, (b.v - a.v) / length
	local start = if leg.into ~= nil then leg.into.time / leg.time else 0
	local finish = if leg.out ~= nil then 1 - leg.out.time / leg.time else 1
	local stations = { { u = 0, v = 0, t = start, slope = 0 } }
	local lateral = 0
	for i = 1, #points + 1 do
		local p = points[i]
		local t, offset = finish, 0
		if p ~= nil then
			local u, v = p.u - a.u, p.v - a.v
			t = (u * du + v * dv) / length
			offset = v * du - u * dv
		end
		local prev = stations[i]
		prev.slope = (offset - lateral) / ((t - prev.t) * length)
		stations[i + 1] = { u = -dv * offset, v = du * offset, t = t, slope = 0 }
		lateral = offset
	end
	return stations
end

-- The server visits the same eligible legs to prepare the routes that the
-- client reads. Leave the two straight docking legs and small steps alone.
function Staff.prepare(provider: Provider): { Round }
	local rounds: { Round } = {}
	for i, round in Staff.rounds do
		local copy = table.clone(round)
		copy.route = table.clone(round.route)
		rounds[i] = copy
		for j = 2, #round.route - 1 do
			local leg = round.route[j]
			if leg.task ~= nil or distance(leg.a, leg.b) < 4 * Staff.Stride then
				continue
			end
			local points = provider(leg.a, leg.b)
			if points ~= nil and #points > 0 then
				local walk = table.clone(leg)
				walk.path = path(leg, points)
				copy.route[j] = walk
			end
		end
	end
	return rounds
end

-- Resolve from server time even after streaming out. At rest the foot and
-- contact positions are identical to the endpoints of the two dock legs.
function Staff.sample(round: Round, now: number): (Segment?, number)
	local phase = Service.clock(now)
	for _, start in round.starts do
		local elapsed = phase - start
		if elapsed >= 0 and elapsed < round.length then
			for _, leg in round.route do
				if elapsed < leg.start + leg.time then
					return leg, (elapsed - leg.start) / leg.time
				end
			end
		end
	end
	return nil, 0
end

return table.freeze(Staff)
