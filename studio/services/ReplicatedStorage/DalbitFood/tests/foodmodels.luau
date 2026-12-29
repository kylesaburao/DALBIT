-- Offline build of every food model (ReplicatedStorage.DalbitFood.FoodModels and the modules it composes) on
-- build_mock_test's Roblox mock. Not runnable alone: the driver
-- studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.py appends it to the mock (build_mock_test.luau up to
-- its build) with build_mock_test.py's sources.
-- It builds each constructor, prints each model's part count and signature (every part's name, size, place, colour,
-- material and transparency, rounded), and checks: the facade re-exports every composed module's function (a framed
-- constructor by FoodModels.builderOf), and a framed constructor leaves its builder's model unmoved at identity
-- and places it on the Building otherwise; each model has parts, every one decor (anchored, no collision, touch or
-- shadow); the glasses' and bottles' Liquid fills and empties (setFill); the banchan's levels hide and show (setLevel);
-- every footprint kind gives a positive radius; the tablet's Screen lies on its slab, its Top the landscape lit face,
-- and the screen's drawing (TabletLayout.topFace) follows its long side with Kit.Food.Tablet.FrameInset all round.
-- Prints "ALL PASS" or the failures; errors on a failure.

local failures = {}
local function check(ok: boolean, label: string)
	print(string.format("  %s  %s", if ok then "PASS" else "FAIL", label))
	if not ok then
		table.insert(failures, label)
	end
end

-- ReplicatedStorage.DalbitShared (the client's Kit, BuildingFrame, which TableItems requires, and Build) and
-- ReplicatedStorage.DalbitFood (every DalbitFood source the driver passed), as the tablet facing check sets them up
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
-- ReplicatedStorage.DalbitProfile's session cache and DalbitShared's SayOnce (FoodMeshModels requires them); the mesh
-- templates' folder is not there, so every recipe here builds its parts version (the mesh section below has its own)
local PROFILE_CACHE = "../services/ReplicatedStorage/DalbitProfile/ProfileMeshCache.luau"
local SAY_ONCE = "../services/ReplicatedStorage/DalbitShared/SayOnce.luau"
local profile = new("Folder")
profile.Name = "DalbitProfile"
profile.Parent = rs
module("ProfileMeshCache", PROFILE_CACHE, profile)
module("SayOnce", SAY_ONCE, shared)
-- the server's clock FoodMeshModels' stage context reads (a fixed time: no pot simmers here)
function methods.GetServerTimeNow()
	return 0
end
local foodModules = {}
for path in SOURCES do
	local base = string.match(path, "^%.%./services/ReplicatedStorage/DalbitFood/(%w+)%.luau$")
	if base ~= nil then
		foodModules[base] = module(base, path, food)
	end
end
local requireFood = requireModule -- the mock's module loader
local FoodModels = requireFood(foodModules.FoodModels)
local KitM = requireModule(methods.FindFirstChild(kit, "Kit"))
local V = KitM.Food.Models

-- ---------------------------------------------------------------- signatures
local function r4(n: number): string
	return string.format("%.4f", n)
end
local function v3(v): string
	return r4(v.X) .. "," .. r4(v.Y) .. "," .. r4(v.Z)
end
local function partsOf(model)
	local out = {}
	for _, d in methods.GetDescendants(model) do
		if BASEPART[d.ClassName] then
			table.insert(out, d)
		end
	end
	return out
end
-- one line per part, sorted, hashed: equal signatures mean the same parts in the same places and finishes
local function signature(model): (number, string)
	local lines = {}
	for _, p in partsOf(model) do
		local c = p.Color
		local colour = if type(c) == "table" and c.R ~= nil then r4(c.R) .. "," .. r4(c.G) .. "," .. r4(c.B) else ""
		table.insert(lines, table.concat({ p.Name, v3(p.Size), v3(p.CFrame.Position), colour, tostring(p.Material),
			r4(p.Transparency or 0), tostring(p.Shape) }, "|"))
	end
	table.sort(lines)
	local h1, h2 = 5381, 52711
	for _, line in lines do
		for i = 1, #line do
			local b = string.byte(line, i)
			h1 = (h1 * 33 + b) % 4294967296
			h2 = (h2 * 31 + b) % 4294967291
		end
	end
	return #lines, string.format("%08x%08x", h1, h2)
end

local built = {}
local function record(label: string, model)
	local n, sig = signature(model)
	print(string.format("  MODEL %-26s %4d parts  %s", label, n, sig))
	built[label] = { model = model, n = n }
	check(n > 0, label .. ": has parts")
	local decor = true
	for _, p in partsOf(model) do
		if p.Anchored ~= true or p.CanCollide ~= false or p.CanTouch ~= false or p.CastShadow ~= false then
			decor = false
		end
	end
	check(decor, label .. ": every part is decor (anchored, no collision, touch or shadow)")
	return model
end
local function try(label: string, fn: () -> any)
	local ok, res = xpcall(fn, debug.traceback)
	check(ok, label .. ": builds")
	if not ok then
		print(res)
		return nil
	end
	return res
end

local parent = new("Model")
local function build1(label: string, fn: () -> any)
	local res = try(label, fn)
	if res ~= nil then
		record(label, res.model)
	end
	return res
end

-- ---------------------------------------------------------------- the facade
-- FoodDishes' functions for the modules that compose it (FoodSides), not the facade's
local COMPOSING = { bowl = true, pile = true, piece = true, definePiece = true }
for _, mod in { "FoodMeat", "FoodDishes", "FoodDrinks", "FoodPot", "FoodDevices", "FoodSides" } do
	check(foodModules[mod] ~= nil, mod .. ": a source beside FoodModels")
	local m = if foodModules[mod] ~= nil then requireModule(foodModules[mod]) else {}
	local missing = {}
	for name, fn in m do
		if type(fn) == "function" and FoodModels.builderOf(FoodModels[name]) ~= fn and COMPOSING[name] == nil then
			table.insert(missing, name)
		end
	end
	table.sort(missing)
	check(#missing == 0, "FoodModels re-exports every function of " .. mod .. (if #missing > 0 then
		" (missing " .. table.concat(missing, ", ") .. ")" else ""))
end

-- The site frame exercises the identity path. On the Building, the same plate belongs on the table entry's pivot.
do
	local x, y, z, yaw = 12.5, -40.25, 3, 30
	local function plate(make)
		return make(new("Model"), x, y, z, yaw).model
	end
	local direct = plate(requireFood(foodModules.FoodDishes).plate)
	local building = KitM.Building
	KitM.Building = KitM.Site
	local identity = plate(FoodModels.plate)
	KitM.Building = building
	local n1, sig1 = signature(identity)
	local n2, sig2 = signature(direct)
	check(n1 > 0 and n1 == n2 and sig1 == sig2, "at the identity frame a framed constructor's model is unmoved")

	local pivot = requireFood(foodModules.TableItems).pivot(x, y, z, yaw)
	direct:PivotTo(pivot)
	local placed = plate(FoodModels.plate)
	local n3, sig3 = signature(placed)
	local _, expected = signature(direct)
	check(
		n3 == n2 and sig3 == expected and v3(placed:GetPivot().XVector) == v3(pivot.XVector),
		"on the Building the framed plate matches its table entry's position and yaw"
	)
end

-- ---------------------------------------------------------------- the existing models
build1("meat thin", function() return FoodModels.meat(parent, 0, 0, 0, 0, "thin", { seed = 3 }) end)
build1("meat thick glazed", function() return FoodModels.meat(parent, 1, 2, 0, 30, "thick", { seed = 4, glaze = true }) end)
local slab = try("slab", function() return FoodModels.slab(parent, "Slab", "thick", nil, CFrame.new(0, 1, 0)) end)
check(slab ~= nil and slab.Name == "Slab", "slab: one Part named as asked")
-- a cut bite is its share of the cut's length long, slab and meat (brief 73)
do
	local share = 1 / V.Cuts.thick.Segments
	local bite = try("slab share", function() return FoodModels.slab(parent, "Bite", "thick", nil, CFrame.new(0, 1, 0), share) end)
	check(bite ~= nil and slab ~= nil and math.abs(bite.Size.X - slab.Size.X * share) < 1e-9, "slab: a share of the cut's length long")
	check(bite ~= nil and slab ~= nil and bite.Size.Z == slab.Size.Z, "slab: the cut's width at any share")
	check(FoodModels.slabLength("thick", nil) == V.Cuts.thick.L, "slabLength: the whole cut with no share")
	local whole = try("meat whole", function() return FoodModels.meat(parent, 0, 0, 0, 0, "thick", { seed = 3 }) end)
	local piece = try("meat share", function() return FoodModels.meat(parent, 0, 0, 0, 0, "thick", { seed = 3, share = share }) end)
	check(whole ~= nil and piece ~= nil and #partsOf(piece.model) < #partsOf(whole.model), "meat: a bite has fewer segments than the whole cut")
end
build1("plate", function() return FoodModels.plate(parent, 0, 0, 0, 0) end)
build1("meatPlate thin 4", function() return FoodModels.meatPlate(parent, 0, 0, 0, 15, "thin", 4, { seed = 2 }) end)
for i, finish in KitM.Finish.Banchan do
	local res = build1("banchan " .. i, function() return FoodModels.banchan(parent, 0, 0, 0, 0, finish, { seed = i }) end)
	if res ~= nil then
		local shown = function()
			local n = 0
			for _, p in partsOf(res.model) do
				if p.Transparency < 1 then
					n += 1
				end
			end
			return n
		end
		local full = shown()
		FoodModels.setLevel(res.model, "half")
		local half = shown()
		FoodModels.setLevel(res.model, "empty")
		local empty = shown()
		FoodModels.setLevel(res.model, "full")
		check(full > half and half > empty and shown() == full, "banchan " .. i .. ": levels hide its food and full brings it back")
		-- a shared dish's portions step its look between the levels (FoodActRules.stepAt's halves for 6 portions over
		-- 4 levels): every step hides more, and the last is empty's
		local levels = KitM.Food.Models.Levels
		local last = full
		for twice = 3, 2 * #levels do
			local at = twice / 2
			FoodModels.setLevel(res.model, levels[math.floor(at)], at)
			local now = shown()
			check(now < last, "banchan " .. i .. ": the step at " .. at .. " hides more")
			last = now
		end
		check(last == empty, "banchan " .. i .. ": the last step is empty")
		FoodModels.setLevel(res.model, "full")
	end
