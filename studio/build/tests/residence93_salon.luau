--!strict
-- Run with the bundled residence93.luau command. Recreate the surveyed
-- four-leaf stack, reader and seven-piece threshold in construction space.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Plan = require("../Build/Residence93Plan")
local Floor = require("../Build/ResidenceFloorsPlan")
local Door = require("../ResidenceDoor")
type Native = typeof(require("../Build/ResidenceNative"))
type Survey = typeof(require("../Build/Residence93FitoutSurvey"))
local function threshold(group: Instance, n: Native)
	local brass, slate, metal = n.P.Brass, n.P.BlackStone, n.P.Fin
	local function band(name: string, u: number, v: number, w: number, d: number, stock: typeof(brass))
		n.boxAt(group, name, u, v, Floor.top / 2, w, d, Floor.top, 0, stock, { decor = true, CastShadow = false })
	end
	for _, sign in { -1, 1 } do
		band(Floor.stock.String, 54.5 + sign * 2.488, -10.2, 0.024, 0.2, brass)
		band(Floor.stock.String, 54.5, -10.2 + sign * 0.088, 4.952, 0.024, brass)
		band(Floor.stock.Slate, 54.5, -10.2 + sign * 0.07, 4.952, 0.012, slate)
	end
	band(Floor.stock.Sill, 54.5, -10.2, 4.952, 0.128, metal)
	n.Kit.structural(group)
end

local function check(root: Folder, n: Native, modules: { [string]: unknown })
	local api = modules.Residence93SalonSwap :: typeof(require("../Build/Residence93SalonSwap"))
	local survey = modules.Residence93FitoutSurvey :: Survey
	local architecture = modules.Residence93Architecture :: typeof(require("../Build/Residence93Architecture"))
	local trim = modules.Residence93CraftGallery :: typeof(require("../Build/Residence93CraftGallery"))
	local craft = modules.Residence93CraftKit :: typeof(require("../Build/Residence93CraftKit"))
	local onFrame = modules.OnFrame :: typeof(require("../Build/OnFrame"))
	local door = modules.Residence93Doors :: typeof(require("../Build/Residence93Doors"))
	local k, one = n.Kit, survey.one
	local home, old = assert(root.Parent, "world"), Mock.new("Folder")
	old.Name = root.Name
	local fit = k.folder(old, survey.names.group)
	local walls, doors = k.folder(fit, "Architecture"), k.folder(fit, "Doors")
	local heads = n.model(k.folder(k.folder(k.folder(old, "Craft"), "Gallery"), "ArchitecturalInlay"), "DoorHeads")
	local sills = n.model(k.folder(k.folder(fit, "Finishes"), "Floors"), "Thresholds")
	local stack: Plan.Door = {
		name = "Salon",
		centre = 54.5,
		width = 5,
		pocket = 1.4,
		leaves = 4,
		side = 0,
		head = 4,
		concealed = false,
		framed = true,
	}
	local runs: { Plan.Wall } = {}
	for _, w in Plan.walls do
		if w.name == "SalonView" or w.name == "SalonTrack" then
			local prior: Plan.Wall = table.clone(w)
			if w.name == "SalonTrack" then
				prior.skin, prior.doors = "Oak", { stack }
				door.portal(doors, prior, stack)
			else
				prior.skin = "Glass"
			end
			architecture.partition(walls, prior, nil)
			table.insert(runs, prior)
		end
	end
	trim.thresholds(heads, craft.hosts(old), walls, runs)
	k.structural(heads)
	threshold(sills, n)
	onFrame.set(old, k.Building, k.Y0)
	local built = one(root, survey.names.group)
	local freshWalls = one(built, walls.Name)
	local dining = one(one(built, doors.Name), "Dining"):Clone()
	local dinner = one(one(built, doors.Name), "Dinner"):Clone()
	dining.Parent, dinner.Parent = doors, doors
	local stackModel, seal = one(doors, stack.name), one(one(walls, "SalonView"), "GlazingSeal")
	local originals: { [Instance]: Instance } = {}
	for _, item in old:GetDescendants() do
		originals[item] = assert(item.Parent, item.Name)
	end
	root.Parent = nil
	old.Parent = home
	local before = Snapshot.rows(old, false)
	local backup, link = Mock.new("Folder"), Mock.new("ObjectValue")
	backup.Parent, link.Parent = Mock.ServerStorage, Mock.ServerStorage
	link.Value = one(stackModel, "Sensor")
	assert(not pcall(api.prepare, old, survey.total(before)), "accepted referenced sensor")
	link.Value = seal
	local preview = api.prepare(old, survey.total(before))
	assert(Snapshot.rows(old, false) == before and #preview.pages > 0, "mutating preview")
	local incoming, fixed = survey.inventory(preview.stage)
	local leaf = one(stackModel, "Leaf2")
	local travel = leaf:GetAttribute(Door.Travel)
	leaf:SetAttribute(Door.Travel, nil)
	assert(not pcall(preview.install, backup) and #backup:GetChildren() == 0, "stale leaf")
	leaf:SetAttribute(Door.Travel, travel)
	local installed = preview.install(backup)
	local outgoing, locked = survey.inventory(backup)
	assert(survey.total(installed) == preview.after and incoming == fixed, "unlocked salon")
	assert(outgoing == 118 and locked == 65, "surveyed stack, glass, reader, threshold")
	for _, run in runs do
		local wall = one(walls, run.name)
		assert(Snapshot.rows(wall, true) == Snapshot.rows(one(freshWalls, run.name), true), run.name)
		assert(originals[wall] == walls, "wall model changed")
	end
	assert(link.Value == seal and seal:IsDescendantOf(walls), "exterior seal changed")
	assert(dining.Parent == doors and dinner.Parent == doors and #doors:GetChildren() == 2, "dining doors")
	assert(#heads:GetChildren() == 0 and #sills:GetChildren() == 0, "salon hardware survived")
	assert(not pcall(api.prepare, old, preview.after), "duplicate salon")
	assert(api.restore(old, backup) == before and not pcall(api.restore, old, backup), "salon recovery")
	for item, parent in originals do
		assert(item.Parent == parent, "lost original " .. item.Name)
	end
	link:Destroy()
	backup:Destroy()
	old:Destroy()
	root.Parent = home
	print(
		"PASS salon retained seal, dining doors, exact walls, hardware recovery, parts/locks out and in",
		outgoing,
		locked,
		incoming,
		fixed
	)
end
return table.freeze({ check = check })
