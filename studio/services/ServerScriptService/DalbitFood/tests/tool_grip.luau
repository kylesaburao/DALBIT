-- Offline tests for a carried Tool's copy in the hand (brief 37: EatHeldModel's toolLook, toolModel, gripModel and
-- trimHeld, ServerScriptService/DalbitFood/EatHeldModel.luau). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/tool_grip.luau studio/services/ServerScriptService/DalbitFood/EatHeldModel.luau
-- EatHeldModel's source is passed in and loaded on the new-wrapper stand-ins (tests/wrap_stage.luau): each read of an
-- Instance hands out a new wrapper, as Roblox does once the old one has been collected. So a copy fetched again from
-- its Tool, or a part read again for the next bite, is a new wrapper, and what the copy needs later (its grip offset,
-- each part's full size) has to live on the Instance itself, not in a Luau table keyed by its wrapper. The collection
-- itself can't happen offline; the new wrapper per read is what it leaves behind, and that is what these tests drive.
-- The values are the tests' own (not Kit's). Exits with an error when a test fails.
local ehmSrc = ...
assert(ehmSrc ~= nil, "pass EatHeldModel.luau's source (see the header)")

local EatNames = require("../EatNames")
local HeldUtensil = require("../HeldUtensil")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local Stage = require("./wrap_stage")
local PART = EatNames.PART

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- ---------------------------------------------------------------- EatHeldModel, loaded on the stand-ins
local CFrame, Vector3, Instance, unwrap = Stage.CFrame, Stage.Vector3, Stage.Instance, Stage.unwrap
local warnings = {}
-- the Enum values EatHeldModel reads (the spoon's bowl is a cylinder)
local ENUM = { PartType = { Cylinder = "Cylinder" } }
local EatHeldModel = Stage.load(
	ehmSrc,
	"EatHeldModel",
	{ ["./EatNames"] = EatNames, ["./HeldUtensil"] = HeldUtensil },
	{ Enum = ENUM },
	warnings
)

local V = {
	GripPart = "RightHand",
	GripPartR6 = "Right Arm",
	GripDown = 0.25,
	GripOut = 0.5,
	HeldName = "Held",
	Piece = "Piece",
	Chopsticks = { L = 1, W = 0.1, Gap = 0.2, Finish = { "Wood", "Brown" } },
	Morsel = { W = 0.2, H = 0.1, L = 0.3 },
}
local A = {
	Held = "Held",
	TableKey = "TableKey",
	ItemId = "ItemId",
	Fill = "Fill",
	Recipe = "Recipe",
	Food = "Food",
	FoodKind = "FoodKind",
	FoodItem = "FoodItem",
}
local KIND = EatNames.KIND
local SPOON_FINISH = { "Metal", "Grey" } -- the spoon's finish in the stand-in Kit below
local CHOPSTICKS = "Chopsticks" -- a utensil with no Kit.Food.Hand.Tools row: the chopsticks (V.Chopsticks)
local KIT = {
	Food = {
		Tools = {
			UtensilAttribute = "TestUtensil",
			GripAttribute = "TestGrip",
			FullSizeAttribute = "TestFullSize",
			FullAtAttribute = "TestFullAt",
		},
		Hand = {
			Tools = {
				Spoon = { L = 1.2, W = 0.15, Gap = 0, Finish = SPOON_FINISH },
				Tongs = { L = 1.4, W = 0.12, Gap = 0.3, Finish = SPOON_FINISH },
			},
		},
		Setting = { Pieces = { Spoon = { BowlR = 0.2, BowlT = 0.05 } } },
	},
}
local NONE = table.freeze({}) -- TableItems.NONE: the attribute cleared
local drinkLook, portionLook -- below
local PORTION_RECIPE = "PortionRecipe" -- the stand-in recipe a carried portion's entry names
local seen = {} -- each portion recipe build's FoodItem, in order
local function newWorld()
	local world = {}
	world.kindOf = function(entry)
		local kind = entry:GetAttribute(A.FoodKind)
		return if kind ~= nil then kind else "Other"
	end
	world.tableOf = function()
		return "T1"
	end
	EatHeldModel.install(world, {
		V = V,
		A = A,
		Kit = KIT,
		Hand = Hand,
		FoodModels = {},
		Grill = {},
		-- a carried portion's recipe builds its piece (portionLook); every other recipe a drink look 2 tall (hold's copy)
		TableDetail = {
			recipe = function(name)
				return {
					full = function(_, _, entry)
						if name == PORTION_RECIPE then
							table.insert(seen, entry:GetAttribute(A.FoodItem))
							return portionLook(entry:GetAttribute(A.FoodItem))
						end
						return drinkLook(2)
					end,
				}
			end,
		},
		TableItems = {
			NONE = NONE,
			read = function()
				return {}
			end,
			set = function(entry, attrs)
				for k, v in attrs do
					entry:SetAttribute(k, if v == NONE then nil else v)
				end
			end,
		},
	})
	return world
