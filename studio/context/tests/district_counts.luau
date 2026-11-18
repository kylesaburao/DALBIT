-- Offline counts of the ground district (District.build with Shophouse, Shops, Traffic and DistrictSound) on
-- build_mock_test's mock of the Roblox API, with the real Kit and every DalbitContext module: the district's parts and
-- lights, a line per child of its root (the region models, Traffic), and for each region asked for, a line per child
-- of that region model. A region is asked for by its model's name (Block_DALBIT) or by a DistrictPlan.SHOPS kind (the
-- region holding that shop: District.regionAt of its rect's centre). Run two checkouts and diff the output to see which
-- models a change touches, before rebuilding or swapping them in a place. Run from the repo root:
--     python3 studio/context/tests/district_counts.py [region or kind ...]
-- (default: boutique). The driver bundles build_mock_test's sources with this chunk; its arguments are the mock's context
-- table and a chunk returning { sources = { [module name] = source }, templates = { name }, regions = { name or kind } }.
local ctx, SRC = ...
local env, m, req = ctx.env, ctx.methods, ctx.requireModule
local args = assert(loadstring(SRC))()
local new = env.Instance.new

-- ServerStorage.DalbitContext beside the mock's DalbitBuild: a ModuleScript per module, and a Script per client
-- template the constructors clone (never run here)
local dc = new("Folder")
dc.Name = "DalbitContext"
dc.Parent = m.GetService(env.game, "ServerStorage")
for name, src in args.sources do
	local mod = new("ModuleScript")
	mod.Name = name
	rawset(mod, "__source", src)
	mod.Parent = dc
end
for _, name in args.templates do
	local s = new("Script")
	s.Name = name
	s.Parent = dc
end

-- ReplicatedStorage.DalbitSound.StreetSoundNames, which DistrictSound and Context read
local soundFolder = new("Folder")
soundFolder.Name = "DalbitSound"
soundFolder.Parent = m.GetService(env.game, "ReplicatedStorage")
local soundNames = new("ModuleScript")
soundNames.Name = "StreetSoundNames"
rawset(soundNames, "__source", args.streetSoundNames)
soundNames.Parent = soundFolder

local District = req(m.FindFirstChild(dc, "District"))
local DP = req(m.FindFirstChild(dc, "DistrictPlan"))
local folder = new("Folder")
folder.Name = "District"
local ok, err = xpcall(District.build, debug.traceback, folder)
if not ok then
	error(err)
end

local function count(f)
	local parts, lights = 0, 0
	for _, d in m.GetDescendants(f) do
		if ctx.BASEPART[d.ClassName] then
			parts += 1
		elseif d.ClassName == "SurfaceLight" or d.ClassName == "SpotLight" or d.ClassName == "PointLight" then
			lights += 1
		end
	end
	return parts, lights
end
local function line(indent, name, f)
	local p, l = count(f)
	print(string.format("%s%-44s %7d parts %4d lights", indent, name, p, l))
end
local function byName(list)
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	return list
end

line("", "district", folder)
for _, r in byName(m.GetChildren(folder)) do
	line("  ", r.Name, r)
end
for _, asked in args.regions do
	local name = asked
	if not m.FindFirstChild(folder, asked) then
		local shop
		for _, s in DP.SHOPS do
			if s.kind == asked then
				shop = s
			end
		end
		assert(shop, "district_counts: no region model or SHOPS kind " .. asked)
		name = District.regionAt((shop.rect[1] + shop.rect[3]) / 2, (shop.rect[2] + shop.rect[4]) / 2)
	end
	local region = assert(m.FindFirstChild(folder, name), "district_counts: no region model " .. name)
	print(string.format("%s: region %s", asked, name))
	for _, c in byName(m.GetChildren(region)) do
		line("  ", name .. "/" .. c.Name, c)
	end
end
