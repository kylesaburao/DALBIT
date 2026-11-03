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
-- Types: Chip, Group.
-- ModuleScript at ReplicatedStorage.DalbitSky.TeleportTargets. Mirror of studio/sky/client/TeleportTargets.luau in the
-- project folder.
local TeleportTargets = {}

export type Chip = { key: string, label: string }
export type Group = { id: string, label: string, chips: { Chip } }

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

return table.freeze(TeleportTargets)
