--!strict
-- Food's names (part of the food loop, Food.server): the one constant table for the strings Food.server and its modules
-- (FoodWorld, FoodState, FoodLay, FoodGrill, FoodTablets, FoodSittings, FoodMeals, FoodHooks, FoodMoves) look up or
-- compare that Kit does not name. Pure, no requires.
--
--   FoodNames.MODULE   the ModuleScripts, folders and Instances Food.server finds: its own modules, the shared ones
--                      under ReplicatedStorage.DalbitFood, the NPC runtime's, Kit's folder, Workspace.Dalbit's Building
--   FoodNames.RIG      the character's root part and Humanoid (a class name)
--   FoodNames.CLASS    the classes Food checks a found Instance against
--   FoodNames.KIND     the FoodKind values (Kit.Food.Detail.Attr.FoodKind) Food tells apart, and the GiftCard footprint
--   FoodNames.RECIPE   the TableItems recipes Food lays itself (a gift's card, a taken piece)
--   FoodNames.PREFIX   the name prefixes of a grill piece's slab (Piece_<id>) and a table's tablet (Tablet_<key>)
--   FoodNames.TRAY     the service-car tray's base part (FoodModels.tray's board)
--   FoodNames.GRILL_ACT the Grill remote's acts (its first argument): place a MeatPlate's piece, flip, take
--   FoodNames.DONE     the NPC grill act FoodGrill.npcGrill reports beside Grill.npcStep's (Grill.ACTION)
--   FoodNames.EVENT    the order event's and the perfect-piece event's names (OrderPlaced, PerfectPiece)
--   FoodNames.GIFT     a gift ticket's owner prefix, and FoodBus.sendGift's refusal reasons
local FoodNames = {}

FoodNames.MODULE = table.freeze({
	-- Food's own modules (ServerScriptService.DalbitFood)
	FoodWorld = "FoodWorld",
	FoodState = "FoodState",
	FoodLay = "FoodLay",
	FoodGrill = "FoodGrill",
	FoodTablets = "FoodTablets",
	FoodSittings = "FoodSittings",
	FoodMeals = "FoodMeals",
	FoodHooks = "FoodHooks",
	FoodMoves = "FoodMoves",
	Tables = "Tables",
	Setting = "Setting",
	FoodRules = "FoodRules",
	MenuServer = "MenuServer",
	Eat = "Eat",
	FoodGrillFor = "FoodGrillFor",
	-- ReplicatedStorage.DalbitTableside (REQUEST GRILL's rules), beside DalbitFood
	Tableside = "DalbitTableside",
	TablesideRules = "TablesideRules",
	TablesideConfig = "TablesideConfig",
	TablesideNames = "TablesideNames",
	-- ReplicatedStorage.DalbitLine (THE LINE's rules: the mark a cooked dish's payload carries)
	Line = "DalbitLine",
	LineRules = "LineRules",
	LineNames = "LineNames",
	-- ReplicatedStorage.DalbitFood and its modules
	Shared = "DalbitFood",
	Grill = "Grill",
	FoodModels = "FoodModels",
	TableItems = "TableItems",
	Stew = "Stew",
	FoodActRules = "FoodActRules",
	MenuData = "MenuData",
	Hand = "Hand",
	Scope = "Scope",
	Interact = "Interact",
	-- ServerScriptService.DalbitNpcs and its modules
	Npcs = "DalbitNpcs",
	FoodBus = "FoodBus",
	Kitchen = "Kitchen",
	-- ServerScriptService.DalbitProfile and its API
	Profile = "DalbitProfile",
	ProfileApi = "ProfileApi",
	-- ServerStorage.DalbitBuild.Kit and .BuildNames
	Build = "DalbitBuild",
	Kit = "Kit",
	BuildNames = "BuildNames",
	-- Workspace.Dalbit.Building
	Dalbit = "Dalbit",
	Building = "Building",
})

FoodNames.RIG = table.freeze({
	Root = "HumanoidRootPart",
	Humanoid = "Humanoid",
})

-- the classes Food checks a found Instance against (the MOON toast's RemoteEvent)
FoodNames.CLASS = table.freeze({
	RemoteEvent = "RemoteEvent",
	Model = "Model",
})

FoodNames.KIND = table.freeze({
	Meat = "Meat",
	Banchan = "Banchan",
	Stew = "Stew",
	GiftCard = "GiftCard",
})

FoodNames.RECIPE = table.freeze({
	GiftCard = "GiftCard",
	KitchenCard = "KitchenCard",
	Piece = "Piece",
})

FoodNames.PREFIX = table.freeze({
	Piece = "Piece_",
	Tablet = "Tablet_",
})

FoodNames.TRAY = table.freeze({
	Base = "Board",
})

FoodNames.GRILL_ACT = table.freeze({
	place = "place",
	flip = "flip",
	take = "take",
})

FoodNames.DONE = table.freeze({
	place = "place",
})

-- the BindableEvents Food makes under ServerStorage.<Kit.Food.Eat.ServerFolder> besides Kit's MealEvent, SpillEvent and
-- GiftEvent: Order fires (player, tableKey) when a tablet order is accepted (FoodHooks.onOrder); Perfect fires (player)
-- for each piece taken off a grill done that the player last placed or flipped, in their open meal (FoodMeals.noteChef)
FoodNames.EVENT = table.freeze({
	Order = "OrderPlaced",
	Perfect = "PerfectPiece",
})

FoodNames.GIFT = table.freeze({
	OwnerPrefix = "Gift:",
	OwnerSep = ":",
	NotATable = "NotATable",
	NobodySeated = "NobodySeated",
	UnknownItem = "UnknownItem",
	NotRunning = "NotRunning",
	NotServed = "NotServed",
	TooManyGifts = "TooManyGifts", -- the table holds Kit.Food.Menu.GiftMaxOpen unfinished gifts (GiftWord<Reason>)
})

return table.freeze(FoodNames)
