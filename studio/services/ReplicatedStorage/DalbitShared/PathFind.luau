--!strict
-- PathFind: an Instance under a root by a dotted path ("Dalbit.Building", "Core.CoreMain.LiftLobby"), the rule the
-- lifts, the seat groups, the seat prompts, the NPCs' geometry and the profile each keep by hand. Each name in turn is
-- the child of the one before (FindFirstChild, not recursive); a missing name anywhere along the path gives nil. It
-- never waits: a caller that needs a part that may not be there yet listens for it instead. No Roblox API beyond the
-- root's FindFirstChild, so the offline tests drive it with plain tables.
--
--   PathFind.find(root, path) -> Instance?   the instance at `path` under `root`, or nil
--   PathFind.SEPARATOR                       the character between a path's names
-- Shared: any system that names a place in the tree by a dotted path (Kit and the names tables). Owner: b6. Offline
-- test: tests/pathfind.luau.
-- ModuleScript at ReplicatedStorage.DalbitShared.PathFind. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/PathFind.luau.
local PathFind = {}

PathFind.SEPARATOR = "."

function PathFind.find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for _, name in string.split(path, PathFind.SEPARATOR) do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end

return table.freeze(PathFind)
