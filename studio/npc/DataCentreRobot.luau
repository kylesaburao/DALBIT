--!strict
-- One atomic Humanoid per inspection station. The server owns only the
-- root, clock offset and cabinet targets. Nearby clients fit the shell.
local Storage = game:GetService("ReplicatedStorage")
local Body = require("./NpcBody")
local StaffPhysics = require("./DataCentreStaffPhysics")
local Stations = require("./DataCentreRobotStations")
type KitApi = typeof(require(game:GetService("ServerStorage").DalbitBuild.Kit))
type Layout = typeof(require(game:GetService("ServerStorage").DalbitBuild.Build.DataCentreLayout))
type Racks = typeof(require(game:GetService("ServerStorage").DalbitBuild.Build.DataCentreKitRacks))
type MotionApi = typeof(require(Storage.DalbitNpcs.DataCentreRobotMotion))
local MODULE = table.freeze({ Npcs = "DalbitNpcs", Motion = "DataCentreRobotMotion" })
local Motion = require(Storage:WaitForChild(MODULE.Npcs):WaitForChild(MODULE.Motion)) :: MotionApi
local Robot = {}

local function stationModel(kit: KitApi, feet: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "OpticalInspector"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	local scale = kit.DataCentre.MetresPerStud
	root.Size = Vector3.one * (Motion.RootSize / scale)
	root.CFrame = feet * CFrame.new(0, Motion.Waist / scale, 0)
	kit.finish(root, kit.Palette.Invisible, { decor = true, CastShadow = false })
	root.Parent = model
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.RequiresNeck = false
	humanoid.AutomaticScalingEnabled = false
	humanoid.EvaluateStateMachine = false
	humanoid.Parent = model
	StaffPhysics.prepare(model)
	return model
end

function Robot.start(
	centre: Instance,
	world: (number, number, number) -> Vector3,
	kit: KitApi,
	plan: Layout,
	racks: Racks
)
	local stations = Stations.make(plan, racks)
	local epoch = workspace:GetServerTimeNow()
	for ordinal, station in stations do
		local feet = Body.facing(world(station.u, station.v, 0), world(station.u, station.middle, 0))
		local model = stationModel(kit, feet)
		model.Name = string.format("%s_%s_%02d", model.Name, racks.id(station.row), station.cabinet)
		model:SetAttribute(Motion.Ordinal, ordinal)
		model:SetAttribute(Motion.Epoch, epoch)
		model:SetAttribute(Motion.Phase, (ordinal - 1) / #stations)
		for i, index in Motion.Drawers do
			local target =
				Motion.target(station.shoulderX, station.v - station.middle, racks.plane(index), racks.drawer(index))
			model:SetAttribute(Motion.Combs[i], Vector3.new(target.x, target.height, target.depth))
		end
		model:AddTag(Motion.Tag)
		model.Parent = centre
	end
end

return table.freeze(Robot)
