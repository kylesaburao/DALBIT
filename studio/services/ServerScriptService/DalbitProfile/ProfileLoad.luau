--!strict
-- ProfileLoad owns initial reads and retries. A successful concurrent write wins over a stale read.
-- load validates and applies atomically without yielding. rejected reports the first validation failure during retry.
-- The caller starts session play after initial returns and announces only authoritative profiles.
-- Offline test from the repo root: luau studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau
local ProfileState = require("./ProfileState")
type State = ProfileState.State
export type Deps = {
	read: ((key: string) -> any)?,
	wait: (number) -> (),
	load: (session: any, raw: any) -> (boolean, string?),
	rejected: ((Player, string) -> ())?,
	active: (player: Player, s: State) -> boolean,
	key: (Player) -> string,
	K: { LoadTries: number, LoadRetry: number, RetryEvery: number },
}
export type Load = {
	initial: (Player, State) -> (boolean, string?),
	retry: (Player, State) -> boolean,
}
local ProfileLoad = {}
function ProfileLoad.new(d: Deps): Load
	local function pending(player: Player, s: State): boolean
		return d.active(player, s) and not s.leaving and not s.session.ledger.loaded
	end
	local function attempt(player: Player, s: State): (boolean, string?, boolean)
		local read = d.read
		if read == nil then
			return false, "no DataStore", false
		end
		local ok, raw = pcall(read, d.key(player))
		if not ok then
			return false, tostring(raw), false
		end
		if not pending(player, s) then
			return false, nil, false
		end
		local ran, accepted, reason = pcall(d.load, s.session, raw)
		if not ran then
			return false, tostring(accepted), true
		end
		if accepted ~= true then
			return false, reason or "profile rejected", true
		end
		return true, nil, false
	end
	local function initial(player: Player, s: State): (boolean, string?)
		for try = 1, d.K.LoadTries do
			if not pending(player, s) then
				break
			end
			local loaded, why = attempt(player, s)
			if loaded or not pending(player, s) or try == d.K.LoadTries or d.read == nil then
				return loaded, why
			end
			d.wait(d.K.LoadRetry)
		end
		return false, nil
	end
	local function retry(player: Player, s: State): boolean
		local report = d.rejected
		while d.read ~= nil and pending(player, s) do
			d.wait(d.K.RetryEvery)
			if not pending(player, s) then
				break
			end
			local loaded, why, rejected = attempt(player, s)
			if loaded then
				return true
			end
			if rejected and why ~= nil and report ~= nil then
				report(player, why)
				report = nil
			end
		end
		return false
	end
	return { initial = initial, retry = retry }
end
return table.freeze(ProfileLoad)
