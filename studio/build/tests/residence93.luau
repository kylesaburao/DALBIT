--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93.luau kit \
--     studio/build/Build/Facade.luau studio/build/Build/Common.luau \
--     studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/Residence93Relief.luau \
--     studio/build/Build/Surfaces.luau studio/build/Build/ResidenceFrame.luau \
--     studio/build/Build/Walls.luau studio/build/Build/ResidenceCore.luau \
--     studio/build/Build/ResidenceShellSkin.luau studio/build/Build/ResidenceWalls.luau \
--     studio/build/Build/ResidenceShell.luau studio/build/Build/ResidenceSteps.luau \
--     studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidenceArtCities.luau \
--     studio/build/Build/ResidenceArtFigures.luau studio/build/Build/ResidenceArtTrees.luau \
--     studio/build/Build/ResidenceArt.luau studio/build/Build/ResidencePlumbing.luau \
--     studio/build/Build/ResidenceServicesWellness.luau studio/build/Build/ResidenceServices.luau \
--     studio/build/Build/ResidenceSocialDecor.luau studio/build/Build/ResidenceUtility.luau \
--     studio/build/Build/ResidenceCeilings.luau studio/build/Build/ResidenceLights.luau \
--     studio/build/Build/ResidenceGallery.luau studio/build/Build/ResidenceFacade.luau \
--     studio/build/Build/Residence93FitoutSurvey.luau studio/build/Build/Residence93Architecture.luau \
--     studio/build/Build/Residence93.luau studio/build/Build/Residence93Doors.luau \
--     studio/build/Build/Residence93StructureBasins.luau studio/build/Build/Residence93Structure.luau \
--     studio/build/Build/Residence93Finishes.luau studio/build/Build/Residence93SuitesFit.luau \
--     studio/build/Build/Residence93EastDetails.luau studio/build/Build/Residence93EastCabinets.luau \
--     studio/build/Build/Residence93SuitesDetails.luau studio/build/Build/Residence93Bath.luau \
--     studio/build/Build/Residence93SuitesDrapery.luau studio/build/Build/Residence93SuitesWest.luau \
--     studio/build/Build/Residence93Laundry.luau \
--     studio/build/Build/Residence93SuitesPrimary.luau studio/build/Build/Residence93Suites.luau \
--     studio/build/Build/Residence93SouthFit.luau studio/build/Build/Residence93SouthBar.luau \
--     studio/build/Build/Residence93SouthDeck.luau studio/build/Build/Residence93SouthListening.luau \
--     studio/build/Build/Residence93SouthWest.luau studio/build/Build/Residence93SouthSalon.luau \
--     studio/build/Build/Residence93South.luau studio/build/Build/Residence93WellnessKit.luau \
--     studio/build/Build/Residence93WellnessGym.luau studio/build/Build/Residence93WellnessPools.luau \
--     studio/build/Build/Residence93WellnessDeck.luau studio/build/Build/Residence93Wellness.luau \
--     studio/build/Build/Residence93EastCollection.luau studio/build/Build/Residence93EastHall.luau \
--     studio/build/Build/Residence93EastKitchen.luau studio/build/Build/Residence93EastSocial.luau \
--     studio/build/Build/Residence93EastGarden.luau studio/build/Build/Residence93EastLibrary.luau \
--     studio/build/Build/Residence93East.luau studio/build/Build/Residence93FitoutSwap.luau \
--     studio/build/Build/Residence93Exhibition.luau studio/build/Build/Residence93Fitout.luau \
--     studio/build/Build/Residence93Receiving.luau studio/build/Build/Residence93DetailSwap.luau \
--     studio/build/BuildingFrame.luau studio/build/Build/OnFrame.luau \
--     studio/build/Build/Residence93Sheers.luau \
--     studio/build/Build/Residence93CraftKit.luau studio/build/Build/Residence93CraftSuites.luau \
--     studio/build/Build/Residence93Privacy.luau \
--     studio/build/Build/Residence93FernSwap.luau \
--     studio/build/Build/Residence93DoorMarkers.luau \
--     studio/build/Build/Residence93VacuumDocks.luau studio/build/Build/Residence93Service.luau \
--     studio/build/Build/Residence93LaundrySwap.luau \
--     studio/build/Build/Residence93CraftEast.luau studio/build/Build/Residence93CraftSouth.luau \
--     studio/build/Build/Residence93PoseJournal.luau \
--     studio/build/Build/Residence93SeatKeys.luau \
--     studio/build/Build/Residence93Theatre.luau \
--     studio/build/Build/Residence93CraftSpa.luau studio/build/Build/Residence93CraftGallery.luau \
--     studio/build/Build/Residence93Craft.luau studio/build/Build/Residence93HallRiver.luau \
--     studio/build/Build/Residence93HallArt.luau studio/build/Build/Residence93ShoeBench.luau \
--     studio/build/Build/Residence93PoolSeats.luau \
--     studio/build/Build/Residence93PoolEdge.luau \
--     studio/build/Build/Residence93HallSwap.luau studio/build/Build/Residence93BedroomSwap.luau \
--     studio/build/Build/Residence93HearthMove.luau \
--     studio/build/Build/Residence93NightLights.luau \
--     studio/build/Build/Residence93SalonSwap.luau \
--     studio/build/Build/Residence93StudioSwap.luau \
--     studio/build/Build/Residence.luau

