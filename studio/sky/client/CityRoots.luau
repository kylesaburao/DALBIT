--!strict
-- The city lights' roots (brief 42): finds each root CityLights switches lit parts under, by a path of child names
-- from a container (Workspace), without waiting on one. Each path resolves on its own: a segment found is followed at
-- once; a segment absent arms one listener on its parent's ChildAdded, which disconnects itself when a child of that
-- name arrives and carries on from it, so a root that appears later (or streams in, one level at a time) is picked up,
-- and a root that never comes costs one idle listener and nothing else. Pure Luau with no Roblox API: the caller passes
-- how to find a child, listen for children and read a name, so the offline tests (studio/sky/tests/cityroots.luau)
-- drive it with plain tables.
--   CityRoots.watch(top, paths, w)   for each path: w.found(root, path) once its last segment is found; w.waiting(path,
--                                    segment) each time a segment is absent and a listener is armed for it;
--                                    every listener's disconnect goes to w.keep, so the caller's lifetime ends them
-- Types: Path (child names from the container down to the root), Watcher<T> (the caller's operations on a node T).
-- ModuleScript at ReplicatedStorage.DalbitSky.CityRoots. Mirror of studio/sky/client/CityRoots.luau in the project
-- folder.
local CityRoots = {}

export type Path = { string }
export type Watcher<T> = {
	find: (parent: T, name: string) -> T?,
	-- connects fn to parent's ChildAdded and returns what disconnects it
	onChild: (parent: T, fn: (child: T) -> ()) -> () -> (),
	nameOf: (node: T) -> string,
	found: (root: T, path: Path) -> (),
	waiting: (path: Path, segment: string) -> (),
	keep: (disconnect: () -> ()) -> (),
}

-- follows path from node at segment i, arming a listener where a segment is absent
local function resolve<T>(node: T, path: Path, i: number, w: Watcher<T>)
	if i > #path then
		w.found(node, path)
		return
	end
	local segment = path[i]
	local child = w.find(node, segment)
	if child ~= nil then
		resolve(child, path, i + 1, w)
		return
	end
	w.waiting(path, segment)
	local done = false
	local disconnect: (() -> ())? = nil
	disconnect = w.onChild(node, function(added: T)
		if done or w.nameOf(added) ~= segment then
			return
		end
		done = true
		if disconnect ~= nil then
			disconnect()
		end
		resolve(added, path, i + 1, w)
	end)
	if disconnect ~= nil then
		w.keep(disconnect)
	end
end

function CityRoots.watch<T>(top: T, paths: { Path }, w: Watcher<T>)
	for _, path in paths do
		resolve(top, path, 1, w)
	end
end

return table.freeze(CityRoots)
