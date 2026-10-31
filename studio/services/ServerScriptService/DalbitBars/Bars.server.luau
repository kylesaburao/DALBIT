-- Delivery at a tablet place's seat and the champagne tower (phase 6b2, decisions 19, 24, 34, 73; brief 23 items 3 and
-- 5; Kit.Bars). builder2's food runtime lays a delivered tray only at a grill; a tray for a tablet place's key (the
-- three lower bars, the cart, the jeongja: Tables.placeOf) is laid here, at its seat (FoodBus.Delivered's seat, else
-- the owner's SeatPart when it is one of the place's): each piece of builder2's FoodRules.layPieces (the house's one
-- rule of what a tray lays; its attrs and a Seed) a TableItems entry under Workspace.DalbitFood/Tables/<key> (a folder
-- with no Centre and no Floor, TableItems.table's, so each client judges every entry by its own Pivot) at a place
-- BarRules.spots finds on the top in front of the seat (a ray cast straight down, past everything that does not collide
-- and every character), spaced by FoodModels.footprint, each entry naming its seat; where the seat has no top in front
-- of it, on the nearest top within Kit.Food.Eat.Reach (BarRules.nearest); failing that, beside its place's tablet
-- (BarRules.beside): its own, or for a group with no tablet (TabletPlaceTabletAttribute false, its Attachment only a
-- mark on the floor) the tablet of its place's first key that has one (BarRules.tabletKey: Cart_Garden at Cart_1's). So Eat's pick, sip, pour and toast reach them as they do a grill table's. An item
-- with no laying rule is warned about, as Food does. An NPC party's tray (no seat, no owner) is not laid.
-- The DALBIT CHAMPAGNE TOWER (Kit.Bars.Tower.Item) is laid apart: Tower's runner stands it at the seat's VIP booth (the
-- Model above the seat holding a Tower.PlaceName Attachment), or at the seat's place on its top elsewhere, with the POUR
-- prompt for the Player who ordered it (tagged, its owner's UserId on it; TowerClient shows it to that player alone).
-- The pour hands everyone seated there (the booth's Seats; elsewhere the place's Seats within Kit.Food.Eat.Reach) and the
-- orderer a coupe (BarModels.coupe welded in the right hand as Kit.Food.Eat's Held model, HeldItem Tower.Item, HeldKind
-- Kit.Bars.HeldKind, through a CelebHeld of its own), takes that many coupes off the tower, and starts builder2's toast
-- with them (Toast.start, kind Tower.Kind, key the seat's table key). A coupe goes when something else takes the hand,
-- on the player's put-back (the Act remote's "drop", which Eat refuses for a hand it did not fill) or with the
-- character. Every builder2 module is found when it is there; without the food runtime nothing here runs.
-- The jeongja's way (decision 27): FoodBus.setRoute(Kit.Lifts.GARDEN, fn) gives a server's walk on the Sky Garden floor
-- between the 181 landing and Jeongja_1 as JeongjaRoute.path's points (ServerStorage.DalbitContext: the navmesh points
-- to the pool landing, the stepping stones, the plinth, the maru's entry and the stand), each a { Position } record as
-- NpcWalk.walkTo reads a path's waypoints (its first is the walker's own place); nil, so pathfinding, where the walk
-- does not cross the water.
-- Script at ServerScriptService.DalbitBars.Bars.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local here = script.Parent
local BarRules = require(here:WaitForChild("BarRules"))
local BarModels = require(here:WaitForChild("BarModels"))
local Tower = require(here:WaitForChild("Tower"))
local CelebHeld = require(ServerScriptService:WaitForChild("DalbitCeleb"):WaitForChild("CelebHeld"))

local B, E, T = Kit.Bars, Kit.Food.Eat, Kit.Food.Table
local L, TW = B.Lay, B.Tower
local A = Kit.Food.Detail.Attr

local foodFolder = ServerScriptService:WaitForChild(E.ServerFolder)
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
local function attach(character: Model, coupe: Model): boolean
	local hand = character:FindFirstChild(E.GripPart) or character:FindFirstChild(E.GripPartR6)
	if not (hand and hand:IsA("BasePart")) then
		return false
	end
	coupe:PivotTo(hand.CFrame * CFrame.new(0, -E.GripDown * BarModels.height(), -E.GripOut))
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

local coupes = CelebHeld.new(Kit.Celeb, {
	card = function()
		return BarModels.coupe(nil :: any, E.HeldName, 0, 0, 0)
	end,
	attach = attach,
	drop = function(character)
		local eat = food("Eat")
		if eat then
			pcall(eat.drop, character)
		end
	end,
})

-- the player's put-back: Eat refuses it for a hand it did not fill, so the coupe goes here
task.spawn(function()
	local act = ReplicatedStorage:WaitForChild(E.WorkspaceFolder):WaitForChild(E.RemotesName):WaitForChild(E.RemoteAct)
	act.OnServerEvent:Connect(function(player, what)
		if what == "drop" and player.Character then
			coupes.clear(player.Character, B.HeldKind)
		end
	end)
end)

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

-- a seat as BarRules takes it: its plan point, its top and the way its sitter faces; and its cast
local function seatOf(seat: Seat)
	local cf = seat.CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
	local top = cf.Position.Y + seat.Size.Y / 2 - Kit.Y0
	local s = { x = cf.Position.X, y = -cf.Position.Z, z = top, lx = look.X, ly = -look.Z }
	refreshCast(seat)
	local function cast(x: number, y: number): number?
		local from = Kit.world(x, y, top + L.Over)
		local hit = workspace:Raycast(from, Vector3.new(0, -(top + L.Over), 0), castParams)
		return hit and hit.Position.Y - Kit.Y0
	end
	return s, cast
