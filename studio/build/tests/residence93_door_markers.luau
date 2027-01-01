--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Measure the finished markers against the physical heads and stroke.
local Mock = require("../../context/tests/seoul_mock")
local Door = require("../ResidenceDoor")
local Snapshot = require("../Snapshot")
local Plan = require("../Build/Residence93Plan")
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))
type Equivalent = (Instance, Instance, number) -> ()

local function supported(part: BasePart, beams: { BasePart }, tol: number)
	local count = 0
	for _, beam in beams do
		local relative = beam.CFrame:ToObjectSpace(part.CFrame)
		local p, size = relative.Position, beam.Size
		local width = math.abs(p.X) + part.Size.X / 2 <= size.X / 2 + tol
		local seated = math.abs(math.abs(p.Z) - (size.Z + part.Size.Y) / 2) <= tol
		local normal = math.abs(relative.UpVector.Z)
		if beam.Name == "PortalTrack" then
			width = math.abs(p.Z) + part.Size.X / 2 <= size.Z / 2 + tol
			seated = math.abs(math.abs(p.X) - (size.X + part.Size.Y) / 2) <= tol
			normal = math.abs(relative.UpVector.X)
		end
		if width and seated and math.abs(p.Y) + part.Size.Z / 2 <= size.Y / 2 + tol then
			assert(normal >= 1 - tol and beam.Locked, beam.Name)
			count += 1
		end
	end
	assert(count == 1, "marker off its fixed trim " .. part:GetFullName())
end

-- Travel translates every leaf along the sensor's X, so its highest point
-- in this frame covers the whole stroke, including reversals.
local function top(door: Model, sensor: BasePart): number
	local high = -math.huge
	for _, child in door:GetChildren() do
		if child:IsA("Model") and child:GetAttribute(Door.Travel) ~= nil then
			for _, p in child:GetDescendants() do
				if p:IsA("BasePart") then
					local cf = sensor.CFrame:ToObjectSpace(p.CFrame)
					local h = math.abs(cf.RightVector.Y) * p.Size.X
						+ math.abs(cf.UpVector.Y) * p.Size.Y
						+ math.abs(cf.LookVector.Y) * p.Size.Z
					high = math.max(high, cf.Position.Y + h / 2)
				end
			end
		end
	end
	assert(high > 0, door.Name)
	return high
end

