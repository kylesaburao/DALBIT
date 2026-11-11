--!strict
-- StorePolicy: what PolicyService says a player may do with Robux in this server (Kit.Store.PolicyKeys). Each player's
-- policy is read once with a bounded retry; a read that fails or lacks a key is unknown, and unknown means gifting off
-- and buying on, warned once per player.
--
--   StorePolicy.new(d) -> Policy   d: { cfg (Kit.Store), policyOf (userId -> table, throws on failure), StoreRetry, wait,
--                                  say (SayOnce.Say) }
--   policy.load(userId)            reads and keeps the player's policy (yields); call it at join
--   policy.mayGift(buyerId, recipientId) -> boolean   both have IsPaidItemTradingAllowed true
--   policy.mayBuy(userId) -> boolean   IsEligibleToPurchaseCommerceProduct when present (missing key = true)
--   policy.forget(userId)          drops the player's policy on leaving
-- Types: Deps, Policy. Owner: the profile server's store. Values: Kit.Store (PolicyKeys, Retry). Offline test:
-- tests/store.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.StorePolicy. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/StorePolicy.luau.
local StorePolicy = {}

export type Deps = {
	cfg: any,
	policyOf: (userId: number) -> { [string]: any },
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
export type Policy = {
	load: (userId: number) -> (),
	mayGift: (buyerId: number, recipientId: number) -> boolean,
	mayBuy: (userId: number) -> boolean,
	forget: (userId: number) -> (),
}

function StorePolicy.new(d: Deps): Policy
	local keys = d.cfg.PolicyKeys
	local retry = { tries = d.cfg.Retry.Tries, gap = d.cfg.Retry.Gap }
	local gift: { [number]: boolean } = {}
	local buy: { [number]: boolean } = {}

	local function load(userId: number)
		local ok, info, err = d.StoreRetry.attempt(function()
			return d.policyOf(userId)
		end, retry, d.wait)
		if not ok or type(info) ~= "table" then
			d.say(
				"policy:" .. userId,
				"Store: policy of " .. userId .. " unknown (" .. tostring(err) .. "): gifting off, buying on"
			)
			return
		end
		gift[userId] = info[keys.Gift] == true
		buy[userId] = info[keys.Buy] ~= false
	end

	return {
		load = load,
		mayGift = function(buyerId: number, recipientId: number): boolean
			return gift[buyerId] == true and gift[recipientId] == true
		end,
		mayBuy = function(userId: number): boolean
			return buy[userId] ~= false
		end,
		forget = function(userId: number)
			gift[userId] = nil
			buy[userId] = nil
		end,
	}
end

return table.freeze(StorePolicy)
