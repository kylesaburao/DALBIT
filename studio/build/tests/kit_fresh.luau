--!strict
-- Offline test that every evaluation of Kit builds its own tables, though the place runs each Kit<Section> ModuleScript
-- once. The place holds Kit twice (ServerStorage.DalbitBuild.Kit and ReplicatedStorage.DalbitShared.Kit, one source,
-- each evaluated on its own), and both get the one value of each sibling from Roblox's require cache; Kit writes into
-- and freezes its sections, so a sibling that held a table would be written and frozen by the first evaluation and the
-- second would stop on "attempt to modify a readonly table". The loader here is Roblox's: one cache of the siblings'
-- values across both evaluations of Kit, each with its own Plan (the place holds Plan twice, beside each Kit).
-- Checks:
--   - Kit's required siblings are the ones this test is given (a new sibling joins the command below and SIBLINGS);
--   - Kit evaluates twice over the one cache, and the second evaluation's values equal the first's;
--   - no table of the second Kit is a table of the first, except the Palette's own (the one sibling that is a table,
--     which Kit only reads: its swatches, and whether each is frozen, are the same before the first evaluation, after
--     it and after the second).
-- Kit runs with the Roblox stubs of studio/npc/tests/kit.luau in front of it (kitload's stub block), as every offline
-- test of Kit does. The sources are raw files, in this order: Kit, the stubs' host, Plan, then each sibling in SIBLINGS'
-- order (the Python `kit` chunk inlines only the Palette). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/build/tests/kit_fresh.luau studio/build/Kit.luau studio/npc/tests/kit.luau studio/build/Plan.luau studio/services/ReplicatedStorage/DalbitShared/KitCeleb.luau studio/services/ReplicatedStorage/DalbitShared/KitCityScreen.luau studio/services/ReplicatedStorage/DalbitShared/KitClientGate.luau studio/services/ReplicatedStorage/DalbitShared/KitDjScreens.luau studio/services/ReplicatedStorage/DalbitShared/KitEmotes.luau studio/services/ReplicatedStorage/DalbitShared/KitEvents.luau studio/services/ReplicatedStorage/DalbitShared/KitFood.luau studio/services/ReplicatedStorage/DalbitShared/KitGrills.luau studio/services/ReplicatedStorage/DalbitShared/KitHallGear.luau studio/services/ReplicatedStorage/DalbitShared/KitHallLights.luau studio/services/ReplicatedStorage/DalbitShared/KitLoading.luau studio/services/ReplicatedStorage/DalbitShared/KitMoonPanel.luau studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau studio/services/ReplicatedStorage/DalbitShared/KitParty.luau studio/services/ReplicatedStorage/DalbitShared/KitPhotoMode.luau studio/services/ReplicatedStorage/DalbitShared/KitPlayer.luau studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau studio/services/ReplicatedStorage/DalbitShared/KitStadiumDoors.luau studio/services/ReplicatedStorage/DalbitShared/KitStore.luau studio/services/ReplicatedStorage/DalbitShared/KitStreets.luau studio/services/ReplicatedStorage/DalbitShared/KitSwingDoors.luau studio/services/ReplicatedStorage/DalbitShared/KitVenues.luau studio/services/ReplicatedStorage/DalbitShared/KitVipBooths.luau
-- It prints one line per check and the totals; it exits with an error when a check fails.
local KitLoad = require("../../npc/tests/kitload")

-- the siblings' names, in the order their sources follow Plan in the command
local SIBLINGS = {
	"KitCeleb",
	"KitCityScreen",
	"KitClientGate",
	"KitDjScreens",
	"KitEmotes",
	"KitEvents",
	"KitFood",
	"KitGrills",
	"KitHallGear",
	"KitHallLights",
	"KitLoading",
	"KitMoonPanel",
	"KitNpc",
	"KitPalette",
	"KitParty",
	"KitPhotoMode",
	"KitPlayer",
	"KitProfile",
	"KitSettings",
	"KitStadiumDoors",
	"KitStore",
	"KitStreets",
	"KitSwingDoors",
	"KitVenues",
	"KitVipBooths",
}
local PALETTE = "KitPalette"
local PLAN = "Plan"
local KIT_SOURCE, STUBS_SOURCE, PLAN_SOURCE, FIRST_SIBLING = 1, 2, 3, 4
-- how Kit requires a sibling (kit_source.py's REQUIRE_FORM)
local REQUIRE_PATTERN = "require%(script%.Parent%.(Kit%w+)%)"

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local sources: { any } = { ... }
local siblingSource: { [string]: string } = {}
for i, name in SIBLINGS do
	siblingSource[name] = sources[FIRST_SIBLING + i - 1]
end

-- the module's value: its text run in `env`
local function evaluate(text: string, name: string, env: { [string]: any }): any
	local chunk, err = loadstring(text, name)
	assert(chunk ~= nil, "kit_fresh: " .. name .. " does not compile: " .. tostring(err))
	setfenv(chunk, env)
	return chunk()
end

-- the place's require: each sibling is evaluated on its first require and that one value goes to every Kit; Plan is
-- the Plan of the Kit being evaluated (`plan`, set before each evaluation)
-- the Luau standard library Kit and the siblings use (the stubs add the Roblox names)
local env: { [string]: any } = {
	assert = assert,
	error = error,
	pcall = pcall,
	select = select,
	type = type,
	typeof = typeof,
	tostring = tostring,
	tonumber = tonumber,
	pairs = pairs,
	ipairs = ipairs,
	next = next,
	setmetatable = setmetatable,
	getmetatable = getmetatable,
	rawget = rawget,
	rawset = rawset,
	rawequal = rawequal,
	unpack = table.unpack,
	math = math,
	string = string,
	table = table,
	os = os,
	utf8 = utf8,
	bit32 = bit32,
	coroutine = coroutine,
	print = print,
}
evaluate(KitLoad.stubs(sources[STUBS_SOURCE]), "stubs", env)
local cache: { [string]: any } = {}
local plan: any = nil
env.script = {
	Parent = setmetatable({}, {
		__index = function(_, name: string): string
			return name
		end,
	}),
}
local function placeRequire(name: string): any
	if name == PLAN then
		return plan
	end
	local text = siblingSource[name]
	assert(text ~= nil, "kit_fresh: Kit requires " .. tostring(name) .. ", which the command does not give")
	if cache[name] == nil then
		cache[name] = evaluate(text, name, env)
	end
	return cache[name]
end
env.require = placeRequire

-- one evaluation of Kit, with a Plan of its own
local function evaluateKit(): any
	plan = evaluate(sources[PLAN_SOURCE], PLAN, env)
	return evaluate(sources[KIT_SOURCE], "Kit", env)
end

-- Kit's required siblings are the ones given
local required: { [string]: boolean } = {}
for name in string.gmatch(sources[KIT_SOURCE], REQUIRE_PATTERN) do
	required[name] = true
end
local givenAll = true
for name in required do
	givenAll = givenAll and siblingSource[name] ~= nil
end
for _, name in SIBLINGS do
	givenAll = givenAll and required[name] == true
end
check(givenAll, "the siblings Kit requires are the ones the command gives")

-- a table's own entries, in a stable order: its non-table keys with their values, then how many table keys it has
-- (the stubs' tables are new on every call, so a table key has no identity across evaluations)
local function entries(t: { [any]: any }): ({ any }, number)
	local keys, tableKeys = {}, 0
	for k in next, t do
		if type(k) == "table" then
			tableKeys += 1
		else
			table.insert(keys, k)
		end
	end
	table.sort(keys, function(a, b)
		return type(a) .. tostring(a) < type(b) .. tostring(b)
	end)
	return keys, tableKeys
end

-- two values equal in structure (a function equals any function: each evaluation makes its own)
local function same(a: any, b: any, seen: { [any]: boolean }): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) == "function" then
		return true
	end
	if type(a) ~= "table" then
		return a == b or (a ~= a and b ~= b)
	end
	if seen[a] then
		return true
	end
	seen[a] = true
	local aKeys, aTableKeys = entries(a)
	local bKeys, bTableKeys = entries(b)
	if #aKeys ~= #bKeys or aTableKeys ~= bTableKeys then
		return false
	end
	for _, k in aKeys do
		local other = rawget(b, k)
		if other == nil or not same(rawget(a, k), other, seen) then
			return false
		end
	end
	return true
end

-- every table under `root` (not one in `skip`) into `into`
local function collect(root: any, skip: { [any]: boolean }, into: { [any]: boolean })
	if type(root) ~= "table" or skip[root] or into[root] then
		return
	end
	into[root] = true
	for k, v in next, root do
		collect(k, skip, into)
		collect(v, skip, into)
	end
end

-- the paths (from `path`) of the tables under `root` (not one in `skip`) that are in `into`
local function shared(
	root: any,
	skip: { [any]: boolean },
	into: { [any]: boolean },
	seen: { [any]: boolean },
	path: string,
	found: { string }
)
	if type(root) ~= "table" or skip[root] or seen[root] then
		return
	end
	seen[root] = true
	if into[root] then
		table.insert(found, path)
	end
	for k, v in next, root do
		shared(v, skip, into, seen, path .. "." .. tostring(k), found)
	end
end

-- a value as text, each table with whether it is frozen: the Palette before and after, equal if Kit never wrote or froze
local function snapshot(v: any): string
	if type(v) ~= "table" then
		return type(v) .. ":" .. tostring(v)
	end
	local keys = entries(v)
	local parts = { if table.isfrozen(v) then "frozen{" else "{" }
	for _, k in keys do
		table.insert(parts, tostring(k) .. "=" .. snapshot(rawget(v, k)))
	end
	table.insert(parts, "}")
	return table.concat(parts, ",")
end

local palette = placeRequire(PALETTE)
local before = snapshot(palette)
local first = evaluateKit()
local afterFirst = snapshot(palette)
local ok, second = pcall(evaluateKit)
check(ok, "a second Kit evaluates over the first's cached siblings" .. (if ok then "" else ": " .. tostring(second)))
check(afterFirst == before, "the first evaluation leaves Kit.Palette's swatches as they were")
check(snapshot(palette) == before, "the second evaluation leaves Kit.Palette's swatches as they were")
check(first.Palette == palette, "Kit.Palette is the one module's table")
if ok then
	check(same(first, second, {}), "the second Kit's values equal the first's")
	-- the Palette's own tables, which Kit's sections hold too (Kit.Bars.Coupe.Finish.Champagne.Base is a swatch)
	local swatches: { [any]: boolean } = {}
	collect(palette, {}, swatches)
	local mine: { [any]: boolean } = {}
	collect(first, swatches, mine)
	local found: { string } = {}
	shared(second, swatches, mine, {}, "Kit", found)
	table.sort(found)
	check(
		#found == 0,
		"no table of the second Kit is a table of the first outside the Palette's ("
			.. #found
			.. " shared, the first: "
			.. tostring(found[1])
			.. ")"
	)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("kit_fresh: " .. failed .. " checks failed")
end
print("ALL PASS")
