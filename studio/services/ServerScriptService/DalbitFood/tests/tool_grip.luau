-- Offline tests for a carried Tool's copy in the hand (brief 37, brief 40: EatHeldModel's toolLook, toolModel,
-- gripModel, toolScale and trimHeld, ServerScriptService/DalbitFood/EatHeldModel.luau, with HeldSize). Run from the
-- repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/tool_grip.luau \
--       studio/services/ServerScriptService/DalbitFood/EatHeldModel.luau \
--       studio/services/ServerScriptService/DalbitFood/HeldSize.luau
-- EatHeldModel's and HeldSize's sources are passed in and loaded on the new-wrapper stand-ins (tests/wrap_stage.luau):
-- each read of an
-- Instance hands out a new wrapper, as Roblox does once the old one has been collected. So a copy fetched again from
-- its Tool, or a part read again for the next bite, is a new wrapper, and what the copy needs later (its grip offset,
-- each part's full size) has to live on the Instance itself, not in a Luau table keyed by its wrapper. The collection
-- itself can't happen offline; the new wrapper per read is what it leaves behind, and that is what these tests drive.
-- A hand's grip attachment (the fist) seats a Tool's copy (ToolGrip.seat's grip) and moves hold's and holdFood's copy by
-- its place, the left hand's for a LEFT-HANDED player (a stand-in Players); a hand with none is warned once.
-- The stand-in CFrame is a translation only, so a grip's place is checked here (where ToolGrip.seat puts the pivot,
-- from what the build kept on the copy) and its turn in tool_seat.luau. The values are the tests' own (not Kit's).
-- Exits with an error when a test fails.
local ehmSrc, hsSrc = ...
assert(ehmSrc ~= nil and hsSrc ~= nil, "pass EatHeldModel.luau's and HeldSize.luau's sources (see the header)")

