--!strict
-- A carried food or drink tool in the hand and out of it (brief 37 answers 15, 22, 61, 87, 94, 95, 135): pure Luau on
-- EatHold's act context and a world of functions, no Roblox API, so the offline tests (tests/tool_acts.luau) drive it.
-- Equipping a carried item's Tool puts a held record (tool = true) into EatHold, as a pick does: its source and model are
-- the carried entry, its HeldKind the item's Hand.ITEM kind, its legacy held kind (EatNames.HELD) Bottle for a soju or
-- beer bottle's tool (ToolRules.isBottle: EatDrinks' swig and pour take it, answer 148), Glass for any other drink, Food
-- for food, its utensil the one it rides on, so the bites (EatFood's hold hook resumes them from the entry's
-- Hand.ATTR.EntryBitesLeft), HeldFill, the held model's trims, the utensil and the cosmetics work as for any held item,
-- and the Tool's own copy is welded at the hand (world.grip). The hold pose is a function of the hand's state, set
-- after every change to it (world.holdPose): on while a carried item's tool is out, off when none is, whatever order
-- one Tool's Unequipped and another's Equipped arrive in.
-- Putting the Tool away (ctx.stow) clears the record without putting the item anywhere; its bites left stay on its
-- entry.
--   Whatever act moves the hand (a Use, the hand's own eat, a feed), the Tool follows it: after every act of a character
-- with a tool out, its Tool's numbers are synced (ctx.listeners); a tool record that leaves the hand with its carried
-- entry gone (eaten up, by any act) ends its carried item: no longer carried, its Tool dropped (world.dropTool) and
-- the hold pose off (ctx.onRelease).
--   One thing in hand (answers 61, 135): equipping a tool sets a hand-held item (the water bottle, a strip, a leaf)
-- back where it came from (the hand's Return, else as a drop), and puts another tool out away first.
--   While the character's Kit.Food.Tools.StowFoodAttribute is set (a dance or an emote), a food tool is not equipped: it
-- goes straight back to the hotbar (ToolRules.stows; drinks stay out).
--
--   ToolHold.new(ctx, world, deps) -> Hold
--   hold.equip(char, carried) -> ok, why?   the Tool's Equipped: the record in the hand
--   hold.unequip(char, carried)             the Tool's Unequipped: the record out of the hand, if it is this one's
--   hold.putAway(char) -> Carried?          the tool out put away now (an act that takes it, StowFood, a pick, a drained
--                                           bottle);
--                                           the Tool's own Unequipped then finds nothing to do
--   hold.out(char) -> Carried?              the carried item whose tool is out
--   hold.release(char) -> boolean           a tool record out of the hand with no carried item to keep (its Tool gone):
--                                           off the hand and the pose; false when no tool record is held
--   hold.regrip(char) -> boolean            the owner switched LEFT-HANDED (brief 40 item 8): the tool out gripped again
--                                           (world.grip reads the side at each grip, so the copy moves to the other
--                                           hand) and its hold pose restarted (off, then on for the new side); false
--                                           with no tool out (nothing happens) or, warned, when the grip fails (the
--                                           copy and pose stay on the old side). It reads the held record, the state
--                                           ToolFlip last applied: a switch while an equip waits out its gap finds no
--                                           record (that equip then grips on the new side), and one while an unequip
--                                           waits moves the copy until that unequip lets it go
--   hold.sync(carried)                      its Tool's attributes from its entry and the hand (world.syncTool): a
--                                           food's bites, a drink's fill and its sips (a bottle's swigs) left and in all
--                                           (answer 35)
--   hold.isDrink(kind), hold.utensilFor(kind)   ToolRules', on a kind's name
-- Types: World, Deps, Hold.
-- ModuleScript at ServerScriptService.DalbitFood.ToolHold. Mirror of
-- studio/services/ServerScriptService/DalbitFood/ToolHold.luau.
local EatHold = require("./EatHold")
local EatNames = require("./EatNames")
local ToolStore = require("./ToolStore")

-- the shared rules (ReplicatedStorage.DalbitFood), typed from their files and passed in (deps): a type only, never run
type HandT = typeof(require("../../ReplicatedStorage/DalbitFood/Hand"))
type ToolRulesT = typeof(require("../../ReplicatedStorage/DalbitFood/ToolRules"))

local HELD = EatNames.HELD

type Diner = EatHold.Diner
type Entry = EatHold.Entry
type Ctx = EatHold.Ctx
type Carried = ToolStore.Carried

-- the world functions the tools read (ToolWorld's in the game, a test's stand-ins offline)
export type World = {
	-- the Player a character is (nil: an NPC, which carries no tools), and that Player's character now
	ownerOf: (char: Diner) -> any?,
	characterOf: (owner: any) -> Diner?,
	item: (entry: Entry) -> string?,
	recipeOf: (entry: Entry) -> string?,
	fill: (entry: Entry) -> number,
	-- the sips a full glass of the entry's drink gives (Kit.Food.Eat.Sips by PourRules.sipsKey: a cup of water sips as
	-- Kit.Food.Tools.WaterSips), or for a bottle's tool (kind) the swigs a full bottle gives
	sipsOf: (entry: Entry, kind: string) -> number,
	-- a half-eaten food's bites left on its entry (Hand.ATTR.EntryBitesLeft), nil when whole
	keptBites: (entry: Entry) -> number?,
	setHeld: (char: Diner, item: string?, kind: string?) -> (),
	setHand: (char: Diner, utensil: string?, from: string?) -> (),
	-- C3's Dipped and Wrap (EatFoodWorld's): cleared as a tool is put away
	setDipped: (char: Diner, dipped: boolean) -> (),
	setWrap: (char: Diner, wrap: string?) -> (),
	-- the Tool's copy welded at the hand, the entry held (EatHeldModel's grip); off the hand again (letGo)
	grip: (char: Diner, carried: Carried) -> boolean,
	letGo: (char: Diner, entry: Entry) -> (),
	-- the hold pose on or off
	holdPose: (char: Diner, on: boolean) -> (),
	-- the Tool destroyed (a carried item eaten up)
	dropTool: (tool: any) -> (),
	-- Humanoid:UnequipTools: whatever Tool is out goes back to the Backpack
	unequip: (char: Diner) -> (),
	-- the character's StowFoodAttribute
	stowFood: (char: Diner) -> boolean,
	-- the Tool's attributes: its bites or sips left and in all, a drink's fill, whether it is an empty vessel
	syncTool: (carried: Carried, left: number?, total: number?, fill: number?, empty: boolean) -> (),
	-- a refused tool act on Remotes.ToolsResult (seq nil for one the client did not number)
	result: (owner: any, seq: number?, ok: boolean, why: string?) -> (),
	warn: (message: string) -> (),
}

