--!strict
-- Eating, drinking, pouring and the toast on the server (phase 6b1, decisions 8, 9, 22, e; brief 22 A6 and item 22). The
-- server owns what a diner holds: the character attributes HeldItem, HeldKind and SipAt, and the held model welded under
-- the character as Model "Held" (docs/detail-notes/6b/interfaces.md). Diners are character Models, players' and NPCs'
-- alike, so the NPC runtime calls the same functions a player's click reaches through the Act remote.
-- What lies on a table is TableItems entries (data, Workspace.DalbitFood/Tables/<key> and Settings/<key>): every act
-- works on entries, an entry's place is its Pivot. Holding a glass or a bottle builds a server copy of it from its
-- recipe's full (FoodRecipes, through TableDetail), welded in the hand as "Held" and carrying TableKey and ItemId, and
-- marks the entry Held (the clients hide theirs); a sip or a pour writes the entry's Fill and shows it on the copy; the
-- put-back destroys the copy and clears Held. Food is eaten with chopsticks from the dish where it lies.
--
--   Eat.connect(remotes, Tables, Setting) -> api   publishes Kit.Food.Eat (Eat.publish), binds Toast to remotes.ToastCue,
--       wires remotes.Act (the client's ("pick", key, id) | ("bite") | ("sip") | ("pour", key, id) | ("toast") |
--       ("drop"): key the table's GrillKey, id the entry's name, TableItems.find), puts a held item back when its
--       holder's character goes, and makes the command-bar bridge ServerStorage.DalbitFood.EatCall. The runtime calls it
--       once, with its Tables registry (and Setting, the contract's); remotes is ReplicatedStorage.DalbitFood.Remotes,
--       where it makes Act and ToastCue if they are missing (or a table of them).
--   After connect, for the NPC runtime (each returns true, or false and Interact's reason; an item is an entry):
--   Eat.pick(model, item)        picks up a dish's food with chopsticks (HeldKind Food), a glass or a bottle
--   Eat.bite(model) / Eat.sip(model)   a bite of the held food, a sip of the held glass; the dish or glass empties in
--                                visible stages (FoodModels.setLevel, setFill)
--   Eat.pour(fromModel, toGlass, bottle?)   fills toGlass from the held bottle, or (an NPC with a free hand) from
--                                `bottle` or the fullest bottle at its table; the bottle drops a shot
--   Eat.toast(model)             starts the group toast: everyone seated at the model's table holding a glass, NPC
--                                diners with a free hand picking theirs up (Toast.start)
--   Eat.drop(model)              puts the held item back at its entry's Pivot as it is now: where it was picked up,
--                                or where a move to another table re-laid it (brief 22 item 38; Food also sets the held
--                                copy's TableKey to that table); food goes back to the dish
--   Eat.heldOf(model)            -> HeldKind?, HeldItem?
--   Eat.onAct(fn)                fn(model, act, item) after every act that stands (the meal's bites and sips)
--   The hand (6b3, C2 and C3): Eat.HAND is the dispatch (each Hand.ACT's api call and argument shapes) HandServer
--   decodes Remotes.Hand by; Eat.handPick(model, key, id, pieceId?), handPlace(model, key, spotId, at?), handReturn(model)
--   and handCut(model, key, pieceId, at) are EatHand's (the NPC routine calls them too); Eat.utensilOf(model);
--   Eat.onTablet(fn) takes Remotes.Tablet's requests (fn(player, key)). The grill's hand acts reach EatHand through
--   EatGrill (FoodGrill.new sets them); the game's side is EatHandWorld's.
-- An NPC's gesture plays here (Toast.gesture); a player plays their own on their Animator (FoodClient) as they click.
-- The rules are Interact's (ReplicatedStorage.DalbitFood.Interact); Eat.core(world, cfg, Interact, toast) -> Api is the
-- logic on a world of functions, which the offline tests drive with stand-ins. It is composed from EatHold (the held
-- record, the act context, pick, drop, forget, heldOf, seatInfo, onAct), EatFood (bite) and EatDrinks (sip, pour, the
-- toast); the game's world is EatWorld's, with EatHeldModel's held model in the hand. Names: EatNames.
-- Types: Api (the acts of EatHold, EatFood and EatDrinks; each module types the world it reads).
-- ModuleScript at ServerScriptService.DalbitFood.Eat. Mirror of studio/services/ServerScriptService/DalbitFood/Eat.luau
-- in the project folder.
local EatHold = require("./EatHold")
local EatFood = require("./EatFood")
local EatDrinks = require("./EatDrinks")
local EatNames = require("./EatNames")
local EatHand = require("./EatHand")
local EatGrill = require("./EatGrill")

local ACT, RIG, MODULE, CONFIG, ARG = EatNames.ACT, EatNames.RIG, EatNames.MODULE, EatNames.CONFIG, EatNames.ARG
-- seconds a new character's Humanoid is waited for before its held item is left to CharacterRemoving alone
local HUMANOID_WAIT = 10

-- the API Eat.core returns, the acts of EatHold, EatFood and EatDrinks (HoldActs, FoodActs, DrinkActs: a module's
-- exported types reach only a plain require, which the place's sibling require is not)
export type Api =
	typeof(EatHold.acts(nil :: any))
	& typeof(EatFood.acts(nil :: any, nil :: any))
	& typeof(EatDrinks.acts(nil :: any, nil :: any, nil :: any))

-- the API's values (EatHold.Diner, EatHold.Entry): Instances, typed as any so the offline luau-analyze, which has no
-- Roblox type definitions, reports only real problems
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
	handPick = true,
	handPlace = true,
	handReturn = true,
	handCut = true,
} :: { [string]: boolean })

-- the hand's dispatch (6b3, C2): each Hand.ACT's api call and the shapes of its arguments (EatNames.ARG), which
-- HandServer decodes from Remotes.Hand. Pick, Place, Return and Cut are EatHand's; the drinks' (B1's EatDrinks) and the
-- food's (B3's EatFood) name the api functions their modules add to Eat.core; an act whose function is not there yet is
-- refused (Gone) with a warning
Eat.HAND = table.freeze({
	Pick = EatHand.HAND.Pick,
	Place = EatHand.HAND.Place,
	Return = EatHand.HAND.Return,
	Cut = EatHand.HAND.Cut,
	PourBegin = { call = "pourBegin", args = { ARG.Target } },
	PourEnd = { call = "pourEnd", args = {} },
	Swig = { call = "swig", args = {} },
	Eat = { call = "eatHeld", args = {} },
	Feed = { call = "feed", args = { ARG.Diner } },
	Dip = { call = "dip", args = { ARG.Key, ARG.Name } },
	Wrap = { call = "wrap", args = { ARG.Key, ARG.Name } },
	Toast = { call = "toast", args = {} },
} :: { [string]: { call: string, args: { string } } })

-- ---------------------------------------------------------------- the logic

-- world: EatHold.HoldWorld, EatFood.FoodWorld and EatDrinks.DrinkWorld's functions, one table; cfg: EatHold.Cfg;
-- Interact: EatHold.InteractRules; toast: a Toast runner (EatDrinks.ToastRunner). Each module types the part it reads.
-- hand: EatHand's rules (Hand, HandRules, Spots, cfg, grill); without it the API has no hand acts (the legacy tests)
function Eat.core(world: any, cfg: any, Interact: any, toast: any, hand: EatHand.Rules?): Api
	local ctx = EatHold.new(world, cfg, Interact)
	local hold = EatHold.acts(ctx)
	local food = EatFood.acts(ctx, world)
	local drinks = EatDrinks.acts(ctx, world, toast)
	local h: any = if hand ~= nil then EatHand.acts(ctx, world, hand) else {}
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
		sip = drinks.sip,
		pour = drinks.pour,
		toast = drinks.toast,
	}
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

function Eat.connect(remotes: any, Tables: any, Setting: any): Api
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ServerStorage = game:GetService("ServerStorage")
	local Kit = require(ServerStorage:WaitForChild(MODULE.Build):WaitForChild(MODULE.Kit)) :: any
	local V = Kit.Food.Eat
	local shared = ReplicatedStorage:WaitForChild(Kit.Food.Menu.Folder) -- ReplicatedStorage.DalbitFood, Menu's
	local Interact = require(shared:WaitForChild(MODULE.Interact)) :: any
	local Grill = require(shared:WaitForChild(MODULE.Grill)) :: any
	local FoodModels = require(shared:WaitForChild(MODULE.FoodModels)) :: any
	local TableItems = require(shared:WaitForChild(MODULE.TableItems)) :: any
	local TableDetail = require(shared:WaitForChild(MODULE.TableDetail)) :: any
	local here = script.Parent -- ServerScriptService.DalbitFood
	local Toast = require(here:WaitForChild(MODULE.Toast)) :: any
	-- the held copies are built from the food's full recipes
	local FoodRecipes = require(shared:WaitForChild(MODULE.FoodRecipes)) :: any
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
	}, doneEvent)
	local modules = {
		V = V,
		A = Kit.Food.Detail.Attr,
		Kit = Kit,
		Tables = Tables,
		FoodModels = FoodModels,
		Grill = Grill,
		TableItems = TableItems,
		TableDetail = TableDetail,
	}
	modules.Hand = require(shared:WaitForChild(MODULE.Hand)) :: any
	local EatWorld = require(here:WaitForChild(MODULE.EatWorld)) :: any
	local EatHeldModel = require(here:WaitForChild(MODULE.EatHeldModel)) :: any
	local world = EatWorld.new(modules)
	EatHeldModel.install(world, modules)
	world.gesture = Toast.gesture
	-- the hand (6b3): its world, rules and remotes
	local handModules = {
		Hand = modules.Hand,
		HandRules = require(shared:WaitForChild(MODULE.HandRules)) :: any,
		Spots = require(shared:WaitForChild(MODULE.Spots)) :: any,
	}
	local EatHandWorld = require(here:WaitForChild(MODULE.EatHandWorld)) :: any
	EatHandWorld.install(world, {
		V = V,
		A = modules.A,
		Kit = Kit,
		Tables = Tables,
		Grill = Grill,
		TableItems = TableItems,
		Hand = handModules.Hand,
		Spots = handModules.Spots,
	})
	local KIND, RECIPE = EatNames.KIND, EatNames.RECIPE
	local handRules: EatHand.Rules = {
		Hand = handModules.Hand,
		HandRules = handModules.HandRules,
		Spots = handModules.Spots,
		cfg = {
			lift = {
				Piece = V.Piece,
				SpoonItems = Kit.Food.Hand.SpoonItems,
				Kind = KIND,
				Recipe = RECIPE,
			},
			snap = Kit.Food.Hand.SnapRadius,
			sideClass = Kit.Food.Table.SideGrillClass,
		},
		grill = EatGrill.get,
	}
	-- Setting is the contract's; the live setting's entries are found under Workspace.DalbitFood/Settings
	local api = Eat.core(world, cfg, Interact, runner, handRules)
	live = api

	-- a player's clicks: the act's name, and for pick and pour the entry it is on (its table's key and its id); the
	-- rest is Interact's
	local acts: { [string]: boolean } = {}
	for _, a in Interact.ACTS do
		acts[a] = true
	end
	local calls = api :: any -- the acts by name, as the remote names them
	remotes[V.RemoteAct].OnServerEvent:Connect(function(player: any, act: unknown, key: unknown, id: unknown)
		local char = player.Character
		if char == nil or type(act) ~= "string" or acts[act] ~= true then
			return
		end
		if act == ACT.pick or act == ACT.pour then
			local target = if type(key) == "string" and type(id) == "string" then TableItems.find(key, id) else nil
			if target == nil then
				return
			end
			calls[act](char, target)
		else
			calls[act](char)
		end
	end)

	-- the held item goes back when the character does (death, respawn, leaving); an NPC's when its model leaves the
	-- place (the NPC runtime may also call Eat.drop as a party leaves)
	local function watch(player: any)
		player.CharacterRemoving:Connect(function(char: Diner)
			api.forget(char)
		end)
		player.CharacterAdded:Connect(function(char: Diner)
			local h = char:WaitForChild(RIG.Humanoid, HUMANOID_WAIT)
			if h ~= nil then
				h.Died:Once(function()
					api.forget(char)
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	local watched: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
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
	local bridge = Instance.new("BindableFunction")
	bridge.Name = V.CallName
	bridge.OnInvoke = function(name: string, ...: any): ...any
		assert(Eat.CALLS[name], "EatCall: no call " .. tostring(name))
		return calls[name](...)
	end
	bridge.Parent = serverFolder

	-- the hand's remotes (C2): Hand, HandResult, HandAim and Tablet, their checks, HandOn and HandKey
	if typeof(remotes) == "Instance" then
		local HandServer = require(here:WaitForChild(MODULE.HandServer)) :: any
		hand = HandServer.connect(remotes, api, {
			Kit = Kit,
			Tables = Tables,
			Setting = Setting,
			TableItems = TableItems,
			Hand = handModules.Hand,
			HandRules = handModules.HandRules,
			Spots = handModules.Spots,
			Interact = Interact,
			rows = Eat.HAND,
			seatKey = world.seatKey,
		})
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
function Eat.handPick(model: Diner, key: string, id: string, pieceId: string?): (boolean, string?)
	return (connected() :: any).handPick(model, key, id, pieceId)
end
function Eat.handPlace(model: Diner, key: string, spotId: string, at: any?): (boolean, string?)
	return (connected() :: any).handPlace(model, key, spotId, at)
end
function Eat.handReturn(model: Diner): (boolean, string?)
	return (connected() :: any).handReturn(model)
end
function Eat.handCut(model: Diner, key: string, pieceId: string, at: number): (boolean, string?)
	return (connected() :: any).handCut(model, key, pieceId, at)
end
function Eat.utensilOf(model: Diner): string
	return (connected() :: any).utensilOf(model)
end
function Eat.heldOf(model: Diner): (string?, string?)
	return connected().heldOf(model)
end
function Eat.onAct(fn: (char: Diner, act: string, item: string?) -> ())
	return connected().onAct(fn)
end

return Eat
