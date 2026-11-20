--!strict
-- Offline tests for the table meshes' template keys (ReplicatedStorage/DalbitFood/FoodMeshKeys.luau; brief 72,
-- docs/detail-notes/72/runtime-switch.md section 1) on small fixtures, not on the generated table. Each test names the
-- failure it catches: an upload shared by items built twice; one name with two map sets (a raw cut and its plate)
-- merged into one template, so one item shows the other's atlas; a variant keyed by an owner that is not the first by
-- id (the key would move between runs); placement (size, frame, role) splitting a spec, so a re-export of a placement
-- rebuilds a template; `alpha` ignored; an incomplete item adding a template or dropping one a complete item still
-- uses; a finish's meshes not keyed, or keyed apart from an item's identical upload. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/foodmeshkeys.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local FoodMeshKeys = require("../FoodMeshKeys")
local FoodMeshRules = require("../FoodMeshRules")

type Item = FoodMeshRules.Item
type Mesh = FoodMeshRules.Mesh
type Source = FoodMeshKeys.Source

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local outcome = { pcall(fn) }
	local ok, err = outcome[1], outcome[2]
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(got: unknown, want: unknown, what: string)
	if got ~= want then
		error(string.format("%s: got %s, want %s", what, tostring(got), tostring(want)), 2)
	end
end

local IDENTITY = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }

-- one upload's mesh entry at height y
local function mesh(name: string, id: string?, colour: string?, y: number?, alpha: boolean?): Mesh
	return {
		name = name,
		mesh = id,
		maps = if colour ~= nil then { color = colour } else {},
		want = if colour ~= nil then { "color" } else {},
		size = { x = 1, y = 1, z = 1 },
		cf = { pos = { x = 0, y = y or 0, z = 0 }, rot = IDENTITY },
		role = FoodMeshRules.ROLE.Solid,
		alpha = alpha,
	}
end

-- an item of one stage showing `meshes`
local function item(meshes: { Mesh }): Item
	return {
		select = {},
		order = { "full" },
		stages = { full = { value = 1, meshes = meshes } },
		models = {},
		keep = {},
	}
end

-- a chopsticks finish of `meshes`, each a FinishMesh (no alpha, no role)
local function finish(meshes: { Mesh }): FoodMeshRules.Finish
	local out: { FoodMeshRules.FinishMesh } = {}
	for _, m in meshes do
		table.insert(out, { name = m.name, mesh = m.mesh, maps = m.maps, want = m.want, size = m.size, cf = m.cf })
	end
	return { part = "Chopsticks", studs = 1, axis = "X", meshes = out }
end

-- a source of items and finishes, complete when every mesh id is set
local function source(items: { [string]: Item }, finishes: { [string]: FoodMeshRules.Finish }?): Source
	local fin = finishes or {}
	return {
		Items = items,
		complete = function(id: string): Item?
			local it = items[id]
			if it == nil then
				return nil
			end
			for _, stage in it.stages do
				for _, m in stage.meshes do
					if m.mesh == nil then
						return nil
					end
				end
			end
			return it
		end,
		Finishes = fin,
		finishComplete = function(key: string): FoodMeshRules.Finish?
			local f = fin[key]
			if f == nil then
				return nil
			end
			for _, m in f.meshes do
				if m.mesh == nil then
					return nil
				end
			end
			return f
		end,
	}
end

local function keyCount(t: FoodMeshKeys.Templates): number
	local n = 0
	for _ in t.specs do
		n += 1
	end
	return n
end

local PLATE = "rbxassetid://1"
local PLATE_MAP = "rbxassetid://2"

test("dedupe: an upload two items share is one template keyed by its name", function()
	local t = FoodMeshKeys.templates(source({
		plate = item({ mesh("HousePlate", PLATE, PLATE_MAP) }),
		prop_plate = item({ mesh("HousePlate", PLATE, PLATE_MAP, 0.5) }),
	}))
	eq(keyCount(t), 1, "templates")
	eq(t.keys.plate.HousePlate, "HousePlate", "plate's key")
	eq(t.keys.prop_plate.HousePlate, "HousePlate", "prop_plate's key")
	eq(t.lookup("HousePlate"), t.specs.HousePlate, "lookup")
	eq(t.specs.HousePlate.mesh, PLATE, "the spec's mesh id")
end)

test("variants: one name with two map sets keys each by the name and its first owner by id", function()
	local t = FoodMeshKeys.templates(source({
		meat_raw = item({ mesh("Lean", "rbxassetid://10", "rbxassetid://11") }),
		meat_plate = item({ mesh("Lean", "rbxassetid://10", "rbxassetid://12") }),
		meat_plate_b = item({ mesh("Lean", "rbxassetid://10", "rbxassetid://12") }),
	}))
	local sep = FoodMeshKeys.SEP
	eq(keyCount(t), 2, "templates")
	eq(t.keys.meat_raw.Lean, "Lean" .. sep .. "meat_raw", "the raw cut's key")
	eq(t.keys.meat_plate.Lean, "Lean" .. sep .. "meat_plate", "the plate's key")
	eq(t.keys.meat_plate_b.Lean, "Lean" .. sep .. "meat_plate", "the second plate shares the first's")
	eq(t.specs["Lean" .. sep .. "meat_raw"].maps.color, "rbxassetid://11", "the raw cut's atlas")
end)