end
local function fills(label: string, res)
	if res == nil then
		return
	end
	local liquid = methods.FindFirstChild(res.model, FoodModels.PART.Liquid)
	check(liquid ~= nil and liquid:GetAttribute(FoodModels.ATTR.FullH) ~= nil, label .. ": a Liquid with its full height")
	if liquid == nil then
		return
	end
	FoodModels.setFill(res.model, 0)
	local empty = liquid.Transparency == 1
	FoodModels.setFill(res.model, 0.5)
	local half = liquid.Size.X
	FoodModels.setFill(res.model, 1)
	check(empty and liquid.Transparency == 0 and math.abs(half * 2 - liquid.Size.X) < 1e-6,
		label .. ": setFill empties it and fills it in proportion")
end
fills("sojuGlass", build1("sojuGlass", function() return FoodModels.sojuGlass(parent, 0, 0, 0, 0) end))
fills("beerGlass", build1("beerGlass", function() return FoodModels.beerGlass(parent, 0, 0, 0, 0, { fill = 1 }) end))
fills("sojuBottle", build1("sojuBottle", function() return FoodModels.sojuBottle(parent, 0, 0, 0, 0, { seed = 5 }) end))
build1("stewPot", function() return FoodModels.stewPot(parent, 0, 0, 0, 0, { seed = 6, steam = false }) end)
build1("tray", function() return FoodModels.tray(parent, 0, 0, 0, 0, { seed = 7 }) end)
local tablet = build1("tablet", function() return FoodModels.tablet(parent, 0, 0, 0, 0) end)
if tablet ~= nil then
	local note = try("note", function() return FoodModels.note(tablet.screen) end)
	if note ~= nil then
		FoodModels.setNote(note, { "ONE", "TWO" })
		check(note.Enabled == true, "setNote: lines turn the note on")
		FoodModels.setNote(note, nil)
		check(note.Enabled == false, "setNote: nil turns it off")
	end
	-- the screen lies on the slab's face (the same up), its lit face its Top (its thin axis Y) and landscape (X its
	-- long side); TabletDraw's layout (TabletLayout.topFace, at the screen's pixels per stud) lies on that face, along
	-- its long side, its frame the face less Kit.Food.Tablet.FrameInset on every side
	local sz = tablet.screen.Size
	local up, slabUp = tablet.screen.CFrame.UpVector, tablet.tablet.CFrame.UpVector
	check((up - slabUp).Magnitude < 1e-9, "tablet: the Screen lies on the slab's face")
	check(sz.Y < sz.Z and sz.Z < sz.X, "tablet: the Screen's Top is its lit face, landscape along its X")
	local TabletLayout = requireFood(foodModules.TabletLayout)
	local Dp = KitM.Display
	local S = TabletLayout.sizes(KitM.Food.Tablet, Dp, Dp.IconLarge)
	local pps = TabletLayout.pixelsPerStud(sz.X, sz.Z, S, Dp.RowActionWidth)
	local w, h = sz.X * pps, sz.Z * pps
	local face = TabletLayout.topFace(w, h)
	local frame = TabletLayout.place({}, w, h, S).frame
	local x0, z0 = TabletLayout.toFace(face, frame.x, frame.y)
	local x1, z1 = TabletLayout.toFace(face, frame.x + frame.w, frame.y + frame.h)
	local inset = S.frameInset / pps
	local function near(a: number, b: number): boolean
		return math.abs(a - b) < 1e-9
	end
	check(near(face.canvasW, sz.Z * pps) and near(face.canvasH, sz.X * pps), "tablet: the Top face's canvas is Z by X")
	local alongX = near(x0 / pps, inset - sz.X / 2) and near(x1 / pps, sz.X / 2 - inset)
	local alongZ = near(z0 / pps, inset - sz.Z / 2) and near(z1 / pps, sz.Z / 2 - inset)
	check(alongX and alongZ, "tablet: the screen's frame lies along its face's X, the face less FrameInset all round")
end

-- ---------------------------------------------------------------- 6b3-F's models (brief 31 F1)
local NAME = FoodModels.NAME
local function partCount(res): number
	return if res ~= nil then #partsOf(res.model) else 0
