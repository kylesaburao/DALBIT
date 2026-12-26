--!strict
-- Eating, drinking, pouring and the toast on the server (phase 6b1, decisions 8, 9, 22, e; brief 22 A6 and item 22). The
-- server owns what a diner holds: the character attributes HeldItem, HeldKind and SipAt, and the held model welded under
-- the character as Model "Held" (docs/detail-notes/6b/interfaces.md). Diners are character Models, players' and NPCs'
-- alike: the NPC runtime calls the same functions a player's hand reaches through Remotes.Hand (HandServer).
-- What lies on a table is TableItems entries (data, Workspace.DalbitFood/Tables/<key> and Settings/<key>): every act
-- works on entries, an entry's place is its Pivot. Holding a glass or a bottle builds a server copy of it from its
-- recipe's full (FoodRecipes, through TableDetail), welded in the hand as "Held" and carrying TableKey and ItemId, and
-- marks the entry Held (the clients hide theirs); a sip or a pour writes the entry's Fill and shows it on the copy; the
-- put-back destroys the copy and clears Held. Food is eaten with chopsticks from the dish where it lies.
--
--   Eat.connect(remotes, Tables, Setting, notice?, mealOf?, meals?) -> api   publishes Kit.Food.Eat (Eat.publish), binds Toast
--       to remotes.ToastCue (mealOf, FoodMeals.mealIdOf, names each player's served meal in ToastDone),
--       wires remotes.Act (the client's ("toast") only, Eat.remoteAct over Eat.REMOTE_ACT; any other act is refused
--       with no state change and warned once per act), puts a held item back when its holder's character goes, and
--       makes the command-bar bridge ServerStorage.DalbitFood.EatCall. The runtime calls it once, with its Tables
--       registry (and Setting, the contract's); remotes is ReplicatedStorage.DalbitFood.Remotes, where it makes Act
--       and ToastCue if they are missing (or a table of them). notice (FoodNotice's, the runtime's) shows the player
--       the toast for a hand act refused because the held glass or bottle is empty (HandServer).
--   Eat.REMOTE_ACT, Eat.remoteAct(api, char, act) -> ok, why?   the Act remote's dispatch, pure: the toast's api call,
--       or false and EatNames.WHY.notRemote for any other act (a pick, pour, bite, sip or drop is the hand's or the
--       tools')
--   After connect, for the NPC runtime (each returns true, or false and Interact's reason; an item is an entry):
--   Eat.pick(model, item)        picks up a dish's food with chopsticks (HeldKind Food), a glass or a bottle
--   Eat.bite(model) / Eat.sip(model)   a bite of the held food (EatFood's, as Eat.eat: every food is several bites,
--                                Kit.Food.Eat.Bites, shown as Hand.ATTR.BitesLeft and on the held model), a sip of the
--                                held glass; the dish or glass empties in visible stages (FoodModels.setLevel, setFill)
--   Eat.takePortion(dish) / Eat.portionsLeft(dish)   a shared dish's one portion taken now / how many it has left
--                                (EatFood's)
--   Eat.pour(fromModel, toGlass, bottle?)   fills toGlass from the held bottle, or (an NPC with a free hand) from
--                                `bottle` or the fullest bottle at its table; the bottle drops a shot
--   Eat.toast(model)             starts the group toast (brief 37 answers 32, 88, 96): the model raises the tool out, a
--                                drink or an empty hand; everyone seated at its table with a drink or a tool out joins,
--                                and the standing players within ToastRange with one (standing, everyone within
--                                ToastRange with one), NPC diners with a free hand picking their glass up (Toast.start)
--   Eat.drop(model)              puts the held item back at its entry's Pivot as it is now: where it was picked up,
--                                or where a move to another table re-laid it (brief 22 item 38; Food also sets the held
--                                copy's TableKey to that table); food goes back to the dish
--   Eat.heldOf(model)            -> HeldKind?, HeldItem?
--   Eat.onAct(fn)                fn(model, act, item, info?) after every act that stands (the meal's bites and sips);
--                                info is EatHold.ActInfo, set by the acts that have one (a bite's kind and grade)
--   Eat.pourBegin(model, target) / Eat.pourEnd(model)   the held pour into a glass entry or a diner's held glass, with
--                                spills (EatDrinks); Eat.swig(model); Eat.douse(model, key?) and Eat.stewWater(model,
--                                key?) with the held water bottle; Eat.jobDone(info) for FoodBus.JobDone;
--                                Eat.drinkHooks(hooks) wires postJob, noteSpill, douse and stewWater (EatDrinks.Hooks); the
--                                drinks' game side is EatDrinkWorld's
--   The hand's food acts (EatFood, brief 31 B3; the Hand remote's dispatcher calls them, as the NPC routine does):
--   Eat.eat(model), Eat.feed(model, diner), Eat.dip(model, key, spotId), Eat.wrap(model, leafEntry), Eat.spoon(model,
--   potEntry), Eat.stand(model) (a player's own as their Humanoid stands, watched here), Eat.restore(model) (a wrap put
--   back: its leaf and contents show again), Eat.scrapped(key, spotId) (after a place onto a Scrap spot),
--   Eat.stewStep(potEntry) (a pot's ClearPot when it has boiled dry) and Eat.jobDone(job) (FoodBus.JobDone's, wired
--   here); EatFoodWorld is their world, FoodBus.postJob their jobs' way out
--   The hand (6b3, C2 and C3): Eat.HAND is the dispatch (each Hand.ACT's api call and argument shapes) HandServer
--   decodes Remotes.Hand by; Eat.handPick(model, key, id, pieceId?), handPlace(model, key, spotId, at?), handReturn(model)
--   and handCut(model, key, pieceId, at) are EatHand's (the NPC routine calls them too); Eat.utensilOf(model);
--   The tools (brief 37): with deps.tools, Eat.core composes ToolActs (api.tools): a player's hand pick or wrap that
--   puts a tool kind in the hand passes its carry limit first (ctx.gates) and becomes a carried, equipped Tool after
--   (tools.adopt; a pick whose lift could not become one, its dish emptied, answers Gone and carries nothing, answer
--   142); a pick with a tool out puts the tool away first (answer 61); a hand pick, place or return heals the
--   hand first (tools.heal: a tool held with its Tool gone is cleared, a hand-held tool kind adopted or set back). Eating and feeding from the hand are
--   gone (answers 7, 8): Eat.HAND has no Eat or Feed row, so Remotes.Hand refuses them; a bite or sip is the tool's
--   Use on Remotes.Tools (ToolServer), and the NPC routine still calls Eat.eat and Eat.feed. Eat.give(model, recipe,
--   attrs, build?) hands a player a full drink as a glass tool (C3; the tower's coupe, answer 65).
--   Eat.onTablet(fn) takes Remotes.Tablet's requests (fn(player, key)). The grill's hand acts reach EatHand through
--   EatGrill (FoodGrill.new sets them); the game's side is EatHandWorld's.
-- An NPC's gesture plays here (Toast.gesture); a player plays their own on their Animator (FoodClient) as they click.
-- The rules are Interact's (ReplicatedStorage.DalbitFood.Interact); Eat.core(world, cfg, Interact, toast, deps?) ->
-- Api is the logic on a world of functions, which the offline tests drive with stand-ins. It is composed from EatHold
-- (the held record, the act context, pick, drop, forget, heldOf, seatInfo, onAct), EatFood (bite and the hand's food
-- acts) and EatDrinks (sip, pour, the toast); the game's world is EatWorld's, with EatHeldModel's held model in the hand. Names: EatNames.
-- Types: Api (the acts of EatHold, EatFood and EatDrinks; each module types the world it reads), RemoteCall (an
-- Eat.REMOTE_ACT row).
-- ModuleScript at ServerScriptService.DalbitFood.Eat. Mirror of studio/services/ServerScriptService/DalbitFood/Eat.luau
-- in the project folder.
local EatHold = require("./EatHold")
local EatFood = require("./EatFood")
local EatDrinks = require("./EatDrinks")
local EatNames = require("./EatNames")
local FoodNotice = require("./FoodNotice")
local EatHand = require("./EatHand")
local EatGrill = require("./EatGrill")
local PairInHand = require("./PairInHand")
local PourRules = require("./PourRules")
local ToolActs = require("./ToolActs")
local ToolStore = require("./ToolStore")
-- the drinks' job kinds (the rest are the food's): which module a FoodBus.JobDone goes to
local DRINK_JOBS: { [string]: boolean } = table.freeze({
	[PourRules.JOB.WipeSpill] = true,
	[PourRules.JOB.ReplaceWater] = true,
})
local function isDrinkJob(job: any): boolean
	return type(job) == "table" and DRINK_JOBS[job.kind] == true
end

local ACT, RIG, MODULE, CONFIG, ARG = EatNames.ACT, EatNames.RIG, EatNames.MODULE, EatNames.CONFIG, EatNames.ARG
local HELD = EatNames.HELD
-- seconds a new character's Humanoid is waited for before its held item is left to CharacterRemoving alone
local HUMANOID_WAIT = 10

-- the API Eat.core returns: the acts of EatHold, EatFood, EatDrinks and EatHand (the hand's are there when Eat.core
-- has deps.hand, as the live Eat always does), and eatHeld, the Hand remote's Eat
export type Api = EatHold.HoldActs & EatFood.FoodActs & EatDrinks.DrinkActs & EatHand.HandActs & {
	eatHeld: (char: EatHold.Diner) -> (boolean, string?),
	tools: ToolActs.Tools?,
}

-- the tools' values (brief 37): Kit.Food.Tools.Max, and ToolRules (ReplicatedStorage.DalbitFood's, passed in)
export type ToolCfg = { max: number, ToolRules: ToolRulesT }

-- Eat.core's optional parts: food, EatFood.deps' (the hand's food acts need them); hand, EatHand's rules (without
-- them the API has no hand acts); tools, the tools' values (with food and hand, the API has the tools: its world then
-- carries ToolActs.World's functions)
export type Deps = { food: EatFood.Deps?, hand: EatHand.Rules?, tools: ToolCfg? }

-- the API's values (EatHold.Diner, EatHold.Entry): Instances, typed as any so the offline luau-analyze, which has no
-- Roblox type definitions, reports only real problems
-- the modules Eat.connect wires, by type (each found at run time where the server keeps it)
type KitT = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type FoodBusT = typeof(require(game.ServerScriptService.DalbitNpcs.FoodBus))
type InteractT = typeof(require(game.ReplicatedStorage.DalbitFood.Interact))
type GrillT = typeof(require(game.ReplicatedStorage.DalbitFood.Grill))
type FoodModelsT = typeof(require(game.ReplicatedStorage.DalbitFood.FoodModels))
type TableItemsT = typeof(require(game.ReplicatedStorage.DalbitFood.TableItems))
type TableDetailT = typeof(require(game.ReplicatedStorage.DalbitFood.TableDetail))
type FoodRecipesT = typeof(require(game.ReplicatedStorage.DalbitFood.FoodRecipes))
type HandT = typeof(require(game.ReplicatedStorage.DalbitFood.Hand))
type HandRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.HandRules))
type SpotsT = typeof(require(game.ReplicatedStorage.DalbitFood.Spots))
type StewT = typeof(require(game.ReplicatedStorage.DalbitFood.Stew))
type FoodActRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.FoodActRules))
type MenuDataT = typeof(require(game.ReplicatedStorage.DalbitFood.MenuData))
type ToolRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.ToolRules))
type ToolNamesT = typeof(require(game.ReplicatedStorage.DalbitFood.ToolNames))
type ScopeT = typeof(require(game.ReplicatedStorage.DalbitFood.Scope))
type DropRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.DropRules))
type LimiterT = typeof(require(game.ReplicatedStorage.DalbitShared.Limiter))
type SayOnceT = typeof(require(game.ReplicatedStorage.DalbitShared.SayOnce))
type Diner = any -- a character Model
type Entry = any -- a TableItems entry