end

-- a character with its hand at `at`
local function character(at)
	local char = Instance.new("Model")
	local hand = Instance.new("Part")
	hand.Name = V.GripPart
	hand.CFrame = at
	hand.Parent = char
	return char
end
-- a drink's look built elsewhere: a glass and its liquid, `height` tall
function drinkLook(height)
	local model = Instance.new("Model")
	model.height = height
	for _, spec in { { "Glass", 1, height, 1, 0 }, { PART.Liquid, 0.8, height * 0.5, 0.8, 0.4 } } do
		local p = Instance.new("Part")
		p.Name = spec[1]
		p.Size = Vector3.new(spec[2], spec[3], spec[4])
		p.CFrame = CFrame.new(1, 2 + spec[5], 3)
		p.Parent = model
	end
	return model
end
-- a portion's piece as its recipe builds it, standing at (5, 5, 5): three parts in the item's own colour, each `size`
-- long, spread along x; an item named Empty builds nothing
local PIECE_AT = CFrame.new(5, 5, 5)
local PIECE_SPREAD = 0.05
function portionLook(item, size)
	if item == "Empty" then
		return Instance.new("Model")
	end
	local model = Instance.new("Model")
	model.pivot = PIECE_AT
	for i = -1, 1 do
		local p = Instance.new("Part")
		p.Name = "Bit"
		p.Size = Vector3.new(size or 0.1, 0.02, 0.02)
		p.CFrame = PIECE_AT * CFrame.new(i * PIECE_SPREAD, 0.01, 0)
		p.Material, p.Color = "Food", "Colour of " .. tostring(item)
		p.Parent = model
	end
	return model
end
-- a carried portion's entry, as CarriedItems.mint makes one: standing as a morsel, its recipe, the dish's FoodItem
local function portionEntry(item)
	local entry = Instance.new("Configuration")
	entry:SetAttribute(A.FoodKind, KIND.Morsel)
	entry:SetAttribute(A.Recipe, PORTION_RECIPE)
	entry:SetAttribute(A.FoodItem, item)
	entry.Parent = Instance.new("Folder")
	return entry
end
-- the parts of a held copy that are not its utensil's
local function foodParts(copy)
	local out = {}
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute(KIT.Food.Tools.UtensilAttribute) ~= true then
			table.insert(out, d)
		end
	end
	return out
end

-- a Tool holding the copy, as ToolWorld dresses it; its copy read again as ToolWorld.grip reads it
local function toolWith(copy)
	local tool = Instance.new("Tool")
	copy.Name = V.HeldName
	copy.Parent = tool
	return tool
end
local function grips(primary)
	local n = 0
	for _, c in unwrap(primary).children do
		if c.Name == PART.HeldGrip then
			n += 1
		end
	end
	return n
end

