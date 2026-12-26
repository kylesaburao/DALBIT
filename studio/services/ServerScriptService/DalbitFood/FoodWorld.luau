--!strict
-- Food's world (part of the food loop, Food.server): the Instances the runtime makes at start and the lookups every
-- Food module shares. At FoodWorld.new: Workspace.<Eat.WorkspaceFolder> made fresh with Grills, Tables, Tablets and
-- Settings (the live setting's pieces, each table's under its key), the remote Remotes.<Eat.RemoteGrill> (made when
-- missing) and the events ServerStorage.<Eat.ServerFolder>.<Table.MealEvent> and <Table.GiftEvent> (made fresh),
-- and FoodNames.EVENT.Order (OrderPlaced) and FoodNames.EVENT.Perfect (PerfectPiece), made fresh.
--
--   FoodWorld.new(m) -> World   m: { Kit, Tables, TableItems, MenuServer, shared (ReplicatedStorage.DalbitFood) }
--   World.grillsRoot, tablesRoot, tabletsRoot, settingsRoot   the folders under Workspace.<Eat.WorkspaceFolder>
--   World.remotes, grillRemote, mealEvent, giftEvent, orderEvent (fires player, tableKey when an order is accepted),
--       perfectEvent (fires player for a perfectly grilled piece)
--   World.rng                    the runtime's Random
--   World.now()                  grill time, workspace:GetServerTimeNow() (the clients decode by it)
--   World.planOf(v)              plan (x, y, z) of a world point on the Building (TableItems.planPoint in Kit.Building)
--   World.bearing(v)             the plan bearing (degrees) of a world direction on the Building (TableItems.planBearing
--                                in Kit.Building)
--   World.tableFolder(key), grillFolder(key)   a table's folder under Tables, Grills: made with its Centre (the
--                                cooking plane's) and Floor (TableItems.table); a tablet place's (no plane) with neither,
--                                so each client judges its entries one by one (TableDetail)
--   World.hasFood(key)           whether anything lies under Tables/<key>
--   World.seatOf(player)         -> key?, Seat?: the table key (a grill's or a tablet place's) of the seat they sit on
--   World.destination(player, key)   the authorized local tablet destination, if any
--   World.occupiedSeats(key)     the key's seats with an occupant
--   World.seatedPlayers(key)     the Players on them
--   World.menuItems, menuItem(itemKey)   MenuServer.items, and the item of a key or nil
--   World.clearRoots()           empties Grills, Tables and Tablets (a new Building)
-- Values: Kit.Food.Eat (WorkspaceFolder, GrillsFolder, TablesFolder, RemoteGrill, ServerFolder), Kit.Food.Table
-- (TabletsFolder, SettingsFolder, MealEvent, GiftEvent), Kit.Food.Menu.RemotesName, Kit.Building.
local FoodNames = require("./FoodNames")
local TablesModule = require("./Tables")

local RIG = FoodNames.RIG

-- Instances (folders, seats, players, parts), typed as any so the offline luau-analyze, which has no Roblox type
-- definitions, reports only real problems
type Inst = any

export type World = {
	grillsRoot: Inst,
	tablesRoot: Inst,
	tabletsRoot: Inst,
	settingsRoot: Inst,
	remotes: Inst,
	grillRemote: Inst,
	mealEvent: Inst,
	giftEvent: Inst,
	orderEvent: Inst,
	perfectEvent: Inst,
	rng: any,
	now: () -> number,
	planOf: (v: any) -> (number, number, number),
	bearing: (v: any) -> number,
	tableFolder: (key: string) -> Inst,
	grillFolder: (key: string) -> Inst,
	hasFood: (key: string) -> boolean,
	destination: (player: Player, key: string) -> TablesModule.Destination?,
	seatOf: (player: Inst) -> (string?, Inst?),
	occupiedSeats: (key: string) -> { Inst },
	seatedPlayers: (key: string) -> { Inst },
	menuItems: { any },
	menuItem: (itemKey: string) -> any?,
	clearRoots: () -> (),
}

local FoodWorld = {}

local function folder(parent: Inst, name: string): Inst
	local f = parent:FindFirstChild(name)
	if f == nil then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

