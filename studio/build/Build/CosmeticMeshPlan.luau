--!strict
-- CosmeticMeshPlan: the pure plan of the cosmetics' mesh templates (Build/CosmeticMeshes builds it): which items' folders
-- to build or rebuild, which to keep and which to remove, from the CatalogueMeshes items and the folders already there.
-- No Roblox API: the items and folders are passed in, so tests/cosmetic_meshes.luau drives it offline.
--   CosmeticMeshPlan.fingerprint(entry) -> number   the checksum (Snapshot.sum) of the entry's canonical text: tables by
--                                                   sorted key, numbers to every digit, so any change to any field of
--                                                   any mesh (an id, a map, a size, the order) changes it
--   CosmeticMeshPlan.plan(items, complete, existing) -> Plan
--       items: CatalogueMeshes.Items; complete(id): CatalogueMeshes.complete (the item's meshes when every id is set,
--       else nil); existing: one Folder per child of the template folder, its name and its fingerprint attribute (nil
--       when it has none). An item whose meshes are complete is built when it has no folder, rebuilt when its folder's
--       fingerprint differs from its entry's or two folders share its name, else kept. A folder named by no item, or
--       by an item whose meshes are not complete, is removed. An incomplete item is skipped. Every list is sorted by id.
-- Types: Folder, Build, Plan. Owner: the profile's meshes (mb3). ModuleScript at
-- ServerStorage.DalbitBuild.Build.CosmeticMeshPlan. Mirror of studio/build/Build/CosmeticMeshPlan.luau. Offline test:
-- studio/build/tests/cosmetic_meshes.luau.
local Snapshot = require("../Snapshot")

local CosmeticMeshPlan = {}

export type Folder = { id: string, fingerprint: number? }
export type Build<E> = { id: string, meshes: E, fingerprint: number }
export type Plan<E> = { builds: { Build<E> }, kept: { string }, removals: { string }, skipped: { string } }

-- the canonical text of an entry's value: tables by sorted key, numbers to every digit
local function canonical(value: unknown): string
	if type(value) ~= "table" then
		return if type(value) == "number" then string.format("%.17g", value) else tostring(value)
	end
	local keys: { string } = {}
	local byKey: { [string]: unknown } = {}
	for k, v in value :: { [unknown]: unknown } do
		local key = tostring(k)
		table.insert(keys, key)
		byKey[key] = v
	end
	table.sort(keys)
	local out: { string } = {}
	for _, key in keys do
		table.insert(out, key .. "=" .. canonical(byKey[key]))
	end
	return "{" .. table.concat(out, ",") .. "}"
end

function CosmeticMeshPlan.fingerprint(entry: unknown): number
	return Snapshot.sum(canonical(entry))
end

local function byId<E>(a: Build<E>, b: Build<E>): boolean
	return a.id < b.id
end

function CosmeticMeshPlan.plan<E>(items: { [string]: E }, complete: (id: string) -> E?, existing: { Folder }): Plan<E>
	-- each folder name's count and its fingerprint (the last folder's; only a name held once is compared)
	local count: { [string]: number } = {}
	local found: { [string]: number } = {}
	for _, f in existing do
		count[f.id] = (count[f.id] or 0) + 1
		if f.fingerprint ~= nil then
			found[f.id] = f.fingerprint
		end
	end
	local plan: Plan<E> = { builds = {}, kept = {}, removals = {}, skipped = {} }
	for id in items do
		local meshes = complete(id)
		if meshes == nil then
			table.insert(plan.skipped, id)
			continue
		end
		local sum = CosmeticMeshPlan.fingerprint(meshes)
		if count[id] == 1 and found[id] == sum then
			table.insert(plan.kept, id)
		else
			table.insert(plan.builds, { id = id, meshes = meshes, fingerprint = sum })
		end
	end
	for id in count do
		if items[id] == nil or complete(id) == nil then
			table.insert(plan.removals, id)
		end
	end
	table.sort(plan.builds, byId)
	table.sort(plan.kept)
	table.sort(plan.removals)
	table.sort(plan.skipped)
	return plan
end

return table.freeze(CosmeticMeshPlan)
