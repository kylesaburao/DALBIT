--!strict
-- Offline test of the table meshes' template plan as Build/FoodMeshTemplates composes it: FoodMeshKeys.templates over
-- the generated table, fed to CosmeticMeshPlan.plan (reused as it is) with the folders already there. Fixture checks
-- name the failure they catch: a template shared by a complete and an incomplete item removed; a placement re-export
-- rebuilding a template; a map change kept stale; a name splitting into variants leaving its old folder in place; a
-- template no complete owner uses left in place. Then, on the generated FoodMeshes table, it checks that every upload
-- of every complete item and finish has a template of its own spec, and prints the totals a first build in an empty
-- place makes (templates, MeshParts, SurfaceAppearances), which are not asserted. Run from the repo root:
--   luau studio/build/tests/food_mesh_templates.luau
-- Prints PASS or FAIL per check and the totals, then "ALL PASS"; errors on a failure.
local CosmeticMeshPlan = require("../Build/CosmeticMeshPlan")
local FoodMeshKeys = require("../../services/ReplicatedStorage/DalbitFood/FoodMeshKeys")
local FoodMeshRules = require("../../services/ReplicatedStorage/DalbitFood/FoodMeshRules")
local FoodMeshes = require("../../services/ReplicatedStorage/DalbitFood/FoodMeshes")

type Item = FoodMeshRules.Item
type Mesh = FoodMeshRules.Mesh
type Spec = FoodMeshKeys.Spec
type Source = FoodMeshKeys.Source

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local IDENTITY = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }

local function mesh(name: string, id: string?, colour: string?, y: number?): Mesh
	return {
		name = name,
		mesh = id,
		maps = if colour ~= nil then { color = colour } else {},
		want = if colour ~= nil then { "color" } else {},
		size = { x = 1, y = 1, z = 1 },
		cf = { pos = { x = 0, y = y or 0, z = 0 }, rot = IDENTITY },
		role = FoodMeshRules.ROLE.Solid,
	}
end

local function item(meshes: { Mesh }): Item
	return {
		select = {},
		order = { "full" },
		stages = { full = { value = 1, meshes = meshes } },
		models = {},
		keep = {},
	}
end

-- items only, complete when every mesh id is set
local function source(items: { [string]: Item }): Source
	return {
		Items = items,
		complete = function(id: string): Item?
			local it = items[id]
			if it == nil then
				return nil
			end
			for _, m in it.stages.full.meshes do
				if m.mesh == nil then
					return nil
				end
			end
			return it
		end,
		Finishes = {},
		finishComplete = function(_key: string): FoodMeshRules.Finish?
			return nil
		end,
	}
end

-- the plan Build/FoodMeshTemplates makes over `existing`
local function plan(src: Source, existing: { CosmeticMeshPlan.Folder }): CosmeticMeshPlan.Plan<Spec>
	local t = FoodMeshKeys.templates(src)
	return CosmeticMeshPlan.plan(t.specs, t.lookup, existing)
end

-- the folders a run of `src` leaves, each with its fingerprint
local function folders(src: Source): { CosmeticMeshPlan.Folder }
	local out: { CosmeticMeshPlan.Folder } = {}
	for key, spec in FoodMeshKeys.templates(src).specs do
		table.insert(out, { id = key, fingerprint = CosmeticMeshPlan.fingerprint(spec) })
	end
	return out
end

