--!strict
-- Offline tests for the table meshes' pure rules (ReplicatedStorage/DalbitFood/FoodMeshRules.luau; brief 72 items 14
-- and 15): the stage an entry's attributes select for each driver, the item an entry is, each upload once, and a mesh's
-- placement. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/foodmeshrules.luau
-- The values are the tests' own (not Kit's, not a generated table's). It prints one line per test and ends with the
-- totals; it exits with an error when a test fails.
local Rules = require("../FoodMeshRules")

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
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local LEVELS = { "full", "half", "little", "empty" }
local STEW = { Spoonfuls = 8, LossEvery = 60, WaterAdds = 2 }
local NAMES: Rules.Names = {
	level = "Level",
	dishLeft = "DishLeft",
	fill = "Fill",
	pieces = "Pieces",
	bitesLeft = "EntryBitesLeft",
}
local NOW = 1000
local CTX: Rules.Context = { names = NAMES, levels = LEVELS, stew = STEW, now = NOW }
local IDENTITY = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local ORIGIN: Rules.Vec = { x = 0, y = 0, z = 0 }

local function mesh(name: string, role: string?): Rules.Mesh
	return {
		name = name,
		mesh = nil,
		maps = {},
		want = {},
		size = { x = 1, y = 2, z = 3 },
		cf = { pos = ORIGIN, rot = IDENTITY },
		role = role or Rules.ROLE.Solid,
	}
end

-- an item with one stage per (name, value), each showing the meshes named
-- a stage of a test item: its name, its value and the uploads it shows
type Spec = { name: string, value: number, shows: { string } }
local function st(name: string, value: number, ...: string): Spec
	return { name = name, value = value, shows = { ... } }
end

-- an item with the stages given, each showing its uploads
local function item(stages: { Spec }, select: { Rules.Selector }?): Rules.Item
	local order: { string }, byName: { [string]: Rules.Stage } = {}, {}
	for _, s in stages do
		local meshes: { Rules.Mesh } = {}
		for _, name in s.shows do
			table.insert(meshes, mesh(name))
		end
		table.insert(order, s.name)
		byName[s.name] = { value = s.value, meshes = meshes }
	end
	return { select = select or {}, order = order, stages = byName, models = {}, keep = {} }
end

local function counted(prefix: string, whole: number): Rules.Item
	local stages: { Spec } = {}
	for left = whole, 0, -1 do
		table.insert(stages, st(prefix .. left, left))
	end
	return item(stages)
end

local function stage(it: Rules.Item, attrs: { [string]: any }): string?
	return (Rules.stageFor(it, attrs, CTX))
end

-- ---------------------------------------------------------------- stages
test("a single-stage item always shows it (a raw cut, a full tray)", function()
	eq(stage(item({ st("raw", 1) }), { Level = "half", Fill = 0 }), "raw")
	eq(stage(item({}), {}), nil, "no stages")
end)

test("portions: every portion taken shows (6 over the levels), whole without a Level", function()
	local dish = counted(Rules.PREFIX.Portions, 6)
	eq(stage(dish, {}), "p6", "no Level")
	eq(stage(dish, { Level = "full", DishLeft = 1 }), "p6")
	eq(stage(dish, { Level = "full", DishLeft = 5 / 6 }), "p5")
	eq(stage(dish, { Level = "half", DishLeft = 4 / 6 }), "p4")
	eq(stage(dish, { Level = "half", DishLeft = 3 / 6 }), "p3")
	eq(stage(dish, { Level = "little", DishLeft = 1 / 6 }), "p1")
	eq(stage(dish, { Level = "empty", DishLeft = 0 }), "p0")
end)

test("portions: a refill (Level reset, DishLeft not) counts from the Level, not the stale share", function()
	local dish = counted(Rules.PREFIX.Portions, 6)
	eq(stage(dish, { Level = "full", DishLeft = 0 }), "p6")
end)