local function fresh(parent: Inst, name: string): Inst
	local old = parent:FindFirstChild(name)
	if old ~= nil then
		old:Destroy()
	end
	return folder(parent, name)
end

local function event(parent: Inst, name: string): Inst
	local old = parent:FindFirstChild(name)
	if old ~= nil then
		old:Destroy()
	end
	local e = Instance.new("BindableEvent")
	e.Name = name
	e.Parent = parent
	return e
end

function FoodWorld.new(m: any): World
	local Kit, Tables, TableItems, MenuServer = m.Kit, m.Tables, m.TableItems, m.MenuServer
	local T, E = Kit.Food.Table, Kit.Food.Eat
	local Players = game:GetService("Players")
	local ServerStorage = game:GetService("ServerStorage")

	local root = fresh(workspace, E.WorkspaceFolder)
	local grillsRoot, tablesRoot, tabletsRoot =
		folder(root, E.GrillsFolder), folder(root, E.TablesFolder), folder(root, T.TabletsFolder)
	local settingsRoot = folder(root, T.SettingsFolder)

	local remotes = m.shared:WaitForChild(Kit.Food.Menu.RemotesName)
	local grillRemote = remotes:FindFirstChild(E.RemoteGrill)
	if grillRemote == nil then
		grillRemote = Instance.new("RemoteEvent")
		grillRemote.Name = E.RemoteGrill
		grillRemote.Parent = remotes
	end

	local serverFolder = folder(ServerStorage, E.ServerFolder)
	local mealEvent, giftEvent = event(serverFolder, T.MealEvent), event(serverFolder, T.GiftEvent)
	local orderEvent = event(serverFolder, FoodNames.EVENT.Order)
	local perfectEvent = event(serverFolder, FoodNames.EVENT.Perfect)

	local function keyFolder(parent: Inst, key: string): Inst
		local plane = Tables.plane(key)
		return parent:FindFirstChild(key) or TableItems.table(parent, key, if plane then plane.Position else nil)
	end

	local function occupiedSeats(key: string): { Inst }
		local out = {}
		for _, seat in Tables.seatsOf(key) do
			if seat.Occupant then
				table.insert(out, seat)
			end
		end
		return out
	end

	local menuItems = MenuServer.items

	local world: World = {
		grillsRoot = grillsRoot,
		tablesRoot = tablesRoot,
		tabletsRoot = tabletsRoot,
		settingsRoot = settingsRoot,
		remotes = remotes,
		grillRemote = grillRemote,
		mealEvent = mealEvent,
		giftEvent = giftEvent,
		orderEvent = orderEvent,
		perfectEvent = perfectEvent,
		rng = Random.new(),
		now = function(): number
			return workspace:GetServerTimeNow()
		end,
		planOf = function(v: any): (number, number, number)
			return TableItems.planPoint(v, Kit.Building)
		end,
		bearing = function(v: any): number
			return TableItems.planBearing(v, Kit.Building)
		end,
		tableFolder = function(key: string): Inst
			return keyFolder(tablesRoot, key)
		end,
		grillFolder = function(key: string): Inst
			return keyFolder(grillsRoot, key)
		end,
		hasFood = function(key: string): boolean
			return #TableItems.entries(tablesRoot:FindFirstChild(key)) > 0
		end,
		destination = Tables.destination,
		seatOf = function(player: Inst): (string?, Inst?)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass(RIG.Humanoid)
			local seat = humanoid and humanoid.SeatPart
			return Tables.ofSeat(seat), seat
		end,
		occupiedSeats = occupiedSeats,
		seatedPlayers = function(key: string): { Inst }
			local out = {}
			for _, seat in occupiedSeats(key) do
				local player = Players:GetPlayerFromCharacter(seat.Occupant.Parent)
				if player then
					table.insert(out, player)
				end
			end
			return out
		end,
		menuItems = menuItems,
		menuItem = function(itemKey: string): any?
			for _, item in menuItems do
				if item.key == itemKey then
					return item
				end
			end
			return nil
		end,
		clearRoots = function()
			for _, f in { grillsRoot, tablesRoot, tabletsRoot } do
				f:ClearAllChildren()
			end
		end,
	}
	return world
end

return table.freeze(FoodWorld)