-- ---------------------------------------------------------------- tests
test("the stand-in hands out a new wrapper at each read (as a collected Roblox wrapper does)", function()
	local tool = toolWith(drinkLook(2))
	local a, b = tool:FindFirstChild(V.HeldName), tool:FindFirstChild(V.HeldName)
	eq(rawequal(a, b), false, "two reads are two wrappers")
	eq(a == b, true, "of one Instance")
	local weak = setmetatable({}, { __mode = "k" })
	weak[a] = true
	eq(weak[b], nil, "a table keyed by one wrapper misses the other")
end)

test("a drink's look (toolLook) goes back into a hand from its Tool, read as a new wrapper", function()
	local world = newWorld()
	local copy = world.toolLook(drinkLook(2))
	assert(copy ~= nil, "toolLook made a copy")
	local tool = toolWith(copy)
	local hand = CFrame.new(10, 5, 0)
	local char, entry = character(hand), Instance.new("Folder")
	local again = tool:FindFirstChild(V.HeldName)
	eq(world.gripModel(char, entry, again), true, "gripped")
	local at = CFrame.new(0, -2 * V.GripDown, -V.GripOut)
	eq(again:GetPivot(), hand * at, "at the hand, its grip offset from toolLook")
	local weld = again.PrimaryPart:FindFirstChild(PART.HeldGrip)
	assert(weld ~= nil, "welded to the hand")
	eq(weld.Part0, char:FindFirstChild(V.GripPart), "to the character's hand")
	eq(entry:GetAttribute(A.Held), true, "the entry held")
end)

test("a food's copy on its utensil (toolModel) goes back into a hand from its Tool", function()
	local world = newWorld()
	local entry = Instance.new("Folder")
	local copy = world.toolModel(entry, "Spoon")
	assert(copy ~= nil, "toolModel made a copy")
	local tool = toolWith(copy)
	local hand = CFrame.new(0, 3, 4)
	local again = tool:FindFirstChild(V.HeldName)
	eq(world.gripModel(character(hand), entry, again), true, "gripped")
	eq(again:GetPivot(), hand * CFrame.new(0, 0, -V.GripOut), "the utensil's foot at the hand")
end)

test("stowed and taken out again on a new character (a respawn), one grip weld at a time", function()
	local world = newWorld()
	local tool = toolWith(world.toolLook(drinkLook(1)))
	local entry = Instance.new("Folder")
	entry.Parent = Instance.new("Folder") -- the owner's carried folder
	local first = character(CFrame.new(0, 0, 0))
	eq(world.gripModel(first, entry, tool:FindFirstChild(V.HeldName)), true, "first hand")
	world.letGo(first, entry)
	eq(entry:GetAttribute(A.Held), nil, "let go")
	local primary = tool:FindFirstChild(V.HeldName).PrimaryPart
	eq(grips(primary), 0, "off the hand while stowed")
	local second = character(CFrame.new(5, 0, 0))
	eq(world.gripModel(second, entry, tool:FindFirstChild(V.HeldName)), true, "the new character's hand")
	eq(grips(primary), 1, "one grip weld")
	eq(tool:FindFirstChild(V.HeldName):GetPivot(), CFrame.new(5, -V.GripDown, -V.GripOut), "at the new hand")
end)

