-- Delivery at a tablet place's seat and the champagne tower (phase 6b2, decisions 19, 24, 34, 73; brief 23 items 3 and
-- 5; Kit.Bars). builder2's food runtime lays a delivered tray only at a grill; a tray for a tablet place's key (the
-- three lower bars, the cart, the jeongja: Tables.placeOf) is laid here, at its seat (FoodBus.Delivered's seat, else
-- the owner's SeatPart when it is one of the place's): each piece of builder2's FoodRules.layPieces (the house's one
-- rule of what a tray lays; its attrs and a Seed) a TableItems entry under Workspace.DalbitFood/Tables/<key> (a folder
-- with no Centre and no Floor, TableItems.table's, so each client judges every entry by its own Pivot) at a place
-- BarRules.spots finds on the top in front of the seat (a ray cast straight down, past everything that does not collide
-- and every character; turned to the seat's own furniture's table where none is squarely ahead), spaced by
-- FoodModels.footprint, each entry naming its seat. The pieces with no place there (a
-- lounger, a sofa: no top in front) go to builder2's ServerScriptService.DalbitFood.SeatServe.lay, the one owner of
-- laying away from the top in front: the nearest top within reach, the first glass handed to the diner, the rest at
-- its place's tablet; what it leaves is warned about. So Eat's pick, sip, pour and toast reach them as they do a grill
-- table's. An item with no laying rule is warned about, as Food does. An NPC party's tray (no seat, no owner) is not
-- laid.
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
local here = script.Parent
local BarRules = require(here:WaitForChild("BarRules"))
local BarModels = require(here:WaitForChild("BarModels"))
local Tower = require(here:WaitForChild("Tower"))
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
local Tables = require(foodFolder:WaitForChild("Tables"))
local FoodRules = require(foodFolder:WaitForChild("FoodRules"))
local MenuServer = require(foodFolder:WaitForChild("MenuServer"))
local FoodBus = require(ServerScriptService:WaitForChild("DalbitNpcs"):WaitForChild("FoodBus"))
local shared = ReplicatedStorage:WaitForChild(E.WorkspaceFolder)
local TableItems = require(shared:WaitForChild("TableItems"))
local FoodModels = require(shared:WaitForChild("FoodModels"))
local tablesRoot = workspace:WaitForChild(E.WorkspaceFolder):WaitForChild(E.TablesFolder)

local towersRoot = workspace:FindFirstChild(B.Folder) or Instance.new("Folder")
towersRoot.Name = B.Folder
towersRoot.Parent = workspace

-- one of builder2's modules in ServerScriptService.DalbitFood, found on each call; nil where it is absent
local function food(name: string)
	local m = foodFolder:FindFirstChild(name)
	return if m and m:IsA("ModuleScript") then require(m) else nil
end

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
	local fist = if at ~= nil and at:IsA(CLASS.Attachment) then { at.Position.X, at.Position.Y, at.Position.Z } else nil
	local by = ToolGrip.offset(fist, { 0, -E.GripDown * BarModels.height(), -E.GripOut })
	coupe:PivotTo((hand :: BasePart).CFrame * CFrame.new(by[1], by[2], by[3]))
	for _, p in coupe:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.Massless, p.CanCollide, p.CanQuery = false, true, false, false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = hand, p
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
		local eat = food("Eat")
		if eat then
			pcall(eat.drop, character)
		end
	end,
})

-- a player's coupe: a full glass tool (Eat.give), refused at the carry limit (the hotbar shows HANDS FULL)
local function giveTool(character: Model): boolean
	local eat = food("Eat")
	if not eat then
		return false
	end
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
	local skip = { seat, workspace:FindFirstChild(E.WorkspaceFolder), towersRoot }
	for _, p in Players:GetPlayers() do
		table.insert(skip, p.Character)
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

-- what already stands on the table, as taken room
local function takenOf(folder: Instance): { any }
	local out = {}
	for _, entry in TableItems.entries(folder) do
		local at, recipe = entry:GetAttribute(A.Pivot), entry:GetAttribute(A.Recipe)
		if typeof(at) == "CFrame" then
			local ok, r = pcall(FoodModels.footprint, recipe)
			local x, y = TableItems.planOf(at)
			table.insert(out, { x = x, y = y, r = if ok then r else 0 })
		end
	end
	return out
end

-- a laid piece's Seed (the client's build of it): any whole number does, as Food's; the range is only a wide one
local rng = Random.new()
local SEEDS = 1e6

-- layPieces' pick (an NPC party's meat cut): a party's tray has no seat and no owner, so it is never laid here
local function pick(): string
	error("Bars: an NPC party's tray is not laid at a seat")
