--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_garden.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidenceSocialDecor.luau studio/build/Build/Residence93.luau studio/build/Build/Residence93SuitesFit.luau studio/build/Build/Residence93EastDetails.luau studio/build/Build/Residence93EastGarden.luau studio/build/Build/Residence93FitoutSurvey.luau studio/build/Build/Residence93FitoutSwap.luau studio/build/Build/Residence93DetailSwap.luau studio/build/Build/Residence93CraftKit.luau studio/build/BuildingFrame.luau studio/build/Build/OnFrame.luau studio/build/Build/Residence93GardenSwap.luau
-- Exercise the fitted room and the real additive Edit journal on their
-- respective frames. Shell and guard clearances refer to the owners' plans.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form = require("./residence_form_fixture").load(formSrc, N)
local Snapshot = require("../Snapshot")
local Upper = require("../Build/Residence93StructurePlan")
local Floor = require("../Build/ResidenceFloorsPlan")
local Plan = require("../Build/Residence93Plan")
local Rooms = require("../Build/ResidenceRooms")
local Names = require("../Build/Residence93Names")
local modules: { [string]: unknown } = {
	["../Kit"] = Kit,
	["../Snapshot"] = Snapshot,
	["../BuildNames"] = require("../BuildNames"),
	["../ResidenceDoor"] = require("../ResidenceDoor"),
	ResidenceNative = N,
	ResidenceRooms = Rooms,
	Residence93Form = Form,
	Residence93Plan = Plan,
	Residence93StructurePlan = Upper,
	ResidenceFloorsPlan = Floor,
	Residence93Names = Names,
	ResidenceGalleryPlan = require("../Build/ResidenceGalleryPlan"),
	-- Only Survey's whole-apartment installation reads these constructors.
	ResidenceArt = {},
	ResidenceShell = {},
	ResidenceCeilings = {},
	ResidenceLights = {},
	ResidenceGallery = {},
}
local sources = { select(7, ...) }
for i, name in
	{
		"ResidenceFurniture",
		"ResidenceSocialDecor",
		"Residence93",
		"Residence93SuitesFit",
		"Residence93EastDetails",
		"Residence93EastGarden",
		"Residence93FitoutSurvey",
		"Residence93FitoutSwap",
		"Residence93DetailSwap",
		"Residence93CraftKit",
		"../BuildingFrame",
		"OnFrame",
		"Residence93GardenSwap",
	}
do
	modules[name] = Mock.load(sources[i], name, modules)
end
local Garden = modules.Residence93EastGarden :: typeof(require("../Build/Residence93EastGarden"))
local Swap = modules.Residence93GardenSwap :: typeof(require("../Build/Residence93GardenSwap"))
local Survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
local OnFrame = modules.OnFrame :: typeof(require("../Build/OnFrame"))
local C = modules.Residence93CraftKit :: typeof(require("../Build/Residence93CraftKit"))
local key, one = Garden.names, Survey.one
local root = Mock.new("Folder")
root.Name = Kit.Residence.Root
local east = Kit.folder(Kit.folder(root, Survey.names.group), "East")
local hall = Kit.folder(east, "Conservatory")
Garden.build(hall)
local room = one(hall, Names.Room.Garden)
local group = one(room, key.group)
local tray = one(room, key.tray)
local tree = one(tray, key.pine)
local M, origin = N.MetresPerStud, N.cf(0, 0, 0)
local tol, aisle = Kit.Detail.JOINT_TOL * M, Kit.Plan.CLEAR_AISLE * M
local deck = Upper.decks.garden
local eye = (Kit.Plan.AVATAR_H - Kit.Profile.Display.Rig.Head.Y / 2) * M

-- Project the oriented box onto each residence axis.
local function bounds(p: BasePart)
	local pose = origin:ToObjectSpace(p.CFrame)
	local q = pose.Position * M
	local x, y, z = pose.RightVector * p.Size.X, pose.UpVector * p.Size.Y, pose.LookVector * p.Size.Z
	local function span(a: number, b: number, c: number)
		return (math.abs(a) + math.abs(b) + math.abs(c)) * M / 2
	end
	local du, dv, dh = span(x.X, y.X, z.X), span(x.Z, y.Z, z.Z), span(x.Y, y.Y, z.Y)
	return q.X - du, -q.Z - dv, q.Y - dh, q.X + du, -q.Z + dv, q.Y + dh
end

