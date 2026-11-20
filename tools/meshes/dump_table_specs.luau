-- Dumps every table model's parts and consumption stages as JSON for the table-mesh Blender pipeline (brief 72,
-- tools/rs/README.md "tablemeshes"). Not runnable alone: `tablemeshes dump` (tools/rs/tablemeshes) appends it to
-- the offline Roblox mock (studio/gates/tests/build_mock_test.luau up to its build) and bundles the sources the mock
-- loads, studio/build, the npc modules the mock names and every ReplicatedStorage.DalbitFood module, as `...` (the
-- same chunk studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.py runs). It builds each model through the
-- real FoodModels, SettingModels and Props constructors and prints one line, `TABLEMESHES_JSON <json>`.
--
-- Not --!strict: it runs inside the mock's function and reads the mock's locals (methods, new, requireModule, kit, env,
-- typeOf, ENUM_ITEMS, BASEPART, V3), which no standalone analysis sees.
--
-- Output: { items = { [item id] = { recipe, select, variant, constructor, held, levelShown, class?, models, other,
--   stages = { { name, value, driver, box?, hidden, pieces = { { name, path, class, shape, size, cf, finish, resolved,
--   attrs } } } } } }, finishes, tones, values, meta }. Frame: studs, relative to the item's WorldPivot (the foot
-- centre), Roblox axes (x right, y up, z back). `path` is the array of nested Model names from the item's root;
-- `models` holds each nested Model's pivot by its path joined with "/". A part hidden at a stage (Transparency 1:
-- setLevel's bands, an empty glass's liquid, a trimmed Piece<i>) is left out of `pieces` and counted in `hidden`.
-- `finish` is the Kit finish name when the part's finish is one Kit names and the part shows it unchanged, else null
-- (a tinted or jittered food part). Stage names are lowercase alphanumerics: a prefix and the count left (p6..p0,
-- s8..s0, fill3..fill0, shots7..shots0, b2..b0, n4..n0) or raw / full; `value` is that count, or the fill fraction.
-- Seeded layouts (piles, flecks, beads, lobes) come from the mock's Random, so they are representative, not the
-- in-game ones.
--
-- `select` is what picks the item at run time (FoodMeshRules.itemFor): a list of { recipe, attrs, absent }. `recipe`
-- is the recipe an entry carries (RECIPE's names; MESH_RECIPE's for a grill slab, a tray and a tablet; a prop's id for
-- an Edit-time prop), `attrs` the entry attributes (Kit.Food.Detail.Attr's names) that must equal these values, and
-- `absent` the names that must be unset. A default is a selector of its own: an entry with no Food is the first
-- banchan; with no MeatClass, the cut's own class; a beer glass of any other FoodItem and a plate of an unknown one
-- are the selector of that recipe with no attributes. A grill side (a Slab or Piece of Class Garlic, Mushroom or
-- Kimchi) is a selector of the item of that side laid off its dish. An item's `recipe` is its first selector's. An Edit-time prop that
-- looks as a live item does (the plate, a banchan dish) is a selector of that item, not an item.
--
-- A checkout whose Kit has Kit.Food.Table.Vessel (brief 72 item 18) adds an item per drink vessel and per drink it holds
-- whose look differs (highball_glass, tall_glass_lightstick_soda, rocks_glass_oxblood_negroni, coupe, stem_glass,
-- brass_bowl, tea_cup, brass_kettle, teapot and the rest of their DrinkLay drinks); a checkout without it dumps none.
--
-- The seated tools' held models, held_chopsticks and held_scissors (brief 74 item 38), are the house pair and scissors
-- HeldTools holds, at the frame its mesh switch dresses them in, selected by Kit.Food.SeatTools.Mesh's recipes.
--
-- Counts and stage lists are read from Kit and the rules modules (Kit.Food.Eat, Eat.Portions, Pour, Stew, Interact,
-- FoodActRules), never written here.
local WARNINGS = {}
do
	-- the mock's warn is a no-op: a constructor's fallback look would be dumped silently, so every warning fails the dump
	env.warn = function(...)
		local parts = table.pack(...)
		for i = 1, parts.n do
			parts[i] = tostring(parts[i])
		end
		table.insert(WARNINGS, table.concat(parts, " "))
	end

	-- TextService:GetTextSize, which the gift card sizes its name by (the mock has none): a character takes this share of
	-- an em, so only a name wider than the card's face shrinks, as in the game; the card's parts do not depend on it
	local EM_SHARE_PER_CHARACTER = 0.5
	methods.GetTextSize = function(_, words: string, size: number)
		return Vector2.new(#words * size * EM_SHARE_PER_CHARACTER, size)
	end

	-- ---------------------------------------------------------------- the place the sources are loaded in
	local rs = methods.GetService(game, "ReplicatedStorage")
	local shared = new("Folder")
	shared.Name = "DalbitShared"
	shared.Parent = rs
	table.insert(rawget(shared, "__children"), methods.FindFirstChild(kit, "Kit"))
	table.insert(rawget(shared, "__children"), methods.FindFirstChild(kit, "BuildingFrame"))
	table.insert(rawget(shared, "__children"), build)
	local food = new("Folder")
	food.Name = "DalbitFood"
	food.Parent = rs
	local foodModules = {}
	for path in SOURCES do
		local base = string.match(path, "^%.%./services/ReplicatedStorage/DalbitFood/(%w+)%.luau$")
		if base ~= nil then
			foodModules[base] = module(base, path, food)
		end
	end
	local function food_(name: string)
		return requireModule(assert(foodModules[name], "no DalbitFood module " .. name))
	end
	local Kit = requireModule(methods.FindFirstChild(kit, "Kit"))

	-- ---------------------------------------------------------------- finishes: which Kit name a part's finish has
	-- Kit.finish is wrapped before any model module loads, so every part's finish table is recorded by identity
	local finishOf = setmetatable({}, { __mode = "k" })
	do
		local original = Kit.finish
		Kit.finish = function(p, finish, opts)
			if opts == nil or (opts.color == nil and opts.material == nil) then
				finishOf[p] = finish
			end
			return original(p, finish, opts)
		end
	end
	local FoodModels = food_("FoodModels")
	local FoodModelKit = food_("FoodModelKit")
	local V = Kit.Food.Models
	local nameOf = {}
	local function name_(t, name: string)
		if type(t) == "table" and nameOf[t] == nil then
			nameOf[t] = name
		end
	end
	local function isFinish(t): boolean
		return type(t) == "table" and ENUM_ITEMS[t[1]] == true and type(t[2]) == "table" and t[2].__kind == "Color3"
	end
	local function sortedKeys(t): { string }
		local keys = {}
		for k in t do
			table.insert(keys, k)
		end
		table.sort(keys)
		return keys
	end
	-- a Palette entry keeps its Palette name (the first in name order when two names share one table), then Kit.Finish's
	-- names, then the composed looks Kit.Food.Models names
	do
		for _, key in sortedKeys(Kit.Palette) do
			if isFinish(Kit.Palette[key]) then
				name_(Kit.Palette[key], "Palette." .. key)
			end
		end
		for _, key in sortedKeys(Kit.Finish) do
			local value = Kit.Finish[key]
			if isFinish(value) then
				name_(value, "Finish." .. key)
			elseif type(value) == "table" then
				for i, f in value do
					if isFinish(f) then
						name_(f, "Finish." .. key .. "." .. tostring(i))
					end
				end
			end
		end
		for _, key in sortedKeys(V.Finish) do
			name_(FoodModelKit.with(V.Finish[key]), "Food.Models.Finish." .. key)
		end
		for _, key in sortedKeys(V.Plated) do
			name_(FoodModelKit.with(V.Plated[key].Food), "Food.Models.Plated." .. key)
		end
	end

	-- ---------------------------------------------------------------- JSON
	local NULL = {} -- a JSON null
	local ARRAYS = setmetatable({}, { __mode = "k" })
	local function arr(t)
		ARRAYS[t] = true
		return t
	end
	local ESCAPES = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
	local function quote(s: string): string
		return '"'
			.. string.gsub(s, '[%c"\\]', function(c)
				return ESCAPES[c] or string.format("\\u%04x", string.byte(c))
			end)
			.. '"'
	end
	local function encode(v, out)
		local t = type(v)
		if t == "number" then
			assert(v == v and math.abs(v) ~= math.huge, "dump: a number is not finite")
			table.insert(out, string.format("%.17g", v))
		elseif t == "string" then
			table.insert(out, quote(v))
		elseif t == "boolean" then
			table.insert(out, tostring(v))
		elseif v == NULL then
			table.insert(out, "null")
		elseif t == "table" then
			if ARRAYS[v] then
				table.insert(out, "[")
				for i, x in v do
					if i > 1 then
						table.insert(out, ",")
					end
					encode(x, out)
				end
				table.insert(out, "]")
			else
				local keys = {}
				for k in v do
					assert(type(k) == "string", "dump: an object key is not a string")
					table.insert(keys, k)
				end
				table.sort(keys)
				table.insert(out, "{")
				for i, k in keys do
					if i > 1 then
						table.insert(out, ",")
					end
					table.insert(out, quote(k))
					table.insert(out, ":")
					encode(v[k], out)
				end
				table.insert(out, "}")
			end
		else
			error("dump: cannot encode a " .. t)
		end
	end

	-- ---------------------------------------------------------------- values as JSON data
	local function last(item): string
		return (string.match(tostring(item), "([^%.]+)$"))
	end
	local function vec(v)
		return arr({ v.X, v.Y, v.Z })
	end
	local function rgb(c)
		return arr({ c.R * 255, c.G * 255, c.B * 255 })
	end
	local function cfOut(c)
		return {
			pos = vec(c.p),
			rot = arr({
				arr({ c.rx.X, c.ry.X, c.rz.X }),
				arr({ c.rx.Y, c.ry.Y, c.rz.Y }),
				arr({ c.rx.Z, c.ry.Z, c.rz.Z }),
			}),
		}
	end
	local function resolvedOf(material, colour, transparency, reflectance)
		return {
			material = last(material),
			rgb = rgb(colour),
			transparency = transparency or 0,
			reflectance = reflectance or 0,
		}
	end
	-- any Kit value: finishes resolved, Color3/Vector3/CFrame/Enum as data, functions and cycles left out
	local function plain(v, depth, seen)
		local t = type(v)
		if t == "number" or t == "string" or t == "boolean" then
			return v
		elseif t ~= "table" or depth > 14 then
			return nil
		end
		local kind = typeOf(v)
		if kind == "Color3" then
			return rgb(v)
		elseif kind == "Vector3" then
			return vec(v)
		elseif kind == "CFrame" then
			return cfOut(v)
		elseif kind == "EnumItem" then
			return last(v)
		elseif seen[v] then
			return nil
		elseif isFinish(v) then
			return resolvedOf(v[1], v[2], v.Transparency, v.Reflectance)
		end
		seen[v] = true
		local out
		if #v > 0 and next(v, #v) == nil then
			out = arr({})
			for i, x in v do
				out[i] = plain(x, depth + 1, seen)
			end
		else
			out = {}
			for k, x in v do
				if type(k) == "string" or type(k) == "number" then
					out[tostring(k)] = plain(x, depth + 1, seen)
				end
			end
		end
		seen[v] = nil
		return out
	end

	-- ---------------------------------------------------------------- reading a built model
	-- every Kit.Palette swatch is present under its own name, used by a part or not, so a builder reads any house colour
	local finishes = {}
	for _, key in sortedKeys(Kit.Palette) do
		local swatch = Kit.Palette[key]
		if isFinish(swatch) then
			finishes["Palette." .. key] = resolvedOf(swatch[1], swatch[2], swatch.Transparency, swatch.Reflectance)
		end
	end
	local function partOut(p, path, pivot)
		local rel = pivot:ToObjectSpace(p.CFrame)
		local resolved = resolvedOf(p.Material, p.Color, p.Transparency, p.Reflectance)
		local finish = nil
		local table_ = finishOf[p]
		local name = if table_ ~= nil then nameOf[table_] else nil
		if name ~= nil then
			local own = resolvedOf(table_[1], table_[2], table_.Transparency, table_.Reflectance)
			local same = own.material == resolved.material
				and own.transparency == resolved.transparency
				and own.reflectance == resolved.reflectance
			for i = 1, 3 do
				same = same and math.abs(own.rgb[i] - resolved.rgb[i]) < 1e-9
			end
			if same then
				finish = name
				finishes[name] = own
			end
		end
		local attrs = {}
		for k, v in methods.GetAttributes(p) do
			attrs[k] = plain(v, 0, {})
		end
		return {
			name = p.Name,
			path = arr(table.clone(path)),
			class = p.ClassName,
			shape = last(p.Shape),
			size = vec(p.Size),
			cf = cfOut(rel),
			finish = if finish ~= nil then finish else NULL,
			resolved = resolved,
			attrs = attrs,
		}
	end
	local function pivotOf(m)
		local pivot = m.__props.WorldPivot
		assert(pivot ~= nil, "dump: the model " .. m.Name .. " has no WorldPivot")
		return pivot
	end
	-- a nested model's pivot: its WorldPivot, else (as Roblox's) the centre of its parts' bounds on the world's axes
	local AXES = { "X", "Y", "Z" }
	local function nestedPivot(m)
		local pivot = m.__props.WorldPivot
		if pivot ~= nil then
			return pivot, false
		end
		local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
		for _, d in methods.GetDescendants(m) do
			if BASEPART[d.ClassName] then
				local c, size = d.CFrame, d.Size
				for i, axis in AXES do
					local half = (
						math.abs(c.rx[axis]) * size.X
						+ math.abs(c.ry[axis]) * size.Y
						+ math.abs(c.rz[axis]) * size.Z
					) / 2
					lo[i] = math.min(lo[i], c.p[axis] - half)
					hi[i] = math.max(hi[i], c.p[axis] + half)
				end
			end
		end
		assert(lo[1] ~= math.huge, "dump: the model " .. m.Name .. " has no parts and no WorldPivot")
		return CFrame.new((lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, (lo[3] + hi[3]) / 2), true
	end
	-- the model's visible parts, its nested models' pivots and its other descendants (guis, emitters)
	local function read(root)
		local pivot = pivotOf(root)
		local pieces, models, other, hidden = arr({}), {}, arr({}), 0
		local function walk(node, path)
			for _, child in node.__children do
				if BASEPART[child.ClassName] then
					if child.Transparency >= 1 then
						hidden += 1
					else
						table.insert(pieces, partOut(child, path, pivot))
					end
				elseif child.ClassName == "Model" then
					local deeper = table.clone(path)
					table.insert(deeper, child.Name)
					local childPivot, fromBounds = nestedPivot(child)
					local entry = cfOut(pivot:ToObjectSpace(childPivot))
					entry.fromBounds = fromBounds
					models[table.concat(deeper, "/")] = entry
					walk(child, deeper)
				else
					table.insert(other, table.concat(path, "/") .. "/" .. child.Name .. ":" .. child.ClassName)
					walk(child, path)
				end
			end
		end
		walk(root, {})
		return pieces, models, other, hidden
	end
	local function boxOf(pieces)
		if #pieces == 0 then
			return nil
		end
		local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
		for _, p in pieces do
			for axis = 1, 3 do
				local half = 0
				for k = 1, 3 do
					half += math.abs(p.cf.rot[axis][k]) * p.size[k] / 2
				end
				lo[axis] = math.min(lo[axis], p.cf.pos[axis] - half)
				hi[axis] = math.max(hi[axis], p.cf.pos[axis] + half)
			end
		end
		return { min = arr(lo), max = arr(hi) }
	end

	-- ---------------------------------------------------------------- the item table
	local Eat, Pour, T = Kit.Food.Eat, Kit.Food.Pour, Kit.Food.Table
	local Interact = food_("Interact")
	local FoodActRules = food_("FoodActRules")
	local Hand = food_("Hand")
	local MenuData = food_("MenuData")
	local Props = FoodModelKit.Props
	local Palette = Kit.Palette
	local A, HandValues, NAME = Kit.Food.Detail.Attr, Kit.Food.Hand, FoodModels.NAME
	-- the recipes an entry carries (FoodRecipes', SettingRecipes' and Kit.Food.Pour's names): FoodSides.NAME's where it
	-- holds one, else written here once
	local RECIPE = {
		Plate = NAME.Plate,
		Banchan = "Banchan",
		GarlicDish = NAME.GarlicDish,
		ScrapDish = NAME.ScrapDish,
		MushroomPlate = NAME.MushroomPlate,
		Leaf = NAME.Leaf,
		Wrap = NAME.Wrap,
		Morsel = NAME.Morsel,
		Side = NAME.Side,
		SojuGlass = "SojuGlass",
		BeerGlass = "BeerGlass",
		SojuBottle = "SojuBottle",
		BrownBottle = "BrownBottle",
		WaterBottle = Pour.WaterBottle,
		Spill = Pour.SpillRecipe,
		MeatPlate = "MeatPlate",
		StewPot = "StewPot",
		Piece = "Piece",
		GiftCard = "GiftCard",
		KitchenCard = "KitchenCard",
		Utensils = "Utensils",
		Dish = "Dish",
		ToolRest = "ToolRest",
		Basket = "Basket",
	}
	-- the pseudo-recipes of what no entry's Recipe names: a grill piece's slab, the server's tray and tablet (the food
	-- runtime's dress calls take them as recipes; Kit.Food.Mesh holds them once it lands)
	local MESH_RECIPE = { Slab = "Slab", Tray = "Tray", Tablet = "Tablet" }
	-- the Edit-time props (Build/Props) by id; a prop that looks as a live item is a selector of it
	local PROP = {
		Plate = "prop_plate",
		BanchanPrefix = "prop_banchan_",
		Chopsticks = "prop_chopsticks",
		Tumbler = "prop_tumbler",
		UtensilBox = "prop_utensil_box",
		ChopstickRest = "prop_chopstick_rest",
		BottleSoju = "prop_bottle_soju",
		BottleBrown = "prop_bottle_brown",
	}
	-- FoodRecipes reads an entry with no Food as the first banchan food; FoodSides.morsel and FoodDishes.plated read a
	-- source that is none of Kit.Food.Models.Plated's keys as its Default
	local FIRST_BANCHAN, DEFAULT_PLATED = 1, "Default"
	-- one selector: an entry of `recipe` whose attributes equal `attrs` and leave every name in `absent` unset
	local function select_(recipe: string, attrs, absent)
		assert(recipe ~= nil, "dump: a selector names no recipe")
		return { recipe = recipe, attrs = attrs or {}, absent = arr(absent or {}) }
	end
	local items = {} -- the item defs in the order built
	local ids = {}
	local function item(id: string, def)
		assert(ids[id] == nil, "dump: two items are called " .. id)
		assert(def.select ~= nil and #def.select > 0, "dump: " .. id .. " has no selector")
		ids[id] = true
		def.id = id
		def.select = arr(def.select)
		def.recipe = def.select[1].recipe
		table.insert(items, def)
		return def
	end
	local function snake(s: string): string
		return (string.lower((string.gsub(string.gsub(s, "(%l)(%u)", "%1_%2"), "-", "_"))))
	end
	-- a stage: its name, its count (or fill fraction), the driver a client writes, and what the stage does to a fresh
	-- build of the item
	local function stage(name: string, value: number, driver, apply)
		return { name = name, value = value, driver = driver, apply = apply }
	end
	-- `left` is the count in the name; `value` is the count unless the stage is a fill fraction
	local function counted(prefix: string, left: number, driver, apply, value: number?)
		return stage(prefix .. left, if value ~= nil then value else left, driver, apply)
	end
	local function single(name: string)
		return { stage(name, 1, {}, nil) }
	end
	local function atOrigin(fn, ...)
		local rest = { ... }
		return function(parent)
			return fn(parent, 0, 0, 0, 0, table.unpack(rest))
		end
	end

	-- a shared dish's stages: one per portion left, the Level and step the client shows (FoodRecipes.showLevel)
	local function dishStages(kind: string)
		local portions = Eat.Portions.Dish[kind]
		local out = {}
		for left = portions, 0, -1 do
			local level, share = FoodActRules.portionShown(V.Levels, portions, left)
			local step = FoodActRules.stepAt(V.Levels, level, share)
			out[#out + 1] = counted(
				"p",
				left,
				{ PortionsLeft = left, Level = level, DishLeft = share, Step = step },
				function(b)
					FoodModels.setLevel(b.model, level, step)
				end
			)
		end
		return out
	end
	-- a vessel's stages: one per sip (or shot) left, the fill the real rule steps to
	local function fillStages(prefix: string, count: number, nextFill)
		local out, f = {}, 1
		while f ~= nil do
			local fill = f
			out[#out + 1] = counted(prefix, math.floor(fill * count + 0.5), { Fill = fill }, function(b)
				FoodModels.setFill(b.model, fill)
			end, fill)
			f = if fill > 0 then nextFill(fill, count) else nil
		end
		return out
	end
	local function sipStages(recipe: string)
		return fillStages("fill", Interact.sipsFor(recipe, Eat), Interact.sip)
	end
	local function shotStages(recipe: string)
		local shots = Pour.BottleShots[recipe] or Pour.BottleShots.Default
		return fillStages("shots", shots, Interact.pour)
	end
	-- a held food's stages: each bite left shows the parts whole; none left is gone
	local function biteStages(kind: string)
		local total = FoodActRules.bitesFor(kind, Eat.Bites)
		local out = {}
		for left = total, 0, -1 do
			local bite = counted("b", left, { BitesLeft = left, BitesTotal = total }, nil)
			bite.gone = left == 0
			out[#out + 1] = bite
		end
		return out
	end
	-- a plate's pieces left: the last laid goes first, as FoodRecipes.trimTo takes them
	local function pieceStages(count: number)
		local out = {}
		for left = count, 0, -1 do
			out[#out + 1] = counted("n", left, { Pieces = left }, function(b)
				for i = left + 1, count do
					local piece = methods.FindFirstChild(b.model, FoodModels.PART.Piece .. i)
					if piece ~= nil then
						piece:Destroy()
					end
				end
			end)
		end
		return out
	end

	-- meat: the cuts MenuData's menu uses, by cut and tone class
	local combos, comboList = {}, {}
	for _, it in MenuData.items do
		local cutKind = T.CutKind[T.GrillClass[it.class]]
		if cutKind ~= nil and it.grill == nil then
			local class = it.meat or V.Cuts[cutKind].Class
			local key = cutKind .. "_" .. string.lower(class)
			if combos[key] == nil then
				combos[key] = true
				table.insert(comboList, { key = key, cut = cutKind, class = class, grill = T.GrillClass[it.class] })
			end
		end
	end
	table.sort(comboList, function(a, b)
		return a.key < b.key
	end)
	-- a side on the grill (a slab or a piece of Class Garlic, Mushroom or Kimchi) shows as its own food, the item of the
	-- side laid off its dish: `list` is that item's selectors, and the side's slab and piece selectors join them
	local function withGrillSide(list, class: string)
		table.insert(list, select_(MESH_RECIPE.Slab, { [A.Class] = class }))
		table.insert(list, select_(RECIPE.Piece, { [A.Class] = class }))
		return list
	end
	-- an entry's Class is its grill class (Thin, Thick) and its MeatClass its tone class (Beef, Pork); an entry with no
	-- MeatClass is its cut's own class (Kit.Food.Models.Cuts)
	local function meatSelect(recipe: string, c)
		local list = { select_(recipe, { [A.Class] = c.grill, [A.MeatClass] = c.class }) }
		if c.class == V.Cuts[c.cut].Class then
			table.insert(list, select_(recipe, { [A.Class] = c.grill }, { A.MeatClass }))
		end
		return list
	end
	-- a held piece is a share of a strip's length and swaps sculpted stages, never scales: three fixed lengths per cut,
	-- the shortest a cut may leave (Strip.MinPiece), the longest a bite (Strip.BiteMax) and the midpoint of the two.
	-- Only the mid item carries the live selector (a selector is unique to one item); the short and long items are
	-- selected by their own id, and each lists all three in variant.lengths for a runtime to pick the nearest by share
	local STRIP = Kit.Food.Grill.Strip
	local LENGTH_SHARE = {
		short = STRIP.MinPiece,
		mid = (STRIP.MinPiece + STRIP.BiteMax) / 2,
		long = STRIP.BiteMax,
	}
	local LENGTH_ORDER = { "short", "mid", "long" }
	for _, c in comboList do
		local opts = { class = c.class, seed = 1 }
		item("meat_" .. c.key, {
			select = meatSelect(MESH_RECIPE.Slab, c),
			constructor = "FoodModels.meat",
			class = c.class,
			variant = { cut = c.cut, class = c.class, seed = 1 },
			held = false,
			levelShown = true,
			build = atOrigin(FoodModels.meat, c.cut, opts),
			stages = single("raw"),
		})
		local lengths = arr({})
		for _, length in LENGTH_ORDER do
			table.insert(
				lengths,
				{ id = "piece_" .. c.key .. "_" .. length, length = length, share = LENGTH_SHARE[length] }
			)
		end
		for _, length in LENGTH_ORDER do
			local share = LENGTH_SHARE[length]
			item("piece_" .. c.key .. "_" .. length, {
				select = if length == "mid"
					then meatSelect(RECIPE.Piece, c)
					else { select_("piece_" .. c.key .. "_" .. length) },
				constructor = "FoodModels.meat",
				class = c.class,
				variant = { cut = c.cut, class = c.class, seed = 1, share = share, length = length, lengths = lengths },
				held = true,
				levelShown = true,
				build = atOrigin(FoodModels.meat, c.cut, { class = c.class, seed = 1, name = "Piece", share = share }),
				stages = biteStages(Hand.ITEM.Piece),
			})
		end
		item("meat_plate_" .. c.key, {
			select = meatSelect(RECIPE.MeatPlate, c),
			constructor = "FoodModels.meatPlate",
			class = c.class,
			variant = { cut = c.cut, class = c.class, pieces = T.PlatePieces, seed = 1 },
			held = false,
			levelShown = true,
			build = atOrigin(FoodModels.meatPlate, c.cut, T.PlatePieces, { class = c.class, seed = 1 }),
			stages = pieceStages(T.PlatePieces),
		})
	end
	item("mushroom_plate", {
		select = { select_(RECIPE.MushroomPlate) },
		constructor = "FoodModels.mushroomPlate",
		variant = { pieces = V.Mushroom.Count },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.mushroomPlate),
		stages = pieceStages(V.Mushroom.Count),
	})
	item("mushroom_slice", {
		select = withGrillSide(
			{ select_(RECIPE.Side, { [A.Class] = T.SideGrillClass.MushroomPlate }) },
			T.SideGrillClass.MushroomPlate
		),
		constructor = "FoodModels.mushroom",
		variant = { grill = "Mushroom" },
		held = true,
		levelShown = true,
		build = atOrigin(FoodModels.mushroom, FoodModels.NAME.Side),
		stages = biteStages(Hand.ITEM.Side),
	})

	-- dishes
	item("plate", {
		select = { select_(RECIPE.Plate, {}, { A.FoodItem }), select_(PROP.Plate) },
		constructor = "FoodModels.plate",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.plate),
		stages = single("full"),
	})
	do
		local keys = {}
		for key in V.Plated do
			table.insert(keys, key)
		end
		table.sort(keys)
		for _, key in keys do
			-- FoodDishes.plated draws a FoodItem that is none of the keys as the Default: its selector has no attributes
			local selectors = { select_(RECIPE.Plate, { [A.FoodItem] = key }) }
			if key == DEFAULT_PLATED then
				table.insert(selectors, select_(RECIPE.Plate))
			end
			item("plated_" .. snake(key), {
				select = selectors,
				constructor = "FoodModels.plated",
				variant = { item = key, kind = V.Plated[key].Kind, seed = 1 },
				held = false,
				levelShown = true,
				build = atOrigin(FoodModels.plated, key, { seed = 1 }),
				stages = dishStages("Plate"),
			})
		end
	end
	for i, banchan in Kit.Finish.Banchan do
		local kind = V.Banchan.Kind[banchan]
		local selectors = { select_(RECIPE.Banchan, { [A.Food] = i }), select_(PROP.BanchanPrefix .. kind) }
		if i == FIRST_BANCHAN then
			table.insert(selectors, select_(RECIPE.Banchan, {}, { A.Food }))
		end
		item("banchan_" .. kind, {
			select = selectors,
			constructor = "FoodModels.banchan",
			variant = { food = i, finish = nameOf[banchan], kind = kind, seed = i },
			held = false,
			levelShown = true,
			build = atOrigin(FoodModels.banchan, banchan, { seed = i }),
			stages = dishStages("Banchan"),
		})
	end
	item("garlic_dish", {
		select = { select_(RECIPE.GarlicDish) },
		constructor = "FoodModels.garlicDish",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.garlicDish, { seed = 1 }),
		stages = dishStages("Side"),
	})
	item("scrap_dish", {
		select = { select_(RECIPE.ScrapDish) },
		constructor = "FoodModels.scrapDish",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.scrapDish),
		stages = single("full"),
	})
	for _, it in MenuData.items do
		if it.class == "Stew" then
			local spoonfuls = Kit.Food.Stew.Spoonfuls
			local stages = {}
			for left = Eat.Portions.Dish.Stew, 0, -1 do
				stages[#stages + 1] = counted("s", left, { Spoonfuls = left }, nil)
			end
			assert(Eat.Portions.Dish.Stew == spoonfuls, "dump: the stew's portions are not its spoonfuls")
			item("stew_" .. snake(it.key), {
				select = { select_(RECIPE.StewPot, { [A.FoodItem] = it.key }) },
				constructor = "FoodModels.stewPot",
				variant = { item = it.key, seed = 1, steam = false },
				held = false,
				levelShown = false,
				build = atOrigin(FoodModels.stewPot, { seed = 1, steam = false }),
				stages = stages,
			})
		end
	end

	-- lettuce, morsels and sides: held food, a stage per bite left
	item("lettuce_leaf", {
		select = { select_(RECIPE.Leaf) },
		constructor = "FoodModels.lettuceLeaf",
		variant = { seed = 1 },
		held = true,
		levelShown = true,
		build = atOrigin(FoodModels.lettuceLeaf, { seed = 1 }),
		stages = biteStages(Hand.ITEM.Leaf),
	})
	item("lettuce_wrap", {
		select = { select_(RECIPE.Wrap) },
		constructor = "FoodModels.lettuceLeaf",
		variant = { wrap = true, seed = 1 },
		held = true,
		levelShown = true,
		build = atOrigin(FoodModels.lettuceLeaf, { wrap = true, seed = 1 }),
		stages = biteStages(Hand.ITEM.Wrap),
	})
	-- a morsel of every source food (FoodSides.morsel): each banchan food's, each plated dish's (a stew's spoonful is its
	-- plated look) and the garlic dish's slice. An entry names its source by Food (a banchan dish's index, which
	-- FoodSides.morsel reads first) or FoodItem (a plated dish's key)
	do
		local shown = {} -- the piece kinds the items show
		for i, banchan in Kit.Finish.Banchan do
			local kind = V.Banchan.Kind[banchan]
			shown[kind] = true
			local selectors = { select_(RECIPE.Morsel, { [A.Food] = i }) }
			if i == HandValues.KimchiBanchan then
				-- the kimchi dish's morsel is lifted and laid as a grill side (HandRules.lift)
				table.insert(selectors, select_(RECIPE.Side, { [A.Class] = T.SideGrillClass.Banchan, [A.Food] = i }))
				withGrillSide(selectors, T.SideGrillClass.Banchan)
			end
			item("morsel_" .. kind, {
				select = selectors,
				constructor = "FoodModels.morsel",
				variant = { food = i, kind = kind, seed = 1 },
				held = true,
				levelShown = true,
				build = atOrigin(FoodModels.morsel, { food = i, seed = 1 }),
				stages = biteStages(Hand.ITEM.Morsel),
			})
		end
		for _, key in sortedKeys(V.Plated) do
			local kind = V.Plated[key].Kind
			shown[kind] = true
			local selectors = { select_(RECIPE.Morsel, { [A.FoodItem] = key }, { A.Food }) }
			if key == DEFAULT_PLATED then
				table.insert(selectors, select_(RECIPE.Morsel, {}, { A.Food, A.FoodItem }))
			end
			item("morsel_" .. snake(key), {
				select = selectors,
				constructor = "FoodModels.morsel",
				variant = { item = key, kind = kind, seed = 1 },
				held = true,
				levelShown = true,
				build = atOrigin(FoodModels.morsel, { item = key, seed = 1 }),
				stages = biteStages(Hand.ITEM.Morsel),
			})
		end
		local garlic = T.SideGrillClass.GarlicDish
		shown.garlic = true
		item("morsel_garlic", {
			select = withGrillSide({ select_(RECIPE.Side, { [A.Class] = garlic }) }, garlic),
			constructor = "FoodModels.side",
			variant = { grill = garlic, seed = 1 },
			held = true,
			levelShown = true,
			build = atOrigin(FoodModels.side, garlic, { seed = 1 }),
			stages = biteStages(Hand.ITEM.Side),
		})
		for kind in V.Pieces do
			if not shown[kind] then
				table.insert(WARNINGS, "dump: no item shows pieces of kind " .. kind)
			end
		end
	end

	-- drinks
	item("soju_glass", {
		select = { select_(RECIPE.SojuGlass) },
		constructor = "FoodModels.sojuGlass",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.sojuGlass),
		stages = sipStages("SojuGlass"),
	})
	-- a beer glass holds beer unless its entry's FoodItem is Somaek (FoodDrinks.beerGlass): an order's glass carries its
	-- menu item as FoodItem, a place glass none, and any other FoodItem is beer too (the selector with no attributes)
	item("beer_glass", {
		select = {
			select_(RECIPE.BeerGlass, { [A.FoodItem] = FoodModels.DRINK.Beer }),
			select_(RECIPE.BeerGlass, {}, { A.FoodItem }),
			select_(RECIPE.BeerGlass),
		},
		constructor = "FoodModels.beerGlass",
		variant = { drink = "Beer" },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.beerGlass),
		stages = sipStages("BeerGlass"),
	})
	item("beer_glass_somaek", {
		select = { select_(RECIPE.BeerGlass, { [A.FoodItem] = FoodModels.DRINK.Somaek }) },
		constructor = "FoodModels.beerGlass",
		variant = { drink = FoodModels.DRINK.Somaek },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.beerGlass, { drink = FoodModels.DRINK.Somaek }),
		stages = sipStages("BeerGlass"),
	})
	item("soju_bottle", {
		select = { select_(RECIPE.SojuBottle) },
		constructor = "FoodModels.sojuBottle",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.sojuBottle, { seed = 1 }),
		stages = shotStages("SojuBottle"),
	})
	item("brown_bottle", {
		select = { select_(RECIPE.BrownBottle) },
		constructor = "FoodModels.brownBottle",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.brownBottle, { seed = 1 }),
		stages = shotStages("BrownBottle"),
	})
	item("water_bottle", {
		select = { select_(RECIPE.WaterBottle) },
		constructor = "FoodModels.waterBottle",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.waterBottle),
		stages = shotStages(Pour.WaterBottle),
	})
	-- the drinks' own vessels (brief 72 item 18; Kit.Food.Table.Vessel, FoodDrinks): one item per vessel and per drink it
	-- holds whose look differs, emitted only where the recipes exist (a checkout without them dumps the items above alone).
	-- A vessel's drinks are the DrinkLay entries that lay it as their Glass or Bottle; the one whose liquid finish is the
	-- vessel's own (Kit.Food.Models' block Liquid.Finish) is the default drink: it is the vessel's id and also takes an entry
	-- of any other FoodItem (FoodDrinks.liquidFinish falls back to the vessel's finish), as the beer glass does. Another
	-- drink is `<vessel>_<drink>`, selected by its FoodItem. A kettle and a teapot step per shot (Pour.BottleShots), the
	-- rest per sip. Their parts are the model blocks' (a Body or Bowl, the Liquid with RelCF and FullH, Ice, a GlowStick).
	local VESSEL = T.Vessel
	if VESSEL ~= nil then
		-- each vessel's FoodModels constructor and Kit.Food.Models block, written once
		local VESSEL_KIND = {
			[VESSEL.HighballGlass] = { constructor = "highballGlass", block = "Highball" },
			[VESSEL.TallGlass] = { constructor = "tallGlass", block = "Tall" },
			[VESSEL.RocksGlass] = { constructor = "rocksGlass", block = "Rocks" },
			[VESSEL.Coupe] = { constructor = "coupe", block = "Coupe" },
			[VESSEL.StemGlass] = { constructor = "stemGlass", block = "Stem" },
			[VESSEL.BrassBowl] = { constructor = "brassBowl", block = "Bowl" },
			[VESSEL.TeaCup] = { constructor = "teaCup", block = "Cup" },
			[VESSEL.BrassKettle] = { constructor = "brassKettle", block = "Kettle" },
			[VESSEL.Teapot] = { constructor = "teapot", block = "Teapot" },
		}
		local drinksOf, bottles = {}, {}
		for _, drink in sortedKeys(T.DrinkLay) do
			local lay = T.DrinkLay[drink]
			for _, bottle in lay.Bottles or { lay.Bottle } do
				bottles[bottle] = true
			end
			for _, recipe in { lay.Glass, lay.Bottle } do
				if VESSEL_KIND[recipe] ~= nil then
					drinksOf[recipe] = drinksOf[recipe] or {}
					table.insert(drinksOf[recipe], drink)
				end
			end
		end
		for _, name in sortedKeys(VESSEL) do
			local recipe = VESSEL[name]
			local kind = assert(VESSEL_KIND[recipe], "dump: no constructor for the vessel " .. recipe)
			local own = assert(V[kind.block], "dump: no Kit.Food.Models." .. kind.block).Liquid.Finish
			local drinks = assert(drinksOf[recipe], "dump: no drink lays the vessel " .. recipe)
			assert(table.find(drinks, own) ~= nil, "dump: no drink of " .. recipe .. " holds its own finish " .. own)
			local construct = assert(FoodModels[kind.constructor], "dump: FoodModels has no " .. kind.constructor)
			for _, drink in drinks do
				local isOwn = drink == own
				local selectors
				if #drinks == 1 then
					selectors = { select_(recipe) }
				elseif isOwn then
					selectors = {
						select_(recipe, { [A.FoodItem] = drink }),
						select_(recipe, {}, { A.FoodItem }),
						select_(recipe),
					}
				else
					selectors = { select_(recipe, { [A.FoodItem] = drink }) }
				end
				item(snake(recipe) .. (if isOwn then "" else "_" .. snake(drink)), {
					select = selectors,
					constructor = "FoodModels." .. kind.constructor,
					variant = { drink = drink },
					held = false,
					levelShown = true,
					build = atOrigin(construct, { drink = drink }),
					stages = if bottles[recipe] then shotStages(recipe) else sipStages(recipe),
				})
			end
		end
	end
	item("spill", {
		select = { select_(RECIPE.Spill) },
		constructor = "FoodModels.spill",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.spill, { seed = 1 }),
		stages = single("full"),
	})

	-- devices and the place setting
	item("tray", {
		select = { select_(MESH_RECIPE.Tray) },
		constructor = "FoodModels.tray",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.tray, { seed = 1 }),
		stages = single("full"),
	})
	item("tablet", {
		select = { select_(MESH_RECIPE.Tablet) },
		constructor = "FoodModels.tablet",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.tablet),
		stages = single("full"),
	})
	item("gift_card", {
		select = { select_(RECIPE.GiftCard), select_(RECIPE.KitchenCard) },
		constructor = "FoodModels.giftCard",
		variant = { name = "GUEST" },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.giftCard, "GUEST"),
		stages = single("full"),
	})
	local SettingModels = food_("SettingModels")
	item("setting_utensils", {
		select = { select_(RECIPE.Utensils) },
		constructor = "SettingModels.utensils",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(SettingModels.utensils),
		stages = single("full"),
	})
	item("setting_dish", {
		select = { select_(RECIPE.Dish) },
		constructor = "SettingModels.dish",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(SettingModels.dish, 1),
		stages = single("full"),
	})
	item("setting_tools", {
		select = { select_(RECIPE.ToolRest) },
		constructor = "SettingModels.tools",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(SettingModels.tools),
		stages = single("full"),
	})
	item("setting_basket", {
		select = { select_(RECIPE.Basket) },
		constructor = "SettingModels.basket",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(SettingModels.basket, 1),
		stages = single("full"),
	})
	-- the seated tools' held models (brief 74 item 38): the house pair and the scissors HeldTools holds, as the
	-- mesh switch dresses them, built by HeldTools' house constructors at the origin (SettingModels.chopsticks and
	-- .scissors in CFrame.identity, HeldTools.house's frame); HeldTools scales the dressed pair and moves its pivot
	-- for the Tool after that, so those are not dumped. Selected by Kit.Food.SeatTools.Mesh's recipe, no attributes
	local HELD_MESH = Kit.Food.SeatTools.Mesh
	local function heldTool(id: string, recipe: string, constructor: string, make)
		item(id, {
			select = { select_(recipe) },
			constructor = constructor,
			variant = {},
			held = false,
			levelShown = true,
			build = function(parent)
				return { model = make(parent, CFrame.identity) }
			end,
			stages = single("full"),
		})
	end
	heldTool("held_chopsticks", HELD_MESH.Chopsticks, "SettingModels.chopsticks", SettingModels.chopsticks)
	heldTool("held_scissors", HELD_MESH.Scissors, "SettingModels.scissors", SettingModels.scissors)
	-- the empty setting's Edit-time props (Build/Props), standing at the world origin. The plate and the banchan dishes
	-- are selectors of the plate and banchan items, so they are not here
	local function propItem(id: string, constructor: string, variant, make)
		item(id, {
			select = { select_(id) },
			constructor = constructor,
			variant = variant,
			held = false,
			levelShown = true,
			build = function(parent)
				local m = Instance.new("Model")
				m.Name = id
				m.Parent = parent
				m.WorldPivot = CFrame.new(Kit.world(0, 0, 0))
				make(m)
				return { model = m }
			end,
			stages = single("full"),
		})
	end
	propItem(PROP.Chopsticks, "Props.chopsticks", {}, function(m)
		Props.chopsticks(m, 0, 0, 0, 0)
	end)
	propItem(PROP.Tumbler, "Props.tumbler", {}, function(m)
		Props.tumbler(m, 0, 0, 0)
	end)
	propItem(PROP.UtensilBox, "Props.utensilBox", {}, function(m)
		Props.utensilBox(m, 0, 0, 0, 0)
	end)
	propItem(PROP.ChopstickRest, "Props.chopstickRest", {}, function(m)
		Props.chopstickRest(m, 0, 0, 0, 0)
	end)
	propItem(PROP.BottleSoju, "Props.bottle", { glass = "SojuGlass" }, function(m)
		Props.bottle(m, 0, 0, 0, Palette.SojuGlass)
	end)
	propItem(PROP.BottleBrown, "Props.bottle", { glass = "BrownGlass" }, function(m)
		Props.bottle(m, 0, 0, 0, Palette.BrownGlass)
	end)

	-- ---------------------------------------------------------------- build every stage
	local out, counts = {}, { items = 0, stages = 0, pieces = 0 }
	for _, def in items do
		local stages, models, other = arr({}), {}, arr({})
		for index, s in def.stages do
			local pieces, hidden, box = arr({}), 0, nil
			if not s.gone then
				local built = def.build(new("Model"))
				if s.apply ~= nil then
					s.apply(built)
				end
				local readModels, readOther
				pieces, readModels, readOther, hidden = read(built.model)
				if index == 1 then
					models, other = readModels, readOther
				end
				box = boxOf(pieces)
			end
			counts.pieces += #pieces
			table.insert(
				stages,
				{ name = s.name, value = s.value, driver = s.driver, box = box, hidden = hidden, pieces = pieces }
			)
		end
		counts.items += 1
		counts.stages += #stages
		out[def.id] = {
			recipe = def.recipe,
			select = def.select,
			variant = def.variant,
			constructor = def.constructor,
			held = def.held,
			levelShown = def.levelShown,
			class = def.class,
			models = models,
			other = other,
			stages = stages,
		}
		print(string.format("item %-28s %2d stages, %3d parts in the first", def.id, #stages, #stages[1].pieces))
	end

	-- ---------------------------------------------------------------- the cooking ramp and Kit's values
	local ramp = FoodModels.tones()
	local classes = {}
	for class, byStage in ramp.Classes do
		classes[class] = {}
		for stageName, entry in byStage do
			classes[class][stageName] = { rgb = rgb(entry.Color), material = entry.Material }
		end
	end
	local stageNames = arr({})
	for i, name in V.Stages do
		stageNames[i] = name
	end
	local tones = {
		classes = classes,
		stages = stageNames,
		Fat = { rgb = rgb(ramp.Fat.Color), material = ramp.Fat.Material },
		MarbleMix = ramp.MarbleMix,
		FatPull = ramp.FatPull,
		Sear = {
			rgb = rgb(ramp.Sear.Color),
			material = ramp.Sear.Material,
			Mix = ramp.Sear.Mix,
			From = ramp.Sear.From,
			To = ramp.Sear.To,
		},
		Glaze = { rgb = rgb(ramp.Glaze.Color), material = ramp.Glaze.Material, Mix = ramp.Glaze.Mix },
	}
	local values = {
		Models = plain(V, 0, {}),
		Eat = plain(Eat, 0, {}),
		Pour = plain(Pour, 0, {}),
		Stew = plain(Kit.Food.Stew, 0, {}),
		GrillStrip = plain(Kit.Food.Grill.Strip, 0, {}),
		Table = plain(T, 0, {}),
	}

	assert(#WARNINGS == 0, "dump: the constructors warned:\n" .. table.concat(WARNINGS, "\n"))
	local text = {}
	encode({ items = out, finishes = finishes, tones = tones, values = values, meta = { counts = counts } }, text)
	print("TABLEMESHES_JSON " .. table.concat(text))
end
