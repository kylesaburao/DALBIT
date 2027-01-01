--!strict
-- Edit only. Inspect the installed apartment before cutting pickup metadata.
-- A fresh, direct ServerStorage folder holds original ObjectValues by identity
-- and a stamp per owner. Restore can resume from either interrupted transfer.
local Survey = require("./Residence93FitoutSurvey")
local R = require("./Residence93")
local N = require("./Residence93Names")
local A, T = N.Attr, N.Tag
local DETAIL = "ResidencePropPart"
local ROOT, OWNER, MEMBER = "PickupResidence", "Owner", "Member"
local STATE, CUTTING, CUT, RESTORING, RESTORED = "State", "Cutting", "Cut", "Restoring", "Restored"

-- MOONLIGHT Edit survey of the installed fit-out. These names are confined
-- to the migration. In particular, Wagashi remains a room key.
local EXPECTED = table.freeze({ Glass = 6, Mix = 2, Sleeve = 16, Wagashi = 11, Mic = 2 } :: { [string]: number })
local STAMPS, DETAILS = 68, 420
local KEEP_BUTTONS, KEEP_DEVICES, KEEP_REFS = 539, 41, 604
export type Counts = {
	parts: number,
	buttons: number,
	devices: number,
	targets: number,
	details: number,
	keptButtons: number,
	keptDevices: number,
	keptRefs: number,
}
type Stamp = { kind: string, room: string, button: boolean, device: boolean }
type Plan = { stamps: { [BasePart]: Stamp }, links: { [ObjectValue]: BasePart } }

local function edit(root: Instance, backup: Folder?)
	local run = game:GetService("RunService")
	assert(run:IsStudio() and not run:IsRunning(), "Residence93PickupCut: Edit only")
	Survey.target(root)
	if backup ~= nil then
		assert(
			backup:IsA("Folder") and backup.Parent == game:GetService("ServerStorage"),
			"expected ServerStorage folder"
		)
	end
end

