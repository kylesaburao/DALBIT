-- Offline build of every food model (ReplicatedStorage.DalbitFood.FoodModels and the modules it composes) on
-- build_mock_test's Roblox mock. Not runnable alone: the driver
-- studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.py appends it to the mock (build_mock_test.luau up to
-- its build) with build_mock_test.py's sources.
-- It builds each constructor, prints each model's part count and signature (every part's name, size, place, colour,
-- material and transparency, rounded), and checks: the facade re-exports every composed module's function; each model
-- has parts, every one decor (anchored, no collision, touch or shadow); the glasses' and bottles' Liquid fills and
-- empties (setFill); the banchan's levels hide and show (setLevel); every footprint kind gives a positive radius.
-- Prints "ALL PASS" or the failures; errors on a failure.

local failures = {}
local function check(ok: boolean, label: string)
	print(string.format("  %s  %s", if ok then "PASS" else "FAIL", label))
	if not ok then
		table.insert(failures, label)
	end
end

-- ReplicatedStorage.DalbitShared (the client's Kit and Build) and ReplicatedStorage.DalbitFood (every DalbitFood source
-- the driver passed), as the tablet facing check sets them up
local rs = methods.GetService(game, "ReplicatedStorage")
local shared = new("Folder")
shared.Name = "DalbitShared"
shared.Parent = rs
table.insert(rawget(shared, "__children"), methods.FindFirstChild(kit, "Kit"))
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
local FoodModels = requireModule(foodModules.FoodModels)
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
for _, mod in { "FoodMeat", "FoodDishes", "FoodDrinks", "FoodPot", "FoodDevices" } do
	check(foodModules[mod] ~= nil, mod .. ": a source beside FoodModels")
	local m = if foodModules[mod] ~= nil then requireModule(foodModules[mod]) else {}
	local missing = {}
	for name, fn in m do
		if type(fn) == "function" and FoodModels[name] ~= fn then
			table.insert(missing, name)
		end
	end
	table.sort(missing)
	check(#missing == 0, "FoodModels re-exports every function of " .. mod .. (if #missing > 0 then
		" (missing " .. table.concat(missing, ", ") .. ")" else ""))
end

-- ---------------------------------------------------------------- the existing models
build1("meat thin", function() return FoodModels.meat(parent, 0, 0, 0, 0, "thin", { seed = 3 }) end)
build1("meat thick glazed", function() return FoodModels.meat(parent, 1, 2, 0, 30, "thick", { seed = 4, glaze = true }) end)
local slab = try("slab", function() return FoodModels.slab(parent, "Slab", "thick", nil, CFrame.new(0, 1, 0)) end)
check(slab ~= nil and slab.Name == "Slab", "slab: one Part named as asked")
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
end

-- ---------------------------------------------------------------- footprints
for _, kind in { "StewPot", "Plate", "Banchan", "SojuBottle", "SojuGlass", "BeerGlass", "GiftCard" } do
	local ok, r = pcall(FoodModels.footprint, kind)
	check(ok and type(r) == "number" and r > 0, "footprint " .. kind)
end
check(FoodModels.footprint("MeatPlate", "thin", 4) > 0, "footprint MeatPlate")
local _ = V

if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "\n"))
end
print("ALL PASS")