local function ledge()
	local rest = one(group, key.ledge)
	local cap = C.part(rest, key.cap)
	local shoes = C.parts(rest, "Shoe")
	assert(#shoes == 2 and cap.CanCollide, "supported standing ledge")
	for _, shoe in shoes do
		local _, _, base = bounds(shoe)
		assert(math.abs(base - Floor.top) <= tol, "floating ledge")
	end
	for _, item in rest:GetChildren() do
		assert(item:IsA("BasePart"), item.Name)
		local u0, _, _, u1, v1, top = bounds(item)
		assert(u0 > deck[3] and v1 <= -N.Plan.AxisWidth / 2, "bridge or gallery intrusion " .. item.Name)
		assert(Plan.faceU - u1 >= aisle and top < eye, "window access " .. item.Name)
	end
	local pose = origin:ToObjectSpace(cap.CFrame)
	local q, dir = pose.Position * M, pose.LookVector
	local glass = Rooms.innerGlass[3][1]
	local v = -q.Z - (glass - q.X) * dir.Z / dir.X
	local k = Kit.Residence
	local half = k.LoggiaWidth / 2
	assert(eye > k.EastSill and eye < k.EastHead and dir.X > 0, "standing view over ledge")
	assert(math.abs(v) < half - k.LoggiaWidth * Names.CurtainStack, "open sheer masks skyline")
	print("Skyline ray U,V,H at east window", glass, v, eye)
end
ledge()

local function overlook()
	local bank, crown = one(group, key.bank), one(group, key.canopy)
	local rock = C.parts(bank, "Outcrop")
	local sedge, cloud = C.parts(bank, "Sedge"), C.parts(crown, "Cloud")
	assert(#rock == 3 and #sedge == 7 * #rock, "three planted rock groups")
	assert(#C.parts(crown, "Bough") == 3 and #cloud == 9, "three transverse fans")
	local _, _, bed, _, _, surface = bounds(C.part(tray, key.water))
	for _, p in rock do
		local _, _, base, _, _, top = bounds(p)
		assert(math.abs(base - bed) <= tol and top > surface, "emergent bed stone")
	end
	-- Section from the west edge of the walk, past the top of the cap.
	local u = deck[1] + Upper.guard + aisle / 4
	local h = Upper.level + eye
	local rail = Upper.level + N.Plan.Ring.guardTop - N.Plan.Arrival
	local margin = math.huge
	for _, row in { rock, sedge, cloud } do
		for _, p in row do
			local q = origin:PointToObjectSpace(p.Position) * M
			local at = h + (q.Y - h) * (u - deck[1]) / (u - q.X)
			margin = math.min(margin, at - rail)
		end
	end
	assert(margin > 0, "upper rail masks pond")
	for _, m in { bank, crown } do
		for _, p in m:GetChildren() do
			assert(p:IsA("BasePart") and not p.CanCollide and not p.CanQuery, p.Name)
			local _, v0, _, u1, v1 = bounds(p)
			assert(v0 >= N.Plan.AxisWidth / 2 and u1 < Plan.ring[4][1] - Plan.ringWidth / 2, "gallery intrusion")
			-- The pond tender's water sweep and dry stance are separate
			-- reservations supplied with item 86.
			assert((u1 < 41.2 or v1 < 6.65) and v1 < 7.46, "pond tender conflict " .. p.Name)
		end
	end
	print("Upper garden minimum rail sight margin", margin)
end
overlook()

local function exchange()
	local originFrame = Mock.load("return CFrame.new()", "origin", {})
	local methods = assert(getmetatable(root), "mock")
	rawset(methods, "GetPivot", function()
		return originFrame
	end)
	OnFrame.set(root, Kit.Building, Kit.Y0)
	root.Parent = Kit.folder(Mock.workspace, Kit.WorldRoots.Dalbit)
	local service = Mock.new("RunService")
	service.IsStudio = function()
		return true
	end
	service.IsRunning = function()
		return false
	end
	service.Parent = Mock.game
	local expected = Snapshot.rows(root, true)
	group.Parent = nil
	local before = Snapshot.rows(root, false)
	local leaf = C.parts(tree, "Leaf")[1]
	local link = Mock.new("ObjectValue")
	link.Value, link.Parent = leaf, Mock.ServerStorage
	local journal = Kit.folder(Mock.ServerStorage, "GardenJournal")
	local preview = Swap.prepare(root, Survey.total(before))
	local staged = one(one(preview.stage, room:GetFullName()), group.Name)
	assert(preview.stage.Parent == nil and #preview.pages > 0 and Snapshot.rows(root, false) == before, "preview")
	assert(Snapshot.take(staged) == Snapshot.take(group), "new fitting differs from world preview")
	local knot = C.parts(tree, key.knot)[1]
	local original = knot.CFrame
	knot.CFrame = leaf.CFrame
	assert(not pcall(preview.install, journal) and #journal:GetChildren() == 0, "moved attachment point")
	knot.CFrame = original
	local installed = Swap.prepare(root, Survey.total(before))
	assert(Survey.total(installed.install(journal)) == installed.after, "forecast")
	assert(Snapshot.rows(root, true) == expected and link.Value == leaf and leaf.Parent == tree, "fitted identity")
	assert(not pcall(Swap.prepare, root, installed.after), "duplicate exchange")
	assert(Swap.restore(root, journal) == before and tree.Parent == tray and link.Value == leaf, "recovery")
	print("Garden stage", Survey.total(preview.rows), "inventory", Survey.inventory(preview.stage))
end
exchange()
print("PASS residence93 garden views, pond service, additive exchange and recovery")
