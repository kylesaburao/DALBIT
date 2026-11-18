--!strict
-- ToolIntent: the intent a click, a tap, the gamepad's trigger or Backspace makes while a food or drink tool is out, or
-- while the steel water bottle in the hand meets another diner's held-out glass (brief 37). Pure Luau with no Roblox API:
-- what is under the cursor (the Hit) and what is held are passed in, so the offline tests drive it. The server checks
-- every act; this only picks which one to ask for. HandIntent keeps every click with no tool out, except the pour into a
-- held-out glass.
--   Backspace drops the tool out (answer 11). A click, a tap (answer 27) and the gamepad's trigger (answer 58) are one
-- press, judged in this order:
--   1. a bite, sip or swig still playing ignores the press (Busy, answer 25); a tool and the water bottle both in hand
--      is Busy too;
--   2. holding the water bottle (no tool): another diner's held-out glass that it pours into is a Pour (answers 13, 55,
--      93; a glass that doesn't match is Mismatch); anything else is the hand's own click (Nothing, for HandIntent);
--   3. with a bottle tool out (ToolRules.isBottle, answers 147, 148, 151): another diner's held-out glass is a Pour into
--      it (Mismatch when the bottle doesn't fill it); a glass the bottle fills on your own table is a Pour into that
--      entry; the server judges reach and table access as for any pour (Remotes.Hand's PourBegin);
--   4. the water bottle under the cursor with a tool out is picked and the tool put away (ToolRules.oneThing, answer
--      61); a soju or beer bottle under it is like a glass: a tool's click on the table (answer 150);
--   5. a full soju shot on a beer glass on your table, or one another diner holds out, mixes somaek (Mix, answer 63);
--   6. on your own table (the whole top glows, answers 18, 73): a cooked piece on a leaf on your plate folds a wrap
--      (Fold, 70); a cooked piece on the grill goes back on it (Grill, 71); any food on the scrap dish is scrapped (Scrap,
--      72; any food kind, past Spots.ACCEPTS); a piece or a wrap on the dipping dish's Dip spot is dipped in its sauce (Dip,
--      brief 74: decided here, since Spots.ACCEPTS lets the Dip spot take no kind, so it is never a put back); off every
--      spot (the bare top, or a top with no spots) it is step 7's
--      bite, sip or swig (answers 17, 140); on a spot that takes the tool and has room it is put back there (PutBack, 18,
--      99, 152), never on the grill or the scrap dish (a put back is not a cook or a scrap); on a full spot, or a free
--      one that can't take it, nothing happens (Full: no tick, nothing sent, never the nearest spot; answers 138, 140,
--      143, 152);
--   7. anywhere else, on nothing included, a bite, sip or swig (Use, answers 2, 17, 27, 148); an empty glass or cup has
--      nothing to sip (Empty, answer 23); a hot tool (Tool.hot, brief 74) is held for a blow instead (Hold): only where
--      the press would be a bite, so a hot piece still folds, goes back on the grill, is scrapped, dipped or put back.
-- The grill's and the scrap dish's room is the server's to judge, as HandIntent's Place.
--
--   ToolIntent.INTENT      the intents by name; each value is the act it sends: ToolNames.ACT's on Remotes.Tools (Use,
--                          PutBack, Mix, Fold, Grill, Scrap, Dip, Drop), Hand.ACT's on Remotes.Hand (Pour: PourBegin; Pick: the
--                          water bottle, with stow set), None, and Hold (sends nothing: a hot tool's press waits for the
--                          release, which sends Use before Kit.Food.Eat.Hot.HoldSeconds or Blow at it; HandTools times it)
--   ToolIntent.WHY         why an intent is None: Busy (ToolNames.REASON's), Full (a spot that is full or can't take the
--                          tool: silent), Empty, Mismatch, Nothing
--   ToolIntent.INPUT       the inputs: Click, Tap, Gamepad (the right trigger), Backspace
--   ToolIntent.emptyHit() -> Hit                    a hit on nothing, for the caller to fill
--   ToolIntent.press(held, hit, input) -> Intent    held { tool: Tool?, bottle, busy }
--   ToolIntent.landing(kind, standing, spot, at) -> Spot?, Point?   where a put back of that kind lands (the glow's ghost,
--                          answer 73): the spot under the cursor when it takes the kind and has room, never a Grill or
--                          Scrap spot; nil otherwise
-- An Intent's fields are the act's arguments: key (a table's key, or Hand.TARGET.Held for a held-out glass), id (an entry,
-- or the diner's name for a held-out glass), spot and at (the landing, for PutBack, Grill, Scrap and Dip), stow (a bottle's
-- pick puts the tool away first).
-- Types: Intent, IntentName, Why, Input, Tool, Held, Hit.
-- ModuleScript at ReplicatedStorage.DalbitFood.ToolIntent. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/ToolIntent.luau.

