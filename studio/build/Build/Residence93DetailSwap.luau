--!strict
-- Focused Edit corrections. Each owner supplies exact originals, detached
-- world-space replacements and its own checks. A stage folder per destination
-- makes even identically named panes or leaves unambiguous in the diff.
-- For a single additive root, supply its name on both the plan and restore.
local K = require("../Kit")
local Snapshot = require("../Snapshot")
local Survey = require("./Residence93FitoutSurvey")
local Swap = require("./Residence93FitoutSwap")

export type Plan = {
	target: Instance,
	addition: string?,
	removed: { Instance },
	added: { Swap.Addition },
	validate: () -> (),
}
export type Prepared = {
	stage: Folder,
	rows: string,
	pages: { string },
	after: string,
	install: (Folder) -> string,
}

local function preview(root: Instance, plan: Plan)
	local stage, originals = Instance.new("Folder"), Instance.new("Folder")
	local target = plan.target
	assert(target == root or target:IsDescendantOf(root), "Residence93: foreign detail target")
	local homes: { [Instance]: Instance } = {}
	local removed: { [Instance]: boolean } = {}
	for _, item in plan.removed do
		assert(item:IsDescendantOf(target) and not removed[item], "Residence93: invalid original " .. item.Name)
		local home = assert(item.Parent, item.Name)
		homes[item], removed[item] = home, true
		for _, member in item:GetDescendants() do
			assert(not removed[member], "Residence93: overlapping originals")
			removed[member] = true
		end
		-- Copy only the outgoing pieces, never the installed parent.
		local copy = assert(item:Clone(), "Residence93: unarchivable " .. item.Name)
		copy.Parent = K.folder(originals, home:GetFullName())
	end
	for _, change in plan.added do
		local item, home = change.item, change.home
		assert(item.Parent == nil, "Residence93: replacement not detached")
		assert((home == target or home:IsDescendantOf(target)) and not removed[home], "Residence93: stale home")
		local folder = K.folder(stage, home:GetFullName())
		item.Parent = folder
		homes[item] = folder
	end
	local pages = Snapshot.diffPages(originals, stage, true)
	originals:Destroy()
	return stage, pages, homes, removed
end

-- Internal links travel with their targets. Completed rollback records
-- are historical pointers. Active journals and retained controls are live.
local function references(root: Instance, removed: { [Instance]: boolean })
	if next(removed) == nil then
		return
	end
	local known: { [Instance]: boolean } = {}
	for _, group in { root, game:GetService("ServerStorage") } do
		for _, item in group:GetDescendants() do
			if item:IsA("ObjectValue") and not removed[item] then
				local target = item.Value
				if target ~= nil and removed[target] and not Swap.history(root, item, known) then
					error("Residence93: referenced original " .. item:GetFullName())
				end
			end
		end
	end
end

local function prepare(root: Instance, before: string, build: (Instance) -> Plan): Prepared
	Survey.edit(root)
	local baseline = Snapshot.rows(root, false)
	assert(Survey.total(baseline) == before, "Residence93: stale detail baseline")
	local plan = build(root)
	plan.validate()
	local stage, pages, homes, removed = preview(root, plan)
	references(root, removed)
	Survey.inventory(stage)
	local rows = Snapshot.rows(stage, true)
	local after, kept = Survey.forecast(root, stage, plan)
	local function retained()
		for item, home in kept do
			assert(item.Parent == home, "Residence93: retained member moved " .. item.Name)
		end
	end
	local function verify(): string
		retained()
		for _, change in plan.added do
			assert(change.item.Parent == change.home, "Residence93: replacement moved")
		end
		Survey.inventory(root)
		local installed = Snapshot.rows(root, false)
		assert(Survey.total(installed) == after, "Residence93: detail forecast mismatch")
		return installed
	end
	local function install(backup: Folder): string
		task.wait()
		Survey.storage(root, backup)
		assert(stage.Parent == nil and Snapshot.rows(stage, true) == rows, "Residence93: changed detail stage")
		for item, home in homes do
			assert(item.Parent == home, "Residence93: changed detail member " .. item.Name)
		end
		retained()
		plan.validate()
		references(root, removed)
		Survey.inventory(stage)
		assert(Snapshot.rows(root, false) == baseline, "Residence93: installed apartment changed")
		return Swap.apply(plan.target, backup, before, plan.removed, plan.added, verify, plan.addition)
	end
	return table.freeze({ stage = stage, rows = rows, pages = pages, after = after, install = install })
end

local function restore(root: Instance, backup: Folder, target: Instance, addition: string?): string
	Survey.storage(root, backup)
	assert(target == root or target:IsDescendantOf(root), "Residence93: foreign detail target")
	local before = Swap.restore(target, backup, addition)
	Survey.inventory(root)
	local rows = Snapshot.rows(root, false)
	assert(Survey.total(rows) == before, "Residence93: restored detail snapshot differs")
	return rows
end

return table.freeze({ prepare = prepare, restore = restore })