local function same(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for i, v in a do
		if b[i] ~= v then
			return false
		end
	end
	return true
end

local function ids(builds: { CosmeticMeshPlan.Build<Spec> }): { string }
	local out: { string } = {}
	for _, b in builds do
		table.insert(out, b.id)
	end
	return out
end

local PLATE = "rbxassetid://1"
local PLATE_MAP = "rbxassetid://2"
local BASE = source({
	plate = item({ mesh("HousePlate", PLATE, PLATE_MAP) }),
	prop_plate = item({ mesh("HousePlate", PLATE, PLATE_MAP, 0.5) }),
	glass = item({ mesh("Glass", "rbxassetid://3", "rbxassetid://4"), mesh("Liquid", "rbxassetid://5") }),
})

-- a first run builds each template once, and a rerun keeps them all
do
	local p = plan(BASE, {})
	check(same(ids(p.builds), { "Glass", "HousePlate", "Liquid" }), "first run: each template once, by key")
	local again = plan(BASE, folders(BASE))
	check(#again.builds == 0 and #again.removals == 0 and #again.kept == 3, "rerun: every template kept")
end

-- a template a complete and an incomplete item share stays; one only an incomplete item used is removed
do
	local src = source({
		plate = item({ mesh("HousePlate", PLATE, PLATE_MAP) }),
		prop_plate = item({ mesh("HousePlate", PLATE, PLATE_MAP), mesh("PropRim", nil) }),
		glass = item({ mesh("Glass", "rbxassetid://3", "rbxassetid://4"), mesh("Liquid", nil) }),
	})
	local p = plan(src, folders(BASE))
	check(same(p.kept, { "HousePlate" }), "incomplete: the shared plate kept")
	check(same(p.removals, { "Glass", "Liquid" }), "incomplete: the incomplete glass's templates removed")
end

-- a placement re-export keeps the template; a map change rebuilds it
do
	local moved = source({
		plate = item({ mesh("HousePlate", PLATE, PLATE_MAP, 2) }),
		prop_plate = item({ mesh("HousePlate", PLATE, PLATE_MAP, 0.5) }),
		glass = item({ mesh("Glass", "rbxassetid://3", "rbxassetid://4"), mesh("Liquid", "rbxassetid://5") }),
	})
	check(#plan(moved, folders(BASE)).builds == 0, "placement: a moved upload rebuilds nothing")
	local remapped = source({
		plate = item({ mesh("HousePlate", PLATE, "rbxassetid://9") }),
		prop_plate = item({ mesh("HousePlate", PLATE, "rbxassetid://9") }),
		glass = item({ mesh("Glass", "rbxassetid://3", "rbxassetid://4"), mesh("Liquid", "rbxassetid://5") }),
	})
	local p = plan(remapped, folders(BASE))
	check(same(ids(p.builds), { "HousePlate" }), "maps: a new map id rebuilds that template only")
end

-- a name that splits into variants removes its old folder and builds one per variant
do
	local split = source({
		plate = item({ mesh("HousePlate", PLATE, PLATE_MAP) }),
		prop_plate = item({ mesh("HousePlate", PLATE, "rbxassetid://9") }),
		glass = item({ mesh("Glass", "rbxassetid://3", "rbxassetid://4"), mesh("Liquid", "rbxassetid://5") }),
	})
	local p = plan(split, folders(BASE))
	local sep = FoodMeshKeys.SEP
	check(
		same(ids(p.builds), { "HousePlate" .. sep .. "plate", "HousePlate" .. sep .. "prop_plate" }),
		"split: one build per variant"
	)
	check(same(p.removals, { "HousePlate" }), "split: the old folder removed")
end

-- the generated table: every upload of every complete item and finish finds a template of its own spec
do
	local t = FoodMeshKeys.templates(FoodMeshes)
	local missing = 0
	local function find(keys: { [string]: string }?, m: FoodMeshKeys.Upload, alpha: boolean)
		local key = if keys ~= nil then keys[m.name] else nil
		local spec = if key ~= nil then t.specs[key] else nil
		local own = FoodMeshKeys.spec(m, alpha)
		if spec == nil or own == nil or not FoodMeshKeys.same(spec, own) then
			missing += 1
		end
	end
	for id in FoodMeshes.Items do
		local it = FoodMeshes.complete(id)
		if it ~= nil then
			for _, m in FoodMeshRules.uploads(it) do
				find(t.keys[id], m, m.alpha == true)
			end
		end
	end
	for key in FoodMeshes.Finishes do
		local f = FoodMeshes.finishComplete(key)
		if f ~= nil then
			for _, m in f.meshes do
				find(t.finishes[key], m, false)
			end
		end
	end
	check(missing == 0, "generated table: every complete upload has its own spec's template (" .. missing .. " not)")
	local templates, appearances, longest = 0, 0, 0
	for key, spec in t.specs do
		templates += 1
		longest = math.max(longest, #key)
		if next(spec.maps) ~= nil then
			appearances += 1
		end
	end
	print(
		string.format(
			"totals: %d templates, %d MeshParts, %d SurfaceAppearances (longest key %d); incomplete items: %s; incomplete finishes: %s",
			templates,
			templates,
			appearances,
			longest,
			if #t.incomplete > 0 then table.concat(t.incomplete, ",") else "none",
			if #t.incompleteFinishes > 0 then table.concat(t.incompleteFinishes, ",") else "none"
		)
	)
end

if failures > 0 then
	error(failures .. " check(s) failed")
end
print("ALL PASS")