test("spec: placement is no part of it, alpha is", function()
	local a = FoodMeshKeys.spec(mesh("Sear", "rbxassetid://5", "rbxassetid://6", 0), true)
	local b = FoodMeshKeys.spec(mesh("Sear", "rbxassetid://5", "rbxassetid://6", 3), true)
	local c = FoodMeshKeys.spec(mesh("Sear", "rbxassetid://5", "rbxassetid://6", 0), false)
	assert(a ~= nil and b ~= nil and c ~= nil, "every spec is made")
	eq(FoodMeshKeys.same(a, b), true, "a moved placement is the same spec")
	eq(FoodMeshKeys.same(a, c), false, "alpha splits a spec")
	eq(FoodMeshKeys.spec(mesh("Sear", nil), false), nil, "no spec without a mesh id")
end)

test("templates: an item's alpha is its mesh's, false when unset", function()
	local t = FoodMeshKeys.templates(source({
		cut = item({ mesh("Sear", "rbxassetid://5", "rbxassetid://6", 0, true) }),
		dish = item({ mesh("Sear", "rbxassetid://5", "rbxassetid://6", 0, nil) }),
	}))
	local sep = FoodMeshKeys.SEP
	eq(t.specs["Sear" .. sep .. "cut"].alpha, true, "the cut's sear")
	eq(t.specs["Sear" .. sep .. "dish"].alpha, false, "the dish's sear")
end)

test("spec: maps compare both ways", function()
	local a = FoodMeshKeys.spec(mesh("Bowl", "rbxassetid://5", "rbxassetid://6"), false)
	local b = FoodMeshKeys.spec(mesh("Bowl", "rbxassetid://5"), false)
	assert(a ~= nil and b ~= nil, "every spec is made")
	eq(FoodMeshKeys.same(a, b), false, "a map more")
	eq(FoodMeshKeys.same(b, a), false, "a map fewer")
end)

test("incomplete: adds no template, has no keys, and leaves a shared template to the complete item", function()
	local t = FoodMeshKeys.templates(source({
		plate = item({ mesh("HousePlate", PLATE, PLATE_MAP) }),
		scrap = item({ mesh("HousePlate", PLATE, PLATE_MAP), mesh("Scrap", nil) }),
	}))
	eq(keyCount(t), 1, "templates")
	eq(t.specs.HousePlate ~= nil, true, "the shared plate stays")
	eq(t.keys.scrap, nil, "the incomplete item's keys")
	eq(#t.incomplete, 1, "incomplete count")
	eq(t.incomplete[1], "scrap", "incomplete id")
end)

test("finishes: keyed apart from items, sharing an item's identical upload, incomplete ones listed", function()
	local t = FoodMeshKeys.templates(source({ plate = item({ mesh("HousePlate", PLATE, PLATE_MAP) }) }, {
		chopsticks_gilt = finish({ mesh("GiltStick", "rbxassetid://20", "rbxassetid://21") }),
		chopsticks_plate = finish({ mesh("HousePlate", PLATE, PLATE_MAP) }),
		jade_chopsticks = finish({ mesh("JadeStick", "rbxassetid://22"), mesh("JadeBand", nil) }),
	}))
	eq(keyCount(t), 2, "templates")
	eq(t.finishes.chopsticks_gilt.GiltStick, "GiltStick", "the finish's key")
	eq(t.finishes.chopsticks_plate.HousePlate, "HousePlate", "shared with the item")
	eq(t.keys.chopsticks_gilt, nil, "a finish is no item")
	eq(t.finishes.jade_chopsticks, nil, "the incomplete finish's keys")
	eq(#t.incompleteFinishes == 1 and t.incompleteFinishes[1], "jade_chopsticks", "incomplete finish listed")
	eq(#t.incomplete, 0, "no incomplete item")
end)

test("finishes: a variant owned by a finish comes after every item", function()
	local t =
		FoodMeshKeys.templates(source({ zz_item = item({ mesh("Band", "rbxassetid://30", "rbxassetid://31") }) }, {
			aa_finish = finish({ mesh("Band", "rbxassetid://30", "rbxassetid://32") }),
		}))
	local sep = FoodMeshKeys.SEP
	eq(t.keys.zz_item.Band, "Band" .. sep .. "zz_item", "the item's variant")
	eq(t.finishes.aa_finish.Band, "Band" .. sep .. "aa_finish", "the finish's variant")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, ", "))
end
