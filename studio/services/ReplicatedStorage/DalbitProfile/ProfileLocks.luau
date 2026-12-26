--!strict
-- ProfileLocks: which roster roles a profile may work (brief 61 item 35, no trial), pure Luau on plain values with no
-- Roblox API. A lock (Kit.Profile.RoleLocks) is keyed by the Kit.Store.Passes key that opens it and names the roster roles
-- it covers and its MOON price; every other role is free. A locked role is usable when its lock is opened with MOON (the
-- profile's `unlocked`) or by its pass (`passes`), when the player is STAFF, or when the profile has a saved shift in
-- the role already (the answer 12 rule: a role worked stays usable).
--
--   ProfileLocks.new(cfg, Rules?) -> Locks  cfg: Kit.Profile.RoleLocks; Rules: ProfileRules (view, record), needed only by unlock
--   locks.keyOf(role) -> string?           the lock key covering a roster role, nil for a free role
--   locks.lock(key) -> Lock?               a lock by key
--   locks.usable(roster, held) -> { string }   the roster roles (in the roster's order) the profile may work; held: the
--                                          profile's { unlocked, passes, shifts } with acknowledged locks and shifts, and whether it is STAFF
--   locks.unlock(session, key, R) -> (boolean, any)   spend the lock's MOON to open it: a ledger entry of Kind.Unlock that
--                                          the merge refuses (as a purchase) when the stored balance can't cover it; (true,
--                                          entry), or (false, why), why one of ProfileLocks.Why: Lock (no such key), Owned
--                                          (opened already, or its pass is held), Loaded (the stored balance is not known
--                                          yet), Balance
--   ProfileLocks.Why                       the refusals' names
-- Types: Lock, Config, Held, Locks. Offline test: tests/locks.luau.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileLocks. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileLocks.luau.
local ProfileKinds = require("./ProfileKinds")

local ProfileLocks = {}

ProfileLocks.Why = table.freeze({ Lock = "lock", Owned = "owned", Loaded = "loaded", Balance = "balance" })
local Why = ProfileLocks.Why

export type Lock = { Moon: number, Roles: { string } }
export type Config = { [string]: Lock }
export type Held = {
	unlocked: { [string]: boolean },
	passes: { [string]: boolean },
	shifts: { [string]: number },
	staff: boolean,
}
export type Locks = {
	keyOf: (role: string) -> string?,
	lock: (key: string) -> Lock?,
	usable: (roster: { string }, held: Held) -> { string },
	unlock: (session: any, key: string, R: any) -> (boolean, any),
}

function ProfileLocks.new(cfg: Config, Rules: any?): Locks
	local byRole: { [string]: string } = {}
	for key, lock in cfg do
		for _, role in lock.Roles do
			byRole[role] = key
		end
	end
	local locks = {} :: Locks
	function locks.keyOf(role: string): string?
		return byRole[role]
	end
	function locks.lock(key: string): Lock?
		return cfg[key]
	end
	function locks.usable(roster: { string }, held: Held): { string }
		local out: { string } = {}
		for _, role in roster do
			local key = byRole[role]
			if
				key == nil
				or held.staff
				or held.unlocked[key] == true
				or held.passes[key] == true
				or (held.shifts[role] or 0) > 0
			then
				table.insert(out, role)
			end
		end
		return out
	end
	function locks.unlock(session: any, key: string, R: any): (boolean, any)
		local lock = cfg[key]
		if lock == nil or Rules == nil then
			return false, Why.Lock
		end
		-- A previous save can change the balance under a still-pending debit,
		-- removing it from the merged view before its own write has settled.
		for _, pending in session.ledger.entries do
			if pending.unlock == key then
				return false, Why.Owned
			end
		end
		local v = Rules.view(session, R)
		if v.unlocked[key] ~= nil or v.passes[key] ~= nil then
			return false, Why.Owned
		end
		if not session.ledger.loaded then
			return false, Why.Loaded
		end
		if v.balance < lock.Moon then
			return false, Why.Balance
		end
		return Rules.record(session, ProfileKinds.Kind.Unlock, { unlock = key, price = lock.Moon })
	end
	return table.freeze(locks)
end

return table.freeze(ProfileLocks)