-- Build every owner together in construction coordinates.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form, operations = require("./residence_form_fixture").load(formSrc, N)
local modules: { [string]: unknown } = {
	["../Kit"] = Kit,
	["../KitForward"] = {
		shared = function(name: string)
			return name
		end,
	},
	ResidenceVacuum = require("../../services/ReplicatedStorage/DalbitShared/ResidenceVacuum"),
	ResidenceStaff = require("../../services/ReplicatedStorage/DalbitShared/ResidenceStaff"),
	ResidenceService = require("../../services/ReplicatedStorage/DalbitShared/ResidenceService"),
	["../BuildNames"] = require("../BuildNames"),
	["../Snapshot"] = require("../Snapshot"),
	Kit = Kit,
	BuildNames = require("../BuildNames"),
	Residence93Reel = require("../Build/Residence93Reel"),
	ResidenceNative = N,
	Residence93Form = Form,
	Residence93StructurePlan = require("../Build/Residence93StructurePlan"),
	ResidenceRooms = require("../Build/ResidenceRooms"),
	ResidenceShellPlan = require("../Build/ResidenceShellPlan"),
	ResidenceWallsPlan = require("../Build/ResidenceWallsPlan"),
	ResidenceArtFiguresPlan = require("../Build/ResidenceArtFiguresPlan"),
	ResidenceArtCitiesPlan = require("../Build/ResidenceArtCitiesPlan"),
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidenceUtilityPlan = require("../Build/ResidenceUtilityPlan"),
	ResidenceCeilingsPlan = require("../Build/ResidenceCeilingsPlan"),
	ResidenceSocialPlan = require("../Build/ResidenceSocialPlan"),
	ResidencePrivatePlan = require("../Build/ResidencePrivatePlan"),
	ResidenceLightPlan = require("../Build/ResidenceLightPlan"),
	ResidenceGalleryPlan = require("../Build/ResidenceGalleryPlan"),
	ResidenceGalleryEdition = require("../Build/ResidenceGalleryEdition"),
	ResidenceFacadePlan = require("../Build/ResidenceFacadePlan"),
	["../ResidenceDoor"] = require("../ResidenceDoor"),
	Residence93Plan = require("../Build/Residence93Plan"),
	ResidenceDoorsPlan = require("../Build/ResidenceDoorsPlan"),
	Residence93Names = require("../Build/Residence93Names"),
	Residence93FinishesPlan = require("../Build/Residence93FinishesPlan"),
	Residence93FinishesCeiling = require("../Build/Residence93FinishesCeiling"),
	Residence93FinishesCut = require("../Build/Residence93FinishesCut"),
}
local sources = { select(7, ...) }
for index, name in
	{
		"Residence93Relief",
		"Surfaces",
		"ResidenceFrame",
		"Walls",
		"ResidenceCore",
		"ResidenceShellSkin",
		"ResidenceWalls",
		"ResidenceShell",
		"ResidenceSteps",
		"ResidenceFurniture",
		"ResidenceArtCities",
		"ResidenceArtFigures",
		"ResidenceArtTrees",
		"ResidenceArt",
		"ResidencePlumbing",
		"ResidenceServicesWellness",
		"ResidenceServices",
		"ResidenceSocialDecor",
		"ResidenceUtility",
		"ResidenceCeilings",
		"ResidenceLights",
		"ResidenceGallery",
		"ResidenceFacade",
		"Residence93FitoutSurvey",
		"Residence93Architecture",
		"Residence93",
		"Residence93Doors",
		"Residence93StructureBasins",
		"Residence93Structure",
		"Residence93Finishes",
		"Residence93SuitesFit",
		"Residence93EastDetails",
		"Residence93EastCabinets",
		"Residence93SuitesDetails",
		"Residence93Bath",
		"Residence93SuitesDrapery",
		"Residence93SuitesWest",
		"Residence93Laundry",
		"Residence93SuitesPrimary",
		"Residence93Suites",
		"Residence93SouthFit",
		"Residence93SouthBar",
		"Residence93SouthDeck",
		"Residence93SouthListening",
		"Residence93SouthWest",
		"Residence93SouthSalon",
		"Residence93South",
		"Residence93WellnessKit",
		"Residence93WellnessGym",
		"Residence93WellnessPools",
		"Residence93WellnessDeck",
		"Residence93Wellness",
		"Residence93EastCollection",
		"Residence93EastHall",
		"Residence93EastKitchen",
		"Residence93EastSocial",
		"Residence93EastGarden",
		"Residence93EastLibrary",
		"Residence93East",
		"Residence93FitoutSwap",
		"Residence93Exhibition",
		"Residence93Fitout",
		"Residence93Receiving",
		"Residence93DetailSwap",
		"../BuildingFrame",
		"OnFrame",
		"Residence93Sheers",
		"Residence93CraftKit",
		"Residence93CraftSuites",
		"Residence93Privacy",
		"Residence93FernSwap",
		"Residence93DoorMarkers",
		"Residence93VacuumDocks",
		"Residence93Service",
		"Residence93LaundrySwap",
		"Residence93CraftEast",
		"Residence93CraftSouth",
		"Residence93PoseJournal",
		"Residence93SeatKeys",
		"Residence93Theatre",
		"Residence93CraftSpa",
		"Residence93CraftGallery",
		"Residence93Craft",
		"Residence93HallRiver",
		"Residence93HallArt",
		"Residence93ShoeBench",
		"Residence93PoolSeats",
		"Residence93PoolEdge",
		"Residence93HallSwap",
		"Residence93BedroomSwap",
		"Residence93HearthMove",
		"Residence93NightLights",
		"Residence93SalonSwap",
		"Residence93StudioSwap",
		"Residence",
	}
