-- Offline tests for the NPCs' shared names (NpcNames): every group frozen, every name a non-empty string, and the
-- Inst, Attr, Tag and Module names each distinct within their group. Run from the repo root:
--     luau studio/npc/tests/npcnames.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Kit's copies of
-- these names are checked against NpcNames in studio/npc/tests/kit.luau; LifeNames' copies here.
local NpcNames = require("../client/NpcNames")
local LifeNames = require("../LifeNames")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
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

local GROUPS = { "Inst", "Attr", "Tag", "Module" }

test("the table and its groups are frozen, and it has no other group", function()
	eq(table.isfrozen(NpcNames), true, "NpcNames frozen")
	local n = 0
	for key in NpcNames do
		eq(table.find(GROUPS, key) ~= nil, true, "known group " .. tostring(key))
		n += 1
	end
	eq(n, #GROUPS, "groups")
	for _, group in GROUPS do
		eq(table.isfrozen(NpcNames[group]), true, group .. " frozen")
	end
end)

test("every name is a non-empty string, distinct within its group", function()
	for _, group in GROUPS do
		local seen = {}
		for key, name in NpcNames[group] do
			eq(type(name), "string", group .. "." .. key)
			eq(#name > 0, true, group .. "." .. key .. " non-empty")
			eq(seen[name], nil, group .. "." .. key .. " distinct")
			seen[name] = true
		end
	end
end)

test("the instances' and modules' names are their keys", function()
	for key, name in NpcNames.Inst do
		eq(name, key, "Inst." .. key)
	end
	for key, name in NpcNames.Module do
		eq(name, key, "Module." .. key)
	end
end)

test("LifeNames' copies of the house folder and the line remote equal NpcNames'", function()
	eq(LifeNames.Inst.DalbitHouse, NpcNames.Inst.DalbitHouse, "DalbitHouse")
	eq(LifeNames.Inst.HostLine, NpcNames.Inst.HostLine, "HostLine")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