end

-- the place's tablet as BarRules.beside takes it, and the tablet's own room on the counter
local function besideOf(anchor: Attachment)
	local cf = anchor.WorldCFrame
	local x, y, z = TableItems.planOf(cf)
	return { x = x, y = y, z = z, lx = cf.LookVector.X, ly = -cf.LookVector.Z },
		{ x = x, y = y, r = Kit.Food.Models.Tablet.W / 2 }
end

-- what already stands on the table, as taken room (added to `out` when given)
local function takenOf(folder: Instance?, out: { any }?)
	out = out or {}
	if not folder then
		return out :: { any }
	end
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

-- every tablet place's place and whether it has a tablet, for BarRules.tabletKey
local function placesNow()
	local out = {}
	for _, k in Tables.places() do
		local anchor = Tables.anchorOf(k)
		out[k] = { place = Tables.placeOf(k),
			tablet = not (anchor and anchor:GetAttribute(T.TabletPlaceTabletAttribute) == false) }
	end
	return out
end

-- ---------------------------------------------------------------- the tower
local function boothOf(seat: Seat)
	local node = seat.Parent
	while node and node ~= workspace do
		if node:IsA("Model") then
			local at = node:FindFirstChild(TW.PlaceName, true)
			if at and at:IsA("Attachment") then
				local seats = {}
				for _, d in node:GetDescendants() do
					if d:IsA("Seat") then
						table.insert(seats, d)
					end
				end
				return { id = node:GetFullName(), at = at.WorldPosition, seats = seats }
			end
		end
		node = node.Parent
	end
	-- elsewhere: at the seat's place on its top, for the place's seats within reach of it
	local key = Tables.ofSeat(seat)
	local s, cast = seatOf(seat)
	local spot = BarRules.spots(s, { BarRules.tower(Kit.Bars.Coupe, TW.Tiers, TW.Gap).trayR }, cast, {}, L)[1]
	if not (key and spot) then
		return nil
	end
	local at = Kit.world(spot.x, spot.y, spot.z)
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
		return BarModels.tower(towersRoot, at.X, -at.Z, at.Y - Kit.Y0)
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

-- ---------------------------------------------------------------- delivery
-- lays a tray at its seat; the seat and the entries laid (in layPieces' order), or nil when it lays nothing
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
	if nTowers > 0 and typeof(tray.owner) == "Instance" and tray.owner:IsA("Player") then
		towers.deliver(seat, tray.owner)
	end
	local pieces, _, unknown = FoodRules.layPieces(rest, MenuServer.items, Kit, false, pick)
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
	local taken = takenOf(folder)
	local s, cast = seatOf(seat)
	local spots = BarRules.spots(s, radii, cast, taken, L)
	-- no top in front of the seat (a lounger): the nearest top within the diner's reach
	if not BarRules.top(s, cast, L) then
		-- the seat's own furniture (its Model: a lounger's frame and back, a sofa's arms) is no top
		local own = seat.Parent
		if own and own:IsA("Model") then
			local skip = castParams.FilterDescendantsInstances
			table.insert(skip, own)
			castParams.FilterDescendantsInstances = skip
		end
		local lx, ly = BarRules.nearest(s, cast, E.Reach, L)
		if lx then
			local turned, far = table.clone(s), table.clone(L)
			turned.lx, turned.ly, far.Reach = lx, ly, E.Reach
			spots = BarRules.spots(turned, radii, cast, taken, far)
		end
	end
	-- what finds no place there goes beside the place's tablet
	local tabletKey = BarRules.tabletKey(key, placesNow())
	local tablet = tabletKey and Tables.anchorOf(tabletKey)
	local at = nil
	if tablet then
		local room
		at, room = besideOf(tablet)
		table.insert(taken, room)
		if tabletKey ~= key then
			takenOf(tablesRoot:FindFirstChild(tabletKey), taken)
		end
	end
	local laid = {}
	for i, piece in pieces do
		local spot = spots[i] or (at and BarRules.beside(at, { radii[i] }, taken, L)[1])
		if spot then
			local attrs = { [A.Seed] = rng:NextInteger(1, SEEDS) }
			for k, v in piece.attrs do
				attrs[k] = v
			end
			local entry = TableItems.add(folder, piece.recipe, TableItems.pivot(spot.x, spot.y, spot.z, spot.yaw), attrs)
			TableItems.seat(entry, seat)
			table.insert(laid, entry)
		else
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
task.spawn(function()
	local context = ServerStorage:WaitForChild("DalbitContext")
	local JeongjaRoute = require(context:WaitForChild("JeongjaRoute"))
	local SG = require(context:WaitForChild("SkyGardenPlan"))
	local route = JeongjaRoute.route(SG)
	local function planOf(p: Vector3)
		return { x = p.X, y = -p.Z, z = p.Y - Kit.Y0 }
	end
	FoodBus.setRoute(Kit.Lifts.GARDEN, function(_npc, from: Vector3, to: Vector3)
		local points = JeongjaRoute.path(route, SG, planOf(from), planOf(to))
		if not points then
			return nil
		end
		local out = {}
		for i, p in points do
			out[i] = { Position = Kit.world(p.x, p.y, p.z) }
		end
		return out
	end)
end)

while true do
	task.wait(TW.Tick)
	towers.sweep()
end
