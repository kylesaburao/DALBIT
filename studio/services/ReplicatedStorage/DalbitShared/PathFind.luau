--!strict
-- PathFind: an Instance under a root by a dotted path ("Dalbit.Building", "Core.CoreMain.LiftLobby"), the rule the
-- lifts, the seat groups, the seat prompts, the NPCs' geometry and the profile each keep by hand. Each name in turn is
-- the child of the one before (FindFirstChild, not recursive); a missing name anywhere along the path gives nil. It
-- never waits: a caller that needs a part that may not be there yet listens for it instead. The walk is pure (the
-- step to a child is passed in), so the offline tests drive it with a typed tree of plain tables; find is the walk over
-- an Instance's FindFirstChild (a Roblox class can't stand in for a plain table type, so the step is a function).
--
--   PathFind.find(root, path) -> Instance?    the instance at `path` under `root`, or nil
--   PathFind.walk(root, path, child) -> N?    the same over any tree: child(node, name) is node's child of that name,
--                                             or nil
--   PathFind.SEPARATOR                        the character between a path's names
-- Types: Child<N>.
-- Shared: any system that names a place in the tree by a dotted path (Kit and the names tables). Owner: b6. Offline
-- test: tests/pathfind.luau.
-- ModuleScript at ReplicatedStorage.DalbitShared.PathFind. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/PathFind.luau.
local PathFind = {}

PathFind.SEPARATOR = "."

export type Child<N> = (node: N, name: string) -> N?

function PathFind.walk<N>(root: N, path: string, child: Child<N>): N?
	local node: N? = root
	for _, name in string.split(path, PathFind.SEPARATOR) do
		if node == nil then
			return nil
		end
		node = child(node, name)
	end
	return node
end

local function childOf(node: Instance, name: string): Instance?
	return node:FindFirstChild(name)
end

function PathFind.find(root: Instance, path: string): Instance?
	return PathFind.walk(root, path, childOf)
end

return table.freeze(PathFind)
