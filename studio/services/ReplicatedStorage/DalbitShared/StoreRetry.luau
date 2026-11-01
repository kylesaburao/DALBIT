--!strict
-- StoreRetry: a DataStore call with a bounded retry (docs/ops/rules.md "Yields and external calls"), the rule the
-- settings' and the profile's loads keep by hand. The call runs in a pcall up to `tries` times, `gap` seconds apart,
-- and stops at the first success; after the last failed try it gives up and hands back the error, for the caller to
-- warn of and to fall back on (the settings and the profile carry on unsaved). Pure Luau with no Roblox API: the store
-- call is a function the caller closes over its store and key (`function() return store:GetAsync(key) end`; a typed
-- DataStore can't stand in for a plain table type, so the store itself isn't passed), and the wait is passed in
-- (task.wait), so the offline tests drive it with fakes. It yields only through `wait`.
--
--   StoreRetry.attempt(call, retry, wait) -> (ok, value?, err?)   call() up to retry.tries times, waiting retry.gap
--       between; ok and its result, or false and the last error's text
--   StoreRetry.load(get, retry, wait) -> (ok, value?, err?)       attempt over a GetAsync call: the stored value
--   StoreRetry.save(update, retry, wait) -> (ok, err?)            attempt over an UpdateAsync or SetAsync call. Today's
--       saves try once (retry.tries 1) and retry by scheduling the next save; a caller keeps that schedule
-- Retry: { tries (at least 1), gap (seconds) }, the caller's Kit values (Kit.Settings.LoadTries and LoadRetry for the
-- loads); none is defaulted here. A caller still checks its own state after a yield (the player left while loading).
-- Types: Retry, Wait.
-- Shared: the server's DataStore users (settings, profile). Owner: b6. Offline test: tests/storeretry.luau.
-- ModuleScript at ReplicatedStorage.DalbitShared.StoreRetry. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/StoreRetry.luau.
local StoreRetry = {}

export type Retry = { tries: number, gap: number }
export type Wait = (seconds: number) -> ()

function StoreRetry.attempt<T>(call: () -> T, retry: Retry, wait: Wait): (boolean, T?, string?)
	assert(retry.tries >= 1, "StoreRetry: tries must be at least 1")
	local err = ""
	for try = 1, retry.tries do
		local ok, result = pcall(call)
		if ok then
			return true, result, nil
		end
		err = tostring(result)
		if try < retry.tries then
			wait(retry.gap)
		end
	end
	return false, nil, err
end

function StoreRetry.load<T>(get: () -> T, retry: Retry, wait: Wait): (boolean, T?, string?)
	return StoreRetry.attempt(get, retry, wait)
end

function StoreRetry.save<T>(update: () -> T, retry: Retry, wait: Wait): (boolean, string?)
	local ok, _, err = StoreRetry.attempt(update, retry, wait)
	return ok, err
end

return table.freeze(StoreRetry)