test("spoonfuls: a pot without its Stew attributes is full; a simmering pot falls by the clock", function()
	local pot = counted(Rules.PREFIX.Spoonfuls, 8)
	eq(stage(pot, {}), "s8", "no Stew attributes")
	local attrs = { StewLevel = 8, StewAt = NOW - 10, StewOn = true, StewScorched = false }
	local name, changeAt = Rules.stageFor(pot, attrs, CTX)
	eq(name, "s8", "part-way into boiling off its eighth still serves eight")
	eq(changeAt, NOW - 10 + 60, "the eighth boils off one LossEvery after its at")
	local later = { names = NAMES, levels = LEVELS, stew = STEW, now = changeAt :: number }
	eq((Rules.stageFor(pot, attrs, later)), "s7", "at changeAt the next stage shows")
end)

test("spoonfuls: a pot off its burner holds (no changeAt); a scorched one shows its last stage", function()
	local pot = counted(Rules.PREFIX.Spoonfuls, 8)
	local name, changeAt = Rules.stageFor(pot, { StewLevel = 3, StewAt = 0, StewOn = false }, CTX)
	eq(name, "s3")
	eq(changeAt, nil, "off the burner")
	name, changeAt = Rules.stageFor(pot, { StewLevel = 0, StewAt = 0, StewOn = true, StewScorched = true }, CTX)
	eq(name, "s0")
	eq(changeAt, nil, "scorched")
end)

test("fill: the finished stage only at Fill 0; a part fill shows the stage at or above it", function()
	local glass = item({ st("fill3", 1), st("fill2", 2 / 3), st("fill1", 1 / 3), st("fill0", 0) })
	eq(stage(glass, {}), "fill3", "no Fill is full")
	eq(stage(glass, { Fill = 1 }), "fill3")
	eq(stage(glass, { Fill = 2 / 3 }), "fill2", "a sip boundary")
	eq(stage(glass, { Fill = 0.5 }), "fill2", "a pour between boundaries")
	eq(stage(glass, { Fill = 0.01 }), "fill1", "nearly empty is not finished")
	eq(stage(glass, { Fill = 0 }), "fill0")
	eq(stage(glass, { Fill = 1.5 }), "fill3", "over full clamps")
end)

test("fill: a third at the generated table's precision still shows its own stage", function()
	local glass = item({ st("fill3", 1), st("fill2", 0.666667), st("fill1", 0.333333), st("fill0", 0) })
	eq(stage(glass, { Fill = 1 / 3 }), "fill1", "a third is not rounded up a stage")
	eq(stage(glass, { Fill = 2 / 3 }), "fill2", "two thirds is not rounded up a stage")
	eq(
		stage(glass, { Fill = 0.333333 + 1e-6 }),
		"fill2",
		"above a third by more than the rounding picks the next stage"
	)
end)

test("shots: a bottle's Fill selects as a glass's does", function()
	local bottle = item({ st("shots7", 1), st("shots6", 6 / 7), st("shots0", 0) })
	eq(stage(bottle, { Fill = 0.9 }), "shots7")
	eq(stage(bottle, { Fill = 6 / 7 }), "shots6")
	eq(stage(bottle, { Fill = 0.2 }), "shots6", "a missing stage shows the next fuller one")
end)

test("bites: the bites left name selects; whole without it; a missing b0 shows b1", function()
	local wrap = counted(Rules.PREFIX.Bites, 3)
	eq(stage(wrap, {}), "b3")
	eq(stage(wrap, { EntryBitesLeft = 2 }), "b2")
	local noFinish = item({ st("b2", 2), st("b1", 1) })
	eq(stage(noFinish, { EntryBitesLeft = 0 }), "b1")
end)

test("pieces: Pieces left selects; whole without it", function()
	local plate = counted(Rules.PREFIX.Pieces, 4)
	eq(stage(plate, {}), "n4")
	eq(stage(plate, { Pieces = 1 }), "n1")
	eq(stage(plate, { Pieces = "x" }), "n4", "a non-number is whole")
end)