export type Deps = {
	Hand: HandT,
	ToolRules: ToolRulesT,
	store: ToolStore.Store,
	-- the hand's Return (EatHand's): a hand-held item back where it came from
	handReturn: (char: Diner) -> (boolean, string?),
	-- Kit.Food.Eat.Bites and FoodActRules.bitesFor: the bites a food of that kind gives in all, from its entry (a grill
	-- strip's piece by its portions, EatFood's portionsOf)
	bitesFor: (kind: string, entry: Entry) -> number,
}

export type Hold = {
	equip: (char: Diner, carried: Carried) -> (boolean, string?),
	unequip: (char: Diner, carried: Carried) -> (),
	putAway: (char: Diner) -> Carried?,
	out: (char: Diner) -> Carried?,
	release: (char: Diner) -> boolean,
	regrip: (char: Diner) -> boolean,
	sync: (carried: Carried) -> (),
	isDrink: (kind: string) -> boolean,
	utensilFor: (kind: string) -> string,
}

local ToolHold = {}

function ToolHold.new(ctx: Ctx, world: World, deps: Deps): Hold
	local Hand, ToolRules = deps.Hand, deps.ToolRules
	local store = deps.store

	local isDrink, utensilFor = ToolRules.isDrink, ToolRules.utensilFor
	-- the legacy HeldKind EatHold's acts and Interact's checks read: a soju or beer bottle is a Bottle, a glass or a cup
	-- a Glass, the rest Food
	local function legacy(kind: string): string
		if ToolRules.isBottle(kind) then
			return HELD.Bottle
		end
		return if isDrink(kind) then HELD.Glass else HELD.Food
	end
	local held = ctx.held

	local function out(char: Diner): Carried?
		local rec = held[char]
		local owner = world.ownerOf(char)
		if rec == nil or rec.tool ~= true or owner == nil then
			return nil
		end
		return store.byEntry(owner, rec.source)
	end

	-- the hold pose as the hand's state says: on while a tool is out, else off
	local function pose(char: Diner)
		world.holdPose(char, out(char) ~= nil)
	end

	-- the Tool's numbers: a food's bites left and in all (the hand's while out, else kept on its entry); a drink's fill
	-- and its sips left and in all, both from its entry's Fill (ToolRules.sipsLeft), so a sip and a refill move them
	local function sync(carried: Carried)
		local entry = carried.entry
		if entry == nil or entry.Parent == nil then
			return
		end
		if isDrink(carried.kind) then
			local fill = world.fill(entry)
			local sips = world.sipsOf(entry, carried.kind)
			local afterLast = ToolRules.afterLast(carried.kind)
			local empty = fill <= 0 and afterLast == ToolRules.AFTER.Empty
			world.syncTool(carried, ToolRules.sipsLeft(fill, sips), sips, fill, empty)
			return
		end
		local total = deps.bitesFor(carried.kind, entry)
		local kept = world.keptBites(entry)
		local left = if kept ~= nil then kept else total
		local char = if carried.owner ~= nil then world.characterOf(carried.owner) else nil
		local rec = if char ~= nil then held[char] else nil
		if rec ~= nil and rec.tool == true and rec.source == entry then
			total = if rec.bitesTotal ~= nil then rec.bitesTotal else total
			left = total - rec.bites
		end
		world.syncTool(carried, left, total, nil, false)
	end

	-- the record out of the hand, kept carried: its dip and wrap marks cleared, as a put back clears them
	local function stow(char: Diner)
		ctx.stow(char)
		world.setDipped(char, false)
		world.setWrap(char, nil)
	end

	-- after any act, the tool out's numbers as the hand now has them
	table.insert(ctx.listeners, function(char: Diner)
		local carried = out(char)
		if carried ~= nil then
			sync(carried)
		end
	end)

	-- a tool record leaving the hand with its entry gone: the item was eaten up, so its Tool goes with it
	table.insert(ctx.onRelease, function(char: Diner, rec: EatHold.HeldRecord)
		local entry = rec.source
		local owner = world.ownerOf(char)
		if rec.tool ~= true or entry == nil or entry.Parent ~= nil or owner == nil then
			return
		end
		local carried = store.byEntry(owner, entry)
		if carried == nil or not store.remove(owner, carried) then
			return
		end
		local tool = carried.tool
		carried.tool = nil
		world.holdPose(char, false)
		if tool ~= nil then
			world.dropTool(tool)
		end
	end)

	local function putAway(char: Diner): Carried?
		local carried = out(char)
		if carried == nil then
			return nil
		end
		stow(char)
		world.letGo(char, carried.entry)
		pose(char)
		world.unequip(char)
		sync(carried)
		return carried
	end

	-- one thing in hand: a hand-held item goes back, another tool is put away
	local function freeHand(char: Diner)
		local rec = held[char]
		if rec == nil then
			return
		elseif rec.tool == true then
			local carried = out(char)
			if carried ~= nil then
				stow(char)
				world.letGo(char, carried.entry)
				sync(carried)
			end
			return
		end
		local ok, why = deps.handReturn(char)
		if not ok and held[char] ~= nil then
			world.warn(
				"ToolHold: the hand's " .. tostring(rec.item) .. " can't go back (" .. tostring(why) .. "): set down"
			)
			ctx.finish(char)
		end
	end

	local function equip(char: Diner, carried: Carried): (boolean, string?)
		local owner = world.ownerOf(char)
		local rec = held[char]
		if owner == nil or store.byEntry(owner, carried.entry) ~= carried then
			return false, Hand.REASON.Gone
		elseif rec ~= nil and rec.tool == true and rec.source == carried.entry then
			return true, nil -- already out (an adopt's equip, then the Tool's own Equipped)
		end
		if ToolRules.stows(carried.kind, world.stowFood(char)) then
			world.unequip(char)
			return false, Hand.REASON.Busy
		end
		freeHand(char)
		if not world.grip(char, carried) then
			world.warn(
				"ToolHold: " .. tostring(world.item(carried.entry)) .. " can't be gripped: it stays in the Backpack"
			)
			world.unequip(char)
			return false, Hand.REASON.Gone
		end
		local kind, entry = carried.kind, carried.entry
		local utensil = if carried.utensil ~= nil then carried.utensil else utensilFor(kind)
		ctx.hold(char, {
			kind = legacy(kind),
			item = world.item(entry),
			recipe = world.recipeOf(entry),
			model = entry,
			source = entry,
			bites = 0,
			hand = kind,
			utensil = utensil,
			whole = true,
			tool = true,
		})
		world.setHeld(char, world.item(entry), kind)
		world.setHand(char, utensil, nil)
		pose(char)
		sync(carried)
		return true, nil
	end

	local function unequip(char: Diner, carried: Carried)
		local rec = held[char]
		if rec == nil or rec.tool ~= true or rec.source ~= carried.entry then
			return
		end
		stow(char)
		world.letGo(char, carried.entry)
		pose(char)
		sync(carried)
	end

	local function release(char: Diner): boolean
		local rec = held[char]
		if rec == nil or rec.tool ~= true then
			return false
		end
		stow(char)
		world.letGo(char, rec.source)
		pose(char)
		return true
	end

	local function regrip(char: Diner): boolean
		local carried = out(char)
		if carried == nil then
			return false
		elseif not world.grip(char, carried) then
			world.warn(
				"ToolHold: "
					.. tostring(world.item(carried.entry))
					.. " can't be gripped in the other hand: it stays in the old one"
			)
			return false
		end
		world.holdPose(char, false)
		world.holdPose(char, true)
		return true
	end

	return {
		equip = equip,
		unequip = unequip,
		putAway = putAway,
		out = out,
		release = release,
		regrip = regrip,
		sync = sync,
		isDrink = isDrink,
		utensilFor = utensilFor,
	}
end

return table.freeze(ToolHold)
