--!strict
-- Offline tests for the shared dotted-path finder PathFind (ReplicatedStorage.DalbitShared.PathFind). Run from the repo
-- root:
--     luau studio/services/ReplicatedStorage/DalbitShared/tests/pathfind.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. PathFind.walk runs
-- over a typed tree of plain tables, its step a node's direct child (as an Instance's FindFirstChild); find is that walk
-- over Instances.
local PathFind = require("../PathFind")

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
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

type Node = { Name: string, children: { [string]: Node } }

local function node(name: string, kids: { Node }?): Node
	local children: { [string]: Node } = {}
	local list: { Node } = if kids ~= nil then kids else {}
	for _, k in list do
		children[k.Name] = k
	end
	return { Name = name, children = children }
end

local function child(n: Node, name: string): Node?
	return n.children[name]
end

local lobby = node("LiftLobby")
local deep = node("Deep")
local root = node("Workspace", {
	node("Core", { node("CoreMain", { lobby }) }),
	node("Other", { node("Hidden", { deep }) }),
})
local function find(path: string): Node?
	return PathFind.walk(root, path, child)
end

test("one name is a direct child", function()
	eq(find("Core"), root.children.Core, "Core")
end)

test("a dotted path walks child by child", function()
	eq(find("Core.CoreMain.LiftLobby"), lobby, "the lobby")
end)

test("a missing name anywhere gives nil", function()
	eq(find("Nope"), nil, "missing first")
	eq(find("Core.Nope.LiftLobby"), nil, "missing middle")
	eq(find("Core.CoreMain.Nope"), nil, "missing last")
	eq(find("Core.CoreMain.LiftLobby.Below"), nil, "past a leaf")
end)

test("it finds children only, never deeper descendants", function()
	eq(find("Deep"), nil, "not a recursive search")
	eq(find("Other.Hidden.Deep"), deep, "by its full path")
end)

test("an empty path names no child", function()
	eq(find(""), nil, "empty")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("pathfind tests failed: " .. table.concat(failed, ", "))
end