end
local water = build1("waterBottle", function() return FoodModels.waterBottle(parent, 0, 0, 0, 0) end)
fills("waterBottle", water)
local wb = V.WaterBottle
check(partCount(water) == 5 + wb.ShoulderSteps + #wb.Bands, "waterBottle: base, body, water, shoulder steps, neck, cap, bands")
local empty = try("beerGlass empty", function() return FoodModels.beerGlass(parent, 0, 0, 0, 0, { fill = 0 }) end)
check(empty ~= nil and methods.FindFirstChild(empty.model, FoodModels.PART.Liquid).Transparency == 1,
	"beerGlass: fill 0 is an empty glass")
local beer = try("beer", function() return FoodModels.beerGlass(parent, 0, 0, 0, 0) end)
local somaek = try("somaek", function() return FoodModels.beerGlass(parent, 0, 0, 0, 0, { drink = FoodModels.DRINK.Somaek }) end)
if beer ~= nil and somaek ~= nil then
	local b = methods.FindFirstChild(beer.model, FoodModels.PART.Liquid).Color
	local sm = methods.FindFirstChild(somaek.model, FoodModels.PART.Liquid).Color
	check(sm.R + sm.G + sm.B > b.R + b.G + b.B, "beerGlass: somaek is paler than beer")
end
-- ---------------------------------------------------------------- the drinks' vessels (brief 72 item 18)
-- Each vessel builds, fills and empties through setFill, stands no taller than the brown bottle (the tray's clearance),
-- and its drink does not poke through its wall: the Liquid's radius is within every wall part (a disc's radius, a wall
-- block's inner face) that overlaps its height. Ice stands out of the drink and a glow stick only in its own item's glass.
do
	local VESSEL = FoodModels.VESSEL
	local makers = {
		[VESSEL.BrassKettle] = FoodModels.brassKettle, [VESSEL.BrassBowl] = FoodModels.brassBowl,
		[VESSEL.Teapot] = FoodModels.teapot, [VESSEL.TeaCup] = FoodModels.teaCup,
		[VESSEL.HighballGlass] = FoodModels.highballGlass, [VESSEL.Coupe] = FoodModels.coupe,
		[VESSEL.StemGlass] = FoodModels.stemGlass, [VESSEL.TallGlass] = FoodModels.tallGlass,
		[VESSEL.RocksGlass] = FoodModels.rocksGlass,
	}
	local function liquidOf(model)
		for _, p in partsOf(model) do
			if p.Name == FoodModels.PART.Liquid then
				return p
			end
		end
		return nil
	end
	local function radial(p): number
		return math.sqrt(p.Position.X ^ 2 + p.Position.Z ^ 2)
	end
	-- the wall parts of a vessel that overlap the drink's height must be wider than the drink
	local function drinkInside(model, liquid): string?
		local r, lo, hi = liquid.Size.Y / 2, liquid.Position.Y - liquid.Size.X / 2, liquid.Position.Y + liquid.Size.X / 2
		for _, p in partsOf(model) do
			if p.Name == "Body" or p.Name == "Bowl" then
				local isDisc = p.Shape == Enum.PartType.Cylinder
				local pLo, pHi = p.Position.Y - (if isDisc then p.Size.X else p.Size.Y) / 2, 0
				pHi = pLo + (if isDisc then p.Size.X else p.Size.Y)
				if pHi > lo + 1e-6 and pLo < hi - 1e-6 then
					local reach = if isDisc then p.Size.Y / 2 else radial(p) - p.Size.X / 2
					if reach < r then
						return string.format("%s reaches %.3f, the drink %.3f", p.Name, reach, r)
					end
				end
			end
		end
		return nil
	end
	for name, make in makers do
		local res = build1(name, function()
			return make(parent, 0, 0, 0, 0, { fill = 1 })
		end)
		fills(name, res)
		if res ~= nil then
			check(res.model.Name == name, name .. ": the model is named by its recipe")
			check(res.z <= V.BrownBottle.H, name .. ": no taller than the brown bottle")
			local liquid = liquidOf(res.model)
			local why = if liquid ~= nil then drinkInside(res.model, liquid) else "no Liquid"
			check(why == nil, name .. ": the drink stays inside its wall" .. (if why ~= nil then " (" .. why .. ")" else ""))
			local reach = FoodModels.footprint(name)
			check(reach > 0, name .. ": has a footprint")
			-- a pourer is swigged by its pours, not sipped
			local pourer = name == VESSEL.BrassKettle or name == VESSEL.Teapot
			check(pourer or KitM.Food.Eat.Sips[name] ~= nil, name .. ": has its own Kit.Food.Eat.Sips entry")
		end
	end
	check(KitM.Food.Pour.BottleShots[VESSEL.BrassKettle] ~= nil and KitM.Food.Pour.BottleShots[VESSEL.Teapot] ~= nil,
		"the kettle and the teapot pour a set number of shots")
	check(KitM.Food.Pour.GlassShots[VESSEL.BrassBowl] ~= nil, "a bowl draws its own shots from the kettle")
	-- ice stands out of the drink: some ice part's top (its centre and half its thinnest side) is above the drink's top at full
	local function iceOut(make, opts): boolean
		local res = make(parent, 0, 0, 0, 0, opts)
		local liquid = liquidOf(res.model)
		local top = liquid.Position.Y + liquid.Size.X / 2
		for _, p in partsOf(res.model) do
			if p.Name == "Ice" then
				if p.Position.Y + math.min(p.Size.X, p.Size.Y, p.Size.Z) / 2 > top then
					return true
				end
			end
		end
		return false
	end
	check(iceOut(FoodModels.highballGlass, nil), "highballGlass: its top ice stands out of the drink")
	check(iceOut(FoodModels.tallGlass, nil), "tallGlass: its crescent of ice stands out of the drink")
	check(iceOut(FoodModels.rocksGlass, nil), "rocksGlass: its big cube stands out of the drink")
	-- the glow stick is the LIGHTSTICK SODA's alone
	local function sticks(item: string?): number
		local res = FoodModels.tallGlass(parent, 0, 0, 0, 0, { drink = item })
		local n = 0
		for _, p in partsOf(res.model) do
			n += if p.Name == "GlowStick" then 1 else 0
		end
		return n
	end
	check(sticks(V.Tall.Stick.Item) == 1 and sticks("Moonwater") == 0, "tallGlass: a glow stick in the lightstick soda only")
	-- two drinks in one vessel look different: its liquid's colour follows the item held
	local function colour(make, item: string)
		return liquidOf(make(parent, 0, 0, 0, 0, { drink = item }).model).Color
	end
	local pairsInOne = {
		{ FoodModels.coupe, "Eclipse", "Gramophone" }, { FoodModels.highballGlass, "FullMoon", "BlueHour" },
		{ FoodModels.tallGlass, "Moonwater", "LightstickSoda" },
		{ FoodModels.rocksGlass, "UmbraOldFashioned", "OxbloodNegroni" },
		{ FoodModels.rocksGlass, "UmbraOldFashioned", "WalnutSmoke" },
	}
	for _, pair in pairsInOne do
		local a, b = colour(pair[1], pair[2]), colour(pair[1], pair[3])
		check(r4(a.R) .. r4(a.G) .. r4(a.B) ~= r4(b.R) .. r4(b.G) .. r4(b.B),
			pair[2] .. " and " .. pair[3] .. " share a vessel but not a colour")
	end
end

local garlic = build1(NAME.GarlicDish, function() return FoodModels.garlicDish(parent, 0, 0, 0, 0, { seed = 2 }) end)
if garlic ~= nil then
	check(garlic.model.Name == NAME.GarlicDish, "garlicDish: named by FoodModels.NAME")
	local food = 0
	for _, p in partsOf(garlic.model) do
		food += if p:GetAttribute(FoodModels.ATTR.Keep) ~= nil then 1 else 0
	end
	local c = V.Pile.Counts.garlic
	-- each slice is two parts (its disc and its core), plus the lining and the smear
	check(food == 2 * (c.Mound + c.Layer + c.Little) + 2, "garlicDish: every slice and its core carry a level")
end
local scrap = build1(NAME.ScrapDish, function() return FoodModels.scrapDish(parent, 0, 0, 0, 0) end)
check(partCount(scrap) == 2 + 2 * V.ScrapDish.WallN, "scrapDish: foot, floor, wall and lip blocks")
local mushroom = build1(NAME.MushroomPlate, function() return FoodModels.mushroomPlate(parent, 0, 0, 0, 20) end)
if mushroom ~= nil then
	local mv = V.Mushroom
	local slices = 0
	for i = 1, mv.Count do
		slices += if methods.FindFirstChild(mushroom.model, FoodModels.PART.Piece .. i) ~= nil then 1 else 0
	end
	check(slices == mv.Count and #mushroom.pieces == mv.Count, "mushroomPlate: " .. mv.Count .. " slices, Piece1..")
	check(partCount(mushroom) == 2 + mv.Count * (2 + 2 * mv.Scores), "mushroomPlate: slab, inset and each slice's parts")
end
local leaf = build1(NAME.Leaf, function() return FoodModels.lettuceLeaf(parent, 0, 0, 0, 0, { seed = 3 }) end)
check(partCount(leaf) == 2 + 2 * V.Leaf.Lobes, "lettuceLeaf: blade, rib and lobes")
local wrap = build1(NAME.Wrap, function() return FoodModels.lettuceLeaf(parent, 0, 0, 0, 0, { wrap = true }) end)
check(partCount(wrap) == V.Leaf.Wrap.Sides + 2 and wrap.model.Name == NAME.Wrap, "lettuceLeaf wrap: the roll, its fill and rib")
local stand = build1("tabletStand", function() return FoodModels.tabletStand(parent, 0, 0, 0, 0) end)
if stand ~= nil then
	local ts = V.TabletStand
	check(partCount(stand) == 3 and math.abs(stand.z - (ts.BaseT + ts.PostH + ts.TopT)) < 1e-9, "tabletStand: three brass parts, its top at .z")
	local t = FoodModels.tablet(stand.model, 0, 0, stand.z, 0)
	check(t ~= nil, "tabletStand: a tablet stands on its top")
end
for key in V.Plated do
	build1("plated " .. key, function() return FoodModels.plated(parent, 0, 0, 0, 0, key, { seed = 1 }) end)
end
-- the brown bottle a beer order brings and a spill's puddle (brief 31 6b3-F; brief 22 item 43)
local brown = build1("brownBottle", function() return FoodModels.brownBottle(parent, 0, 0, 0, 0, { seed = 4 }) end)
fills("brownBottle", brown)
if brown ~= nil then
	local bv = V.BrownBottle
	check(brown.model.Name == "BrownBottle" and #brown.beads == V.Bead.Count + 2 * V.Bead.Drips,
		"brownBottle: named, with its condensation beads and drips")
	local crimps, foil = 0, nil
	for _, p in partsOf(brown.model) do
		crimps += if p.Name == "Crimp" then 1 else 0
		foil = if p.Name == "NeckFoil" then p else foil
	end
	check(crimps == bv.Crimps, "brownBottle: a crown cap of " .. bv.Crimps .. " crimps")
	-- the foil wraps the neck: wider than the neck's top, narrower than the body
	local foilR = if foil ~= nil then foil.Size.Y / 2 else 0
	check(foilR > bv.R * bv.NeckR and foilR < bv.R, "brownBottle: the neck foil wraps the neck")
	check(math.abs(brown.z - bv.H) < 1e-9, "brownBottle: its top at .z")
end
local spill = build1("spill", function() return FoodModels.spill(parent, 0, 0, 0, 0, { seed = 5 }) end)
if spill ~= nil then
	local sv = V.Spill
	check(spill.model.Name == KitM.Food.Pour.SpillRecipe and partCount(spill) == sv.Blobs + sv.Drops,
		"spill: named by Kit.Food.Pour.SpillRecipe, its blobs and drops")
	local tops = {}
	for _, p in partsOf(spill.model) do
		if p.Name == "Puddle" then
			tops[r4(p.Position.Y)] = true
		end
	end
	local n = 0
	for _ in tops do
		n += 1
	end
	check(n == sv.Blobs, "spill: no two blobs share a face")
end

-- ---------------------------------------------------------------- item 48: every menu item's delivery shows its food
-- What a delivered tray lays for each item (FoodRules.layPieces, the server's one rule), built by its recipe's full
-- builder (FoodRecipes on TableDetail), must show food: a dish's food carries Keep (setLevel), a drink its Liquid, a meat
-- or mushroom plate its Pieces, a pot its stew. A bare plate is the item 48 gap (hotteok arriving as an empty plate).
do
	local MenuData = requireModule(foodModules.MenuData)
	local TableDetail = requireModule(foodModules.TableDetail)
	local FoodRecipes = requireModule(foodModules.FoodRecipes)
	local FoodRules = assert(loadstring(SOURCES["../services/ServerScriptService/DalbitFood/FoodRules.luau"], "FoodRules"))()
	FoodRecipes.register(TableDetail)
	local T, A = KitM.Food.Table, KitM.Food.Detail.Attr
	local function showsFood(model): boolean
		for _, d in methods.GetDescendants(model) do
			if BASEPART[d.ClassName] and d.Transparency < 1 and (d:GetAttribute(FoodModels.ATTR.Keep) ~= nil
				or d.Name == FoodModels.PART.Liquid or string.find(d.Name, "Stew", 1, true) == 1) then
				return true
			end
			if d.ClassName == "Model" and string.find(d.Name, FoodModels.PART.Piece, 1, true) == 1 then
				return true
			end
		end
		return false
	end
	local gaps = {}
	for _, it in MenuData.items do
		local kitchen = T.KitchenClass[it.class]
		if it.refill ~= true and kitchen ~= nil then
			local tray = { payload = { basket = { [it.key] = 1 } }, items = { [kitchen] = 1 } }
			local pieces = FoodRules.layPieces(tray, MenuData.items, KitM, false, function() return "Thick" end)
			local ok = #pieces > 0
			for _, piece in pieces do
				local def = TableDetail.recipe(piece.recipe)
				local attrs = table.clone(piece.attrs)
				attrs[A.Pivot] = CFrame.new(0, 0, 0)
				local built = if def ~= nil then def.full(new("Model"), attrs) else nil
				ok = ok and built ~= nil and showsFood(built)
			end
			if not ok then
				table.insert(gaps, it.key)
			end
		end
	end
	check(#gaps == 0, "every menu item's delivery shows its food" .. (if #gaps > 0 then " (not: " .. table.concat(gaps, ", ") .. ")" else ""))
	-- a beer order lays the brown bottle and beer glasses (Kit.Food.Table.DrinkLay); soju its soju bottle and shot glasses
	local function laid(key: string): { [string]: number }
		local tray = { payload = { basket = { [key] = 2 } }, items = { Drink = 2 } }
		local out = {}
		for _, piece in FoodRules.layPieces(tray, MenuData.items, KitM, false, function() return "Thick" end) do
			out[piece.recipe] = (out[piece.recipe] or 0) + 1
		end
		return out
	end
	local beerLaid, sojuLaid = laid("Beer"), laid("Soju")
	check(beerLaid.BrownBottle == 1 and beerLaid.BeerGlass == 2 and beerLaid.SojuBottle == nil,
		"Beer lays a brown bottle and two beer glasses")
	check(sojuLaid.SojuBottle == 1 and sojuLaid.SojuGlass == 2, "Soju lays a soju bottle and two shot glasses")
	-- each Somaek bottle pours its own drink (the brown bottle beer, the soju bottle soju); its glasses are somaek
	do
		local tray = { payload = { basket = { Somaek = 2 } }, items = { Drink = 2 } }
		local itemOf: { [string]: { string } } = {}
		for _, piece in FoodRules.layPieces(tray, MenuData.items, KitM, false, function() return "Thick" end) do
			local list = itemOf[piece.recipe] or {}
			itemOf[piece.recipe] = list
			table.insert(list, piece.attrs[A.FoodItem])
		end
		check(#(itemOf.BrownBottle or {}) == 1 and itemOf.BrownBottle[1] == "Beer", "Somaek's brown bottle carries FoodItem Beer")
		check(#(itemOf.SojuBottle or {}) == 1 and itemOf.SojuBottle[1] == "Soju", "Somaek's soju bottle carries FoodItem Soju")
		check(#(itemOf.BeerGlass or {}) == 2 and itemOf.BeerGlass[1] == "Somaek" and itemOf.BeerGlass[2] == "Somaek",
			"Somaek's beer glasses carry FoodItem Somaek")
		local beerOnly = laid("Beer")
		check(beerOnly.BrownBottle == 1, "Beer's own brown bottle still lays")
	end
	-- every drink item comes in its vessel (brief 72 item 18, the user's map; the expected table is this test's own, so a
	-- drink that falls to the soju bottle and shot glass by default, or a vessel moved to another drink, fails here). A
	-- poured drink lays no bottle. Somaek lays a beer and a soju bottle with beer glasses; the champagne tower lays as it did (the tower's coupes are the bars' parts)
	do
		local SOJU = { bottle = "SojuBottle", glass = "SojuGlass" }
		local expected = {
			Soju = SOJU, GrapefruitSoju = SOJU, YujaSoju = SOJU, ChampagneTower = SOJU,
			Beer = { bottle = "BrownBottle", glass = "BeerGlass" },
			Somaek = { bottles = { "BrownBottle", "SojuBottle" }, glass = "BeerGlass" },
			Makgeolli = { bottle = "BrassKettle", glass = "BrassBowl" },
			BarleyTea = { bottle = "Teapot", glass = "TeaCup" },
			FullMoon = { glass = "HighballGlass" }, BlueHour = { glass = "HighballGlass" },
			Eclipse = { glass = "Coupe" }, Gramophone = { glass = "Coupe" },
			Halo = { glass = "StemGlass" },
			Moonwater = { glass = "TallGlass" }, LightstickSoda = { glass = "TallGlass" },
			UmbraOldFashioned = { glass = "RocksGlass" }, OxbloodNegroni = { glass = "RocksGlass" },
			WalnutSmoke = { glass = "RocksGlass" },
		}
		local drinks, wrong = 0, {}
		for _, it in MenuData.items do
			if it.class == "Drink" then
				drinks += 1
				local want = expected[it.key]
				local got = laid(it.key)
				local ok = want ~= nil and got[want.glass] == 2
				if want ~= nil then
					local list = want.bottles or (if want.bottle ~= nil then { want.bottle } else {})
					local bottles = #list * math.ceil(2 / T.GlassesPerBottle)
					for _, name in list do
						ok = ok and got[name] == math.ceil(2 / T.GlassesPerBottle)
					end
					local count = 0
					for _, n in got do
						count += n
					end
					ok = ok and count == 2 + bottles
				end
				if not ok then
					table.insert(wrong, it.key)
				end
			end
		end
		check(drinks > 0 and #wrong == 0, string.format("each of %d drinks lays its own vessel", drinks)
			.. (if #wrong > 0 then " (not: " .. table.concat(wrong, ", ") .. ")" else ""))
		-- every vessel in the map has a recipe that builds near and far, and updates its Fill without a rebuild
		local missing = {}
		for _, name in FoodModels.VESSEL do
			local def = TableDetail.recipe(name)
			if def == nil or def.full == nil or def.simple == nil or def.update == nil then
				table.insert(missing, name)
			end
		end
		check(#missing == 0, "every vessel has a full, a simple and an update recipe"
			.. (if #missing > 0 then " (not: " .. table.concat(missing, ", ") .. ")" else ""))
	end
	-- a spill entry builds near
	local spillDef = TableDetail.recipe(KitM.Food.Pour.SpillRecipe)
	local spilt = if spillDef ~= nil then spillDef.full(new("Model"), { [A.Pivot] = CFrame.new(0, 0, 0) }) else nil
	check(spilt ~= nil, "the Spill recipe builds")
	-- the grill sides lay their own dish, once FoodRules lays by Kit.Food.Table.SideRecipe (item `grill`): each side's
	-- recipe builds and shows its food
	for _, it in MenuData.items do
		if it.grill ~= nil then
			local recipe = T.SideRecipe[it.grill]
			local def = if recipe ~= nil then TableDetail.recipe(recipe) else nil
			local built = if def ~= nil then def.full(new("Model"), { [A.Pivot] = CFrame.new(0, 0, 0), [A.FoodItem] = it.key }) else nil
			check(built ~= nil and showsFood(built), it.key .. ": its side dish (" .. tostring(recipe) .. ") builds with its food")
		end
	end
end

-- ---------------------------------------------------------------- brief 37: what the hand lays draws
-- Every recipe the server lays or reads (EatNames.RECIPE) is defined once FoodRecipes and SettingRecipes register (a
-- laid entry with no recipe holds its spot and draws nothing), and each lay's recipe builds with parts: a banchan
-- morsel, a plated dish's morsel, each grill side's (Kit.Food.Table.SideGrillClass, the kimchi with its banchan Food)
-- and a wrap.
do
	local TableDetail = requireModule(foodModules.TableDetail)
	requireModule(foodModules.FoodRecipes).register(TableDetail)
	requireModule(foodModules.SettingRecipes).register(TableDetail)
	local EatNames = assert(loadstring(SOURCES["../services/ServerScriptService/DalbitFood/EatNames.luau"], "EatNames"))()
	local missing = {}
	for name, recipe in EatNames.RECIPE do
		if TableDetail.recipe(recipe) == nil then
			table.insert(missing, name)
		end
	end
	table.sort(missing)
	check(#missing == 0, "every EatNames.RECIPE is a TableDetail recipe"
		.. (if #missing > 0 then " (not: " .. table.concat(missing, ", ") .. ")" else ""))
	local A, H = KitM.Food.Detail.Attr, KitM.Food.Hand
	local RECIPE = EatNames.RECIPE
	local function visibleParts(model): number
		local n = 0
		for _, d in methods.GetDescendants(model) do
			if BASEPART[d.ClassName] and d.Transparency < 1 then
				n += 1
			end
		end
		return n
	end
	local cases = {
		{ "a banchan morsel", RECIPE.Morsel, { [A.Food] = 2 } },
		{ "a plated dish's morsel", RECIPE.Morsel, { [A.FoodItem] = "Hotteok" } },
		{ "a wrap", RECIPE.Wrap, {} },
	}
	for dish, class in KitM.Food.Table.SideGrillClass do
		local attrs = { [A.Class] = class }
		if dish == EatNames.KIND.Banchan then
			attrs[A.Food] = H.KimchiBanchan
		end
		table.insert(cases, { "a side of " .. class, RECIPE.Side, attrs })
	end
	for _, case in cases do
		local label, recipe, attrs = case[1], case[2], case[3]
		attrs[A.Pivot] = CFrame.new(0, 0, 0)
		attrs[A.Seed] = 3
		local def = TableDetail.recipe(recipe)
		local ok, laid = pcall(function()
			return if def ~= nil then def.full(new("Model"), attrs) else nil
		end)
		check(ok and laid ~= nil and visibleParts(laid) > 0, label .. " laid on a plate builds with parts")
	end
end

-- ---------------------------------------------------------------- brief 37 answer 145: every portion is its dish
-- For every menu item, each dish its delivery lays (FoodRules.layPieces) is lifted as the hand lifts it (HandRules.lift):
-- a portion (not carried whole) becomes the entry a Tool carries (ToolRules.laysAs, EatHandWorld.laidAttrs, as
-- CarriedItems.mint makes it), and that entry's recipe is the piece the utensil holds (EatHeldModel). It must build
-- with a visible part in a finish that is not the utensil's (Kit.Palette.Stainless: the steel morsel a dish without a
-- look gave), each part no larger than a plate; and a morsel or spoonful with no banchan Food has its item's own
-- Kit.Food.Models.Plated row, not the Default.
-- Fixed rows: a wrap, and each grill side's portion (Mushroom and Garlic), whose dish lays no FoodKind HandRules reads
-- as a side by itself.
do
	local MenuData = requireModule(foodModules.MenuData)
	local TableDetail = requireModule(foodModules.TableDetail)
	requireModule(foodModules.FoodRecipes).register(TableDetail)
	local HandRules = requireModule(foodModules.HandRules)
	local ToolRules = requireModule(foodModules.ToolRules)
	local SOURCE_DIR = "../services/ServerScriptService/DalbitFood/"
	local function serverModule(name: string, requires: { [string]: any })
		local f = assert(loadstring(SOURCES[SOURCE_DIR .. name .. ".luau"], name))
		setfenv(f, setmetatable({ require = function(path)
			return assert(requires[path], name .. ": no stand-in for require(" .. tostring(path) .. ")")
		end }, { __index = env }))
		return f()
	end
	local EatNames = serverModule("EatNames", {})
	local FoodRules = serverModule("FoodRules", {})
	local EatHandWorld = serverModule("EatHandWorld", { ["./EatNames"] = EatNames })
	local Hand = requireModule(foodModules.Hand)
	local A, H, T = KitM.Food.Detail.Attr, KitM.Food.Hand, KitM.Food.Table
	local liftCfg = { Piece = KitM.Food.Eat.Piece, Kind = EatNames.KIND, Recipe = EatNames.RECIPE }
	local layNames = { A = A, spot = requireModule(foodModules.Spots).ATTR.Spot, item = Hand.ENTRY.Item,
		sideClass = T.SideGrillClass }
	local steel = KitM.Palette.Stainless[2]:ToHex()
	local largest = 2 * KitM.Detail.PLATE_R
	-- the held piece of a portion of `kind` off a dish `source` ({ item, food, recipe }): why it fails, or nil
	local function heldFails(kind: string, source): string?
		local recipe, attrs = EatHandWorld.laidAttrs(ToolRules.laysAs(kind), source, "", layNames)
		local def = if recipe ~= nil then TableDetail.recipe(recipe) else nil
		if def == nil or attrs == nil then
			return "no carried recipe for a " .. kind
		end
		attrs[A.Pivot], attrs[A.Seed] = CFrame.new(0, 0, 0), 3
		local ok, built = pcall(def.full, new("Model"), attrs)
		if not ok or built == nil then
			return recipe .. " built nothing"
		end
		local food = false
		for _, d in methods.GetDescendants(built) do
			if BASEPART[d.ClassName] and d.Transparency < 1 then
				local size = d.Size
				if math.max(size.X, size.Y, size.Z) > largest or math.min(size.X, size.Y, size.Z) <= 0 then
					return recipe .. " has a part of size " .. tostring(size)
				end
				food = food or d.Color:ToHex() ~= steel
			end
		end
		return if food then nil else recipe .. " shows only the utensil's steel"
	end
	local bad, left, swept = {}, {}, 0
	for _, it in MenuData.items do
		local kitchen = T.KitchenClass[it.class]
		if it.refill ~= true and kitchen ~= nil then
			local tray = { payload = { basket = { [it.key] = 1 } }, items = { [kitchen] = 1 } }
			for _, piece in FoodRules.layPieces(tray, MenuData.items, KitM, false, function() return "Thick" end) do
				local at = piece.attrs
				local fk = at[A.FoodKind]
				local lift = HandRules.lift({ foodKind = fk, recipe = piece.recipe, item = at[A.FoodItem],
					frozenPiece = false, kimchi = fk == EatNames.KIND.Banchan and at[A.Food] == H.KimchiBanchan }, liftCfg)
				if lift ~= nil and not lift.whole and lift.kind ~= nil and ToolRules.isTool(lift.kind) then
					swept += 1
					local why = heldFails(lift.kind, { item = at[A.FoodItem], food = at[A.Food], recipe = piece.recipe })
					if why ~= nil then
						table.insert(bad, it.key .. " (" .. why .. ")")
					elseif ToolRules.laysAs(lift.kind) == Hand.ITEM.Morsel and at[A.Food] == nil
						and V.Plated[at[A.FoodItem]] == nil then
						table.insert(left, it.key)
					end
				end
			end
		end
	end
	check(swept > 0 and #bad == 0, string.format("every portion of %d laid dishes is its dish, not the utensil", swept)
		.. (if #bad > 0 then " (not: " .. table.concat(bad, "; ") .. ")" else ""))
	check(#left == 0, "every morsel or spoonful has its item's own Kit.Food.Models.Plated look"
		.. (if #left > 0 then " (Default: " .. table.concat(left, ", ") .. ")" else ""))
	check(heldFails(Hand.ITEM.Wrap, {}) == nil, "a wrap's portion is its folded leaf")
	for _, side in MenuData.GRILL_SIDE do
		local recipe = T.SideRecipe[side]
		local why = heldFails(Hand.ITEM.Side, { item = side, recipe = recipe })
		check(why == nil, "a " .. side .. " side's portion is its slice" .. (if why ~= nil then " (" .. why .. ")" else ""))
	end
end

-- ---------------------------------------------------------------- brief 72: the table items' meshes (FoodMeshModels)
-- A root of its own (as ReplicatedStorage is to the place: DalbitFood, DalbitProfile, DalbitShared's SayOnce and the
-- templates' folder), so its FoodMeshModels session is fresh and finds the templates there: one fake MeshPart per
-- template key FoodMeshKeys gives (with a SurfaceAppearance when its spec has maps). The recipes dressed through it are
-- checked by hand-worked expectations: the item stamped, no parts left but the keep list, every mesh part decor with its
-- stages, the shown stage's transparencies, the fill handles handed to the shown stage (and scaled with a held copy),
-- a flair dropping only the vessel, a tint painted on the SurfaceAppearance, a slab's meat shortened to its share, the
-- tablet's kept parts and a chopsticks finish's meshes in studs.
do
	local MESH, MODELS_V, A = KitM.Food.Mesh, KitM.Food.Models, KitM.Food.Detail.Attr
	local meshRoot = new("Folder")
	meshRoot.Name = "MeshRoot"
	local food2 = new("Folder")
	food2.Name = "DalbitFood"
	food2.Parent = meshRoot
	local mods = {}
	for path in SOURCES do
		local base = string.match(path, "^%.%./services/ReplicatedStorage/DalbitFood/(%w+)%.luau$")
		if base ~= nil then
			mods[base] = module(base, path, food2)
		end
	end
	local profile2 = new("Folder")
	profile2.Name = "DalbitProfile"
	profile2.Parent = meshRoot
	module("ProfileMeshCache", PROFILE_CACHE, profile2)
	local shared2 = new("Folder")
	shared2.Name = "DalbitShared"
	shared2.Parent = meshRoot
	for _, child in { methods.FindFirstChild(kit, "Kit"), methods.FindFirstChild(kit, "BuildingFrame"), build } do
		table.insert(rawget(shared2, "__children"), child)
	end
	module("SayOnce", SAY_ONCE, shared2)
	local FoodMeshes = requireModule(mods.FoodMeshes)
	local FoodMeshNames = requireModule(mods.FoodMeshNames)
	local templates = requireModule(mods.FoodMeshKeys).templates(FoodMeshes)
	local folder = new("Folder")
	folder.Name = FoodMeshNames.Folder
	folder.Parent = meshRoot
	local templateCount = 0
	for key, spec in templates.specs do
		local f = new("Folder")
		f.Name = key
		f.Parent = folder
		local mp = new("MeshPart")
		mp.Name = spec.name
		mp.Parent = f
		if next(spec.maps) ~= nil then
			new("SurfaceAppearance").Parent = mp
		end
		templateCount += 1
	end
	check(templateCount > 0, "meshes: fake templates made")
	local Meshed = requireModule(mods.FoodMeshModels)
	local TableDetail2 = requireModule(mods.TableDetail)
	local Recipes2 = requireModule(mods.FoodRecipes)
	Recipes2.register(TableDetail2)
	requireModule(mods.SettingRecipes).register(TableDetail2)
	local function full(recipe: string, attrs)
		attrs[A.Pivot] = attrs[A.Pivot] or CFrame.new(0, 0, 0)
		return TableDetail2.recipe(recipe).full(new("Model"), attrs)
	end
	-- the mesh parts (carrying their stages) and the other BaseParts of a model
	local function split(model)
		local meshes, others = {}, {}
		for _, d in methods.GetDescendants(model) do
			if BASEPART[d.ClassName] then
				table.insert(if d:GetAttribute(MESH.StagesAttribute) ~= nil then meshes else others, d)
			end
		end
		return meshes, others
	end
	local function onStage(stages: string, stage: string): boolean
		return string.find(" " .. stages .. " ", " " .. stage .. " ", 1, true) ~= nil
	end
	-- every mesh part decor, at 1 off its stage and at its own transparency on it
	local function staged(model, label: string)
		local stage = model:GetAttribute(MESH.StageAttribute)
		local meshes = split(model)
		local ok = #meshes > 0 and type(stage) == "string"
		for _, p in meshes do
			local own = p:GetAttribute(MESH.TintAttribute) or p:GetAttribute(MESH.T0Attribute)
			local want = if onStage(p:GetAttribute(MESH.StagesAttribute), stage) then own else 1
			ok = ok and p.ClassName == "MeshPart" and p.Anchored and not p.CanCollide and not p.CanTouch
				and not p.CastShadow and math.abs(p.Transparency - want) < 1e-9
		end
		check(ok, "meshes: " .. label .. " shows its stage " .. tostring(stage) .. " (" .. #meshes .. " mesh parts)")
	end
	local function liquids(model)
		local named, relCF = 0, 0
		for _, c in methods.GetChildren(model) do
			if c.Name == FoodModels.PART.Liquid then
				named += 1
			end
			if c:GetAttribute(FoodModels.ATTR.RelCF) ~= nil then
				relCF += 1
			end
		end
		return named, relCF
	end

	-- a beer glass at Fill 0.5 shows fill2 (the smallest stage at or above it); the liquid and fill2's foam carry RelCF
	local beer = full("BeerGlass", { [A.Fill] = 0.5 })
	local _, others = split(beer)
	check(beer:GetAttribute(MESH.ItemAttribute) == "beer_glass", "meshes: a beer glass is dressed as beer_glass")
	check(#others == 0, "meshes: a beer glass keeps no parts")
	check(beer:GetAttribute(MESH.StageAttribute) == "fill2", "meshes: Fill 0.5 shows fill2")
	staged(beer, "beer glass")
	local named, relCF = liquids(beer)
	check(named == 1 and relCF == 2, "meshes: one Liquid, and it and fill2's foam carry RelCF (" .. relCF .. ")")
	-- a sip to 0 shows fill0, whose stage has no foam: only the liquid keeps RelCF, emptied (setFill)
	local attrs0 = { [A.Fill] = 0, [A.Pivot] = CFrame.new(0, 0, 0) }
	TableDetail2.recipe("BeerGlass").update(beer, attrs0, A.Fill)
	named, relCF = liquids(beer)
	check(beer:GetAttribute(MESH.StageAttribute) == "fill0" and named == 1 and relCF == 1, "meshes: Fill 0 shows fill0")
	check(beer:FindFirstChild(FoodModels.PART.Liquid).Transparency == 1, "meshes: the emptied liquid is unseen")
	-- a held copy at twice its table size: the shown foam's RelCF is twice its table offset
	beer:SetAttribute(KitM.Food.Tools.ScaleAttribute, 2)
	TableDetail2.recipe("BeerGlass").update(beer, { [A.Fill] = 1, [A.Pivot] = CFrame.new(0, 0, 0) }, A.Fill)
	local scaledOk, foams = true, 0
	for _, c in methods.GetChildren(beer) do
		local rel, base = c:GetAttribute(FoodModels.ATTR.RelCF), c:GetAttribute(MESH.RelCFAttribute)
		if rel ~= nil and c.Name ~= FoodModels.PART.Liquid then
			foams += 1
			scaledOk = scaledOk and (rel.Position - base.Position * 2).Magnitude < 1e-9
		end
	end
	check(foams == 1 and scaledOk, "meshes: a held copy's shown foam is handed its RelCF at the copy's scale")

	-- the import turn (FoodMeshes.Turn): every mesh part carries it after its own rotation, so where the manifest's is the
	-- identity (the glass body) the part's x and z run against the item's; a liquid's RelCF is its pose with the turn
	-- taken off (its level up its X), so setFill keeps the liquid's floor, drops its foam with the level and leaves the
	-- turn on both. Dropping the turn, or turning in the item's frame, fails the axes; a RelCF that keeps the turn fails
	-- the floor and the foam
	local TURN_TOLERANCE = 1e-6
	local function same(a, b): boolean
		return (a - b).Magnitude < TURN_TOLERANCE
	end
	local turnedGlass = full("BeerGlass", { [A.Fill] = 1 })
	local glassPivot = turnedGlass:GetPivot()
	local function inGlass(v)
		return glassPivot:VectorToObjectSpace(v)
	end
	-- the body: the item's first mesh whose manifest rotation is the identity (written as the turn itself)
	local body = nil
	local glassItem = FoodMeshes.Items[turnedGlass:GetAttribute(MESH.ItemAttribute)]
	for _, m in glassItem.stages[glassItem.order[1]].meshes do
		if body == nil and table.concat(m.cf.rot, " ") == table.concat(FoodMeshes.Turn, " ") then
			body = turnedGlass:FindFirstChild(m.name)
		end
	end
	check(
		body ~= nil
			and same(inGlass(body.CFrame.XVector), -Vector3.xAxis)
			and same(inGlass(body.CFrame.YVector), Vector3.yAxis)
			and same(inGlass(body.CFrame.ZVector), -Vector3.zAxis),
		"meshes: the glass body carries the import turn (its x and z against the item's, y kept)"
	)
	local glassLiquid = turnedGlass:FindFirstChild(FoodModels.PART.Liquid)
	local liquidRel = glassLiquid:GetAttribute(FoodModels.ATTR.RelCF)
	check(
		same(liquidRel.XVector, Vector3.yAxis) and same(inGlass(glassLiquid.CFrame.XVector), -Vector3.yAxis),
		"meshes: the liquid's RelCF runs its level up its X; the part itself carries the turn"
	)
	-- the part's low and high ends along the glass's up
	local function ends(p)
		local c = glassPivot:ToObjectSpace(p.CFrame)
		local reach = (
			math.abs(c.XVector.Y) * p.Size.X
			+ math.abs(c.YVector.Y) * p.Size.Y
			+ math.abs(c.ZVector.Y) * p.Size.Z
		) / 2
		return c.Position.Y - reach, c.Position.Y + reach
	end
	local function riders()
		local out = {}
		for _, c in turnedGlass:GetChildren() do
			if c ~= glassLiquid and c:GetAttribute(FoodModels.ATTR.RelCF) ~= nil then
				out[c] = glassPivot:ToObjectSpace(c.CFrame).Position.Y
			end
		end
		return out
	end
	local floor0, top0 = ends(glassLiquid)
	local foamAt = riders()
	local fullH = glassLiquid:GetAttribute(FoodModels.ATTR.FullH)
	FoodModels.setFill(turnedGlass, 0.5)
	local floor1, top1 = ends(glassLiquid)
	check(
		math.abs(floor1 - floor0) < TURN_TOLERANCE and math.abs((top0 - top1) - fullH / 2) < TURN_TOLERANCE,
		"meshes: a meshed liquid at half fill keeps its floor and its top falls by half its height ("
			.. r4(floor0)
			.. " to "
			.. r4(floor1)
			.. ")"
	)
	local foamOk, foamCount = true, 0
	for c, y in foamAt do
		foamCount += 1
		local dropped = y - glassPivot:ToObjectSpace(c.CFrame).Position.Y
		foamOk = foamOk
			and math.abs(dropped - fullH / 2) < TURN_TOLERANCE
			and same(inGlass(c.CFrame.XVector), -Vector3.yAxis)
	end
	check(
		foamCount > 0 and foamOk and same(inGlass(glassLiquid.CFrame.XVector), -Vector3.yAxis),
		"meshes: setFill drops the foam with the level and the turn stays on the liquid and the foam"
	)

	-- a banchan dish at its first Level is full (p6); a stew pot with no Stew attributes is full (s8)
	staged(full("Banchan", { [A.Food] = 4 }), "banchan")
	local pot = full("StewPot", { [A.FoodItem] = "KimchiJjigae" })
	check(pot:GetAttribute(MESH.ItemAttribute) ~= nil, "meshes: a stew pot is dressed")
	staged(pot, "stew pot")

	-- a delivered plate wearing a Plate flair: the flair takes the vessel's place; the food's meshes stay
	TableDetail2.flair(KitM.Food.Detail.PlateSlot, function()
		local m = new("Model")
		local p = new("Part")
		p.Parent = m
		return m
	end)
	local plated = full("Plate", { [A.FoodItem] = "SteamedRice", [A.FlairId] = "plate_test" })
	local vessels, foods = 0, 0
	for _, c in methods.GetChildren(plated) do
		if BASEPART[c.ClassName] and c:GetAttribute(MESH.VesselAttribute) == true then
			vessels += 1
		elseif BASEPART[c.ClassName] and c:GetAttribute(MESH.StagesAttribute) ~= nil then
			foods += 1
		end
	end
	check(plated:GetAttribute(MESH.ItemAttribute) ~= nil and vessels == 0 and foods > 0,
		"meshes: a Plate flair drops the vessel mesh and keeps the food (" .. foods .. ")")

	-- a taken grill piece: its tinted meshes carry FoodSide and FoodRole, painted on their SurfaceAppearance
	local pieceAttrs = { Class = "Thick", [A.MeatClass] = "Beef", CookSince = 0, Frozen = true }
	local piece = full("Piece", pieceAttrs)
	local tinted, painted = 0, 0
	for _, p in split(piece) do
		if p:GetAttribute(MODELS_V.SideAttribute) ~= nil and p:GetAttribute(MODELS_V.RoleAttribute) ~= nil then
			tinted += 1
			local sa = p:FindFirstChildOfClass("SurfaceAppearance")
			if sa ~= nil and sa.Color ~= nil then
				painted += 1
			end
		end
	end
	check(piece:GetAttribute(MESH.ItemAttribute) == "piece_thick_beef_mid", "meshes: a Piece is piece_thick_beef_mid")
	check(tinted > 0 and painted == tinted, "meshes: every tinted mesh is painted (" .. painted .. "/" .. tinted .. ")")
	staged(piece, "grill piece")
	check(Meshed.bitten(piece), "meshes: a grill piece shows its bites as stages")
	-- a piece's PieceLen picks the nearest of its cut's three lengths: the family's own shares, each at and near it
	local family = FoodMeshes.Items.piece_thick_beef_mid.lengths
	check(family ~= nil and #family == 3, "meshes: the mid piece lists its three lengths")
	if family ~= nil then
		for i, length in family do
			for _, share in { length.share, length.share - 0.01 } do
				local sized = full("Piece", { Class = "Thick", [A.MeatClass] = "Beef", CookSince = 0, Frozen = true, PieceLen = share })
				check(sized:GetAttribute(MESH.ItemAttribute) == length.id, "meshes: a piece of share " .. share .. " is " .. length.id)
				check(Meshed.itemFor("Piece", { Class = "Thick", [A.MeatClass] = "Beef", PieceLen = share }) == length.id,
					"meshes: itemFor a piece of share " .. share .. " is " .. length.id)
				staged(sized, length.id)
			end
			check(i == 1 or length.share > family[i - 1].share, "meshes: the lengths run by share")
		end
	end
	-- a piece longer than the family's longest (a whole strip off a platter, held on the chopsticks) is its cut's slab
	-- meat shortened to its share: its length (X) and width (Z) within LENGTH_SLACK of the parts version's (the sculpted
	-- thickness is the meshes' own), and from three quarters of the cut up its longest side, where the tips pinch it
	-- (EatHeldModel's endGrip), the parts version's (at half a cut both are near square)
	local LENGTH_SLACK = 0.1 -- a share of the parts version's side: the meshes are sculpted, not the parts' boxes
	local LONG_FROM = 0.75
	local function longest(v): string
		return if v.X >= v.Y and v.X >= v.Z then "X" elseif v.Z >= v.Y then "Z" else "Y"
	end
	local function extent(model)
		-- The recipe takes a world pivot, the parts builder a plate pose. Measure along each cut's own axes.
		local pivot = model:GetPivot()
		local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, d in partsOf(model) do
			local at, h = pivot:PointToObjectSpace(d.CFrame.Position), d.Size / 2
			lo, hi = lo:Min(at - h), hi:Max(at + h)
		end
		return hi - lo
	end
	local CUTS = {
		{ "Thick", "Beef", "meat_thick_beef" },
		{ "Thick", "Pork", "meat_thick_pork" },
		{ "Thin", "Beef", "meat_thin_beef" },
	}
	for _, cut in CUTS do
		for _, share in { 1, 0.75, 0.5 } do
			local attrs = { Class = cut[1], [A.MeatClass] = cut[2], CookSince = 0, Frozen = true, PieceLen = share }
			local strip = full("Piece", table.clone(attrs))
			local parts = FoodModels.meat(new("Model"), 0, 0, 0, 0, KitM.Food.Table.CutKind[cut[1]], {
				class = cut[2],
				share = share,
			}).model
			local got, want = extent(strip), extent(parts)
			local near = true
			for _, axis in { "X", "Z" } do
				near = near and math.abs(got[axis] - want[axis]) <= want[axis] * LENGTH_SLACK
			end
			near = near and (share < LONG_FROM or longest(got) == longest(want))
			local label = cut[1] .. " " .. cut[2] .. " at share " .. share .. " is " .. cut[3]
			local sizes = " (" .. v3(got) .. " for " .. v3(want) .. ")"
			check(
				strip:GetAttribute(MESH.ItemAttribute) == cut[3] and near,
				"meshes: a " .. label .. " at the parts version's size" .. sizes
			)
			-- no bite stages: a held one is scaled at each bite (EatHeldModel.trimHeld), as its parts version is
			check(not Meshed.bitten(strip), "meshes: a " .. label .. ", with no bite stages")
		end
	end
	-- paint on a hidden stage's part keeps it hidden and records the tint; restaged to its stage, the tint shows
	local hidden = nil
	for _, p in split(piece) do
		if p.Transparency == 1 and p:GetAttribute(MODELS_V.SideAttribute) ~= nil then
			hidden = p
		end
	end
	if hidden ~= nil then
		Meshed.paint(hidden, Color3.fromRGB(10, 20, 30), nil, 0.25)
		check(hidden.Transparency == 1 and hidden:GetAttribute(MESH.TintAttribute) == 0.25,
			"meshes: a hidden part's tint waits for its stage")
	end

	-- a grill slab's meat at half its cut's length: each mesh half as long along X and placed half as far
	local slab = new("Part")
	for k, v in { Class = "Thick", [A.MeatClass] = "Beef", CookSince = 0, PieceLen = 0.5 } do
		slab:SetAttribute(k, v)
	end
	local whole = new("Part")
	for k, v in { Class = "Thick", [A.MeatClass] = "Beef", CookSince = 0, PieceLen = 1 } do
		whole:SetAttribute(k, v)
	end
	local half, fullLen = Recipes2.onSlab(new("Folder"), slab), Recipes2.onSlab(new("Folder"), whole)
	local hm, fm = split(half), split(fullLen)
	local shortOk = #hm > 0 and #hm == #fm
	for i, p in hm do
		shortOk = shortOk and math.abs(p.Size.X - fm[i].Size.X / 2) < 1e-9 and math.abs(p.Size.Y - fm[i].Size.Y) < 1e-9
	end
	check(half:GetAttribute(MESH.ItemAttribute) == "meat_thick_beef" and shortOk, "meshes: a slab's meat at its share")
	-- shortened, each mesh part keeps its turn (x against the item's) and its place along the item's X at the share
	local halfPivot, fullPivot = half:GetPivot(), fullLen:GetPivot()
	local turnKept = #hm > 0
	for i, p in hm do
		local rel, fullRel = halfPivot:ToObjectSpace(p.CFrame), fullPivot:ToObjectSpace(fm[i].CFrame)
		turnKept = turnKept
			and same(rel.XVector, -Vector3.xAxis)
			and same(fullRel.XVector, -Vector3.xAxis)
			and math.abs(rel.Position.X - fullRel.Position.X / 2) < TURN_TOLERANCE
	end
	check(turnKept, "meshes: a shortened meat keeps its import turn, placed along the item's X at its share")

	-- the tablet keeps its Screen, ScreenRow and Tablet slab (the slab unseen); the tray its Board
	local tablet = FoodModels.tablet(new("Folder"), 0, 0, 0, 0)
	check(Meshed.dress(tablet.model, MESH.TabletRecipe, {}), "meshes: the tablet dresses")
	local _, kept = split(tablet.model)
	local keptNames, slabHidden = {}, false
	for _, p in kept do
		keptNames[p.Name] = true
		if p.Name == "Tablet" then
			slabHidden = p.Transparency == 1
		end
	end
	check(keptNames.Screen and keptNames.Tablet and slabHidden, "meshes: the tablet keeps its Screen and hides its slab")
	local tray = FoodModels.tray(nil, 0, 0, 0, 0, {})
	check(Meshed.dress(tray.model, MESH.TrayRecipe, {}), "meshes: the tray dresses")
	local _, trayKept = split(tray.model)
	check(#trayKept == 1 and trayKept[1].Name == "Board", "meshes: the tray keeps only its Board")

	-- the setting's utensils: the chopsticks' meshes stand in the nested Chopsticks model
	local utensils = full("Utensils", {})
	local sticks = utensils:FindFirstChild("Chopsticks")
	check(sticks ~= nil and #split(sticks) > 0, "meshes: the utensils' chopsticks meshes stand in Chopsticks")

	-- a chopsticks finish: the flair model's parts go, its meshes come in studs (item units times the finish's studs)
	local flair = new("Model")
	flair.WorldPivot = CFrame.new(1, 2, 3)
	local stick = new("Part")
	stick.Parent = flair
	local finish = FoodMeshes.Finishes.chopsticks_copper
	check(Meshed.finish(flair, "chopsticks_copper"), "meshes: the copper chopsticks finish dresses")
	local finished = methods.GetChildren(flair)
	local studsOk = #finished == #finish.meshes
	for i, p in finished do
		studsOk = studsOk and p.ClassName == "MeshPart"
			and math.abs(p.Size.X - finish.meshes[i].size.x * finish.studs) < 1e-9
	end
	check(studsOk, "meshes: the finish's meshes replace the parts, in studs")
	-- each finish mesh at the flair's pivot, leaned about the house piece's -X end (Kit.Profile.FlairBase), at its
	-- place in studs, the import turn last in its own frame: the turn before the lean would put the hinge at the other end
	local base = KitM.Profile.FlairBase[finish.part]
	local halfLen = base.size.X / 2
	local leanFrame = flair.WorldPivot
		* CFrame.new(-halfLen, 0, 0)
		* CFrame.Angles(0, 0, base.lean)
		* CFrame.new(halfLen, 0, 0)
	local leanOk = #finished == #finish.meshes
	for i, p in finished do
		local at = finish.meshes[i].cf.pos
		local want = leanFrame * Vector3.new(at.x * finish.studs, at.y * finish.studs, at.z * finish.studs)
		leanOk = leanOk
			and same(p.CFrame.Position, want)
			and same(p.CFrame.XVector, -leanFrame.XVector)
			and same(p.CFrame.YVector, leanFrame.YVector)
	end
	check(leanOk, "meshes: a finish's meshes lean about the house piece's handle end and carry the import turn")

	-- the eating paths' attributes, as the server writes them: a banchan dish down every portion (Level and DishLeft,
	-- FoodActRules.portionShown) shows p<left>; a meat plate with 2 pieces left n2 (its Piece3 and Piece4 gone); a
	-- morsel with 1 bite kept b1; a pot 90 s into simmering from full (6.5 spoonfuls: 7 to take) s7, its next spoonful
	-- falling 30 s on (when 6 are left), after the clock (0 here)
	local FoodActRules = requireModule(mods.FoodActRules)
	local portions = KitM.Food.Eat.Portions.Dish.Banchan
	local banchanDef = TableDetail2.recipe("Banchan")
	local dish = full("Banchan", { [A.Food] = 4 })
	local wrong = {}
	for left = portions, 0, -1 do
		local level, share = FoodActRules.portionShown(MODELS_V.Levels, portions, left)
		local attrs = { [A.Food] = 4, [A.Level] = level, [A.DishLeft] = share, [A.Pivot] = CFrame.new(0, 0, 0) }
		local ok, err = pcall(banchanDef.update, dish, attrs, A.Level)
		local stage = dish:GetAttribute(MESH.StageAttribute)
		if not ok or stage ~= "p" .. left then
			table.insert(wrong, left .. ":" .. tostring(if ok then stage else err))
		end
	end
	check(#wrong == 0, "meshes: a banchan dish shows p<left> down every portion" .. (if #wrong > 0 then " (not: " .. table.concat(wrong, ", ") .. ")" else ""))
	staged(dish, "an emptied banchan dish")
	local plate = full("MeatPlate", { Class = "Thick", [A.MeatClass] = "Beef", [A.Pieces] = 2 })
	check(plate:GetAttribute(MESH.StageAttribute) == "n2" and plate:FindFirstChild(FoodModels.PART.Piece .. 3) == nil
		and plate:FindFirstChild(FoodModels.PART.Piece .. 4) == nil, "meshes: a meat plate with 2 pieces left shows n2")
	staged(plate, "a meat plate")
	local Hand2 = requireModule(mods.Hand)
	local morsel = full("Morsel", { [A.Food] = 4, [Hand2.ATTR.EntryBitesLeft] = 1 })
	check(morsel:GetAttribute(MESH.StageAttribute) == "b1", "meshes: a morsel with 1 bite kept shows b1")
	staged(morsel, "a bitten morsel")
	local Stew = requireModule(mods.Stew)
	local potAttrs = Stew.encode(Stew.new(-90, KitM.Food.Stew))
	potAttrs[A.FoodItem] = "KimchiJjigae"
	local simmering = full("StewPot", potAttrs)
	local changeAt = Meshed.restage(simmering, potAttrs)
	check(simmering:GetAttribute(MESH.StageAttribute) == "s7", "meshes: a simmering pot with 7 spoonfuls shows s7")
	check(changeAt ~= nil and math.abs(changeAt - 30) < 1e-9, "meshes: its next spoonful falls at 30 (" .. tostring(changeAt) .. ")")
	staged(simmering, "a simmering pot")

	-- every selector names a recipe the clients define, a Kit.Food.Mesh pseudo-recipe, a seated tool's held recipe
	-- (Kit.Food.SeatTools.Mesh), its own item id, or an Edit-time prop's id (the dump names them prop_<kind>; contract
	-- section 1)
	local PROP_PREFIX = "prop_"
	local pseudo = { [MESH.SlabRecipe] = true, [MESH.TrayRecipe] = true, [MESH.TabletRecipe] = true }
	for _, heldRecipe in KitM.Food.SeatTools.Mesh do
		pseudo[heldRecipe] = true
	end
	local unknown = {}
	for id, item in FoodMeshes.Items do
		for _, sel in item.select do
			local r = sel.recipe
			if TableDetail2.recipe(r) == nil and not pseudo[r] and r ~= id and string.sub(r, 1, #PROP_PREFIX) ~= PROP_PREFIX then
				table.insert(unknown, id .. ":" .. r)
			end
		end
	end
	table.sort(unknown)
	check(#unknown == 0, "meshes: every selector's recipe is known" .. (if #unknown > 0 then " (not: " .. table.concat(unknown, ", ") .. ")" else ""))
end

-- ---------------------------------------------------------------- footprints
for _, kind in { "StewPot", "Plate", "Banchan", "SojuBottle", "SojuGlass", "BeerGlass", "GiftCard", "WaterBottle",
	NAME.ScrapDish, NAME.GarlicDish, NAME.MushroomPlate, NAME.Leaf, "BrownBottle", KitM.Food.Pour.SpillRecipe,
	NAME.Morsel, NAME.Side, NAME.Wrap } do
	local ok, r = pcall(FoodModels.footprint, kind)
	check(ok and type(r) == "number" and r > 0, "footprint " .. kind)
end
check(FoodModels.footprint("MeatPlate", "thin", 4) > 0, "footprint MeatPlate")

if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "\n"))
end
print("ALL PASS")
