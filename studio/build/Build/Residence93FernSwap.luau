--!strict
-- Exchange the Fern study in Edit. Leave the four planted canopies, their
-- journals, the opening sensor and the joinery in the bedroom in place.
local N = require("./ResidenceNative")
local Survey = require("./Residence93FitoutSurvey")
local Swap = require("./Residence93FitoutSwap")
local Detail = require("./Residence93DetailSwap")
local Privacy = require("./Residence93Privacy")
local Frame = require("../BuildingFrame")
local OnFrame = require("./OnFrame")
local Plan = require("./Residence93Plan")
local Ground = require("./Residence93FinishesPlan")
local Floors = require("./ResidenceFloorsPlan")
local Finishes = require("./Residence93Finishes")
local Suites = require("./Residence93SuitesWest")
local Craft = require("./Residence93CraftSuites")
local C = require("./Residence93CraftKit")
local Names = require("./Residence93Names")
local K, one = N.Kit, Survey.one
local SUITES, STUDY, TREE = "Suites", "FernStudy", "Planter"
local ROOM = Names.Room.Suite02
local FIT = Survey.names.group

local function room(fitout: Instance): Instance
	return one(one(one(one(fitout, SUITES), SUITES), ROOM), STUDY)
end

local function occupants(study: Instance, places: number)
	local _, _, seats, lights = Survey.inventory(study)
	assert(seats == places and lights == 1, "Residence93Fern: seat or lamp inventory")
	local pairs, recliners = 0, 0
	for _, item in study:GetDescendants() do
		if item:IsA("Light") then
			assert(item:HasTag(Names.Tag.Light) and item:GetAttribute(Names.Attr.Room) == ROOM, "Fern lamp")
		elseif item:IsA("Seat") then
			assert(item:HasTag(Names.Tag.Seat), "Fern seat")
			if item:GetAttribute(Names.Attr.Kind) == Names.Pose.Recline then
				assert(item:GetAttribute(Names.Attr.LongPad) == 0, "Fern footrest")
				recliners += 1
			else
				assert(item:GetAttribute(Names.Attr.Kind) == Names.Pose.Sit, "Fern seat pose")
			end
			local link = item:FindFirstChild(Names.Ref.Partner)
			if link then
				assert(link:IsA("ObjectValue") and link.Value and link.Value:IsDescendantOf(study), "Fern partner")
				local back = one(link.Value, Names.Ref.Partner)
				assert(back:IsA("ObjectValue") and back.Value == item and link.Value ~= item, "Fern reverse link")
				pairs += 1
			end
		end
	end
	assert(pairs == 2 and recliners == places - 3, "Residence93Fern: paired and supported reading places")
end

local function inventory(group: Instance, expected: { [string]: number }, removed: { Instance }, edge: CFrame?)
	for _, item in group:GetChildren() do
		if edge ~= nil then
			assert(item:IsA("BasePart"), "Residence93Fern: unexpected trim group")
			-- Ground +V is local -Z. The matching rails and card slip
			-- share their parent with the bed and its nightstands.
			if edge:PointToObjectSpace(item.Position).Z >= 0 then
				continue
			end
			assert(not item.CanCollide and not item.CanTouch and not item.CanQuery and not item.Locked, item.Name)
		else
			assert(item:IsA("Model"), "Residence93Fern: expected furniture")
		end
		local count = expected[item.Name]
		assert(count and count > 0, "Residence93Fern: unexpected " .. item.Name)
		expected[item.Name] = count - 1
		if item.Name ~= TREE then
			table.insert(removed, item)
		end
	end
	for name, remaining in expected do
		assert(remaining == 0, "Residence93Fern: missing " .. name)
	end
end

local function assemble(root: Instance): Detail.Plan
	local fitout = one(root, FIT)
	local study = room(fitout)
	local trim = one(one(one(root, "Craft"), SUITES), ROOM)
	local floors = one(one(fitout, "Finishes"), Finishes.names.floor)
	local floor = one(floors, Ground.names.fern)
	local removed: { Instance } = {}
	local added: { Swap.Addition } = {}
	local panels = Privacy.inserts(fitout, { [Plan.panel.walnut] = true }, removed, added)
	assert(#removed == 7, "Residence93Fern: six fixed panels and one leaf")
	local edge = Frame.cframe(K.Building, K.Y0) * N.cf(0, Plan.rooms.Fern.v0, 0)
	inventory(study, { Table = 1, BoundRug = 1, Bench = 1, Shelving = 1, Planter = 4 }, removed, nil)
	inventory(trim, { ThroughRail = 2, Peg = 4, CardSlot = 1, Slip = 1 }, removed, edge)
	table.insert(removed, floor)
	local function validate()
		panels()
		occupants(study, 3)
		local counts = { [Floors.stock.Border] = 15, [Floors.stock.String] = 12, [Floors.stock.Paver] = 77 }
		for _, p in floor:GetChildren() do
			assert(p:IsA("BasePart") and p.Locked and not p.CanCollide and counts[p.Name], "Fern floor stock")
			counts[p.Name] -= 1
		end
		for name, remaining in counts do
			assert(remaining == 0, "Residence93Fern: changed " .. name)
		end
	end
	local holder = Instance.new("Folder")
	local fresh = N.model(K.folder(holder, FIT), STUDY)
	Suites.fern(fresh)
	occupants(fresh, 4)
	local joinery = N.model(holder, ROOM)
	Craft.workroom(joinery, C.hosts(holder), fresh)
	local oak = Finishes.buildFern(holder)
	OnFrame.set(holder, K.Building, K.Y0)
	local function add(item: Instance, home: Instance)
		item.Parent = nil
		table.insert(added, { item = item, home = home })
	end
	for _, item in fresh:GetChildren() do
		add(item, study)
	end
	for _, item in joinery:GetChildren() do
		add(item, trim)
	end
	add(oak, floors)
	holder:Destroy()
	return { target = root, removed = removed, added = added, validate = validate }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, assemble)
end

local function restore(root: Instance, backup: Folder): string
	assert(Swap.replaces(backup, room(one(root, FIT))), "Residence93Fern: wrong journal")
	return Detail.restore(root, backup, root)
end

return table.freeze({ prepare = prepare, restore = restore })
