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
type Station = { u: number, v: number, t: number, bend: number }
export type Task = "Skim" | "Dust" | "Dial" | "Valve"
export type Segment = {
	a: Pose,
	b: Pose,
	start: number,
	time: number,
	count: number,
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

local function draw(name: string, tool: Task, home: Pose, starts: { number })
	local route: { Segment } = {}
	local round: Round = { name = name, tool = tool, home = home, route = route, length = 0, starts = starts }
	local last = home
	local function add(to: Pose, steps: number, time: number, task: Task?)
		table.insert(route, { a = last, b = to, start = round.length, time = time, count = steps, task = task })
		round.length += time
		last = to
	end
	local function turn(yaw: number)
		local d = yaw - last.yaw
		d = math.atan2(math.sin(d), math.cos(d))
		if math.abs(d) > 0.001 then
			local steps = 2 * math.ceil(math.abs(d) / HALF * 2)
			add(pose(last.u, last.v, last.yaw + d), steps, steps * BEAT * 0.8)
		end
	end
	local function walk(u: number, v: number)
		local length = math.sqrt((u - last.u) ^ 2 + (v - last.v) ^ 2)
		local steps = 2 * math.ceil(length / (2 * Staff.Stride))
		if steps > 0 then
			add(pose(u, v, last.yaw), steps, steps * BEAT)
		end
	end
	local function work(task: Task, seconds: number)
		add(last, 0, seconds, task)
	end
	local function dock(): Round
		turn(home.yaw)
		walk(home.u, home.v)
		for i, start in starts do
			local limit = starts[i + 1] or Service.Cycle - Service.Quiet
			assert(start + round.length < limit, "late service return " .. name)
		end
		return round
	end
	return walk, turn, work, dock
end

local function garden(): Round
	-- The blank bay between the ceramic cabinet and the prep portal.
	-- Follow the west bank between the prep wall and the kerb. The
	-- housekeeper has the east walk throughout the pond round.
	local wall = Plan.rooms.Prep.v0 - Plan.typical / 2
	local home = pose(29.44, wall - Staff.Back, math.pi)
	local walk, turn, work, dock = draw("Gardener", "Skim", home, { 10, 186, 335 })
	local cross, bank = 2.18, 37.61
	walk(home.u, cross)
	turn(-HALF)
	walk(bank, cross)
	turn(0)
	walk(bank, 7.96)
	turn(-HALF)
	walk(43.36, 7.96)
	turn(math.pi)
	for _, u in { 43.21, 42.61, 42.01, 41.41 } do
		walk(u - Staff.ShoulderX, 7.96)
		work("Skim", 10)
	end
	turn(HALF)
	walk(bank, 7.96)
	turn(math.pi)
	walk(bank, cross)
	turn(HALF)
	walk(home.u, cross)
	return dock()
end

local function plant(): Round
	-- Use the equipment wall inside the dry return. Approach the open
	-- maintenance arch squarely and leave the filter bank on the left.
	local wall = Plan.rooms.Plant.u1 - Plan.typical / 2
	local home = pose(wall - Staff.Back, 3.71, HALF)
	local walk, turn, work, dock = draw("Technician", "Dial", home, { 90, 259, 408 })
	local aisle = -56.95
	walk(Structure.riser.u, home.v)
	turn(math.pi)
	walk(Structure.riser.u, 2.12)
	turn(HALF)
	walk(aisle, 2.12)
	for _, v in { 1.89, -0.19, -2.27 } do
		walk(aisle, v + Staff.ShoulderX)
		work("Dial", 6)
	end
	local v = Structure.riser.v + 0.88
	walk(aisle, v)
	turn(math.pi)
	for _, x in { -0.315, 0.315 } do
		walk(Structure.riser.u + x - Staff.ShoulderX, v)
		work("Valve", 5)
	end
	turn(0)
	walk(Structure.riser.u, home.v)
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
	local walk, turn, work, dock = draw("Housekeeper", "Dust", home, { 23 })
	local route = corners()
	local north = route[1]
	walk(home.u, north.v)
	turn(north.yaw)
	for _, x in { -12.86, -7.22, 6.05, 11.42 } do
		local u = x - Staff.ShoulderX
		walk(u, north.v)
		turn(math.pi)
		walk(u, 22.05)
		work("Dust", 8)
		walk(u, north.v)
		turn(north.yaw)
	end
	for i = 2, #route do
		local corner = route[i]
		walk(corner.u, corner.v)
		turn(corner.yaw)
	end
	walk(north.u, north.v)
	walk(home.u, north.v)
	walk(home.u, 24.9)
	return dock()
end

Staff.rounds = table.freeze({ garden(), gallery(), plant() })

-- The provider supplies qualified intermediate floor points only. Preserve
-- the agreed endpoints and distribute each walk's time by travelled distance.
-- A bend is the signed departure of an edge from the drawn heading.
local function path(a: Pose, b: Pose, points: { Point }): { Station }
	local stations = { { u = a.u, v = a.v, t = 0, bend = 0 } }
	local axis = math.atan2(b.v - a.v, b.u - a.u)
	local total = 0
	for i = 1, #points + 1 do
		local p = if i <= #points then points[i] else b
		local prev = stations[i]
		total += distance(prev, p)
		local angle = math.atan2(p.v - prev.v, p.u - prev.u) - axis
		prev.bend = math.atan2(math.sin(angle), math.cos(angle))
		stations[i + 1] = { u = p.u, v = p.v, t = total, bend = 0 }
	end
	for _, p in stations do
		p.t /= total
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
			if leg.task ~= nil or distance(leg.a, leg.b) < 2 * Staff.Stride then
				continue
			end
			local points = provider(leg.a, leg.b)
			if points ~= nil and #points > 0 then
				local walk = table.clone(leg)
				walk.path = path(leg.a, leg.b, points)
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