-- ---------------------------------------------------------------- items
-- a selector of recipe: the names that must be unset, then up to two attributes that must be equal
local function sel(
	recipe: string,
	absent: { string }?,
	n1: string?,
	v1: Rules.Value?,
	n2: string?,
	v2: Rules.Value?
): Rules.Selector
	local attrs: { [string]: Rules.Value } = {}
	if n1 ~= nil and v1 ~= nil then
		attrs[n1] = v1
	end
	if n2 ~= nil and v2 ~= nil then
		attrs[n2] = v2
	end
	return { recipe = recipe, attrs = attrs, absent = absent or {} }
end

local ITEMS: { [string]: Rules.Item } = {
	plate = item({ st("full", 1) }, { sel("Plate", { "FoodItem" }) }),
	plated_bibimbap = item({ st("full", 1) }, { sel("Plate", nil, "FoodItem", "Bibimbap") }),
	banchan_kimchi = item({ st("full", 1) }, { sel("Banchan", nil, "Food", 1), sel("Banchan", { "Food" }) }),
	banchan_sprouts = item({ st("full", 1) }, { sel("Banchan", nil, "Food", 2) }),
	beer_glass = item(
		{ st("full", 1) },
		{ sel("BeerGlass", { "FoodItem" }), sel("BeerGlass", nil, "FoodItem", "Beer") }
	),
	beer_glass_somaek = item({ st("full", 1) }, { sel("BeerGlass", nil, "FoodItem", "Somaek") }),
	meat_plate_thin_pork = item({ st("full", 1) }, {
		sel("MeatPlate", nil, "Class", "Thin", "MeatClass", "Pork"),
		sel("MeatPlate", { "MeatClass" }, "Class", "Thin"),
	}),
	meat_plate_thin_beef = item({ st("full", 1) }, { sel("MeatPlate", nil, "Class", "Thin", "MeatClass", "Beef") }),
	morsel_kimchi = item(
		{ st("b2", 2) },
		{ sel("Morsel", nil, "Food", 1), sel("Morsel", nil, "FoodItem", "KimchiStew") }
	),
	twin_a = item({ st("full", 1) }, { sel("Twin", nil, "Seed", 1) }),
	twin_b = item({ st("full", 1) }, { sel("Twin", nil, "Food", 1) }),
}
local INDEX = Rules.index(ITEMS)

test("itemFor: an absent attribute selects its default item, a set one its own", function()
	eq(Rules.itemFor(INDEX, "Plate", {}), "plate")
	eq(Rules.itemFor(INDEX, "Plate", { FoodItem = "Bibimbap" }), "plated_bibimbap")
	eq(Rules.itemFor(INDEX, "Plate", { FoodItem = "Other" }), nil, "a plated food with no meshes stays parts")
	eq(Rules.itemFor(INDEX, "Banchan", {}), "banchan_kimchi", "Food unset is the first")
	eq(Rules.itemFor(INDEX, "Banchan", { Food = 2 }), "banchan_sprouts")
	eq(Rules.itemFor(INDEX, "BeerGlass", {}), "beer_glass")
	eq(Rules.itemFor(INDEX, "BeerGlass", { FoodItem = "Somaek" }), "beer_glass_somaek")
end)

test("itemFor: the most specific selector wins (a meat class over the cut's default)", function()
	eq(Rules.itemFor(INDEX, "MeatPlate", { Class = "Thin" }), "meat_plate_thin_pork", "the cut's default class")
	eq(Rules.itemFor(INDEX, "MeatPlate", { Class = "Thin", MeatClass = "Beef" }), "meat_plate_thin_beef")
	eq(Rules.itemFor(INDEX, "MeatPlate", { Class = "Thick" }), nil)
end)

test("itemFor: several selectors reach one item; an unknown recipe is silent; a tie gives its reason", function()
	eq(Rules.itemFor(INDEX, "Morsel", { FoodItem = "KimchiStew", Seed = 4 }), "morsel_kimchi")
	eq(Rules.itemFor(INDEX, "Morsel", { Food = 1 }), "morsel_kimchi")
	local id, why = Rules.itemFor(INDEX, "Nothing", {})
	eq(id, nil)
	eq(why, nil, "no reason: a parts-only recipe")
	id, why = Rules.itemFor(INDEX, "Twin", { Seed = 1, Food = 1 })
	eq(id, nil, "two items alike")
	eq(type(why), "string", "the tie's reason")
end)

