--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence_vacuum_client.luau kit \
--     studio/services/ReplicatedStorage/DalbitShared/ResidenceVacuumModel.luau \
--     studio/services/ReplicatedStorage/DalbitShared/ResidenceVacuumClient.client.luau
-- Run the real client against a streamed-floor fixture. Record pivot targets,
-- including the independently driven brush. No Roblox physics are simulated.
local kitSource, modelSource, clientSource = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Frame = require("../../../../build/BuildingFrame")
local Drive = require("../ResidenceVacuum")
local Round = require("../ResidenceVacuumRound")
local Service = require("../ResidenceService")
local Kit = Mock.kit(kitSource)
local axes = Mock.load("return {cf=CFrame.new,v=Vector3.new}", "Axes", {})
local cf, v = axes.cf, axes.v
local function signal()
	local s: { listener: ((number) -> ())?, Connect: any } = { Connect = nil }
	s.Connect = function(_, f)
		s.listener = f
		return {
			Disconnect = function()
				s.listener = nil
			end,
		}
	end
	return s
end
local heartbeat, destroying = signal(), signal()
local now = Service.Cycle - Service.Quiet
Mock.workspace.GetServerTimeNow = function()
	return now
end
local function tick(dt: number)
	assert(heartbeat.listener, "missing heartbeat")(dt)
end
local function child(parent: Instance, class: string, name: string)
	local object = Mock.new(class)
	object.Name, object.Parent = name, parent
	return object
end

local world = child(Mock.workspace, "Folder", Kit.WorldRoots.Dalbit)
local home = child(world, "Folder", Kit.Residence.Root)
local structure = child(home, "Folder", Drive.Frame)
local floor = child(structure, "Model", Drive.Floor)
local service = child(home, "Folder", Service.Root)
local docks = child(service, "Model", Drive.Docks)
local run = child(Mock.game, "RunService", "RunService")
run.Heartbeat = heartbeat
local players = child(Mock.game, "Players", "Players")
local body = child(Mock.workspace, "Model", "Avatar")
local root = child(body, "Part", "Root")
body.PrimaryPart = root
local scans = 0
players.GetPlayers = function()
	scans += 1
	return { { Character = body } }
end

