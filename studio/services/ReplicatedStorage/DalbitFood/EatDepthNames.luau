--!strict
-- The names eating with depth shares (brief 74; docs/detail-notes/74/eating-depth-design.md): the attributes it writes,
-- its remotes, the moments a bite sends, the sauces, the grades and the wrap ingredient tokens. Pure Luau with no Roblox
-- API; it requires only Hand, whose remote class it reuses. The values behind the names are Kit.Food.Eat (Hot, Word,
-- React, Full, Flash, Etiquette, Summary, Hints), Kit.Food.Wraps, Kit.Food.Tools.ToolAttr (Grade, HotUntil) and
-- Kit.Profile (Earn, Perfect, Bond).
--
--   EatDepthNames.ATTR        attribute names: on a carried piece or wrap entry WrapOf (the encoded contents,
--                             WrapRules.encode), Sauce (a SAUCE value, the latest dip's), CooledAt (server time a hot piece
--                             was blown cool) and WrapPerfect (a PERFECT piece is inside); on a tablet Model Summary (JSON)
--                             and SummaryAt (server time it was written); on a player MealFullAt (server time the meal
--                             passed Kit.Food.Eat.Full.Bites)
--   EatDepthNames.REMOTE      the remotes under ReplicatedStorage.DalbitFood.Remotes: BiteMoment (server to all clients:
--                             (char, Moment)), WrapBook (server to its own player: the found classic ids) and OwnMoon
--                             (server to its own player alone: (summaryAt, moon), the MOON that player earned at the
--                             meal whose summary was written at summaryAt; MOON is private, so it never rides the
--                             shared Summary attribute: FoodBondWorld.checked fires it at CHECK and again as a later
--                             grant of that meal lands, and the tablet shows it only where its SummaryAt matches)
--   EatDepthNames.REMOTE_CLASS each remote's class (all RemoteEvents)
--   EatDepthNames.MOMENT      what a bite was: Perfect, NewWrap or Bite (any other)
--   EatDepthNames.SAUCE       the dipping dish's wells: Gireum (sesame oil and salt), Ssamjang; NONE the classics' "no sauce"
--   EatDepthNames.GRADE       a piece's grade (BiteRules.grade): Perfect, Done, Burnt, Under
--   EatDepthNames.INGREDIENT  the wrap ingredient tokens (WrapRules): the meats and the extras
--   EatDepthNames.HINT        the hint ids (Kit.Settings.Hints.Ids)
--   EatDepthNames.GRANT       the grant id prefixes of the meal's play MOON (ProfileApi.grantPlay ids): Bond, Perfect (PERFECT
--                             pieces) and Wrap (new classics), each followed by what makes the id once per meal or wrap
--   EatDepthNames.SECTION     the wrap book's profile section (ProfileApi.section): Wraps its name, Found the key holding
--                             { [classic id] = true }
--   EatDepthNames.STAT        the profile counter a new classic bumps (Kit.Profile.Counters): WrapsFound
--   EatDepthNames.NPC_REACT   an NPC diner's reaction to the table's etiquette (BondRules): Laugh, Tilt
-- Types: Moment, MomentKind, Sauce, Grade, Ingredient, HintId, NpcReact.
-- ModuleScript at ReplicatedStorage.DalbitFood.EatDepthNames. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/EatDepthNames.luau.

local Hand = require("./Hand")

export type MomentKind = "Perfect" | "NewWrap" | "Bite"
-- one bite as everyone nearby hears it: its kind and the reaction (a Kit.Food.Eat.React.Sounds key) to play at the eater
export type Moment = { kind: MomentKind, reaction: string? }
export type Sauce = "Gireum" | "Ssamjang"
export type Grade = "Perfect" | "Done" | "Burnt" | "Under"
export type Ingredient =
	"PorkBelly"
	| "PorkNeck"
	| "PorkJowl"
	| "Brisket"
	| "HanwooRibeye"
	| "HanwooGalbi"
	| "YangnyeomGalbi"
	| "Bulgogi"
	| "MoonriseCut"
	| "Garlic"
	| "Mushroom"
	| "GrilledKimchi"
	| "Kimchi"
	| "BeanSprouts"
	| "Spinach"
	| "BraisedPotato"