local function inventory(root: Instance): (Plan, Counts)
	local plan: Plan = { stamps = {}, links = {} }
	local counts: Counts = {
		parts = 0,
		buttons = 0,
		devices = 0,
		targets = 0,
		details = 0,
		keptButtons = 0,
		keptDevices = 0,
		keptRefs = 0,
	}
	local kept: { ObjectValue } = {}
	local touched: { [Instance]: boolean } = {}
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") then
			local kind = item:GetAttribute(A.Kind)
			local button, device = item:HasTag(T.Button), item:HasTag(T.Device)
			if type(kind) == "string" and EXPECTED[kind] ~= nil then
				local room = item:GetAttribute(A.Room)
				assert(type(room) == "string" and (button or device), "incomplete pickup stamp")
				assert(#item:GetTags() == (if button and device then 2 else 1), "shared pickup tag")
				for key in item:GetAttributes() do
					assert(key == A.Kind or key == A.Room, "shared pickup attribute " .. key)
				end
				plan.stamps[item] = { kind = kind, room = room, button = button, device = device }
				touched[item] = true
				counts.parts += 1
				counts.buttons += if button then 1 else 0
				counts.devices += if device then 1 else 0
			else
				counts.keptButtons += if button then 1 else 0
				counts.keptDevices += if device then 1 else 0
			end
		elseif item:IsA("ObjectValue") then
			local parent, value = item.Parent, item.Value
			assert(parent ~= nil and value ~= nil and value:IsDescendantOf(root), "unresolved residence link")
			local kind = parent:GetAttribute(A.Kind)
			if
				item.Name == DETAIL or (item.Name == N.Ref.Target and type(kind) == "string" and EXPECTED[kind] ~= nil)
			then
				assert(
					parent:IsA("BasePart") and value:IsA("BasePart") and #item:GetChildren() == 0,
					"unsafe pickup link"
				)
				plan.links[item] = parent
				touched[parent], touched[value] = true, true
				if item.Name == DETAIL then
					counts.details += 1
				else
					counts.targets += 1
				end
			else
				table.insert(kept, item)
			end
		end
	end
	counts.keptRefs = #kept
	for _, ref in kept do
		assert(
			not touched[assert(ref.Parent, "missing parent")] and not touched[assert(ref.Value, "missing value")],
			"shared pickup reference"
		)
	end
	assert(
		counts.keptButtons == KEEP_BUTTONS and counts.keptDevices == KEEP_DEVICES and counts.keptRefs == KEEP_REFS,
		"Residence93PickupCut: other controls or links changed"
	)
	return plan, counts
end

-- One target per pickup button and one button per output, including self
-- links. Extra display trim belongs to the same model as its decorative body.
local function validate(plan: Plan)
	local kinds: { [string]: number } = {}
	local sources, outputs, trim = {}, {}, {}
	local details, parts = 0, 0
	for ref, owner in plan.links do
		local value = ref.Value
		assert(value ~= nil and value:IsA("BasePart") and value.Parent == owner.Parent, "misdirected pickup link")
		if ref.Name == DETAIL then
			assert(value ~= owner and not trim[value], "shared pickup trim")
			trim[value] = true
			details += 1
		else
			local button, device = plan.stamps[owner], plan.stamps[value]
			assert(ref.Name == N.Ref.Target and button and button.button and device and device.device, "bad target")
			assert(button.kind == device.kind and button.room == device.room, "pickup mismatch")
			assert(not sources[owner] and not outputs[value], "duplicate pickup link")
			sources[owner], outputs[value] = true, true
			kinds[button.kind] = (kinds[button.kind] or 0) + 1
		end
	end
	for part, stamp in plan.stamps do
		assert(stamp.button == (sources[part] == true) and stamp.device == (outputs[part] == true), "orphan stamp")
		parts += 1
	end
	for kind, n in EXPECTED do
		assert(kinds[kind] == n, "Residence93PickupCut: unexpected " .. kind .. " count")
	end
	assert(parts == STAMPS and details == DETAILS, "Residence93PickupCut: unexpected pickup graph")
end

local function inspect(root: Instance): Counts
	edit(root)
	local plan, counts = inventory(root)
	if next(plan.stamps) ~= nil or next(plan.links) ~= nil then
		validate(plan)
	end
	return counts
end

local function record(root: Instance, backup: Folder, plan: Plan)
	assert(#backup:GetChildren() == 0 and next(backup:GetAttributes()) == nil, "used pickup journal")
	local journal = R.link(backup, ROOT, root)
	local slots: { [BasePart]: ObjectValue } = {}
	local function slot(part: BasePart): ObjectValue
		local found: ObjectValue? = slots[part]
		if found ~= nil then
			return found
		end
		local created = R.link(journal, OWNER, part)
		slots[part] = created
		return created
	end
	for part, stamp in plan.stamps do
		local entry = slot(part)
		entry:SetAttribute(A.Kind, stamp.kind)
		entry:SetAttribute(A.Room, stamp.room)
		entry:SetAttribute(T.Button, stamp.button)
		entry:SetAttribute(T.Device, stamp.device)
	end
	for link, owner in plan.links do
		R.link(slot(owner), MEMBER, link)
	end
end

local function transfer(root: Instance, backup: Folder, restore: boolean): Counts
	local journal = backup:FindFirstChild(ROOT)
	assert(journal and journal:IsA("ObjectValue") and journal.Value == root, "wrong pickup journal")
	local plan: Plan = { stamps = {}, links = {} }
	local slots: { [ObjectValue]: Instance } = {}
	for _, entry in journal:GetChildren() do
		assert(entry.Name == OWNER and entry:IsA("ObjectValue"), "bad pickup entry")
		local part = entry.Value
		assert(part and part:IsA("BasePart") and part:IsDescendantOf(root), "pickup owner moved")
		local kind = entry:GetAttribute(A.Kind)
		if kind ~= nil then
			local room = entry:GetAttribute(A.Room)
			assert(type(kind) == "string" and type(room) == "string" and plan.stamps[part] == nil, "bad pickup stamp")
			local live, key = part:GetAttribute(A.Kind), part:GetAttribute(A.Room)
			assert((live == nil or live == kind) and (key == nil or key == room), "conflicting control")
			plan.stamps[part] = {
				kind = kind,
				room = room,
				button = entry:GetAttribute(T.Button) == true,
				device = entry:GetAttribute(T.Device) == true,
			}
		end
		for _, pointer in entry:GetChildren() do
			assert(pointer.Name == MEMBER and pointer:IsA("ObjectValue"), "bad pickup slot")
			local link = pointer.Value
			assert(
				link and link:IsA("ObjectValue") and (link.Parent == part or link.Parent == pointer),
				"pickup link moved"
			)
			assert((plan.links[link] :: BasePart?) == nil, "duplicate pickup entry")
			plan.links[link], slots[link] = part, pointer
		end
	end
	validate(plan)
	backup:SetAttribute(STATE, if restore then RESTORING else CUTTING)
	for link, part in plan.links do
		link.Parent = if restore then part else slots[link]
	end
	for part, stamp in plan.stamps do
		part:SetAttribute(A.Kind, if restore then stamp.kind else nil)
		part:SetAttribute(A.Room, if restore then stamp.room else nil)
		for tag, present in { [T.Button] = stamp.button, [T.Device] = stamp.device } do
			if present then
				if restore then
					part:AddTag(tag)
				else
					part:RemoveTag(tag)
				end
			end
		end
	end
	local counts = inspect(root)
	assert(counts.parts == (if restore then STAMPS else 0), "incomplete pickup transfer")
	backup:SetAttribute(STATE, if restore then RESTORED else CUT)
	return counts
end

local function restore(root: Instance, backup: Folder): Counts
	edit(root, backup)
	local state = backup:GetAttribute(STATE)
	assert(state == CUTTING or state == CUT or state == RESTORING, "no active pickup cut")
	if state == CUT then
		assert(inspect(root).parts == 0, "pickup controls already present")
	end
	return transfer(root, backup, true)
end

local function apply(root: Instance, backup: Folder): Counts
	edit(root, backup)
	local plan = inventory(root)
	validate(plan)
	record(root, backup, plan)
	local ok, result = pcall(transfer, root, backup, false)
	if not ok then
		if backup:GetAttribute(STATE) == CUTTING then
			restore(root, backup)
		end
		error("Residence93PickupCut: " .. tostring(result))
	end
	return result
end

return table.freeze({ inspect = inspect, apply = apply, restore = restore })
