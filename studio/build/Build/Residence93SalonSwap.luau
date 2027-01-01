--!strict
-- Close the existing salon partition in Edit. Preserve the two wall models,
-- exterior seal, crown laps and adjoining finishes. Install before the
-- door markers so that only the retained heads receive their fittings.
local N = require("./ResidenceNative")
local Plan = require("./Residence93Plan")
local Floor = require("./ResidenceFloorsPlan")
local Architecture = require("./Residence93Architecture")
local Finish = require("./Residence93Finishes")
local Gallery = require("./Residence93CraftGallery")
local Ground = require("./Residence93FinishesPlan")
local Survey = require("./Residence93FitoutSurvey")
local Detail = require("./Residence93DetailSwap")
local Swap = require("./Residence93FitoutSwap")
local Door = require("../ResidenceDoor")
local Doors = require("./Residence93Doors")
local Markers = require("./Residence93DoorMarkers")
local Frame = require("../BuildingFrame")
local OnFrame = require("./OnFrame")
local K, M, one = N.Kit, N.MetresPerStud, Survey.one
local SALON = Plan.salon
local FIT, WALLS = Survey.names.group, Gallery.names.architecture
local HEADS, FINISHES = "DoorHeads", "Finishes"
local FOOT = SALON.foot
local HALF = Plan.typical / 2
local TOL = K.Detail.JOINT_TOL * M
local AXIS = Frame.cframe(K.Building, K.Y0) * N.cf((FOOT.lo + FOOT.hi) / 2, Plan.rooms.Garden.v0, 0)
local WIDTH = FOOT.hi - FOOT.lo