do
	modules[name] = Mock.load(sources[index], name, modules)
end

-- seoul_mock keeps only the centres of fromMatrix and lookAt frames.
-- Keep their column vectors for the actual mitres, pipes and rake rails.
local env = Mock.load("return {cf=CFrame,v=Vector3}", "types", {})
local function cross(a: Vector3, b: Vector3): Vector3
	return env.v.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end
local function frame(pos: Vector3, right: Vector3, up: Vector3, back: Vector3?): CFrame
	local z = back or cross(right, up).Unit
	local value = env.cf.new(pos)
	value.R = { right.X, up.X, z.X, right.Y, up.Y, z.Y, right.Z, up.Z, z.Z }
	return value
end
local function facing(pos: Vector3, target: Vector3, up: Vector3?): CFrame
	local back = (pos - target).Unit
	local side = cross(up or env.v.yAxis, back)
	local right = if side.Magnitude == 0 then env.v.xAxis else side.Unit
	return frame(pos, right, cross(back, right), back)
end
local Residence = modules.Residence :: typeof(require("../Build/Residence"))
local Survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
local Furniture = modules.ResidenceFurniture :: typeof(require("../Build/ResidenceFurniture"))

-- Successful surveys need no paths. A bad anchor or lock still names the offending part.
do
	local folder, part = Mock.new("Folder"), Mock.new("Part")
	part.Anchored = true
	part.Parent = folder
	local path, reads = part:GetFullName(), 0
	rawset(part, "GetFullName", function()
		reads += 1
		return path
	end)
	assert(Survey.inventory(folder) == 1 and reads == 0, "valid part path requested")
	local function rejected()
		local ok, reason = pcall(Survey.inventory, folder)
		assert(
			not ok and string.find(tostring(reason), "Residence93: anchor/lock " .. path, 1, true),
			"missing part path"
		)
	end
	part.Anchored = false
	rejected()
	part.Anchored, part.Locked = true, true
	rejected()
