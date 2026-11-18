--!strict
-- ProfileUpgrades: the stored profile's format steps (ProfileRules.Upgrades: [v] moves a stored value in format v to
-- v + 1, before ProfileRules.decode reads it). Pure Luau on plain values, no Roblox API; driven by tests/profile.luau.
--
--   ProfileUpgrades.retire(raw, R) -> raw   format 1 to 2 (brief 74 item 36: the TONGS cosmetics became CHOPSTICKS):
--       every retired item id (R.retired.items, Catalogue.Retired's) becomes its successor wherever a stored profile
--       keeps item ids: the keys of `owned` and `gifts` (an entry already under the new id stays as it is), the values of
--       `equipped`, and the `item` of each `giving`, `owedOut` and `owedMoon` record; and each retired slot's equip
--       (R.retired.slots) moves to its successor slot when that slot has none, else goes. Nothing owned is lost. Any
--       field missing or of the wrong type is left for decode to default. Idempotent: a value already moved (or moved,
--       then written back as format 1 by an older server) comes out the same.
--   ProfileUpgrades.STEPS                    { [v] = step }: the steps by the format they start from
-- Types: Retired.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileUpgrades. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileUpgrades.luau.

export type Retired = { items: { [string]: string }, slots: { [string]: string } }
type Raw = { [string]: any }
type Rules = { retired: Retired? }

local ProfileUpgrades = {}

-- a map's keys renamed: an old id's value moves to its new id unless the new id already has one
local function renameKeys(map: any, items: { [string]: string })
	if type(map) ~= "table" then
		return
	end
	for old, new in items do
		local v = map[old]
		if v ~= nil then
			map[old] = nil
			if map[new] == nil then
				map[new] = v
			end
		end
	end
end

-- each record's `item` renamed (records keyed by anything: a payment's id)
local function renameItems(records: any, items: { [string]: string })
	if type(records) ~= "table" then
		return
	end
	for _, rec in records do
		if type(rec) == "table" and type(rec.item) == "string" then
			local new = items[rec.item]
			if new ~= nil then
				rec.item = new
			end
		end
	end
end

function ProfileUpgrades.retire(raw: Raw, R: Rules): Raw
	local retired = R.retired
	if retired == nil then
		return raw
	end
	local items = retired.items
	renameKeys(raw.owned, items)
	renameKeys(raw.gifts, items)
	renameItems(raw.giving, items)
	renameItems(raw.owedOut, items)
	renameItems(raw.owedMoon, items)
	local equipped = raw.equipped
	if type(equipped) == "table" then
		for slot, id in equipped do
			if type(id) == "string" and items[id] ~= nil then
				equipped[slot] = items[id]
			end
		end
		for old, new in retired.slots do
			local id = equipped[old]
			equipped[old] = nil
			if id ~= nil and equipped[new] == nil then
				equipped[new] = id
			end
		end
	end
	return raw
end

ProfileUpgrades.STEPS = table.freeze({
	[1] = ProfileUpgrades.retire,
} :: { [number]: (raw: Raw, R: Rules) -> Raw })

return table.freeze(ProfileUpgrades)
