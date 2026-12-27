--!strict
-- Tablet tickets reserve a complete lay against a live physical surface. FoodBus commits
-- once before publishing delivery. Seated diners prefer BarRules spots, and seats
-- without a registered top retain SeatServe's nearest-top and hand-off rules.
-- The CHAMPAGNE TOWER (Kit.Bars.Tower.Item) is laid apart: Tower's runner stands it at the seat's VIP booth (the
-- Model above the seat holding a Tower.PlaceName Attachment), or at the seat's place on its top elsewhere, with the POUR
-- prompt for the Player who ordered it (tagged, its owner's UserId on it; TowerClient shows it to that player alone).
-- While a VIP host is on shift (Tower.host, set by DalbitWork through Tower.attached), a VIP booth's tower waits unstacked
-- for the host to stack and pour it, at most the wait the host's side gives; with no host it is stacked on delivery.
-- The pour hands everyone seated there (the booth's Seats; elsewhere the place's Seats within Kit.Food.Eat.Reach) and the
-- orderer a coupe, takes that many coupes off the tower, and starts builder2's toast with them (Toast.start, kind
-- Tower.Kind, key the seat's table key). A player's coupe is a full glass tool (brief 37 answer 65: Eat.give, recipe
-- and FoodItem Tower.Item, FoodKind Kit.Bars.HeldKind, its look BarModels.coupe), sipped, toasted and carried as any
-- glass tool, and not laid on a table (no table model draws it). An NPC's is BarModels.coupe welded in the right hand as
-- Kit.Food.Eat's Held model (HeldItem Tower.Item, HeldKind Kit.Bars.HeldKind) through a CelebHeld of its own; it goes when
-- something else takes the hand or with the character. Every builder2 module is found when it is there; without the
-- food runtime nothing here runs.
-- The jeongja's way (brief 67): FoodBus.setRoute(Kit.Npc.ParkSite, fn) gives the tea attendant's walks on SKY GATE's
-- park (LifeGeo.floorAt reads the park's box as that staff site) between the kiosk and the jeongja as JeongjaRoute.path's
-- points (from the park's page, ServerStorage.DalbitContext's PlaceNames.SkyGateParkPlan: the navmesh points to the
-- pool landing, the stepping stones, the plinth, the railing's entry and the stand, then the walk's goal), taken into
-- and out of the park's frame (its page's FRAME, BuildingFrame), as bare feet-height Vector3s (Life's go puts the
-- walker's feet first), and its hops, the points whose leg is scripted (the stones onward, stepped onto by Life's
-- followRoute); nil, so pathfinding, where the walk does not cross the water. With no park page no route is set
-- (warned).
-- Script at ServerScriptService.DalbitBars.Bars.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local BuildingFrame = require(ReplicatedStorage.DalbitShared.BuildingFrame)
local PlaceNames = require(ReplicatedStorage.DalbitShared.PlaceNames)
local BarRules = require("./BarRules")
local BarModels = require("./BarModels")
local Tower = require("./Tower")
local CelebHeld = require(ServerScriptService:WaitForChild("DalbitCeleb"):WaitForChild("CelebHeld"))

local B, E = Kit.Bars, Kit.Food.Eat
local L, TW = B.Lay, B.Tower
local A = Kit.Food.Detail.Attr

local foodFolder = ServerScriptService:WaitForChild(E.ServerFolder)
-- the food system's names table and the hand's grip (ToolGrip), typed from their fixed places (types only, never run)
type EatNamesT = typeof(require(ServerScriptService.DalbitFood.EatNames))
type ToolGripT = typeof(require(ServerScriptService.DalbitFood.ToolGrip))
local EAT_NAMES = "EatNames" -- the food system's names table, the one of its names that table can't give
local EatNames = require(foodFolder:WaitForChild(EAT_NAMES)) :: EatNamesT
local ToolGrip = require(foodFolder:WaitForChild(EatNames.MODULE.ToolGrip)) :: ToolGripT
type TablesT = typeof(require(ServerScriptService.DalbitFood.Tables))
local Tables = require(foodFolder:WaitForChild("Tables")) :: TablesT
type FoodRulesT = typeof(require(ServerScriptService.DalbitFood.FoodRules))
local FoodRules = require(foodFolder:WaitForChild("FoodRules")) :: FoodRulesT
type MenuServerT = typeof(require(ServerScriptService.DalbitFood.MenuServer))
local MenuServer = require(foodFolder:WaitForChild("MenuServer")) :: MenuServerT
local FoodBus = require(ServerScriptService:WaitForChild("DalbitNpcs"):WaitForChild("FoodBus"))
local shared = ReplicatedStorage:WaitForChild(E.WorkspaceFolder)
type TableItemsT = typeof(require(ReplicatedStorage.DalbitFood.TableItems))
local TableItems = require(shared:WaitForChild("TableItems")) :: TableItemsT
type FoodModelsT = typeof(require(ReplicatedStorage.DalbitFood.FoodModels))
local FoodModels = require(shared:WaitForChild("FoodModels")) :: FoodModelsT
local tablesRoot = workspace:WaitForChild(E.WorkspaceFolder):WaitForChild(E.TablesFolder)

local towersRoot = workspace:FindFirstChild(B.Folder) or Instance.new("Folder")
towersRoot.Name = B.Folder
towersRoot.Parent = workspace

type EatT = typeof(require(ServerScriptService.DalbitFood.Eat))
type ToastT = typeof(require(ServerScriptService.DalbitFood.Toast))
local eat = require(foodFolder:WaitForChild("Eat")) :: EatT
local toast = require(foodFolder:WaitForChild("Toast")) :: ToastT

-- ---------------------------------------------------------------- the coupe in the hand
-- Roblox's class names the coupe's grip checks
local CLASS = table.freeze({ Part = "BasePart", Attachment = "Attachment", Module = "ModuleScript" })

-- the NPC's coupe welded in its right hand, at the hanging-arm offset (Kit.Food.Eat GripDown, GripOut) from the hand's
-- fist: its grip attachment (Kit.Food.Eat.GripAttachment), else its centre (ToolGrip.offset); false, warned, with no hand
local function attach(character: Model, coupe: Model): boolean
	local hand = character:FindFirstChild(E.GripPart) or character:FindFirstChild(E.GripPartR6)
	if hand == nil or not hand:IsA(CLASS.Part) then
		warn("Bars: " .. character.Name .. " has no right hand to hold a coupe")
		return false
	end
	local at = hand:FindFirstChild(E.GripAttachment)
	local fist = if at ~= nil and at:IsA("Attachment") then { at.Position.X, at.Position.Y, at.Position.Z } else nil
	local by = ToolGrip.offset(fist, { 0, -E.GripDown * BarModels.height(), -E.GripOut })
	coupe:PivotTo((hand :: BasePart).CFrame * CFrame.new(by[1], by[2], by[3]))
	for _, p in coupe:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.Massless, p.CanCollide, p.CanQuery = false, true, false, false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = hand :: BasePart, p
			weld.Parent = p
		end
	end
	coupe.Name = E.HeldName
	coupe.Parent = character
	return true
end

-- a coupe's model, loose: the NPC's in the hand, the player's tool's look
local function coupeModel(): Model
	return BarModels.coupe(nil :: any, E.HeldName, 0, 0, 0)
end

local coupes = CelebHeld.new(Kit.Celeb, {
	card = coupeModel,
	attach = attach,
	drop = function(character)
		pcall(eat.drop, character)
	end,
})

-- a player's coupe: a full glass tool (Eat.give), refused at the carry limit (the hotbar shows HANDS FULL)
local function giveTool(character: Model): boolean
	local ok, given, why = pcall(eat.give, character, TW.Item, {
		[A.FoodKind] = B.HeldKind,
		[A.FoodItem] = TW.Item,
	}, coupeModel)
	if not ok then
		warn("Bars: the tower's coupe for " .. character.Name .. ": " .. tostring(given))
	end
	if ok and given ~= true and why ~= nil then
		warn("Bars: no coupe for " .. character.Name .. " (" .. tostring(why) .. ")")
	end
	return ok and given == true
end

-- ---------------------------------------------------------------- where at a seat
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
castParams.RespectCanCollide = true

-- every character and what the food runtime and this script stand on tables: no top
local function refreshCast(seat: Seat)
	local skip: { Instance } = { seat, tablesRoot.Parent :: Instance, towersRoot }
	for _, p in Players:GetPlayers() do
		if p.Character ~= nil then
			table.insert(skip, p.Character)
		end
	end
	for _, npc in CollectionService:GetTagged(Kit.Npc.Tag) do
		table.insert(skip, npc)
	end
	castParams.FilterDescendantsInstances = skip
end

-- a seat's furniture: its outermost Model below the zone's Folder (the Building's holder, as Build.placeSeats names it: a booth, a banquette
-- run with its tables, a cluster, a lounge group), or nil
local function holderOf(seat: Seat): Model?
	local chain, models = {}, {}
	local node = seat.Parent
	while node and node ~= workspace do
		table.insert(chain, node)
		table.insert(models, node:IsA("Model"))
		node = node.Parent
	end
	local at = BarRules.chunkIndex(models)
	return if at then chain[at] :: Model else nil
end

-- a seat as BarRules takes it: its plate point, its top and the way its sitter faces (in the building frame's plate
-- terms, there and back the same way, so the jeongja's seat off the Building lands where it was); and its cast, which
-- says whether the surface it meets is the seat's own furniture's
local function seatOf(seat: Seat)
	local cf = seat.CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
	local sx, sy, top = TableItems.planPoint(
		{ X = cf.Position.X, Y = cf.Position.Y + seat.Size.Y / 2, Z = cf.Position.Z },
		Kit.Building
	)
	local lx, ly = TableItems.planDirection(look, Kit.Building)
	local s = { x = sx, y = sy, z = top, lx = lx, ly = ly }
	refreshCast(seat)
	local holder = holderOf(seat)
	local function cast(x: number, y: number): (number?, boolean?)
		local from = BuildingFrame.toWorld(Kit.Building, x, y, top + L.Over)
		local hit = workspace:Raycast(from, Vector3.new(0, -(top + L.Over), 0), castParams)
		if not hit then
			return nil, nil
		end
		return hit.Position.Y - Kit.Building.y0, holder ~= nil and hit.Instance:IsDescendantOf(holder)
	end
	return s, cast
end

-- ---------------------------------------------------------------- the tower
local function vipMarker(node: Model?): Attachment?
	local mark = node and node:FindFirstChild(TW.PlaceName, true)
	return if mark and mark:IsA("Attachment") then mark else nil
end

local function boothOf(seat: Seat): { id: string, at: Vector3, seats: { Seat }, vip: boolean? }?
	-- only the chunk Model the seat was built in can be its booth (holderOf's), never a model above the zone's Folder
	local node = holderOf(seat)
	local mark = vipMarker(node)
	if node and mark then
		local seats = {}
		for _, d in node:GetDescendants() do
			if d:IsA("Seat") then
				table.insert(seats, d)
			end
		end
		return { id = node:GetFullName(), at = mark.WorldPosition, seats = seats, vip = true }
	end
	-- elsewhere: at the seat's place on its top, for the place's seats within reach of it
	local key = Tables.ofSeat(seat)
	local s, cast = seatOf(seat)
	local spot = BarRules.spots(s, { BarRules.tower(Kit.Bars.Coupe, TW.Tiers, TW.Gap).trayR }, cast, {}, L)[1]
	if not (key and spot) then
		return nil
	end
	local at = BuildingFrame.toWorld(Kit.Building, spot.x, spot.y, spot.z)
	local seats = {}
	local seatsAt: { Seat } = Tables.seatsOf(key) or {}
	for _, other in seatsAt do
		if (other.Position - at).Magnitude <= E.Reach then
			table.insert(seats, other)
		end
	end
	return { id = seat:GetFullName(), at = at, seats = seats }
end

local towers = Tower.new(TW, {
	now = os.clock,
	boothOf = boothOf,
	keyOf = function(seat)
		return Tables.ofSeat(seat)
	end,
	build = function(at: Vector3)
		local x, y, z = TableItems.planPoint(at, Kit.Building)
		return BarModels.tower(towersRoot, x, y, z)
	end,
	prompt = function(tower: Model, owner: Player, onPress)
		local P = TW.Prompt
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = P.Name
		prompt.ActionText = P.ActionText
		prompt.ObjectText = P.ObjectText
		prompt.HoldDuration = P.HoldDuration
		prompt.MaxActivationDistance = P.Distance
		prompt.KeyboardKeyCode = assert(Enum.KeyCode:FromName(P.key), "unknown tower key")
		prompt.GamepadKeyCode = assert(Enum.KeyCode:FromName(P.pad), "unknown tower pad")
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute(P.OwnerAttribute, owner.UserId)
		prompt:AddTag(P.Tag)
		prompt.Triggered:Connect(onPress)
		prompt.Parent = assert(tower.PrimaryPart, "missing tower base"):FindFirstChild(P.PointName) -- over the tower (BarModels.tower)
	end,
	remove = function(tower: Model)
		tower:Destroy()
	end,
	occupant = function(seat: Seat)
		local h = seat.Occupant
		return h and h.Parent
	end,
	characterOf = function(player: Player)
		return player.Character
	end,
	give = function(character: Model): boolean
		if Players:GetPlayerFromCharacter(character) ~= nil then
			return giveTool(character)
		end
		coupes.put(character, TW.Item, B.HeldKind)
		return coupes.card(character) ~= nil
	end,
	poured = function(tower: Model, n: number)
		for i = 1, n do
			local c = tower:FindFirstChild("Coupe_" .. i)
			if c then
				c:Destroy()
			end
		end
		local prompt = tower:FindFirstChild(TW.Prompt.Name, true)
		if prompt then
			prompt:Destroy()
		end
	end,
	toast = function(origin, members, opts)
		local ok, res = pcall(toast.start, origin, members, opts)
		if not ok then
			warn("Bars: the tower's toast: " .. tostring(res))
		end
		return if ok then res else nil
	end,
})

Tower.attach(towers) -- the VIP host's jobs (DalbitWork) find the runner through the module

-- ---------------------------------------------------------------- delivery
local Reservations = require("./BarReservations")
local Space = require("./BarSpace")
type Order = Reservations.Order
type Piece = Reservations.Piece
type Spot = Reservations.Spot
type SeatServeT = typeof(require(ServerScriptService.DalbitFood.SeatServe))
type SpotsT = typeof(require(ReplicatedStorage.DalbitFood.Spots))
type MachineT = typeof(require(ServerScriptService.DalbitNpcs.Machine))
local SeatServe = require(foodFolder:WaitForChild("SeatServe")) :: SeatServeT
local Spots = require(shared:WaitForChild(EatNames.MODULE.Spots)) :: SpotsT
local Machine = require(ServerScriptService.DalbitNpcs:WaitForChild("Machine")) :: MachineT
local T = Kit.Food.Table
local rng = Random.new()

local function pick(weights: { [string]: number }): string
	return Machine.pick(weights, {
		NextNumber = function(_, a, b)
			assert(a ~= nil and b ~= nil, "Machine.pick requires bounds")
			return rng:NextNumber(a, b)
		end,
		NextInteger = function(_, a, b)
			return rng:NextInteger(a, b)
		end,
	})
end

local function piecesOf(ticket: Reservations.Ticket): { Piece }?
	local buyer = if typeof(ticket.owner) == "Instance" and ticket.owner:IsA("Player") then ticket.owner else nil
	local out: { Piece } = {}
	-- A split takes complete kitchen classes. Resolve the shared basket once per
	-- class so that even generic bottles and randomly chosen cuts stay attached.
	for class, count in ticket.items do
		local rest, towersCount = BarRules.trayOf({ items = { [class] = count }, payload = ticket.payload }, TW.Item)
		if towersCount > 0 then
			if buyer == nil or ticket.destination.seat == nil or towersCount ~= 1 then
				return nil
			end
			table.insert(out, { class = class, recipe = TW.Item, attrs = {}, tower = true, r = TW.Footprint })
		end
		local pieces, _, unknown = FoodRules.layPieces(rest, MenuServer.items, Kit, false, pick)
		if #unknown > 0 or (#pieces == 0 and towersCount == 0) then
			return nil
		end
		if buyer ~= nil then
			BarRules.markOwner(pieces, A.Owner, buyer.UserId)
		end
		for _, piece in pieces do
			piece.attrs[T.SurfaceAttribute] = ticket.destination.surface
			piece.r = FoodModels.footprint(piece.kind, piece.cutKind, piece.count)
			piece.class = class
			table.insert(out, piece)
		end
	end
	table.sort(out, function(a, b)
		if a.tower ~= b.tower then
			return a.tower == true
		end
		return a.r > b.r
	end)
	return out
end

local function obstacle(at: CFrame, r: number): Spot
	local x, y, z, yaw = TableItems.planOf(at)
	return { x = x, y = y, z = z, yaw = yaw, r = r }
end

local function addObstacles(order: Order, taken: { Spot })
	local d = order.destination
	if d.tablet then
		table.insert(taken, obstacle(d.anchor.WorldCFrame, Kit.Food.Models.Tablet.W / 2 + Kit.Food.Setting.Gap))
	end
	local dish = TableItems.spotsOf(d.surface)[Spots.KIND.Scrap]
	if dish ~= nil then
		table.insert(taken, obstacle(dish.pivot, dish.size.x / 2))
	end
	for _, entry in TableItems.entries(tablesRoot:FindFirstChild(d.key)) do
		local attrs = TableItems.read(entry)
		local surface = attrs[T.SurfaceAttribute]
		if surface == nil or surface == d.surface then
			local r = FoodModels.footprint(FoodRules.footprintOf(attrs, T, A))
			table.insert(taken, obstacle(attrs[A.Pivot], r))
		end
	end
	-- The VIP table has a fixed tower pad and a presenter tray opposite it.
	-- Both remain clear even when no bottle-service order is pending.
	local node = if d.seat ~= nil then holderOf(d.seat) else d.anchor:FindFirstAncestorOfClass("Model")
	local marker = vipMarker(node)
	if marker ~= nil then
		local pad = obstacle(marker.WorldCFrame, TW.Footprint)
		if order.pieces[1].tower ~= true then
			table.insert(taken, pad)
		end
		local _, offset = Kit.vipTableOffsets()
		local tray = obstacle(d.pivot, 0)
		tray.y -= offset
		tray.hx = Kit.Detail.TRAY_L / 2 + Kit.Detail.TRAY_RIM
		tray.hy = Kit.Detail.TRAY_W / 2 + Kit.Detail.TRAY_RIM
		table.insert(taken, tray)
	end
	for _, record in towers.towers do
		if not record.vip and math.abs(record.at.Y - d.pivot.Position.Y) <= T.SeatTop.Tol then
			table.insert(taken, obstacle(CFrame.new(record.at), TW.Footprint))
		end
	end
end

local function planSeat(order: Order, taken: { Spot }): boolean
	local d = order.destination
	if d.seat == nil then
		return false
	end
	local placements, left = SeatServe.plan(d.key, d.seat, order.pieces, taken)
	if #left > 0 then
		return false
	end
	for _, placement in placements do
		local piece = placement.piece
		placement.spot.r = piece.r
		piece.spot = placement.spot
		piece.hand = placement.hand
	end
	return #placements == #order.pieces
end

local function plan(order: Order, taken: { Spot }): boolean
	local d = order.destination
	if d.size == Vector3.zero then
		return order.pieces[1].tower ~= true and planSeat(order, taken)
	end
	addObstacles(order, taken)
	local x, y, z = TableItems.planOf(d.pivot)
	local ax, ay = TableItems.planDirection(d.pivot.XVector, Kit.Building)
	local top = { x = x, y = y, z = z, ax = ax, ay = ay, hx = d.size.X / 2, hy = d.size.Z / 2 }
	local origin = obstacle(if d.seat ~= nil then d.seat.CFrame else d.anchor.WorldCFrame, 0)
	local seat, cast
	if d.seat ~= nil then
		seat, cast = seatOf(d.seat)
	end
	for _, piece in order.pieces do
		local spot: Spot? = nil
		if piece.tower then
			local booth = boothOf(d.seat)
			if booth == nil then
				return false
			end
			local towerSpot = obstacle(CFrame.new(booth.at), piece.r)
			spot = towerSpot
			if not Space.inside(top, towerSpot) or not Space.clear(towerSpot, taken) then
				return false
			end
		else
			if seat ~= nil then
				local front = BarRules.spots(seat, { piece.r }, cast, table.clone(taken), L)[1]
				if front then
					front.r = piece.r
					if
						math.abs(front.z - z) <= T.SeatTop.Tol
						and Space.inside(top, front)
						and Space.clear(front, taken)
					then
						spot = front
					end
				end
			end
			if spot == nil then
				spot = Space.find(top, origin, piece.r, origin.yaw, L.Step, taken)
			end
		end
		if spot == nil then
			return false
		end
		piece.spot = spot
		table.insert(taken, spot)
	end
	return true
end

local function lay(order: Order, added: { Instance }): boolean
	local d = order.destination
	local taken = {}
	addObstacles(order, taken)
	local folder = TableItems.table(tablesRoot, d.key, nil)
	local hand: Instance? = nil
	local tower = false
	for _, piece in order.pieces do
		local spot = assert(piece.spot, "unreserved piece")
		if not Space.clear(spot, taken) then
			return false
		end
		if piece.tower then
			tower = true
			continue
		end
		local pivot = TableItems.pivot(spot.x, spot.y, spot.z, spot.yaw)
		local entry = TableItems.add(folder, piece.recipe, pivot, piece.attrs)
		table.insert(added, entry)
		if d.seat ~= nil then
			TableItems.seat(entry, d.seat)
		end
		if piece.hand then
			hand = entry
		end
	end
	if tower and towers.deliver(d.seat, order.owner) == nil then
		return false
	end
	if hand ~= nil and d.seat.Occupant ~= nil then
		SeatServe.handOver(d.seat.Occupant.Parent, d.key, hand)
	end
	return true
end

FoodBus.setBars(Reservations.new({
	current = Tables.current,
	pieces = piecesOf,
	plan = plan,
	lay = lay,
	remove = TableItems.remove,
	warn = warn,
}))

-- ---------------------------------------------------------------- the jeongja's way
-- the context's route module, by name (its one use here)
type JeongjaRouteT = typeof(require(ServerStorage.DalbitContext.JeongjaRoute))
local JEONGJA_ROUTE = "JeongjaRoute"
task.spawn(function()
	local context = ServerStorage:WaitForChild(PlaceNames.Context)
	local module = context:FindFirstChild(PlaceNames.SkyGateParkPlan)
	if module == nil or not module:IsA(CLASS.Module) then
		warn(
			"Bars: no " .. PlaceNames.SkyGateParkPlan .. " in " .. context:GetFullName() .. ": the jeongja has no route"
		)
		return
	end
	local JeongjaRoute = require(context:WaitForChild(JEONGJA_ROUTE)) :: JeongjaRouteT
	type ParkT = typeof(require(ServerStorage.DalbitContext.SkyGateParkPlan))
	local park = require(module) :: ParkT
	local route = JeongjaRoute.route(park)
	local frame = park.FRAME
	-- a world point in the park's plan terms
	local function planOf(p: Vector3)
		local x, y, z = BuildingFrame.toPlate(frame, p)
		return { x = x, y = y, z = z }
	end
	FoodBus.setRoute(Kit.Npc.ParkSite, function(_npc, from: Vector3, to: Vector3)
		local points, hops = JeongjaRoute.path(route, park, planOf(from), planOf(to))
		if not points then
			return nil
		end
		local out = {}
		for i, p in points do
			out[i] = BuildingFrame.toWorld(frame, p.x, p.y, p.z)
		end
		out[#out] = to -- the walk's own goal, exactly (not through plan and back)
		return out, hops
	end)
end)

while true do
	task.wait(TW.Tick)
	towers.sweep()
end