end

-- the seat a tray is for: its own, else its owner's when that one is the place's
local function seatFor(tray, key: string): Seat?
	if typeof(tray.seat) == "Instance" and tray.seat:IsA("Seat") then
		return tray.seat
	end
	local owner = tray.owner
	local character = typeof(owner) == "Instance" and owner:IsA("Player") and owner.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return if seat and seat:IsA("Seat") and Tables.ofSeat(seat) == key then seat else nil
end

-- ---------------------------------------------------------------- the tower
local function boothOf(seat: Seat)
	-- only the chunk Model the seat was built in can be its booth (holderOf's), never a model above the zone's Folder
	local node = holderOf(seat)
	local mark = node and node:FindFirstChild(TW.PlaceName, true)
	if node and mark and mark:IsA("Attachment") then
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
	for _, other in Tables.seatsOf(key) or {} do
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
		prompt.KeyboardKeyCode = Enum.KeyCode[P.key]
		prompt.GamepadKeyCode = Enum.KeyCode[P.pad]
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute(P.OwnerAttribute, owner.UserId)
		prompt:AddTag(P.Tag)
		prompt.Triggered:Connect(onPress)
		prompt.Parent = tower.PrimaryPart:FindFirstChild(P.PointName) -- over the tower (BarModels.tower)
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
		local toast = food("Toast")
		if not toast then
			return nil
		end
		local ok, res = pcall(toast.start, origin, members, opts)
		if not ok then
			warn("Bars: the tower's toast: " .. tostring(res))
		end
		return if ok then res else nil
	end,
})

Tower.attach(towers) -- the VIP host's jobs (DalbitWork) find the runner through the module

-- ---------------------------------------------------------------- delivery
-- lays a tray at its seat; the seat and the entries laid (those on the top in front of it, then SeatServe's), or nil
-- when it lays nothing
local function lay(tray)
	local key = tray.key
	local anchor = type(key) == "string" and Tables.placeOf(key) and Tables.anchorOf(key)
	if not anchor then
		return nil, nil
	end
	local seat = seatFor(tray, key)
	if not seat then
		return nil, nil
	end
	local rest, nTowers = BarRules.trayOf(tray, TW.Item)
	local buyer = if typeof(tray.owner) == "Instance" and tray.owner:IsA("Player") then tray.owner else nil
	if nTowers > 0 and buyer ~= nil then
		towers.deliver(seat, buyer)
	end
	local pieces, _, unknown = FoodRules.layPieces(rest, MenuServer.items, Kit, false, pick)
	if buyer ~= nil then
		BarRules.markOwner(pieces, A.Owner, buyer.UserId)
	end
	if #unknown > 0 then
		warn("Bars: no laying rule for " .. table.concat(unknown, ", ") .. " at " .. key)
	end
	if #pieces == 0 then
		return seat, {}
	end
	local folder = TableItems.table(tablesRoot, key, nil)
	local radii = {}
	for i, piece in pieces do
		radii[i] = FoodModels.footprint(piece.kind, piece.cutKind, piece.count)
	end
	local s, cast = seatOf(seat)
	local spots = BarRules.spots(s, radii, cast, takenOf(folder), L)
	local laid, unplaced = {}, {}
	for i, piece in pieces do
		local spot = spots[i]
		if spot then
			local attrs = { [A.Seed] = rng:NextInteger(1, SEEDS) }
			for k, v in piece.attrs do
				attrs[k] = v
			end
			local entry =
				TableItems.add(folder, piece.recipe, TableItems.pivot(spot.x, spot.y, spot.z, spot.yaw), attrs)
			TableItems.seat(entry, seat)
			table.insert(laid, entry)
		else
			table.insert(unplaced, piece)
		end
	end
	-- no room on a top in front of the seat (a lounger, a sofa): builder2's SeatServe lays the rest (the nearest top
	-- within reach, the first glass handed, else at its place's tablet)
	if #unplaced > 0 then
		local serve = food("SeatServe")
		local more, left = {}, unplaced
		if serve then
			more, _, left = serve.lay(key, seat, unplaced)
		end
		for _, entry in more do
			table.insert(laid, entry)
		end
		for _, piece in left do
			warn("Bars: no place for " .. piece.recipe .. " at " .. seat:GetFullName())
		end
	end
	return seat, laid
end

FoodBus.Delivered.Event:Connect(function(tray)
	local ok, err = pcall(lay, tray)
	if not ok then
		warn("Bars: a tray at " .. tostring(tray and tray.key) .. ": " .. tostring(err))
	end
end)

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
	local park = require(module)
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
