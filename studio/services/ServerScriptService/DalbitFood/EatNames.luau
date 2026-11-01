--!strict
-- Eat's names (part of Eat; brief 31 B0): the one constant table for the strings Eat and its modules (EatHold, EatFood,
-- EatDrinks, EatWorld, EatHeldModel) compare or look up that Kit does not name. Pure, no requires.
--
--   EatNames.ACT      the acts, the Act remote's first argument: Interact.ACTS by name (EatHold.new checks they match)
--   EatNames.HELD     the held kinds (HeldKind): Interact's, the kinds a picked item becomes (Interact.heldKindOf)
--   EatNames.KIND     the FoodKind values Eat tells apart (Kit.Food.Eat.KindAttribute's values)
--   EatNames.WHY      the reasons Eat itself gives for an act that does not stand (Interact.check gives the rest)
--   EatNames.PART     part and weld names: FoodModels' liquid and foam (on a glass's or bottle's copy), the
--                     chopsticks' parts, the held model's welds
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
})

EatNames.WHY = table.freeze({
	rate = "rate",
	noHand = "noHand",
	noBottle = "noBottle",
	emptyBottle = "emptyBottle",
	busy = "busy",
})

EatNames.PART = table.freeze({
	Liquid = "Liquid",
	Foam = "Foam",
	Chopstick = "Chopstick",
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
})

EatNames.CONFIG = table.freeze({
	Anims = "Anims", -- Kit.Food.Eat's anims table, published as AnimPrefix .. act
	AnimPrefix = "Anim_",
	Separator = "_", -- a table's scalar entry: <name>_<key>
	GrillJson = "GrillJson", -- Kit.Food.Grill, JSON-encoded
})

return table.freeze(EatNames)
