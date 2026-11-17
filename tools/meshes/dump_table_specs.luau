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
-- Output: { items = { [item id] = { recipe, variant, constructor, held, levelShown, class?, models, other, stages = {
--   { name, value, driver, box?, hidden, pieces = { { name, path, class, shape, size, cf, finish, resolved, attrs } } }
--   } } }, finishes, tones, values, meta }. Frame: studs, relative to the item's WorldPivot (the foot centre), Roblox
-- axes (x right, y up, z back). `path` is the array of nested Model names from the item's root; `models` holds each
-- nested Model's pivot by its path joined with "/". A part hidden at a stage (Transparency 1: setLevel's bands, an
-- empty glass's liquid, a trimmed Piece<i>) is left out of `pieces` and counted in `hidden`. `finish` is the Kit finish
-- name when the part's finish is one Kit names and the part shows it unchanged, else null (a tinted or jittered food
-- part). Stage names are lowercase alphanumerics: a prefix and the count left (p6..p0, s8..s0, fill3..fill0,
-- shots7..shots0, b2..b0, n4..n0) or raw / full; `value` is that count, or the fill fraction. Seeded layouts (piles,
-- flecks, beads, lobes) come from the mock's Random, so they are representative, not the in-game ones.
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
	local finishes = {}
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
	local items = {} -- the item defs in the order built
	local function item(id: string, def)
		def.id = id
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
				table.insert(comboList, { key = key, cut = cutKind, class = class })
			end
		end
	end
	table.sort(comboList, function(a, b)
		return a.key < b.key
	end)
	for _, c in comboList do
		local opts = { class = c.class, seed = 1 }
		item("meat_" .. c.key, {
			recipe = "MeatPlate piece / grill slab",
			constructor = "FoodModels.meat",
			class = c.class,
			variant = { cut = c.cut, class = c.class, seed = 1 },
			held = false,
			levelShown = true,
			build = atOrigin(FoodModels.meat, c.cut, opts),
			stages = single("raw"),
		})
		item("piece_" .. c.key, {
			recipe = "Piece",
			constructor = "FoodModels.meat",
			class = c.class,
			variant = { cut = c.cut, class = c.class, seed = 1 },
			held = true,
			levelShown = true,
			build = atOrigin(FoodModels.meat, c.cut, { class = c.class, seed = 1, name = "Piece" }),
			stages = biteStages(Hand.ITEM.Piece),
		})
		item("meat_plate_" .. c.key, {
			recipe = "MeatPlate",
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
		recipe = "MushroomPlate",
		constructor = "FoodModels.mushroomPlate",
		variant = { pieces = V.Mushroom.Count },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.mushroomPlate),
		stages = pieceStages(V.Mushroom.Count),
	})
	item("mushroom_slice", {
		recipe = "Side",
		constructor = "FoodModels.mushroom",
		variant = { grill = "Mushroom" },
		held = true,
		levelShown = true,
		build = atOrigin(FoodModels.mushroom, FoodModels.NAME.Side),
		stages = biteStages(Hand.ITEM.Side),
	})

	-- dishes
	item("plate", {
		recipe = "Plate",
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
			item("plated_" .. snake(key), {
				recipe = "Plate with FoodItem",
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
		item("banchan_" .. kind, {
			recipe = "Banchan",
			constructor = "FoodModels.banchan",
			variant = { food = i, finish = nameOf[banchan], kind = kind, seed = i },
			held = false,
			levelShown = true,
			build = atOrigin(FoodModels.banchan, banchan, { seed = i }),
			stages = dishStages("Banchan"),
		})
	end
	item("garlic_dish", {
		recipe = "GarlicDish",
		constructor = "FoodModels.garlicDish",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.garlicDish, { seed = 1 }),
		stages = dishStages("Side"),
	})
	item("scrap_dish", {
		recipe = "ScrapDish",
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
				recipe = "StewPot",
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
		recipe = "Leaf",
		constructor = "FoodModels.lettuceLeaf",
		variant = { seed = 1 },
		held = true,
		levelShown = true,
		build = atOrigin(FoodModels.lettuceLeaf, { seed = 1 }),
		stages = biteStages(Hand.ITEM.Leaf),
	})
	item("lettuce_wrap", {
		recipe = "Wrap",
		constructor = "FoodModels.lettuceLeaf",
		variant = { wrap = true, seed = 1 },
		held = true,
		levelShown = true,
		build = atOrigin(FoodModels.lettuceLeaf, { wrap = true, seed = 1 }),
		stages = biteStages(Hand.ITEM.Wrap),
	})
	do
		local covered = {}
		for i, banchan in Kit.Finish.Banchan do
			local kind = V.Banchan.Kind[banchan]
			covered[kind] = true
			item("morsel_" .. kind, {
				recipe = "Morsel",
				constructor = "FoodModels.morsel",
				variant = { food = i, kind = kind, seed = 1 },
				held = true,
				levelShown = true,
				build = atOrigin(FoodModels.morsel, { food = i, seed = 1 }),
				stages = biteStages(Hand.ITEM.Morsel),
			})
		end
		local kinds, platedKeys = {}, {}
		for kind in V.Pieces do
			table.insert(kinds, kind)
		end
		for key in V.Plated do
			table.insert(platedKeys, key)
		end
		table.sort(kinds)
		table.sort(platedKeys)
		for _, kind in kinds do
			if not covered[kind] then
				local owner = nil
				for _, key in platedKeys do
					if owner == nil and V.Plated[key].Kind == kind then
						owner = key
					end
				end
				if owner ~= nil then
					item("morsel_" .. kind, {
						recipe = "Morsel",
						constructor = "FoodModels.morsel",
						variant = { item = owner, kind = kind, seed = 1 },
						held = true,
						levelShown = true,
						build = atOrigin(FoodModels.morsel, { item = owner, seed = 1 }),
						stages = biteStages(Hand.ITEM.Morsel),
					})
				elseif kind == "garlic" then
					item("side_garlic", {
						recipe = "Side",
						constructor = "FoodModels.side",
						variant = { grill = "Garlic", seed = 1 },
						held = true,
						levelShown = true,
						build = atOrigin(FoodModels.side, T.SideGrillClass.GarlicDish, { seed = 1 }),
						stages = biteStages(Hand.ITEM.Side),
					})
				else
					table.insert(WARNINGS, "dump: no item shows pieces of kind " .. kind)
				end
			end
		end
	end

	-- drinks
	item("soju_glass", {
		recipe = "SojuGlass",
		constructor = "FoodModels.sojuGlass",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.sojuGlass),
		stages = sipStages("SojuGlass"),
	})
	item("beer_glass", {
		recipe = "BeerGlass",
		constructor = "FoodModels.beerGlass",
		variant = { drink = "Beer" },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.beerGlass),
		stages = sipStages("BeerGlass"),
	})
	item("beer_glass_somaek", {
		recipe = "BeerGlass",
		constructor = "FoodModels.beerGlass",
		variant = { drink = FoodModels.DRINK.Somaek },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.beerGlass, { drink = FoodModels.DRINK.Somaek }),
		stages = sipStages("BeerGlass"),
	})
	item("soju_bottle", {
		recipe = "SojuBottle",
		constructor = "FoodModels.sojuBottle",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.sojuBottle, { seed = 1 }),
		stages = shotStages("SojuBottle"),
	})
	item("brown_bottle", {
		recipe = "BrownBottle",
		constructor = "FoodModels.brownBottle",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.brownBottle, { seed = 1 }),
		stages = shotStages("BrownBottle"),
	})
	item("water_bottle", {
		recipe = Pour.WaterBottle,
		constructor = "FoodModels.waterBottle",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.waterBottle),
		stages = shotStages(Pour.WaterBottle),
	})
	item("spill", {
		recipe = Pour.SpillRecipe,
		constructor = "FoodModels.spill",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.spill, { seed = 1 }),
		stages = single("full"),
	})

	-- devices and the place setting
	item("tray", {
		recipe = "tray",
		constructor = "FoodModels.tray",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.tray, { seed = 1 }),
		stages = single("full"),
	})
	item("tablet", {
		recipe = "tablet",
		constructor = "FoodModels.tablet",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.tablet),
		stages = single("full"),
	})
	item("gift_card", {
		recipe = "GiftCard",
		constructor = "FoodModels.giftCard",
		variant = { name = "GUEST" },
		held = false,
		levelShown = true,
		build = atOrigin(FoodModels.giftCard, "GUEST"),
		stages = single("full"),
	})
	local SettingModels = food_("SettingModels")
	item("setting_utensils", {
		recipe = "Utensils",
		constructor = "SettingModels.utensils",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(SettingModels.utensils),
		stages = single("full"),
	})
	item("setting_dish", {
		recipe = "Dish",
		constructor = "SettingModels.dish",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(SettingModels.dish, 1),
		stages = single("full"),
	})
	item("setting_tools", {
		recipe = "ToolRest",
		constructor = "SettingModels.tools",
		variant = {},
		held = false,
		levelShown = true,
		build = atOrigin(SettingModels.tools),
		stages = single("full"),
	})
	item("setting_basket", {
		recipe = "Basket",
		constructor = "SettingModels.basket",
		variant = { seed = 1 },
		held = false,
		levelShown = true,
		build = atOrigin(SettingModels.basket, 1),
		stages = single("full"),
	})
	-- the empty setting's Edit-time props (Build/Props), standing at the world origin
	local function propItem(id: string, constructor: string, variant, make)
		item(id, {
			recipe = "Props",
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
	propItem("prop_plate", "Props.plate", {}, function(m)
		Props.plate(m, 0, 0, 0)
	end)
	for i, banchan in Kit.Finish.Banchan do
		propItem(
			"prop_banchan_" .. V.Banchan.Kind[banchan],
			"Props.banchan",
			{ food = i, finish = nameOf[banchan] },
			function(m)
				Props.banchan(m, 0, 0, 0, banchan)
			end
		)
	end
	propItem("prop_chopsticks", "Props.chopsticks", {}, function(m)
		Props.chopsticks(m, 0, 0, 0, 0)
	end)
	propItem("prop_tumbler", "Props.tumbler", {}, function(m)
		Props.tumbler(m, 0, 0, 0)
	end)
	propItem("prop_bottle_soju", "Props.bottle", { glass = "SojuGlass" }, function(m)
		Props.bottle(m, 0, 0, 0, Palette.SojuGlass)
	end)
	propItem("prop_bottle_brown", "Props.bottle", { glass = "BrownGlass" }, function(m)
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
		Table = plain(T, 0, {}),
	}

	assert(#WARNINGS == 0, "dump: the constructors warned:\n" .. table.concat(WARNINGS, "\n"))
	local text = {}
	encode({ items = out, finishes = finishes, tones = tones, values = values, meta = { counts = counts } }, text)
	print("TABLEMESHES_JSON " .. table.concat(text))
end
