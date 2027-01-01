--!strict
-- Edit-only journal. Every entry keeps both identity references throughout
-- the swap. Both legs can be replayed after an interrupted Studio command.
-- Archive the old node under its entry so the apartment is never cloned.
-- A single additive root has an explicit name in place of originals. Supply
-- that same name on restore to leave two-way journals strictly separate.
local K = require("../Kit")
local STATE = "State"
local MOVING, INSTALLED, RESTORING, RESTORED = "Installing", "Installed", "Restoring", "Restored"
local OLD, NEW, ROOT, ITEM = "Original", "Replacement", "Target", "Member"
local COUNT, BASELINE, ADDITION = "Entries", "Baseline", "Addition"
type Move = { item: Instance, home: Instance, slot: ObjectValue }
export type Addition = { item: Instance, home: Instance }

local function reference(parent: Instance, name: string, item: Instance): ObjectValue
	local ref = Instance.new("ObjectValue")
	ref.Name = name
	ref.Value = item
	ref.Parent = parent
	return ref
end

local function read(parent: Instance, name: string): Instance
	local ref = parent:FindFirstChild(name)
	assert(ref and ref:IsA("ObjectValue") and ref.Value ~= nil, "Residence93: lost " .. name)
	return ref.Value
end

local function record(folder: Instance, home: Instance, item: Instance): ObjectValue
	local slot = reference(folder, home.Name, home)
	reference(slot, ITEM, item)
	return slot
end

local function entries(target: Instance, backup: Folder, section: string): { Move }
	local folder = assert(backup:FindFirstChild(section), section)
	local moves: { Move } = {}
	for _, slot in folder:GetChildren() do
		assert(slot:IsA("ObjectValue") and slot.Value ~= nil, "Residence93: missing destination")
		local home, item = slot.Value, read(slot, ITEM)
		assert(home == target or home:IsDescendantOf(target), "Residence93: destination moved")
		assert(item.Parent == home or item.Parent == slot, "Residence93: member moved")
		table.insert(moves, { item = item, home = home, slot = slot })
	end
	local empty = section == OLD and backup:GetAttribute(ADDITION) ~= nil
	assert((#moves == 0) == empty and #moves == folder:GetAttribute(COUNT), "Residence93: journal incomplete")
	return moves
end

local function transfer(moves: { Move }, restore: boolean)
	for _, move in moves do
		local destination = if restore then move.home else move.slot
		if move.item.Parent ~= destination then
			move.item.Parent = destination
		end
		assert(move.item.Parent == destination, "Residence93: move failed")
	end
end

local function restore(target: Instance, backup: Folder, addition: string?): string
	assert(read(backup, ROOT) == target, "Residence93: wrong backup")
	assert(backup:GetAttribute(ADDITION) == addition, "Residence93: wrong journal type")
	local state = backup:GetAttribute(STATE)
	assert(state == MOVING or state == INSTALLED or state == RESTORING, "Residence93: no active swap")
	local baseline = backup:GetAttribute(BASELINE)
	assert(type(baseline) == "string", "Residence93: no recorded baseline")
	local old, new = entries(target, backup, OLD), entries(target, backup, NEW)
	if addition ~= nil then
		assert(#new == 1 and new[1].home == target and new[1].item.Name == addition, "Residence93: wrong addition")
	end
	backup:SetAttribute(STATE, RESTORING)
	transfer(new, false)
	transfer(old, true)
	backup:SetAttribute(STATE, RESTORED)
	return baseline
end

local function apply(
	target: Instance,
	backup: Folder,
	baseline: string,
	removed: { Instance },
	added: { Addition },
	check: () -> string,
	additionName: string?
): string
	assert(#backup:GetChildren() == 0 and next(backup:GetAttributes()) == nil, "Residence93: used backup")
	assert(
		not backup:IsDescendantOf(target) and not target:IsDescendantOf(backup) and target ~= backup,
		"Residence93: backup location"
	)
	if additionName ~= nil then
		assert(
			#removed == 0 and #added == 1 and added[1].home == target and added[1].item.Name == additionName,
			"Residence93: expected a single additive root"
		)
		assert(not target:FindFirstChild(additionName), "Residence93: duplicate addition")
		backup:SetAttribute(ADDITION, additionName)
	else
		assert(#removed > 0 and #added > 0, "Residence93: empty swap")
	end
	reference(backup, ROOT, target)
	local old, new = K.folder(backup, OLD), K.folder(backup, NEW)
	local seen: { [Instance]: boolean } = {}
	for _, item in removed do
		assert(item:IsDescendantOf(target) and not seen[item], "Residence93: stale original")
		seen[item] = true
		record(old, assert(item.Parent, item.Name), item)
	end
	for _, addition in added do
		local item, home = addition.item, addition.home
		assert(not item:IsDescendantOf(target) and not seen[item], "Residence93: invalid replacement")
		seen[item] = true
		item.Parent = record(new, home, item)
	end
	backup:SetAttribute(BASELINE, baseline)
	old:SetAttribute(COUNT, #removed)
	new:SetAttribute(COUNT, #added)
	local originals, replacements = entries(target, backup, OLD), entries(target, backup, NEW)
	backup:SetAttribute(STATE, MOVING)
	local success, result = pcall(function()
		transfer(originals, false)
		transfer(replacements, true)
		return check()
	end)
	if not success then
		restore(target, backup, additionName)
		error("Residence93: reverted after " .. tostring(result))
	end
	backup:SetAttribute(STATE, INSTALLED)
	return result
end

-- An owner can distinguish journals that target the same apartment by
-- the destinations recorded before any original or replacement moves.
local function replaces(backup: Folder, home: Instance): boolean
	for _, move in entries(read(backup, ROOT), backup, NEW) do
		if move.home == home then
			return true
		end
	end
	return false
end

-- A completed rollback keeps its Original.Member records as history.
-- Recognise only those exact references after validating both legs. An
-- interrupted transfer, a current journal or an extra link is still live.
local function history(root: Instance, ref: ObjectValue, known: { [Instance]: boolean }): boolean
	if known[ref] then
		return true
	end
	local slot = ref.Parent
	local folder = slot and slot.Parent
	local backup = folder and folder.Parent
	if
		not (
			ref.Name == ITEM
			and folder
			and folder.Name == OLD
			and backup
			and backup:IsA("Folder")
			and backup.Parent == game:GetService("ServerStorage")
			and backup:GetAttribute(STATE) == RESTORED
			and backup:GetAttribute(ADDITION) == nil
			and type(backup:GetAttribute(BASELINE)) == "string"
			and #backup:GetChildren() == 3
			and backup:FindFirstChild(OLD) == folder
		)
	then
		return false
	end
	local target = read(backup, ROOT)
	if target ~= root and not target:IsDescendantOf(root) then
		return false
	end
	for _, move in entries(target, backup, NEW) do
		assert(move.item.Parent == move.slot and #move.slot:GetChildren() == 2, "Residence93: incomplete archive")
	end
	for _, move in entries(target, backup, OLD) do
		local source = move.slot
		assert(
			move.item.Parent == move.home and source.Name == move.home.Name and #source:GetChildren() == 1,
			"Residence93: incomplete restoration"
		)
		known[assert(source:FindFirstChild(ITEM), ITEM)] = true
	end
	return known[ref] == true
end

return table.freeze({ apply = apply, restore = restore, replaces = replaces, history = history })
