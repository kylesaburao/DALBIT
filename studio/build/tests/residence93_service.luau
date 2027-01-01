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
local WIDTH, HEIGHT = 2 * Staff.HalfWidth, 1.85 -- shoulder turns and head clearance in metres
local walls: { [string]: string } = { Gardener = "PrepSouth", Housekeeper = "Ink", Technician = "Equipment" }
local axis = Mock.load("return CFrame.new", "axis", {})

-- Resolve the cabinet's outward normal in each wall part's own axes.
-- Linen panels stand on edge. Their thickness runs along local Y.
-- Keep the signed error so a buried back cannot pass as touching.
local function faceGap(surface: Instance, point: Vector3, normal: Vector3): number
	local closest = math.huge
	for _, p in surface:GetChildren() do
		if not p:IsA("BasePart") or (p.Name ~= "LinenPanel" and p.Name ~= "Lining" and p.Name ~= "Plinth") then
			continue
		end
		local a, d = p.CFrame:PointToObjectSpace(point), p.CFrame:VectorToObjectSpace(normal)
		local h = p.Size / 2
		local gap = math.huge
		if math.abs(d.X) > 0.99999 and math.abs(a.Y) <= h.Y and math.abs(a.Z) <= h.Z then
			gap = a.X * math.sign(d.X) - h.X
		elseif math.abs(d.Y) > 0.99999 and math.abs(a.X) <= h.X and math.abs(a.Z) <= h.Z then
			gap = a.Y * math.sign(d.Y) - h.Y
		elseif math.abs(d.Z) > 0.99999 and math.abs(a.X) <= h.X and math.abs(a.Y) <= h.Y then
			gap = a.Z * math.sign(d.Z) - h.Z
		end
		if math.abs(gap) < math.abs(closest) then
			closest = gap
		end
	end
	return closest
end

-- Measure outer walnut, not the charging plate. Each cheek and the
-- centre must land on permanent finished wall, clear of door pockets.
local function bearing(root: Folder, folder: Instance, n: Native, c: Kit)
	local architecture = c.one(c.one(root, "Fitout"), "Architecture")
	local scale = n.MetresPerStud
	for name, wall in walls do
		local case = c.one(folder, name)
		local back = c.part(case, "WalnutBack")
		local surface = c.one(architecture, wall)
		local largest = 0
		local normal = back.CFrame.LookVector
		local offset = normal * (0.004 / scale)
		local samples = { -0.48, 0, 0.48 }
		for _, x in samples do
			for _, y in samples do
				local point = (back.CFrame * axis(back.Size.X * x, back.Size.Y * y, back.Size.Z / 2)).Position
				largest = math.max(largest, math.abs(faceGap(surface, point, normal)))
				assert(faceGap(surface, point + offset, normal) > n.Kit.Detail.JOINT_TOL, "missed gap " .. wall)
				assert(faceGap(surface, point - offset, normal) < -n.Kit.Detail.JOINT_TOL, "missed intrusion " .. wall)
			end
		end
		assert(largest < n.Kit.Detail.JOINT_TOL, "unsupported back " .. wall)
		local plate = c.part(case, "ChargingPlate")
		local x = back.CFrame:PointToObjectSpace(plate.Position).X
		for _, reed in c.parts(case, "Reed") do
			local p = back.CFrame:PointToObjectSpace(reed.Position)
			assert(p.Z < 0 and math.abs(p.X - x) > (reed.Size.X + plate.Size.X) / 2, "reed behind wall or charger")
		end
		print(name, wall, "maximum rear gap in metres", largest * scale)
	end
end

-- The additive journal still points at this folder. Model the released
-- positions and outward reeds on its three cabinets before the migration.
local function released(folder: Instance, n: Native, c: Kit, world: CFrame)
	local sites = { { 45.6, 8.12, 90 }, { -24, 21.28, 0 }, { -54.38, 2.12, 90 } }
	for i, round in Staff.rounds do
		local case = c.one(folder, round.name)
		local site, home = sites[i], round.home
		local old = world * n.cf(site[1], site[2], Floor, site[3])
		local new = world * n.cf(home.u, home.v, Floor, math.deg(home.yaw))
		for _, p in case:GetChildren() do
			assert(p:IsA("BasePart"), p.Name)
			p.CFrame = old * new:ToObjectSpace(p.CFrame)
		end
		local back = c.part(case, "WalnutBack")
		for _, p in c.parts(case, "Reed") do
			local q = back.CFrame:PointToObjectSpace(p.Position)
			p.CFrame = back.CFrame * axis(0, 0, -2 * q.Z) * back.CFrame:ToObjectSpace(p.CFrame)
		end
	end
end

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
	local world = frame.cframe(n.Kit.Building, n.Kit.Y0)
	fitted(fresh, n, c, world)
	bearing(root, fresh, n, c)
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
	released(folder, n, c, world)
	local baseline = Snapshot.rows(root, false)
	local journals = {}
	for _ = 1, 2 do
		local journal = Mock.new("Folder")
		journal.Parent = Mock.ServerStorage
		table.insert(journals, journal)
		local move = api.prepareRelocation(root, survey.total(baseline))
		local preview = c.one(move.stage, folder:GetFullName())
		assert(#move.pages > 0 and survey.inventory(preview) == 188, "relocation scope")
		equivalent(fresh, preview, n.Kit.Detail.JOINT_TOL)
		local result = move.install(journal)
		assert(c.one(root, api.root) == folder and result == installed, "service identity and fresh snapshot")
		assert(not pcall(api.prepareRelocation, root, move.after), "repeat relocation accepted")
		assert(not pcall(api.restoreRelocation, root, backup), "accepted additive journal")
		assert(api.restoreRelocation(root, journal) == baseline, "historic service recovery")
		assert(backup:GetAttribute("State") == "Installed", "additive journal changed")
	end
	for _, journal in journals do
		journal:Destroy()
	end
	assert(api.restore(root, backup) == before and folder:IsDescendantOf(backup), "restore exact residence")
	assert(not pcall(api.restore, root, backup), "journal single use")
	fresh.Parent = root
	backup:Destroy()
	print("PASS fitted service cupboards, contacts, preview, install and recovery")
end
return table.freeze({ check = check, width = WIDTH, height = HEIGHT })
