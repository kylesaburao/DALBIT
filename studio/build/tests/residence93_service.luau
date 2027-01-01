--!strict
-- Run the bundled residence93.luau command. Check actual contacts in the
-- installed building frame, then exercise the reversible single addition.
local Mock = require("../../context/tests/seoul_mock")
local Drive = require("../../services/ReplicatedStorage/DalbitShared/ResidenceVacuum")
local Staff = require("../../services/ReplicatedStorage/DalbitShared/ResidenceStaff")
local Snapshot = require("../Snapshot")
local Floor = require("../Build/ResidenceFloorsPlan").top
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))
type Equivalent = (Instance, Instance, number) -> ()
local WIDTH, HEIGHT = 0.85, 1.85 -- reserve shoulder turns and head clearance in metres

local function fitted(folder: Instance, n: Native, c: Kit, world: CFrame)
	local scale = n.MetresPerStud
	local tol = scale * n.Kit.Detail.JOINT_TOL
	local docks = c.one(folder, Drive.Docks)
	assert(#docks:GetChildren() == #Drive.Routes and #folder:GetChildren() == #Staff.rounds + 1, "service count")
	for _, path in Drive.Routes do
		assert(#c.parts(c.one(docks, path.name), "ChargingContact") == 2, "vacuum contacts")
	end
	for _, round in Staff.rounds do
		local cabinet = c.one(folder, round.name)
		local home = round.home
		local frame = world * n.cf(home.u, home.v, Floor, math.deg(home.yaw))
		local contacts = c.parts(cabinet, "ChargingContact")
		local x = 0
		for _, p in contacts do
			local q = frame:PointToObjectSpace(p.Position) * scale
			assert(math.abs(q.Z - p.Size.Y * scale / 2 - Staff.Contact) < tol, "charger meets back")
			assert(math.abs(q.Y - Staff.Terminal) < tol, "charger height")
			-- DataCentreRobotRig's key projects 5 mm beyond the terminal.
			local half = p.Size.X * scale / 2
			assert(q.X - half > -0.03 + 0.021 / 2, "FeedKey clearance")
			assert(math.abs(q.X) + half < 0.099 / 2 and p.Size.Z * scale < 0.018, "inside terminal")
			x += q.X
		end
		assert(#contacts == 2 and math.abs(x) < tol, "centred pair")
		local divider = c.part(cabinet, "Divider")
		assert((frame:PointToObjectSpace(divider.Position).X - divider.Size.X / 2) * scale > WIDTH / 2, "tool aisle")
		for _, cheek in c.parts(cabinet, "Cheek") do
			local pos = frame:PointToObjectSpace(cheek.Position)
			assert((math.abs(pos.X) - cheek.Size.X / 2) * scale > WIDTH / 2, "straight departure")
		end
		local cap = c.part(cabinet, "Cap")
		assert((frame:PointToObjectSpace(cap.Position).Y - cap.Size.Y / 2) * scale > HEIGHT, "headroom")
		assert(#c.parts(cabinet, "Tool") == 2 and #c.parts(cabinet, "CleanSleeve") == 5, "tool issue")
		local shelf = c.parts(cabinet, "ReturnBin")
		local slots = c.parts(cabinet, "UsedDusterSlot")
		assert(#slots == 3 and #slots == #shelf, "used duster returns")
		for i, slot in slots do
			local bin = shelf[i]
			local p = bin.CFrame:PointToObjectSpace(slot.Position)
			assert(math.abs(p.Y - (bin.Size.Y + slot.Size.Y) / 2) < n.Kit.Detail.JOINT_TOL, "slot register")
			assert((p.Z + (bin.Size.Z - slot.Size.Z) / 2) * scale > 0.25, "slot depth")
		end
	end
end

local function check(root: Folder, n: Native, modules: { [string]: unknown }, equivalent: Equivalent)
	local api = modules.Residence93Service :: typeof(require("../Build/Residence93Service"))
	local survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local c = modules.Residence93CraftKit :: Kit
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local fresh = c.one(root, api.root)
	fitted(fresh, n, c, frame.cframe(n.Kit.Building, n.Kit.Y0))
	fresh.Parent = nil
	local before = Snapshot.rows(root, false)
	local p = api.prepare(root, survey.total(before))
	local folder = c.one(c.one(p.stage, root:GetFullName()), api.root)
	assert(p.stage.Parent == nil and #p.pages > 0 and p.rows == Snapshot.rows(p.stage, true), "service preview")
	equivalent(fresh, folder, n.Kit.Detail.JOINT_TOL)
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	local test = c.part(c.one(folder, Staff.rounds[1].name), "ChargingPlate")
	test.CanQuery = true
	assert(not pcall(p.install, backup) and #backup:GetChildren() == 0, "reject changed contact")
	test.CanQuery = false
	local installed = p.install(backup)
	assert(survey.total(installed) == p.after and c.one(root, api.root) == folder, "single added service owner")
	assert(not pcall(api.prepare, root, p.after), "duplicate service addition")
	assert(api.restore(root, backup) == before and folder:IsDescendantOf(backup), "restore exact residence")
	assert(not pcall(api.restore, root, backup), "journal single use")
	fresh.Parent = root
	backup:Destroy()
	print("PASS fitted service cupboards, contacts, preview, install and recovery")
end
return table.freeze({ check = check, width = WIDTH, height = HEIGHT })
