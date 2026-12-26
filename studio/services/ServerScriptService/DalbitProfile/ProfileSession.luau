--!strict
-- Server configuration for both profile writers and the read path. Existing
-- stores retain their unmarked format. Unsupported data never becomes a load.
-- Offline: DalbitFood/tests/wrap_recovery.luau.
local WrapDiscovery = require("./WrapDiscovery")
local ProfileLoad = require("./ProfileLoad")
local ProfileState = require("./ProfileState")
local Names = require("../../ReplicatedStorage/DalbitGoals/GoalsNames")
local Decode = require("../../ReplicatedStorage/DalbitGoals/GoalDecode")
local Session = {}

-- Decode with the same checks as ledger mode, but write only the legacy fields.
-- A goals snapshot owns these fields alone. Keep unknown siblings from the latest
-- durable page even if a stale writer also carries a copy.
local function legacyPage(data: any, current: any): any
	if data == nil then
		return nil
	end
	assert(type(data) == "table" and data.goalLedgerVersion == nil, "ProfileSession: incompatible goals")
	local checked = Decode.read(data)
	local nextPage = table.clone(data)
	if current ~= nil then
		for key, value in current do
			nextPage[key] = value
		end
	end
	local fields = Names.Field
	nextPage[fields.State] = checked.state
	nextPage[fields.Hidden] = checked.hidden
	nextPage[fields.Flight] = checked.flight
	nextPage[fields.Purchases] = checked.purchases
	return nextPage
end

function Session.configure(R: any, kit: any)
	R.purchaseSection = Names.Section.Saved
	R.purchaseField = Names.Field.Purchases
	R.legacyGoals = Names.Section.Saved
	R.legacyPage = legacyPage
	R.wraps = WrapDiscovery.new(kit.Food.Wraps.Classics, false)
end

type LoaderRules = { loaded: (any, any) -> (), decode: (any, any) -> any }
export type Loader = {
	Rules: LoaderRules,
	R: any,
	K: { LoadTries: number, LoadRetry: number, RetryEvery: number },
	key: (Player) -> string,
	read: ((string) -> any)?,
	wait: (number) -> (),
	states: { [Player]: ProfileState.State },
	rejected: (Player, string) -> (),
}
function Session.loader(d: Loader): ProfileLoad.Load
	return ProfileLoad.new({
		K = d.K,
		key = d.key,
		read = d.read,
		wait = d.wait,
		load = function(session, raw)
			local decoded = d.Rules.decode(raw, d.R)
			d.Rules.loaded(session, decoded)
			return true, nil
		end,
		rejected = d.rejected,
		active = function(player, s)
			return d.states[player] == s
		end,
	})
end

-- Bind the server's DataStore transport to the same loader as isolated fixtures.
function Session.server(
	store: DataStore?,
	rules: LoaderRules,
	R: any,
	K: any,
	key: (Player) -> string,
	states: { [Player]: ProfileState.State }
): ProfileLoad.Load
	return Session.loader({
		Rules = rules,
		R = R,
		K = K,
		key = key,
		states = states,
		rejected = function(player, why)
			warn(`DalbitProfile: rejected retry for {player.Name}: {why}`)
		end,
		read = if store ~= nil
			then function(k: string)
				return store:GetAsync(k)
			end
			else nil,
		wait = function(seconds: number)
			task.wait(seconds)
		end,
	})
end
return table.freeze(Session)