local Hand = require("./Hand")
local HandTarget = require("./HandTarget")
local Spots = require("./Spots")
local ToolNames = require("./ToolNames")
local ToolRules = require("./ToolRules")

local ToolIntent = {}

export type IntentName = ToolNames.ToolAct | Hand.Act | "None" | "Hold"
export type Why = Hand.Reason | "Full" | "Empty" | "Mismatch" | "Nothing"
export type Input = "Click" | "Tap" | "Gamepad" | "Backspace"

-- The tool out: its Hand.ITEM kind, whether it is an empty glass or cup, whether it is a full soju shot, and whether it
-- is hot (a freshly grilled piece not yet blown cool, BiteRules.hot; nil is cold; the caller judges it).
export type Tool = { kind: string, empty: boolean, fullShot: boolean, hot: boolean? }

-- What is held: the tool out (nil: none), whether the hand holds the steel water bottle, and whether a bite, sip or swig
-- is still playing.
export type Held = { tool: Tool?, bottle: boolean, busy: boolean }

-- What the cursor or the tap is on. ownTable: on the player's own table (its key, spots and the entries standing on
-- them); spot: the spot under the cursor; at: the cursor's point on the table top; item, itemKind: the entry under the
-- cursor and its Hand.ITEM kind; ownPlate: that entry lies on the player's own plate; beer: the glass under the cursor
-- (an entry or a held-out glass) is a beer glass; dinerName: another diner holding out a glass tool there; pours: the
-- bottle in hand (the water bottle, or a bottle tool) pours into that held-out glass (water into a cup, soju into a shot
-- glass, beer into a beer glass); itemPours: it pours into the entry under the cursor.
export type Hit = {
	ownTable: boolean,
	key: string?,
	spots: { Spots.Spot },
	standing: { Spots.Standing },
	spot: Spots.Spot?,
	at: Spots.Point?,
	item: string?,
	itemKind: string?,
	ownPlate: boolean,
	beer: boolean,
	dinerName: string?,
	pours: boolean,
	itemPours: boolean,
}

export type Intent = {
	intent: IntentName,
	why: Why?,
	key: string?,
	id: string?,
	spot: Spots.Spot?,
	at: Spots.Point?,
	stow: boolean,
}

local ACT, I, K = ToolNames.ACT, Hand.ITEM, Spots.KIND

ToolIntent.INTENT = table.freeze({
	Use = ACT.Use :: IntentName,
	PutBack = ACT.PutBack :: IntentName,
	Mix = ACT.Mix :: IntentName,
	Fold = ACT.Fold :: IntentName,
	Grill = ACT.Grill :: IntentName,
	Scrap = ACT.Scrap :: IntentName,
	Dip = ACT.Dip :: IntentName,
	Drop = ACT.Drop :: IntentName,
	Pour = Hand.ACT.PourBegin :: IntentName,
	Pick = Hand.ACT.Pick :: IntentName,
	Hold = "Hold" :: IntentName,
	None = "None" :: IntentName,
})

ToolIntent.WHY = table.freeze({
	Busy = ToolNames.REASON.Busy :: Why,
	Full = "Full" :: Why,
	Empty = "Empty" :: Why,
	Mismatch = "Mismatch" :: Why,
	Nothing = "Nothing" :: Why,
})

ToolIntent.INPUT = table.freeze({
	Click = "Click" :: Input,
	Tap = "Tap" :: Input,
	Gamepad = "Gamepad" :: Input,
	Backspace = "Backspace" :: Input,
})

local N, W = ToolIntent.INTENT, ToolIntent.WHY

-- the spot kinds a put back never lands on: the grill cooks (Grill) and the scrap dish scraps (Scrap)
local NOT_PUT_BACK = table.freeze({ [K.Grill] = true, [K.Scrap] = true } :: { [string]: boolean })

local function make(name: IntentName): Intent
	return { intent = name, stow = false }
end

local function none(why: Why): Intent
	local i = make(N.None)
	i.why = why
	return i
end

function ToolIntent.emptyHit(): Hit
	return {
		ownTable = false,
		spots = {},
		standing = {},
		ownPlate = false,
		beer = false,
		pours = false,
		itemPours = false,
	}
end

local function takes(spot: Spots.Spot, kind: string, standing: { Spots.Standing }): boolean
	return NOT_PUT_BACK[spot.kind] ~= true and Spots.accepts(spot.kind, kind) and Spots.room(spot, standing) > 0
end

function ToolIntent.landing(
	kind: string,
	standing: { Spots.Standing },
	spot: Spots.Spot?,
	at: Spots.Point?
): (Spots.Spot?, Spots.Point?)
	if spot ~= nil and takes(spot, kind, standing) then
		return spot, Spots.landing(spot, at)
	end
	return nil, nil
end

