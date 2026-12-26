--!strict
-- StoreSaves: the Robux store's direct writes to a player's profile key, for a player who has no loaded session in this
-- server (left, never here, or a blind session whose load failed). A write is UpdateAsync with ProfileRules' transform,
-- encode(merge(decode(old), { entries })), through StoreRetry with Kit.Store.Retry's tries and gap; the entries come
-- from a function of the stored profile, so a grant can fall back on what the store really holds.
--   A first-time recipient (the key holds nothing): decode gives nil and merge treats it as a first-ever profile, so that
--   write credits the Welcome MOON in the same merge (once: the key holds a profile from then on) and the player's later
--   join shows no welcome. The receipt and the grant land in that same write.
--
--   StoreSaves.new(d) -> Saves   d: { data (StoreTypes.Data), key (userId -> key), Rules (decode, encode, merge), R,
--                                retry ({ tries, gap }), StoreRetry, wait }
--   saves.read(userId) -> (ok, profile?, err?)     the decoded stored profile, nil when none is stored
--   saves.write(userId, entryFor) -> (ok, profile?, err?)   entryFor(stored profile or nil) -> the entries to merge; ok when
--                                the write landed, and the profile written
-- Types: Deps, Saves. Owner: the profile server's store. Offline test: tests/store.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.StoreSaves. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/StoreSaves.luau.
local StoreTypes = require("./StoreTypes")

local StoreSaves = {}

export type Retry = { tries: number, gap: number }
export type Deps = {
	data: StoreTypes.Data,
	key: (userId: number) -> string,
	Rules: {
		decode: (raw: any, R: any) -> any,
		encode: (p: any, R: any) -> any,
		merge: (stored: any, ledger: any, R: any) -> any,
	},
	R: any,
	retry: Retry,
	StoreRetry: {
		attempt: <T>(call: () -> T, retry: Retry, wait: (seconds: number) -> ()) -> (boolean, T?, string?),
	},
	wait: (seconds: number) -> (),
}
export type Saves = {
	read: (userId: number) -> (boolean, any, string?),
	write: (userId: number, entryFor: (stored: any) -> { any }) -> (boolean, any, string?),
}

-- One transport attempt for either writer. UpdateAsync may rerun the callback on a different
-- value. Only expose the last prepared result after the transport returns successfully.
function StoreSaves.transform<T>(
	update: (string, (any) -> any) -> (),
	key: string,
	prepare: (any) -> (any, T)
): (T?, string?)
	local result: T? = nil
	local failure: string? = "UpdateAsync returned without running the transform"
	update(key, function(old: any): any
		result = nil
		failure = nil
		local ok, encoded, candidate = pcall(prepare, old)
		if not ok or encoded == nil or candidate == nil then
			failure = if ok then "profile transform rejected" else tostring(encoded)
			return nil
		end
		result = candidate
		return encoded
	end)
	return result, failure
end

function StoreSaves.new(d: Deps): Saves
	local function read(userId: number): (boolean, any, string?)
		local ok, decoded, err = d.StoreRetry.attempt(function()
			local raw = d.data.get(d.key(userId))
			return d.Rules.decode(raw, d.R)
		end, d.retry, d.wait)
		if not ok then
			return false, nil, err
		end
		return true, decoded, nil
	end

	local function write(userId: number, entryFor: (stored: any) -> { any }): (boolean, any, string?)
		local failure: string? = nil
		local ok, written, err = d.StoreRetry.attempt(function()
			local candidate: any
			candidate, failure = StoreSaves.transform(d.data.update, d.key(userId), function(old: any): (any, any)
				local stored = d.Rules.decode(old, d.R)
				local merged = d.Rules.merge(stored, { entries = entryFor(stored), equips = {} }, d.R)
				return d.Rules.encode(merged, d.R), merged
			end)
			return candidate
		end, d.retry, d.wait)
		if not ok then
			return false, nil, err
		end
		return failure == nil, written, failure
	end

	return { read = read, write = write }
end

return table.freeze(StoreSaves)
