--!strict
-- StorePasses: which game passes a player holds. Ownership is asked of Roblox (UserOwnsGamePassAsync) for each pass that
-- has an Id, with a bounded retry; the answer is cached in the saved profile (`passes`, through a ledger entry) and
-- published with the State. A call that fails keeps the cached value and warns once per player and pass.
--
--   StorePasses.new(d) -> Passes   d: { cfg (Kit.Store), rules (StoreRules), Rules (ProfileRules), market, sessions,
--                                  StoreRetry, wait, say }
--   passes.refresh(userId, onlyKey?)   asks Roblox about every pass with an Id (or just onlyKey) for a player with a live
--                                      profile; a pass whose answer differs from the cached one is recorded and the
--                                      change published (yields)
--   passes.markHeld(userId, key)   records a just-bought pass as held (no ownership call) and publishes it
--   passes.holds(userId, key) -> boolean   the cached holding in the live profile: false without one. STAFF are not
--                                      counted here (a multiplier never counts them)
-- Types: Deps, Passes. Owner: the profile server's store. Values: Kit.Store (Passes, Retry). Offline test:
-- tests/store.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.StorePasses. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/StorePasses.luau.
local StoreTypes = require("./StoreTypes")

local StorePasses = {}

local KIND_PASS = "Pass" -- the ledger kind of a pass entry

export type Deps = {
	cfg: any,
	rules: { passKeys: () -> { string } },
	Rules: { record: (session: any, kind: string, fields: any, id: string?) -> (boolean, any) },
	market: StoreTypes.Market,
	sessions: StoreTypes.Sessions,
	StoreRetry: {
		attempt: <T>(
			call: () -> T,
			retry: { tries: number, gap: number },
			wait: (seconds: number) -> ()
		) -> (boolean, T?, string?),
	},
	wait: (seconds: number) -> (),
	say: (reason: string, message: string) -> (),
}
export type Passes = {
	refresh: (userId: number, onlyKey: string?) -> (),
	holds: (userId: number, key: string) -> boolean,
	markHeld: (userId: number, key: string) -> (),
}

function StorePasses.new(d: Deps): Passes
	local retry = { tries = d.cfg.Retry.Tries, gap = d.cfg.Retry.Gap }

	local function holds(userId: number, key: string): boolean
		local live = d.sessions.live(userId)
		return live ~= nil and live.view().passes[key] ~= nil
	end

	-- whether Roblox says the player owns the pass: true, false, or nil when the call failed (warned once)
	local function owns(userId: number, key: string, passId: number): boolean?
		local ok, owned, err = d.StoreRetry.attempt(function()
			return d.market.userOwnsPass(userId, passId)
		end, retry, d.wait)
		if not ok then
			d.say(
				"pass:" .. userId .. ":" .. key,
				"Store: pass "
					.. key
					.. " of "
					.. userId
					.. " not checked ("
					.. tostring(err)
					.. "): the saved value stands"
			)
			return nil
		end
		return owned == true
	end

	local function refresh(userId: number, onlyKey: string?)
		local changed: { [string]: boolean } = {}
		local any = false
		for _, key in d.rules.passKeys() do
			local id = d.cfg.Passes[key].Id
			if id ~= nil and (onlyKey == nil or onlyKey == key) then
				local owned = owns(userId, key, id)
				-- the profile is read after the yield: a player who left meanwhile has none, and nothing is recorded
				local live = d.sessions.live(userId)
				if owned ~= nil and live ~= nil and (live.view().passes[key] ~= nil) ~= owned then
					changed[key] = owned
					any = true
				end
			end
		end
		local live = d.sessions.live(userId)
		if any and live ~= nil then
			d.Rules.record(live.session, KIND_PASS, { passes = changed })
			d.sessions.changed(userId)
		end
	end

	-- a pass whose purchase just finished is held: recorded without asking Roblox (its ownership call can still answer
	-- false for a while); a cached true is only ever cleared by a successful check
	local function markHeld(userId: number, key: string)
		local live = d.sessions.live(userId)
		if live == nil or live.view().passes[key] ~= nil then
			return
		end
		d.Rules.record(live.session, KIND_PASS, { passes = { [key] = true } })
		d.sessions.changed(userId)
	end

	return { refresh = refresh, holds = holds, markHeld = markHeld }
end

return table.freeze(StorePasses)
