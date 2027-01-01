--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Compare a fresh installation with the same fittings made against rotated
-- world hosts. Exercise the Edit closure, journal and rollback on one tree.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Geometry = require("./residence_form_fixture")
type Operation = Geometry.Operation
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))
type Craft = typeof(require("../Build/Residence93Craft"))
type Swap = typeof(require("../Build/Residence93FitoutSwap"))
type Survey = typeof(require("../Build/Residence93FitoutSurvey"))

local function additions(root: Folder, n: Native, c: Kit, craft: Instance)
	require("./residence93_craft_suites").check(root, n, c)
	require("./residence93_craft_east").check(root, n, c)
	require("./residence93_craft_south").check(root, n, c)
	require("./residence93_craft_spa").check(root, n, c)
	require("./residence93_craft_gallery").check(root, n, c)
	local architecture = c.one(c.one(craft, "Gallery"), "ArchitecturalInlay")
	local total, locked, unions = 0, 0, 0
	for _, group in craft:GetChildren() do
		local count, structural, shapes = 0, 0, 0
		for _, item in group:GetDescendants() do
			assert(#item:GetTags() == 0, item.Name)
			if item:IsA("BasePart") then
				assert(
					item.Anchored and not item.CanCollide and not item.CanTouch and item.CanQuery == false,
					item.Name
				)
				assert(not item.CastShadow and not item:IsA("Seat"), item.Name)
				assert(item.Locked == item:IsDescendantOf(architecture), "detail lock " .. item:GetFullName())
				assert(item.Locked == (item:GetAttribute(n.Kit.STRUCTURAL) == true), item.Name)
				count += 1
				structural += if item.Locked then 1 else 0
				shapes += if item:IsA("UnionOperation") then 1 else 0
			else
				assert(item:IsA("Model") or item:IsA("Folder"), "unexpected detail " .. item:GetFullName())
			end
		end
		print("Craft parts / locks / unions", group.Name, count, structural, shapes)
		total += count
		locked += structural
		unions += shapes
	end
	print("Craft total parts / locks / unions", total, locked, unions)
end

-- Compare each transform directly. Equivalent orientations can have different
-- Euler encodings on the two sides of a rotation through the building frame.
local function equivalent(fresh: Instance, staged: Instance, tolerance: number)
	local a, b = fresh:GetChildren(), staged:GetChildren()
	assert(#a == #b, "changed inventory " .. fresh:GetFullName())
	for index, p in a do
		local q = b[index]
		assert(p.Name == q.Name and p.ClassName == q.ClassName, "different detail " .. p:GetFullName())
		if p:IsA("BasePart") then
			assert(q:IsA("BasePart"), q.Name)
			assert(q.Material == p.Material and q.Color == p.Color and q.Locked == p.Locked, q:GetFullName())
			assert((p.Size - q.Size).Magnitude <= tolerance, "size " .. q:GetFullName())
			assert((p.Position - q.Position).Magnitude <= tolerance, "position " .. q:GetFullName())
			assert((p.CFrame.UpVector - q.CFrame.UpVector).Magnitude <= tolerance, "up " .. q:GetFullName())
			assert((p.CFrame.LookVector - q.CFrame.LookVector).Magnitude <= tolerance, "look " .. q:GetFullName())
		else
			equivalent(p, q, tolerance)
		end
	end
end

local function rollback(swap: Swap, key: string)
	local target = Mock.new("Folder")
	local backup = Mock.new("Folder")
	local folder = Mock.new("Folder")
	folder.Name = key
	local added = { { item = folder, home = target } }
	local function reject(): string
		assert(folder.Parent == target, "missing addition")
		error("reject installed addition")
	end
	assert(not pcall(swap.apply, target, backup, "initial", {}, added, reject), "unmarked empty originals")
	assert(#backup:GetChildren() == 0 and folder.Parent == nil, "invalid request touched journal")
	local ok, problem = pcall(swap.apply, target, backup, "initial", {}, added, reject, key)
	assert(not ok and tostring(problem):find("reject installed addition"), "postcheck must fail")
	assert(folder:IsDescendantOf(backup) and #target:GetChildren() == 0, "addition not rolled back")
	assert(not pcall(swap.restore, target, backup, key), "repeated recovery")
end

local function install(root: Folder, c: Kit, api: Craft, survey: Survey, swap: Swap, fresh: Instance, tolerance: number)
	local baseline = api.preflight(root)
	local before = survey.total(baseline)
	local parents: { [Instance]: Instance } = {}
	for _, item in root:GetDescendants() do
		parents[item] = assert(item.Parent, item.Name)
	end
	local function retained()
		for item, parent in parents do
			assert(item.Parent == parent, "moved retained member " .. item.Name)
		end
	end
	local p = api.prepare(root, before)
	assert(p.stage.Parent == nil and root:FindFirstChild(api.root) == nil, "stage changed installed tree")
	assert(Snapshot.rows(p.stage, false) == p.rows, "world preview")
	local addition = c.one(p.stage, api.root)
	equivalent(fresh, addition, tolerance)
	retained()

	local backup = Mock.new("Folder")
	assert(not pcall(p.install, backup), "unparented journal")
	backup.Parent = Mock.ServerStorage
	local piece: BasePart? = nil
	for _, item in addition:GetDescendants() do
		if item:IsA("BasePart") then
			piece = item
			break
		end
	end
	assert(piece ~= nil, "empty addition")
	piece.CanQuery = true
	assert(not pcall(p.install, backup), "changed query behavior")
	piece.CanQuery = false
	local fitout = c.hosts(root).fitout
	fitout.Parent = nil
	assert(not pcall(p.install, backup), "moved original")
	fitout.Parent = root
	assert(#backup:GetChildren() == 0 and addition.Parent == p.stage, "failed check touched journal")

	local installed = p.install(backup)
	assert(survey.total(installed) == p.after and installed == Snapshot.rows(root, false), "world forecast")
	assert(c.one(root, api.root) == addition, "stage identity")
	retained()
	assert(not pcall(p.install, backup), "reused stage")
	assert(not pcall(swap.restore, root, backup), "unmarked restore accepted addition")
	assert(not pcall(api.restore, root, Mock.new("Folder")), "foreign backup")
	assert(api.restore(root, backup) == baseline, "recovery rows")
	assert(addition:IsDescendantOf(backup), "missing recovered addition")
	retained()
end

-- Focused stages copy just the outgoing members for the detached diff.
-- Preserve the identity of each model's primary part within its own copy.
local function clone(source: Instance): Instance
	local twins: { [Instance]: Instance } = {}
	local function copy(item: Instance): Instance
		local result = Mock.new(item.ClassName)
		twins[item] = result
		local mock = (item :: unknown) :: { _p: { [string]: unknown } }
		for key, value in mock._p do
			if key ~= "Parent" then
				result[key] = value
			end
		end
		for key, value in item:GetAttributes() do
			result:SetAttribute(key, value)
		end
		for _, tag in item:GetTags() do
			result:AddTag(tag)
		end
		for _, child in item:GetChildren() do
			copy(child).Parent = result
		end
		if item:IsA("Model") and item.PrimaryPart ~= nil then
			result.PrimaryPart = twins[item.PrimaryPart]
		end
		return result
	end
	return copy(source)
end

local function check(root: Folder, n: Native, modules: { [string]: unknown }, operations: { Operation })
	local api = modules.Residence93Craft :: Craft
	local c = modules.Residence93CraftKit :: Kit
	local survey = modules.Residence93FitoutSurvey :: Survey
	local swap = modules.Residence93FitoutSwap :: Swap
	local form = modules.Residence93Form :: typeof(require("../Build/Residence93Form"))
	local onFrame = modules.OnFrame :: typeof(require("../Build/OnFrame"))
	local fresh = c.one(root, api.root)
	additions(root, n, c, fresh)
	require("./residence93_bedroom").geometry(root, n, c, fresh)
	assert(not pcall(api.build, root), "duplicate construction")
	rollback(swap, api.root)

	-- Give the mock's models a pivot for the real OnFrame.set. The frame
	-- applies to each part independently of these empty model pivots.
	local metatable = assert(getmetatable(Mock.new("Model")), "mock instance methods")
	local previous = rawget(metatable, "GetPivot")
	local copy = rawget(metatable, "Clone")
	rawset(metatable, "Clone", clone)
	local origin = Mock.load("return CFrame.new()", "origin", {})
	rawset(metatable, "GetPivot", function()
		return origin
	end)
	onFrame.set(root, n.Kit.Building, n.Kit.Y0)
	fresh.Parent = nil
	local home = n.Kit.folder(Mock.workspace, n.Kit.WorldRoots.Dalbit)
	root.Parent = home
	local service = Mock.new("RunService")
	service.IsStudio = function()
		return true
	end
	local playing = true
	service.IsRunning = function()
		return playing
	end
	service.Parent = Mock.game
	assert(not pcall(api.preflight, root), "accepted Play")
	playing = false
	assert(not pcall(api.build, root), "accepted live construction")
	form.clear()
	local start = #operations
	install(root, c, api, survey, swap, fresh, n.Kit.Detail.JOINT_TOL)
	local cuts = 0
	for index = start + 1, #operations do
		cuts += if operations[index].subtract then 1 else 0
	end
	print("Craft cold cuts / unions", cuts, #operations - start - cuts)
	require("./residence93_laundry").check(root, n, modules, Mock.ServerStorage)
	require("./residence93_bedroom").check(root, n, modules, fresh)
	fresh.Parent = root
	require("./residence93_seat_keys").check(root, n, modules, fresh)
	require("./residence93_hearth").check(root, n, modules, fresh)
	require("./residence93_salon").check(root, n, modules)
	require("./residence93_studio").check(root, n, modules)
	require("./residence93_sheers").check(root, n, modules)
	require("./residence93_privacy").check(root, n, modules)
	require("./residence93_pool_seats").check(root, n, modules)
	require("./residence93_pool_edge").check(root, n, modules)
	require("./residence93_door_markers").check(root, n, modules, equivalent)
	require("./residence93_night_lights").check(root, n, modules, equivalent)
	require("./residence93_service").check(root, n, modules, equivalent)
	require("./residence93_fern").check(root, fresh, n, modules)
	require("./residence93_hall").check(root, n, modules, fresh, equivalent, operations)
	require("./residence93_shoe_bench").check(root, n, modules, equivalent)
	service:Destroy()
	home:Destroy()
	rawset(metatable, "Clone", copy)
	rawset(metatable, "GetPivot", previous)
	print("PASS residence93 Craft world placement, forecast, recovery and rejected swaps")
end

return table.freeze({ check = check })
