--!strict
-- Limiter: the per-player rate limit every remote handler checks (docs/ops/rules.md "Remotes trust nothing" and
-- "Architecture patterns" P3). One sender's acts of a kind go through at most one per gaps[act] seconds: allow says
-- whether this one does, and counts it when it does; a refused act never moves the sender's last time. An act with no
-- gap is refused, and warned of once per act through the Say passed in. Pure Luau with no Roblox API: the time is passed
-- to each call (the caller's clock: os.clock() or the server clock), so the offline tests drive it.
--
--   Limiter.new(gaps, say) -> Limiter<K>   gaps: act -> seconds; say: a SayOnce.Say for the unknown acts
--   limiter.allow(who, act, now) -> boolean   true (and counted) when `now` is at least gaps[act] after who's last
--                                              allowed `act`; false otherwise
--   limiter.forget(who)                    drops who's record: call it when the sender leaves (Players.PlayerRemoving,
--                                          a character's removal); nothing else forgets a sender
-- K is the sender's type: a Player for most remotes, a character Model where acts are the character's.
-- Types: Gaps, Limiter<K>.
-- Shared: every system's remote handlers. Owner: b6. Offline test: tests/limiter.luau.
-- ModuleScript at ReplicatedStorage.DalbitShared.Limiter. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/Limiter.luau.
local SayOnce = require("./SayOnce")

local Limiter = {}

export type Gaps = { [string]: number }
export type Limiter<K> = {
	allow: (who: K, act: string, now: number) -> boolean,
	forget: (who: K) -> (),
}

-- the reason an unknown act is warned under (one warning per act)
local UNKNOWN_REASON = "Limiter.unknown:"

function Limiter.new<K>(gaps: Gaps, say: SayOnce.Say): Limiter<K>
	local last: { [K]: { [string]: number } } = {}
	local function allow(who: K, act: string, now: number): boolean
		local gap = gaps[act]
		if gap == nil then
			say(UNKNOWN_REASON .. act, "Limiter: no gap for act " .. act .. ", so it is refused")
			return false
		end
		local mine = last[who]
		if mine == nil then
			mine = {}
			last[who] = mine
		end
		local at = mine[act]
		if at ~= nil and now - at < gap then
			return false
		end
		mine[act] = now
		return true
	end
	local function forget(who: K)
		last[who] = nil
	end
	return table.freeze({ allow = allow, forget = forget })
end

return table.freeze(Limiter)
