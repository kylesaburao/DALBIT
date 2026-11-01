-- Offline tests for the sound system's names (the pure module studio/sound/client/SoundNames.luau): every table is
-- frozen and holds strings, the module's own name is in it, and the Npc<Key> attributes the server publishes per
-- Kit.Sound.Footsteps.Npc key (SoundNames.npc) are the names the clients read (SoundNames.Attr). Run from the repo root:
--     luau studio/sound/tests/soundnames.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SoundNames = require("../client/SoundNames")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local GROUPS = { "Module", "Inst", "Class", "Prefix", "Attr" }

test("the module and each group are frozen tables of strings", function()
	eq(table.isfrozen(SoundNames), true, "SoundNames frozen")
	for _, group in GROUPS do
		local t = (SoundNames :: any)[group]
		eq(type(t), "table", group)
		eq(table.isfrozen(t), true, group .. " frozen")
		for key, name in t do
			eq(type(name), "string", group .. "." .. key)
			eq(#name > 0, true, group .. "." .. key .. " not empty")
		end
	end
end)

test("the names keyed by themselves, except the prefixes and the folder", function()
	for _, group in { "Inst", "Class", "Attr" } do
		for key, name in (SoundNames :: any)[group] do
			eq(name, key, group .. "." .. key)
		end
	end
	for key, name in SoundNames.Module do
		if key ~= "Folder" and key ~= "Names" then
			eq(name, key, "Module." .. key)
		end
	end
end)

test("the module's own name is in it", function()
	eq(SoundNames.Module.Names, "SoundNames", "Module.Names")
end)

test("the Npc<Key> attributes the server publishes are the ones the clients read", function()
	-- the keys of Kit.Sound.Footsteps.Npc, each with the attribute Footsteps reads it from
	local read = {
		asset = SoundNames.Attr.NpcAsset,
		volume = SoundNames.Attr.NpcVolume,
		speed = SoundNames.Attr.NpcSpeed,
		mode = SoundNames.Attr.NpcMode,
		near = SoundNames.Attr.NpcNear,
		far = SoundNames.Attr.NpcFar,
		moving = SoundNames.Attr.NpcMoving,
	}
	for key, attribute in read do
		eq(SoundNames.npc(key), attribute, "npc(" .. key .. ")")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