export type HintId = "Eat" | "Wrap" | "Blow"
export type NpcReact = "Laugh" | "Tilt"

local EatDepthNames = {}

EatDepthNames.ATTR = table.freeze({
	WrapOf = "WrapOf",
	Sauce = "Sauce",
	CooledAt = "CooledAt",
	WrapPerfect = "WrapPerfect",
	Summary = "Summary",
	SummaryAt = "SummaryAt",
	MealFullAt = "MealFullAt",
})

EatDepthNames.REMOTE = table.freeze({
	BiteMoment = "BiteMoment",
	WrapBook = "WrapBook",
	OwnMoon = "OwnMoon",
})

local EVENT = Hand.REMOTE_CLASS[Hand.REMOTE.Hand]
EatDepthNames.REMOTE_CLASS = table.freeze({
	[EatDepthNames.REMOTE.BiteMoment] = EVENT,
	[EatDepthNames.REMOTE.WrapBook] = EVENT,
	[EatDepthNames.REMOTE.OwnMoon] = EVENT,
} :: { [string]: string })

EatDepthNames.MOMENT = table.freeze({
	Perfect = "Perfect" :: MomentKind,
	NewWrap = "NewWrap" :: MomentKind,
	Bite = "Bite" :: MomentKind,
})

EatDepthNames.SAUCE = table.freeze({
	Gireum = "Gireum" :: Sauce,
	Ssamjang = "Ssamjang" :: Sauce,
})
EatDepthNames.NONE = "None"

EatDepthNames.GRADE = table.freeze({
	Perfect = "Perfect" :: Grade,
	Done = "Done" :: Grade,
	Burnt = "Burnt" :: Grade,
	Under = "Under" :: Grade,
})

EatDepthNames.INGREDIENT = table.freeze({
	PorkBelly = "PorkBelly" :: Ingredient,
	PorkNeck = "PorkNeck" :: Ingredient,
	PorkJowl = "PorkJowl" :: Ingredient,
	Brisket = "Brisket" :: Ingredient,
	HanwooRibeye = "HanwooRibeye" :: Ingredient,
	HanwooGalbi = "HanwooGalbi" :: Ingredient,
	YangnyeomGalbi = "YangnyeomGalbi" :: Ingredient,
	Bulgogi = "Bulgogi" :: Ingredient,
	MoonriseCut = "MoonriseCut" :: Ingredient,
	Garlic = "Garlic" :: Ingredient,
	Mushroom = "Mushroom" :: Ingredient,
	GrilledKimchi = "GrilledKimchi" :: Ingredient,
	Kimchi = "Kimchi" :: Ingredient,
	BeanSprouts = "BeanSprouts" :: Ingredient,
	Spinach = "Spinach" :: Ingredient,
	BraisedPotato = "BraisedPotato" :: Ingredient,
})

EatDepthNames.HINT = table.freeze({
	Eat = "Eat" :: HintId,
	Wrap = "Wrap" :: HintId,
	Blow = "Blow" :: HintId,
})

EatDepthNames.GRANT = table.freeze({
	Bond = "bond:",
	Perfect = "perfect:",
	Wrap = "wrap:",
})

EatDepthNames.SECTION = table.freeze({
	Wraps = "wraps",
	Found = "found",
})

EatDepthNames.STAT = table.freeze({
	WrapsFound = "wrapsFound",
})

EatDepthNames.NPC_REACT = table.freeze({
	Laugh = "Laugh" :: NpcReact,
	Tilt = "Tilt" :: NpcReact,
})

return table.freeze(EatDepthNames)
