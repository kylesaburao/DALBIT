-- read-only: class, RunContext, Enabled, Source length/checksum, attributes and tags of every mapped
-- script; class of the containers; every unmapped descendant; duplicate names among mapped siblings
local SS = game:GetService("ServerStorage")
local mapped = {
	"DalbitBuild.Plan", "DalbitBuild.Kit", "DalbitBuild.Snapshot", "DalbitBuild.Build",
	"DalbitBuild.Build.Club", "DalbitBuild.Build.ClubMuffle", "DalbitBuild.Build.ClubRig", "DalbitBuild.Build.Core",
	"DalbitBuild.Build.DoorSwing", "DalbitBuild.Build.Facade", "DalbitBuild.Build.Fitout", "DalbitBuild.Build.Furniture",
	"DalbitBuild.Build.Props", "DalbitBuild.Build.Raft", "DalbitBuild.Build.SeatResponse", "DalbitBuild.Build.Stair",
	"DalbitBuild.Build.StripMotion", "DalbitBuild.Build.Structure", "DalbitBuild.Build.Surfaces", "DalbitBuild.Build.Walls",
	"DalbitContext.Context", "DalbitContext.ContextPlan", "DalbitContext.TaxiMotion",
}
local out = { "game.Name=" .. game.Name .. " PlaceId=" .. game.PlaceId }
local set = {}
local function find(path)
	local inst = SS
	for part in string.gmatch(path, "[^%.]+") do
		local n = 0
		for _, c in inst:GetChildren() do if c.Name == part then n += 1 end end
		if n > 1 then table.insert(out, "DUPLICATE " .. path .. " part " .. part .. " x" .. n) end
		inst = inst:FindFirstChild(part)
		if not inst then return nil end
	end
	return inst
end
for _, name in { "DalbitBuild", "DalbitContext" } do
	local f = SS:FindFirstChild(name)
	local a, t = 0, 0
	if f then for _ in f:GetAttributes() do a += 1 end; t = #f:GetTags() end
	table.insert(out, "container " .. name .. " " .. (f and f.ClassName or "MISSING") .. " attrs=" .. a .. " tags=" .. t)
end
for _, path in mapped do
	local s = find(path)
	if not s then
		table.insert(out, path .. " | MISSING")
	else
		set[s] = true
		local src = s.Source
		local sum = 0
		for i = 1, #src do sum = (sum * 31 + string.byte(src, i)) % 1000000007 end
		local rc, en = "-", "-"
		if s:IsA("Script") then rc = s.RunContext.Name end
		if not s:IsA("ModuleScript") then en = tostring(s.Enabled) end
		local a = {}
		for k, v in s:GetAttributes() do table.insert(a, k .. "=" .. tostring(v)) end
		table.sort(a)
		table.insert(out, table.concat({ path, s.ClassName, rc, en, #src, sum, "attrs[" .. table.concat(a, ",") .. "]", "tags[" .. table.concat(s:GetTags(), ",") .. "]" }, " | "))
	end
end
for _, name in { "DalbitBuild", "DalbitContext" } do
	local f = SS:FindFirstChild(name)
	if f then
		for _, d in f:GetDescendants() do
			if not set[d] then table.insert(out, "UNMAPPED " .. d:GetFullName() .. " (" .. d.ClassName .. ")") end
		end
	end
end
return table.concat(out, "\n")
