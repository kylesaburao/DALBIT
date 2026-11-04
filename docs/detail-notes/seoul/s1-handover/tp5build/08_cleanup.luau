-- 08 Cleanup, one call after 07 reads done: returns the marker's final attributes, destroys the marker and drops the
-- run's _G entries (the fresh tree, the empty build folders, the jobs). Leaves the place as the builds and swaps left it.
assert(_G.TP5, "nothing to clean")
local TP5 = _G.TP5
for _, step in { TP5.Step.Delete, TP5.Step.Checks } do
	assert(TP5.marker:GetAttribute(step .. "_State") ~= TP5.State.running, step .. " is still running")
end
local attrs = TP5.marker:GetAttributes()
local keys = {}
for k in attrs do
	table.insert(keys, k)
end
table.sort(keys)
local out = {}
for _, k in keys do
	table.insert(out, k .. " = " .. tostring(attrs[k]))
end
local held = 0
for _ in TP5.backups do
	held += 1
end
table.insert(out, "backups still held: " .. held)
TP5.marker:Destroy()
_G.TP5, _G.B5, _G.B5tree, _G.Build5oJobs = nil, nil, nil, nil
table.insert(out, "marker destroyed; _G.TP5, B5, B5tree, Build5oJobs cleared")
return table.concat(out, "\n")
