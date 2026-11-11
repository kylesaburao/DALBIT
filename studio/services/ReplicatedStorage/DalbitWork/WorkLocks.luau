--!strict
-- WorkLocks: which WORK chips a player's roster roles lock, and the UNLOCK rows the panel shows for them (brief 61 item 35),
-- decided on plain values with no Roblox API, so the offline tests drive it (tests/locks.luau). The lock table is
-- Kit.Profile.RoleLocks (a lock key, the Kit.Store.Passes key that opens it, with its MOON price and the roster roles it
-- covers); `usable` is the set of roster roles the profile reports the player may work (ProfileApi.read's roles).
--
--   WorkLocks.chipLocks(chips, keyOf, usable) -> { [chipId]: lockKey }   the chips locked for the player: a chip whose
--                          role has a lock key and is not in `usable`; a nil `usable` (no profile yet) locks every
--                          lockable chip
--   WorkLocks.rows(locked, locks, passes, order) -> { Row }   one row for each lock that covers a locked chip, in `order`:
--                          { key, moon, robux (the pass's Robux price), pass (whether the pass can be bought: it has an Id) }
-- Types: Chip, Lock, Pass, Row. Offline test: tests/locks.luau.
-- ModuleScript at ReplicatedStorage.DalbitWork.WorkLocks. Mirror of
-- studio/services/ReplicatedStorage/DalbitWork/WorkLocks.luau.
local WorkConfig = require("./WorkConfig")

local WorkLocks = {}

export type Chip = WorkConfig.Chip
export type Lock = { Moon: number, Roles: { string } }
export type Pass = { Robux: number, Id: number? }
export type Row = { key: string, moon: number, robux: number, pass: boolean }

function WorkLocks.chipLocks(
	chips: { Chip },
	keyOf: (role: string) -> string?,
	usable: { [string]: boolean }?
): { [string]: string }
	local out: { [string]: string } = {}
	for _, chip in chips do
		local role = chip.role
		local key = if role ~= nil then keyOf(role) else nil
		if role ~= nil and key ~= nil and (usable == nil or usable[role] ~= true) then
			out[chip.id] = key
		end
	end
	return out
end

function WorkLocks.rows(
	locked: { [string]: string },
	locks: { [string]: Lock },
	passes: { [string]: Pass },
	order: { string }
): { Row }
	local keys: { [string]: boolean } = {}
	for _, key in locked do
		keys[key] = true
	end
	local out: { Row } = {}
	for _, key in order do
		local lock, pass = locks[key], passes[key]
		if keys[key] == true and lock ~= nil and pass ~= nil then
			table.insert(out, { key = key, moon = lock.Moon, robux = pass.Robux, pass = pass.Id ~= nil })
		end
	end
	return out
end

return table.freeze(WorkLocks)
