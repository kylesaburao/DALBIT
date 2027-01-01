--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Use just the five affected world-space branches. The earlier tile inventory
-- is represented by locked pieces. The full schedule checks the fitted boards.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Names = require("../Build/Residence93Names")
local Door = require("../ResidenceDoor")
local Floors = require("../Build/ResidenceFloorsPlan")
local Plan = require("../Build/Residence93Plan")
type Native = typeof(require("../Build/ResidenceNative"))
type Modules = { [string]: unknown }
local SUITES, ROOM, STUDY = "Suites", Names.Room.Suite02, "FernStudy"

local function sample(root: Folder, craft: Instance, n: Native, modules: Modules)
	local api = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local k, one = n.Kit, api.one
	local sampleRoot = Mock.new("Folder")
	sampleRoot.Name = root.Name
	local fit = one(root, api.names.group)
	local out = k.folder(sampleRoot, fit.Name)
	local function copy(item: Instance, parent: Instance)
		local clone = item:Clone()
		clone.Parent = parent
		return clone
	end
	local wall = copy(one(one(fit, "Architecture"), "Outer02"), k.folder(out, "Architecture"))
	local portal = copy(one(one(fit, api.names.doors), STUDY), k.folder(out, api.names.doors))
	local old = one(one(one(one(fit, SUITES), SUITES), ROOM), STUDY)
	local study = copy(old, k.folder(k.folder(k.folder(out, SUITES), SUITES), ROOM))
	local trim = copy(one(one(craft, SUITES), ROOM), k.folder(k.folder(sampleRoot, craft.Name), SUITES))
	local floor = copy(one(one(one(fit, "Finishes"), "Floors"), "Fern"), k.folder(k.folder(out, "Finishes"), "Floors"))
	local fresh = Snapshot.rows(sampleRoot, true)
	local edge = frame.cframe(k.Building, k.Y0) * n.cf(0, Plan.rooms.Fern.v0, 0)
	for _, part in trim:GetChildren() do
		assert(part:IsA("BasePart"), part.Name)
		if edge:PointToObjectSpace(part.Position).Z < 0 then
			part:Destroy()
		end
	end
	local clear = k.SeoulTowers.Finish.TowerClearGlass
	local function clearPane(p: Instance)
		assert(p:IsA("BasePart") and p.Color == n.P.Walnut[2] and p.Material == n.P.Walnut[1], p.Name)
		assert(p.Transparency == 0, "see-through study")
		k.finish(p, clear)
	end
	for _, p in wall:GetChildren() do
		assert(p:IsA("BasePart") and p.Transparency == 0 and p.Locked and p.CanCollide, p.Name)
		if p.Name == "LowIron" or p.Name == "Cheek" or p.Name == "Header" then
			clearPane(p)
		end
	end
	clearPane(one(one(portal, "Leaf1"), "Core"))
	local piece = assert(floor:FindFirstChild(Floors.stock.Oak), "no boards"):Clone()
	for _, p in floor:GetChildren() do
		assert(p:IsA("BasePart") and p.Locked and not p.CanCollide and p.Name ~= Floors.stock.Paver, "Fern board")
		if p.Name == Floors.stock.Oak then
			p:Destroy()
		end
	end
	piece.Name = Floors.stock.Paver
	for _ = 1, 77 do
		copy(piece, floor)
	end
	piece:Destroy()
	for _, child in study:GetChildren() do
		if child.Name ~= "Planter" then
			child:Destroy()
		end
	end
	return sampleRoot, fresh, study, portal, trim
end

local function former(study: Instance, trim: Instance, n: Native, modules: Modules)
	local a = modules.Residence93EastDetails :: typeof(require("../Build/Residence93EastDetails"))
	local s = modules.Residence93SuitesDetails :: typeof(require("../Build/Residence93SuitesDetails"))
	local c = modules.Residence93CraftKit :: typeof(require("../Build/Residence93CraftKit"))
	local craft = modules.Residence93CraftSuites :: typeof(require("../Build/Residence93CraftSuites"))
	local onFrame = modules.OnFrame :: typeof(require("../Build/OnFrame"))
	local stage = Mock.new("Folder")
	local old = n.model(n.Kit.folder(stage, "Fitout"), STUDY)
	a.rug(old, -56.01, 31.65, 3.42, 4.07)
	s.desk(old, ROOM, -56.12, 32.96, 180, 3.23, 0.81, n.P.Walnut)
	s.shelves(old, -54.3, 37.81, 90, 2.69, 1.25, n.P.Walnut)
	a.bench(old, -55.53, 37.88, 90, 1.89, 0.77, 2, n.P.OatmealLinen)
	local details = n.model(stage, ROOM)
	craft.workroom(details, c.hosts(stage), old)
	onFrame.set(stage, n.Kit.Building, n.Kit.Y0)
	for _, child in old:GetChildren() do
		child.Parent = study
	end
	for _, child in details:GetChildren() do
		child.Parent = trim
	end
	stage:Destroy()
end

