--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence_robot_paths.luau kit \
--     studio/services/ReplicatedStorage/DalbitShared/ResidenceRobotPaths.luau studio/npc/ResidenceRobotRoutes.server.luau
-- Run the server and two independent readers over a stand-in Path.
-- The engine's navmesh itself needs a Play check.
local kitSource, pathsSource, serverSource = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Frame = require("../../../../build/BuildingFrame")
local Staff = require("../ResidenceStaff")
local Plan = require("../Residence93Plan")
local Vacuum = require("../ResidenceVacuum")
local Kit = Mock.kit(kitSource)
local scale = Kit.DataCentre.MetresPerStud
local floor = Kit.Residence.GroundY
local api = Mock.load("return {v=Vector3.new, status=Enum.PathStatus, action=Enum.PathWaypointAction}", "API", {})
local v = api.v
local publication = Mock.new("ModuleScript")
type PathsApi = typeof(require("../ResidenceRobotPaths"))
local function reader(): PathsApi
	return Mock.load("local script=require('./Publication')\n" .. pathsSource, "ResidenceRobotPaths", {
		ResidenceStaff = Staff,
		ResidenceVacuum = Vacuum,
		Publication = publication,
	})
end

local storage = Mock.new("ReplicatedStorage")
storage.Parent = Mock.game
storage.WaitForChild = function(_, key)
	assert(key == "DalbitShared", "shared module folder")
	return {
		WaitForChild = function(_, name)
			return name
		end,
	}
end
local function world(p: Staff.Pose): Vector3
	local site = Kit.GroundHall
	local x, _, z = Frame.plateVectorToWorld(site, p.u / scale, p.v / scale, 0)
	return v(site.siteX + x, floor, -site.siteY + z)
end
local tolerance = Kit.Detail.JOINT_TOL
local function matches(a: Vector3, b: Vector3): boolean
	return (a - b).Magnitude < tolerance
end

