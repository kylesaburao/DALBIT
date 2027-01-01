--!strict
-- One serial native search pass on the complete server floor, independent
-- of streaming, players and the number of rounds. Clients can already walk
-- the authored routes while ComputeAsync yields in this script.
local Storage = game:GetService("ReplicatedStorage")
local NpcWalk = require("./NpcWalk")
local NpcPlan = require("./NpcPlan")
type KitApi = typeof(require(Storage.DalbitShared.Kit))
type PathsApi = typeof(require(Storage.DalbitShared.ResidenceRobotPaths))
type StaffApi = typeof(require(Storage.DalbitShared.ResidenceStaff))
type Pose = typeof(require(Storage.DalbitShared.ResidenceStaff).rounds[1].home)
local MODULE = table.freeze({
	Shared = "DalbitShared",
	Kit = "Kit",
	Paths = "ResidenceRobotPaths",
	Staff = "ResidenceStaff",
})
local folder = Storage:WaitForChild(MODULE.Shared)
local Kit = require(folder:WaitForChild(MODULE.Kit)) :: KitApi
local world = workspace:FindFirstChild(Kit.WorldRoots.Dalbit)
if not Kit.Residence.Enabled or world == nil or world:FindFirstChild(Kit.Residence.Root) == nil then
	return -- the apartment is absent on partial builds
end

local Paths = require(folder:WaitForChild(MODULE.Paths)) :: PathsApi
local Staff = require(folder:WaitForChild(MODULE.Staff)) :: StaffApi
local ORIGIN, SCALE = Paths.origin(Kit), Kit.DataCentre.MetresPerStud
local cfg = Kit.Npc
local path: Path = NpcWalk.newPath(cfg, Staff.HalfWidth / SCALE)
local function floor(p: Pose): Vector3
	return ORIGIN * Vector3.new(p.u / SCALE, 0, -p.v / SCALE)
end

local missed, total = Paths.publish(Kit.Detail.JOINT_TOL * SCALE, function(a, b)
	local start, finish = floor(a), floor(b)
	local ok = pcall(path.ComputeAsync, path, start, finish)
	if not ok then
		ok = pcall(path.ComputeAsync, path, start, finish)
	end
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return nil
	end
	local points = path:GetWaypoints()
	if
		#points < 2
		or not NpcPlan.reached(points[1].Position, start, cfg.WaypointReach, cfg.StandStep)
		or not NpcPlan.reached(points[#points].Position, finish, cfg.WaypointReach, cfg.StandStep)
	then
		return nil
	end
	local route = {}
	for i, point in points do
		local p = ORIGIN:PointToObjectSpace(point.Position)
		if point.Action ~= Enum.PathWaypointAction.Walk or math.abs(p.Y) > cfg.StandStep then
			return nil
		end
		if i > 1 and i < #points then
			table.insert(route, { u = p.X * SCALE, v = -p.Z * SCALE })
		end
	end
	return route
end)
path:Destroy()
if missed > 0 then
	warn(`ResidenceRobotRoutes: using authored legs for {missed}/{total} missing or unsuitable native paths`)
end
