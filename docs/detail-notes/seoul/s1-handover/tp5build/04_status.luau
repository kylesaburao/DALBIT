-- 04 Status: every Build5o job's line (Build5o.status, copied to the marker as Build_<kind>) and every attribute on the
-- marker (the swaps, settings, checks and deletes run through _G.TP5.run). Read only apart from the marker. Short:
-- Build5o.status walks a running build's folder with a yield per chunk.
assert(_G.TP5 and _G.B5, "run 01 first")
local marker = _G.TP5.marker
local out = {}
for kind in _G.B5.Kinds do
	if (_G.Build5oJobs or {})[kind] ~= nil then
		local s = _G.B5.status(kind)
		marker:SetAttribute("Build_" .. kind, s)
	end
end
local attrs = marker:GetAttributes()
local keys = {}
for k in attrs do
	table.insert(keys, k)
end
table.sort(keys)
for _, k in keys do
	table.insert(out, k .. " = " .. tostring(attrs[k]))
end
return #out == 0 and "no jobs yet" or table.concat(out, "\n")