test("a copy no toolLook or toolModel made has no grip offset: refused and warned", function()
	local world = newWorld()
	local model = drinkLook(1)
	model.PrimaryPart = model:FindFirstChild("Glass")
	local before = #warnings
	eq(world.gripModel(character(CFrame.identity), Instance.new("Folder"), model), false, "refused")
	eq(#warnings, before + 1, "warned")
	assert(string.find(warnings[#warnings], KIT.Food.Tools.GripAttribute, 1, true) ~= nil, "names the attribute")
end)

test("each bite scales the held copy from its full size, its parts read again each bite", function()
	local world = newWorld()
	local char = character(CFrame.new(0, 0, 0))
	local entry = Instance.new("Folder")
	entry.Parent = Instance.new("Folder")
	assert(world.hold(char, entry) ~= nil, "held")
	local copy = char:FindFirstChild(V.HeldName)
	local glass, liquid = copy:FindFirstChild("Glass"), copy:FindFirstChild(PART.Liquid)
	local fullGlass, fullLiquid = glass.Size, liquid.Size
	local primary = copy.PrimaryPart
	local fullAt = primary.CFrame:ToObjectSpace(liquid.CFrame)
	for _, scale in { 0.75, 0.5, 0.25 } do
		eq(world.trimHeld(Stage.again(char), scale), true, "trimmed to " .. scale)
		eq(copy:FindFirstChild("Glass").Size, fullGlass * scale, "the glass at " .. scale .. " of full")
		eq(copy:FindFirstChild(PART.Liquid).Size, fullLiquid * scale, "the liquid at " .. scale .. " of full")
		eq(
			copy.PrimaryPart.CFrame:ToObjectSpace(copy:FindFirstChild(PART.Liquid).CFrame),
			CFrame.new(fullAt.x * scale, fullAt.y * scale, fullAt.z * scale),
			"the liquid's place at " .. scale
		)
	end
end)

test("a morsel on its utensil scales from its full size each bite", function()
	local world = newWorld()
	local char = character(CFrame.new(0, 0, 0))
	assert(world.holdFood(char, Instance.new("Folder"), nil) ~= nil, "held")
	local full = char:FindFirstChild(V.HeldName):FindFirstChild(PART.Morsel).Size
	for _, scale in { 0.5, 0.25 } do
		eq(world.trimHeld(Stage.again(char), scale), true)
		eq(char:FindFirstChild(V.HeldName):FindFirstChild(PART.Morsel).Size, full * scale, "the morsel at " .. scale)
	end
end)

-- brief 37 answer 145: a held portion is a real piece of the dish, built by the recipe the table uses
for _, case in { { "Japchae", CHOPSTICKS }, { "KimchiJjigae", "Spoon" } } do
	local item, utensil = case[1], case[2]
	test(item .. " on its " .. utensil .. " is its recipe's piece at the tip, never the utensil's finish", function()
		local world = newWorld()
		table.clear(seen)
		local copy = world.toolModel(portionEntry(item), utensil)
		assert(copy ~= nil, "toolModel made a copy")
		eq(seen[1], item, "the recipe built the dish's FoodItem")
		local food = foodParts(copy)
		eq(#food, 3, "the recipe's three parts")
		local length = if utensil == "Spoon" then KIT.Food.Hand.Tools.Spoon.L else V.Chopsticks.L
		local tip = CFrame.new(0, 0, -length) -- toolModel builds the utensil's foot at the origin
		for i, p in food do
			eq(p.Color, "Colour of " .. item, "part " .. i .. "'s colour is the dish's")
			assert(p.Color ~= SPOON_FINISH[2] and p.Color ~= V.Chopsticks.Finish[2], "not the utensil's finish")
			eq(tip:ToObjectSpace(p.CFrame), CFrame.new((i - 2) * PIECE_SPREAD, 0.01, 0), "part " .. i .. " at the tip")
		end
	end)
end

test("a trim to half halves the whole piece about the tip, its parts read again each bite", function()
	local world = newWorld()
	local entry = portionEntry("Japchae")
	local tool = toolWith(world.toolModel(entry, CHOPSTICKS))
	local hand = CFrame.new(2, 3, 4)
	local char = character(hand)
	eq(world.gripModel(char, entry, tool:FindFirstChild(V.HeldName)), true, "gripped")
	-- the stand-ins' PivotTo moves no part, so the tip stays where toolModel built it, the utensil's foot at the origin
	local tip = CFrame.new(0, 0, -V.Chopsticks.L)
	for _, scale in { 0.5, 0.25 } do
		eq(world.trimHeld(char, scale), true, "trimmed to " .. scale)
		local food = foodParts(tool:FindFirstChild(V.HeldName))
		eq(#food, 3, "every part still there")
		for i, p in food do
			eq(p.Size, Vector3.new(0.1, 0.02, 0.02) * scale, "part " .. i .. " at " .. scale .. " of full")
			eq(
				tip:ToObjectSpace(p.CFrame),
				CFrame.new((i - 2) * PIECE_SPREAD * scale, 0.01 * scale, 0),
				"part " .. i .. "'s place at " .. scale
			)
		end
	end
end)

test("a piece longer than a morsel is fitted to the morsel's longest side", function()
	local world = newWorld()
	local entry = portionEntry("Big")
	local real = portionLook
	portionLook = function(item)
		return real(item, 2)
	end
	local copy = world.toolModel(entry, CHOPSTICKS)
	portionLook = real
	local longest = math.max(V.Morsel.W, V.Morsel.H, V.Morsel.L)
	local food = foodParts(copy)
	local k = longest / (2 + 2 * PIECE_SPREAD) -- the piece's extent: two spreads and one part's length
	for i, p in food do
		eq(p.Size, Vector3.new(2, 0.02, 0.02) * k, "part " .. i .. " fitted")
	end
end)

test("a portion whose recipe builds nothing shows the plain morsel, warned", function()
	local world = newWorld()
	local before = #warnings
	local copy = world.toolModel(portionEntry("Empty"), CHOPSTICKS)
	assert(copy ~= nil, "a copy")
	local morsel = copy:FindFirstChild(PART.Morsel)
	assert(morsel ~= nil and morsel:IsA("BasePart"), "the plain morsel")
	eq(#warnings, before + 1, "warned")
end)

-- the held model follows the Utensil (the MOONLIGHT lounge-booth run: a held spoonful's Utensil read Spoon while its
-- model held two Chopstick parts)
local function named(copy, name)
	local n = 0
	for _, d in copy:GetDescendants() do
		if d.Name == name then
			n += 1
		end
	end
	return n
end
test(
	"a spoonful rides a spoon: one handle and a bowl at the tip, no chopsticks, in the hand and in its Tool",
	function()
		local world = newWorld()
		local char = character(CFrame.new(0, 0, 0))
		local held = world.holdFood(char, portionEntry("KimchiJjigae"), Hand.UTENSIL.Spoon)
		local loose = world.toolModel(portionEntry("KimchiJjigae"), Hand.UTENSIL.Spoon)
		for what, copy in { held = held, tool = loose } do
			assert(copy ~= nil, what .. ": a copy")
			eq(named(copy, PART.SpoonHandle), 1, what .. ": one handle")
			eq(named(copy, PART.SpoonBowl), 1, what .. ": one bowl")
			eq(named(copy, PART.Chopstick), 0, what .. ": no chopsticks")
			local bowl = copy:FindFirstChild(PART.SpoonBowl)
			eq(bowl.Shape, ENUM.PartType.Cylinder, what .. ": a disc")
			eq(bowl:GetAttribute(KIT.Food.Tools.UtensilAttribute), true, what .. ": the utensil's, not food")
			eq(bowl.Color, SPOON_FINISH[2], what .. ": the spoon's finish")
		end
		local spoon = KIT.Food.Hand.Tools.Spoon
		local bowl = loose:FindFirstChild(PART.SpoonBowl)
		local t = KIT.Food.Setting.Pieces.Spoon.BowlT
		eq(bowl.CFrame, CFrame.new(0, -t / 2, -spoon.L), "the bowl at the tip, its top level with it")
	end
)

test("chopsticks and tongs are pairs named for their utensil", function()
	local world = newWorld()
	local sticks = world.toolModel(portionEntry("Japchae"), CHOPSTICKS)
	eq(named(sticks, PART.Chopstick), 2, "two chopsticks")
	eq(named(sticks, PART.SpoonBowl), 0, "no bowl")
	local tongs = world.toolModel(portionEntry("Japchae"), Hand.UTENSIL.Tongs)
	eq(named(tongs, PART.Tong), 2, "two tong arms")
	eq(named(tongs, PART.Chopstick), 0, "no chopsticks")
	eq(
		named(world.holdFood(character(CFrame.identity), Instance.new("Folder"), nil), PART.Chopstick),
		2,
		"nil: chopsticks"
	)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_grip: " .. table.concat(failed, "; "))
end
