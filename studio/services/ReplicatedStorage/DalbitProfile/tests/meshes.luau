-- Offline tests for the uploaded cosmetic meshes' module
-- studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau (generated from the export manifests and
-- tools/meshes/ids.json). complete() must hand a mesh list to the runtime only when every mesh id and every wanted map
-- id is set, so an item never switches to meshes with an asset missing. The checks run on small fixtures, not on
-- today's ids, plus the structure of the real table: every entry has positive sizes and a centre unless liquid.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitProfile/tests/meshes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local CatalogueMeshes = require("../CatalogueMeshes")

type Mesh = CatalogueMeshes.Mesh

local passed, failed = 0, {}
local function check(cond: boolean, msg: string)
	if cond then
		passed += 1
	else
		table.insert(failed, msg)
	end
end
local function test(name: string, fn: () -> ())
	local before = #failed
	fn()
	print(string.format("%s %s", #failed == before and "ok  " or "FAIL", name))
end

local function box(): { x: number, y: number, z: number }
	return { x = 1, y = 2, z = 3 }
end

local function fixture(): { Mesh }
	return {
		{
			name = "A",
			mesh = "rbxassetid://1",
			maps = { color = "rbxassetid://2", metalness = "rbxassetid://3" },
			want = { "color", "metalness" },
			size = box(),
			centre = box(),
		},
		{ name = "B", mesh = "rbxassetid://4", maps = {}, want = {}, size = box(), liquid = true, finish = "F" },
	}
end

test("a full list is returned as is", function()
	local list = fixture()
	check(CatalogueMeshes.completeList(list) == list, "full list not returned")
end)

test("a missing mesh id gives nil", function()
	local list = fixture()
	list[2].mesh = nil
	check(CatalogueMeshes.completeList(list) == nil, "missing mesh id accepted")
end)

test("a missing map id gives nil", function()
	local list = fixture()
	list[1].maps.metalness = nil
	check(CatalogueMeshes.completeList(list) == nil, "missing map id accepted")
end)

test("an unknown item gives nil", function()
	check(CatalogueMeshes.complete("no_such_item") == nil, "unknown id accepted")
end)

test("the real table's entries are well formed", function()
	check(table.isfrozen(CatalogueMeshes.Items), "Items not frozen")
	for id, list in CatalogueMeshes.Items do
		check(#list > 0, id .. ": no meshes")
		for _, m in list do
			local where = id .. " " .. m.name
			check(m.size.x > 0 and m.size.y > 0 and m.size.z > 0, where .. ": size not positive")
			check((m.centre == nil) == (m.liquid == true), where .. ": centre iff not liquid")
			check((m.finish ~= nil) == (m.liquid == true), where .. ": finish iff liquid")
			local complete = CatalogueMeshes.complete(id)
			if complete ~= nil then
				check(m.mesh ~= nil, where .. ": complete with no mesh id")
			end
		end
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mesh tests failed: " .. table.concat(failed, "; "))
end
