--!strict
-- Run from the root:
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence.luau kit \
--     studio/build/Build/Facade.luau studio/build/Build/Common.luau \
--     studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau \
--     studio/build/Build/Surfaces.luau studio/build/Build/Walls.luau \
--     studio/build/Build/ResidenceFrame.luau studio/build/Build/ResidenceCore.luau \
--     studio/build/Build/ResidenceSteps.luau studio/build/Build/ResidenceShellSkin.luau \
--     studio/build/Build/ResidenceShell.luau studio/build/Build/ResidenceFurniture.luau \
--     studio/build/Build/ResidencePlumbing.luau studio/build/Build/ResidenceArtCities.luau \
--     studio/build/Build/ResidenceArtFigures.luau \
--     studio/build/Build/ResidenceArtTrees.luau studio/build/Build/ResidenceArt.luau \
--     studio/build/Build/ResidenceSocialDecor.luau \
--     studio/build/Build/ResidencePrivateDetails.luau studio/build/Build/ResidencePrivate.luau \
--     studio/build/Build/ResidenceSocial.luau studio/build/Build/ResidenceServicesWellness.luau \
--     studio/build/Build/ResidenceServices.luau \
--     studio/build/Build/ResidenceFloors.luau studio/build/Build/ResidenceWalls.luau \
--     studio/build/Build/ResidenceCeilings.luau studio/build/Build/ResidenceGallery.luau \
--     studio/build/Build/ResidenceCourts.luau studio/build/Build/ResidenceUtility.luau \
--     studio/build/Build/ResidenceLights.luau \
--     studio/build/Build/ResidenceDetail.luau studio/build/Build/ResidenceDoors.luau \
--     studio/build/Build/ResidencePromenade.luau studio/build/Build/ResidencePerimeter.luau \
--     studio/build/Build/ResidenceSuites.luau studio/build/Build/ResidenceEntertaining.luau \
--     studio/build/Build/ResidenceAmenities.luau studio/build/Build/ResidenceJoinery.luau \
--     studio/build/Build/ResidenceEnsuite.luau studio/build/Build/ResidenceFacade.luau \
--     studio/build/Build/Residence93FitoutSurvey.luau studio/build/Build/Residence93FitoutSwap.luau \
--     studio/build/BuildingFrame.luau studio/build/Build/OnFrame.luau studio/build/Build/Residence93PortalSwap.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local BuildingFrame = require("../BuildingFrame")
local Door = require("../../services/ReplicatedStorage/DalbitShared/ResidenceDoor")
local DoorsPlan = require("../Build/ResidenceDoorsPlan")
local Drawing = require("../Build/ResidenceArtFiguresPlan")
local Cities = require("../Build/ResidenceArtCitiesPlan")
local GalleryPlan = require("../Build/ResidenceGalleryPlan")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form = require("./residence_form_fixture").load(formSrc, N)
local modules: { [string]: unknown } = {
	["../Kit"] = Kit,
	["../BuildNames"] = require("../BuildNames"),
	["../ResidenceDoor"] = Door,
	["../Snapshot"] = require("../Snapshot"),
	Kit = Kit,
	BuildNames = require("../BuildNames"),
	ResidenceRooms = require("../Build/ResidenceRooms"),
	Residence93StructurePlan = require("../Build/Residence93StructurePlan"),
	ResidenceArtFiguresPlan = Drawing,
	ResidenceArtCitiesPlan = Cities,
	ResidenceGalleryEdition = require("../Build/ResidenceGalleryEdition"),
	ResidenceDoorsPlan = DoorsPlan,
	ResidenceEnsuitePlan = require("../Build/ResidenceEnsuitePlan"),
	ResidenceFacadePlan = require("../Build/ResidenceFacadePlan"),
	ResidencePromenadePlan = require("../Build/ResidencePromenadePlan"),
	ResidencePerimeterPlan = require("../Build/ResidencePerimeterPlan"),
	ResidenceSuitesPlan = require("../Build/ResidenceSuitesPlan"),
	ResidenceEntertainingPlan = require("../Build/ResidenceEntertainingPlan"),
	ResidenceAmenitiesPlan = require("../Build/ResidenceAmenitiesPlan"),
	ResidenceShellPlan = require("../Build/ResidenceShellPlan"),
	ResidencePrivatePlan = require("../Build/ResidencePrivatePlan"),
	ResidenceSocialPlan = require("../Build/ResidenceSocialPlan"),
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidenceWallsPlan = require("../Build/ResidenceWallsPlan"),
	ResidenceCeilingsPlan = require("../Build/ResidenceCeilingsPlan"),
	ResidenceGalleryPlan = GalleryPlan,
	ResidenceCourtsPlan = require("../Build/ResidenceCourtsPlan"),
	ResidenceUtilityPlan = require("../Build/ResidenceUtilityPlan"),
	ResidenceLightPlan = require("../Build/ResidenceLightPlan"),
	ResidenceNative = N,
	Residence93Form = Form,
}
local sources = { select(7, ...) }
for index, name in
	{
		"Surfaces",
		"Walls",
		"ResidenceFrame",
		"ResidenceCore",
		"ResidenceSteps",
		"ResidenceShellSkin",
		"ResidenceShell",
		"ResidenceFurniture",
		"ResidencePlumbing",
		"ResidenceArtCities",
		"ResidenceArtFigures",
		"ResidenceArtTrees",
		"ResidenceArt",
		"ResidenceSocialDecor",
		"ResidencePrivateDetails",
		"ResidencePrivate",
		"ResidenceSocial",
		"ResidenceServicesWellness",
		"ResidenceServices",
		"ResidenceFloors",
		"ResidenceWalls",
		"ResidenceCeilings",
		"ResidenceGallery",
		"ResidenceCourts",
		"ResidenceUtility",
		"ResidenceLights",
		"ResidenceDetail",
		"ResidenceDoors",
		"ResidencePromenade",
		"ResidencePerimeter",
		"ResidenceSuites",
		"ResidenceEntertaining",
		"ResidenceAmenities",
		"ResidenceJoinery",
		"ResidenceEnsuite",
		"ResidenceFacade",
		"Residence93FitoutSurvey",
		"Residence93FitoutSwap",
		"../BuildingFrame",
		"OnFrame",
		"Residence93PortalSwap",
	}
