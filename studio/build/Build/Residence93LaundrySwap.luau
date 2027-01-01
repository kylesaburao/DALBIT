--!strict
-- Refit the three south-corner models only. The tall linen case has the
-- same stock name as the folding case and must keep its original identity.
local N = require("./ResidenceNative")
local Names = require("./Residence93Names")
local Laundry = require("./Residence93Laundry")
local Cases = require("./Residence93EastCabinets")
local Survey = require("./Residence93FitoutSurvey")
local Swap = require("./Residence93FitoutSwap")
local Detail = require("./Residence93DetailSwap")
local OnFrame = require("./OnFrame")
local part = require("./Residence93CraftKit").part
local one, key = Survey.one, Laundry.names
local K, A = N.Kit, Names.Attr
local SUITES = "Suites"
local TOL = K.Detail.JOINT_TOL

local function dressing(root: Instance): Instance
	local suites = one(one(one(root, Survey.names.group), SUITES), SUITES)
	return one(one(suites, Names.Room.Primary), key.dressing)
end

local function cases(room: Instance): (Instance, Instance)
	local low: Instance?, high: Instance? = nil, nil
	for _, item in room:GetChildren() do
		if item.Name == Cases.Stock.Towels then
			local top = part(item, Cases.coat.top)
			if math.abs(top.Size.Z - Laundry.foldDepth / N.MetresPerStud) < TOL then
				assert(low == nil, "Residence93: duplicate folding case")
				low = item
			else
				assert(
					high == nil and math.abs(top.Size.Z - Laundry.depth / N.MetresPerStud) < TOL,
					"Residence93: linen case"
				)
				high = item
			end
		end
	end
	assert(low and high, "Residence93: missing dressing case")
	return low, high
end

local function inventory(model: Instance, count: number, links: number)
	local parts, locked, seats, lights = Survey.inventory(model)
	assert(model:IsA("Model") and parts == count and locked + seats + lights == 0, model.Name)
	assert(#model:GetDescendants() == parts + links, "Residence93: unexpected member in " .. model.Name)
end

local function linked(button: BasePart, kind: string, target: Instance)
	local ref = one(button, Names.Ref.Target)
	assert(button:HasTag(Names.Tag.Button) and button:GetAttribute(A.Kind) == kind, button.Name)
	assert(ref:IsA("ObjectValue") and ref.Value == target, "Residence93: changed link " .. button.Name)
end

local function machine(item: Instance): BasePart
	inventory(item, 16, 1)
	local cycle, drum = part(item, "Cycle"), part(item, "Drum")
	linked(cycle, Names.Device.Laundry, drum)
	assert(drum:HasTag(Names.Tag.Device) and drum:GetAttribute(A.Kind) == Names.Device.Laundry, item.Name)
	for _, p in { cycle, drum } do
		assert(p:GetAttribute(A.Room) == Names.Room.Primary, item.Name)
	end
	return drum
end

local function folding(item: Instance): BasePart
	inventory(item, 29, 4) -- two fronts and their target references
	local count = 0
	for _, front in item:GetChildren() do
		if front:IsA("Model") then
			local grip = part(front, "RecessedPull")
			linked(grip, Names.Slide.Cabinet, front)
			local travel = grip:GetAttribute(A.Travel)
			assert(typeof(travel) == "Vector3" and travel.X > 0, "Residence93: missing stroke")
			local panel = part(front, "Panel")
			local open = panel.Position + grip.CFrame:VectorToWorldSpace(travel)
			local stacked = false
			for _, pane in item:GetChildren() do
				if pane.Name == Cases.coat.pane and pane:IsA("BasePart") then
					local offset = pane.CFrame:PointToObjectSpace(open)
					if math.abs(offset.X) + math.abs(offset.Z) < TOL then
						stacked = true
					end
				end
			end
			assert(stacked, "Residence93: short folding case stroke")
			count += 1
		end
	end
	assert(count == 2, "Residence93: folding case fronts")
	return part(item, Cases.coat.top)
end

local function plan(root: Instance): Detail.Plan
	local room = dressing(root)
	local washer, dryer = one(room, key.washer), one(room, key.dryer)
	local counter, linen = cases(room)
	local bin = Instance.new("Folder")
	Laundry.build(bin)
	OnFrame.set(bin, K.Building, K.Y0)
	local low, high = one(bin, key.washer), one(bin, key.dryer)
	local fold, back = one(bin, Cases.Stock.Towels), one(bin, key.back)
	local added: { Swap.Addition } = {}
	for _, item in { low, high, fold, back } do
		item.Parent = nil
		table.insert(added, { item = item, home = room })
	end
	bin:Destroy()
	local function validate()
		local a, b = cases(room)
		assert(a == counter and b == linen and dressing(root) == room, "Residence93: changed dressing cases")
		assert(one(room, key.washer) == washer and one(room, key.dryer) == dryer, "Residence93: changed stack")
		assert(room:FindFirstChild(key.back) == nil, "Residence93: laundry already fitted")
		local top = folding(counter)
		for _, old in { washer, dryer } do
			local drum = machine(old)
			assert(top.CFrame:PointToObjectSpace(drum.Position).X > top.Size.X / 2, "Residence93: unexpected stack")
		end
		machine(low)
		machine(high)
		folding(fold)
		inventory(back, 3, 0)
	end
	return { target = room, removed = { washer, dryer, counter }, added = added, validate = validate }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, plan)
end

local function restore(root: Instance, backup: Folder): string
	local room = dressing(root)
	assert(Swap.replaces(backup, room), "Residence93: wrong dressing journal")
	return Detail.restore(root, backup, room)
end

return table.freeze({ prepare = prepare, restore = restore })