test("itemFor: a prop's id is a selector of the live item it looks like, and shows that item's full stage", function()
	local dish = counted(Rules.PREFIX.Portions, 6)
	dish.select = { sel("Banchan", nil, "Food", 1), sel("prop_banchan_kimchi") }
	local index = Rules.index({ banchan_kimchi = dish })
	eq(Rules.itemFor(index, "prop_banchan_kimchi", {}), "banchan_kimchi")
	eq(Rules.itemFor(index, "Banchan", { Food = 1 }), "banchan_kimchi")
	eq(stage(dish, {}), "p6", "a prop has no entry attributes: the first stage")
end)

-- ---------------------------------------------------------------- lengths
-- the shares are binary fractions, so a midpoint between two is exact and a tie is a real tie
local FAMILY = item({ st("raw", 1) })
FAMILY.lengths =
	{ { id = "cut_short", share = 0.125 }, { id = "cut_mid", share = 0.25 }, { id = "cut_long", share = 0.5 } }

test("nearestLength: the id whose share is nearest, at and between the shares", function()
	eq(Rules.nearestLength(FAMILY, 0.125), "cut_short")
	eq(Rules.nearestLength(FAMILY, 0.25), "cut_mid")
	eq(Rules.nearestLength(FAMILY, 0.5), "cut_long")
	eq(Rules.nearestLength(FAMILY, 0.2), "cut_mid", "nearer the mid")
	eq(Rules.nearestLength(FAMILY, 0.15), "cut_short", "nearer the short")
	eq(Rules.nearestLength(FAMILY, 0.4), "cut_long", "nearer the long")
end)

test(
	"nearestLength: beyond the family's ends the end one; a tie goes to the longer, whatever the list's order",
	function()
		eq(Rules.nearestLength(FAMILY, 0), "cut_short")
		eq(Rules.nearestLength(FAMILY, 1), "cut_long")
		eq(Rules.nearestLength(FAMILY, 0.1875), "cut_mid", "halfway between short and mid")
		eq(Rules.nearestLength(FAMILY, 0.375), "cut_long", "halfway between mid and long")
		local reversed = item({ st("raw", 1) })
		reversed.lengths =
			{ { id = "cut_long", share = 0.5 }, { id = "cut_mid", share = 0.25 }, { id = "cut_short", share = 0.125 } }
		eq(Rules.nearestLength(reversed, 0.375), "cut_long")
	end
)

test("nearestLength: an item without lengths (or with an empty list) has none", function()
	eq(Rules.nearestLength(item({ st("raw", 1) }), 0.3), nil)
	local empty = item({ st("raw", 1) })
	empty.lengths = {}
	eq(Rules.nearestLength(empty, 0.3), nil)
end)

test("driver: the first stage's prefix drives the item; a stage named otherwise drives none", function()
	eq(Rules.driver(item({ st("b2", 2), st("b1", 1), st("b0", 0) })), Rules.PREFIX.Bites, "a food eaten in bites")
	eq(Rules.driver(item({ st("fill1", 1), st("fill0", 0) })), Rules.PREFIX.Fill, "a glass")
	eq(Rules.driver(item({ st("raw", 1) })), nil, "a raw cut")
end)

test("pastLengths: only a share longer than the family's longest; never without a family", function()
	eq(Rules.pastLengths(FAMILY, 0.5), false, "the longest's own share")
	eq(Rules.pastLengths(FAMILY, 0.125), false)
	eq(Rules.pastLengths(FAMILY, 0.75), true, "longer than the longest")
	eq(Rules.pastLengths(FAMILY, 1), true, "a whole strip")
	eq(Rules.pastLengths(item({ st("raw", 1) }), 1), false, "no lengths")
	local empty = item({ st("raw", 1) })
	empty.lengths = {}
	eq(Rules.pastLengths(empty, 1), false, "an empty list")
end)

