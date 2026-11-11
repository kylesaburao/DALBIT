--!strict
-- ProfileMeshCache: one machine's per-session cache of items' built mesh templates. An item's template is built once
-- (never twice: a second request while it builds, or after it failed, starts nothing) and kept; a build that is not
-- finished, failed, or has no meshes yet gives callers nothing, so they build the parts version. No Roblox API: the
-- seam is passed in, so tests/mesh_cache.luau drives it offline with fakes.
--
--   ProfileMeshCache.new(seam) -> Cache<T>
--     seam.list(id) -> (M?, string?)        the item's meshes (nil: none to build, with the reason to warn, or no reason
--                                           to stay silent when the item has no mesh entry at all)
--     seam.create(id, meshes) -> T          builds the template; yields; errors on any failure (run in pcall)
--     seam.spawn(fn)                        runs fn on its own thread (task.spawn)
--     seam.warn(message)                    the warning sink
--   cache.get(id) -> T?                     the template when ready; else nil, and the first call for an id starts its
--                                           one build. A finished build serves new requests only; what callers already
--                                           built stays as built (no hot-swap).
--   cache.onReady(fn) -> disconnect         fn(id) is called each time an item's template becomes ready (once per item,
--                                           after get(id) returns it); the returned function stops the calls. No
--                                           polling: callers rebuild what they showed as parts when it fires.
--   cache.fault(id, reason)                 the item shows its parts version for `reason`: warned once per item per
--                                           session, whatever else warned for it
-- Types: Seam, Cache. Owner: the profile (mb1). Offline test: tests/mesh_cache.luau.
local SayOnce = require("../DalbitShared/SayOnce")

local ProfileMeshCache = {}

export type Seam<M, T> = {
	list: (id: string) -> (M?, string?),
	create: (id: string, meshes: M) -> T,
	spawn: (fn: () -> ()) -> (),
	warn: (message: string) -> (),
}
export type Cache<T> = {
	get: (id: string) -> T?,
	onReady: (fn: (id: string) -> ()) -> () -> (),
	fault: (id: string, reason: string) -> (),
}

local STATE = table.freeze({ Building = "building", Ready = "ready", Failed = "failed" })
local LISTENER_WARNING = "ProfileMeshCache: a ready listener for %s failed: %s"
local WARNING = "ProfileMeshCache: %s shows its parts version: %s"

type Entry<T> = { state: string, value: T? }

function ProfileMeshCache.new<M, T>(seam: Seam<M, T>): Cache<T>
	local entries: { [string]: Entry<T> } = {}
	local say = SayOnce.new(seam.warn)
	local listeners: { [number]: (id: string) -> () } = {}
	local nextToken = 0

	local function fault(id: string, reason: string)
		say(id, string.format(WARNING, id, reason))
	end

	local function build(id: string, meshes: M, entry: Entry<T>)
		local ok, result = pcall(seam.create, id, meshes)
		if ok then
			entry.value = result :: T
			entry.state = STATE.Ready
			for _, fn in table.clone(listeners) do
				local run: (string) -> ...unknown = fn
				local called, why = pcall(run, id)
				if not called then
					seam.warn(string.format(LISTENER_WARNING, id, tostring(why)))
				end
			end
		else
			entry.state = STATE.Failed
			fault(id, tostring(result))
		end
	end

	local function get(id: string): T?
		local entry = entries[id]
		if entry ~= nil then
			return entry.value
		end
		local meshes, reason = seam.list(id)
		if meshes == nil then
			entries[id] = { state = STATE.Failed, value = nil }
			if reason ~= nil then
				fault(id, reason)
			end
			return nil
		end
		local made: Entry<T> = { state = STATE.Building, value = nil }
		entries[id] = made
		seam.spawn(function()
			build(id, meshes, made)
		end)
		return nil
	end

	local function onReady(fn: (id: string) -> ()): () -> ()
		nextToken += 1
		local token = nextToken
		listeners[token] = fn
		return function()
			listeners[token] = nil
		end
	end

	return { get = get, onReady = onReady, fault = fault }
end

return table.freeze(ProfileMeshCache)
