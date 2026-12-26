--!strict
-- A table's setting and food as data (brief 22 items 22 and 25; docs/detail-notes/6b/interfaces.md, "Item 22:
-- TableDetail"): the one writer and reader of the entries. An entry is a Configuration named by a unique id under a
-- table folder, Workspace.DalbitFood/Tables/<key> (delivered food, the runtime's) or Settings/<key> (the live setting,
-- Setting's), carrying its Recipe, its Pivot (a CFrame, the piece's foot) and the attributes that apply (Seed, Food,
-- Cut, Class, Pieces, Level, Fill, FoodKind, FoodItem, MeatClass, GiftName, GiftFrom, FlairId; Held while a server
-- copy is in a hand), with an ObjectValue child "Seat" for a diner's piece. The names are Kit.Food.Detail.Attr's.
-- The server writes them; each client's TableDetail builds them (full near, simple far).
--
--   TableItems.add(folder, recipe, pivot, attrs) -> entry   a new entry in that table folder (attrs may omit Seed:
--                                                           the entry's id number is its seed)
--   TableItems.set(entry, attrs)                            writes attributes; TableItems.NONE clears one
--   TableItems.remove(entry)                                the entry goes
--   TableItems.rehome(entry, folder) -> boolean             the entry moves, whole, into another folder (a table folder,
--                                                           or a player's carried folder, brief 37) under the same name
--                                                           when free there, else the next free id; false, warned, for a
--                                                           live setting's entry (Settings/<key>: Setting moves and
--                                                           clears it) or a gone one
--   TableItems.read(entry) -> attrs                         its attributes, and Seat (the Seat it names) when it has one
--   TableItems.entries(folder) -> { entry }                 a table folder's entries
--   TableItems.seat(entry, seat)                            names the entry's diner's Seat (its "Seat" ObjectValue)
--   TableItems.find(key, id) -> entry?                      the entry of that id at that table (Tables', else Settings')
--   TableItems.table(parent, key, centre?) -> folder        the table folder <key> under parent (a root: Tables,
--                                                           Settings or Grills; or the table folder itself), with its
--                                                           Centre (Vector3) and Floor written; with centre nil, both
--                                                           cleared: a folder without a Centre is judged per entry
--                                                           (each entry by its own Pivot and floor; TableDetail)
--   TableItems.floorOf(position) -> floor key?              the Kit.Lifts floor nearest the position's height (datumOf's
--                                                           datums: the Building's floors on Kit.Building, G and 181 on
--                                                           Kit.Y0)
--   TableItems.pivot(x, y, z, yaw) -> CFrame                a plate point and yaw as a Pivot (FoodModels' foot) on the
--                                                           Building (worldPose in Kit.Building): planOf's inverse
--   TableItems.planOf(pivot, frame?) -> x, y, z, yaw        a Pivot as the plan point and yaw the constructors take
--                                                           (planPoint and planBearing in the frame, Kit.Building's
--                                                           when nil)
-- The spots (phase 6b3, contract C1; ReplicatedStorage.DalbitFood.Spots holds the rules and the attribute names): one
-- Configuration per spot under Workspace.DalbitFood/<Kit.Food.Hand.SpotsFolder>/<key>/<spotId> carrying Spots.ATTR (Kind,
-- Pivot, Size, Capacity, Class) and, for a diner's spot, an ObjectValue child Spots.ATTR.Seat; the Spots/<key> folder
-- carries the table top's extent (Pivot, its centre with Y up; Size, its width and depth) and the table's Class.
--   TableItems.spot(key, spotId, attrs) -> Configuration   writes (or rewrites) a spot; attrs by Spots.ATTR, the Seat
--                                                           an Instance (written as the ObjectValue child)
--   TableItems.spotsExtent(key, pivot, size, class?, group?)        the table top's extent and class on the Spots/<key> folder
--   TableItems.unspot(key, spotId?)                         a spot goes; with no spotId the table's every spot
--   TableItems.spotsOf(key) -> { [spotId]: SpotInfo }       the table's spots (the NPC routine's lookup): a Spots.Spot
--                                                           record in world studs (centre the Pivot's X and Z, size the
--                                                           Size's X and Z) with its pivot, size3 and seat
--   TableItems.seatSpot(seat, kind) -> spotId?, key?        the diner's spot of that kind (Plate, Drink, Rest)
-- Pure (no Roblox API, the offline tests drive them):
--   TableItems.nearestFloor(floors, datum, height) -> key?  floors { [key] = { z } } (plan heights over the floor's
--                                                           datum: datum(key), the world height of its z = 0)
--   TableItems.datumOf(lifts, frame, siteY0) -> (key) -> number   a floor's datum: the frame's y0 for the Building's
--                                                           floors (lifts.LOWER and lifts.MAIN, Kit.Lifts' keys), siteY0
--                                                           (Kit.Y0) for every other (the street's, the Sky Garden's)
--   TableItems.worldPose(x, y, z, yaw, frame) -> wx, wy, wz, worldYaw   a plate point and yaw in the world (yaw and
--                                                           worldYaw in Kit.yaw's degrees): planPoint's and planBearing's
--                                                           inverse
--   TableItems.planPoint(p, frame) -> x, y, z               a world point's plate point in a BuildingFrame.Frame
--   TableItems.planBearing(v, frame) -> degrees             a world direction's plate bearing (Kit.yaw's convention)
--   TableItems.planDirection(v, frame) -> dx, dy            a world direction's plate direction (its x and y)
--   TableItems.longAxis(offsets, frame) -> ax, ay           a table's long axis as a plate direction, the one its seats
--                                                           spread less across (offsets: each seat's world offset from
--                                                           the table's centre): plate x (1, 0) or plate -y (0, -1), the
--                                                           identity frame's world X and Z
-- (p and v: anything with X, Y and Z; the conversions are DalbitShared.BuildingFrame's)
-- Kit (ReplicatedStorage.DalbitShared.Kit) is read when first needed, so the pure parts load without a game.
-- ModuleScript at ReplicatedStorage.DalbitFood.TableItems. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TableItems.luau in the project folder.
local BuildingFrame = require("../DalbitShared/BuildingFrame")
local Spots = require("./Spots")

local TableItems = {}
local SA = Spots.ATTR

-- Instances and Roblox values, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports
-- only real problems
type Inst = any
type Value = any -- a CFrame or a Vector3
type Frame = BuildingFrame.Frame

-- the value that clears an attribute in set (a table cannot hold nil)
TableItems.NONE = table.freeze({})

-- ---------------------------------------------------------------- pure

function TableItems.nearestFloor(
	floors: { [string]: { z: number } },
	datum: (key: string) -> number,
	height: number
): string?
	local best: string?, bestD = nil, math.huge
	local keys: { string } = {}
	for key in floors do
		table.insert(keys, key)
	end
	table.sort(keys) -- a tie goes the same way every run
	for _, key in keys do
		local d = math.abs(height - (datum(key) + floors[key].z))
		if d < bestD then
			best, bestD = key, d
		end
	end
	return best
end

function TableItems.datumOf(lifts: { LOWER: string, MAIN: string }, frame: Frame, siteY0: number): (string) -> number
	return function(key: string): number
		return if key == lifts.LOWER or key == lifts.MAIN then frame.y0 else siteY0
	end
end

-- the frame's yaw added to the plate yaw: the identity frame gives the plate yaw exactly
function TableItems.worldPose(
	x: number,
	y: number,
	z: number,
	yaw: number,
	frame: Frame
): (number, number, number, number)
	local wx, wy, wz = BuildingFrame.plateToWorld(frame, x, y, z)
	return wx, wy, wz, yaw + frame.yaw
end

function TableItems.planPoint(p: Value, frame: Frame): (number, number, number)
	return BuildingFrame.worldToPlate(frame, p.X, p.Y, p.Z)
end

-- the world bearing (Kit.yaw's convention) less the frame's yaw: the identity frame gives the world bearing exactly
function TableItems.planBearing(v: Value, frame: Frame): number
	return BuildingFrame.worldYawToPlate(frame, math.deg(math.atan2(-v.Z, v.X)))
end

function TableItems.planDirection(v: Value, frame: Frame): (number, number)
	local dx, dy = BuildingFrame.worldVectorToPlate(frame, v.X, v.Y, v.Z)
	return dx, dy
end

function TableItems.longAxis(offsets: { Value }, frame: Frame): (number, number)
	local sx, sy = 0, 0
	for _, d in offsets do
		local dx, dy = BuildingFrame.worldVectorToPlate(frame, d.X, d.Y, d.Z)
		sx += math.abs(dx)
		sy += math.abs(dy)
	end
	if sx > sy then
		return 0, -1
	end
	return 1, 0
end

-- ---------------------------------------------------------------- the game's

local kitCache: any = nil
local function Kit()
	if not kitCache then
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		kitCache = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit")) :: any
	end
	return kitCache
end

local function A()
	return Kit().Food.Detail.Attr
end

local nextId = 0

function TableItems.add(folder: Inst, recipe: string, pivot: Value, attrs: { [string]: any }?): Inst
	local names = A()
	nextId += 1
	while folder:FindFirstChild(tostring(nextId)) do -- another require of this module (a command bar's) laid it
		nextId += 1
	end
	local entry = Instance.new("Configuration")
	entry.Name = tostring(nextId)
	entry:SetAttribute(names.Recipe, recipe)
	entry:SetAttribute(names.Pivot, pivot)
	entry:SetAttribute(names.Seed, nextId)
	if attrs ~= nil then
		TableItems.set(entry, attrs)
	end
	entry.Parent = folder
	return entry
end

function TableItems.set(entry: Inst, attrs: { [string]: any })
	for k, v in attrs do
		entry:SetAttribute(k, if v == TableItems.NONE then nil else v)
	end
end

function TableItems.remove(entry: Inst)
	entry:Destroy()
end

function TableItems.rehome(entry: Inst, folder: Inst): boolean
	local from = entry.Parent
	local root = if from ~= nil then from.Parent else nil
	if from == nil then
		warn("TableItems.rehome: " .. entry.Name .. " is gone: it does not move")
		return false
	elseif root ~= nil and root.Name == Kit().Food.Table.SettingsFolder then
		warn("TableItems.rehome: " .. entry:GetFullName() .. " is a live setting's (Setting moves and clears it)")
		return false
	end
	if from == folder then
		return true
	end
	if folder:FindFirstChild(entry.Name) ~= nil then
		nextId += 1
		while folder:FindFirstChild(tostring(nextId)) do
			nextId += 1
		end
		entry.Name = tostring(nextId)
	end
	entry.Parent = folder
	return true
end

function TableItems.read(entry: Inst): { [string]: any }
	local attrs = entry:GetAttributes()
	local ref = entry:FindFirstChild(Kit().Food.Detail.SeatRef)
	if ref and ref:IsA("ObjectValue") then
		attrs[ref.Name] = ref.Value
	end
	return attrs
end

function TableItems.entries(folder: Inst?): { Inst }
	local out = {}
	if not folder then
		return out
	end
	local recipe = A().Recipe
	for _, c in folder:GetChildren() do
		if c:IsA("Configuration") and c:GetAttribute(recipe) ~= nil then
			table.insert(out, c)
		end
	end
	return out
end

function TableItems.seat(entry: Inst, seat: Inst)
	local name = Kit().Food.Detail.SeatRef
	local ref = entry:FindFirstChild(name)
	if not ref then
		ref = Instance.new("ObjectValue")
		ref.Name = name
		ref.Parent = entry
	end
	(ref :: Inst).Value = seat
end

function TableItems.find(key: string, id: string): Inst?
	local K = Kit()
	local root = workspace:FindFirstChild(K.Food.Eat.WorkspaceFolder)
	if not root then
		return nil
	end
	for _, name in { K.Food.Eat.TablesFolder, K.Food.Table.SettingsFolder } do
		local f = root:FindFirstChild(name)
		local t = f and f:FindFirstChild(key)
		local entry = t and t:FindFirstChild(id)
		if entry and entry:IsA("Configuration") then
			return entry
		end
	end
	return nil
end

function TableItems.floorOf(position: Value): string?
	local K = Kit()
	return TableItems.nearestFloor(K.Lifts.Floors, TableItems.datumOf(K.Lifts, K.Building, K.Y0), position.Y)
end

function TableItems.table(parent: Inst, key: string, centre: Value?): Inst
	local f = if parent.Name == key then parent else parent:FindFirstChild(key)
	if not f then
		f = Instance.new("Folder")
		f.Name = key
		f.Parent = parent
	end
	local names = A()
	f:SetAttribute(names.Centre, centre)
	f:SetAttribute(names.Floor, if centre then TableItems.floorOf(centre) else nil)
	return f :: Inst
end

function TableItems.pivot(x: number, y: number, z: number, yaw: number): Value
	local K = Kit()
	local wx, wy, wz, worldYaw = TableItems.worldPose(x, y, z, yaw, K.Building)
	return CFrame.new(wx, wy, wz) * K.yaw(worldYaw)
end

function TableItems.planOf(pivot: Value, frame: Frame?): (number, number, number, number)
	local f: Frame = if frame ~= nil then frame else Kit().Building
	local x, y, z = TableItems.planPoint(pivot.Position, f)
	return x, y, z, TableItems.planBearing(pivot.XVector, f)
end

-- ---------------------------------------------------------------- spots (C1)

local function spotsRoot(make: boolean): Inst?
	local K = Kit()
	local food = workspace:FindFirstChild(K.Food.Eat.WorkspaceFolder)
	if food == nil and make then
		food = Instance.new("Folder")
		food.Name = K.Food.Eat.WorkspaceFolder
		food.Parent = workspace
	end
	if food == nil then
		return nil
	end
	local root = food:FindFirstChild(K.Food.Hand.SpotsFolder)
	if root == nil and make then
		root = Instance.new("Folder")
		root.Name = K.Food.Hand.SpotsFolder
		root.Parent = food
	end
	return root
end

local function spotsFolder(key: string, make: boolean): Inst?
	local root = spotsRoot(make)
	if root == nil then
		return nil
	end
	local f = root:FindFirstChild(key)
	if f == nil and make then
		f = Instance.new("Folder")
		f.Name = key
		f.Parent = root
	end
	return f
end

function TableItems.spot(key: string, spotId: string, attrs: { [string]: any }): Inst
	local f = spotsFolder(key, true) :: Inst
	local c = f:FindFirstChild(spotId)
	local fresh = c == nil
	if c == nil then
		c = Instance.new("Configuration")
		c.Name = spotId
	end
	for k, v in attrs do
		if k == SA.Seat then
			local ref = c:FindFirstChild(SA.Seat)
			if ref == nil then
				ref = Instance.new("ObjectValue")
				ref.Name = SA.Seat
				ref.Parent = c
			end
			(ref :: Inst).Value = v
		else
			c:SetAttribute(k, if v == TableItems.NONE then nil else v)
		end
	end
	if fresh then
		c.Parent = f
	end
	return c :: Inst
end

function TableItems.spotsExtent(key: string, pivot: Value, size: Value, class: string?, group: string?)
	local f = spotsFolder(key, true) :: Inst
	f:SetAttribute(SA.Pivot, pivot)
	f:SetAttribute(SA.Size, size)
	f:SetAttribute(SA.Class, class)
	f:SetAttribute(Kit().Food.Table.TabletPlaceKeyAttribute, group)
end

function TableItems.unspot(key: string, spotId: string?)
	local f = spotsFolder(key, false)
	if f == nil then
		return
	end
	if spotId == nil then
		f:Destroy()
		return
	end
	local c = f:FindFirstChild(spotId)
	if c ~= nil then
		c:Destroy()
	end
end

-- typeof without its refinement (the offline analyzer has no Roblox types to refine to)
local function isType(v: any, name: string): boolean
	return typeof(v) == name
end

local function seatOf(c: Inst): Inst?
	local ref = c:FindFirstChild(SA.Seat)
	return if ref ~= nil and ref:IsA("ObjectValue") then (ref :: Inst).Value else nil
end

function TableItems.spotsOf(key: string): { [string]: any }
	local out = {}
	local f = spotsFolder(key, false)
	if f == nil then
		return out
	end
	for _, c in f:GetChildren() do
		local pivot: Value, size: Value, kind =
			c:GetAttribute(SA.Pivot), c:GetAttribute(SA.Size), c:GetAttribute(SA.Kind)
		if c:IsA("Configuration") and isType(pivot, "CFrame") and type(kind) == "string" then
			local s3: Value = if isType(size, "Vector3") then size else nil
			local sx, sz = if s3 ~= nil then s3.X else 0, if s3 ~= nil then s3.Z else 0
			local capacity = c:GetAttribute(SA.Capacity)
			out[c.Name] = {
				id = c.Name,
				kind = kind,
				centre = { x = pivot.Position.X, z = pivot.Position.Z },
				size = { x = sx, z = sz },
				capacity = if type(capacity) == "number" then capacity else 0,
				class = c:GetAttribute(SA.Class),
				pivot = pivot,
				size3 = s3,
				seat = seatOf(c),
			}
		end
	end
	return out
end

function TableItems.seatSpot(seat: Inst, kind: string): (string?, string?)
	local root = spotsRoot(false)
	if root == nil then
		return nil, nil
	end
	for _, f in root:GetChildren() do
		for _, c in f:GetChildren() do
			if c:GetAttribute(SA.Kind) == kind and seatOf(c) == seat then
				return c.Name, f.Name
			end
		end
	end
	return nil, nil
end

return TableItems