-- ---------------------------------------------------------------- uploads and placement
test("uploads: each upload once across stages (a pot's 9 stages share their pot)", function()
	local pot = item({ st("s2", 2, "Pot", "Stew2"), st("s1", 1, "Pot", "Stew1"), st("s0", 0, "Pot", "Ring") })
	local names = {}
	for _, m in Rules.uploads(pot) do
		table.insert(names, m.name)
	end
	eq(table.concat(names, ","), "Pot,Stew2,Stew1,Ring")
end)

test("parts: a placement shared by stages is one part with each stage; a moved upload is another part", function()
	local pot = item({ st("s2", 2, "Pot", "Stew2"), st("s1", 1, "Pot", "Stew1"), st("s0", 0, "Pot", "Ring") })
	local moved = mesh("Stew1")
	moved.cf = { pos = { x = 0, y = 1, z = 0 }, rot = IDENTITY }
	table.insert(pot.stages.s0.meshes, moved)
	local got = {}
	for _, p in Rules.parts(pot) do
		table.insert(got, p.mesh.name .. "=" .. Rules.joinStages(p.stages))
	end
	eq(table.concat(got, ","), "Pot=s2 s1 s0,Stew2=s2,Stew1=s1,Ring=s0,Stew1=s0")
end)

test("showsAt: a part shows only at the stages it names, not at a name it merely contains", function()
	local joined = Rules.joinStages({ "fill3", "fill2" })
	eq(Rules.showsAt(joined, "fill2"), true)
	eq(Rules.showsAt(joined, "fill1"), false)
	eq(Rules.showsAt(Rules.joinStages({ "p10" }), "p1"), false)
end)

test("placement: a liquid keeps its runtime name, RelCF and FullH; a rider rides; a solid does not", function()
	local liquid = mesh("GlassFill", Rules.ROLE.Liquid)
	liquid.part = "Liquid"
	liquid.cf = { pos = { x = 0, y = 0.2, z = 0 }, rot = { 0, -1, 0, 1, 0, 0, 0, 0, 1 } }
	local p = Rules.placement(liquid)
	eq(p.name, "Liquid")
	eq(p.rides, true)
	eq(p.fullH, 1, "FullH is the box's X")
	eq(#p.frame, 12)
	eq(p.frame[2], 0.2, "position")
	eq(p.frame[5], -1, "rotation by row")
	local foam = mesh("GlassFoam", Rules.ROLE.Rider)
	foam.part = "Foam"
	local f = Rules.placement(foam)
	eq(f.rides, true)
	eq(f.fullH, nil)
	local solid = mesh("Glass")
	solid.model = "Piece1"
	local s = Rules.placement(solid)
	eq(s.name, "Glass", "the upload name")
	eq(s.rides, false)
	eq(s.model, "Piece1")
end)

test("unturn: takes the import turn off a placement's rotation, in the mesh's own frame, and keeps its position", function()
	-- a half turn about y (the import turn) and a quarter turn about z (a liquid's frame), each 9 numbers by row
	local turn = { -1, 0, 0, 0, 1, 0, 0, 0, -1 }
	local liquid = { 0, -1, 0, 1, 0, 0, 0, 0, 1 }
	-- the liquid's rotation times the turn (as written): its x and z columns negated
	local written = { 1, 2, 3, 0, -1, 0, -1, 0, 0, 0, 0, -1 }
	local back = Rules.unturn(written, turn)
	for i = 1, 3 do
		eq(back[i], written[i], "position " .. i)
	end
	for i, v in liquid do
		eq(back[3 + i], v, "rotation " .. i)
	end
	-- the turn taken off on the item's side (turn times the rotation) would give another rotation: this one catches it
	local wrongSide = { 1, 2, 3, 0, 1, 0, 1, 0, 0, 0, 0, -1 }
	eq(Rules.unturn(wrongSide, turn)[5] == liquid[2], false, "a turn on the item's side does not come off as the mesh's own")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("foodmeshrules: " .. #failed .. " failed")
end
