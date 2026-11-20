--!strict
-- FoodMeshKeys: the pure keying of the table meshes' Edit-time templates (docs/detail-notes/72/runtime-switch.md section
-- 1): which templates there are, and which template each upload of each item and each chopsticks finish clones. A
-- template is one upload spec, what a MeshPart and its SurfaceAppearance carry from Edit time: the upload name, its mesh
-- id, its map ids and `alpha`. Placement (size, cf, model, role) is set when a model is dressed, so it is no part of a
-- spec. An upload name shared by items is one geometry (contract section 2), but its maps follow each item's atlas, so
-- one name may have several specs. Build/FoodMeshTemplates builds one template per key and the runtime finds an upload's
-- template by the same call, so both agree. No Roblox API: the generated table is passed in, so tests/foodmeshkeys.luau
-- drives it offline.
--
--   FoodMeshKeys.SEP                    between an upload name and its owner's id in a variant's key
--   FoodMeshKeys.spec(upload, alpha) -> Spec?   the upload's spec with its `alpha` (an item's mesh's, false when
--                                       unset; false for a finish's mesh, which has none); nil while its mesh id is unset
--   FoodMeshKeys.same(a, b) -> boolean  whether two specs build the same template
--   FoodMeshKeys.templates(source) -> Templates
--       source: the generated table (FoodMeshes: Items and complete, Finishes and finishComplete). Over the complete
--       items (each upload once per item, FoodMeshRules.uploads) and then the complete finishes (their meshes), each in
--       sorted id order: an upload name with one spec is keyed by the name; a name with several specs keys each by the
--       name, SEP and its owner, the first item id (else finish key) in that order whose upload has that spec. An
--       incomplete item or finish adds no template and has no keys, so a template stays while any complete owner uses it.
--   Templates: specs (by key); keys (item id -> upload name -> key, for every complete item); finishes (finish key ->
--   upload name -> key, for every complete finish); lookup(key) -> Spec? (the specs, as CosmeticMeshPlan.plan's
--   `complete`); incomplete and incompleteFinishes (ids, sorted).
-- Types: Upload, Source, Spec, Templates. Owner: the meshes area (brief 72). ModuleScript at
-- ReplicatedStorage.DalbitFood.FoodMeshKeys. Mirror of studio/services/ReplicatedStorage/DalbitFood/FoodMeshKeys.luau.
local FoodMeshRules = require("./FoodMeshRules")

local FoodMeshKeys = {}

type Item = FoodMeshRules.Item

-- what an upload carries to its template besides `alpha` (FoodMeshRules.Mesh and FinishMesh have these and more)
export type Upload = { name: string, mesh: string?, maps: FoodMeshRules.Maps }
export type Source = {
	Items: { [string]: Item },
	complete: (id: string) -> Item?,
	Finishes: { [string]: FoodMeshRules.Finish },
	finishComplete: (key: string) -> FoodMeshRules.Finish?,
}
export type Spec = { name: string, mesh: string, maps: FoodMeshRules.Maps, alpha: boolean }
export type Templates = {
	specs: { [string]: Spec },
	keys: { [string]: { [string]: string } },
	finishes: { [string]: { [string]: string } },
	lookup: (key: string) -> Spec?,
	incomplete: { string },
	incompleteFinishes: { string },
}

-- upload names are CamelCase letters and digits and owner ids lowercase with underscores, so a key holding SEP is a
-- variant's
FoodMeshKeys.SEP = "@"

-- one spec of an upload name and its owner: the first item (else finish) whose upload has it
type Variant = { spec: Spec, owner: string }

function FoodMeshKeys.spec(mesh: Upload, alpha: boolean): Spec?
	local id = mesh.mesh
	if id == nil then
		return nil
	end
	return { name = mesh.name, mesh = id, maps = mesh.maps, alpha = alpha }
end

