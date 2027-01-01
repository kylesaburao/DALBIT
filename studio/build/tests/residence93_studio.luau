--!strict
-- Run the bundled python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Compare the surveyed corner with a fresh fit, including the staggered
-- floor joint, opening, loaded cabinet, archived originals and return paths.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Plan = require("../Build/Residence93Plan")
local Ground = require("../Build/Residence93FinishesPlan")
local Floors = require("../Build/ResidenceFloorsPlan")
local Names = require("../Build/Residence93Names")
type Native = typeof(require("../Build/ResidenceNative"))
type Modules = { [string]: unknown }
local ROOM = Names.Room.StudioA

local function sample(root: Folder, n: Native, modules: Modules)
	local old = Mock.new("Folder")
	old.Name = root.Name
	local architecture = modules.Residence93Architecture :: typeof(require("../Build/Residence93Architecture"))
	local finish = modules.Residence93Finishes :: typeof(require("../Build/Residence93Finishes"))
	local cases = modules.Residence93EastCabinets :: typeof(require("../Build/Residence93EastCabinets"))
	local frame = modules.OnFrame :: typeof(require("../Build/OnFrame"))
	local k, r = n.Kit, Plan.rooms.StudioA
	local fit = k.folder(old, "Fitout")
	local walls = k.folder(fit, "Architecture")
	local seals = n.model(walls, "RoofJunctions")
	for _, w in Plan.walls do
		if w.name == "Ink" or w.name == "InkRear" or w.name == "InkWest" then
			local source = table.clone(w)
			if w.alongV then
				source.at = -37
			else
				source.lo = -37 - w.depth / 2
			end
			architecture.partition(walls, source, seals)
		end
	end
	k.structural(seals)
	local groups = Ground.make(n.Plan, Floors.rect(-37, r.v0, r.u1, r.v1))
	local floors = k.folder(k.folder(fit, "Finishes"), finish.names.floor)
	for _, name in { ROOM, "OpenOak", Ground.names.threshold } do
		finish.floorGroup(floors, name, groups[name])
	end
	local room = n.model(k.folder(k.folder(fit, "East"), "NorthRooms"), ROOM)
	local paper = cases.case(room, -36.46, 29.54, -90, 4.25, 0.72, 1.38, cases.Stock.Paper)
	frame.set(old, k.Building, k.Y0)
	return old, walls, floors, paper
end

local function check(root: Folder, n: Native, modules: Modules)
	local api = modules.Residence93StudioSwap :: typeof(require("../Build/Residence93StudioSwap"))
	local survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local one, k = survey.one, n.Kit
	local fit = one(root, survey.names.group)
	local freshWalls = one(fit, "Architecture")
	local freshFloors = one(one(fit, "Finishes"), "Floors")
	local studio = one(one(one(fit, "East"), "NorthRooms"), ROOM)
	local old, walls, floors, paper = sample(root, n, modules)
	local axis = frame.cframe(k.Building, k.Y0) * n.cf(0, 0, 0)
	local function span(part: BasePart): (number, number)
		local cf = axis:ToObjectSpace(part.CFrame)
		local s = part.Size
		local r = (math.abs(cf.RightVector.X * s.X) + math.abs(cf.UpVector.X * s.Y) + math.abs(cf.LookVector.X * s.Z))
			/ 2
		return (cf.Position.X - r) * n.MetresPerStud, (cf.Position.X + r) * n.MetresPerStud
	end
	local home = assert(root.Parent, "world")
	local originals: { [Instance]: Instance } = {}
	for _, p in old:GetDescendants() do
		originals[p] = assert(p.Parent, p.Name)
	end
	root.Parent, old.Parent = nil, home
	local before = Snapshot.rows(old, false)
	local backup, ref = Mock.new("Folder"), Mock.new("ObjectValue")
	backup.Parent, ref.Parent = Mock.ServerStorage, Mock.ServerStorage
	ref.Value = one(paper, "Counter")
	assert(not pcall(api.prepare, old, survey.total(before)), "accepted referenced cabinet member")
	ref.Value = paper
	local preview = api.prepare(old, survey.total(before))
	assert(Snapshot.rows(old, false) == before and #preview.pages > 0, "mutating studio preview")
	for _, group in preview.stage:GetChildren() do
		print("Studio staged", group.Name, survey.inventory(group))
	end
	local after = preview.install(backup)
	assert(
		survey.total(after) == preview.after and ref.Value == paper and paper:IsDescendantOf(old),
		"forecast or retained shell"
	)
	for _, name in { "Ink", "InkRear", "InkWest" } do
		assert(Snapshot.take(one(walls, name)) == Snapshot.take(one(freshWalls, name)), name)
	end
	for _, name in { ROOM, "OpenOak", Ground.names.threshold } do
		assert(Snapshot.take(one(floors, name)) == Snapshot.take(one(freshFloors, name)), name)
	end
	local tol = k.Detail.JOINT_TOL * n.MetresPerStud
	local stock, glass, back, pull = -math.huge, math.huge, math.huge, -math.huge
	for _, item in paper:GetDescendants() do
		if item:IsA("BasePart") then
			local lo, hi = span(item)
			back, pull = math.min(lo, back), math.max(hi, pull)
			if item.Name == "Edge" then
				stock = math.max(hi, stock)
			elseif item.Name == "FixedLight" then
				glass = math.min(lo, glass)
			end
		end
	end
	assert(back >= Plan.rooms.StudioA.u0 + Plan.typical / 2 + 0.01 - tol, "west wall reveal")
	assert(glass < math.huge and stock > -math.huge and glass - stock >= 0.011 - tol, "paper enters glass")
	local returns = 0
	for _, item in studio:GetChildren() do
		if item.Name == "Tea" or item.Name == "Paper" then
			local cap = one(item, "Counter")
			assert(cap:IsA("BasePart"), cap.Name)
			local lo = span(cap)
			if lo < Plan.rooms.StudioA.u0 + 0.5 then
				assert(Snapshot.take(paper) == Snapshot.take(item), "west paper case")
			else
				assert(lo - pull >= 0.03 - tol, item.Name .. " return")
				returns += 1
			end
		end
	end
	assert(returns == 2, "missing paper or tea return")
	local out, lockedOut = survey.inventory(backup)
	local incoming, lockedIn = survey.inventory(one(backup, "Replacement"))
	assert(incoming == 0 and lockedIn == 0 and out - lockedOut == 111, "archive inventory")
	assert(api.restore(old, backup) == before and not pcall(api.restore, old, backup), "studio recovery")
	for p, parent in originals do
		assert(p.Parent == parent, "lost " .. p.Name)
	end
	print(
		"PASS Studio A aligned walls, floor, paper case, returns and recovery, outgoing/locked/stock gap",
		out,
		lockedOut,
		glass - stock
	)
	ref:Destroy()
	backup:Destroy()
	old:Destroy()
	root.Parent = home
end
return table.freeze({ check = check })
