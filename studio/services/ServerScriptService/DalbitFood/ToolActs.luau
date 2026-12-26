--!strict
-- The food and drink tools' acts on the server (brief 37): pure Luau on EatHold's act context, ToolHold and a world of
-- functions, no Roblox API, so the offline tests (tests/tool_acts.luau) drive every rule on stand-in worlds. The server
-- owns the tools (item 4): the client asks, ToolServer checks, these act.
--   Taking (answers 1, 4, 20, 60): a player's hand act that would put a tool kind (ToolRules.isTool) in the hand first
-- passes the gate (ctx.gates): at Kit.Food.Tools.Max carried it is refused Hand.REASON.HandsFull, also sent on
-- Remotes.ToolsResult (seq nil) for the hotbar's HANDS FULL. After the act, adopt turns what is in the hand into a
-- carried item: a whole item's own entry moves to the player's carried folder (a live setting's is copied there and the
-- setting's own stays hidden, as Setting moves and clears it); a morsel, side, spoonful or wrap is made there as a laid
-- entry is (its dish's portion taken now, a wrap's leaf and contents gone into it); then a Tool is made for it and
-- equipped (ToolHold). Carried tools don't count toward the order limits (answer 14) and never go off (19).
--   Use (answers 2, 17, 21, 23, 25, 64, 74): a bite (EatFood's eat) or a sip (EatDrinks' sip), as the hand's Eat did:
-- Kit.Food.Eat's bites and sips and gaps, SipAt on the eater (the MOON meal's bite, answer 79), Tipsy's drink event. The
-- last bite eats it up: the entry and the Tool go (a rice bowl too, answer 64). An emptied glass or cup stays as an empty
-- tool (23) until a pour refills it (13, 93: EatDrinks' held-glass pour), it is put back, or dropped. A soju or beer
-- bottle's tool (ToolRules.isBottle) swigs instead (EatDrinks' swig, answer 148); its pour is the hand's PourBegin
-- (Remotes.Hand, HandServer's checks). A bottle drunk or poured to nothing goes, entry and Tool (drain, answer 149):
-- nothing refills a bottle.
--   PutBack (answers 18, 76, 99): onto a spot of a table that takes its kind and has room, appearing at once; an empty
-- vessel is tagged for the servers' tidy (world.tagEmpty: Kit.Food.Tools.EmptyTag and SpotKeyAttribute, answers 29, 81).
-- A look no recipe makes (the tower's coupe) can't be laid: refused Spot.
--   Grill (71): a slice onto the grill or a frozen piece back on to cook further. Scrap (72): any food into the scrap dish (room
-- by its capacity; a full one posts EmptyScrap). Fold (70): the piece goes onto the leaf's plate spot and the leaf folds
-- it into a wrap, equipped in the piece's own Tool (its slot). Mix (63): a full soju shot into a beer glass makes somaek;
-- the shot glass stays as an empty tool.
--   Drop (answers 11, 47, 50, 91): the tool out is put away and leaves the player: its entry goes out of the carried
-- folder (world.park, the dropped items' folder), the world makes it a loose item that falls from the hand
-- (world.dropItem, ToolDrop's) and its Tool goes. A drink with any left spills: it lies as an empty glass and its puddle
-- is laid where it lands (deps.drinks.spillAt: no meal spill record, answer 91); a bottle that spills goes at once,
-- entry and Tool, and leaves only its puddle where it would land (world.spillPoint; answer 149: no empty bottle to
-- take). Take (12, 60, 132): a loose item taken by a player passes the carry limit (refused HandsFull, also on
-- Remotes.ToolsResult), then its entry moves into the taker's carried folder (world.carry) and it is the taker's tool,
-- equipped.
--   StowFood (22, 87): set, the food tool out goes back to the hotbar and food can't come out; cleared, it comes back.
--   Respawn (10, 100): every carried item gets a new Tool in the new Backpack (reissue); gear is not here (its owner
-- gives it). Leaving (77): every carried entry and Tool goes (forget), and the seat Tools. CHECK (75) clears tables only: carried items stay.
--   Heal (the seated drink bug): a hand act first heals the hand, so a held item never locks the table. A tool record
-- whose Tool is not out on the character (gone, destroyed, back in the Backpack) or whose carried item is gone leaves
-- the hand (hold.release); a carried item whose Tool is gone gets a new one in the Backpack, as a respawn's. A player's
-- hand-held tool kind (a Tool that was never made) is adopted now, or set back where it came from (the hand's Return,
-- else set down). Failed reissues retain their entries for retry. A failed initial adoption warns and loses the item. An
-- equip that fails leaves the item in the Backpack, not in the hand.
--   give(char, recipe, attrs, build?) (65; C3's Eat.give): a full drink handed to a player as a glass tool, the tower's
-- coupe with its own look (build).
--   Eating with depth (brief 74 items 2 and 5): a wrap folded in the hand is minted with its contents
-- (world.mint's wrapped: CarriedItems writes WrapOf, Sauce and WrapPerfect, WrapRules.wrapAttrs) before they go. Dip: a
-- piece or wrap out (FoodActRules.DIPPABLE) pressed into a Dip spot at a point over one of the dish's wells gets that
-- well's sauce (EatDepthNames.ATTR.Sauce), the latest dip replacing any earlier one (decision Q5); a point over neither
-- well, another spot kind or another item is refused Spot and keeps the earlier sauce. The Hand.ATTR.Dipped path
-- (EatFood's dip) is the hand's and untouched. A dip needs world.depth (CarriedItems.depth, set by ToolWorld): without it
-- it warns once and refuses Gone.
--
--   ToolActs.new(ctx, world, deps) -> Tools   every act returns ok and, refused, a Hand.REASON (or the inner act's why)
--   tools.gate(char, kind) -> ok, why?        the carry limit (ctx.gates)
--   tools.adopt(char, into?) -> boolean       the hand's tool kind made a carried tool (into: an existing Tool to reuse)
--                                             false when it can't be carried; a piece lifted off the grill then goes
--                                             back on it, else its frozen entry goes (ctx.onSettle, EatHand's)
--   tools.equip(char, tool) / tools.unequip(char, tool)   a Tool's Equipped and Unequipped
--   tools.use(char), putBack(char, key, spotId, at?), grill(char, key, spotId, at?), scrap(char, key, spotId, at?),
--   fold(char, leaf), mix(char, target), drop(char)
--   tools.drained(carried) -> boolean         a bottle's tool at nothing left, its entry still there (drain's to do)
--   tools.drain(carried)                      a drained bottle goes: put away if out, its entry and Tool gone (a pour
--                                             that ran it dry: ToolServer's sync hook, deferred past the pour's end)
--   tools.take(char, dropped) -> ok, why?     a loose item (Dropped) taken as the character's tool
--   tools.putAway(char) -> boolean            the tool out put away (a pick, answer 61)
--   tools.stepAside(char)                     one thing in hand (brief 74 two-tools contract section 2, answer 61): a
--                                             hand-held item that is no tool (a strip, leaf or stem on the chopsticks,
--                                             the water bottle) puts the seat Tool out away, so one pair shows; Eat's pick
--                                             calls it after its adopt. The other way round, a seat Tool equipped sets a
--                                             hand-held item back where it came from first (settle), as a carried tool's
--                                             equip does (ToolHold)
--   tools.stowFood(char, on)  tools.reissue(owner)  tools.forget(owner)
--   tools.give(char, recipe, attrs, build?) -> ok, why?
--   tools.dip(char, key, spotId, at?) -> ok, why?   the piece or wrap out dipped at at (a world point: nil refused
--                                             Spot here, a non-Vector3 refused Spot by depth.sauceAt's nil) on that
--                                             table's Dip spot: its Sauce (ToolServer's ACT.Dip, after hand.mayAct as a
--                                             Place)
--   tools.heal(char)                          the hand healed before a hand act (Heal above)
--   tools.seat(char, key?)                    the seated tools (brief 74 item 35, ToolSeats): sat at the table key, or
--                                             (nil) off every seat; ToolServer calls it on the Humanoid's SeatPart change
--   tools.flair(owner, flairId?)              the owner's CHOPSTICKS cosmetic (Setting.equip forwards it; nil: house)
--   tools.seats                               the ToolSeats (toolOf: a seat Tool by its ToolNames.GEAR value)
--   world.flairOf(char) -> string?            set here: the diner's CHOPSTICKS cosmetic, for every held pair
--   tools.collectEmpty(npc, vessel) -> boolean   FoodBus.collectEmpty (answers 29, 81): an NPC server takes an empty
--                                             vessel laid back (tagged): untagged and gone, its spot free; false when it
--                                             is gone or no longer tagged
--   tools.hold                                the ToolHold
-- Types: World, Depth, Deps, Food, Drinks, Dropped, Tools.
-- ModuleScript at ServerScriptService.DalbitFood.ToolActs. Mirror of
-- studio/services/ServerScriptService/DalbitFood/ToolActs.luau.
local EatHold = require("./EatHold")
local EatNames = require("./EatNames")
local ToolHold = require("./ToolHold")
local ToolSeats = require("./ToolSeats")
local MealMoon = require("./MealMoon")
local ToolReissue = require("./ToolReissue")
local ToolStore = require("./ToolStore")
-- pure shared rules, run here: the entry attribute names and the dippable kinds
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")
local FoodActRules = require("../../ReplicatedStorage/DalbitFood/FoodActRules")

-- the shared rules (ReplicatedStorage.DalbitFood), typed from their files and passed in (deps): a type only, never run
type SpotsT = typeof(require("../../ReplicatedStorage/DalbitFood/Spots"))

type Diner = EatHold.Diner
type Entry = EatHold.Entry
type Ctx = EatHold.Ctx
type Carried = ToolStore.Carried
type Act = (char: Diner) -> (boolean, string?)

-- a spot as the world reads it (TableItems.spotsOf's SpotInfo, EatHand's)
export type SpotInfo = { id: string, kind: string, capacity: number, pivot: any, size3: any }

-- the eating-depth reads that need Kit and the Roblox side (CarriedItems.depth): the dipping dish's well under a world
-- point on a Dip spot (nil: over neither well) and the grade its Tool shows (nil for an entry that is not a frozen
-- piece)
export type Depth = {
	sauceAt: (spot: SpotInfo, at: any) -> EatDepthNames.Sauce?,
	grade: (entry: Entry) -> EatDepthNames.Grade?,
}

export type World = ToolHold.World & ToolSeats.World & ToolReissue.World & {
	originAt: ((owner: any, key: string) -> ToolStore.Origin?)?,
	-- the carried folder: a whole entry moved there (a live setting's copied, its own left hidden); a laid-style entry
	-- made there from its source (a dish, a leaf) for a hand kind; a given drink made there
	carry: (owner: any, entry: Entry) -> Entry?,
	-- wrapped: a wrap's contents, still there, whose WrapOf, Sauce and WrapPerfect the minted wrap takes
	mint: (owner: any, kind: string, source: Entry, wrapped: { Entry }?) -> Entry?,
	mintGiven: (owner: any, recipe: string, attrs: { [string]: any }) -> Entry?,
	-- a carried entry onto a table's spot (Tables/<key>, its Pivot and Spot), held no more
	lay: (entry: Entry, key: string, at: any, spotId: string) -> boolean,
	tagEmpty: (entry: Entry, key: string) -> (),
	-- an empty vessel still laid and tagged; its tag taken off
	isEmptyVessel: (vessel: any) -> boolean,
	untagEmpty: (vessel: any) -> (),
	consume: (entry: Entry) -> (),
	tableOf: (entry: Entry) -> string?,
	spotOf: (entry: Entry) -> string?,
	-- the Tool: made in the owner's Backpack, its look and numbers replaced (a fold keeps the slot), destroyed, equipped
	makeTool: (carried: Carried) -> any?,
	retool: (tool: any, carried: Carried) -> boolean,
	dropTool: (tool: any) -> (),
	equip: (char: Diner, tool: any) -> boolean,
	-- the Tool exists and is out on the character (equipped)
	toolOut: (char: Diner, tool: any) -> boolean,
	-- a dropped entry out of its owner's carried folder (false: it stays carried); the loose item made of it, falling
	-- from the character's hand (a drink that spills lies empty), and where it lands (nil: nowhere under it)
	park: (entry: Entry) -> boolean,
	dropItem: (char: Diner, carried: Carried, spills: boolean) -> (boolean, any?),
	-- where the carried item dropped from the character's hand would land (nil: nowhere under it), for a bottle that
	-- spills and goes
	spillPoint: (char: Diner, carried: Carried) -> any?,
	-- the table's spots (EatHand's world)
	spotInfo: (key: string, spotId: string) -> SpotInfo?,
	standing: (key: string, spotId: string) -> number,
	landing: (spot: SpotInfo, at: any) -> any,
	positionOf: (at: any) -> any,
	pieceOf: (entry: Entry) -> any,
	classOf: (entry: Entry) -> string?,
	actor: (char: Diner) -> any,
	-- an entry's attributes written (EatFoodWorld's), server time (EatWorld's)
	setAttrs: (entry: Entry, attrs: { [string]: any }) -> (),
	now: () -> number,
	-- nil until ToolWorld sets it
	depth: Depth?,
	-- set by ToolActs.new: a diner's CHOPSTICKS cosmetic (ToolSeats.flairOf; nil for an NPC or the house pair)
	flairOf: ((char: Diner) -> string?)?,
}

-- EatFood's acts the tools use
export type Food = {
	eat: Act,
	wrap: (char: Diner, leaf: Entry) -> (boolean, string?),
	takeWrap: (char: Diner) -> { Entry }?,
	takePortion: (dish: Entry) -> boolean,
	scrapped: (key: string, spotId: string) -> boolean,
}
-- EatDrinks' acts the tools use
export type Drinks = {
	sip: Act,
	swig: Act,
	mix: (char: Diner, target: Entry) -> (boolean, string?),
	spillAt: (at: any) -> boolean,
}

-- a loose item as a take reads it: its entry and what its carried record was
export type Dropped = {
	entry: Entry,
	kind: string,
	utensil: string?,
	origin: ToolStore.Origin?,
	build: (() -> any?)?,
}

export type Deps = ToolHold.Deps & {
	Spots: SpotsT,
	max: number, -- Kit.Food.Tools.Max
	food: Food,
	drinks: Drinks,
	-- FoodGrillHand's acts (EatGrill.get): land(key, piece, at, actor) -> ok, full
	grill: () -> any?,
	sideClass: { [string]: string },
}

export type Tools = {
	carries: (owner: any, origin: ToolStore.Origin, source: Entry?) -> boolean,
	gate: (char: Diner, kind: string) -> (boolean, string?),
	adopt: (char: Diner, into: any?) -> boolean,
	equip: (char: Diner, tool: any) -> (boolean, string?),
	unequip: (char: Diner, tool: any) -> (),
	use: Act,
	putBack: (char: Diner, key: string, spotId: string, at: any?) -> (boolean, string?),
	grill: (char: Diner, key: string, spotId: string, at: any?) -> (boolean, string?),
	scrap: (char: Diner, key: string, spotId: string, at: any?) -> (boolean, string?),
	fold: (char: Diner, leaf: Entry) -> (boolean, string?),
	mix: (char: Diner, target: Entry) -> (boolean, string?),
	drop: Act,
	drained: (carried: Carried) -> boolean,
	drain: (carried: Carried) -> (),
	take: (char: Diner, dropped: Dropped) -> (boolean, string?),
	putAway: (char: Diner) -> boolean,
	stepAside: (char: Diner) -> (),
	stowFood: (char: Diner, on: boolean) -> (),
	reissue: (owner: any) -> (),
	forget: (owner: any) -> (),
	give: (char: Diner, recipe: string, attrs: { [string]: any }, build: (() -> any?)?) -> (boolean, string?),
	collectEmpty: (npc: any, vessel: any) -> boolean,
	heal: (char: Diner) -> (),
	dip: (char: Diner, key: string, spotId: string, at: any?) -> (boolean, string?),
	seat: (char: Diner, key: string?) -> (),
	flair: (owner: any, flairId: string?) -> (),
	seats: ToolSeats.Seats,
	hold: ToolHold.Hold,
}

local ToolActs = {}

function ToolActs.new(ctx: Ctx, world: World, deps: Deps): Tools
	local Hand, Spots, ToolRules = deps.Hand, deps.Spots, deps.ToolRules
	local R, I, K = Hand.REASON, Hand.ITEM, Spots.KIND
	local store = deps.store
	local hold = ToolHold.new(ctx, world, deps)
	-- the seated tools (brief 74 item 35): SCISSORS only at a table with a grill
	local seats = ToolSeats.new(world, function(key: string): boolean
		local g = deps.grill()
		return g ~= nil and g.capacity(key) > 0
	end)
	-- a diner's CHOPSTICKS cosmetic, for every held pair (EatHeldModel's toolModel and holdFood): nil for an NPC
	world.flairOf = function(char: Diner): string?
		local owner = world.ownerOf(char)
		return if owner ~= nil then seats.flairOf(owner) else nil
	end
	local function isFood(kind: string): boolean
		return not hold.isDrink(kind)
	end
	-- Spots.accepts on names: the spot kind takes the item kind
	local function accepts(spotKind: string, kind: string): boolean
		local item = Hand.itemKind(kind)
		for k, set in Spots.ACCEPTS do
			if k == spotKind then
				return item ~= nil and set[item] == true
			end
		end
		return false
	end
	local warned: { [string]: boolean } = {}
	local function warnOnce(key: string, message: string)
		if warned[key] ~= true then
			warned[key] = true
			world.warn("ToolActs: " .. message)
		end
	end

	-- the carried item leaves: its Tool goes and it is no longer carried
	local function letGo(carried: Carried)
		store.remove(carried.owner, carried)
		local tool = carried.tool
		carried.tool = nil
		if tool ~= nil then
			world.dropTool(tool)
		end
	end

	local function refuse(owner: any, why: string): (boolean, string?)
		world.result(owner, nil, false, why)
		return false, why
	end

	local function gate(char: Diner, kind: string): (boolean, string?)
		local owner = world.ownerOf(char)
		if owner == nil or not ToolRules.isTool(kind) then
			return true, nil
		end
		local ok, why = ToolRules.mayTake(store.count(owner), deps.max)
		if not ok then
			return refuse(owner, why or R.HandsFull)
		end
		return true, nil
	end
	table.insert(ctx.gates, gate)

	-- a new Tool for a carried item, or nil (an error in the making warned, so nothing is left half made)
	local function makeTool(carried: Carried): any?
		local ok, made = pcall(world.makeTool, carried)
		if not ok then
			warnOnce("makeToolError", "making a " .. carried.kind .. "'s Tool failed: " .. tostring(made))
			return nil
		end
		return made
	end
	-- an existing Tool given a carried item's look; false when it can't be (an error warned)
	local function retool(tool: any, carried: Carried): boolean
		local ok, done = pcall(world.retool, tool, carried)
		if not ok then
			warnOnce("retoolError", "a " .. carried.kind .. "'s Tool could not take its look: " .. tostring(done))
			return false
		end
		return done
	end

	-- a carried record made, its Tool made (or an existing one given its look) and equipped
	local function carry(char: Diner, owner: any, carried: Carried, into: any?): boolean
		store.add(owner, carried)
		local tool = into
		if tool ~= nil and not retool(tool, carried) then
			world.dropTool(tool)
			tool = nil
		end
		if tool == nil then
			tool = makeTool(carried)
		end
		if tool == nil then
			warnOnce("makeTool", "no Tool could be made for " .. tostring(world.item(carried.entry)) .. ": it is lost")
			store.remove(owner, carried)
			world.consume(carried.entry)
			return false
		end
		carried.tool = tool
		hold.sync(carried)
		if not world.equip(char, tool) then
			-- never held without its Tool out: the item waits in the Backpack
			warnOnce("equip", "a " .. carried.kind .. "'s Tool could not be equipped: it stays in the Backpack")
			return true
		end
		hold.equip(char, carried)
		return true
	end

	-- the entry a held record becomes: a whole item's own (moved, or a setting's copied); a wrap folded in the hand made
	-- of its leaf and contents (both go); else made from its dish, whose portion it takes now (one an adopt): none
	-- when the dish has none left
	local function carriedEntry(owner: any, kind: string, whole: boolean, source: Entry, wrapped: { Entry }?): Entry?
		if whole then
			return world.carry(owner, source)
		elseif wrapped ~= nil then
			local entry = world.mint(owner, kind, source, wrapped)
			for _, e in wrapped do
				world.consume(e)
			end
			world.consume(source)
			return entry
		end
		if not deps.food.takePortion(source) then
			warnOnce("portion" .. kind, "a " .. kind .. " off an emptied dish: nothing is carried")
			return nil
		end
		return world.mint(owner, kind, source)
	end

	local function adoptNow(char: Diner, into: any?): boolean
		local owner = world.ownerOf(char)
		local rec = ctx.held[char]
		local kind = if rec ~= nil then rec.hand else nil
		if owner == nil or rec == nil or rec.tool == true or kind == nil or not ToolRules.isTool(kind) then
			return false
		end
		local source = rec.source
		local whole = rec.whole == true
		local copy = whole and rec.model == source
		local utensil = if copy then nil elseif rec.utensil ~= nil then rec.utensil else hold.utensilFor(kind)
		local key, originAt = world.tableOf(source), world.originAt
		local origin = if key ~= nil and originAt ~= nil then originAt(owner, key) else nil
		-- a wrap's contents are given up before the hand empties, so they don't show again on the plate
		local wrapped = if kind == I.Wrap and not whole then deps.food.takeWrap(char) else nil
		ctx.finish(char)
		local entry = carriedEntry(owner, kind, whole, source, wrapped)
		if entry == nil then
			warnOnce(
				"carry" .. kind,
				"a " .. kind .. " could not be carried: it stays where it was (a grill piece: back on it, else gone)"
			)
			-- finish ran no settle hook: a piece lifted off the grill goes back on it where it lay, else its frozen
			-- entry goes (EatHand's settle), so it is never left unheld with no grill record
			for _, settleHook in ctx.onSettle do
				settleHook(char, rec)
			end
			return false
		end
		return carry(
			char,
			owner,
			{ owner = owner, entry = entry, kind = kind, utensil = utensil, origin = origin },
			into
		)
	end

	-- a hand-held item that could not become a tool goes back where it came from (the hand's Return), else is set down
	local function settle(char: Diner)
		local rec = ctx.held[char]
		if rec == nil or rec.tool == true then
			return
		end
		local ok, why = deps.handReturn(char)
		if not ok and ctx.held[char] ~= nil then
			warnOnce(
				"settle",
				"a hand-held " .. tostring(rec.hand) .. " can't go back (" .. tostring(why) .. "): set down"
			)
			ctx.finish(char)
		end
	end

	local function adopt(char: Diner, into: any?): boolean
		local ok, adopted = pcall(adoptNow, char, into)
		if ok then
			return adopted
		end
		warnOnce("adopt", "a picked item could not become a tool (" .. tostring(adopted) .. "): it goes back")
		settle(char)
		return false
	end

	-- the tool out, or why there is none
	local function outOf(char: Diner): (Carried?, string?)
		if world.ownerOf(char) == nil then
			return nil, R.Gone
		end
		local carried = hold.out(char)
		if carried == nil then
			return nil, R.Gone
		end
		return carried, nil
	end

	-- the item eaten up or drunk to nothing that leaves no empty: its entry and its Tool go
	local function finished(carried: Carried)
		local entry = carried.entry
		if entry ~= nil and entry.Parent ~= nil then
			world.consume(entry)
		end
		letGo(carried)
	end

	-- a bottle's tool with nothing left whose entry is still there
	local function drained(carried: Carried): boolean
		local entry = carried.entry
		return ToolRules.isBottle(carried.kind)
			and entry ~= nil
			and entry.Parent ~= nil
			and world.fill(entry) <= 0
			and store.byEntry(carried.owner, entry) == carried
	end

	-- a drained bottle goes (answer 149): out of the hand if it is out, then its entry and its Tool; any other carried
	-- item only has its Tool's numbers synced
	local function drain(carried: Carried)
		if not drained(carried) then
			hold.sync(carried)
			return
		end
		local char = world.characterOf(carried.owner)
		if char ~= nil and hold.out(char) == carried then
			hold.putAway(char)
		end
		finished(carried)
	end

	local function use(char: Diner): (boolean, string?)
		local carried, why = outOf(char)
		if carried == nil then
			return false, why
		end
		if isFood(carried.kind) then
			local ok, refused = deps.food.eat(char)
			if not ok then
				return false, refused
			end
			if hold.out(char) ~= carried then
				world.holdPose(char, false)
				finished(carried)
			else
				hold.sync(carried)
			end
			return true, nil
		end
		if ToolRules.isBottle(carried.kind) then
			local ok, refused = deps.drinks.swig(char)
			drain(carried)
			return ok, refused
		end
		local ok, refused = deps.drinks.sip(char)
		hold.sync(carried)
		return ok, refused
	end

	-- the spot an act on a table lands on: it exists and is of that kind (any kind but the grill's and the scrap
	-- dish's for a put back), takes the item and has room
	local function spotFor(key: string, spotId: string, kind: string, want: string?): (SpotInfo?, string?)
		local spot = world.spotInfo(key, spotId)
		if spot == nil then
			return nil, R.Spot
		end
		local isWanted = if want ~= nil then spot.kind == want else spot.kind ~= K.Grill and spot.kind ~= K.Scrap
		local takes = want == K.Scrap or accepts(spot.kind, kind)
		if not isWanted or not takes then
			return nil, R.Spot
		end
		if want ~= K.Grill and spot.capacity - world.standing(key, spotId) <= 0 then
			return nil, R.Spot
		end
		return spot, nil
	end

	local function putBack(char: Diner, key: string, spotId: string, at: any?): (boolean, string?)
		local carried, why = outOf(char)
		if carried == nil then
			return false, why
		end
		if carried.build ~= nil then
			warnOnce("build" .. carried.kind, "a " .. carried.kind .. " with its own look has no table model to lay")
			return false, R.Spot
		end
		local spot, refused = spotFor(key, spotId, carried.kind, nil)
		if spot == nil then
			return false, refused
		end
		local empty = not isFood(carried.kind) and world.fill(carried.entry) <= 0
		hold.putAway(char)
		if not world.lay(carried.entry, key, world.landing(spot, at), spotId) then
			return false, R.Gone
		end
		if empty then
			world.tagEmpty(carried.entry, key)
		end
		letGo(carried)
		return true, nil
	end

	local function grill(char: Diner, key: string, spotId: string, at: any?): (boolean, string?)
		local carried, why = outOf(char)
		if carried == nil then
			return false, why
		end
		local g = deps.grill()
		local spot = spotFor(key, spotId, carried.kind, K.Grill)
		if g == nil or spot == nil then
			return false, R.Spot
		end
		local entry = carried.entry
		local piece = world.pieceOf(entry)
		local cls = if piece ~= nil then piece.cls else world.classOf(entry)
		local side = ToolRules.isGrillSide(cls, deps.sideClass)
		if carried.kind ~= I.Piece and (carried.kind ~= I.Side or not side) then
			return false, R.Spot
		end
		local pos, actor = world.positionOf(world.landing(spot, at)), world.actor(char)
		local ok, full
		if side then
			-- A plated frozen side comes back as Piece. Read the live hold before putAway saves its bites.
			if carried.tool == nil or not world.toolOut(char, carried.tool) or entry.Parent == nil then
				return false, R.Gone
			end
			local rec = ctx.held[char]
			local total = if rec.bitesTotal ~= nil then rec.bitesTotal else deps.bitesFor(carried.kind, entry)
			local left = FoodActRules.keptAfter(total, rec.bites)
			if piece ~= nil and piece.frozen then
				piece.sideBites = left
				ok, full = g.land(key, piece, pos, actor)
			elseif piece == nil and carried.kind == I.Side and world.recipeOf(entry) == EatNames.RECIPE.Side then
				ok, full = g.placeSlice(key, world.item(entry) or cls, cls, pos, actor, left)
			else
				return false, R.Spot
			end
		elseif piece ~= nil then
			ok, full = g.land(key, piece, pos, actor)
		else
			return false, R.Spot
		end
		if not ok then
			return false, if full then R.Spot else R.Gone
		end
		hold.putAway(char)
		finished(carried)
		return true, nil
	end

	local function scrap(char: Diner, key: string, spotId: string, at: any?): (boolean, string?)
		local carried, why = outOf(char)
		if carried == nil then
			return false, why
		end
		if not isFood(carried.kind) then
			return false, R.Spot
		end
		local spot, refused = spotFor(key, spotId, carried.kind, K.Scrap)
		if spot == nil then
			return false, refused
		end
		hold.putAway(char)
		if not world.lay(carried.entry, key, world.landing(spot, at), spotId) then
			return false, R.Gone
		end
		letGo(carried)
		deps.food.scrapped(key, spotId)
		return true, nil
	end

	local function fold(char: Diner, leaf: Entry): (boolean, string?)
		local carried, why = outOf(char)
		if carried == nil then
			return false, why
		elseif carried.kind ~= I.Piece or leaf == nil then
			return false, R.Spot
		end
		local key, spotId = world.tableOf(leaf), world.spotOf(leaf)
		local spot = if key ~= nil and spotId ~= nil then world.spotInfo(key, spotId) else nil
		if key == nil or spotId == nil or spot == nil or spot.kind ~= K.Plate then
			return false, R.Spot
		end
		hold.putAway(char)
		if not world.lay(carried.entry, key, world.landing(spot, nil), spotId) then
			return false, R.Gone
		end
		local tool = carried.tool
		carried.tool = nil
		store.remove(carried.owner, carried)
		local ok, refused = deps.food.wrap(char, leaf)
		if not ok then
			-- the piece stays on the plate, where the fold laid it
			if tool ~= nil then
				world.dropTool(tool)
			end
			return false, refused
		end
		if not adopt(char, tool) then
			return false, R.Gone
		end
		return true, nil
	end

	local function mix(char: Diner, target: Entry): (boolean, string?)
		local carried, why = outOf(char)
		if carried == nil then
			return false, why
		end
		local ok, refused = deps.drinks.mix(char, target)
		hold.sync(carried)
		return ok, refused
	end

	-- a bottle with drink left, dropped: it spills where it would land and goes, entry and Tool, leaving no empty bottle
	-- to take (answer 149)
	local function spillBottle(char: Diner, carried: Carried): (boolean, string?)
		local landing = world.spillPoint(char, carried)
		hold.putAway(char)
		finished(carried)
		if landing ~= nil then
			deps.drinks.spillAt(landing)
		else
			warnOnce("spillPoint", "a dropped " .. carried.kind .. " found no ground under it: no puddle is laid")
		end
		return true, nil
	end

	local function drop(char: Diner): (boolean, string?)
		local carried, why = outOf(char)
		if carried == nil then
			return false, why
		end
		local entry = carried.entry
		local spills = not isFood(carried.kind) and world.fill(entry) > 0
		if spills and ToolRules.isBottle(carried.kind) then
			return spillBottle(char, carried)
		end
		hold.putAway(char)
		if not world.park(entry) then
			warnOnce("park", "a " .. carried.kind .. " could not leave the carried folder: it stays carried")
			return false, R.Gone
		end
		local ok, landing = world.dropItem(char, carried, spills)
		if not ok then
			-- the world warned: no loose item, so it goes back into the carried folder, still in the hotbar
			world.carry(carried.owner, entry)
			return false, R.Gone
		end
		letGo(carried)
		if spills and landing ~= nil then
			deps.drinks.spillAt(landing)
		end
		return true, nil
	end

	local function take(char: Diner, dropped: Dropped): (boolean, string?)
		local owner = world.ownerOf(char)
		if owner == nil then
			return false, R.Gone
		end
		local ok, why = gate(char, dropped.kind)
		if not ok then
			return false, why
		end
		local entry = world.carry(owner, dropped.entry)
		if entry == nil then
			warnOnce("take", "a dropped " .. dropped.kind .. " could not be carried: it stays where it lies")
			return false, R.Gone
		end
		local carried: Carried = {
			owner = owner,
			entry = entry,
			kind = dropped.kind,
			utensil = dropped.utensil,
			origin = dropped.origin,
			build = dropped.build,
		}
		if not carry(char, owner, carried, nil) then
			return false, R.Gone
		end
		return true, nil
	end

	local function putAway(char: Diner): boolean
		return hold.putAway(char) ~= nil
	end

	-- a hand-held item that is no tool, and a seat Tool out: the seat Tool goes back to the Backpack
	local function stepAside(char: Diner)
		local rec = ctx.held[char]
		local tool = seats.out(char)
		if rec == nil or rec.tool == true or tool == nil then
			return
		end
		seats.unequip(char, tool)
		world.unequip(char)
	end

	local function equip(char: Diner, tool: any): (boolean, string?)
		if seats.isSeat(char, tool) then
			settle(char)
			seats.equip(char, tool)
			return true, nil
		end
		local owner = world.ownerOf(char)
		local carried = if owner ~= nil then store.byTool(owner, tool) else nil
		if owner == nil or carried == nil then
			return false, R.Gone
		end
		local ok, why = hold.equip(char, carried)
		if not ok and why ~= nil then
			world.result(owner, nil, false, why)
		end
		return ok, why
	end

	local function unequip(char: Diner, tool: any)
		if seats.unequip(char, tool) then
			return
		end
		local owner = world.ownerOf(char)
		local carried = if owner ~= nil then store.byTool(owner, tool) else nil
		if carried ~= nil then
			hold.unequip(char, carried)
		end
	end

	local function stowFood(char: Diner, on: boolean)
		local owner = world.ownerOf(char)
		if owner == nil then
			return
		end
		if on then
			local carried = hold.out(char)
			if carried ~= nil and ToolRules.stows(carried.kind, true) then
				hold.putAway(char)
				store.setStowed(owner, carried)
			end
			return
		end
		local stowed = store.stowed(owner)
		store.setStowed(owner, nil)
		if
			stowed ~= nil
			and stowed.tool ~= nil
			and ctx.held[char] == nil
			and store.byEntry(owner, stowed.entry) == stowed
		then
			if world.equip(char, stowed.tool) then
				hold.equip(char, stowed)
			else
				warnOnce(
					"restow",
					"a stowed " .. stowed.kind .. "'s Tool could not be equipped: it stays in the Backpack"
				)
			end
		end
	end

	local recovery = ToolReissue.new(world, store, makeTool, hold.sync, warnOnce)

	local function forget(owner: any)
		recovery.forget(owner)
		seats.forget(owner)
		for _, carried in store.forget(owner) do
			local tool = carried.tool
			carried.tool = nil
			if tool ~= nil then
				world.dropTool(tool)
			end
			if carried.entry ~= nil and carried.entry.Parent ~= nil then
				world.consume(carried.entry)
			end
		end
	end

	local function give(char: Diner, recipe: string, attrs: { [string]: any }, build: (() -> any?)?): (boolean, string?)
		local owner = world.ownerOf(char)
		if owner == nil then
			return false, R.Gone
		end
		local ok, why = gate(char, I.Glass)
		if not ok then
			return false, why
		end
		local entry = world.mintGiven(owner, recipe, attrs)
		if entry == nil then
			return false, R.Gone
		end
		local carried: Carried = { owner = owner, entry = entry, kind = I.Glass, build = build }
		if not carry(char, owner, carried, nil) then
			return false, R.Gone
		end
		return true, nil
	end

	-- a tool record whose Tool is not out: the hand cleared, a carried item whose Tool is gone given a new one
	local function healTool(char: Diner, owner: any, source: Entry)
		local carried = store.byEntry(owner, source)
		local tool = if carried ~= nil then carried.tool else nil
		if carried ~= nil and tool ~= nil and world.toolOut(char, tool) then
			return
		end
		hold.release(char)
		if carried == nil then
			warnOnce("healGone", "a tool was held with no carried item: the hand is cleared")
			return
		end
		warnOnce("healOut", "a " .. carried.kind .. " was held with its Tool not out: the hand is cleared")
		recovery.repair(carried)
	end

	local function heal(char: Diner)
		local rec = ctx.held[char]
		local owner = world.ownerOf(char)
		if rec == nil or owner == nil then
			return -- an empty hand, or an NPC (it carries no tools)
		elseif rec.tool == true then
			healTool(char, owner, rec.source)
			return
		end
		local kind = rec.hand
		if kind == nil or not ToolRules.isTool(kind) then
			return
		end
		warnOnce("healAdopt", "a " .. kind .. " was hand-held with no Tool: it becomes one now")
		local fits = ToolRules.mayTake(store.count(owner), deps.max)
		if not fits or not adopt(char) then
			settle(char)
		end
	end

	local function collectEmpty(_npc: any, vessel: any): boolean
		if vessel == nil or not world.isEmptyVessel(vessel) then
			return false
		end
		world.untagEmpty(vessel)
		world.consume(vessel)
		return true
	end

	-- world.depth, or nil warned once (ToolWorld has not set it: the act is refused)
	local function depthFor(act: string): Depth?
		local depth = world.depth
		if depth == nil then
			warnOnce("noDepth", "no world.depth: " .. act .. " is refused (ToolWorld sets it from CarriedItems)")
		end
		return depth
	end

	local function dip(char: Diner, key: string, spotId: string, at: any?): (boolean, string?)
		local carried, why = outOf(char)
		if carried == nil then
			return false, why
		end
		local spot = world.spotInfo(key, spotId)
		if FoodActRules.DIPPABLE[carried.kind] ~= true or spot == nil or spot.kind ~= K.Dip or at == nil then
			return false, R.Spot
		end
		local depth = depthFor("a dip")
		if depth == nil then
			return false, R.Gone
		end
		local sauce = depth.sauceAt(spot, at)
		if sauce == nil then
			return false, R.Spot
		end
		world.setAttrs(carried.entry, { [EatDepthNames.ATTR.Sauce] = sauce })
		return true, nil
	end

	return {
		gate = gate,
		carries = function(owner: any, origin: ToolStore.Origin, source: Entry?): boolean
			if source ~= nil then
				local item = store.byEntry(owner, source)
				return item ~= nil and item.entry.Parent ~= nil and MealMoon.keeps(origin, item.origin)
			end
			for _, item in store.list(owner) do
				if item.entry.Parent ~= nil and MealMoon.keeps(origin, item.origin) then
					return true
				end
			end
			return false
		end,
		adopt = adopt,
		equip = equip,
		unequip = unequip,
		use = use,
		putBack = putBack,
		grill = grill,
		scrap = scrap,
		fold = fold,
		mix = mix,
		drop = drop,
		drained = drained,
		drain = drain,
		take = take,
		putAway = putAway,
		stepAside = stepAside,
		stowFood = stowFood,
		reissue = recovery.reissue,
		forget = forget,
		give = give,
		collectEmpty = collectEmpty,
		heal = heal,
		dip = dip,
		seat = seats.seat,
		flair = seats.flair,
		seats = seats,
		hold = hold,
	}
end

return table.freeze(ToolActs)
