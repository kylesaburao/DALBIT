-- 07 Delete the backups 05 recorded (_G.TP5.backups: the old live roots, now in ServerStorage), in their own thread:
-- each one's descendants destroyed deepest first, _G.TP5.chunk a frame, then the root. Only after 06's checks pass
-- (the builder's own backups: deleted without asking once its checks pass). Poll with 04 (Delete_State, Progress).
assert(_G.TP5 and _G.B5, "run 01 first")
local ServerStorage = game:GetService("ServerStorage")
local TP5 = _G.TP5
local CHUNK = TP5.chunk
assert(TP5.marker:GetAttribute(TP5.Step.Checks .. "_State") == TP5.State.done, "run 06 and read its result first")
-- the checks must have run while these backups were held (after the swaps): a baseline 06 also reads done
local report = TP5.marker:GetAttribute(TP5.Step.Checks .. "_Result") or ""
for kind in _G.B5.Kinds do
	assert(TP5.marker:GetAttribute(TP5.Step.Swap .. kind .. "_State") ~= TP5.State.running, "a swap is running: " .. kind)
end
local targets = {}
for kind, old in TP5.backups do
	-- only an instance 05 moved out of Workspace and that sits directly in ServerStorage now
	assert(old.Parent == ServerStorage, kind .. " backup is not in ServerStorage: " .. old:GetFullName())
	assert(old ~= TP5.marker, "the marker is not a backup")
	assert(string.find(report, old:GetFullName(), 1, true) ~= nil,
		"06's last result doesn't list " .. old:GetFullName() .. ": run 06 after the swaps and read it first")
	table.insert(targets, { kind = kind, inst = old, name = old:GetFullName() })
end
assert(#targets > 0, "no backups recorded by 05")
return TP5.run(TP5.Step.Delete, function(progress)
	local done = {}
	for _, t in targets do
		local list = t.inst:GetDescendants()
		local total = #list
		for i = total, 1, -1 do
			list[i]:Destroy()
			local n = total - i + 1
			if n % CHUNK == 0 then
				progress(string.format("%s %d/%d", t.name, n, total))
				task.wait()
			end
		end
		t.inst:Destroy()
		TP5.backups[t.kind] = nil
		table.insert(done, string.format("%s (%d descendants)", t.name, total))
		task.wait()
	end
	return "deleted " .. table.concat(done, ", ")
end)