local function installed(study: Instance, n: Native, modules: Modules)
	local c = modules.Residence93CraftKit :: typeof(require("../Build/Residence93CraftKit"))
	local desk, chair = c.one(study, "Table"), c.one(study, "ReadingChair")
	local tray = c.one(desk, "PullOut")
	local pull = c.part(tray, "Pull")
	local target = c.one(pull, Names.Ref.Target)
	assert(target:IsA("ObjectValue") and target.Value == tray, "specimen drawer lost its load")
	assert(pull:HasTag(Names.Tag.Button) and pull:GetAttribute(Names.Attr.Kind) == Names.Slide.Drawer, "drawer control")
	local travel = pull:GetAttribute(Names.Attr.Travel) :: Vector3
	assert(-travel.Z * n.MetresPerStud > 0.44 and math.abs(travel.Y) < n.Kit.Detail.JOINT_TOL, "drawer opening")
	assert(#c.parts(tray, "PressedLeaf") == 18 and #c.parts(tray, "Accession") == 3, "pressed specimens")
	local glass = c.part(desk, "Magnifier")
	assert(glass.Transparency > 0 and glass.Transparency < 1, "magnifier lens")
	assert(c.part(desk, "BookCradle").CFrame.UpVector.Y < 1, "sloped book support")
	assert(#c.parts(c.one(study, "Herbarium"), "Pinna") == 36, "mounted fronds")
	local seat, foot = c.part(chair, "Seat"), c.part(chair, "Footrest")
	assert(
		seat:GetAttribute(Names.Attr.Kind) == Names.Pose.Recline and seat:GetAttribute(Names.Attr.LongPad) == 0,
		"leg support"
	)
	local delta = seat.CFrame:PointToObjectSpace(foot.Position) * n.MetresPerStud
	assert(math.abs(delta.X) < n.Kit.Detail.JOINT_TOL and -delta.Z > 0.7 and -delta.Z < 0.8, "footrest alignment")
	local depth = (seat.Size.Y - foot.Size.Y) * n.MetresPerStud / 2 - delta.Y
	assert(depth > 0 and depth < 0.03, "footrest height")
end

local function check(root: Folder, craft: Instance, n: Native, modules: Modules)
	local api = modules.Residence93FernSwap :: typeof(require("../Build/Residence93FernSwap"))
	local survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local old, fresh, study, portal, trim = sample(root, craft, n, modules)
	former(study, trim, n, modules)
	local home = assert(root.Parent, "missing world")
	root.Parent = nil
	old.Parent = home
	local before = Snapshot.rows(old, false)
	local journal = Mock.new("Folder")
	journal.Parent = Mock.ServerStorage
	local original: { [Instance]: Instance } = {}
	for _, item in old:GetDescendants() do
		original[item] = assert(item.Parent, item.Name)
		if item.Name == "Planter" or item.Name == "Leaf" then
			local link = Mock.new("ObjectValue")
			link.Value = item
			link.Parent = journal
		end
	end
	assert(#journal:GetChildren() == 84, "four planters and eighty retained leaves")
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	local plan = api.prepare(old, survey.total(before))
	print("Fern stage", survey.total(plan.rows), "inventory", survey.inventory(plan.stage))
	assert(plan.stage.Parent == nil and #plan.pages > 0 and Snapshot.rows(old, false) == before, "Fern preview")
	local sensor = survey.one(portal, "Sensor")
	local leaf = survey.one(portal, "Leaf1")
	local blocked = Mock.new("ObjectValue")
	blocked.Value = survey.one(study, "Table")
	blocked.Parent = journal
	assert(not pcall(plan.install, backup), "detached journal target")
	blocked:Destroy()
	assert(#backup:GetChildren() == 0 and Snapshot.rows(old, false) == before, "Fern failed check")
	local result = plan.install(backup)
	assert(survey.total(result) == plan.after and Snapshot.rows(old, true) == fresh, "Fern fresh and stage differ")
	installed(study, n, modules)
	assert(portal:IsA("Model") and portal.PrimaryPart == sensor and portal:HasTag(Door.Tag), "Fern control")
	local replacement = survey.one(portal, "Leaf1")
	assert(
		leaf:IsDescendantOf(backup) and replacement:GetAttribute(Door.Travel) == leaf:GetAttribute(Door.Travel),
		"Fern travel"
	)
	for _, ref in journal:GetChildren() do
		assert(ref:IsA("ObjectValue") and ref.Value and ref.Value.Parent == original[ref.Value], "moved canopy")
	end
	assert(not pcall(api.prepare, old, plan.after), "duplicate study")
	assert(api.restore(old, backup) == before and not pcall(api.restore, old, backup), "Fern recovery")
	for item, parent in original do
		assert(item.Parent == parent, "Fern failed restore " .. item.Name)
	end
	backup:Destroy()
	journal:Destroy()
	old:Destroy()
	root.Parent = home
	print("PASS residence93 Fern preview, journal continuity, installation and recovery")
end

return table.freeze({ check = check })