local M, FLOOR, SCAN = Kit.DataCentre.MetresPerStud, Kit.Residence.GroundY, Kit.ClientGate.Ambient.ScanInterval
local supported, probes = true, 0
local object = child(home, "Part", "Baggage")
object.Size = v(1, 1, 1)
Mock.workspace.Raycast = function(_, origin, direction, params)
	probes += 1
	local include = params.FilterDescendantsInstances
	assert(#include == 1 and include[1] == floor and params.RespectCanCollide, "probe only the installed floor")
	assert(origin.Y > FLOOR and origin.Y + direction.Y < FLOOR, "support ray crosses the floor")
	return if supported then { Position = v(origin.X, FLOOR, origin.Z) } else nil
end
Mock.workspace.GetPartBoundsInBox = function()
	scans += 1
	return { object }
end

local path = Drive.Routes[1]
local site = Kit.GroundHall
local function at(u: number, north: number)
	local x, _, z = Frame.plateVectorToWorld(site, u / M, north / M, 0)
	return cf(site.siteX + x, FLOOR, -site.siteY + z)
end
local start = at(path.u + path.dock.x, path.v + path.dock.y)
local camera = { CFrame = cf() }
Mock.workspace.CurrentCamera = camera
root.CFrame, object.CFrame = start, start

local model = Mock.load(modelSource, "ResidenceVacuumModel", { Kit = Kit, ResidenceVacuum = Drive })
local prelude = [[
local script = require("./Client")
getmetatable(workspace).PivotTo = function(m, target)
	m.WorldPivot = target
end
]]
Mock.load(prelude .. clientSource, "ResidenceVacuumClient", {
	Client = { Destroying = destroying },
	Kit = Kit,
	Scope = require("../Scope"),
	ProximityGate = require("../ProximityGate"),
	ResidenceVacuum = Drive,
	ResidenceVacuumRound = Round,
	ResidenceService = Service,
	ResidenceVacuumModel = model,
})

local function cleaner(): Model?
	return Mock.workspace:FindFirstChild("Vacuum_" .. path.name)
end

tick(SCAN)
assert(probes == 0 and cleaner() == nil, "no work at street level")
camera.CFrame = start
tick(SCAN)
assert(probes == 0 and cleaner() == nil, "parked without a fitted charger")
child(docks, "Model", path.name)
tick(SCAN)
assert(probes > 0, "fitted charger over streamed floor")
local robot = assert(cleaner(), "occupied dock still shows the vacuum")
assert(robot:HasTag(Drive.Tag) and robot:GetAttribute(Drive.Running) == false, "quiet dock")
local brush = robot:FindFirstChild("EdgeBrush")
assert(brush and brush:IsA("Model"), "side brush")
local count = 0
for _, p in robot:GetDescendants() do
	if p:IsA("BasePart") then
		assert(p.Anchored and not p.CanCollide and not p.CanTouch and p.CanQuery == false, p.Name)
		count += 1
	end
end
local first, rotor = robot.WorldPivot, brush.WorldPivot
assert((first.Position - start.Position).Magnitude <= Kit.Detail.JOINT_TOL, "upper GUST dock coordinates")
tick(SCAN)
assert(robot.WorldPivot == first and brush.WorldPivot == rotor, "no movement while charging")
now = Service.Cycle
tick(SCAN)
local expected = at(path.u + path.dock.x, path.v + path.dock.y - Drive.Speed * SCAN)
assert((robot.WorldPivot.Position - expected.Position).Magnitude <= Kit.Detail.JOINT_TOL, "grounded departure")
assert(robot:GetAttribute(Drive.Running) == true, "drive state while running")
assert(robot.WorldPivot.Position ~= first.Position and brush.WorldPivot.RightVector ~= rotor.RightVector, "sweeping")
-- Keep the player and a solid directly over the moving cleaner.
root.CFrame, object.CFrame = robot.WorldPivot, robot.WorldPivot
now += SCAN
tick(SCAN)
local nextPoint = at(path.u + path.dock.x, path.v + path.dock.y - 2 * Drive.Speed * SCAN)
assert((robot.WorldPivot.Position - nextPoint.Position).Magnitude <= Kit.Detail.JOINT_TOL, "uninterrupted departure")
assert(robot:GetAttribute(Drive.Running) == true, "motor while passing through")

supported = false
tick(SCAN)
assert(cleaner() == nil, "floor beneath the machine streamed out")
floor.Parent = nil
supported = true
tick(SCAN)
assert(cleaner() == nil, "floor model streamed out")
floor.Parent = structure
tick(SCAN)
assert(cleaner() ~= nil, "floor returned")
camera.CFrame = cf()
tick(SCAN)
assert(cleaner() == nil, "sleep while distant")
now += Service.Cycle - Service.Quiet
camera.CFrame = start
tick(SCAN)
local idle = assert(cleaner(), "wake when near")
assert((idle.WorldPivot.Position - start.Position).Magnitude < Kit.Detail.JOINT_TOL, "offscreen rest")
assert(idle:GetAttribute(Drive.Running) == false, "no stale motor")
-- Follow one full round through lane changes and docking with both
-- occupants present. The clock and route alone determine each pose.
local scheduled = Round.new(1)
local cycle = Service.Cycle * 2
for i = 0, math.floor((Service.Cycle - Service.Quiet) / SCAN) do
	now = cycle + i * SCAN
	local previous = idle.WorldPivot
	camera.CFrame, root.CFrame, object.CFrame = previous, previous, previous
	local moving = Round.step(scheduled, now, SCAN)
	tick(SCAN)
	local s = scheduled.drive
	local target = at(path.u + s.x, path.v + s.y)
	assert(cleaner() == idle, "lost occupied cleaner during " .. scheduled.phase)
	assert(idle:GetAttribute(Drive.Running) == moving, "motor during " .. scheduled.phase)
	assert((idle.WorldPivot.Position - target.Position).Magnitude <= Kit.Detail.JOINT_TOL, scheduled.phase)
end
-- Leave the cleaner out on its pass, then return with too little time
-- to get from that stale position to the charger before quiet hours.
cycle += Service.Cycle
local leave = 80 -- LibraryWalk camera departure in the late-return reproduction
for i = 0, math.floor(leave / SCAN) do
	now = cycle + i * SCAN
	camera.CFrame = idle.WorldPivot
	tick(SCAN)
end
local away = idle.WorldPivot
assert(idle:GetAttribute(Drive.Running) == true and away.Position ~= start.Position, "left on a pass")
camera.CFrame = cf()
tick(SCAN)
assert(cleaner() == nil, "left camera range")
camera.CFrame = away
now = cycle + Service.Cycle - Service.Quiet - SCAN
tick(SCAN)
local returned = assert(cleaner(), "late re-entry")
assert((returned.WorldPivot.Position - start.Position).Magnitude <= Kit.Detail.JOINT_TOL, "late return missed dock")
now += SCAN
tick(SCAN)
assert(returned:GetAttribute(Drive.Running) == false, "quiet after re-entry")
assert(scans == 0, "vacuum queried players or obstructions")
assert(destroying.listener, "missing unload hook")(0)
assert(heartbeat.listener == nil and cleaner() == nil, "unload releases models and connection")
print("PASS residence vacuum client gates, ground, brush, pass-through and cleanup", count, "parts per machine")
