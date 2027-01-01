--!strict
-- Edit-only moves of fitted parts. Retain their instances, tags, parent
-- models and control links. A withdrawn board may be kept in its slot
-- only when it has no children, tags or incoming links. The preview is
-- detached and never supplies replacement instances.
local K = require("../Kit")
local Snapshot = require("../Snapshot")
local Survey = require("./Residence93FitoutSurvey")
local Detail = require("./Residence93DetailSwap")
local TRAVEL = require("./Residence93Names").Attr.Travel
local OWNER, STATE, ROOT, SLOT, HOME = "PoseOwner", "State", "Target", "Piece", "Home"
local BEFORE, AFTER, COUNT = "Baseline", "Forecast", "Entries"
local MOVING, DONE, REMOVING, RESTORED = "Moving", "Installed", "Restoring", "Restored"
local FRAME, SIZE, STROKE, ARCHIVE = "OriginalPose", "OriginalSize", "OriginalTravel", "Withdrawn"
local SIZED, MOTORIZED = "Resize", "Redirect"

export type Change = { part: BasePart, cf: CFrame, size: Vector3?, travel: Vector3?, archive: boolean? }
type Record = { original: Change, home: Instance, slot: ObjectValue? }
type Entry = Record & { change: Change }

local function set(part: BasePart, change: Change)
	if change.size ~= nil then
		part.Size = change.size
	end
	part.CFrame = change.cf
	if change.travel ~= nil then
		part:SetAttribute(TRAVEL, change.travel)
	end
end

local function matches(p: BasePart, change: Change): boolean
	return p.CFrame == change.cf
		and (change.size == nil or p.Size == change.size)
		and (change.travel == nil or p:GetAttribute(TRAVEL) == change.travel)
end

local function reference(parent: Instance, name: string, member: Instance): ObjectValue
	local slot = Instance.new("ObjectValue")
	slot.Name, slot.Value, slot.Parent = name, member, parent
	return slot
end