local function bare(part: Instance)
	assert(#part:GetChildren() == 0 and #part:GetTags() == 0, "Residence93Salon: attachment " .. part.Name)
end

-- Identify the seven inlays by their fitted position. Validate their
-- clipped edges, combined area and stock before moving any member.
local function threshold(group: Instance, removed: { Instance })
	local count: { [string]: number } = { [Floor.stock.String] = 4, [Floor.stock.Slate] = 2, [Floor.stock.Sill] = 1 }
	local area = 0
	for _, p in group:GetChildren() do
		assert(p:IsA("BasePart"), "Residence93Salon: unexpected threshold")
		local cf = AXIS:ToObjectSpace(p.CFrame)
		local q = cf.Position * M
		if math.abs(q.X) > WIDTH / 2 or math.abs(q.Z) > HALF then
			continue
		end
		bare(p)
		local size = p.Size * M
		assert(p.Locked and p:GetAttribute(K.STRUCTURAL) and p.Transparency == 0, p.Name)
		assert(math.abs(cf.RightVector.X) > 1 - TOL and math.abs(cf.UpVector.Y) > 1 - TOL, p.Name)
		assert(math.abs(q.Y - Floor.top / 2) < TOL and math.abs(size.Y - Floor.top) < TOL, p.Name)
		assert(math.abs(q.X) + size.X / 2 <= WIDTH / 2 + TOL and math.abs(q.Z) + size.Z / 2 <= HALF + TOL, p.Name)
		count[p.Name] = assert(count[p.Name], p.Name) - 1
		area += size.X * size.Z
		table.insert(removed, p)
	end
	for name, left in count do
		assert(left == 0, "Residence93Salon: changed threshold " .. name)
	end
	assert(math.abs(area - WIDTH * Plan.typical) < TOL, "Residence93Salon: incomplete floor rebate")
end

local function hardware(portal: Instance, reader: Instance)
	assert(portal:IsA("Model") and portal:HasTag(Door.Tag) and #portal:GetChildren() == 5, "salon stack")
	local sensor = assert(portal.PrimaryPart, "salon sensor")
	assert(sensor.Parent == portal and sensor.Name == Doors.sensor and sensor.Transparency == 1, sensor.Name)
	local at = AXIS:PointToObjectSpace(sensor.Position) * M
	assert(math.abs(at.X) < TOL and math.abs(at.Z) < TOL and math.abs(sensor.Size.X * M - WIDTH) < TOL, sensor.Name)
	bare(sensor)
	for i = 1, 4 do
		local leaf = one(portal, "Leaf" .. i)
		assert(
			leaf:IsA("Model") and leaf.PrimaryPart and #leaf:GetChildren() == (if i % 2 == 1 then 15 else 11),
			leaf.Name
		)
		local closed = leaf:GetAttribute(Door.Closed)
		assert(typeof(closed) == "CFrame" and type(leaf:GetAttribute(Door.Travel)) == "number", leaf.Name)
		assert(
			((sensor.CFrame * closed).Position - leaf.PrimaryPart.Position).Magnitude <= K.Detail.JOINT_TOL,
			leaf.Name
		)
		for _, p in leaf:GetChildren() do
			assert(p:IsA("BasePart") and not p.Locked, p.Name)
			bare(p)
		end
	end
	local count: { [string]: number } = { Reader = 2, SensorBrow = 2, Shoulder = 2 }
	for _, p in reader:GetChildren() do
		assert(p:IsA("BasePart") and p.Locked, p.Name)
		bare(p)
		count[p.Name] = assert(count[p.Name], p.Name) - 1
	end
	for name, left in count do
		assert(left == 0, "Residence93Salon: changed reader " .. name)
	end
end

local function assemble(root: Instance): Detail.Plan
	local fit = one(root, FIT)
	local walls = one(fit, WALLS)
	local gallery = one(one(root, require("./Residence93Craft").root), Survey.names.gallery)
	local portal = one(one(fit, Survey.names.doors), Ground.names.salon)
	local reader = one(one(one(gallery, Gallery.names.solid), HEADS), Ground.names.salon)
	local floors = one(one(fit, FINISHES), Finish.names.floor)
	local removed: { Instance } = { portal, reader }
	local added: { Swap.Addition } = {}
	threshold(one(floors, Ground.names.threshold), removed)
	local holder = Instance.new("Folder")
	for _, w in Plan.walls do
		if w.name ~= SALON.track and w.name ~= SALON.view then
			continue
		end
		local home = one(walls, w.name)
		assert(#home:GetChildren() == (if w.name == SALON.track then 43 else 10), "changed salon wall " .. w.name)
		local panes = 0
		for _, p in home:GetChildren() do
			assert(p:IsA("BasePart") and p.Locked and p:GetAttribute(K.STRUCTURAL), p.Name)
			bare(p)
			if p.Name == Architecture.names.glazing then
				assert(p.Transparency > 0 and p.Transparency < 1, p.Name)
				panes += 1
			end
			if p.Name ~= Architecture.names.seal then
				table.insert(removed, p)
			end
		end
		assert(panes == (if w.name == SALON.track then 0 else 3), w.name)
		Architecture.partition(holder, w, nil)
	end
	assert(#removed == 61 and #holder:GetChildren() == 2, "Residence93Salon: incomplete partition")
	OnFrame.set(holder, K.Building, K.Y0)
	for _, panel in holder:GetChildren() do
		local home = one(walls, panel.Name)
		for _, p in panel:GetChildren() do
			assert(p:IsA("BasePart") and p.Transparency == 0 and p.Locked, p.Name)
			if p.Name == Architecture.names.seal then
				local seal = one(home, p.Name)
				assert(seal:IsA("BasePart") and (seal.Size - p.Size).Magnitude < K.Detail.JOINT_TOL, p.Name)
				assert((seal.Position - p.Position).Magnitude < K.Detail.JOINT_TOL, "salon seal moved")
			else
				p.Parent = nil
				table.insert(added, { item = p :: Instance, home = home })
			end
		end
	end
	holder:Destroy()
	local function validate()
		assert(not root:FindFirstChild(Markers.root), "Residence93Salon: close the salon before installing markers")
		hardware(portal, reader)
		for _, item in removed do
			if item:IsA("BasePart") then
				bare(item)
			end
		end
	end
	return { target = root, removed = removed, added = added, validate = validate }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, assemble)
end

local function restore(root: Instance, backup: Folder): string
	local walls = one(one(root, FIT), WALLS)
	assert(Swap.replaces(backup, one(walls, SALON.track)), "Residence93Salon: wrong journal")
	return Detail.restore(root, backup, root)
end

return table.freeze({ prepare = prepare, restore = restore })