local EatHandWorld = require("../EatHandWorld")
local EatNames = require("../EatNames")
local ToolGrip = require("../ToolGrip")
local Hand = require("../../../ReplicatedStorage/DalbitFood/Hand")
local ToolRules = require("../../../ReplicatedStorage/DalbitFood/ToolRules")
local Stage = require("./wrap_stage")
local PART, RECIPE = EatNames.PART, EatNames.RECIPE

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
local HeldSize = Stage.load(hsSrc, "HeldSize", {}, {}, warnings)
-- HeldTools stands in below (after the stand-in Kit): the chopsticks it builds, and the flair ids it was asked for
local HeldTools = { flairs = {} }
-- FoodMeshModels stands in (brief 72): a copy is meshed when it carries MESHED (the tests' own name), its item with
-- bite stages unless it carries NO_BITES (a slab meat standing for a long piece); each restage and each setFill is
-- logged in order (`log`), restage with the attributes it was given
local MESHED, NO_BITES = "TestMeshItem", "TestNoBites"
local MeshModels = { log = {} }
function MeshModels.meshedIn(held)
	for _, c in held:GetChildren() do
		if c:GetAttribute(MESHED) ~= nil then
			return c
		end
	end
	if held:GetAttribute(MESHED) ~= nil then
		return held
	end
	return nil
end
function MeshModels.bitten(model)
	return model:GetAttribute(NO_BITES) == nil
end
function MeshModels.restage(model, attrs)
	table.insert(MeshModels.log, { what = "restage", model = model, attrs = attrs })
	return nil
end
local EatHeldModel = Stage.load(ehmSrc, "EatHeldModel", {
	["./EatNames"] = EatNames,
	["./HeldSize"] = HeldSize,
	["./HeldTools"] = HeldTools,
	["./TipGrip"] = require("../TipGrip"),
	["./ToolGrip"] = ToolGrip,
	["../../ReplicatedStorage/DalbitFood/FoodMeshModels"] = MeshModels,
}, {}, warnings)

local V = {
	GripPart = "RightHand",
	GripPartR6 = "Right Arm",
	GripPartLeft = "LeftHand",
	GripPartLeftR6 = "Left Arm",
	GripAttachment = "TestRightGrip",
	GripAttachmentLeft = "TestLeftGrip",
	TipGripShare = 0.1,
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
	Pivot = "Pivot",
	Seed = "Seed",
	Class = "Class",
	MeatClass = "MeatClass",
}
local KIND = EatNames.KIND
local CHOPSTICKS = "Chopsticks" -- the utensil every food rides (V.Chopsticks)
local HELD_SCALE = 1.5
local MODEL_ATTR = { RelCF = "RelCF", FullH = "FullH" } -- FoodModels.ATTR's setFill names
local GRIP_ROW = { yaw = 0, pitch = 0, hold = 0.4, gap = 0.05 }
local HOLD = "TestHold"
local KIT = {
	Npc = { Anim = { [HOLD] = 0, TestHoldLeft = 0 } }, -- not uploaded: the arm hanging (tests set an id to pose it)
	Finish = { Banchan = { { "Food", "banchan colour" } }, Stew = { "Food", "stew colour" } },
	Food = {
		Grill = { Strip = { Pieces = 4 } },
		Table = { SideGrillClass = { GarlicDish = "Garlic" } },
		Tools = {
			UtensilAttribute = "TestUtensil",
			GripAttribute = "TestGrip",
			GripSizeAttribute = "TestGripSize",
			GripKindAttribute = "TestGripKind",
			ScaleAttribute = "TestScale",
			FullSizeAttribute = "TestFullSize",
			FullAtAttribute = "TestFullAt",
			HeldScale = HELD_SCALE,
			Grip = {
				Glass = GRIP_ROW,
				Bottle = GRIP_ROW,
				Morsel = GRIP_ROW,
				Spoonful = GRIP_ROW,
				[CHOPSTICKS] = GRIP_ROW,
			},
			HoldPose = { hand = { 90, 0, 0 }, wrist = 0 },
			Anims = { Hold = HOLD, HoldLeft = "TestHoldLeft" },
		},
		Hand = {
			LeftHandedAttr = "TestLeftHanded",
			Arm = { Right = { Lower = "RightLowerArm" }, Left = { Lower = "LeftLowerArm" } },
		},
	},
}
-- HeldTools.chopsticks as the real one leaves them: a pair of sticks V.Chopsticks L long along the pivot's -z from the
-- origin, unmarked (EatHeldModel marks them the utensil's)
function HeldTools.chopsticks(flairId)
	table.insert(HeldTools.flairs, flairId or "house")
	local C = V.Chopsticks
	local model = Instance.new("Model")
	for _, x in { -C.Gap / 2, C.Gap / 2 } do
		local p = Instance.new("Part")
		p.Name = PART.Chopstick
		p.Size = Vector3.new(C.W, C.W, C.L)
		p.CFrame = CFrame.new(x, 0, -C.L / 2)
		p.Color = C.Finish[2]
		p.Parent = model
	end
	return model
end
local NONE = table.freeze({}) -- TableItems.NONE: the attribute cleared
local drinkLook, portionLook -- below
local PORTION_RECIPE = "PortionRecipe" -- the stand-in recipe a carried portion's entry names
-- a beer's look with its riders; a meshed food's look; a meshed food's look with no bite stages
local FOAM_RECIPE, MESHED_RECIPE, SLAB_RECIPE = "FoamRecipe", "MeshedRecipe", "SlabMeshRecipe"
local foamLook, meshedLook -- below
local seen = {} -- each portion recipe build's FoodItem, in order
local builds = {} -- each recipe build the tips ask for: { recipe, attrs }, in order
-- the recipes a carried item at the tips can be (EatNames.RECIPE's lays and the grill's Piece): each builds a piece
local TIP_RECIPES = { [RECIPE.Morsel] = true, [RECIPE.Side] = true, [RECIPE.Leaf] = true, [RECIPE.Wrap] = true }
TIP_RECIPES[RECIPE.Piece] = true
-- EatHandWorld's lay names, as its world.laidOf reads them, and the stand-in of that function on ToolRules.laysAs
local LAY_NAMES: EatHandWorld.LayNames = {
	A = { FoodKind = A.FoodKind, FoodItem = A.FoodItem, Food = A.Food, Class = A.Class },
	spot = "Spot",
	item = "LaidItem",
	sideClass = KIT.Food.Table.SideGrillClass,
}
local function laidOf(kind, from)
	return EatHandWorld.laidAttrs(ToolRules.laysAs(kind), from, "", LAY_NAMES)
end
-- players: the stand-in Players the LEFT-HANDED hold asks (nil: none, as an offline world)
local function newWorld(players: any?)
	local world = {}
	world.kindOf = function(entry)
		local kind = entry:GetAttribute(A.FoodKind)
		return if kind ~= nil then kind else "Other"
	end
	world.tableOf = function()
		return "T1"
	end
	world.laidOf = laidOf
	EatHeldModel.install(world, {
		Players = players,
		V = V,
		A = A,
		Kit = KIT,
		Hand = Hand,
		FoodModels = {
			ATTR = MODEL_ATTR,
			-- logs the fill and, of the copy's children carrying RelCF, how many there are and how many are welded
			setFill = function(model, f)
				local riders, welded = 0, 0
				for _, c in model:GetChildren() do
					if c:GetAttribute(MODEL_ATTR.RelCF) ~= nil then
						riders += 1
						welded += if c:FindFirstChild(PART.HeldWeld) ~= nil then 1 else 0
					end
				end
				table.insert(MeshModels.log, { what = "setFill", f = f, riders = riders, welded = welded })
			end,
		},
		-- the Grill's attributes of a piece, under the tests' own names
		Grill = {
			encode = function(piece)
				return {
					Cut = piece.cut,
					Class = piece.cls,
					Since = piece.since,
					Secs = piece.secs,
					Frozen = piece.frozen,
					Length = piece.len,
					Slots = piece.slots,
					Strip = piece.strip,
				}
			end,
			-- a piece's share of its strip, as the attributes name it (the whole strip when none)
			decode = function(attrs)
				return { len = attrs.Length or 1 }
			end,
		},
		-- a carried item's recipe builds its piece from the attributes it is given (portionLook); every other recipe a
		-- drink look 2 tall (hold's copy)
		TableDetail = {
			recipe = function(name)
				return {
					full = function(_, attrs)
						if name == PORTION_RECIPE then
							table.insert(seen, attrs[A.FoodItem])
							return portionLook(attrs[A.FoodItem])
						elseif name == FOAM_RECIPE then
							return foamLook()
						elseif name == MESHED_RECIPE then
							return meshedLook()
						elseif name == SLAB_RECIPE then
							local model = meshedLook()
							model:SetAttribute(NO_BITES, true)
							return model
						elseif TIP_RECIPES[name] then
							assert(attrs[A.Pivot] ~= nil, name .. " reads a Pivot")
							table.insert(builds, { recipe = name, attrs = attrs })
							return portionLook(attrs[A.FoodItem])
						end
						return drinkLook(2)
					end,
				}
			end,
		},
		TableItems = {
			NONE = NONE,
			read = function(entry)
				return table.clone(unwrap(entry).attrs)
			end,
			set = function(entry, attrs)
				for k, v in attrs do
					entry:SetAttribute(k, if v == NONE then nil else v)
				end
			end,
			remove = function(entry)
				entry:Destroy()
			end,
		},
	})
	return world
end

-- a character with its hand at `at` (the left one too, half a stud across), each HAND_SIZE, and a forearm on each
local HAND_SIZE, FOREARM_SIZE = Vector3.new(0.5, 0.4, 0.5), Vector3.new(0.5, 1.1, 0.5)
local LEFT_AT = CFrame.new(-0.5, 0, 0)
local function character(at, r6)
	local char = Instance.new("Model")
	local names = if r6 then { V.GripPartR6, V.GripPartLeftR6 } else { V.GripPart, V.GripPartLeft }
	for i, name in names do
		local hand = Instance.new("Part")
		hand.Name = name
		hand.Size = HAND_SIZE
		hand.CFrame = if i == 1 then at else at * LEFT_AT
		hand.Parent = char
	end
	if not r6 then
		for _, side in { KIT.Food.Hand.Arm.Right, KIT.Food.Hand.Arm.Left } do
			local forearm = Instance.new("Part")
			forearm.Name = side.Lower
			forearm.Size = FOREARM_SIZE
			forearm.CFrame = at
			forearm.Parent = char
		end
	end
	return char
end
local function list(v)
	return { v.X, v.Y, v.Z }
end
-- where gripModel should put the copy's pivot from the hand's centre: ToolGrip.seat on what the copy's build kept, from
-- the fist (the grip attachment's position as a list) when given
local function seatOf(copy, posed, left, r6, fist)
	local T = KIT.Food.Tools
	local pose = if not posed then nil elseif left then ToolGrip.mirror(T.HoldPose) else T.HoldPose
	local utensil = false
	for _, d in copy:GetDescendants() do
		utensil = utensil or d:GetAttribute(T.UtensilAttribute) == true
	end
	local f = ToolGrip.seat(T.Grip[copy:GetAttribute(T.GripKindAttribute)], {
		form = if utensil then ToolGrip.FORM.Utensil else ToolGrip.FORM.Upright,
		centre = list(copy:GetAttribute(T.GripAttribute).Position),
		size = list(copy:GetAttribute(T.GripSizeAttribute)),
	}, { hand = list(HAND_SIZE), forearm = if r6 then nil else list(FOREARM_SIZE), pose = pose, grip = fist })
	return CFrame.new(f.pos[1], f.pos[2], f.pos[3])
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
	local copy = world.toolLook(drinkLook(2), "Glass")
	assert(copy ~= nil, "toolLook made a copy")
	local tool = toolWith(copy)
	local hand = CFrame.new(10, 5, 0)
	local char, entry = character(hand), Instance.new("Folder")
	local again = tool:FindFirstChild(V.HeldName)
	eq(world.gripModel(char, entry, again), true, "gripped")
	eq(again:GetPivot(), hand * seatOf(again, false, false), "at the hand, seated by its kept grip box")
	local weld = again.PrimaryPart:FindFirstChild(PART.HeldGrip)
	assert(weld ~= nil, "welded to the hand")
	eq(weld.Part0, char:FindFirstChild(V.GripPart), "to the character's hand")
	eq(entry:GetAttribute(A.Held), true, "the entry held")
end)

-- a seat Tool's model (brief 74 item 35): two utensil sticks, as the seat CHOPSTICKS' house pair stands in
local function seatModel()
	local model = Instance.new("Model")
	for _, x in { -0.05, 0.05 } do
		local p = Instance.new("Part")
		p.Name = PART.Chopstick
		p.Size = Vector3.new(0.03, 0.03, 0.75)
		p.CFrame = CFrame.new(x, 0, -0.375)
		p:SetAttribute(KIT.Food.Tools.UtensilAttribute, true)
		p.Parent = model
	end
	return model
end

test("a seat Tool's model: gripped at the hand by its gear's row, no entry held, again alike, then let go", function()
	local world = newWorld()
	local tool = toolWith(seatModel())
	local hand = CFrame.new(1, 2, 3)
	local char = character(hand)
	local model = tool:FindFirstChild(V.HeldName)
	eq(world.gripSeat(char, model, CHOPSTICKS), true, "gripped")
	eq(model:GetAttribute(KIT.Food.Tools.GripKindAttribute), CHOPSTICKS, "the gear kept as its grip kind")
	eq(model:GetPivot(), hand * seatOf(model, false, false), "seated by its gear's row")
	eq(grips(model.PrimaryPart), 1, "one grip weld")
	local again = tool:FindFirstChild(V.HeldName)
	eq(world.gripSeat(char, again, CHOPSTICKS), true, "gripped again")
	eq(again:GetPivot(), hand * seatOf(again, false, false), "the same seat")
	eq(grips(again.PrimaryPart), 1, "still one grip weld")
	world.letGoSeat(char, again)
	eq(grips(again.PrimaryPart), 0, "let go")
	eq(world.gripSeat(char, Instance.new("Model"), CHOPSTICKS), false, "a model with no part")
end)

test(
	"a seat Tool's model with a grip kind already on it but no PrimaryPart is made ready and welded (unmarked, as HeldTools builds it)",
	function()
		local world = newWorld()
		local model = seatModel()
		for _, d in model:GetDescendants() do
			d:SetAttribute(KIT.Food.Tools.UtensilAttribute, nil)
		end
		model:SetAttribute(KIT.Food.Tools.GripKindAttribute, CHOPSTICKS)
		local tool = toolWith(model)
		local char = character(CFrame.new(1, 2, 3))
		local held = tool:FindFirstChild(V.HeldName)
		eq(held.PrimaryPart, nil, "no PrimaryPart before the first grip")
		eq(world.gripSeat(char, held, CHOPSTICKS), true, "gripped")
		assert(held.PrimaryPart ~= nil, "led by a part")
		eq(grips(held.PrimaryPart), 1, "welded to the hand")
		local welds = 0
		for _, d in held:GetDescendants() do
			if d.Name == PART.HeldWeld then
				welds += 1
			end
		end
		eq(welds, 1, "the other stick is welded to the lead")
	end
)

test("a food's copy on its utensil (toolModel) goes back into a hand from its Tool", function()
	local world = newWorld()
	local entry = Instance.new("Folder")
	local copy = world.toolModel(entry, CHOPSTICKS, "Spoonful")
	assert(copy ~= nil, "toolModel made a copy")
	local tool = toolWith(copy)
	local hand = CFrame.new(0, 3, 4)
	local again = tool:FindFirstChild(V.HeldName)
	eq(world.gripModel(character(hand), entry, again), true, "gripped")
	eq(again:GetPivot(), hand * seatOf(again, false, false), "the utensil's foot seated at the hand")
end)

test("stowed and taken out again on a new character (a respawn), one grip weld at a time", function()
	local world = newWorld()
	local tool = toolWith(world.toolLook(drinkLook(1), "Glass"))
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
	local copy = tool:FindFirstChild(V.HeldName)
	eq(copy:GetPivot(), CFrame.new(5, 0, 0) * seatOf(copy, false, false), "at the new hand")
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
for _, item in { "Japchae", "KimchiJjigae" } do
	test(item .. " on the chopsticks is its recipe's piece at the tip, never the chopsticks' finish", function()
		local world = newWorld()
		table.clear(seen)
		local copy = world.toolModel(portionEntry(item), CHOPSTICKS, "Morsel")
		assert(copy ~= nil, "toolModel made a copy")
		eq(seen[1], item, "the recipe built the dish's FoodItem")
		local food = foodParts(copy)
		eq(#food, 3, "the recipe's three parts")
		local tip = CFrame.new(0, 0, -V.Chopsticks.L) -- toolModel builds the chopsticks' foot at the origin
		for i, p in food do
			eq(p.Color, "Colour of " .. item, "part " .. i .. "'s colour is the dish's")
			assert(p.Color ~= V.Chopsticks.Finish[2], "not the chopsticks' finish")
			local at = CFrame.new((i - 2) * PIECE_SPREAD * HELD_SCALE, 0.01 * HELD_SCALE, 0)
			eq(tip:ToObjectSpace(p.CFrame), at, "part " .. i .. " at the tip, HeldScale out from it")
			eq(p.Size, Vector3.new(0.1, 0.02, 0.02) * HELD_SCALE, "part " .. i .. " at HeldScale")
		end
	end)
end

test("a trim to half halves the whole piece about the tip, its parts read again each bite", function()
	local world = newWorld()
	local entry = portionEntry("Japchae")
	local tool = toolWith(world.toolModel(entry, CHOPSTICKS, "Morsel"))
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
			local k = scale * HELD_SCALE -- the held piece's full size is HeldScale times the table's
			eq(p.Size, Vector3.new(0.1, 0.02, 0.02) * k, "part " .. i .. " at " .. scale .. " of full")
			eq(
				tip:ToObjectSpace(p.CFrame),
				CFrame.new((i - 2) * PIECE_SPREAD * k, 0.01 * k, 0),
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
	local copy = world.toolModel(entry, CHOPSTICKS, "Morsel")
	portionLook = real
	local longest = math.max(V.Morsel.W, V.Morsel.H, V.Morsel.L)
	local food = foodParts(copy)
	local k = longest / (2 + 2 * PIECE_SPREAD) -- the piece's extent: two spreads and one part's length
	for i, p in food do
		eq(p.Size, Vector3.new(2, 0.02, 0.02) * k * HELD_SCALE, "part " .. i .. " fitted, then at HeldScale")
	end
end)

test("a portion whose recipe builds nothing shows the plain morsel, warned", function()
	local world = newWorld()
	local before = #warnings
	local copy = world.toolModel(portionEntry("Empty"), CHOPSTICKS, "Morsel")
	assert(copy ~= nil, "a copy")
	local morsel = copy:FindFirstChild(PART.Morsel)
	assert(morsel ~= nil and morsel:IsA("BasePart"), "the plain morsel")
	eq(#warnings, before + 1, "warned")
end)

-- brief 74 item 35 follow-up: the item's own model at the chopsticks' tips, by what the source is and the Hand.ITEM kind
-- it is carried as (the lift's kind threads through holdFood and toolModel)
local I = Hand.ITEM
-- a dish's entry as the table holds it: its FoodKind, Recipe and the attributes given
local function dish(foodKind, recipe, attrs)
	local entry = Instance.new("Configuration")
	entry:SetAttribute(A.FoodKind, foodKind)
	entry:SetAttribute(A.Recipe, recipe)
	entry:SetAttribute(A.Seed, 77)
	entry:SetAttribute(A.Pivot, CFrame.identity)
	for k, v in attrs or {} do
		entry:SetAttribute(k, v)
	end
	entry.Parent = Instance.new("Folder")
	return entry
end
-- the one recipe build a tip asked for, its attributes checked
local function builtAs(recipe)
	eq(#builds, 1, "one piece built")
	eq(builds[1].recipe, recipe, "the recipe")
	eq(builds[1].attrs[A.Seed], 77, "the source's Seed")
	assert(builds[1].attrs[A.Pivot] ~= nil, "placed at a Pivot")
	return builds[1].attrs
end
-- the plain morsel is not at the tips (the recipe's piece is: its Bit parts)
local function tipsPiece(copy)
	eq(copy:FindFirstChild(PART.Morsel):IsA("Model"), true, "the recipe's piece (a Model named Morsel)")
end

test(
	"a banchan or plate dish's portion is a Morsel of its Food and FoodItem; a kimchi's is a Side by its Class",
	function()
		local world = newWorld()
		table.clear(builds)
		local copy =
			world.toolModel(dish(KIND.Banchan, "Banchan", { Food = 3, FoodItem = "Spinach" }), CHOPSTICKS, I.Morsel)
		local attrs = builtAs(RECIPE.Morsel)
		eq(attrs[A.Food], 3, "the banchan's Food")
		eq(attrs[A.FoodItem], "Spinach", "its FoodItem")
		tipsPiece(copy)
		table.clear(builds)
		world.toolModel(dish(KIND.Plate, "Plate", { FoodItem = "Japchae" }), CHOPSTICKS, I.Morsel)
		eq(builtAs(RECIPE.Morsel)[A.FoodItem], "Japchae", "a plate's FoodItem")
		table.clear(builds)
		world.toolModel(dish(KIND.Banchan, "Banchan", { Food = 1 }), CHOPSTICKS, I.Side)
		eq(builtAs(RECIPE.Side)[A.Food], 1, "a kimchi's Side carries the banchan's Food")
	end
)

test("a grill side dish's portion is a Side of its grill Class", function()
	local world = newWorld()
	table.clear(builds)
	world.toolModel(dish(KIND.Side, "GarlicDish", { FoodItem = "Garlic" }), CHOPSTICKS, I.Side)
	local attrs = builtAs(RECIPE.Side)
	eq(attrs[A.Class], KIT.Food.Table.SideGrillClass.GarlicDish, "the recipe's grill Class")
	eq(attrs[A.FoodItem], "Garlic", "its FoodItem")
end)

test("a stew's spoonful is a Morsel of the pot's Food, a basket's leaf a Leaf, a wrap's leaf a Wrap", function()
	local world = newWorld()
	table.clear(builds)
	world.toolModel(dish(KIND.Stew, "Stew", { Food = 2, FoodItem = "KimchiJjigae" }), CHOPSTICKS, I.Spoonful)
	local attrs = builtAs(RECIPE.Morsel)
	eq(attrs[A.Food], 2, "the pot's Food")
	eq(attrs[A.FoodItem], "KimchiJjigae", "the pot's FoodItem")
	table.clear(builds)
	world.toolModel(dish(KIND.Plate, "Basket", {}), CHOPSTICKS, I.Leaf)
	builtAs(RECIPE.Leaf)
	table.clear(builds)
	world.toolModel(dish(KIND.Plate, "Leaf", {}), CHOPSTICKS, I.Wrap)
	builtAs(RECIPE.Wrap)
end)

test("a platter's strip is a raw, frozen Piece of the platter's cut and class", function()
	local world = newWorld()
	table.clear(builds)
	local copy = world.toolModel(
		dish(KIND.Meat, "MeatPlate", { FoodItem = "Galbi", Class = "Thick", MeatClass = "Beef" }),
		CHOPSTICKS,
		I.Strip
	)
	local attrs = builtAs(RECIPE.Piece)
	eq(attrs.Cut, "Galbi", "the cut")
	eq(attrs[A.FoodItem], "Galbi", "the FoodItem")
	eq(attrs[A.FoodKind], V.Piece, "standing as a Piece")
	eq(attrs.Class, "Thick", "the platter's class")
	eq(attrs[A.MeatClass], "Beef", "its meat class")
	eq(attrs.Frozen, true, "frozen")
	eq(attrs.Secs, 0, "no seconds: raw")
	eq(attrs.Slots, KIT.Food.Grill.Strip.Pieces, "a strip's slots")
	tipsPiece(copy)
end)

-- the tips' grip on an item that keeps its own size (a strip, a leaf, a wrap): the item built `size` long (portionLook's
-- parts), so its extent is size + two spreads along x, and the grip a share of it in from its low end (the stand-in
-- V's TipGripShare)
local GRIP_SHARE = V.TipGripShare
local EXTENT = 2 + 2 * PIECE_SPREAD
local function longBuilt(source, kind)
	local world = newWorld()
	local real = portionLook
	portionLook = function(item)
		return real(item, 2)
	end
	local copy = world.toolModel(source, CHOPSTICKS, kind)
	portionLook = real
	assert(copy ~= nil, "a copy")
	return foodParts(copy)
end
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %g, got %g", what, expected, actual), 2)
	end
end
-- pinched at one end (the user, brief 72): the piece keeps its built size (HeldScale only) and lies along the sticks
-- (the tips' -z), its near end the grip share back from the tips, the rest reaching on past them, centred between the
-- sticks. The stand-in CFrame drops turns (wrap_stage), so a part's length, its built x (Size.X), is read along z
-- where TipGrip laid it; the turn itself is tests/tip_grip.luau's
local function keepsSizeGrippedAtEnd(parts, what: string)
	eq(#parts, 3, what .. ": the recipe's three parts")
	local tip = CFrame.new(0, 0, -V.Chopsticks.L)
	local lo, hi = math.huge, -math.huge
	for i, p in parts do
		eq(p.Size, Vector3.new(2, 0.02, 0.02) * HELD_SCALE, what .. ": part " .. i .. " at its built size, HeldScale")
		local at = tip:ToObjectSpace(p.CFrame)
		lo, hi = math.min(lo, at.z - p.Size.X / 2), math.max(hi, at.z + p.Size.X / 2)
		near(at.x, 0, what .. ": part " .. i .. " between the sticks")
		near(at.y, 0, what .. ": part " .. i .. " in the sticks' plane")
	end
	near(hi, GRIP_SHARE * EXTENT * HELD_SCALE, what .. ": the near end is the grip share back from the tips")
	near(lo, -(1 - GRIP_SHARE) * EXTENT * HELD_SCALE, what .. ": the rest reaches on past them along the sticks")
	assert(hi - lo > math.max(V.Morsel.W, V.Morsel.H, V.Morsel.L), what .. ": longer than a morsel")
end

test("a platter's strip keeps its size, gripped near one end", function()
	keepsSizeGrippedAtEnd(
		longBuilt(dish(KIND.Meat, "MeatPlate", { FoodItem = "Galbi", Class = "Thick" }), I.Strip),
		"strip"
	)
end)

test("a grill Piece keeps its size whether whole or cut", function()
	for length, what in { [1] = "whole piece", [0.25] = "cut piece" } do
		local piece = dish(V.Piece, RECIPE.Piece, { FoodItem = "Galbi", Frozen = true, Length = length })
		keepsSizeGrippedAtEnd(longBuilt(piece, I.Piece), what)
	end
end)

test("a leaf and a wrap keep their size, gripped near one end", function()
	keepsSizeGrippedAtEnd(longBuilt(dish(KIND.Plate, "Basket", {}), I.Leaf), "leaf")
	keepsSizeGrippedAtEnd(longBuilt(dish(KIND.Plate, "Leaf", {}), I.Wrap), "wrap")
end)

test("a morsel, a side and a spoonful are still fitted to a morsel, the tips at their centre", function()
	local k = math.max(V.Morsel.W, V.Morsel.H, V.Morsel.L) / EXTENT
	local tip = CFrame.new(0, 0, -V.Chopsticks.L)
	for what, source in
		{
			morsel = dish(KIND.Banchan, "Banchan", { Food = 3, FoodItem = "Spinach" }),
			side = dish(KIND.Side, "GarlicDish", { FoodItem = "Garlic" }),
			spoonful = dish(KIND.Stew, "Stew", { Food = 2, FoodItem = "KimchiJjigae" }),
		}
	do
		local kind = if what == "side" then I.Side elseif what == "spoonful" then I.Spoonful else I.Morsel
		for i, p in longBuilt(source, kind) do
			eq(p.Size, Vector3.new(2, 0.02, 0.02) * k * HELD_SCALE, what .. " part " .. i .. " fitted")
			near(
				tip:ToObjectSpace(p.CFrame).x,
				(i - 2) * PIECE_SPREAD * k * HELD_SCALE,
				what .. " part " .. i .. " centred"
			)
		end
	end
end)

test("a frozen grill piece's entry is its own Piece at the tips, in the hand through holdWhole", function()
	local world = newWorld()
	table.clear(builds)
	local entry = dish(V.Piece, RECIPE.Piece, { FoodItem = "Galbi", Frozen = true })
	local char = character(CFrame.identity)
	eq(world.holdWhole(char, entry, CHOPSTICKS, I.Piece), entry, "the entry is what is held")
	eq(#builds, 1, "its recipe built once")
	eq(builds[1].recipe, RECIPE.Piece, "the Piece recipe")
	eq(builds[1].attrs[A.FoodItem], "Galbi", "on its own attributes")
	local pair = world.copies[entry]
	assert(pair ~= nil, "the pair is the entry's held copy")
	eq(pair.Parent, char, "under the character")
	eq(world.holders[entry], char, "the character holds it")
	eq(entry:GetAttribute(A.Held), true, "the entry is Held (the clients hide it)")
	tipsPiece(pair)
	eq(world.trimHeld(char, 0.5), true, "a bite trims the piece at the tips")
	-- the record EatHand keeps: the entry itself, whole
	local rec = { model = entry, source = entry, whole = true }
	world.release(char, rec)
	eq(pair.Parent, nil, "back: the pair goes")
	eq(entry.Parent ~= nil, true, "the entry stays")
	eq(entry:GetAttribute(A.Held), nil, "and shows again")
	eq(world.copies[entry], nil, "no copy")
end)

test("consume takes a held grill piece's pair and its entry", function()
	local world = newWorld()
	local entry = dish(V.Piece, RECIPE.Piece, { FoodItem = "Galbi", Frozen = true })
	world.holdWhole(character(CFrame.identity), entry, CHOPSTICKS, I.Piece)
	local pair = world.copies[entry]
	world.consume(entry)
	eq(pair.Parent, nil, "the pair goes")
	eq(entry.Parent, nil, "and the entry")
end)

test("a food with no kind and no model of its own shows the plain morsel, warned once", function()
	local world = newWorld()
	table.clear(builds)
	local function plainWarnings()
		local n = 0
		for _, w in warnings do
			n += if string.find(w, "plain morsel", 1, true) ~= nil then 1 else 0
		end
		return n
	end
	local before = plainWarnings()
	local source = dish(KIND.Banchan, "Banchan", { Food = 1 })
	for _ = 1, 2 do
		local copy = world.toolModel(source, CHOPSTICKS, I.Strip)
		eq(copy:FindFirstChild(PART.Morsel):IsA("BasePart"), true, "the plain morsel")
	end
	eq(plainWarnings(), before + 1, "warned once for the kind")
	-- a pick that names no kind (EatHold's) is the same fallback, warned once for itself
	for _ = 1, 2 do
		local held = world.holdFood(character(CFrame.identity), source, nil)
		eq(held:FindFirstChild(PART.Morsel):IsA("BasePart"), true, "held plain")
	end
	eq(plainWarnings(), before + 2, "and once with no kind")
	eq(#builds, 0, "no recipe built")
end)

test("a recipe that errors is warned with its message, the plain morsel shown", function()
	local world = newWorld()
	local before = #warnings
	local source = dish(KIND.Plate, "Plate", { FoodItem = "Japchae" })
	local real = portionLook
	portionLook = function()
		error("no pivot to read")
	end
	local copy = world.toolModel(source, CHOPSTICKS, I.Morsel)
	portionLook = real
	eq(copy:FindFirstChild(PART.Morsel):IsA("BasePart"), true, "the plain morsel")
	eq(#warnings, before + 1, "warned")
	assert(string.find(warnings[#warnings], "no pivot to read", 1, true) ~= nil, "says why")
end)

-- the parts of a held model with this name
local function named(copy, name)
	local n = 0
	for _, d in copy:GetDescendants() do
		if d.Name == name then
			n += 1
		end
	end
	return n
end
test("chopsticks do it all (brief 74 item 35): every held food rides a pair of chopsticks", function()
	local world = newWorld()
	local sticks = world.toolModel(portionEntry("KimchiJjigae"), CHOPSTICKS, "Spoonful")
	eq(named(sticks, PART.Chopstick), 2, "a spoonful on two chopsticks")
	for _, d in sticks:GetDescendants() do
		if d.Name == PART.Chopstick then
			eq(d:GetAttribute(KIT.Food.Tools.UtensilAttribute), true, "each stick marked the utensil's")
		end
	end
	eq(
		named(world.holdFood(character(CFrame.identity), Instance.new("Folder"), nil), PART.Chopstick),
		2,
		"nil: chopsticks"
	)
end)

test("the held chopsticks are the holder's cosmetic: toolModel's flairId, holdFood's world.flairOf", function()
	local world = newWorld()
	table.clear(HeldTools.flairs)
	world.toolModel(portionEntry("Japchae"), CHOPSTICKS, "Morsel", "chopsticks_copper")
	world.toolModel(portionEntry("Japchae"), CHOPSTICKS, "Morsel")
	world.holdFood(character(CFrame.identity), Instance.new("Folder"), nil)
	function world.flairOf(_char)
		return "jade_chopsticks"
	end
	world.holdFood(character(CFrame.identity), Instance.new("Folder"), nil)
	eq(table.concat(HeldTools.flairs, ","), "chopsticks_copper,house,house,jade_chopsticks", "each pair's look")
end)

-- brief 72 (docs/detail-notes/72/runtime-switch.md 2.6): a held drink's fill and a meshed food's bites
local FOAM_CROWN = "FoamCrown" -- FoodModelKit.PART's, a beer's head
-- a beer's look: a glass, its liquid, its foam and its crown, each of the three with setFill's full pose
function foamLook()
	local model = drinkLook(2)
	for i, name in { PART.Liquid, PART.Foam, FOAM_CROWN } do
		local p = model:FindFirstChild(name)
		if p == nil then
			p = Instance.new("Part")
			p.Name = name
			p.Size = Vector3.new(0.8, 0.1, 0.8)
			p.CFrame = CFrame.new(1, 3 + i * 0.1, 3)
			p.Parent = model
		end
		p:SetAttribute(MODEL_ATTR.RelCF, CFrame.new(0, i * 0.1, 0))
	end
	return model
end
-- a meshed food's look: a drink look carrying MESHED
function meshedLook()
	local model = drinkLook(1)
	model:SetAttribute(MESHED, "test_item")
	return model
end
local function heldEntry(recipe)
	local entry = Instance.new("Folder")
	entry:SetAttribute(A.Recipe, recipe)
	entry.Parent = Instance.new("Folder")
	return entry
end

test("a held copy's setFill restages it, then moves its liquid and every rider off their welds, then welds them back", function()
	local world = newWorld()
	local char = character(CFrame.new(0, 0, 0))
	local entry = heldEntry(FOAM_RECIPE)
	assert(world.hold(char, entry) ~= nil, "held")
	table.clear(MeshModels.log)
	world.setFill(entry, 0.5)
	eq(#MeshModels.log, 2, "a restage and a setFill")
	eq(MeshModels.log[1].what, "restage", "restaged first")
	eq(MeshModels.log[1].attrs[A.Fill], 0.5, "restaged to the fill")
	eq(MeshModels.log[2].what, "setFill", "then filled")
	eq(MeshModels.log[2].riders, 3, "the liquid, the foam and the crown carry RelCF")
	eq(MeshModels.log[2].welded, 0, "none welded while setFill moves them")
	local copy = char:FindFirstChild(V.HeldName)
	for _, name in { PART.Liquid, PART.Foam, FOAM_CROWN } do
		assert(copy:FindFirstChild(name):FindFirstChild(PART.HeldWeld) ~= nil, name .. " welded back")
	end
end)

test("a meshed held food keeps its size across its bite stages, restaged to the bites left", function()
	local world = newWorld()
	local char = character(CFrame.new(0, 0, 0))
	assert(world.hold(char, heldEntry(MESHED_RECIPE)) ~= nil, "held")
	local copy = char:FindFirstChild(V.HeldName)
	local sizes = {}
	for _, p in copy:GetChildren() do
		sizes[p.Name] = p.Size
	end
	for _, left in { 2, 1 } do
		table.clear(MeshModels.log)
		eq(world.trimHeld(Stage.again(char), left / 3, left), true, "shown at " .. left .. " left")
		eq(#MeshModels.log, 1, "one restage")
		eq(MeshModels.log[1].attrs[Hand.ATTR.EntryBitesLeft], left, "restaged to " .. left .. " bites left")
		for _, p in copy:GetChildren() do
			eq(p.Size, sizes[p.Name], p.Name .. " keeps its size")
		end
	end
end)

test("a dressed held root with no bite stages restages its bitten meshed child, not the root", function()
	local world = newWorld()
	local char = character(CFrame.new(0, 0, 0))
	assert(world.hold(char, heldEntry(MESHED_RECIPE)) ~= nil, "held")
	local copy = char:FindFirstChild(V.HeldName)
	copy:SetAttribute(NO_BITES, true)
	local morsel = Instance.new("Model")
	morsel.Name = PART.Morsel
	morsel:SetAttribute(MESHED, "test_morsel")
	morsel.Parent = copy
	table.clear(MeshModels.log)
	eq(world.trimHeld(Stage.again(char), 1 / 3, 1), true, "shown at 1 left")
	eq(#MeshModels.log, 1, "one restage")
	eq(MeshModels.log[1].model, morsel, "the morsel is restaged")
end)

test("a meshed held food with no bite stages is scaled at each bite as a parts one is, never restaged", function()
	local world = newWorld()
	local char = character(CFrame.new(0, 0, 0))
	assert(world.hold(char, heldEntry(SLAB_RECIPE)) ~= nil, "held")
	local copy = char:FindFirstChild(V.HeldName)
	local sizes = {}
	for _, p in copy:GetChildren() do
		sizes[p.Name] = p.Size
	end
	for _, left in { 2, 1 } do
		table.clear(MeshModels.log)
		local scale = left / 3
		eq(world.trimHeld(Stage.again(char), scale, left), true, "shown at " .. left .. " left")
		eq(#MeshModels.log, 0, "no restage")
		for _, p in copy:GetChildren() do
			eq(p.Size, sizes[p.Name] * scale, p.Name .. " at " .. left .. " thirds of its size")
		end
	end
end)

-- brief 40: the held copy at HeldScale, seated by its kept grip box, alike at every equip, back at table size dropped
local T = KIT.Food.Tools
-- a drink look whose liquid carries setFill's full pose and height, as FoodModelKit.seal leaves them
local function sealedLook(height)
	local model = drinkLook(height)
	local liquid = model:FindFirstChild(PART.Liquid)
	liquid:SetAttribute(MODEL_ATTR.RelCF, CFrame.new(0, 0.4, 0))
	liquid:SetAttribute(MODEL_ATTR.FullH, height * 0.5)
	return model
end

test("a drink's Tool copy is HeldScale times its table size, its liquid's setFill pose and height with it", function()
	local world = newWorld()
	local copy = world.toolLook(sealedLook(2), "Glass")
	local glass, liquid = copy:FindFirstChild("Glass"), copy:FindFirstChild(PART.Liquid)
	eq(glass.Size, Vector3.new(1, 2, 1) * HELD_SCALE, "the glass")
	eq(liquid.Size, Vector3.new(0.8, 1, 0.8) * HELD_SCALE, "the liquid")
	eq(glass.CFrame:ToObjectSpace(liquid.CFrame), CFrame.new(0, 0.4 * HELD_SCALE, 0), "the liquid's place")
	eq(liquid:GetAttribute(MODEL_ATTR.RelCF), CFrame.new(0, 0.4 * HELD_SCALE, 0), "setFill's full pose")
	eq(liquid:GetAttribute(MODEL_ATTR.FullH), 2 * 0.5 * HELD_SCALE, "setFill's full height")
	eq(copy:GetAttribute(T.ScaleAttribute), HELD_SCALE, "its scale kept on it")
	eq(copy:GetAttribute(T.GripKindAttribute), "Glass", "its kind kept on it")
	eq(copy:GetAttribute(T.GripSizeAttribute), Vector3.new(1, 2, 1) * HELD_SCALE, "its grip box round its parts")
end)

test("a food's Tool copy keeps its utensil's size and grows only the food at the tip", function()
	local world = newWorld()
	local copy = world.toolModel(Instance.new("Folder"), CHOPSTICKS, I.Strip) -- a source nothing lays as: the plain morsel
	local C, M = V.Chopsticks, V.Morsel
	for _, d in copy:GetDescendants() do
		if d.Name == PART.Chopstick then
			eq(d.Size, Vector3.new(C.W, C.W, C.L), "a chopstick at its own size")
		end
	end
	local morsel = copy:FindFirstChild(PART.Morsel)
	eq(morsel.Size, Vector3.new(M.W, M.H, M.L) * HELD_SCALE, "the morsel at HeldScale")
	eq(morsel.CFrame, CFrame.new(0, 0, -C.L), "still at the tip")
	eq(copy:GetAttribute(T.GripSizeAttribute), morsel.Size, "its grip box round the food only")
end)

test("repeated equips seat the copy alike: one grip weld, the kept grip untouched", function()
	local world = newWorld()
	local entry = Instance.new("Folder")
	entry.Parent = Instance.new("Folder")
	local tool = toolWith(world.toolLook(sealedLook(2), "Bottle"))
	local char = character(CFrame.new(1, 2, 3))
	local kept = tool:FindFirstChild(V.HeldName):GetAttribute(T.GripAttribute)
	eq(world.gripModel(char, entry, tool:FindFirstChild(V.HeldName)), true, "first grip")
	local first = tool:FindFirstChild(V.HeldName):GetPivot()
	eq(world.gripModel(Stage.again(char), entry, tool:FindFirstChild(V.HeldName)), true, "gripped again")
	eq(tool:FindFirstChild(V.HeldName):GetPivot(), first, "the same seat")
	world.letGo(char, entry)
	eq(world.gripModel(char, entry, tool:FindFirstChild(V.HeldName)), true, "equipped again")
	local copy = tool:FindFirstChild(V.HeldName)
	eq(copy:GetPivot(), first, "the same seat after a stow")
	eq(grips(copy.PrimaryPart), 1, "one grip weld")
	eq(copy:GetAttribute(T.GripAttribute), kept, "the kept grip box never rewritten")
end)

test("a LEFT-HANDED player's copy is welded to the left hand (R15 and R6)", function()
	for _, r6 in { false, true } do
		local world = newWorld()
		local entry = Instance.new("Folder")
		local copy = world.toolLook(sealedLook(2), "Glass")
		local hand = CFrame.new(2, 0, 0)
		local char = character(hand, r6)
		eq(world.gripModel(char, entry, copy, true), true, "gripped")
		local name = if r6 then V.GripPartLeftR6 else V.GripPartLeft
		eq(copy.PrimaryPart:FindFirstChild(PART.HeldGrip).Part0, char:FindFirstChild(name), "welded to " .. name)
		eq(copy:GetPivot(), hand * LEFT_AT * seatOf(copy, false, true, r6), "seated at the left hand")
	end
end)

test("switching LEFT-HANDED with the copy out moves its one weld to the other hand and back", function()
	local world = newWorld()
	local entry = Instance.new("Folder")
	local tool = toolWith(world.toolLook(sealedLook(2), "Glass"))
	local char = character(CFrame.identity)
	eq(world.gripModel(char, entry, tool:FindFirstChild(V.HeldName)), true, "out in the right hand")
	eq(world.gripModel(Stage.again(char), entry, tool:FindFirstChild(V.HeldName), true), true, "switched")
	local copy = tool:FindFirstChild(V.HeldName)
	eq(grips(copy.PrimaryPart), 1, "one grip weld")
	eq(copy.PrimaryPart:FindFirstChild(PART.HeldGrip).Part0, char:FindFirstChild(V.GripPartLeft), "at the left hand")
	eq(world.gripModel(Stage.again(char), entry, tool:FindFirstChild(V.HeldName), false), true, "switched back")
	copy = tool:FindFirstChild(V.HeldName)
	eq(grips(copy.PrimaryPart), 1, "still one grip weld")
	eq(copy.PrimaryPart:FindFirstChild(PART.HeldGrip).Part0, char:FindFirstChild(V.GripPart), "at the right hand")
end)

test("posed only with the hand's hold uploaded: the right's or the left's own", function()
	local world = newWorld()
	local copy = world.toolLook(sealedLook(2), "Glass")
	local char = character(CFrame.identity)
	KIT.Npc.Anim[HOLD] = 1
	eq(world.gripModel(char, Instance.new("Folder"), copy, false), true, "right gripped")
	eq(copy:GetPivot(), seatOf(copy, true, false), "the right hand posed")
	eq(seatOf(copy, true, false) == seatOf(copy, false, false), false, "the hold seats it apart from the hanging arm")
	eq(world.gripModel(char, Instance.new("Folder"), copy, true), true, "left gripped")
	eq(copy:GetPivot(), LEFT_AT * seatOf(copy, false, true), "the left hand hanging: its own hold not uploaded")
	KIT.Npc.Anim[HOLD] = 0
	local r6 = character(CFrame.identity, true)
	KIT.Npc.Anim[HOLD] = 1
	eq(world.gripModel(r6, Instance.new("Folder"), copy, false), true, "R6 gripped")
	eq(copy:GetPivot(), seatOf(copy, false, false, true), "R6's arm never posed")
	KIT.Npc.Anim[HOLD] = 0
end)

test("a dropped copy goes back to its table size, once however often asked", function()
	local world = newWorld()
	local copy = world.toolLook(sealedLook(2), "Glass")
	for _ = 1, 2 do
		eq(world.toolScale(copy, 1), true, "scaled back")
		eq(copy:FindFirstChild("Glass").Size, Vector3.new(1, 2, 1), "the glass at its table size")
		eq(copy:FindFirstChild(PART.Liquid).Size, Vector3.new(0.8, 1, 0.8), "the liquid at its table size")
		eq(copy:FindFirstChild(PART.Liquid):GetAttribute(MODEL_ATTR.FullH), 1, "setFill's full height at the table's")
	end
	local food = world.toolModel(Instance.new("Folder"), CHOPSTICKS, I.Strip) -- a source nothing lays as: the plain morsel
	eq(world.toolScale(food, 1), true, "the food scaled back")
	local M = V.Morsel
	eq(food:FindFirstChild(PART.Morsel).Size, Vector3.new(M.W, M.H, M.L), "the morsel at its table size")
end)

-- ---------------------------------------------------------------- the fist: the hand's grip attachment
-- the grip attachments put on a character's hands (each its own place, the left the right's mirror)
local RIGHT_FIST, LEFT_FIST = Vector3.new(0.1, -0.15, 0.05), Vector3.new(-0.1, -0.15, 0.05)
local function withFists(char, r6)
	local names = if r6 then { V.GripPartR6, V.GripPartLeftR6 } else { V.GripPart, V.GripPartLeft }
	for i, at in { RIGHT_FIST, LEFT_FIST } do
		local a = Instance.new("Attachment")
		a.Name = if i == 1 then V.GripAttachment else V.GripAttachmentLeft
		a.Position = at
		a.Parent = char:FindFirstChild(names[i])
	end
	return char
end
-- a stand-in Players whose one player owns every character, LEFT-HANDED when left
local function playersFor(left: boolean)
	local player = Instance.new("Player")
	player:SetAttribute(KIT.Food.Hand.LeftHandedAttr, left)
	return {
		GetPlayerFromCharacter = function()
			return player
		end,
	}
end

test("a Tool's copy is seated from the hand's grip attachment (R15 and R6), the left from its own", function()
	for _, r6 in { false, true } do
		for _, left in { false, true } do
			local world = newWorld()
			local copy = world.toolLook(sealedLook(2), "Glass")
			local hand = CFrame.new(1, 2, 3)
			local char = withFists(character(hand, r6), r6)
			eq(world.gripModel(char, Instance.new("Folder"), copy, left), true, "gripped")
			local fist = list(if left then LEFT_FIST else RIGHT_FIST)
			local at = if left then hand * LEFT_AT else hand
			eq(copy:GetPivot(), at * seatOf(copy, false, left, r6, fist), "seated from the fist")
			eq(copy:GetPivot() == at * seatOf(copy, false, left, r6), false, "apart from the box-clear seat")
		end
	end
end)

test("hold and holdFood put the copy at the hanging-arm offset from the fist, not the hand's centre", function()
	local hand = CFrame.new(4, 1, -2)
	local bare, fisted = newWorld(), newWorld()
	local a = Instance.new("Folder")
	a.Parent = Instance.new("Folder")
	local b = Instance.new("Folder")
	b.Parent = Instance.new("Folder")
	bare.hold(character(hand), a)
	fisted.hold(withFists(character(hand)), b)
	eq(fisted.copies[b]:GetPivot(), bare.copies[a]:GetPivot() * CFrame.new(RIGHT_FIST), "hold: moved by the fist")
	local m1 = bare.holdFood(character(hand), Instance.new("Folder"), nil)
	local m2 = fisted.holdFood(withFists(character(hand)), Instance.new("Folder"), nil)
	eq(m2:GetPivot(), m1:GetPivot() * CFrame.new(RIGHT_FIST), "holdFood: the utensil's foot moved by the fist")
end)

test("a LEFT-HANDED player's hand hold is in the left hand, from its fist; an NPC's in the right", function()
	local hand = CFrame.new(0, 2, 0)
	for _, case in { { left = true, part = V.GripPartLeft }, { left = false, part = V.GripPart } } do
		local world, bare = newWorld(playersFor(case.left)), newWorld(playersFor(case.left))
		local char = withFists(character(hand))
		local model = world.holdFood(char, Instance.new("Folder"), nil)
		local weld = model.PrimaryPart:FindFirstChild(PART.HeldGrip)
		eq(weld.Part0, char:FindFirstChild(case.part), "welded to " .. case.part)
		local plain = bare.holdFood(character(hand), Instance.new("Folder"), nil)
		local fist = if case.left then LEFT_FIST else RIGHT_FIST
		eq(model:GetPivot(), plain:GetPivot() * CFrame.new(fist), "from that hand's fist")
	end
	local npc = newWorld()
	local char = withFists(character(hand))
	local model = npc.holdFood(char, Instance.new("Folder"), nil)
	eq(model.PrimaryPart:FindFirstChild(PART.HeldGrip).Part0, char:FindFirstChild(V.GripPart), "no player: right")
end)

test("a hand with no grip attachment is warned once, and held from its centre", function()
	local world = newWorld()
	local before = #warnings
	world.holdFood(character(CFrame.identity), portionEntry("Japchae"), nil)
	world.holdFood(character(CFrame.identity), portionEntry("Japchae"), nil)
	eq(#warnings, before + 1, "warned once")
	assert(string.find(warnings[#warnings], "grip attachment", 1, true) ~= nil, "says why")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_grip: " .. table.concat(failed, "; "))
end