local function record(backup: Folder, root: Instance, owner: string, entries: { Entry }, before: string, after: string)
	assert(#backup:GetChildren() == 0 and next(backup:GetAttributes()) == nil, "Pose: used journal")
	backup:SetAttribute(OWNER, owner)
	backup:SetAttribute(BEFORE, before)
	backup:SetAttribute(AFTER, after)
	backup:SetAttribute(COUNT, #entries)
	reference(backup, ROOT, root)
	for _, e in entries do
		local old = e.original
		local slot = reference(backup, SLOT, old.part)
		reference(slot, HOME, e.home)
		slot:SetAttribute(FRAME, old.cf)
		slot:SetAttribute(SIZE, old.size)
		slot:SetAttribute(STROKE, old.travel)
		slot:SetAttribute(SIZED, old.size ~= nil)
		slot:SetAttribute(MOTORIZED, old.travel ~= nil)
		slot:SetAttribute(ARCHIVE, e.change.archive == true)
		e.slot = slot
	end
	backup:SetAttribute(STATE, MOVING)
end

local function vector(slot: ObjectValue, key: string, flag: string): Vector3?
	local value = slot:GetAttribute(key)
	assert(slot:GetAttribute(flag) == (value ~= nil), "Pose: missing metadata " .. key)
	assert(value == nil or typeof(value) == "Vector3", "Pose: invalid " .. key)
	return value :: Vector3?
end

local function read(root: Instance, backup: Folder, owner: string): { [BasePart]: Record }
	local pointer = Survey.one(backup, ROOT)
	assert(
		pointer:IsA("ObjectValue") and pointer.Value == root and backup:GetAttribute(OWNER) == owner,
		"Pose: wrong journal"
	)
	local old: { [BasePart]: Record } = {}
	local count = 0
	for _, slot in backup:GetChildren() do
		if slot == pointer then
			continue
		end
		assert(slot:IsA("ObjectValue") and slot.Name == SLOT, "Pose: missing piece")
		local p = slot.Value
		local home = Survey.one(slot, HOME)
		assert(p and p:IsA("BasePart") and not old[p] and home:IsA("ObjectValue"), "Pose: broken identity")
		local parent = home.Value
		assert(parent and (parent == root or parent:IsDescendantOf(root)), "Pose: detached owner")
		local archived = slot:GetAttribute(ARCHIVE)
		assert(typeof(archived) == "boolean", "Pose: unknown disposition")
		assert(p.Parent == parent or (p.Parent == slot and archived), "Pose: displaced part")
		local cf, size, travel = slot:GetAttribute(FRAME), vector(slot, SIZE, SIZED), vector(slot, STROKE, MOTORIZED)
		assert(typeof(cf) == "CFrame", "Pose: original frame")
		local original: Change = { part = p, cf = cf, size = size, travel = travel, archive = archived }
		old[p] = { original = original, home = parent, slot = slot }
		count += 1
	end
	assert(count > 0 and count == backup:GetAttribute(COUNT), "Pose: incomplete journal")
	return old
end

local function restore(root: Instance, backup: Folder, owner: string): string
	Survey.storage(root, backup)
	local state = backup:GetAttribute(STATE)
	assert(state == MOVING or state == DONE or state == REMOVING, "Pose: inactive journal")
	if state == DONE then
		assert(Survey.total(Snapshot.rows(root, false)) == backup:GetAttribute(AFTER), "Pose: restore in reverse order")
	end
	local old = read(root, backup, owner)
	backup:SetAttribute(STATE, REMOVING)
	for p, e in old do
		set(p, e.original)
		if p.Parent ~= e.home then
			p.Parent = e.home
		end
	end
	Survey.inventory(root)
	local rows = Snapshot.rows(root, false)
	assert(Survey.total(rows) == backup:GetAttribute(BEFORE), "Pose: restored snapshot differs")
	backup:SetAttribute(STATE, RESTORED)
	return rows
end

-- A retry may encounter its own completed withdrawal records. Check
-- their exact target, owner, member, disposition and original parent.
local function unlinked(root: Instance, owner: string, seen: { [Instance]: Change })
	local storage = game:GetService("ServerStorage")
	local history: { [Instance]: { [BasePart]: Record } } = {}
	for _, group in { root, storage } do
		for _, item in group:GetDescendants() do
			if not item:IsA("ObjectValue") or not item.Value then
				continue
			end
			local change = seen[item.Value]
			if not change or not change.archive then
				continue
			end
			local backup = item.Parent
			local message = "Pose: referenced stock " .. item:GetFullName()
			assert(backup and backup:IsA("Folder") and backup.Parent == storage, message)
			assert(backup:GetAttribute(STATE) == RESTORED and item.Name == SLOT, message)
			local records = history[backup] or read(root, backup, owner)
			history[backup] = records
			local e = records[change.part]
			assert(e and e.slot == item and e.original.archive and e.home == change.part.Parent, message)
		end
	end
end

local function prepare(
	root: Instance,
	before: string,
	owner: string,
	changes: { Change },
	validate: (boolean) -> ()
): Detail.Prepared
	Survey.edit(root)
	local baseline = Snapshot.rows(root, false)
	assert(#changes > 0 and Survey.total(baseline) == before, "Pose: stale or empty plan")
	validate(false)
	local originals, stage = Instance.new("Folder"), Instance.new("Folder")
	local entries: { Entry } = {}
	local seen: { [Instance]: Change } = {}
	local removed: { Instance } = {}
	for _, input in changes do
		local p = input.part
		local change = table.clone(input)
		assert(p:IsDescendantOf(root) and p.Anchored and not seen[p], "Pose: foreign, loose or repeated part")
		local home = assert(p.Parent, "Pose: missing home")
		local old: Change = { part = p, cf = p.CFrame }
		if change.size ~= nil then
			old.size = p.Size
		end
		if change.travel ~= nil then
			local travel = p:GetAttribute(TRAVEL)
			assert(typeof(travel) == "Vector3", "Pose: missing travel")
			old.travel = travel
		end
		local name = home:GetFullName()
		p:Clone().Parent = K.folder(originals, name)
		if not change.archive then
			local copy = p:Clone()
			set(copy, change)
			copy.Parent = K.folder(stage, name)
		end
		seen[p] = change
		table.insert(removed, p)
		table.insert(entries, { change = change, original = old, home = home })
	end
	local pages = Snapshot.diffPages(originals, stage, true)
	originals:Destroy()
	Survey.inventory(stage)
	local rows = Snapshot.rows(stage, true)
	local after, kept = Survey.forecast(root, stage, { removed = removed })
	local function guard()
		for _, e in entries do
			local p = e.change.part
			assert(p.Parent == e.home and matches(p, e.original), "Pose: changed part " .. p.Name)
			if e.change.archive then
				assert(#p:GetChildren() == 0 and #p:GetTags() == 0, "Pose: only bare stock can withdraw")
			end
		end
		unlinked(root, owner, seen)
	end
	guard()
	local function install(backup: Folder): string
		task.wait()
		Survey.storage(root, backup)
		assert(stage.Parent == nil and Snapshot.rows(stage, true) == rows, "Pose: changed preview")
		assert(Snapshot.rows(root, false) == baseline, "Pose: installed apartment changed")
		for item, home in kept do
			assert(item.Parent == home, "Pose: retained member moved")
		end
		validate(false)
		guard()
		record(backup, root, owner, entries, before, after)
		local ok, result = pcall(function()
			for _, e in entries do
				if e.change.archive then
					e.change.part.Parent = assert(e.slot, "Pose: missing archive")
				else
					set(e.change.part, e.change)
				end
			end
			validate(true)
			Survey.inventory(root)
			local installed = Snapshot.rows(root, false)
			assert(Survey.total(installed) == after, "Pose: forecast mismatch")
			return installed
		end)
		if not ok then
			restore(root, backup, owner)
			error(result)
		end
		backup:SetAttribute(STATE, DONE)
		return result
	end
	return table.freeze({ stage = stage, rows = rows, after = after, pages = pages, install = install })
end

return table.freeze({ prepare = prepare, restore = restore })