end

local stage = Mock.new("Folder")
local look, matrix = env.cf.lookAt, env.cf.fromMatrix
env.cf.lookAt, env.cf.fromMatrix = facing, frame
local root = Residence.build(stage)
env.cf.lookAt, env.cf.fromMatrix = look, matrix
assert(root.Parent == stage and #stage:GetChildren() == 1 and root.Name == Kit.Residence.Root, "residence only")
local fitout = assert(root:FindFirstChild(Survey.names.group))
local cuts, unions, planters, leaves = 0, 0, 0, 0
local TREE = Furniture.fitted.tree
for _, operation in operations do
	if operation.output.Name == TREE.leaf then
		if operation.subtract then
			cuts += 1
		else
			unions += 1
		end
	end
end
local function report(group: Instance)
	local parts, locks, seats, lights = Survey.inventory(group)
	print(group.Name, parts, locks, seats, lights)
end
print("Residence93 group / parts / locks / seats / lights")
for _, group in root:GetChildren() do
	report(group)
end
for _, group in fitout:GetChildren() do
	report(group)
end
report(root)
local forecast = require("../Snapshot").rows(root, false)
print(forecast:match("%(total%) count %d+ checksum %d+"))
local parts, _, _, lights = Survey.inventory(root)
assert(tonumber(forecast:match("%(total%) count (%d+) checksum %d+\n$")) == parts + lights, "snapshot coverage")
for _, item in root:GetDescendants() do
	if item:IsA("Model") and item.Name == TREE.planter then
		planters += 1
		for _, part in item:GetChildren() do
			if part.Name == TREE.leaf then
				assert(part:IsA("UnionOperation"), "fitted planter spray")
				leaves += 1
			end
		end
	end
	assert(
		not item:IsA("LuaSourceContainer") and not item:IsA("TextLabel") and not item:IsA("SurfaceGui"),
		item:GetFullName()
	)
	if item:IsA("ObjectValue") then
		assert(item.Value and item.Value:IsDescendantOf(root), item:GetFullName())
	end
end
print("Planters / sprays / cuts / unions / all CSG", planters, leaves, cuts, unions, #operations)
-- The installed crown inventory in docs/builders/b1.md is the geometry reference.
assert(planters == 68 and leaves == 1360, "installed planter inventory")
assert(cuts == 2 and unions == 1, "one hollow blade and one joined spray for the fit-out")
local receiving = modules.Residence93Receiving :: typeof(require("../Build/Residence93Receiving"))
local insert = assert(root:FindFirstChild(receiving.names.root), "receiving owner")
local detached = Mock.new("Folder")
local before = require("../Snapshot").take(insert)
local preview = receiving.build(detached)
assert(insert:IsA("Model") and insert.Parent == root and preview.Parent == detached, "independent trim")
assert(before == require("../Snapshot").take(preview), "receiving detached equivalence")
assert(#root:GetChildren() == 15 and #fitout:GetChildren() == 9, "apartment owners")
require("./residence93_coats").check(
	fitout,
	N,
	modules.Residence93EastCabinets :: typeof(require("../Build/Residence93EastCabinets"))
)
print("PASS residence93 complete assembly")
require("./residence93_relief").check(
	root,
	N,
	modules.ResidenceArt :: typeof(require("../Build/ResidenceArt")),
	modules.ResidenceGallery :: typeof(require("../Build/ResidenceGallery")),
	modules.Residence93Exhibition :: typeof(require("../Build/Residence93Exhibition"))
)
local Decor = modules.ResidenceSocialDecor :: typeof(require("../Build/ResidenceSocialDecor"))
require("./residence93_fit").run(root, N, Decor.rugTop)
require("./residence93_vacuum_fit").check(root, N)
env.cf.lookAt, env.cf.fromMatrix = facing, frame
require("./residence93_craft").check(root, N, modules, operations)
env.cf.lookAt, env.cf.fromMatrix = look, matrix
