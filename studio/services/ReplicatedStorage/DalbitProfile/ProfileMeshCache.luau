--!strict
-- ProfileMeshCache: one machine's per-session cache of items' built mesh templates. An item's template is built once,
-- inline on the first get (never twice: a later request, or one after it failed, builds nothing) and kept; a build that
-- failed or has no meshes gives callers nothing, so they build the parts version. No Roblox API: the seam is passed in,
-- so tests/mesh_cache.luau drives it offline with fakes.
--
--   ProfileMeshCache.new(seam) -> Cache<T>
--     seam.list(id) -> (M?, string?)        the item's meshes (nil: none to build, with the reason to warn, or no reason
--                                           to stay silent when the item has no mesh entry at all)
--     seam.create(id, meshes) -> T          builds the template without yielding; errors on any failure (run in pcall)
--     seam.warn(message)                    the warning sink
--   cache.get(id) -> T?                     the template: the first call for an id builds it and returns it at once;
--                                           nil when the item has none (the reason is warned once)
--   cache.onReady(fn) -> disconnect         kept for callers that rebuild what they showed as parts: a template is ready
--                                           inside the get that asks for it, so that caller builds from it and fn is
--                                           never called; the returned function does nothing
--   cache.fault(id, reason)                 the item shows its parts version for `reason`: warned once per item per
--                                           session, whatever else warned for it
-- Types: Seam, Cache. Owner: the profile (mb1). Offline test: tests/mesh_cache.luau.
local SayOnce = require("../DalbitShared/SayOnce")

local ProfileMeshCache = {}

export type Seam<M, T> = {
	list: (id: string) -> (M?, string?),
	create: (id: string, meshes: M) -> T,
	warn: (message: string) -> (),
}
export type Cache<T> = {
	get: (id: string) -> T?,
	onReady: (fn: (id: string) -> ()) -> () -> (),
	fault: (id: string, reason: string) -> (),
}

local WARNING = "ProfileMeshCache: %s shows its parts version: %s"

function ProfileMeshCache.new<M, T>(seam: Seam<M, T>): Cache<T>
	local entries: { [string]: { value: T? } } = {}
	local say = SayOnce.new(seam.warn)

	local function fault(id: string, reason: string)
		say(id, string.format(WARNING, id, reason))
	end

	local function get(id: string): T?
		local entry = entries[id]
		if entry ~= nil then
			return entry.value
		end
		local meshes, reason = seam.list(id)
		if meshes == nil then
			entries[id] = { value = nil }
			if reason ~= nil then
				fault(id, reason)
			end
			return nil
		end
		local ok, result = pcall(seam.create, id, meshes)
		if ok then
			entries[id] = { value = result :: T }
			return result :: T
		end
		entries[id] = { value = nil }
		fault(id, tostring(result))
		return nil
	end

	local function onReady(_fn: (id: string) -> ()): () -> ()
		return function() end
	end

	return { get = get, onReady = onReady, fault = fault }
end

return table.freeze(ProfileMeshCache)