local Eat = {}

-- the functions the command-bar bridge may run
Eat.CALLS = table.freeze({
	pick = true,
	bite = true,
	sip = true,
	pour = true,
	toast = true,
	drop = true,
	heldOf = true,
	seatInfo = true,
	pourBegin = true,
	pourEnd = true,
	swig = true,
	douse = true,
	stewWater = true,
	-- the hand's food acts (EatFood, brief 31 B3)
	eat = true,
	feed = true,
	dip = true,
	wrap = true,
	spoon = true,
	stand = true,
	scrapped = true,
	stewStep = true,
	jobDone = true,
	-- the hand's pick, place, return and cut (EatHand, 6b3 C2)
	handPick = true,
	handPlace = true,
	handReturn = true,
	handCut = true,
	eatHeld = true,
} :: { [string]: boolean })

-- the hand's dispatch (6b3, C2): each Hand.ACT's api call and the shapes of its arguments (EatNames.ARG), which
-- HandServer decodes from Remotes.Hand. Pick, Place, Return and Cut are EatHand's; PourBegin, PourEnd and Toast
-- EatDrinks' (with Douse and StewWater, the held water bottle's splash on the grill and in the pot, by table key); Dip and
-- Wrap EatFood's. Eat, Feed and Swig have no row (brief 37 answers 7, 8, 148): a bite, sip or swig is the tool's Use. A
-- target is an entry by its table key and id, or a diner's held glass (Hand.TARGET.Held); Wrap's leaf is an entry only
Eat.HAND = table.freeze({
	Pick = EatHand.HAND.Pick,
	Place = EatHand.HAND.Place,
	Return = EatHand.HAND.Return,
	Cut = EatHand.HAND.Cut,
	PourBegin = { call = "pourBegin", args = { ARG.Target } },
	PourEnd = { call = "pourEnd", args = {} },
	Dip = { call = "dip", args = { ARG.Key, ARG.Name } },
	Wrap = { call = "wrap", args = { ARG.Entry } },
	Toast = { call = "toast", args = {} },
	Douse = { call = "douse", args = { ARG.Key } },
	StewWater = { call = "stewWater", args = { ARG.Key } },
} :: { [string]: { call: string, args: { string } } })