do
	modules[name] = Mock.load(sources[index], name, modules)
end
-- Saved R031 fixture for the in-place interior change. Keep the old
-- construction checks independent of the current Residence entry point.
local Survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
local stage = Mock.new("Folder")
local root: Folder = Kit.folder(stage, Kit.Residence.Root)
for _, name in
	{
		"Frame",
		"Core",
		"Steps",
		"Shell",
		"Art",
		"Private",
		"Ensuite",
		"Social",
		"Services",
		"Detail",
		"Doors",
		"Joinery",
		"Facade",
	}
do
	local parent = if name == "Ensuite" then assert(root:FindFirstChild("Private")) else root
	local owner = modules["Residence" .. name] :: { build: (Instance) -> () }
	owner.build(Kit.folder(parent, if name == "Core" then Kit.Residence.Core else name))
end
-- Stage the current construction independently. The first journal's
-- preflight expects four bare pairs of parked slabs and brass edges.
local Core = modules.ResidenceCore :: typeof(require("../Build/ResidenceCore"))
local coreGroup = Survey.one(root, Kit.Residence.Core)
local lobby = Survey.one(coreGroup, Kit.Residence.Lobby)
local fresh = Survey.one(lobby, Core.portals)
fresh.Parent = nil
local parked = N.model(lobby, Core.portals)
local section, trim = N.Plan.Core, Kit.Detail.LIFT_FRAME_W * N.MetresPerStud
for _, hand in { -1, 1 } do
	local inner, outer = hand * section.portalLeafInnerU, hand * section.portalLeafOuterU
	for _, side in { -1, 1 } do
		local edge = side * section.portalHalfV
		local stile = edge + side * trim
		local function slab(name: string, a: number, b: number, finish: typeof(N.P.Brass))
			N.box(parked, name, inner, a, N.Plan.Arrival, outer, b, section.portalTop, finish).CanQuery = true
		end
		slab(Core.stile, edge, stile, N.P.Brass)
		slab(Core.leaf, stile, 2 * edge, N.P.Fin)
	end
