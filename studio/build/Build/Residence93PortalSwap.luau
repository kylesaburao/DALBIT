--!strict
-- Edit only. Supply the released apartment total to prepare. Compare the
-- detached world rows and diff pages before install. The journal targets
-- this landing alone, so restore cannot exchange any other residence group.
local Core = require("./ResidenceCore")
local Survey = require("./Residence93FitoutSurvey")
local Swap = require("./Residence93FitoutSwap")
local OnFrame = require("./OnFrame")
local Snapshot = require("../Snapshot")
local K = require("../Kit")

local function landing(root: Instance): Instance
	return Survey.one(Survey.one(root, K.Residence.Core), K.Residence.Lobby)
end

local function original(lobby: Instance): Instance
	local old = Survey.one(lobby, Core.portals)
	assert(old:IsA("Model") and old.PrimaryPart == nil, "ResidenceCore: unexpected portal model")
	local remaining = { [Core.leaf] = 4, [Core.stile] = 4 } -- two parked pairs in the Edit survey
	for _, part in old:GetChildren() do
		local count = remaining[part.Name]
		assert(count ~= nil and count > 0 and part:IsA("Part"), "ResidenceCore: unexpected " .. part.Name)
		assert(part.Anchored and not part.Locked and part.CanCollide and part.CanTouch and part.CanQuery, part.Name)
		assert(#part:GetChildren() == 0 and #part:GetTags() == 0 and next(part:GetAttributes()) == nil, part.Name)
		remaining[part.Name] = count - 1
	end
	for name, count in remaining do
		assert(count == 0, "ResidenceCore: missing " .. name)
	end
	return old
end

export type Prepared = {
	rows: string,
	pages: { string },
	after: string,
	install: (Folder) -> string,
}

local function prepare(root: Instance, before: string): Prepared
	Survey.edit(root)
	local lobby = landing(root)
	local old = original(lobby)
	local baseline = Snapshot.rows(root, false)
	assert(Survey.total(baseline) == before, "ResidenceCore: stale apartment total")
	local stage = Instance.new("Folder")
	local fresh = Core.buildPortals(stage)
	OnFrame.set(stage, K.Building, K.Y0)
	local removed = { old }
	local after, kept = Survey.forecast(root, stage, { removed = removed })
	local function retained()
		for item, parent in kept do
			assert(item.Parent == parent, "ResidenceCore: retained member moved " .. item.Name)
		end
	end
	local function verify(): string
		retained()
		assert(Survey.one(lobby, Core.portals) == fresh, "ResidenceCore: wrong replacement")
		Survey.inventory(fresh)
		local rows = Snapshot.rows(root, false)
		assert(Survey.total(rows) == after, "ResidenceCore: installed forecast mismatch")
		return rows
	end
	local function install(backup: Folder): string
		Survey.storage(root, backup)
		retained()
		assert(landing(root) == lobby and original(lobby) == old, "ResidenceCore: landing changed")
		assert(Snapshot.rows(root, false) == baseline, "ResidenceCore: apartment changed")
		return Swap.apply(lobby, backup, before, removed, { { item = fresh, home = lobby } }, verify)
	end
	return table.freeze({
		rows = Snapshot.rows(fresh, true),
		pages = Snapshot.diffPages(old, fresh, false),
		after = after,
		install = install,
	})
end

local function restore(root: Instance, backup: Folder): string
	Survey.storage(root, backup)
	local lobby = landing(root)
	local before = Swap.restore(lobby, backup)
	original(lobby)
	local rows = Snapshot.rows(root, false)
	assert(Survey.total(rows) == before, "ResidenceCore: restored snapshot mismatch")
	return rows
end

return table.freeze({ prepare = prepare, restore = restore })
