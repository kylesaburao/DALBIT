--!strict
-- The staff teleport's targets, grouped (brief 42 answers 49 and 61): pure, no Roblox API, the values passed in.
-- Kit publishes the targets on SkySync's Panel as one entry per chip (Teleports: its key; TeleportLabels: its label;
-- TeleportGroupOf: its group's id) and one per group (TeleportGroupIds, TeleportGroupLabels), group by group in
-- Kit.Lifts.TeleportGroups' order. PanelTeleport draws them from groups(); SkyStaff takes a teleport only to a key
-- landable() passes.
--   TeleportTargets.groups(keys, labels, groupOf, ids, groupLabels) -> ({ Group }, { string })
--     the groups with at least one chip, in ids' order, each its chips in the published order; and the keys left out
--     (no label, or a group not in ids or without a label), for the caller to warn of. A group with no chip is not
--     returned.
--   TeleportTargets.headed(groups) -> boolean   whether the panel draws each group's sub-heading: only when more than
--     one group has chips (one group alone stands under the TELEPORT heading as it is)
--   TeleportTargets.landable(keys, spots) -> ({ string }, { string })   the keys with a landing in `spots` (by key), in
--     keys' order, and the keys without one, for the caller to warn of
--   TeleportTargets.extend(published, extras, ids, separator) -> (Published, { Extra }, { string })   the published
--     chips with the server's extra targets after them (the Seoul plan's: SkyTeleports), under Kit's rules for
--     ExtraTeleports (a key one word, unique and free of the separator, a label free of it, a landing, a group of
--     ids); the new lists, the extras taken, in order, and the keys refused, for the caller to warn of
--   TeleportTargets.towerGroups(extras, ids, groupLabels, separator) -> TowerGroups
--     each named tower its own group: an extra with a tower moves from its group to the tower's (id the group's id,
--     GROUP_JOIN and the tower's id; label the tower's name), which stands right after its group in ids' order, the
--     towers in the extras' order. The group they left then has no chip and draws nothing, so the towers' names are the
--     headings in its place (the panel has one level of heading). An extra whose tower's id or name holds the separator
--     stays in its group, its key listed in `unheaded` for the caller to warn of. The extras are copied, never changed.
-- Types: Chip, Group, Published, Extra, ExtraTower, TowerGroups.
-- ModuleScript at ReplicatedStorage.DalbitSky.TeleportTargets. Mirror of studio/sky/client/TeleportTargets.luau in the
-- project folder.
local TeleportTargets = {}

export type Chip = { key: string, label: string }
export type Group = { id: string, label: string, chips: { Chip } }
-- the chips as published, one entry per chip: its key, its label and its group's id
export type Published = { keys: { string }, labels: { string }, groupOf: { string } }
-- an extra target: its key, its chip's text, its group's id and its landing (plan x, y and the finished floor's z)
-- the named tower an extra target stands under: its id and its name (the heading over its chips)
export type ExtraTower = { id: string, label: string }
export type Extra = {
	key: string,
	label: string,
	group: string,
	x: number,
	y: number,
	z: number,
	tower: ExtraTower?,
}
-- towerGroups' answer: the extras (each named tower's in its own group), the groups' ids and labels with the towers'
-- after their group, and the keys left in their group because their tower's id or name holds the separator
export type TowerGroups = { extras: { Extra }, ids: { string }, labels: { string }, unheaded: { string } }

local STRING, NUMBER = "string", "number"
local SPACE = "%s" -- a key is one word
local GROUP_JOIN = "." -- between a group's id and a tower's, the id of the tower's own group

-- Keep the parallel chip lists in step. A planned house floor is a
-- destination only when the server has its lobby. Other groups are independent.
function TeleportTargets.available(published: Published, house: string, floors: { string }): Published
	local out: Published = { keys = {}, labels = {}, groupOf = {} }
	for i, key in published.keys do
		if published.groupOf[i] ~= house or table.find(floors, key) ~= nil then
			table.insert(out.keys, key)
			table.insert(out.labels, published.labels[i])
			table.insert(out.groupOf, published.groupOf[i])
		end
	end
	return out
end

