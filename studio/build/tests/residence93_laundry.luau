--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Exercise the real primary dressing room on the mock building frame.
local Snapshot = require("../Snapshot")
local Plan = require("../Build/Residence93Plan")
local Names = require("../Build/Residence93Names")
local Floor = require("../Build/ResidenceFloorsPlan")
local Home = require("../Build/ResidencePrivatePlan")
type Native = typeof(require("../Build/ResidenceNative"))
type Cases = typeof(require("../Build/Residence93EastCabinets"))

-- Surveyed west-facing stack and three-metre folding top from the Edit fixture.
local function original(c: Cases, bin: Folder)
	local u = Plan.rooms.DressingEast.u1 - (Plan.typical + c.machine.d) / 2
	c.appliance(bin, Names.Room.Primary, u, 27.721, 90, Floor.top, false)
	c.appliance(bin, Names.Room.Primary, u, 27.721, 90, Floor.top + c.machine.h, true)
	c.case(bin, 45.02, 27.584, 0, 2.995, 0.646, Home.counter, c.Stock.Towels)
end

local function check(root: Folder, n: Native, modules: { [string]: unknown }, storage: Instance)
	local api = modules.Residence93LaundrySwap :: typeof(require("../Build/Residence93LaundrySwap"))
	local laundry = modules.Residence93Laundry :: typeof(require("../Build/Residence93Laundry"))
	local c = modules.Residence93EastCabinets :: Cases
	local survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local onFrame = modules.OnFrame :: typeof(require("../Build/OnFrame"))
	local one, key = survey.one, laundry.names
	local suites = one(one(one(root, survey.names.group), "Suites"), "Suites")
	local room = one(one(suites, Names.Room.Primary), key.dressing)
	local expected = Snapshot.take(room)
	local retained: { [Instance]: Instance } = {}
	local fresh = n.Kit.folder(storage, "FreshLaundry")
	for _, item in room:GetChildren() do
		local cap = item:FindFirstChild(c.coat.top)
		local low = item.Name == c.Stock.Towels
			and cap
			and cap:IsA("BasePart")
			and cap.Size.X < laundry.linenWidth / n.MetresPerStud
		if item.Name == key.washer or item.Name == key.dryer or item.Name == key.back or low then
			item.Parent = fresh
		end
	end
	for _, item in room:GetDescendants() do
		retained[item] = assert(item.Parent, item.Name)
	end
	local bin = n.Kit.folder(storage, "OriginalLaundry")
	original(c, bin)
	onFrame.set(bin, n.Kit.Building, n.Kit.Y0)
	local originals = bin:GetChildren()
	for _, item in originals do
		item.Parent = room
	end
	local baseline = Snapshot.rows(root, false)
	local p = api.prepare(root, survey.total(baseline))
	local staged = one(p.stage, room:GetFullName())
	assert(Snapshot.take(staged) == Snapshot.take(fresh), "framed laundry differs from fresh assembly")
	assert(#originals == 3 and #staged:GetChildren() == 4 and #p.pages > 0, "laundry diff")
	local backup = n.Kit.folder(storage, "LaundryJournal")
	local cycle = one(one(staged, key.washer), "Cycle")
	local ref = one(cycle, Names.Ref.Target)
	assert(ref:IsA("ObjectValue"), "cycle target")
	local drum = ref.Value
	ref.Value = one(one(staged, key.dryer), "Drum")
	assert(not pcall(p.install, backup), "crossed machine controls")
	ref.Value = drum
	local counter = one(staged, c.Stock.Towels)
	local grip = one(assert(counter:FindFirstChild("SlidingFront")), "RecessedPull")
	local travel = grip:GetAttribute(Names.Attr.Travel) :: Vector3
	grip:SetAttribute(Names.Attr.Travel, travel / 2)
	assert(not pcall(p.install, backup), "short cabinet stroke")
	grip:SetAttribute(Names.Attr.Travel, travel)
	local controls = modules.Residence93 :: typeof(require("../Build/Residence93"))
	local other = controls.link(storage, Names.Ref.Target, one(room, key.washer))
	assert(not pcall(p.install, backup), "moved referenced washer")
	other:Destroy()
	assert(#backup:GetChildren() == 0 and not pcall(api.restore, root, backup), "foreign journal")
	assert(survey.total(p.install(backup)) == p.after and Snapshot.take(room) == expected, "laundry forecast")
	for item, home in retained do
		assert(item.Parent == home, "moved retained " .. item.Name)
	end
	for _, item in originals do
		assert(item:IsDescendantOf(backup), item.Name)
	end
	assert(api.restore(root, backup) == baseline, "laundry recovery")
	local again = api.prepare(root, survey.total(baseline))
	local second = n.Kit.folder(storage, "LaundrySecond")
	assert(survey.total(again.install(second)) == p.after, "laundry reinstall")
	assert(api.restore(root, second) == baseline, "laundry second recovery")
	second:Destroy()
	for _, item in originals do
		assert(item.Parent == room, item.Name)
		item.Parent = bin
	end
	for _, item in fresh:GetChildren() do
		item.Parent = room
	end
	backup:Destroy()
	bin:Destroy()
	fresh:Destroy()
	print("PASS primary laundry world diff, targets, identity, retained access and recovery")
end

return table.freeze({ check = check })