-- an intent onto a spot on the table: the spot and its landing
local function onto(name: IntentName, hit: Hit, spot: Spots.Spot, at: Spots.Point): Intent
	local i = make(name)
	i.key, i.spot, i.at = hit.key, spot, at
	return i
end

-- with the water bottle in the hand and no tool out, or a bottle tool out: a pour into another diner's held-out glass,
-- or nothing to pour into (Nothing)
local function pour(hit: Hit): Intent
	local diner = hit.dinerName
	if diner == nil then
		return none(W.Nothing)
	elseif not hit.pours then
		return none(W.Mismatch)
	end
	local i = make(N.Pour)
	i.key, i.id = Hand.TARGET.Held, diner
	return i
end

-- a full soju shot on a beer glass: one on your own table, or one another diner holds out (answer 63)
local function mix(hit: Hit): Intent?
	if not hit.beer then
		return nil
	end
	local diner = hit.dinerName
	if diner ~= nil then
		local i = make(N.Mix)
		i.key, i.id = Hand.TARGET.Held, diner
		return i
	end
	if hit.ownTable and hit.itemKind == I.Glass and hit.item ~= nil then
		local i = make(N.Mix)
		i.key, i.id = hit.key, hit.item
		return i
	end
	return nil
end

-- off every spot: a bite, sip or swig (a hot tool is held for a blow), or nothing to sip from an empty glass or cup
local function useOrEmpty(tool: Tool): Intent
	if tool.empty then
		return none(W.Empty)
	end
	return make(if tool.hot == true then N.Hold else N.Use)
end

-- on your own table: fold, grill, scrap, dip, put back on the spot under the cursor, or a bite, sip or swig off every spot
-- (answers 18, 70 to 73, 140, 143, 152)
local function ownTable(tool: Tool, hit: Hit): Intent
	local kind, spot = tool.kind, hit.spot
	if kind == I.Piece and hit.itemKind == I.Leaf and hit.ownPlate and hit.item ~= nil then
		local i = make(N.Fold)
		i.key, i.id = hit.key, hit.item
		return i
	end
	if spot ~= nil and spot.kind == K.Grill and kind == I.Piece then
		return onto(N.Grill, hit, spot, Spots.landing(spot, hit.at))
	end
	if spot ~= nil and spot.kind == K.Scrap and not Hand.isDrink(kind :: Hand.ItemKind) then
		return onto(N.Scrap, hit, spot, Spots.landing(spot, hit.at))
	end
	if spot ~= nil and spot.kind == K.Dip and (kind == I.Piece or kind == I.Wrap) then
		return onto(N.Dip, hit, spot, Spots.landing(spot, hit.at))
	end
	if spot == nil then
		return useOrEmpty(tool)
	end
	local landed, at = ToolIntent.landing(kind, hit.standing, spot, hit.at)
	if landed == nil or at == nil then
		return none(W.Full)
	end
	return onto(N.PutBack, hit, landed, at)
end

-- a bottle tool's pour (answers 148, 151): into another diner's held-out glass, or a glass it fills on your own table;
-- nil for any other click
local function bottlePour(hit: Hit): Intent?
	if hit.dinerName ~= nil then
		return pour(hit)
	end
	if hit.ownTable and hit.itemPours and hit.item ~= nil then
		local i = make(N.Pour)
		i.key, i.id = hit.key, hit.item
		return i
	end
	return nil
end

-- with a tool out: a bottle tool's pour, the water bottle's pick, a mix, the own table's acts, or a bite, sip or swig
local function withTool(tool: Tool, hit: Hit): Intent
	if ToolRules.isBottle(tool.kind) then
		local poured = bottlePour(hit)
		if poured ~= nil then
			return poured
		end
	end
	local itemKind = hit.itemKind
	if itemKind ~= nil and HandTarget.POURS[itemKind] == true and hit.item ~= nil then
		local one = ToolRules.oneThing(false, true, ToolRules.PICKED.Bottle)
		local i = make(N.Pick)
		i.key, i.id, i.stow = hit.key, hit.item, one == ToolRules.ONE.PutToolAway
		return i
	end
	if tool.fullShot then
		local mixed = mix(hit)
		if mixed ~= nil then
			return mixed
		end
	end
	if hit.ownTable then
		return ownTable(tool, hit)
	end
	return useOrEmpty(tool)
end

function ToolIntent.press(held: Held, hit: Hit, input: Input): Intent
	local tool = held.tool
	if input == ToolIntent.INPUT.Backspace then
		return if tool ~= nil then make(N.Drop) else none(W.Nothing)
	end
	if held.busy or (tool ~= nil and held.bottle) then
		return none(W.Busy)
	end
	if tool ~= nil then
		return withTool(tool, hit)
	elseif held.bottle then
		return pour(hit)
	end
	return none(W.Nothing)
end

return table.freeze(ToolIntent)