end
local inspected = Survey.inspect(root, N.cf(0, 0, 0))
assert(not pcall(Survey.signature, root), "construction-space fixture passed world-space checks")
assert(not pcall(Survey.target, root), "detached target accepted")
assert(#inspected.removed > 0 and inspected.floor.Parent == root:FindFirstChild("Frame"), "structural survey")
assert(root.Name == Kit.Residence.Root and root:IsA("Folder") and root.Parent == stage, "isolated residence")
assert(#stage:GetChildren() == 1, "unexpected output beside residence")

local function checkGroup(parent: Instance, name: string, class: string): Instance
	local group = parent:FindFirstChild(name)
	assert(group ~= nil and group:IsA(class) and #group:GetChildren() > 0, parent:GetFullName() .. "." .. name)
	return group
end

local function checkGroups(parent: Instance, groups: { string })
	assert(#parent:GetChildren() == #groups, parent:GetFullName() .. " group count")
	for _, name in groups do
		checkGroup(parent, name, "Folder")
	end
end

local DETAIL, SERVICES = "Detail", "Services"
local DOORS, JOINERY = "Doors", "Joinery"
local PRIVATE = "Private"
local ART, GALLERY = "Art", "Gallery"
checkGroups(root, {
	"Frame",
	Kit.Residence.Core,
	"Steps",
	"Shell",
	ART,
	PRIVATE,
	"Social",
	SERVICES,
	DETAIL,
	DOORS,
	JOINERY,
	"Facade",
})
local detail = assert(root:FindFirstChild(DETAIL))
checkGroups(detail, { "Floors", "Walls", "Ceilings", GALLERY, "Courts", SERVICES, "Lighting" })
checkGroups(assert(root:FindFirstChild(JOINERY)), { "Promenade", "Perimeter", "Suites", "Entertaining", "Amenities" })
checkGroup(assert(root:FindFirstChild(PRIVATE)), "Ensuite", "Folder")

local art = assert(root:FindFirstChild(ART))
for i, title in Drawing.titles do
	local panel = checkGroup(art, title, "Model")
	local portrait = checkGroup(panel, Drawing.names.portrait, "Model")
	checkGroup(portrait, Drawing.names.inlay, "Model")
	checkGroup(portrait, Cities.names[i], "Model")
end
local Gallery = modules.ResidenceGallery :: typeof(require("../Build/ResidenceGallery"))
local gallery = assert(detail:FindFirstChild(GALLERY))
local edition = checkGroup(gallery, Gallery.edition, "Folder")
for _, bay in GalleryPlan.bays do
	checkGroup(gallery, bay.name, "Model")
	checkGroup(edition, bay.name, "Model")
end

local plan, scale = N.Plan, N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL * scale

-- The client translates each model along sensor X. Even the projecting
-- hardware must disappear behind the jamb at full stroke.
local function checkLeaf(sensor: BasePart, leaf: Model, expected: DoorsPlan.Leaf)
	local pivot = assert(leaf.PrimaryPart, leaf:GetFullName())
	local closed = leaf:GetAttribute(Door.Closed)
	local travel = leaf:GetAttribute(Door.Travel)
	local relative = sensor.CFrame:ToObjectSpace(pivot.CFrame)
	assert(closed == relative, leaf:GetFullName() .. " closed pose")
	assert(math.abs(relative.Position.X * scale - expected.x) <= tol, leaf:GetFullName() .. " closed position")
	assert(math.abs(-relative.Position.Z * scale - expected.offset) <= tol, leaf:GetFullName() .. " track")
	assert(
		type(travel) == "number" and math.abs(travel * scale - expected.travel) <= tol,
		leaf:GetFullName() .. " travel"
	)
	for _, p in leaf:GetDescendants() do
		if p:IsA("BasePart") then
			assert(not p.CanCollide, p:GetFullName())
			local frame = sensor.CFrame:ToObjectSpace(p.CFrame)
			local size = p.Size
			local width = math.abs(frame.RightVector.X) * size.X
				+ math.abs(frame.UpVector.X) * size.Y
				+ math.abs(frame.LookVector.X) * size.Z
			local clear = math.abs(frame.Position.X + travel) - width / 2
			assert(clear >= sensor.Size.X / 2 - Kit.Detail.JOINT_TOL, p:GetFullName() .. " blocks open door")
		end
	end
end

local openings = DoorsPlan.make()
local portals = assert(root:FindFirstChild(DOORS)):GetChildren()
assert(#portals == #openings, "missing pocket doors")
for i, portal in portals do
	assert(portal:IsA("Model") and portal:HasTag(Door.Tag), portal:GetFullName())
	assert(tostring(portal.ModelStreamingMode) == "Enum.ModelStreamingMode.Atomic", portal.Name)
	local sensor = assert(portal.PrimaryPart, portal.Name)
	local opening = openings[i]
	local yaw = math.deg(math.atan2(opening.dv, opening.du))
	local offset = N.cf(opening.u, opening.v, 0, yaw):ToObjectSpace(sensor.CFrame)
	assert(math.abs(offset.Position.X) * scale <= tol and math.abs(offset.Position.Z) * scale <= tol, portal.Name)
	assert(math.abs(offset.RightVector.X - 1) <= tol and not sensor.CanCollide, portal.Name)
	assert(math.abs(sensor.Size.X * scale - opening.width) <= tol, portal.Name)
	assert(math.abs(sensor.Size.Z - Door.Depth) <= Kit.Detail.JOINT_TOL, portal.Name .. " approach depth")
	local leaves = 0
	for _, child in portal:GetChildren() do
		if child:IsA("Model") then
			leaves += 1
			local expected = assert(opening.leaves[leaves], portal.Name)
			checkLeaf(sensor, child, expected)
		end
	end
	assert(leaves == #opening.leaves and leaves > 0, portal.Name .. " leaf count")
end
print("PASS residence pocket doors", #portals)

-- Sweep the grid-aligned walk surfaces and obstructions through both portals
-- and flights. Cut at each box edge so a gap cannot hide between samples.
-- The mock omits fromMatrix rotations on mitres and sloped stringers.
local aisle = plan.Core.portalHalfV
assert(2 * aisle >= Kit.Plan.CLEAR_AISLE * scale, "portal narrower than house aisle")
local head = Kit.Plan.AVATAR_H * scale
local endU = plan.Stair.footU + Kit.Plan.CLEAR_PRIMARY * scale
local origin = N.cf(0, 0, 0)
type Span = { part: BasePart, bottom: number, top: number, supports: boolean }
type Edge = { u: number, span: Span, enters: boolean }
local edges: { Edge } = {}

local function project(part: BasePart)
	local p = part.Position
	local x, y, z = BuildingFrame.plateToWorld(Kit.Building, p.X, -p.Z, p.Y - Kit.Y0)
	local gu, gv = BuildingFrame.worldToPlate(Kit.GroundHall, x, y, z)
	local u = (gu - Kit.GroundHall.plateX) * scale
	local v = (gv - Kit.GroundHall.plateY) * scale
	local h = (y - plan.GroundY) * scale
	if part.CFrame.RightVector ~= origin.RightVector or part.CFrame.UpVector ~= origin.UpVector then
		return
	end
	local d = part.Size * (scale / 2)
	local du, dv, dh = d.X, d.Z, d.Y
	local a, b = math.max(-endU, u - du), math.min(endU, u + du)
	if b <= a or math.abs(v) - dv >= aisle - tol or h + dh < -tol or h - dh > plan.Arrival + head then
		return
	end
	local span = {
		part = part,
		bottom = h - dh,
		top = h + dh,
		supports = dv - math.abs(v) >= aisle - tol,
	}
	table.insert(edges, { u = a, span = span, enters = true })
	table.insert(edges, { u = b, span = span, enters = false })
end

local parts, locks = 0, 0
local SIGN_PLATES = table.freeze({ Directory = true, Legend = true })
for _, part in root:GetDescendants() do
	if part:IsA("BasePart") then
		assert(not SIGN_PLATES[part.Name], part:GetFullName())
		local structural = part:GetAttribute(Kit.STRUCTURAL) == true
		assert(part.Anchored and part.Locked == structural, part:GetFullName())
		parts += 1
		if structural then
			locks += 1
		end
		if part.CanCollide and part:IsA("Part") then
			project(part)
		end
	else
		assert(not part:IsA("LuaSourceContainer"), part:GetFullName())
		assert(not part:IsA("TextLabel") and not part:IsA("SurfaceGui"), part:GetFullName())
	end
end
assert(locks > 0, "no structure")
print("PASS residence", parts, "parts", locks, "locked")

local active: { [Span]: boolean? } = {}
local function floorAt(u: number): number
	local floor = -math.huge
	for span in active do
		if span.supports and span.top <= plan.Arrival + tol then
			floor = math.max(floor, span.top)
		end
	end
	assert(floor >= -tol, "missing floor at U " .. u)
	for span in active do
		if span.bottom < floor + head - tol and span.top > floor + tol then
			error(span.part:GetFullName() .. " obstructs aisle at U " .. u)
		end
	end
	local distance = math.abs(u)
	if distance < plan.Ring.halfU then
		assert(math.abs(floor - plan.Arrival) <= tol, "arrival joint at U " .. u)
	elseif distance > plan.Stair.footU then
		assert(math.abs(floor) <= tol, "hall joint at U " .. u)
	elseif distance > plan.Stair.landingStartU and distance < plan.Stair.landingEndU then
		assert(math.abs(floor - plan.Stair.landingH) <= tol, "landing at U " .. u)
	end
	return floor
end

table.sort(edges, function(a, b)
	return a.u < b.u
end)
local previous, height = -endU, 0
for _, edge in edges do
	if edge.u - previous > tol then
		local floor = floorAt((previous + edge.u) / 2)
		assert(math.abs(floor - height) <= Kit.Plan.STAIR_RISER * scale + tol, "riser at U " .. previous)
		height = floor
	end
	active[edge.span] = if edge.enters then true else nil
	previous = edge.u
end
assert(math.abs(previous - endU) <= tol and math.abs(height) <= tol, "east foot")
print("PASS continuous hall, stairs, balcony and arrival aisle")

-- Exercise an actual archived floor and envelope, including a rejected
-- postcheck and restoration through references alone. No cloned apartment.
local Swap = modules.Residence93FitoutSwap :: typeof(require("../Build/Residence93FitoutSwap"))
local stage93 = Mock.new("Folder")
local replacement = Kit.folder(stage93, Survey.names.group)
local Frame = modules.ResidenceFrame :: typeof(require("../Build/ResidenceFrame"))
local Skin = modules.ResidenceShellSkin :: typeof(require("../Build/ResidenceShellSkin"))
local floor = Frame.floor(stage93)
local ceiling = Skin.ceiling(stage93)
local added: { { item: Instance, home: Instance } } = {
	{ item = replacement, home = root },
	{ item = ceiling, home = inspected.envelope },
}
local keep = Survey.west(floor, origin)
for _, part in floor:GetChildren() do
	if keep[part.Name] ~= part then
		table.insert(added, { item = part, home = inspected.floor })
	else
		part:Destroy()
	end
end
local after, retained = Survey.forecast(root, stage93, inspected)
print("Structural additions", #floor:GetChildren(), "floor pieces", #ceiling:GetChildren(), "ceiling pieces")
local saved: { [Instance]: Instance } = {}
for _, item in root:GetDescendants() do
	saved[item] = assert(item.Parent, item.Name)
end
local function unchanged()
	for item, home in saved do
		assert(item.Parent == home, item:GetFullName())
	end
	Survey.inspect(root, origin)
end
local function swapped(): string
	for node, parent in retained do
		assert(node.Parent == parent, node.Name)
	end
	local rows = require("../Snapshot").rows(root, false)
	assert(rows:match("(%(total%) count %d+ checksum %d+)\n$") == after, "forecast differs from staged result")
	local count, locked, seats, lights = Survey.inventory(root)
	assert(count == 8535 and locked == 1795 and seats == 12 and lights == 63, "retained owner counts")
	for _, node in inspected.removed do
		assert(not node:IsDescendantOf(root), node.Name)
	end
	for _, change in added do
		assert(change.item.Parent == change.home, "missing replacement")
	end
	for _, node in Survey.west(inspected.floor, origin) do
		assert(node and node.Parent == saved[node], "west infill moved")
	end
	return "checked"
end
local bad: Folder = Mock.new("Folder")
local ok, reason = pcall(Swap.apply, root, bad, "before", inspected.removed, added, function(): string
	swapped()
	error("reject trial")
end)
assert(not ok and tostring(reason):find("reject trial"), "postcheck must roll back")
unchanged()
local backup: Folder = Mock.new("Folder")
assert(Swap.apply(root, backup, "before", inspected.removed, added, swapped) == "checked", "swap")
assert(not pcall(Swap.restore, stage, backup), "wrong target")
assert(Swap.restore(root, backup) == "before", "restore")
assert(not pcall(Swap.restore, root, backup), "repeated restore")
unchanged()
local item = assert(inspected.floor:FindFirstChild(Survey.names.pit))
item.Name = "Changed"
assert(not pcall(Survey.inspect, root, origin), "unrecognized infill accepted")
item.Name = Survey.names.pit
unchanged()
print("PASS residence Edit journal", #inspected.removed, "originals restored twice")

-- Test the focused exchange on the landing in world space. The mock
-- needs model pivots and Edit state for OnFrame.set and Survey.storage.
local Snapshot = require("../Snapshot")
local OnFrame = modules.OnFrame :: typeof(require("../Build/OnFrame"))
local Portals = modules.Residence93PortalSwap :: typeof(require("../Build/Residence93PortalSwap"))
local run = Mock.new("RunService")
run.Parent = Mock.game
run.IsStudio = function()
	return true
end
local running = false
run.IsRunning = function()
	return running
end
rawset(getmetatable(Mock.new("Model")), "GetPivot", function(model: Model)
	return if model.PrimaryPart ~= nil then model.PrimaryPart.CFrame else origin
end)
local live = Kit.folder(Kit.folder(Mock.workspace, Kit.WorldRoots.Dalbit), Kit.Residence.Root)
OnFrame.set(coreGroup, Kit.Building, Kit.Y0)
OnFrame.set(fresh, Kit.Building, Kit.Y0)
coreGroup.Parent = live
local landing = Survey.one(lobby, Kit.Residence.Doors)
local signature = Snapshot.take(landing)
local baseline = Snapshot.rows(live, false)
local before = Survey.total(baseline)
assert(not pcall(Portals.prepare, live, "stale"), "stale survey")
local prepared = Portals.prepare(live, before)
assert(prepared.rows == Snapshot.rows(fresh, true), "fresh and staged portals differ")
assert(prepared.pages[1] == Snapshot.diffPages(parked, fresh, false)[1], "world diff")
assert(parked.Parent == lobby and Snapshot.rows(live, false) == baseline, "trial changed landing")
local journal: Folder = Mock.new("Folder")
assert(not pcall(prepared.install, journal), "detached backup")
journal.Parent = Mock.ServerStorage
running = true
assert(not pcall(prepared.install, journal), "running install")
running = false
landing.Parent = nil
assert(not pcall(prepared.install, journal), "stale identity")
landing.Parent = lobby
assert(Survey.total(prepared.install(journal)) == prepared.after, "installed forecast")
local installed = Survey.one(lobby, Core.portals)
assert(Snapshot.take(installed) == Snapshot.take(fresh) and parked:IsDescendantOf(journal), "wrong portal exchange")
assert(Survey.one(lobby, Kit.Residence.Doors) == landing and Snapshot.take(landing) == signature, "landing changed")
assert(not pcall(Portals.prepare, live, prepared.after), "repeated install")
assert(Portals.restore(live, journal) == baseline and parked.Parent == lobby, "portal recovery")
assert(installed:IsDescendantOf(journal) and not pcall(Portals.restore, live, journal), "repeated recovery")
print("PASS residence sliding portal trial, focused install and restore")
