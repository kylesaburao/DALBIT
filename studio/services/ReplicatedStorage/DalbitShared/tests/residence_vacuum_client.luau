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
local service = child(home, "Folder", Service.Root)
local docks = child(service, "Model", Drive.Docks)
local run = child(Mock.game, "RunService", "RunService")
run.Heartbeat = heartbeat
local players = child(Mock.game, "Players", "Players")
local body = child(Mock.workspace, "Model", "Avatar")
local root = child(body, "Part", "Root")
body.PrimaryPart = root
players.GetPlayers = function()
	return { { Character = body } }
end

local M, FLOOR, SCAN = Kit.DataCentre.MetresPerStud, Kit.Residence.GroundY, Kit.ClientGate.Ambient.ScanInterval
local supported, probes = true, 0
local loose: { BasePart } = {}
Mock.workspace.Raycast = function(_, origin, direction, params)
	probes += 1
	assert(params.FilterDescendantsInstances[1] == home and params.RespectCanCollide, "installed support only")
	assert(origin.Y > FLOOR and origin.Y + direction.Y < FLOOR, "support ray crosses the floor")
	return if supported then { Position = v(origin.X, FLOOR, origin.Z) } else nil
end
Mock.workspace.GetPartBoundsInBox = function(_, frame: CFrame, size: Vector3)
	assert(frame.Position.Y - size.Y / 2 > FLOOR, "floor mistaken for obstruction")
	return loose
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
root.CFrame = start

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
assert(probes > 0 and cleaner() == nil, "no appearance under player")
root.CFrame = cf()
tick(SCAN)
local robot = assert(cleaner(), "streamed vacuum")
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
root.CFrame = robot.WorldPivot
local waitHere = robot.WorldPivot
tick(SCAN)
assert(robot.WorldPivot == waitHere, "stops for the returning player")
assert(robot:GetAttribute(Drive.Running) == false, "silent while yielding")
root.CFrame = cf()
tick(SCAN / 2)
assert(robot.WorldPivot.Position ~= waitHere.Position, "root moved before the next scan")

local object = child(Mock.workspace, "Part", "Baggage")
object.Size = v(1, 1, 1)
object.CFrame = robot.WorldPivot
table.insert(loose, object)
local parked = robot.WorldPivot
tick(SCAN)
assert(robot.WorldPivot == parked, "solid obstruction")
table.clear(loose)
tick(SCAN)
assert(robot.WorldPivot ~= parked, "released obstruction")
supported = false
tick(SCAN)
assert(cleaner() == nil, "floor streamed out")
supported = true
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
assert(destroying.listener, "missing unload hook")(0)
assert(heartbeat.listener == nil and cleaner() == nil, "unload releases models and connection")
print("PASS residence vacuum client gates, ground, brush, obstacles and cleanup", count, "parts per machine")