-- ---------------------------------------------------------------- the logic

-- the tools (brief 37), with the food's deps, the hand's rules and deps.tools; else nil
local function toolsOf(
	ctx: EatHold.Ctx,
	world: any,
	deps: Deps?,
	h: any,
	food: EatFood.FoodActs,
	drinks: EatDrinks.DrinkActs
): ToolActs.Tools?
	local cfg = if deps ~= nil then deps.tools else nil
	local foodDeps = if deps ~= nil then deps.food else nil
	local handRules = if deps ~= nil then deps.hand else nil
	if cfg == nil or foodDeps == nil or handRules == nil then
		return nil
	end
	local Rules, bites = foodDeps.Rules, foodDeps.bites
	return ToolActs.new(ctx, world, {
		Hand = handRules.Hand,
		Spots = handRules.Spots,
		ToolRules = cfg.ToolRules,
		store = ToolStore.new(),
		max = cfg.max,
		bitesFor = function(kind: string, entry: any): number
			return Rules.bitesFor(kind, bites, foodDeps.portionsOf(world.attrs(entry)))
		end,
		handReturn = h.handReturn,
		food = {
			eat = food.eat,
			wrap = food.wrap,
			takeWrap = food.takeWrap,
			takePortion = food.takePortion,
			scrapped = food.scrapped,
		},
		drinks = { sip = drinks.sip, swig = drinks.swig, mix = drinks.mix, spillAt = drinks.spillAt },
		grill = handRules.grill,
		sideClass = handRules.cfg.sideClass,
	})
end

