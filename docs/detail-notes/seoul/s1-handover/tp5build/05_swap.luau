-- 05 Swap one kind in, in its own thread: Build5o.swap(KIND, folder). Set KIND below; run "district" first, then (after
-- 03's build reads done) "seoul". Build5o.swap moves the live root to ServerStorage as the backup and parents the new
-- one in Workspace a chunk per write with a task.wait() after each; it refuses an existing backup:
--   district: Workspace.<district root> -> ServerStorage.<district root>_Pre5o (Build5o's BACKUP)
--   seoul:    Workspace.DalbitSeoul -> ServerStorage.DalbitSeoul_PreSeoul (SeoulBuild.swap, SeoulNames.BackupSuffix)
-- The old root is recorded in _G.TP5.backups[KIND] for 07 once the swap has moved it to ServerStorage (a refused or
-- failed swap records nothing, so a re-run can't replace a recorded backup with the live root). Poll with 04
-- (Swap_<kind>_State); its Result is the new root's Build5o.counts line and the backup's full name.
local KIND = "district" -- or "seoul"
assert(_G.TP5 and _G.B5, "run 01 first")
local TP5 = _G.TP5
assert(_G.B5.Kinds[KIND] ~= nil, "no kind " .. KIND)
local job = (_G.Build5oJobs or {})[KIND]
assert(job ~= nil and job.state == "done", KIND .. " is not built: 04 must read done") -- Build5o's JOB.done
local folder = TP5.folders[KIND]
assert(folder ~= nil and job.folder == folder, "the " .. KIND .. " job's folder is not 02/03's")
for kind in _G.B5.Kinds do
	assert(TP5.marker:GetAttribute(TP5.Step.Swap .. kind .. "_State") ~= TP5.State.running, "a swap is running: " .. kind)
end
local SeoulNames = require(_G.B5tree.DalbitContext.SeoulNames)
local liveName = KIND == _G.B5.Kinds.seoul and SeoulNames.Root or TP5.districtName
local live = {}
for _, c in workspace:GetChildren() do
	if c.Name == liveName then
		table.insert(live, c)
	end
end
assert(#live <= 1, "Workspace holds " .. #live .. " " .. liveName .. ": keep one before a swap")
local old = live[1]
local ServerStorage = game:GetService("ServerStorage")
return TP5.run(TP5.Step.Swap .. KIND, function(progress)
	progress("moving " .. liveName .. (old and " (old one to ServerStorage)" or " (no live one)"))
	local counts = _G.B5.swap(KIND, folder)
	if old == nil then
		return counts .. " | no backup (no live root)"
	end
	assert(old.Parent == ServerStorage, "the swap left the old " .. liveName .. " at " .. old:GetFullName())
	TP5.backups[KIND] = old
	return counts .. " | backup " .. old:GetFullName()
end)
