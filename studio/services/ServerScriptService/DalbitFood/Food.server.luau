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
--   FoodTray      the visible tray: FoodBus.trayFor (a ticket's pieces on one or two trays) and FoodBus.setDown
--   FoodMoves     a place moved to another table (Setting.onMoved) or ended (Setting.onEnded)
--
-- At start: the meat's tones published as a Configuration under ReplicatedStorage.DalbitFood (FoodModels.publishTones;
-- Eat publishes Kit.Food.Grill as its GrillJson), FoodWorld's folders, remote and events, Eat connected (Eat.connect),
-- Setting started and connected; at each new Workspace.Dalbit.Building the settings are cleared, the folders emptied,
-- the state reset, the registry started (Tables.start) and the empty settings matched.
-- Every Table.Tick: FoodSittings.sittings, FoodTablets.syncPlaceTablets, then FoodMeals.step, whose seated meals set the
-- tablets' notes (FoodTablets.notes).
-- FoodBus gets keyOf (Tables.grillKeyOf: a seat's grill key only; a party with none orders no raw meat), placeOf (a
-- Seat's table key and menu place, a grill's or a tablet place's), trayFor and setDown (FoodTray's), hasFood, npcGrill,
-- help and sendGift. The kitchen's time is Life's os.clock(); grill time is FoodWorld.now.
-- Connections: the Grill remote, FoodBus.Delivered and the Players events last as long as this script; each player's
-- and character's last as long as that Instance; each prompt's as long as the prompt.
-- Script at ServerScriptService.DalbitFood.Food. Mirror of studio/services/ServerScriptService/DalbitFood/Food.server.luau
-- in the project folder.
local FoodNames = (require(script.Parent.FoodNames) :: any) :: typeof(require("./FoodNames"))

local MODULE = FoodNames.MODULE

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local here = script.Parent
local function sibling(name: string): any
	return require(here:WaitForChild(name))
end

local Kit = require(ServerStorage:WaitForChild(MODULE.Build):WaitForChild(MODULE.Kit)) :: any
local T = Kit.Food.Table
local shared = ReplicatedStorage:WaitForChild(MODULE.Shared)
local npcs = ServerScriptService:WaitForChild(MODULE.Npcs)
local m = {
	Kit = Kit,
	Tables = sibling(MODULE.Tables),
	Setting = sibling(MODULE.Setting),
	FoodRules = sibling(MODULE.FoodRules),
	MenuServer = sibling(MODULE.MenuServer),
	Grill = require(shared:WaitForChild(MODULE.Grill)) :: any,
	FoodModels = require(shared:WaitForChild(MODULE.FoodModels)) :: any,
	TableItems = require(shared:WaitForChild(MODULE.TableItems)) :: any,
	FoodBus = require(npcs:WaitForChild(MODULE.FoodBus)) :: any,
	Kitchen = require(npcs:WaitForChild(MODULE.Kitchen)) :: any,
	shared = shared,
}
local Tables, Setting, FoodBus = m.Tables, m.Setting, m.FoodBus

local FoodState = sibling(MODULE.FoodState) :: typeof(require("./FoodState"))
local FoodWorld = sibling(MODULE.FoodWorld) :: typeof(require("./FoodWorld"))
local FoodLay = sibling(MODULE.FoodLay) :: typeof(require("./FoodLay"))
local FoodGrill = sibling(MODULE.FoodGrill) :: typeof(require("./FoodGrill"))
local FoodTablets = sibling(MODULE.FoodTablets) :: typeof(require("./FoodTablets"))
local FoodSittings = sibling(MODULE.FoodSittings) :: typeof(require("./FoodSittings"))
local FoodMeals = sibling(MODULE.FoodMeals) :: typeof(require("./FoodMeals"))
local FoodHooks = sibling(MODULE.FoodHooks) :: typeof(require("./FoodHooks"))
local FoodMoves = sibling(MODULE.FoodMoves) :: typeof(require("./FoodMoves"))

-- ---------------------------------------------------------------- published values
-- the meat's tones (FoodModels.publishTones: FoodTone.publish over its ramp, the Configuration the clients read)
do
	local publishTones = m.FoodModels.publishTones
	local ok, err = pcall(function()
		local publish = assert(publishTones, "FoodModels has no publishTones") :: any
		publish(shared)
	end)
	if not ok then
		warn("Food: the meat's tones were not published: " .. tostring(err))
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

world.grillRemote.OnServerEvent:Connect(grill.onRemote)

for _, p in Players:GetPlayers() do
	meals.joined(p)
end
Players.PlayerAdded:Connect(meals.joined)
Players.PlayerRemoving:Connect(function(player: any)
	local ok, err = pcall(meals.endMeal, player)
	if not ok then
		warn("Food: " .. player.Name .. "'s meal: " .. tostring(err))
	end
	grill.forgetPlayer(player)
	Setting.equip(player, nil)
	Setting.leave(player)
end)

hooks.install()
FoodBus.sendGift = hooks.sendGift
FoodBus.Delivered.Event:Connect(hooks.onDelivered)
moves.connect()

-- ---------------------------------------------------------------- start and the loop
-- eating, pouring and the toast (the client slice's Eat): its Configuration, the Act and ToastCue remotes, its bridge
do
	local ok, err = pcall(function()
		sibling(MODULE.Eat).connect(world.remotes, Tables, Setting)
	end)
	if not ok then
		warn("Food: Eat did not connect: " .. tostring(err))
	end
end
FoodBus.keyOf = Tables.grillKeyOf
-- the key and menu place of a Seat's table (a grill's or a tablet place's), or nil
FoodBus.placeOf = function(seat: any): (string?, string?)
	local key = Tables.ofSeat(seat)
	if not key then
		return nil, nil
	end
	return key, tablets.placeOf(key)
end
-- the visible tray (interfaces.md C6): a ticket's pieces on one or two trays, laid at the set-down
local FoodTray = (require(here.FoodTray) :: any) :: typeof(require("./FoodTray"))
local foodTray = FoodTray.new(m, lay)
FoodBus.trayFor = foodTray.trayFor
FoodBus.setDown = foodTray.setDown
FoodBus.hasFood = world.hasFood
FoodBus.npcGrill = grill.npcGrill
FoodBus.help = grill.help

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
			tablets.syncPlaceTablets()
			tablets.notes(meals.step(t))
		end
	end)
	if not ok then
		warn("Food: " .. tostring(err))
	end
	task.wait(T.Tick)
end
