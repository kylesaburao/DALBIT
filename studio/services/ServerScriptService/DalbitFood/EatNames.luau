--!strict
-- Eat's names (part of Eat; brief 31 B0): the one constant table for the strings Eat and its modules (EatHold, EatFood,
-- EatDrinks, EatWorld, EatHeldModel) compare or look up that Kit does not name. Pure, no requires.
--
--   EatNames.ACT      the acts: Interact.ACTS by name (EatHold.new checks they match); the Act remote takes only
--                     Eat.REMOTE_ACT's
--   EatNames.HELD     the held kinds (HeldKind): Interact's, the kinds a picked item becomes (Interact.heldKindOf)
--   EatNames.KIND     the FoodKind values Eat tells apart (Kit.Food.Eat.KindAttribute's values)
--   EatNames.RECIPE   the recipes the hand reads and lays (EatHand, EatHandWorld)
--   EatNames.ARG      the shapes of a hand act's arguments (Eat.HAND, HandServer)
--   EatNames.WHY      the reasons Eat itself gives for an act that does not stand (Interact.check gives the rest)
--   EatNames.PART     part and weld names: FoodModels' liquid and foam (on a glass's or bottle's copy), the
--                     held utensil's parts (the chopsticks', the tongs', the spoon's handle and bowl), the held
--                     model's welds
--   EatNames.RIG      the character's root part and Humanoid (a class name)
--   EatNames.MODULE   the ModuleScripts and folders Eat.connect requires
--   EatNames.CONFIG   the published Configuration's derived attribute names (Eat.publish; FoodClient reads them)
local EatNames = {}

EatNames.ACT = table.freeze({
	pick = "pick",
	bite = "bite",
	sip = "sip",
	pour = "pour",
	toast = "toast",
	drop = "drop",
})

EatNames.HELD = table.freeze({
	Food = "Food",
	Glass = "Glass",
	Bottle = "Bottle",
})

EatNames.KIND = table.freeze({
	Glass = "Glass",
	Bottle = "Bottle",
	Banchan = "Banchan",
	Stew = "Stew",
	Meat = "Meat",
	Plate = "Plate",
	Side = "Side", -- FoodRules.KIND.Side
	Rice = "Rice",
	Morsel = "Morsel", -- what the hand laid on a plate (EatHandWorld.laidAttrs' FoodKind: lifted again carried)
})

-- the recipes the hand reads (HandRules.lift's names) and lays (EatHandWorld: a lifted grill piece, and a leaf, morsel,
-- side or wrap set down off its dish or hand, by its Hand.ITEM kind); every one is a client recipe (FoodRecipes' or
-- SettingRecipes')
EatNames.RECIPE = table.freeze({
	ToolRest = "ToolRest",
	Basket = "Basket",
	LettuceLeaf = "Leaf", -- FoodSides.NAME.Leaf
	WaterBottle = "WaterBottle",
	Piece = "Piece",
	Leaf = "Leaf",
	Morsel = "Morsel", -- FoodSides.NAME.Morsel
	Side = "Side", -- FoodSides.NAME.Side
	Wrap = "Wrap", -- FoodSides.NAME.Wrap
})

-- the shapes of a hand act's arguments (Eat.HAND's rows; HandServer decodes and checks each): a table key, a name, an
-- optional name, a finite number, an optional Vector3, a pour target (two values: a table key and an entry id, or
-- Hand.TARGET.Held and a diner's name), an entry (two values: a table key and an entry id; never a held glass), a
-- diner's character Model
EatNames.ARG = table.freeze({
	Key = "key",
	Name = "string",
	OptName = "string?",
	Number = "number",
	OptVector = "vector?",
	Target = "target",
	Entry = "entry",
	Diner = "diner",
})

EatNames.WHY = table.freeze({
	rate = "rate",
	noHand = "noHand",
	noBottle = "noBottle",
	emptyBottle = "emptyBottle",
	emptyGlass = "emptyGlass", -- Interact.check's sip refusal for a glass with nothing in it (HandServer tells the player)
	busy = "busy",
	far = "far", -- Interact.check's out-of-reach refusal, the drinks' mix's too
	notRemote = "notRemote", -- an act the Act remote does not take (Eat.REMOTE_ACT): the hand's and the tools' remotes do
})

EatNames.PART = table.freeze({
	Liquid = "Liquid",
	Foam = "Foam",
	Chopstick = "Chopstick", -- each stick of the held chopsticks (HeldUtensil)
	Tong = "Tong", -- each arm of the held tongs
	SpoonHandle = "SpoonHandle", -- the held spoon's handle
	SpoonBowl = "SpoonBowl", -- the held spoon's bowl at its tip
	Morsel = "Morsel",
	HeldWeld = "HeldWeld",
	HeldGrip = "HeldGrip",
})

EatNames.RIG = table.freeze({
	Root = "HumanoidRootPart",
	Humanoid = "Humanoid",
})

EatNames.MODULE = table.freeze({
	Build = "DalbitBuild", -- ServerStorage.DalbitBuild, which holds Kit
	Kit = "Kit",
	Interact = "Interact",
	Grill = "Grill",
	FoodModels = "FoodModels",
	TableItems = "TableItems",
	TableDetail = "TableDetail",
	FoodRecipes = "FoodRecipes",
	Toast = "Toast",
	EatWorld = "EatWorld",
	EatHeldModel = "EatHeldModel",
	Hand = "Hand",
	HandRules = "HandRules",
	HandTarget = "HandTarget",
	Spots = "Spots",
	HandServer = "HandServer",
	MenuData = "MenuData",
	ToolRules = "ToolRules",
	ToolNames = "ToolNames",
	Scope = "Scope",
	EatHandWorld = "EatHandWorld",
	ToolGrip = "ToolGrip", -- the one owner of where a held item sits on a hand (the bars' coupe finds it too)
	DropRules = "DropRules",
	Shared = "DalbitShared", -- ReplicatedStorage.DalbitShared, which holds Limiter and SayOnce
	Limiter = "Limiter",
	SayOnce = "SayOnce",
})

EatNames.CONFIG = table.freeze({
	Anims = "Anims", -- Kit.Food.Eat's anims table, published as AnimPrefix .. act
	AnimPrefix = "Anim_",
	Separator = "_", -- a table's scalar entry: <name>_<key>
	GrillJson = "GrillJson", -- Kit.Food.Grill, JSON-encoded
})

return table.freeze(EatNames)