local function sameMaps(a: { [string]: string }, b: { [string]: string }): boolean
	for kind, id in a do
		if b[kind] ~= id then
			return false
		end
	end
	for kind in b do
		if a[kind] == nil then
			return false
		end
	end
	return true
end

function FoodMeshKeys.same(a: Spec, b: Spec): boolean
	return a.name == b.name
		and a.mesh == b.mesh
		and a.alpha == b.alpha
		and sameMaps(a.maps :: { [string]: string }, b.maps :: { [string]: string })
end

-- the variant of `spec` among `list`, added (owned by `id`) when it is new
local function variantOf(list: { Variant }, spec: Spec, id: string): Variant
	for _, v in list do
		if FoodMeshKeys.same(v.spec, spec) then
			return v
		end
	end
	local v = { spec = spec, owner = id }
	table.insert(list, v)
	return v
end

local function sortedIds<T>(entries: { [string]: T }): { string }
	local ids: { string } = {}
	for id in entries do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

-- the upload's spec appended to `out` (a complete owner's uploads all have their mesh ids)
local function appendSpec(out: { Spec }, m: Upload, alpha: boolean)
	local spec = FoodMeshKeys.spec(m, alpha)
	if spec ~= nil then
		table.insert(out, spec)
	end
end

-- each listed owner's upload specs (nil: incomplete, listed in `incomplete`) as variants, in id order: the variant
-- each of its uploads has, by upload name, per owner id
local function gather(
	variants: { [string]: { Variant } },
	ids: { string },
	specsOf: (id: string) -> { Spec }?,
	incomplete: { string }
): { [string]: { [string]: Variant } }
	local uses: { [string]: { [string]: Variant } } = {}
	for _, id in ids do
		local specs = specsOf(id)
		if specs == nil then
			table.insert(incomplete, id)
			continue
		end
		local used: { [string]: Variant } = {}
		for _, spec in specs do
			variants[spec.name] = variants[spec.name] or {}
			used[spec.name] = variantOf(variants[spec.name], spec, id)
		end
		uses[id] = used
	end
	return uses
end

-- each owner's upload names to their keys
local function keysOf(
	uses: { [string]: { [string]: Variant } },
	keyOf: { [Variant]: string }
): { [string]: { [string]: string } }
	local keys: { [string]: { [string]: string } } = {}
	for id, used in uses do
		local byName: { [string]: string } = {}
		for name, v in used do
			byName[name] = keyOf[v]
		end
		keys[id] = byName
	end
	return keys
end

function FoodMeshKeys.templates(source: Source): Templates
	local variants: { [string]: { Variant } } = {}
	local incomplete: { string } = {}
	local incompleteFinishes: { string } = {}
	local itemUses = gather(variants, sortedIds(source.Items), function(id: string): { Spec }?
		local item = source.complete(id)
		if item == nil then
			return nil
		end
		local out: { Spec } = {}
		for _, m in FoodMeshRules.uploads(item) do
			appendSpec(out, m, m.alpha == true)
		end
		return out
	end, incomplete)
	local finishUses = gather(variants, sortedIds(source.Finishes), function(key: string): { Spec }?
		local finish = source.finishComplete(key)
		if finish == nil then
			return nil
		end
		local out: { Spec } = {}
		for _, m in finish.meshes do
			appendSpec(out, m, false)
		end
		return out
	end, incompleteFinishes)
	local keyOf: { [Variant]: string } = {}
	local specs: { [string]: Spec } = {}
	for name, list in variants do
		for _, v in list do
			local key = if #list == 1 then name else name .. FoodMeshKeys.SEP .. v.owner
			keyOf[v] = key
			specs[key] = v.spec
		end
	end
	local function lookup(key: string): Spec?
		return specs[key]
	end
	return {
		specs = specs,
		keys = keysOf(itemUses, keyOf),
		finishes = keysOf(finishUses, keyOf),
		lookup = lookup,
		incomplete = incomplete,
		incompleteFinishes = incompleteFinishes,
	}
end

return table.freeze(FoodMeshKeys)
