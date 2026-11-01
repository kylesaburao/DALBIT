--!strict
-- Offline tests for the shared dotted-path finder PathFind (ReplicatedStorage.DalbitShared.PathFind). Run from the repo
-- root:
--     luau studio/services/ReplicatedStorage/DalbitShared/tests/pathfind.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tree is plain
-- tables with a FindFirstChild method (direct children only, as the Instance's).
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

type Node = { Name: string, children: { [string]: Node }, FindFirstChild: (self: Node, name: string) -> Node? }

local function node(name: string, kids: { Node }?): Node
	local children: { [string]: Node } = {}
	for _, k in (if kids ~= nil then kids else {}) do
		children[k.Name] = k
	end
	return {
		Name = name,
		children = children,
		FindFirstChild = function(self: Node, child: string): Node?
			return self.children[child]
		end,
	}
end

local lobby = node("LiftLobby")
local deep = node("Deep")
local root = node("Workspace", {
	node("Core", { node("CoreMain", { lobby }) }),
	node("Other", { node("Hidden", { deep }) }),
})
-- the fake tree stands in for Instances, so find is called through a type that takes it
local find = PathFind.find :: (root: any, path: string) -> any

test("one name is a direct child", function()
	eq(find(root, "Core"), root.children.Core, "Core")
end)

test("a dotted path walks child by child", function()
	eq(find(root, "Core.CoreMain.LiftLobby"), lobby, "the lobby")
end)

test("a missing name anywhere gives nil", function()
	eq(find(root, "Nope"), nil, "missing first")
	eq(find(root, "Core.Nope.LiftLobby"), nil, "missing middle")
	eq(find(root, "Core.CoreMain.Nope"), nil, "missing last")
	eq(find(root, "Core.CoreMain.LiftLobby.Below"), nil, "past a leaf")
end)

test("it finds children only, never deeper descendants", function()
	eq(find(root, "Deep"), nil, "not a recursive search")
	eq(find(root, "Other.Hidden.Deep"), deep, "by its full path")
end)

test("an empty path names no child", function()
	eq(find(root, ""), nil, "empty")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("pathfind tests failed: " .. table.concat(failed, ", "))
end