function TeleportTargets.groups(
	keys: { string },
	labels: { string },
	groupOf: { string },
	ids: { string },
	groupLabels: { string }
): ({ Group }, { string })
	local byId: { [string]: { Chip } } = {}
	for i, id in ids do
		if groupLabels[i] ~= nil then
			byId[id] = {}
		end
	end
	local skipped: { string } = {}
	for i, key in keys do
		local label, id = labels[i], groupOf[i]
		local chips = if id ~= nil then byId[id] else nil
		if label == nil or chips == nil then
			table.insert(skipped, key)
		else
			table.insert(chips, { key = key, label = label })
		end
	end
	local out: { Group } = {}
	for i, id in ids do
		local chips = byId[id]
		if chips ~= nil and #chips > 0 then
			table.insert(out, { id = id, label = groupLabels[i], chips = chips })
		end
	end
	return out, skipped
end

function TeleportTargets.headed(groups: { Group }): boolean
	return #groups > 1
end

function TeleportTargets.landable<P>(keys: { string }, spots: { [string]: P }): ({ string }, { string })
	local ok: { string }, missing: { string } = {}, {}
	for _, key in keys do
		table.insert(if spots[key] ~= nil then ok else missing, key)
	end
	return ok, missing
end

-- whether extra may join: its key one word, free of separator and not in taken, its label free of separator, its
-- landing numbers and its group one of ids
local function takes(extra: Extra, taken: { [string]: boolean }, ids: { string }, separator: string): boolean
	local key, label = extra.key, extra.label
	local placed = type(extra.x) == NUMBER and type(extra.y) == NUMBER and type(extra.z) == NUMBER
	local named = type(key) == STRING
		and key ~= ""
		and string.find(key, separator, 1, true) == nil
		and string.find(key, SPACE) == nil
		and type(label) == STRING
		and string.find(label, separator, 1, true) == nil
	return placed and named and taken[key] == nil and table.find(ids, extra.group) ~= nil
end

function TeleportTargets.extend(
	published: Published,
	extras: { Extra },
	ids: { string },
	separator: string
): (Published, { Extra }, { string })
	local out: Published = {
		keys = table.clone(published.keys),
		labels = table.clone(published.labels),
		groupOf = table.clone(published.groupOf),
	}
	local taken: { [string]: boolean } = {}
	for _, key in out.keys do
		taken[key] = true
	end
	local accepted: { Extra }, refused: { string } = {}, {}
	for _, extra in extras do
		if takes(extra, taken, ids, separator) then
			taken[extra.key] = true
			table.insert(out.keys, extra.key)
			table.insert(out.labels, extra.label)
			table.insert(out.groupOf, extra.group)
			table.insert(accepted, extra)
		else
			table.insert(refused, tostring(extra.key))
		end
	end
	return out, accepted, refused
end

-- whether a tower's id and name are free of separator
local function headable(tower: ExtraTower, separator: string): boolean
	return string.find(tower.id, separator, 1, true) == nil and string.find(tower.label, separator, 1, true) == nil
end

function TeleportTargets.towerGroups(
	extras: { Extra },
	ids: { string },
	groupLabels: { string },
	separator: string
): TowerGroups
	local subs: { [string]: { string } } = {} -- a group's id -> its towers' group ids, in order
	local subLabels: { [string]: string } = {}
	local out: { Extra }, unheaded: { string } = {}, {}
	for _, extra in extras do
		local copy = table.clone(extra)
		local tower = extra.tower
		if tower ~= nil and headable(tower, separator) then
			local id = extra.group .. GROUP_JOIN .. tower.id
			if subLabels[id] == nil then
				subLabels[id] = tower.label
				local list = subs[extra.group]
				if list == nil then
					list = {}
					subs[extra.group] = list
				end
				table.insert(list, id)
			end
			copy.group = id
		elseif tower ~= nil then
			table.insert(unheaded, tostring(extra.key))
		end
		table.insert(out, copy)
	end
	local newIds: { string }, newLabels: { string } = {}, {}
	for i, id in ids do
		local label = groupLabels[i]
		if label ~= nil then -- a group without a label is left out with its chips (groups)
			table.insert(newIds, id)
			table.insert(newLabels, label)
		end
		local list = subs[id]
		if list ~= nil then
			for _, sub in list do
				table.insert(newIds, sub)
				table.insert(newLabels, subLabels[sub])
			end
		end
	end
	return { extras = out, ids = newIds, labels = newLabels, unheaded = unheaded }
end

return table.freeze(TeleportTargets)
