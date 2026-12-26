--!strict
-- The food loop at the grill tables (phase 6b1, brief 22 stage A: A1, A3 and A4's wiring; docs/detail-notes/6b-design.md
-- decisions 1-23; the runtime contract docs/detail-notes/6b/interfaces.md). Values: Kit.Food (Table, Grill, Eat, Menu,
-- Kitchen, Models); the pure rules are FoodRules, the grills' registry Tables, the live setting Setting.
--
-- This script is the wiring: it requires the modules, makes the one shared state (FoodState) and hands it to the
-- modules that each own one part of the loop, sets FoodBus' calls and MenuServer's hooks, and runs the loop.
--   FoodNames     the names Food looks up or compares that Kit does not name
--   FoodState     the shared state: each table's record and each player's meal (owned here)
--   FoodWorld     the folders, the Grill remote and the events made at start, and the shared lookups
--   FoodLay       delivered trays laid as TableItems entries, entries laid again on another table, finished dishes
--   FoodGrill     the grill's acts on its record and its slabs, the Grill remote, NPC diners' and staff's grilling
--   FoodTablets   the grills' and tablet places' tablets, the tablet place seats' MENU prompts, the tablets' notes
--   FoodSittings  the grill tables' empty settings (matched at a new Building) and each tick's sittings
--   FoodMeals     the players' meals, their open orders and gift state on the panel, MealComplete
--   FoodHooks     MenuServer.hooks, FoodBus.sendGift and the delivered trays (FoodBus.Delivered)
--   FoodTray      the visible tray: FoodBus.trayFor (a ticket's pieces on one or two trays), FoodBus.trayForJob (a
--                 SwapGrate's or ReplaceWater's load on one) and FoodBus.setDown
--   FoodMoves     a place moved to another table (Setting.onMoved) or ended (Setting.onEnded)
--   FoodWire      the 6b3 hooks' pure side: the drinks' hooks (Eat.drinkHooks) and the stew's water
--   FoodNpcBite   FoodBus.npcBite: an NPC diner's bite or sip taking the nearest unfinished dish or glass down (rules: NpcBite)
--   FoodNotice    the player's toast when an order is refused, can't be delivered or follows them (m.notice), or a
--                 hand act is refused for an empty glass or bottle (Eat.connect's notice): sent on
--                 the MOON toast (ReplicatedStorage.<Kit.Profile.Client.Folder>.<Toast>, found at each send, as the
--                 profile server makes it afresh)
--   FoodFollow    whether a meal at a tablet place follows its player (FoodMeals.setFollow, FoodMoves.followFromTablet)
--
-- At start: the meat's tones published as a Configuration under ReplicatedStorage.DalbitFood (FoodModels.publishTones;
-- Eat publishes Kit.Food.Grill as its GrillJson), FoodWorld's folders, remote and events, Eat connected (Eat.connect),
-- Setting started and connected; at each new Workspace.Dalbit.Building the settings are cleared, the folders emptied,
-- the state reset, the registry started (Tables.start) and the empty settings matched.
-- Every Table.Tick: FoodSittings.sittings, then FoodGrill.step (Grill v2's clock: flare-ups, the grate's dirt and its
-- SwapGrate, each grill Part's Grill.encodeGrill attributes, a burn's CHEF), FoodTablets.syncPlaceTablets (with the Open
-- tables' extents), then FoodMeals.step, FoodSittings.assigned, the seated meals' notes (FoodTablets.notes), then
-- Eat.stewStep on every Stew entry under Tables (each pot's ClearPot once it has boiled dry).
-- Once Eat has connected, Setting.onFlair gets the tools' flair (tools.flair), so an equip rebuilds the player's seat
-- CHOPSTICKS in their new look (brief 74 item 35).
-- The 6b3 hooks (interfaces.md C6, C7): the grill's CHEF tally goes to FoodMeals.noteChef (grill.setChef); once Eat has
-- connected, Eat.drinkHooks gets FoodWire's postJob (FoodBus.postJob read at each call), noteSpill (FoodMeals.noteSpill
-- for a player's character; an NPC's is skipped), douse (grill.hand.douse on the table's grill) and stewWater (Stew.water on
-- the table's pot). MenuServer's mayOrderAt
-- is Tables.mayOrder (FoodHooks). The grate's SwapGrate job (C6) is posted through FoodWire.grateSwap from the grill's
-- onSwapGrate, at the table's Grill spot, and its FoodBus.JobDone swaps the grate (FoodGrill.swapGrate). Every warning
-- goes out once per reason (FoodWire.sayOnce).
-- FoodBus gets keyOf (Tables.grillKeyOf: a seat's grill key only; a party with none orders no raw meat), placeOf (a
-- Seat's table key and menu place, a grill's or a tablet place's), trayFor, trayForJob and setDown (FoodTray's), hasFood,
-- npcGrill, help and sendGift, and, once Eat has connected, collectEmpty (Eat.collectEmpty: the servers' tidy of an
-- empty glass or cup laid back). The kitchen's time is Life's os.clock(); grill time is FoodWorld.now.
-- REQUEST GRILL (FoodGrillFor) rides the same wiring: MenuServer's onGrill and onOpen, FoodBus.visit and the grill's onClear.
-- A staff player's GRILL FOR GUESTS visit gets FoodBus.grillSeam (FoodTableside) and the meals' onShift (DalbitWork's TablesideHooks).
-- Connections: the Grill remote, FoodBus.Delivered, FoodBus.JobDone (the grate's and REQUEST GRILL's) and the Players events last as long
-- as this script; each player's and character's last as long as that Instance; each prompt's as long as the prompt.
-- Script at ServerScriptService.DalbitFood.Food. Mirror of studio/services/ServerScriptService/DalbitFood/Food.server.luau
-- in the project folder.
local FoodNames = require("./FoodNames")

local MODULE = FoodNames.MODULE

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

-- the siblings' types (a type only, never run): sibling() finds each by name
type FoodStateT = typeof(require("./FoodState"))
type FoodWorldT = typeof(require("./FoodWorld"))
type FoodLayT = typeof(require("./FoodLay"))
type FoodGrillT = typeof(require("./FoodGrill"))
type FoodTabletsT = typeof(require("./FoodTablets"))
type FoodSittingsT = typeof(require("./FoodSittings"))
type FoodMealsT = typeof(require("./FoodMeals"))
type FoodHooksT = typeof(require("./FoodHooks"))
type FoodMovesT = typeof(require("./FoodMoves"))
type KitT = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type BuildNamesT = typeof(require(game.ServerStorage.DalbitBuild.BuildNames))
type GrillT = typeof(require(game.ReplicatedStorage.DalbitFood.Grill))
type FoodModelsT = typeof(require(game.ReplicatedStorage.DalbitFood.FoodModels))
type TableItemsT = typeof(require(game.ReplicatedStorage.DalbitFood.TableItems))
type StewT = typeof(require(game.ReplicatedStorage.DalbitFood.Stew))
type FoodActRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.FoodActRules))
type KitchenT = typeof(require(game.ServerScriptService.DalbitNpcs.Kitchen))
type FoodBusT = typeof(require(game.ServerScriptService.DalbitNpcs.FoodBus))
type EatT = typeof(require("./Eat"))
type SpotsT = typeof(require(game.ReplicatedStorage.DalbitFood.Spots))
type ServiceT = typeof(require(game.ServerScriptService.DalbitNpcs.Service))
type TablesideRulesT = typeof(require(game.ReplicatedStorage.DalbitTableside.TablesideRules))
type TablesideConfigT = typeof(require(game.ReplicatedStorage.DalbitTableside.TablesideConfig))
type LineRulesT = typeof(require(game.ReplicatedStorage.DalbitLine.LineRules))
type LineNamesT = typeof(require(game.ReplicatedStorage.DalbitLine.LineNames))
type TablesideNamesT = typeof(require(game.ReplicatedStorage.DalbitTableside.TablesideNames))
type TablesideHooksT = typeof(require(game.ServerScriptService.DalbitWork.TablesideHooks))

local here = script.Parent
local function sibling(name: string): any
	return require(here:WaitForChild(name))
end

local build = ServerStorage:WaitForChild(MODULE.Build)
local Kit = require(build:WaitForChild(MODULE.Kit)) :: KitT
local BuildNames = require(build:WaitForChild(MODULE.BuildNames)) :: BuildNamesT
local T = Kit.Food.Table
local shared = ReplicatedStorage:WaitForChild(MODULE.Shared)
local npcs = ServerScriptService:WaitForChild(MODULE.Npcs)
local line = ReplicatedStorage:WaitForChild(MODULE.Line)
local FoodWire = require("./FoodWire")
local FoodNotice = require("./FoodNotice")
local FoodGrillFor = require("./FoodGrillFor")
local FoodTableside = require("./FoodTableside")
local FoodNpcBite = require("./FoodNpcBite")

-- every warning of this script goes out here, once per reason (the loop's errors by their message)
local report = FoodWire.sayOnce(warn)

-- the player's toast: the MOON toast's RemoteEvent, looked up at each send (the profile server makes it afresh)
local profileNames = Kit.Profile.Client
local function sendToast(player: Player, words: string): boolean
	local profile = ReplicatedStorage:FindFirstChild(profileNames.Folder)
	local remote = if profile ~= nil then profile:FindFirstChild(profileNames.Toast) else nil
	if remote == nil or not remote:IsA(FoodNames.CLASS.RemoteEvent) then
		return false
	end
	remote:FireClient(player, words)
	return true
end
local notice = FoodNotice.new({
	words = Kit.Food.Menu.Notice,
	gap = Kit.Food.Menu.NoticeGap,
	now = os.clock,
	send = sendToast,
	say = report,
})

local m = {
	Kit = Kit,
	BuildNames = BuildNames,
	Tables = sibling(MODULE.Tables),
	Setting = sibling(MODULE.Setting),
	FoodRules = sibling(MODULE.FoodRules),
	MenuServer = sibling(MODULE.MenuServer),
	Grill = require(shared:WaitForChild(MODULE.Grill)) :: GrillT,
	FoodModels = require(shared:WaitForChild(MODULE.FoodModels)) :: FoodModelsT,
	TableItems = require(shared:WaitForChild(MODULE.TableItems)) :: TableItemsT,
	FoodBus = require(npcs:WaitForChild(MODULE.FoodBus)) :: FoodBusT,
	Kitchen = require(npcs:WaitForChild(MODULE.Kitchen)) :: KitchenT,
	LineRules = require(line:WaitForChild(MODULE.LineRules)) :: LineRulesT,
	LineNames = require(line:WaitForChild(MODULE.LineNames)) :: LineNamesT,
	shared = shared,
	npcs = npcs,
	notice = notice,
}
local Tables, Setting, FoodBus = m.Tables, m.Setting, m.FoodBus

local FoodState = sibling(MODULE.FoodState) :: FoodStateT
local FoodWorld = sibling(MODULE.FoodWorld) :: FoodWorldT
local FoodLay = sibling(MODULE.FoodLay) :: FoodLayT
local FoodGrill = sibling(MODULE.FoodGrill) :: FoodGrillT
local FoodTablets = sibling(MODULE.FoodTablets) :: FoodTabletsT
local FoodSittings = sibling(MODULE.FoodSittings) :: FoodSittingsT
local FoodMeals = sibling(MODULE.FoodMeals) :: FoodMealsT
local FoodHooks = sibling(MODULE.FoodHooks) :: FoodHooksT
local FoodMoves = sibling(MODULE.FoodMoves) :: FoodMovesT
local EatNames = require("./EatNames")

-- ---------------------------------------------------------------- published values
-- the meat's tones (FoodModels.publishTones: FoodTone.publish over its ramp, the Configuration the clients read)
do
	local publishTones = m.FoodModels.publishTones
	local ok, err = pcall(function()
		local publish = assert(publishTones, "FoodModels has no publishTones")
		publish(shared)
	end)
	if not ok then
		local why = "Food: the meat's tones were not published: " .. tostring(err)
		report(why, why)
	end
end

-- ---------------------------------------------------------------- the modules
local st = FoodState.new()
local world = FoodWorld.new(m)
local lay = FoodLay.new(m, world)
local grill = FoodGrill.new(m, world, st)
local tablets = FoodTablets.new(m, world, st)
local sittings = FoodSittings.new(m, world, st, grill, tablets)
local meals = FoodMeals.new(m, world, st)
local hooks = FoodHooks.new(m, world, st, lay, meals, tablets)
local moves = FoodMoves.new(m, world, st, lay, grill, tablets)
meals.setFollow(moves.followFromTablet)

world.grillRemote.OnServerEvent:Connect(grill.onRemote)

Players.PlayerRemoving:Connect(function(player: any)
	xpcall(meals.endMeal, function(err: any)
		local why = "Food: " .. player.Name .. "'s meal: " .. tostring(err)
		report(why, why)
	end, player)
	grill.forgetPlayer(player)
	notice.forget(player)
	Setting.equip(player, nil)
	Setting.leave(player)
end)

hooks.install()
FoodBus.sendGift = hooks.sendGift
FoodBus.Delivered.Event:Connect(hooks.onDelivered)
moves.connect()

-- ---------------------------------------------------------------- start and the loop
-- eating, pouring and the toast (the client slice's Eat): its Configuration, the Act and ToastCue remotes, its bridge
local Eat = sibling(MODULE.Eat) :: EatT
local eatConnected = false
do
	local eatApi: any = nil
	local ok, err = pcall(function()
		eatApi = Eat.connect(world.remotes, Tables, Setting, notice, meals.mealIdOf, meals)
	end)
	eatConnected = ok
	if ok then
		hooks.eatConnected(Eat)
		-- an equip rebuilds the player's seat CHOPSTICKS in their new look (brief 74 item 35)
		local tools = eatApi.tools
		if tools ~= nil then
			meals.setCarries(tools.carries)
			Setting.onFlair(tools.flair)
			-- a player already equipped when this connects has their look kept too
			for _, player in Players:GetPlayers() do
				tools.flair(player, Setting.flairOf(player))
			end
		end
	else
		local why = "Food: Eat did not connect: " .. tostring(err)
		report(why, why)
	end
end

-- the 6b3 hooks (interfaces.md C6, C7): the grill's CHEF tally into the meals, and the drinks' jobs, spills and stew
local A = Kit.Food.Detail.Attr
local STEW = EatNames.KIND.Stew
local Stew = require(shared:WaitForChild(MODULE.Stew)) :: StewT
local FoodActRules = require(shared:WaitForChild(MODULE.FoodActRules)) :: FoodActRulesT
-- the stew pots on a table (its Tables folder's Stew entries)
local function potsAt(key: string): { any }
	local out = {}
	for _, entry in m.TableItems.entries(world.tablesRoot:FindFirstChild(key)) do
		if entry:GetAttribute(A.FoodKind) == STEW then
			table.insert(out, entry)
		end
	end
	return out
end
if meals.noteChef ~= nil then
	grill.setChef(meals.noteChef)
else
	report(MODULE.FoodMeals, "Food: FoodMeals has no noteChef: CHEF is not counted")
end
if eatConnected then
	local stewWater = FoodWire.stewWater({
		potsAt = potsAt,
		read = m.TableItems.read,
		write = m.TableItems.set,
		Stew = Stew,
		cfg = Kit.Food.Stew,
		levels = Kit.Food.Models.Levels,
		levelFor = FoodActRules.levelFor,
		levelAttr = A.Level,
		now = world.now,
	})
	Eat.drinkHooks(FoodWire.drinkHooks({
		bus = FoodBus,
		playerOf = function(char: any): any
			return Players:GetPlayerFromCharacter(char)
		end,
		noteSpill = meals.noteSpill,
		douse = grill.hand.douse,
		stewWater = stewWater,
		poured = hooks.poured,
		say = report,
	}))
	-- the servers' tidy (brief 37 answers 29, 81): an empty glass or cup laid back is theirs to collect
	FoodBus.collectEmpty = Eat.collectEmpty
	-- an NPC diner's bite or sip (brief 72 item 17): the nearest unfinished dish or glass goes down as a player's does
	FoodBus.npcBite = FoodNpcBite.new(m, world, Eat)
else
	report(MODULE.Eat, "Food: Eat is not connected: no drink hooks, no stew beat and no tidy of empty glasses")
end
-- each live stew pot's beat (Eat.stewStep: its ClearPot once it has boiled dry), on the loop's tick
local function stewBeat()
	for _, folder in world.tablesRoot:GetChildren() do
		for _, pot in potsAt(folder.Name) do
			Eat.stewStep(pot)
		end
	end
end
FoodBus.keyOf = Tables.grillKeyOf
FoodBus.destinationFor = Tables.destinationFor
FoodBus.current = Tables.current
FoodBus.surface = Tables.surface
-- the key and menu place of a Seat's table (a grill's or a tablet place's), or nil
FoodBus.placeOf = function(seat: any): (string?, string?)
	local key = Tables.ofSeat(seat)
	if not key then
		return nil, nil
	end
	return key, tablets.placeOf(key)
end
-- the visible tray (interfaces.md C6): a ticket's pieces on one or two trays, laid at the set-down
local FoodTray = require("./FoodTray")
local foodTray = FoodTray.new(m, lay, nil, world.seatOf)
FoodBus.trayFor = foodTray.trayFor
FoodBus.trayForJob = foodTray.trayForJob
tablets.usePickups(foodTray.pickup)
FoodBus.setDown = foodTray.setDown
FoodBus.hasFood = world.hasFood
FoodBus.npcGrill = grill.npcGrill
FoodBus.help = grill.help
-- the grate's job (C6 SwapGrate): posted at the table's Grill spot when Grill.needsSwap turns true, its JobDone swaps
-- the grate (FoodWire.grateSwap)
do
	local Spots = require(shared:WaitForChild(FoodTray.NAME.Spots)) :: SpotsT
	local Service = require(npcs:WaitForChild(FoodTray.NAME.Service)) :: ServiceT
	local grateSwap = FoodWire.grateSwap({
		post = FoodWire.poster(FoodBus, report),
		kind = Service.KIND.SwapGrate,
		spotId = Spots.KIND.Grill,
		swap = grill.swapGrate,
		say = report,
	})
	grill.onSwapGrate(grateSwap.due)
	FoodBus.JobDone.Event:Connect(grateSwap.done)
end
local grillStep: ((t: number) -> ())? = nil -- REQUEST GRILL's step (set below), run on the loop's tick
-- REQUEST GRILL (brief 61 item 57): the chip's press posts a GrillFor job at the table's Grill spot at player priority, an NPC
-- server's visit answers it (FoodBus.visit, FoodGrill.visit), and its JobDone, a sitting's end or an idle grill closes it
-- (FoodGrillFor)
do
	local Spots = require(shared:WaitForChild(FoodTray.NAME.Spots)) :: SpotsT
	local Service = require(npcs:WaitForChild(FoodTray.NAME.Service)) :: ServiceT
	local tableside = ReplicatedStorage:WaitForChild(MODULE.Tableside)
	local Rules = require(tableside:WaitForChild(MODULE.TablesideRules)) :: TablesideRulesT
	local Names = require(tableside:WaitForChild(MODULE.TablesideNames)) :: TablesideNamesT
	local Config = require(tableside:WaitForChild(MODULE.TablesideConfig)) :: TablesideConfigT
	local grillFor = FoodGrillFor.new({
		rules = Rules,
		names = Names,
		cfg = Config.from(Kit),
		kind = Service.KIND.GrillFor,
		spotId = Spots.KIND.Grill,
		priority = Kit.Npc.Priority.Player,
		post = function(kind: string, key: string, spotId: string?, opts: { priority: number? }?): number?
			local post = FoodBus.postJob
			return if post ~= nil then post(kind, key, spotId, opts) else nil
		end,
		drop = function(kind: string, key: string, spotId: string?)
			local drop = FoodBus.dropJob
			if drop ~= nil then
				drop(kind, key, spotId)
			end
		end,
		load = grill.load,
		now = world.now,
		seated = world.seatedPlayers,
		send = m.MenuServer.showGrill,
		say = report,
	})
	local mayOpen = m.MenuServer.hooks.onOpen
	function m.MenuServer.hooks.onOpen(player: Player, key: string)
		mayOpen(player, key)
		grillFor.watch(player, key)
	end
	m.MenuServer.hooks.onGrill = grillFor.request
	FoodBus.visit = grill.visit
	FoodBus.JobDone.Event:Connect(grillFor.done)
	grillStep = grillFor.step
	-- a staff player's GRILL FOR GUESTS visit (DalbitTableside.Tableside): the grill's side on FoodBus.grillSeam, and the
	-- shift question the meals' CHEF note asks (DalbitWork's TablesideHooks)
	local rng = Random.new()
	local built = FoodTableside.new({
		grill = grill,
		takerSeat = FoodGrill.takerSeat,
		grillFor = grillFor,
		tables = Tables,
		setting = Setting,
		world = world,
		post = function(key: string): boolean
			local post = FoodBus.postJob
			if post == nil then
				return false
			end
			return post(Service.KIND.GrillFor, key, Spots.KIND.Grill, { priority = Kit.Npc.Priority.Player }) ~= nil
		end,
		pick = function(n: number): number
			return rng:NextInteger(1, n)
		end,
	})
	FoodBus.grillSeam = built.seam
	grill.onClear(function(key: string)
		grillFor.cleared(key)
		built.cleared(key)
	end)
	local work = ServerScriptService:FindFirstChild(Names.Module.Work)
	local shiftHooks = if work ~= nil then work:FindFirstChild(Names.Module.TablesideHooks) else nil
	if shiftHooks ~= nil then
		meals.setOnShift((require(shiftHooks) :: TablesideHooksT).onShift)
	else
		report(Names.Module.Work, "Food: DalbitWork.TablesideHooks is not there: a staff actor's CHEF note warns")
	end
end

local dalbit = workspace:WaitForChild(MODULE.Dalbit)
local building = nil
local function newBuilding(b: any)
	for _, key in Tables.all() do
		Setting.clear(key)
	end
	world.clearRoots()
	FoodState.reset(st)
	tablets.reset()
	grill.reset()
	Tables.start(b)
	sittings.matchSettings(b)
	building = b
end

Setting.start()
Setting.connect(world.remotes)
while true do
	local ok, err = pcall(function()
		local b = dalbit:FindFirstChild(MODULE.Building)
		if b and b ~= building then
			newBuilding(b)
		end
		if building then
			local t = world.now()
			sittings.sittings(t)
			grill.step(t)
			if grillStep ~= nil then
				grillStep(t)
			end
			tablets.syncPlaceTablets()
			local says = meals.step(t)
			sittings.assigned(t)
			tablets.notes(says)
			if eatConnected then
				stewBeat()
			end
		end
	end)
	if not ok then
		local why = "Food: " .. tostring(err)
		report(why, why)
	end
	task.wait(T.Tick)
end
