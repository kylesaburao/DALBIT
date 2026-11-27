--!strict
-- FoodMeshRules: the pure part of showing a table item as its Blender meshes (brief 72 items 14 and 15;
-- docs/detail-notes/72/mesh-contract.md, docs/detail-notes/72/runtime-switch.md): which item an entry is, which
-- consumption stage its attributes select, each upload once for the build, and where each mesh of a stage stands. It
-- owns the types of the generated mesh table (FoodMeshes, written by `tablemeshes gen`), so that table's values check
-- against them. No Roblox API: values are passed in, so tests/foodmeshrules.luau drives it offline.
--
--   FoodMeshRules.PREFIX                  the stage name prefixes by what drives them (a prefix and the amount left:
--                                         p6..p0, s8..s0, fill3..fill0, shots7..shots0, b2..b0, n4..n0); a stage named
--                                         otherwise (raw, full) is an item's only stage
--   FoodMeshRules.ROLE / TINTED / RIDES   the mesh roles; the ones FoodTone tints (a FoodTone role name each); the ones
--                                         FoodDrinks.setFill moves (a RelCF each)
--   FoodMeshRules.stageFor(item, attrs, ctx) -> (stage?, changeAt?)
--       the stage the attributes select: the stage of the item's driver with the smallest value at or above the
--       amount left (within the generated table's number precision, so a third's 0.333333 holds a Fill of 1/3), else its largest. The amount: a dish's portions left (FoodActRules.portionsLeft by Level and
--       DishLeft; whole without a Level), a stew pot's spoonfuls now (Stew.spoons; full without its Stew attributes),
--       a glass's or bottle's Fill (1 without one), the bites left (ctx.names.bitesLeft; whole without one), the
--       pieces left (whole without Pieces). So a vessel shows its finished stage only at Fill 0, and an item missing a
--       stage shows the next fuller one. changeAt: the server time a simmering pot's spoonfuls next fall (nil
--       otherwise), when the caller shows the next stage. Nil stage for an item with no stages.
--   FoodMeshRules.index(items) -> Index                  the items by the recipes their selectors name
--   FoodMeshRules.itemFor(index, recipe, attrs) -> (id?, reason?)   the item an entry of `recipe` with `attrs` is: the
--       most specific selector that matches (each of its attrs equal, each of its absent names unset); nil without a
--       match (no reason: a parts-only entry), or with the reason when two items match alike. An Edit-time prop that
--       looks as a live item does is a selector of that item whose recipe is its prop id, with no attrs: it has no
--       entry attributes, so stageFor shows the item's full stage
--   FoodMeshRules.nearestLength(item, share) -> string?   the id of the item's `lengths` whose share is nearest `share` (a
--       tie to the longer): the item of a length family (a held grill piece's short, mid and long) a piece of that share
--       of its cut dresses as; nil for an item with no lengths
--   FoodMeshRules.driver(item) -> string?               what drives the item's stages: its first stage's PREFIX value
--       (PREFIX.Bites for a food eaten in bites); nil for an item whose one stage is named otherwise (raw, full)
--   FoodMeshRules.pastLengths(item, share) -> boolean   the share is longer than the item's length family's longest (a
--       whole or barely cut strip): no member shows it, so the runtime shows the cut's slab meat at that share; false for
--       an item with no lengths
--   FoodMeshRules.uploads(item) -> { Mesh }              each upload once (by name), in stage order: what the build makes
--   FoodMeshRules.parts(item) -> { Part }                every part a meshed model holds: each placement (upload, nested
--       model, frame) once, with the stages it shows at, in stage order. A model holds every stage's parts and a stage
--       change only shows and hides them, so a held copy's PrimaryPart, welds and scale stay as built
--   FoodMeshRules.joinStages(stages) -> string / FoodMeshRules.showsAt(joined, stage) -> boolean   a part's stages as
--       one attribute value (STAGE_SEP between names) and whether it shows at a stage
--   FoodMeshRules.placement(mesh) -> Placement           where one mesh of a stage stands and what it carries
--   FoodMeshRules.components(frame) -> { number }        a Frame as CFrame.new's 12 components (position, rotation by row)
--   FoodMeshRules.unturn(components, turn) -> { number }  those components with `turn` (9 numbers by row: FoodMeshes.Turn,
--       the import turn every mesh's rotation ends with) taken off the rotation: the mesh's pose in the item's frame, where
--       a liquid's fill steps (its rotation times the turn's transpose)
-- Types: Vec, Frame, Maps, Look, Mesh, Stage, Keep, Value, Selector, Length, Item, FinishMesh, Finish, Names, Context,
-- Index, Part, Placement. Finish and FinishMesh type FoodMeshes.Finishes (the cosmetics' finishes, brief 74 items 36 and 38):
-- a catalogue finish's meshes in item units along its unit part, which the Edit-time templates build; no stage, role or
-- selector, so none of the rules above reads them.
-- Values: Kit.Food.Models.Levels (ctx.levels), Kit.Food.Stew (ctx.stew), the attribute names (ctx.names: Kit.Food.Detail
-- .Attr's Level, DishLeft, Fill, Kit.Food.Table.PiecesAttribute, Hand.ATTR's bites names), the server time (ctx.now).
-- Owner: the food area (the runtime switch, brief 72). ModuleScript at ReplicatedStorage.DalbitFood.FoodMeshRules.
-- Mirror of studio/services/ReplicatedStorage/DalbitFood/FoodMeshRules.luau.
local FoodActRules = require("./FoodActRules")
local Stew = require("./Stew")

local FoodMeshRules = {}

FoodMeshRules.PREFIX = table.freeze({
	Portions = "p",
	Spoonfuls = "s",
	Fill = "fill",
	Shots = "shots",
	Bites = "b",
	Pieces = "n",
})
local PREFIX = FoodMeshRules.PREFIX

FoodMeshRules.ROLE = table.freeze({
	Solid = "solid",
	Tone = "tone",
	Fat = "fat",
	Sear = "sear",
	Liquid = "liquid",
	Rider = "rider",
	Glow = "glow",
})
local ROLE = FoodMeshRules.ROLE
FoodMeshRules.TINTED = table.freeze({ [ROLE.Tone] = true, [ROLE.Fat] = true, [ROLE.Sear] = true })
FoodMeshRules.RIDES = table.freeze({ [ROLE.Liquid] = true, [ROLE.Rider] = true })

-- half a unit of the generated table's last decimal: `tablemeshes gen` writes every number rounded to 6 digits after the
-- point (tools/rs/tablemeshes/src/dump/canon.rs FRACTION_DIGITS), so a stage value is off its true amount by up to this
local VALUE_TOLERANCE = 0.5e-6
-- the stage name's prefix and its amount
local STAGE_PATTERN = "^(%a+)(%d+)$"
-- between the stage names of a part's stages attribute (stage names are letters and digits)
FoodMeshRules.STAGE_SEP = " "

export type Vec = { x: number, y: number, z: number }
-- a frame in the item's frame (its WorldPivot): a position and a rotation, 9 numbers by row
export type Frame = { pos: Vec, rot: { number } }
export type Maps = { color: string?, normal: string?, roughness: string?, metalness: string? }
-- a finish resolved: the colour (0 to 255 each), the material's name and the see-through and shine it takes
export type Look = { material: string, rgb: { number }, transparency: number, reflectance: number }
export type Mesh = {
	name: string, -- the upload name
	mesh: string?, -- its asset id, nil until set
	maps: Maps, -- the map ids set
	want: { string }, -- the map kinds it has
	size: Vec, -- its box (the MeshPart's Size)
	cf: Frame, -- its box centre and frame at this stage
	role: string, -- ROLE
	side: number?, -- tone, fat, sear: the FoodSide it tints by
	finish: string?, -- liquid and glow: its Kit finish; a textured mesh: the finish whose Transparency it takes
	look: Look?, -- the finish resolved, for a mesh whose finish has no Kit name (a liquid's tinted colour)
	vessel: boolean?, -- the vessel of a flair slot (Plate, Cup): the mesh a worn flair replaces
	part: string?, -- the part name it is found by (Liquid, Foam)
	model: string?, -- the nested Model it stands in (its path joined by "/"); nil for the item's root
	alpha: boolean?, -- its colour map's alpha cuts it
}
export type Stage = { value: number, meshes: { Mesh } }
export type Keep = { name: string, path: { string }, show: boolean }
export type Value = string | number | boolean
-- an entry of `recipe` whose attributes equal `attrs` and leave every name in `absent` unset
export type Selector = { recipe: string, attrs: { [string]: Value }, absent: { string } }
-- one item of a length family: its id and the share of its cut's length it shows
export type Length = { id: string, share: number }
export type Item = {
	select: { Selector },
	order: { string }, -- the stage names, fullest first
	stages: { [string]: Stage },
	models: { [string]: Frame }, -- each nested Model's pivot, by path
	keep: { Keep },
	lengths: { Length }?, -- the family it belongs to, by share (every item of the family lists all of it); nil for any other
}
-- one mesh of a cosmetic finish: its box (`size`) and place (`cf`: the box's centre as `pos`, FoodMeshes.Turn as `rot`)
-- are item units in the unit part's frame, the part's long axis along `axis`; multiply lengths by the Finish's `studs`
export type FinishMesh = {
	name: string, -- the upload name
	mesh: string?, -- its asset id, nil until set
	maps: Maps, -- the map ids set
	want: { string }, -- the map kinds it has
	size: Vec,
	cf: Frame,
}
export type Finish = {
	part: string, -- the part its unit is measured on (Chopsticks)
	studs: number, -- studs per item unit
	axis: string, -- the part's axis the unit runs along
	meshes: { FinishMesh }, -- in the finish's order
}
export type Names = { level: string, dishLeft: string, fill: string, pieces: string, bitesLeft: string }
export type Context = { names: Names, levels: { string }, stew: Stew.Config, now: number }
type Candidate = { id: string, selector: Selector, weight: number }
export type Index = { [string]: { Candidate } }
export type Part = { mesh: Mesh, stages: { string } }
export type Placement = {
	name: string, -- the part's name: its runtime name (Liquid, Foam) or its upload name
	frame: { number }, -- CFrame.new's components relative to the item's pivot
	size: Vec,
	model: string?,
	rides: boolean, -- carries RelCF (frame with the import turn taken off, unturn) for FoodDrinks.setFill
	fullH: number?, -- a liquid's FullH: its height along its frame's X
}

-- ---------------------------------------------------------------- the stage

local function prefixOf(name: string): string?
	return (string.match(name, STAGE_PATTERN))
end

-- the item's stages of its driver (its first stage's prefix), and that driver's whole amount (the largest value)
local function driven(item: Item): (string?, { string }, number)
	local first = item.order[1]
	local prefix = if first ~= nil then prefixOf(first) else nil
	local names: { string } = {}
	local whole = 0
	for _, name in item.order do
		if prefixOf(name) == prefix and item.stages[name] ~= nil then
			table.insert(names, name)
			whole = math.max(whole, item.stages[name].value)
		end
	end
	return prefix, names, whole
end

local function numberAttr(attrs: { [string]: any }, name: string): number?
	local v = attrs[name]
	return if type(v) == "number" then v else nil
end

-- a stew pot's spoonfuls now and when they next fall (a simmering pot's), or nil without its Stew attributes
local function spoonfuls(attrs: { [string]: any }, ctx: Context): (number?, number?)
	local pot = Stew.decode(attrs)
	if pot == nil then
		return nil, nil
	end
	local spoons = Stew.spoons(pot, ctx.now, ctx.stew)
	local scorchAt = Stew.scorchAt(pot, ctx.stew)
	if spoons <= 0 or scorchAt == nil then
		return spoons, nil
	end
	return spoons, scorchAt - (spoons - 1) * ctx.stew.LossEvery
end

-- the amount left the attributes show for a driver, and when it next changes on its own
local function amount(prefix: string?, whole: number, attrs: { [string]: any }, ctx: Context): (number, number?)
	local n = ctx.names
	if prefix == PREFIX.Portions then
		local level = attrs[n.level]
		if type(level) ~= "string" then
			return whole, nil
		end
		return FoodActRules.portionsLeft(ctx.levels, whole, level, attrs[n.dishLeft]), nil
	elseif prefix == PREFIX.Spoonfuls then
		local spoons, changeAt = spoonfuls(attrs, ctx)
		return if spoons ~= nil then spoons else whole, changeAt
	elseif prefix == PREFIX.Fill or prefix == PREFIX.Shots then
		local fill = numberAttr(attrs, n.fill)
		return if fill ~= nil then math.clamp(fill, 0, 1) else whole, nil
	end
	local name = if prefix == PREFIX.Bites then n.bitesLeft elseif prefix == PREFIX.Pieces then n.pieces else nil
	local left = if name ~= nil then numberAttr(attrs, name) else nil
	return if left ~= nil then left else whole, nil
end

function FoodMeshRules.stageFor(item: Item, attrs: { [string]: any }, ctx: Context): (string?, number?)
	local prefix, names, whole = driven(item)
	if #names == 0 then
		return nil, nil
	end
	local left, changeAt = amount(prefix, whole, attrs, ctx)
	local best, bestValue, top, topValue = nil, math.huge, names[1], -math.huge
	for _, name in names do
		local value = item.stages[name].value
		if value + VALUE_TOLERANCE >= left and value < bestValue then
			best, bestValue = name, value
		end
		if value > topValue then
			top, topValue = name, value
		end
	end
	return if best ~= nil then best else top, changeAt
end

-- ---------------------------------------------------------------- the item

function FoodMeshRules.index(items: { [string]: Item }): Index
	local ids: { string } = {}
	for id in items do
		table.insert(ids, id)
	end
	table.sort(ids)
	local out: Index = {}
	for _, id in ids do
		for _, selector in items[id].select do
			local weight = #selector.absent
			for _ in selector.attrs do
				weight += 1
			end
			local list = out[selector.recipe]
			if list == nil then
				list = {}
				out[selector.recipe] = list
			end
			table.insert(list, { id = id, selector = selector, weight = weight })
		end
	end
	return out
end

local function matches(selector: Selector, attrs: { [string]: any }): boolean
	for name, value in selector.attrs do
		if attrs[name] ~= value then
			return false
		end
	end
	for _, name in selector.absent do
		if attrs[name] ~= nil then
			return false
		end
	end
	return true
end

function FoodMeshRules.itemFor(index: Index, recipe: string, attrs: { [string]: any }): (string?, string?)
	local list = index[recipe]
	if list == nil then
		return nil, nil
	end
	local best: Candidate? = nil
	local tied = false
	for _, c in list do
		if matches(c.selector, attrs) then
			if best == nil or c.weight > best.weight then
				best, tied = c, false
			elseif c.weight == best.weight and c.id ~= best.id then
				tied = true
			end
		end
	end
	if best == nil then
		return nil, nil
	elseif tied then
		return nil, recipe .. " matches two items alike, from " .. best.id
	end
	return best.id, nil
end

function FoodMeshRules.nearestLength(item: Item, share: number): string?
	local family = item.lengths
	if family == nil then
		return nil
	end
	local nearest: Length? = nil
	local nearestGap = math.huge
	for _, length in family do
		local gap = math.abs(length.share - share)
		if gap < nearestGap or (gap == nearestGap and nearest ~= nil and length.share > nearest.share) then
			nearest, nearestGap = length, gap
		end
	end
	return if nearest ~= nil then nearest.id else nil
end

function FoodMeshRules.driver(item: Item): string?
	return (driven(item))
end

function FoodMeshRules.pastLengths(item: Item, share: number): boolean
	local family = item.lengths
	if family == nil or #family == 0 then
		return false
	end
	for _, length in family do
		if share <= length.share then
			return false
		end
	end
	return true
end

function FoodMeshRules.uploads(item: Item): { Mesh }
	local seen: { [string]: boolean } = {}
	local out: { Mesh } = {}
	for _, name in item.order do
		local stage = item.stages[name]
		if stage ~= nil then
			for _, m in stage.meshes do
				if not seen[m.name] then
					seen[m.name] = true
					table.insert(out, m)
				end
			end
		end
	end
	return out
end

-- one placement's key: its upload, its nested model and its frame's components
local function placeKey(m: Mesh): string
	local key = { m.name, m.model or "" }
	for _, v in FoodMeshRules.components(m.cf) do
		table.insert(key, tostring(v))
	end
	return table.concat(key, FoodMeshRules.STAGE_SEP)
end

function FoodMeshRules.parts(item: Item): { Part }
	local byKey: { [string]: Part } = {}
	local out: { Part } = {}
	for _, name in item.order do
		local stage = item.stages[name]
		if stage ~= nil then
			for _, m in stage.meshes do
				local key = placeKey(m)
				local part = byKey[key]
				if part == nil then
					part = { mesh = m, stages = {} }
					byKey[key] = part
					table.insert(out, part)
				end
				if part.stages[#part.stages] ~= name then
					table.insert(part.stages, name)
				end
			end
		end
	end
	return out
end

function FoodMeshRules.joinStages(stages: { string }): string
	return table.concat(stages, FoodMeshRules.STAGE_SEP)
end

function FoodMeshRules.showsAt(joined: string, stage: string): boolean
	for name in string.gmatch(joined, "[^" .. FoodMeshRules.STAGE_SEP .. "]+") do
		if name == stage then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------- placement

function FoodMeshRules.components(frame: Frame): { number }
	local p, r = frame.pos, frame.rot
	return { p.x, p.y, p.z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] }
end

local ROT_AT, AXES = 3, 3 -- the rotation's place in the components (after the position) and its size

function FoodMeshRules.unturn(c: { number }, turn: { number }): { number }
	local out = { c[1], c[2], c[3] }
	for i = 0, AXES - 1 do
		for j = 0, AXES - 1 do
			local sum = 0
			for k = 0, AXES - 1 do
				sum += c[ROT_AT + i * AXES + k + 1] * turn[j * AXES + k + 1]
			end
			out[ROT_AT + i * AXES + j + 1] = sum
		end
	end
	return out
end

function FoodMeshRules.placement(mesh: Mesh): Placement
	local rides = FoodMeshRules.RIDES[mesh.role] == true
	return {
		name = if mesh.part ~= nil then mesh.part else mesh.name,
		frame = FoodMeshRules.components(mesh.cf),
		size = mesh.size,
		model = mesh.model,
		rides = rides,
		fullH = if mesh.role == ROLE.Liquid then mesh.size.x else nil,
	}
end

return table.freeze(FoodMeshRules)