local created, destroyed, calls, retries = 0, 0, 0, 0
local mode = "Walk"
local starts: { { a: Vector3, b: Vector3 } } = {}
local function newPath(cfg: { StandStep: number, WaypointReach: number }, radius: number)
	assert(cfg == Kit.Npc and radius == Staff.HalfWidth / scale, "native walking envelope")
	created += 1
	local points = {}
	local function waypoint(p: Vector3)
		return { Position = p, Action = api.action.Walk }
	end
	return {
		Status = api.status.Success,
		Destroy = function()
			destroyed += 1
		end,
		GetWaypoints = function()
			return points
		end,
		ComputeAsync = function(self, a: Vector3, b: Vector3)
			calls += 1
			if mode == "Error" then
				retries += 1
				error("native query failed")
			end
			if mode == "Walk" then
				for _, s in starts do
					assert(not (matches(a, s.a) and matches(b, s.b)), "repeated search")
					assert(not (matches(a, s.b) and matches(b, s.a)), "repeated return search")
				end
				table.insert(starts, { a = a, b = b })
			end
			local delta = b - a
			local mid = a + delta / 2
			local nudge = delta.Unit * (Staff.Stride / scale / 2)
			points = { waypoint(a), waypoint(a + nudge), waypoint(mid), waypoint(b - nudge), waypoint(b) }
			if mode == "NoPath" then
				self.Status = api.status.NoPath
			elseif mode == "Jump" then
				points[3].Action = api.action.Jump
			elseif mode == "High" then
				points[3] = waypoint(mid + v(0, cfg.StandStep * 2, 0))
			elseif mode == "Short" then
				points[#points] = waypoint(b - delta.Unit * (cfg.WaypointReach * 2))
			elseif mode == "Detour" then
				points[3] = waypoint(mid + v(-delta.Z, 0, delta.X).Unit * (Staff.Width / scale))
			elseif mode == "Backtrack" then
				points[4] = waypoint(a + nudge)
			elseif mode == "Direct" then
				points = { waypoint(a), waypoint(b) }
			elseif delta.Magnitude > 8 * Staff.Stride / scale then
				local offset = v(-delta.Z, 0, delta.X).Unit * (Staff.HalfWidth / (2 * scale))
				points[3] = waypoint(mid + offset)
				table.insert(points, 3, waypoint(a + delta / 4 - offset))
			end
		end,
	}
end

local function run()
	Mock.load(serverSource, "ResidenceRobotRoutes", {
		Kit = Kit,
		ResidenceStaff = Staff,
		ResidenceRobotPaths = reader(),
		NpcWalk = { newPath = newPath },
		NpcPlan = require("../../../../npc/NpcPlan"),
	})
end

local early = reader()
run()
assert(early.provider() == nil and created == 0, "no search on partial builds")
local root, home = Mock.new("Folder"), Mock.new("Model")
root.Name, root.Parent = Kit.WorldRoots.Dalbit, Mock.workspace
home.Name, home.Parent = Kit.Residence.Root, root
run()
assert(created == 1 and destroyed == created, "one path for the complete preparation, then released")
local once = calls
local names = early.Attr
assert(publication:GetAttribute(names.Routed) > 0 and publication:GetAttribute(names.Fallback) == 0, "native results")
assert(
	publication:GetAttribute(names.Routed) + publication:GetAttribute(names.Direct) == once,
	"count each search once"
)
assert(Staff.HalfWidth + Staff.Margin <= Plan.ringWidth / 2 - Staff.Lane, "wall clearance")
for _, client in { early, reader() } do
	local find = assert(client.provider(), "published for both early and late readers")
	local prepared = Staff.prepare(find)
	for i, round in prepared do
		local routed = false
		for j, leg in round.route do
			local original = Staff.rounds[i].route[j]
			assert(leg.a == original.a and leg.b == original.b and leg.time == original.time, "authored anchors")
			if leg.path == nil then
				continue
			end
			routed = true
			local a, b = world(leg.a), world(leg.b)
			local direct, reverse = assert(find(leg.a, leg.b)), assert(find(leg.b, leg.a))
			local previous = a
			local found = false
			for _, span in starts do
				found = found
					or (matches(a, span.a) and matches(b, span.b))
					or (matches(a, span.b) and matches(b, span.a))
			end
			assert(found, "upper GUST mapping")
			for index, p in direct do
				local q = reverse[#direct - index + 1]
				assert(p.u == q.u and p.v == q.v, "return order")
				local nextPoint = world({ u = p.u, v = p.v, yaw = 0 })
				local delta = b - a
				local side = (nextPoint.X - a.X) * delta.Unit.Z - (nextPoint.Z - a.Z) * delta.Unit.X
				assert(math.abs(side) * scale < Staff.Margin, "lane clearance")
				if delta.Magnitude > 8 * Staff.Stride / scale then
					assert(math.abs(side) > tolerance, "lost native bend")
				end
				assert(
					math.min((nextPoint - a).Magnitude, (b - nextPoint).Magnitude) + tolerance
						>= 2 * Staff.Stride / scale,
					"approach spacing"
				)
				assert((nextPoint - previous).Magnitude + tolerance >= Staff.Stride / scale, "no short stride")
				previous = nextPoint
			end
			assert((b - previous).Magnitude + tolerance >= Staff.Stride / scale, "no short final stride")
		end
		assert(routed, "missing native walk for " .. round.name)
	end
end
assert(calls == once and #Mock.warnings == 0, "clients reuse successful paths")
for _, scenario in { "NoPath", "Jump", "High", "Short", "Detour", "Backtrack", "Error", "Direct" } do
	mode = scenario
	Mock.clearWarnings()
	run()
	local find = assert(early.provider(), "empty search still publishes a completed result")
	for _, round in Staff.prepare(find) do
		for _, leg in round.route do
			assert(leg.path == nil, "retained unsuitable path " .. mode)
		end
	end
	assert(#Mock.warnings == (if mode == "Direct" then 0 else 1), "one fallback summary " .. mode)
end
assert(retries == 2 * once and created == destroyed, "retry once on errors and release every path")
print("PASS Residence robot path preparation, native queries per server without retries", once)