-- world: EatHold.HoldWorld, EatFood.FoodWorld, EatDrinks.DrinkWorld and EatHand.HandWorld's functions, one table;
-- cfg: EatHold.Cfg; Interact: EatHold.InteractRules; toast: a Toast runner (EatDrinks.ToastRunner); deps: Eat.Deps
-- (the hand's food acts need deps.food, its pick, place, return and cut deps.hand). Each module types the part it reads.
function Eat.core(world: any, cfg: any, Interact: any, toast: any, deps: Deps?): Api
	local foodDeps = if deps ~= nil then deps.food else nil
	local handRules = if deps ~= nil then deps.hand else nil
	local ctx = EatHold.new(world, cfg, Interact)
	local hold = EatHold.acts(ctx)
	local food = EatFood.acts(ctx, world, foodDeps)
	local drinks = EatDrinks.acts(ctx, world, toast)
	local dishes: EatHand.Dishes? = if foodDeps ~= nil then { portionsLeft = food.portionsLeft } else nil
	local h: any = if handRules ~= nil then EatHand.acts(ctx, world, handRules, dishes) else {}
	local tools = toolsOf(ctx, world, deps, h, food, drinks)
	local api: any = {
		handPick = h.handPick,
		handPlace = h.handPlace,
		handReturn = h.handReturn,
		handCut = h.handCut,
		utensilOf = h.utensilOf,
		pick = hold.pick,
		drop = hold.drop,
		forget = hold.forget,
		heldOf = hold.heldOf,
		seatInfo = hold.seatInfo,
		onAct = hold.onAct,
		bite = food.bite,
		takePortion = food.takePortion,
		portionsLeft = food.portionsLeft,
		sip = drinks.sip,
		pour = drinks.pour,
		toast = drinks.toast,
		pourBegin = drinks.pourBegin,
		pourEnd = drinks.pourEnd,
		swig = drinks.swig,
		douse = drinks.douse,
		stewWater = drinks.stewWater,
		setHooks = drinks.setHooks,
		eat = food.eat,
		feed = food.feed,
		dip = food.dip,
		wrap = food.wrap,
		spoon = food.spoon,
		stand = food.stand,
		restore = food.restore,
		scrapped = food.scrapped,
		stewStep = food.stewStep,
		-- the Hand remote's Eat: a held glass is a sip, anything else one bite of EatFood's eat (which refuses a drink)
		eatHeld = function(char: EatHold.Diner): (boolean, string?)
			if hold.heldOf(char) == HELD.Glass then
				return drinks.sip(char)
			end
			return food.eat(char)
		end,
		-- FoodBus.JobDone: the drinks' jobs (ReplaceWater) and the food's (EmptyScrap, ClearPot)
		jobDone = function(job: any): any
			if isDrinkJob(job) then
				return drinks.jobDone(job)
			end
			return food.jobDone(job)
		end,
		tools = tools,
	}
	if tools ~= nil then
		-- each hand act heals the hand first (tools.heal), so a held item never locks the table; a pick puts a tool out
		-- away first (answer 61), and a seat Tool out once the hand holds what it picked (tools.stepAside); a pick or a
		-- wrap that put a tool kind in a player's hand makes it a carried tool. A
		-- pick whose lift could not become one (its dish had no portion left, its Tool was not made: adopt warns) left
		-- the hand empty and carries nothing, so it answers Gone (answer 142)
		local GONE = if handRules ~= nil then handRules.Hand.REASON.Gone else nil
		api.handPick = function(char: EatHold.Diner, key: string, id: string, pieceId: string?): (boolean, string?)
			tools.heal(char)
			tools.putAway(char)
			local ok, why = h.handPick(char, key, id, pieceId)
			if ok and ctx.held[char] ~= nil and not tools.adopt(char) and ctx.held[char] == nil then
				return false, GONE
			end
			if ok then
				tools.stepAside(char)
			end
			return ok, why
		end
		-- a pour heals the hand first too: a bottle tool's record whose Tool is not out never pours (answer 151)
		local pourBegin = api.pourBegin
		api.pourBegin = function(char: EatHold.Diner, target: EatHold.Entry): (boolean, string?)
			tools.heal(char)
			return pourBegin(char, target)
		end
		api.wrap = function(char: EatHold.Diner, leaf: EatHold.Entry): (boolean, string?)
			local ok, why = food.wrap(char, leaf)
			if ok then
				tools.adopt(char)
			end
			return ok, why
		end
		-- with a tool out, the hand's Place is its put back (onto the grill its Grill, the scrap dish its Scrap) and the
		-- hand's Return puts it away
		local SK = if handRules ~= nil then handRules.Spots.KIND else nil
		api.handPlace = function(char: EatHold.Diner, key: string, spotId: string, at: any?): (boolean, string?)
			tools.heal(char)
			if tools.hold.out(char) == nil or SK == nil then
				return h.handPlace(char, key, spotId, at)
			end
			local spot = world.spotInfo(key, spotId)
			local kind = if spot ~= nil then spot.kind else nil
			if kind == SK.Grill then
				return tools.grill(char, key, spotId, at)
			elseif kind == SK.Scrap then
				return tools.scrap(char, key, spotId, at)
			end
			return tools.putBack(char, key, spotId, at)
		end
		api.handReturn = function(char: EatHold.Diner): (boolean, string?)
			tools.heal(char)
			if tools.putAway(char) then
				return true, nil
			end
			return h.handReturn(char)
		end
	end
	return api :: Api
end

-- ---------------------------------------------------------------- publishing Kit.Food.Eat to the clients

-- The Configuration ReplicatedStorage.DalbitFood.<ConfigName> (replacing an old one): each number, string or boolean
-- of Kit.Food.Eat an attribute; a table's scalar entries as <name>_<key>; the anims as Anim_<act> (Kit.Npc.Anim's ids;
-- an id of 0 or none is left out, as the emotes'); Kit.Food.Grill as GrillJson.
function Eat.publish(folder: any, Kit: any): any
	local HttpService = game:GetService("HttpService")
	local V = Kit.Food.Eat
	local old = folder:FindFirstChild(V.ConfigName)
	if old ~= nil then
		old:Destroy()
	end
	local config = Instance.new("Configuration")
	config.Name = V.ConfigName
	local function scalar(v: any): boolean
		local t = type(v)
		return t == "number" or t == "string" or t == "boolean"
	end
	for name, value in V do
		if scalar(value) then
			config:SetAttribute(name, value)
		elseif type(value) == "table" and name ~= CONFIG.Anims then
			for k, v in value do
				if scalar(v) then
					config:SetAttribute(name .. CONFIG.Separator .. k, v)
				end
			end
		end
	end
	for act, key in V.Anims do
		local id = Kit.Npc.Anim[key]
		if id ~= nil and id ~= 0 then
			config:SetAttribute(CONFIG.AnimPrefix .. act, id)
		end
	end
	config:SetAttribute(CONFIG.GrillJson, HttpService:JSONEncode(Kit.Food.Grill))
	config.Parent = folder
	return config
end

-- ---------------------------------------------------------------- the game's wiring

local live: Api? = nil
local hand: any = nil -- HandServer's, once connected

-- the hand's food acts' wiring: the shared rules (EatFood.deps), FoodBus for their jobs (Food.server has waited for it)
-- and their world (EatFoodWorld); the toast's raise pauses a player's IK hand. Returns the deps and FoodBus (nil, warned,
-- where DalbitNpcs has none)
local function foodWiring(here: any, shared: any, Kit: any, world: any, modules: any, runner: any, say: any): (any, any)
	local FoodNames = require("./FoodNames")
	local npcs = here.Parent:FindFirstChild(FoodNames.MODULE.Npcs) -- ServerScriptService.DalbitNpcs
	local busModule = if npcs ~= nil then npcs:FindFirstChild(FoodNames.MODULE.FoodBus) else nil
	local bus = if busModule ~= nil then require(busModule) :: FoodBusT else nil
	if bus == nil then
		say("Eat: no FoodBus: the scrap dish and the stew pot post no jobs")
	end
	-- the SHARED modules EatFood.deps loads, by its names
	local loaded: { [string]: any } = {
		[EatFood.SHARED.Hand] = modules.Hand,
		[EatFood.SHARED.FoodModels] = modules.FoodModels,
		[EatFood.SHARED.Spots] = require(shared:WaitForChild(EatFood.SHARED.Spots)) :: SpotsT,
		[EatFood.SHARED.Stew] = require(shared:WaitForChild(EatFood.SHARED.Stew)) :: StewT,
		[EatFood.SHARED.Rules] = require(shared:WaitForChild(EatFood.SHARED.Rules)) :: FoodActRulesT,
		[EatFood.SHARED.Grill] = require(shared:WaitForChild(EatFood.SHARED.Grill)) :: GrillT,
	}
	local foodDeps = EatFood.deps(function(name: string): any
		local m = loaded[name]
		assert(m ~= nil, "Eat: EatFood.deps loads " .. name .. ", which Eat does not wire")
		return m
	end, Kit, bus, say)
	local EatFoodWorld = require("./EatFoodWorld")
	EatFoodWorld.install(world, modules, foodDeps)
	runner.defaults.pause = world.pause
	return foodDeps, bus
end

-- the Act remote's dispatch (C2): the acts a client may still send by Act, each to its api call. Only the toast: a
-- pick, pour, bite, sip or drop goes through the hand (Remotes.Hand, HandServer's access, reach and carry checks) or
-- the tools (Remotes.Tools), and the NPC runtime and the bars call Eat's functions directly
export type RemoteCall = (api: Api, char: Diner) -> (boolean, string?)
Eat.REMOTE_ACT = table.freeze({
	[ACT.toast] = function(api: Api, char: Diner): (boolean, string?)
		return api.toast(char)
	end,
} :: { [string]: RemoteCall })

-- one Act remote request: the allowed act's call, else refused (WHY.notRemote) with no state change
function Eat.remoteAct(api: Api, char: Diner, act: unknown): (boolean, string?)
	local call = if type(act) == "string" then Eat.REMOTE_ACT[act] else nil
	if call == nil then
		return false, EatNames.WHY.notRemote
	end
	return call(api, char)
end

function Eat.connect(
	remotes: any,
	Tables: any,
	Setting: any,
	notice: FoodNotice.Notice?,
	mealOf: ((player: Player) -> string?)?,
	meals: { originAt: (any, string) -> ToolStore.Origin?, bite: (any, any) -> () }?
): Api
	local here, say = script.Parent, warn
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ServerStorage = game:GetService("ServerStorage")
	local Kit = require(ServerStorage:WaitForChild(MODULE.Build):WaitForChild(MODULE.Kit)) :: KitT
	local V = Kit.Food.Eat
	local shared = ReplicatedStorage:WaitForChild(Kit.Food.Menu.Folder) -- ReplicatedStorage.DalbitFood, Menu's
	local Interact = require(shared:WaitForChild(MODULE.Interact)) :: InteractT
	local Grill = require(shared:WaitForChild(MODULE.Grill)) :: GrillT
	local FoodModels = require(shared:WaitForChild(MODULE.FoodModels)) :: FoodModelsT
	local TableItems = require(shared:WaitForChild(MODULE.TableItems)) :: TableItemsT
	local TableDetail = require(shared:WaitForChild(MODULE.TableDetail)) :: TableDetailT
	local Toast = require("./Toast")
	-- the held copies are built from the food's full recipes
	local FoodRecipes = require(shared:WaitForChild(MODULE.FoodRecipes)) :: FoodRecipesT
	FoodRecipes.register(TableDetail)

	Eat.publish(shared, Kit)
	-- Act and ToastCue in the Remotes Folder, made here when the runtime has not (a table of remotes is used as given)
	if typeof(remotes) == "Instance" then
		for _, name in { V.RemoteAct, V.RemoteToastCue } do
			if remotes:FindFirstChild(name) == nil then
				local r = Instance.new("RemoteEvent")
				r.Name = name
				r.Parent = remotes
			end
		end
	end
	local cfg = table.clone(V)
	cfg.Levels = Kit.Food.Models.Levels
	cfg.Pour = Kit.Food.Pour
	cfg.WaterSips = Kit.Food.Tools.WaterSips
	-- ServerStorage.<ServerFolder>: the toast's done event (6c's) and, below, the command-bar bridge
	local serverFolder = ServerStorage:FindFirstChild(V.ServerFolder)
	if serverFolder == nil then
		serverFolder = Instance.new("Folder")
		serverFolder.Name = V.ServerFolder
		serverFolder.Parent = ServerStorage
	end
	local doneEvent = serverFolder:FindFirstChild(V.ToastEvent)
	if doneEvent == nil then
		doneEvent = Instance.new("BindableEvent")
		doneEvent.Name = V.ToastEvent
		doneEvent.Parent = serverFolder
	end
	local runner = Toast.bind(remotes[V.RemoteToastCue], {
		anim = Kit.Npc.Anim[V.Anims.toast],
		clink = V.Clink.id,
		lead = V.ToastLead,
		settle = V.ToastSettle,
	}, doneEvent, mealOf)
	local modules = {
		V = V,
		A = Kit.Food.Detail.Attr,
		Kit = Kit,
		Tables = Tables,
		FoodModels = FoodModels,
		Grill = Grill,
		TableItems = TableItems,
		TableDetail = TableDetail,
		Players = Players, -- EatHeldModel's LEFT-HANDED hold: the character's player
	}
	modules.Hand = require(shared:WaitForChild(MODULE.Hand)) :: HandT
	local EatWorld = require("./EatWorld")
	local EatHeldModel = require("./EatHeldModel")
	local world = EatWorld.new(modules)
	if meals ~= nil then
		world.originAt = meals.originAt
		world.bite = meals.bite
	end
	EatHeldModel.install(world, modules)
	-- a hand holding a pair (the seat CHOPSTICKS out, or a food on the chopsticks) hides the diner's laid pair
	local inHand = PairInHand.new()
	function world.pairIn(char: Diner, source: PairInHand.Source, on: boolean)
		local held = inHand.set(char, source, on)
		local player = if held ~= nil then Players:GetPlayerFromCharacter(char) else nil
		if player ~= nil and held ~= nil then
			Setting.pairHeld(player, held)
		end
	end
	local EatDrinkWorld = require("./EatDrinkWorld")
	EatDrinkWorld.install(
		world,
		{ A = modules.A, Kit = Kit, Tables = Tables, Grill = Grill, TableItems = TableItems, shared = shared },
		serverFolder
	)
	world.gesture = Toast.gesture
	local foodDeps, bus = foodWiring(here, shared, Kit, world, modules, runner, say)
	-- the hand (6b3): its world, rules and remotes
	local handModules = {
		Hand = modules.Hand,
		HandRules = require(shared:WaitForChild(MODULE.HandRules)) :: HandRulesT,
		Spots = require(shared:WaitForChild(MODULE.Spots)) :: SpotsT,
		ToolNames = require(shared:WaitForChild(MODULE.ToolNames)) :: ToolNamesT,
		ToolRules = require(shared:WaitForChild(MODULE.ToolRules)) :: ToolRulesT,
	}
	local EatHandWorld = require("./EatHandWorld")
	EatHandWorld.install(world, {
		V = V,
		A = modules.A,
		Kit = Kit,
		Tables = Tables,
		Grill = Grill,
		TableItems = TableItems,
		Hand = handModules.Hand,
		Spots = handModules.Spots,
		ToolNames = handModules.ToolNames,
		ToolRules = handModules.ToolRules,
		FoodModels = FoodModels,
	})
	local KIND, RECIPE = EatNames.KIND, EatNames.RECIPE
	local handRules: EatHand.Rules = {
		Hand = handModules.Hand,
		HandRules = handModules.HandRules,
		Spots = handModules.Spots,
		cfg = {
			lift = {
				Piece = V.Piece,
				Kind = KIND,
				Recipe = RECIPE,
			},
			snap = Kit.Food.Hand.SnapRadius,
			sideClass = Kit.Food.Table.SideGrillClass,
			stripSlots = Kit.Food.Grill.Strip.Pieces,
			slotsOf = function(cls: string): number
				return Grill.slotsOf(Kit.Food.Grill, cls)
			end,
		},
		grill = EatGrill.get,
	}
	-- the tools (brief 37): their remotes, carried entries and world, before the core composes their acts
	local ToolServer = require("./ToolServer")
	local toolModules = {
		ToolRules = require(shared:WaitForChild(MODULE.ToolRules)) :: ToolRulesT,
		ToolNames = handModules.ToolNames,
		Scope = require(shared:WaitForChild(MODULE.Scope)) :: ScopeT,
	}
	local toolPrep = if typeof(remotes) == "Instance"
		then ToolServer.prepare(remotes, world, {
			Kit = Kit,
			TableItems = TableItems,
			Spots = handModules.Spots,
			Hand = handModules.Hand,
			Grill = Grill,
			MenuData = require(shared:WaitForChild(MODULE.MenuData)) :: MenuDataT,
			ToolNames = toolModules.ToolNames,
			ToolRules = toolModules.ToolRules,
			Scope = toolModules.Scope,
			DropRules = require(shared:WaitForChild(MODULE.DropRules)) :: DropRulesT,
		})
		else nil
	local toolCfg = if toolPrep ~= nil then { max = Kit.Food.Tools.Max, ToolRules = toolModules.ToolRules } else nil
	-- Setting is the contract's; the live setting's entries are found under Workspace.DalbitFood/Settings
	local api = Eat.core(world, cfg, Interact, runner, { food = foodDeps, hand = handRules, tools = toolCfg })
	live = api
	-- FoodBus.JobDone (C6): a scrap dish emptied, a pot taken away; it lasts as long as the server
	if bus ~= nil and bus.JobDone ~= nil then
		bus.JobDone.Event:Connect(api.jobDone)
	elseif bus ~= nil then
		say("Eat: FoodBus has no JobDone: an emptied scrap dish and a cleared pot stay on the table")
	end

	-- a player's Act: only Eat.REMOTE_ACT's acts (the toast); any other is refused with no state change and warned
	-- once per act (an act not among Interact.ACTS shares one warning, so a client's made-up names stay bounded)
	local acts: { [string]: boolean } = {}
	for _, a in Interact.ACTS do
		acts[a] = true
	end
	local warned: { [any]: boolean } = {}
	local otherAct = {} -- the warned key for every act not among Interact.ACTS
	remotes[V.RemoteAct].OnServerEvent:Connect(function(player: any, act: unknown)
		local char = player.Character
		if char == nil then
			return
		end
		local ok, why = Eat.remoteAct(api, char, act)
		local bucket = if type(act) == "string" and acts[act] == true then act else otherAct
		if not ok and why == EatNames.WHY.notRemote and warned[bucket] ~= true then
			warned[bucket] = true
			say(
				"Eat: the Act remote refused "
					.. tostring(act)
					.. " from "
					.. player.Name
					.. ": only the toast (Eat.REMOTE_ACT)"
			)
		end
	end)

	-- the held item goes back when the character does (death, respawn, leaving); an NPC's when its model leaves the
	-- place (the NPC runtime may also call Eat.drop as a party leaves)
	-- standing up: held food goes back to its spot, a drink stays (api.stand); one connection per character, gone with it
	local seated: { [any]: any } = {}
	setmetatable(seated, { __mode = "k" })
	local function watchSeat(char: Diner, h: any)
		if seated[char] ~= nil then
			return
		end
		seated[char] = h.Seated:Connect(function(active: boolean)
			if not active then
				api.stand(char)
			end
		end)
	end
	local function watch(player: any)
		player.CharacterRemoving:Connect(function(char: Diner)
			local c = seated[char]
			if c ~= nil then
				c:Disconnect()
				seated[char] = nil
			end
			api.forget(char)
			api.restore(char) -- a wrap in hand: its leaf and contents show on the plate again
		end)
		local function added(char: Diner)
			local h = char:WaitForChild(RIG.Humanoid, HUMANOID_WAIT)
			if h ~= nil then
				h.Died:Once(function()
					api.forget(char)
					api.restore(char)
				end)
				watchSeat(char, h)
			end
		end
		player.CharacterAdded:Connect(added)
		if player.Character ~= nil then
			world.spawn(added, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	local watched: { [any]: boolean } = {}
	setmetatable(watched, { __mode = "k" })
	api.onAct(function(char, act)
		if act == ACT.pick and not world.isPlayer(char) and watched[char] ~= true then
			watched[char] = true
			char.AncestryChanged:Connect(function()
				if char.Parent == nil then
					api.forget(char)
				end
			end)
		end
	end)

	-- the command-bar bridge: a command-bar require is not the game's, so a Play run reaches the live Eat through it
	local old = serverFolder:FindFirstChild(V.CallName)
	if old ~= nil then
		old:Destroy()
	end
	-- the calls by name, as the command-bar bridge names them: a lookup by a run-time name, which Api's intersection
	-- type cannot index
	local calls = api :: any
	local bridge = Instance.new("BindableFunction")
	bridge.Name = V.CallName
	bridge.OnInvoke = function(name: string, ...: any): ...any
		assert(Eat.CALLS[name], "EatCall: no call " .. tostring(name))
		return calls[name](...)
	end
	bridge.Parent = serverFolder

	-- the hand's remotes (C2): Hand, HandResult, HandAim and Tablet, their checks, HandOn and HandKey
	if typeof(remotes) == "Instance" then
		local HandServer = require("./HandServer")
		local dalbitShared = ReplicatedStorage:WaitForChild(MODULE.Shared)
		hand = HandServer.connect(remotes, api, {
			Kit = Kit,
			Tables = Tables,
			Setting = Setting,
			TableItems = TableItems,
			Hand = handModules.Hand,
			HandRules = handModules.HandRules,
			Spots = handModules.Spots,
			Limiter = require(dalbitShared:WaitForChild(MODULE.Limiter)) :: LimiterT,
			SayOnce = require(dalbitShared:WaitForChild(MODULE.SayOnce)) :: SayOnceT,
			rows = Eat.HAND,
			seatKey = world.seatKey,
			notice = notice,
		})
		local tools = api.tools
		if toolPrep ~= nil and tools ~= nil then
			ToolServer.connect(toolPrep, tools, hand, {
				Kit = Kit,
				Hand = handModules.Hand,
				TableItems = TableItems,
				Interact = Interact,
				ToolNames = toolModules.ToolNames,
				Scope = toolModules.Scope,
				notice = notice,
			})
		else
			say("Eat: the tools are not wired: picked food and drinks stay hand-held")
		end
	end
	return api
end

-- fn(player, key) for each Remotes.Tablet request (C8: B4's FoodTablets opens the menu); false before connect
function Eat.onTablet(fn: (player: any, key: string) -> ()): boolean
	if hand == nil then
		warn("Eat: onTablet before Eat.connect; the tablet's requests are not handled")
		return false
	end
	hand.onTablet(fn)
	return true
end

local function connected(): Api
	assert(live ~= nil, "Eat: not connected (the runtime calls Eat.connect)")
	return live
end

function Eat.pick(model: Diner, item: Entry): (boolean, string?)
	return connected().pick(model, item)
end
function Eat.bite(model: Diner): (boolean, string?)
	return connected().bite(model)
end
function Eat.takePortion(dish: Entry): boolean
	return connected().takePortion(dish)
end
function Eat.portionsLeft(dish: Entry): number?
	return connected().portionsLeft(dish)
end
function Eat.sip(model: Diner): (boolean, string?)
	return connected().sip(model)
end
function Eat.pour(fromModel: Diner, toGlass: Entry, bottle: Entry?): (boolean, string?)
	return connected().pour(fromModel, toGlass, bottle)
end
function Eat.toast(model: Diner): (boolean, string?)
	return connected().toast(model)
end
function Eat.drop(model: Diner): (boolean, string?)
	return connected().drop(model)
end
function Eat.pourBegin(model: Diner, target: any): (boolean, string?)
	return connected().pourBegin(model, target)
end
function Eat.pourEnd(model: Diner): (boolean, string?)
	return connected().pourEnd(model)
end
function Eat.swig(model: Diner): (boolean, string?)
	return connected().swig(model)
end
function Eat.douse(model: Diner, key: string?): (boolean, string?)
	return connected().douse(model, key)
end
function Eat.stewWater(model: Diner, key: string?): (boolean, string?)
	return connected().stewWater(model, key)
end
-- the drinks' hooks other owners wire (EatDrinks.Hooks: postJob, noteSpill, douse, stewWater, and overrides of the rest)
function Eat.drinkHooks(hooks: any)
	connected().setHooks(hooks)
end
function Eat.handPick(model: Diner, key: string, id: string, pieceId: string?): (boolean, string?)
	return connected().handPick(model, key, id, pieceId)
end
function Eat.handPlace(model: Diner, key: string, spotId: string, at: any?): (boolean, string?)
	return connected().handPlace(model, key, spotId, at)
end
function Eat.handReturn(model: Diner): (boolean, string?)
	return connected().handReturn(model)
end
function Eat.handCut(model: Diner, key: string, pieceId: string, at: number): (boolean, string?)
	return connected().handCut(model, key, pieceId, at)
end
function Eat.utensilOf(model: Diner): string
	return connected().utensilOf(model)
end
function Eat.heldOf(model: Diner): (string?, string?)
	return connected().heldOf(model)
end
function Eat.onAct(fn: EatHold.Listener)
	return connected().onAct(fn)
end
-- the hand's food acts (EatFood): eat to your own mouth, feed another diner, dip, wrap, a spoonful of stew, standing
-- up; after a place onto a Scrap spot, scrapped; the runtime's beat, stewStep; FoodBus.JobDone's job, jobDone
function Eat.eat(model: Diner): (boolean, string?)
	return connected().eat(model)
end
function Eat.feed(model: Diner, diner: Diner): (boolean, string?)
	return connected().feed(model, diner)
end
function Eat.dip(model: Diner, key: string, spotId: string): (boolean, string?)
	return connected().dip(model, key, spotId)
end
function Eat.wrap(model: Diner, leaf: Entry): (boolean, string?)
	return connected().wrap(model, leaf)
end
function Eat.spoon(model: Diner, pot: Entry): (boolean, string?)
	return connected().spoon(model, pot)
end
function Eat.stand(model: Diner): (boolean, string?)
	return connected().stand(model)
end
function Eat.restore(model: Diner)
	return connected().restore(model)
end
function Eat.scrapped(key: string, spotId: string): boolean
	return connected().scrapped(key, spotId)
end
function Eat.stewStep(pot: Entry): boolean
	return connected().stewStep(pot)
end
-- FoodBus.JobDone's payload (C6): a drinks job (PourRules.JOB: WipeSpill, ReplaceWater) gives EatDrinks' true or
-- false; any other kind gives EatFood's count of entries removed (EmptyScrap, ClearPot)
function Eat.jobDone(job: any): any
	local api = connected()
	if isDrinkJob(job) then
		return api.jobDone(job :: EatDrinks.JobInfo)
	end
	return api.jobDone(job :: EatFood.Job)
end

-- a full drink handed to a player as a glass tool (C3, brief 37: the tower's coupe, answer 65): recipe and attrs make
-- its carried entry (FoodKind, FoodItem, Fill), build its look where no recipe makes one; false and a Hand.REASON when
-- refused (HandsFull at the carry limit, the hotbar told)
function Eat.give(model: Diner, recipe: string, attrs: { [string]: any }, build: (() -> any?)?): (boolean, string?)
	local tools = connected().tools
	if tools == nil then
		warn("Eat: give before the tools are wired: " .. recipe .. " is not handed over")
		return false, nil
	end
	return tools.give(model, recipe, attrs, build)
end

-- FoodBus.collectEmpty (brief 37 answers 29, 81; Food.server sets it once Eat has connected): an NPC server takes a
-- laid-back empty vessel, a TableItems entry; false when it is gone or no longer tagged, and (warned once) while the
-- tools are not wired
local collectWarned = false -- the warning below is said once a server, as Life's servers ask on every round
function Eat.collectEmpty(npc: Diner, vessel: Configuration): boolean
	local tools = connected().tools
	if tools == nil then
		if not collectWarned then
			collectWarned = true
			warn("Eat: collectEmpty before the tools are wired: empty glasses and cups stay on the tables")
		end
		return false
	end
	return tools.collectEmpty(npc, vessel)
end

return Eat