local function measure(root: Folder, folder: Instance, n: Native, c: Kit)
	local walls = c.one(c.one(root, "Fitout"), "Architecture")
	local readers = c.one(c.one(c.one(c.one(root, "Craft"), "Gallery"), "ArchitecturalInlay"), "DoorHeads")
	local lobby = c.one(c.one(root, n.Kit.Residence.Core), n.Kit.Residence.Lobby)
	local tracks = c.parts(c.one(lobby, "CoreShell"), "PortalTrack")
	local heads: { [string]: { BasePart } } = {}
	local hidden: { [string]: boolean } = {}
	for _, wall in Plan.walls do
		for _, opening in wall.doors do
			if opening.leaves > 0 then
				heads[opening.name] = c.parts(c.one(walls, wall.name), "Transom")
				hidden[opening.name] = opening.concealed
			end
		end
	end
	local tol = n.Kit.Detail.JOINT_TOL
	local total, corridor, lights = 0, 0, 0
	local gap, lip, narrow, low = math.huge, math.huge, math.huge, math.huge
	local short, fine = 0, 0
	for _, door in root:GetDescendants() do
		if not door:HasTag(Door.Tag) then
			continue
		end
		assert(door:IsA("Model") and door.PrimaryPart ~= nil, door.Name)
		local sensor, beams = door.PrimaryPart, heads[door.Name]
		if not beams then
			assert(door:IsDescendantOf(lobby), door.Name)
			corridor += 1
			beams = tracks
		end
		local high = top(door, sensor)
		local group = c.one(folder, door.Name)
		local frames, lenses = c.parts(group, "BronzeRecess"), c.parts(group, "Diffuser")
		local reader = readers:FindFirstChild(door.Name)
		local lines = if reader then 2 else 1
		assert(#frames == 2 * lines and #lenses == #frames and #group:GetChildren() == 2 * #frames, door.Name)
		local front = 0
		for i, frame in frames do
			local lens = lenses[i]
			for _, p in { frame, lens } do
				assert(p:IsA("UnionOperation") and p.Anchored and #p:GetTags() == 0, p.Name)
				assert(not p.CanQuery and not p.CanTouch and not p.CanCollide and not p.CastShadow, p.Name)
				assert(p.Locked == (p == frame) and p.Locked == (p:GetAttribute(n.Kit.STRUCTURAL) == true), p.Name)
				local finish = if p == frame then n.P.Fin else n.P.Glow
				assert(p.Material == finish[1] and p.Color == finish[2] and p.Transparency == 0, p.Name)
				supported(p, beams, tol)
			end
			local centre = sensor.CFrame:PointToObjectSpace(frame.Position)
			front += if centre.Z > 0 then 1 else 0
			assert(math.abs(centre.X) + frame.Size.X / 2 <= sensor.Size.X / 2, door.Name)
			local base = centre.Y - frame.Size.Z / 2
			assert(base > sensor.Size.Y / 2 and base > high, door.Name)
			gap = math.min(gap, base - high)
			local delta = frame.CFrame:PointToObjectSpace(lens.Position)
			local depth = frame.Size.Y - lens.Size.Y
			assert(math.max(math.abs(delta.X), math.abs(delta.Z)) <= tol and depth > tol, lens.Name)
			assert(math.abs(delta.Y + math.sign(centre.Z) * depth / 2) <= tol, "recess faces away from head")
			assert(math.min(frame.Size.X - lens.Size.X, frame.Size.Z - lens.Size.Z) > tol, "unshielded lens")
			lip = math.min(lip, depth)
			if reader then
				for _, trim in reader:GetChildren() do
					assert(trim:IsA("BasePart"), trim.Name)
					local x = sensor.CFrame:PointToObjectSpace(trim.Position).X
					assert(math.abs(centre.X - x) > (frame.Size.X + trim.Size.X) / 2, trim.Name)
				end
			end
			if hidden[door.Name] then
				short, fine = math.max(short, lens.Size.X), math.max(fine, lens.Size.Z)
			else
				narrow, low = math.min(narrow, lens.Size.X), math.min(low, lens.Size.Z)
			end
		end
		assert(front == lines, "both approaches " .. door.Name)
		total += 1
		lights += #lenses
	end
	assert(total == #folder:GetChildren() and corridor == #tracks, "automatic doors only")
	assert(short > 0 and short < narrow and fine < low, "concealed entrance")
	print(
		"Door markers / corridor / diffusers / leaf gap m / recess m",
		total,
		corridor,
		lights,
		gap * n.MetresPerStud,
		lip * n.MetresPerStud
	)
end

local function check(root: Folder, n: Native, modules: { [string]: unknown }, equivalent: Equivalent)
	local api = modules.Residence93DoorMarkers :: typeof(require("../Build/Residence93DoorMarkers"))
	local craft = modules.Residence93Craft :: typeof(require("../Build/Residence93Craft"))
	local c = modules.Residence93CraftKit :: Kit
	local survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local fresh = c.one(root, api.root)
	measure(root, fresh, n, c)
	fresh.Parent = nil
	local parents: { [Instance]: Instance } = {}
	local children: { [Instance]: number } = {}
	for _, item in root:GetDescendants() do
		parents[item] = assert(item.Parent, item.Name)
		if item:IsA("Model") and item:HasTag(Door.Tag) then
			local sensor = assert(item.PrimaryPart, item.Name)
			children[item], children[sensor] = #item:GetChildren(), #sensor:GetChildren()
		end
	end
	local before = Snapshot.rows(root, false)
	local p = api.prepare(root, survey.total(before))
	assert(p.stage.Parent == nil and root:FindFirstChild(api.root) == nil, "stage altered apartment")
	assert(#p.pages > 0 and Snapshot.rows(p.stage, true) == p.rows, "marker forecast")
	local addition = c.one(c.one(p.stage, root:GetFullName()), api.root)
	equivalent(fresh, addition, n.Kit.Detail.JOINT_TOL)
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	local part = c.parts(addition:GetChildren()[1], "Diffuser")[1]
	part.CanQuery = true
	assert(not pcall(p.install, backup) and #backup:GetChildren() == 0, "changed query behavior")
	part.CanQuery = false
	local installed = p.install(backup)
	assert(survey.total(installed) == p.after and installed == Snapshot.rows(root, false), "installed forecast")
	assert(not pcall(api.prepare, root, p.after), "duplicate markers")
	assert(not pcall(craft.restore, root, backup) and c.one(root, api.root) == addition, "wrong journal")
	for item, parent in parents do
		assert(item.Parent == parent, item.Name)
	end
	for item, count in children do
		assert(#item:GetChildren() == count, item.Name)
	end
	assert(api.restore(root, backup) == before and addition:IsDescendantOf(backup), "marker recovery")
	assert(not pcall(api.restore, root, backup), "single-use journal")
	fresh.Parent = root
	print("PASS residence93 door marker seats, stroke, forecast and recovery")
end

return table.freeze({ check = check })
