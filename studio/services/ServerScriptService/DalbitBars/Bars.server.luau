-- Delivery at a tablet place's seat and the champagne tower (phase 6b2, decisions 19, 24, 34, 73; brief 23 items 3 and
-- 5; Kit.Bars). builder2's food runtime lays a delivered tray only at a grill; a tray for a tablet place's key (the
-- three lower bars, the cart, the jeongja: Tables.placeOf) is laid here, at its seat (FoodBus.Delivered's seat, else
-- the owner's SeatPart when it is one of the place's): each item as BarRules.items lists it, a TableItems entry under
-- Workspace.DalbitFood/Tables/<key> (its Centre the tablet place's Attachment) at a place BarRules.spots finds on the top
-- in front of the seat (a ray cast straight down, past everything that does not collide and every character), each
-- entry naming its seat; where the seat has no top, beside the place's tablet (BarRules.beside). So Eat's pick, sip, pour
-- and toast reach them as they do a grill table's. An NPC party's tray (no seat, no owner) is not laid.
-- The DALBIT CHAMPAGNE TOWER (Kit.Bars.Tower.Item) is laid apart: Tower's runner stands it at the seat's VIP booth (the
-- Model above the seat holding a Tower.PlaceName Attachment), or at the seat's place on its top elsewhere, with the POUR
-- prompt for the Player who ordered it (tagged, its owner's UserId on it; TowerClient shows it to that player alone).
-- The pour hands everyone seated there (the booth's Seats; elsewhere the place's Seats within Kit.Food.Eat.Reach) and the
-- orderer a coupe (BarModels.coupe welded in the right hand as Kit.Food.Eat's Held model, HeldItem Tower.Item, HeldKind
-- Kit.Bars.HeldKind, through a CelebHeld of its own), takes that many coupes off the tower, and starts builder2's toast
-- with them (Toast.start, kind Tower.Kind, key the seat's table key). A coupe goes when something else takes the hand,
-- on the player's put-back (the Act remote's "drop", which Eat refuses for a hand it did not fill) or with the
-- character. Every builder2 module is found when it is there; without the food runtime nothing here runs.
-- Script at ServerScriptService.DalbitBars.Bars.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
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

-- what already stands on the table, as taken room
local function takenOf(folder: Instance)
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

local function menuItem(key: string)
	for _, item in MenuServer.items do
		if item.key == key then
			return item
		end
	end
	return nil
end

-- the tray's lines for BarRules.items: a player's basket in its menu items, a party's in its classes
local function linesOf(tray)
	local lines = {}
	local payload = tray.payload
	if type(payload) == "table" and type(payload.basket) == "table" then
		for key, n in FoodRules.basketOf(payload.basket, MenuServer.items, tray.items, T) do
			local item = menuItem(key)
			if item then
				table.insert(lines, { item = key, class = item.class, n = n })
			end
		end
	else
		for class, n in tray.items do
			table.insert(lines, { item = class, class = class, n = n })
		end
	end
	return lines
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
local function lay(tray)
	local key = tray.key
	local anchor = type(key) == "string" and Tables.placeOf(key) and Tables.anchorOf(key)
	if not anchor then
		return
	end
	local seat = seatFor(tray, key)
	if not seat then
		return
	end
	local pieces, nTowers = BarRules.items(linesOf(tray), T, L, TW.Item)
	if nTowers > 0 and typeof(tray.owner) == "Instance" and tray.owner:IsA("Player") then
		towers.deliver(seat, tray.owner)
	end
	if #pieces == 0 then
		return
	end
	local folder = tablesRoot:FindFirstChild(key) or TableItems.table(tablesRoot, key, anchor.WorldPosition)
	local radii = {}
	for i, piece in pieces do
		radii[i] = FoodModels.footprint(piece.recipe)
	end
	local taken = takenOf(folder)
	local s, cast = seatOf(seat)
	local spots = BarRules.spots(s, radii, cast, taken, L)
	local at, room = besideOf(anchor)
	table.insert(taken, room)
	local level = Kit.Food.Models.Levels[1]
	for i, piece in pieces do
		local spot = spots[i] or BarRules.beside(at, { radii[i] }, taken, L)[1]
		if spot then
			local attrs = { [A.FoodItem] = piece.item, [A.FoodKind] = piece.kind }
			if piece.fill then
				attrs[A.Fill] = 1
			else
				attrs[A.Level] = level
			end
			local entry = TableItems.add(folder, piece.recipe, TableItems.pivot(spot.x, spot.y, spot.z, spot.yaw), attrs)
			TableItems.seat(entry, seat)
		end
	end
end

FoodBus.Delivered.Event:Connect(function(tray)
	local ok, err = pcall(lay, tray)
	if not ok then
		warn("Bars: a tray at " .. tostring(tray and tray.key) .. ": " .. tostring(err))
	end
end)

while true do
	task.wait(TW.Tick)
	towers.sweep()
end
