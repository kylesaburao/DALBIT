--!strict
-- The hand's protocol names and types (phase 6b3, brief 31 contracts C2 and C3; docs/detail-notes/6b/interfaces.md
-- "6b3"). Pure Luau with no Roblox API and no requires: the one definition of every act, reason, held kind, utensil and
-- held-state attribute name, shared by the hand client (6b3-A), Eat's server side (6b3-B) and the NPC routine (6b3-E).
-- Tuning values live in Kit.Food.Hand; this module holds names only.
--
--   Hand.ACT          the acts on Remotes.Hand: (seq, act, ...) as C2 lists them
--   Hand.REASON       why an act was refused, sent back on Remotes.HandResult (seq, ok, reason?); HandsFull is a pick
--                     or TAKE refused at Kit.Food.Tools.Max tools (brief 37; ToolNames.REASON reuses it)
--   Hand.ITEM         the kinds a hand can hold (HeldKind's values)
--   Hand.UTENSIL      the utensils (the Utensil attribute's values); Chopsticks is the resting default
--   Hand.UTENSIL_FOR  the utensil each item kind is held with (None: the item itself, a glass or bottle)
--   Hand.DRINKS       the drink kinds (C3): a glass, a cup, a soju or beer bottle (Bottle: a tool, brief 37 answer 147)
--                     and the steel water bottle (Water: hand-held, it stays in hand on standing)
--   Hand.ATTR         the character attributes the server writes (C3: BitesLeft is the bites a held food has left,
--                     Kit.Food.Eat.Bites at the pick, unset for a drink), HandOn, HandKey (the table the hand is on) and
--                     HandPause (C2); EntryBitesLeft is a TableItems entry's: the bites a half-eaten food put back on
--                     the table has left (unset when whole)
--   Hand.ENTRY        the attributes a TableItems entry carries for the hand: Item, its Hand.ITEM kind (C1)
--   Hand.FOOD         the FoodKind values the hand client reads off an entry: Stew (the pot the water bottle thins)
--   Hand.REMOTE       the remote names under ReplicatedStorage.DalbitFood.Remotes
--   Hand.REMOTE_CLASS each remote's class (HandAim is unreliable)
--   Hand.TARGET       a pour target that is a diner's held glass rather than a table entry
--   Hand.SEP          the separator joining a wrap's item keys and a "<key>/<id>" ref
--   Hand.ref(key, id) -> string            a "<key>/<id>" ref (HeldFrom, Pouring)
--   Hand.unref(ref) -> key?, id?           its parts, nil when it isn't one
--   Hand.utensilFor(kind) -> utensil       Hand.UTENSIL_FOR with Chopsticks as the fallback for an unknown kind
--   Hand.itemKind(name) -> ItemKind?       the Hand.ITEM kind of that name, nil when there is none
--   Hand.isDrink(kind) -> boolean
-- ModuleScript at ReplicatedStorage.DalbitFood.Hand. Mirror of studio/services/ReplicatedStorage/DalbitFood/Hand.luau.

local Hand = {}

export type Act =
	"Pick"
	| "Place"
	| "Return"
	| "Eat"
	| "Feed"
	| "PourBegin"
	| "PourEnd"
	| "Cut"
	| "Dip"
	| "Toast"
	| "Wrap"
	| "Douse"
	| "StewWater"

export type Reason = "Missed" | "Spot" | "Reach" | "Member" | "Rate" | "Busy" | "Gone" | "HandsFull"

export type ItemKind =
	"Strip"
	| "Piece"
	| "Side"
	| "Morsel"
	| "Spoonful"
	| "Wrap"
	| "Leaf"
	| "Stem"
	| "Rice"
	| "Glass"
	| "Cup"
	| "Bottle"
	| "Water"
	| "Dish"
	| "Card"

export type Utensil = "Chopsticks" | "Tongs" | "Spoon" | "Scissors" | "None"

-- What a diner holds, as the attributes carry it (C3). Fill and Dipped apply only where they mean something.
export type Held = {
	item: string?,
	kind: ItemKind?,
	utensil: Utensil,
	from: string?,
	fill: number?,
	dipped: boolean,
	wrap: { string },
	pouring: string?,
}

Hand.ACT = table.freeze({
	Pick = "Pick" :: Act,
	Place = "Place" :: Act,
	Return = "Return" :: Act,
	Eat = "Eat" :: Act,
	Feed = "Feed" :: Act,
	PourBegin = "PourBegin" :: Act,
	PourEnd = "PourEnd" :: Act,
	Cut = "Cut" :: Act,
	Dip = "Dip" :: Act,
	Toast = "Toast" :: Act,
	Wrap = "Wrap" :: Act,
	Douse = "Douse" :: Act,
	StewWater = "StewWater" :: Act,
})

Hand.REASON = table.freeze({
	Missed = "Missed" :: Reason,
	Spot = "Spot" :: Reason,
	Reach = "Reach" :: Reason,
	Member = "Member" :: Reason,
	Rate = "Rate" :: Reason,
	Busy = "Busy" :: Reason,
	Gone = "Gone" :: Reason,
	HandsFull = "HandsFull" :: Reason,
})

Hand.ITEM = table.freeze({
	Strip = "Strip" :: ItemKind,
	Piece = "Piece" :: ItemKind,
	Side = "Side" :: ItemKind,
	Morsel = "Morsel" :: ItemKind,
	Spoonful = "Spoonful" :: ItemKind,
	Wrap = "Wrap" :: ItemKind,
	Leaf = "Leaf" :: ItemKind,
	Stem = "Stem" :: ItemKind,
	Rice = "Rice" :: ItemKind,
	Glass = "Glass" :: ItemKind,
	Cup = "Cup" :: ItemKind,
	Bottle = "Bottle" :: ItemKind,
	Water = "Water" :: ItemKind,
	Dish = "Dish" :: ItemKind,
	Card = "Card" :: ItemKind,
})

Hand.UTENSIL = table.freeze({
	Chopsticks = "Chopsticks" :: Utensil,
	Tongs = "Tongs" :: Utensil,
	Spoon = "Spoon" :: Utensil,
	Scissors = "Scissors" :: Utensil,
	None = "None" :: Utensil,
})

local I, U = Hand.ITEM, Hand.UTENSIL

Hand.UTENSIL_FOR = table.freeze({
	[I.Strip] = U.Tongs,
	[I.Piece] = U.Chopsticks,
	[I.Side] = U.Chopsticks,
	[I.Morsel] = U.Chopsticks,
	[I.Wrap] = U.Chopsticks,
	[I.Leaf] = U.Chopsticks,
	[I.Stem] = U.Chopsticks,
	[I.Rice] = U.Chopsticks,
	[I.Spoonful] = U.Spoon,
	[I.Glass] = U.None,
	[I.Cup] = U.None,
	[I.Bottle] = U.None,
	[I.Water] = U.None,
	[I.Dish] = U.None,
	[I.Card] = U.None,
} :: { [ItemKind]: Utensil })

Hand.DRINKS = table.freeze({
	[I.Glass] = true,
	[I.Cup] = true,
	[I.Bottle] = true,
	[I.Water] = true,
} :: { [ItemKind]: boolean })

Hand.ATTR = table.freeze({
	HeldItem = "HeldItem",
	HeldKind = "HeldKind",
	Utensil = "Utensil",
	HeldFrom = "HeldFrom",
	Fill = "HeldFill",
	BitesLeft = "HeldBitesLeft",
	EntryBitesLeft = "EntryBitesLeft",
	Dipped = "Dipped",
	Wrap = "Wrap",
	Pouring = "Pouring",
	SipAt = "SipAt",
	HandOn = "HandOn",
	HandKey = "HandKey",
	HandPause = "HandPause",
})

Hand.ENTRY = table.freeze({
	Item = "HandItem",
})

Hand.FOOD = table.freeze({
	Stew = "Stew",
})

Hand.REMOTE = table.freeze({
	Hand = "Hand",
	HandResult = "HandResult",
	HandAim = "HandAim",
	Tablet = "Tablet",
})

Hand.REMOTE_CLASS = table.freeze({
	[Hand.REMOTE.Hand] = "RemoteEvent",
	[Hand.REMOTE.HandResult] = "RemoteEvent",
	[Hand.REMOTE.HandAim] = "UnreliableRemoteEvent",
	[Hand.REMOTE.Tablet] = "RemoteEvent",
} :: { [string]: string })

Hand.TARGET = table.freeze({
	Held = "Held",
})

Hand.SEP = "/"

-- each Hand.ITEM kind by its name, for reading a kind from an attribute's string
local ITEM_BY_NAME: { [string]: ItemKind } = table.freeze(table.clone(Hand.ITEM))

function Hand.ref(key: string, id: string): string
	return key .. Hand.SEP .. id
end

function Hand.unref(ref: string): (string?, string?)
	local at = string.find(ref, Hand.SEP, 1, true)
	if at == nil or at == 1 or at == #ref then
		return nil, nil
	end
	return string.sub(ref, 1, at - 1), string.sub(ref, at + 1)
end

function Hand.utensilFor(kind: ItemKind): Utensil
	local u: Utensil? = Hand.UTENSIL_FOR[kind]
	if u == nil then
		return U.Chopsticks
	end
	return u
end

function Hand.itemKind(name: string): ItemKind?
	return ITEM_BY_NAME[name]
end

function Hand.isDrink(kind: ItemKind): boolean
	return Hand.DRINKS[kind] == true
end

return table.freeze(Hand)
