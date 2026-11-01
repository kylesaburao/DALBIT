--!strict
-- HandScene: one table as the hand sees it, read from the place (phase 6b3-A; contract C1). Thin Roblox glue: it reads
-- the spots under Workspace.DalbitFood/Spots/<key> (Spots.ATTR), the entries under Tables/<key> and Settings/<key>, the
-- grill pieces under Grills/<key> and the models TableDetail built for them, and turns them into the plain records the
-- pure helpers take, in the table's frame (the surface's axes, y up from its top: HandAim's).
--   The frame, read again on every refresh: the Spots/<key> folder's own Pivot where it has one; otherwise the first
-- spot's turn, at the spots' centre and lowest top; otherwise (a table with no spots and no extent: a tablet place's
-- seat, or a grill table not laid yet) your seat's turn at its top. The area: HandAim.area over the folder's own Size,
-- the spots and Kit.Food.Hand's EdgeMargin and ArmReach (the arm's reach round the seat where there is nothing else).
-- So the hand works at every table you sit at, spots or none: the items lying there are its pickables either way.
--   The key the hand is on: the table whose spot names your seat (Spots.ATTR.Seat), else the table nearest your root.
--   On foot (key nil: HandOn with no HandKey; the user, 2026-11-01) the scene has no table: its frame is the world's
-- (HandStand's), its spots every table's you may use (HandRules.mayUse: Open, or your place's) whose Pivot lies within
-- Kit.Food.Eat.Reach of your root (HandStand.listed; a table whose extent lies wholly beyond is skipped,
-- HandRules.extentNear), each listed by Hand.ref(key, spotId) (spot ids repeat across tables; spotKey and spotId map it
-- back), its standing those tables' entries, its pickables as seated plus the grill pieces of those tables within reach.
--
--   HandScene.keyFor(root, seat, t) -> key?
--   HandScene.hasFrame(key, t) -> boolean    whether the table has a frame of its own (an extent or a spot), so needs no
--                                            seat for one (a tablet place has neither: its frame waits for your seat)
--   HandScene.new(key?, seat, t) -> Scene?   nil when the table has no spots, no extent and you have no seat (a warning
--                                            names it); key nil: the standing scene
--   scene:refresh(character, seat, placeKey) the frame, pickables, standing entries and spots again (at ScanRate, and
--                                            on a click); placeKey: your Dine place's table (Kit.Food.Place.KeyAttribute)
--   Pickables: the hand's own table's grill pieces, and the entries at any table HandRules.mayPick lets you take (the
-- user, 2026-11-01: everything except items not part of your table group; yours are the hand's table and your place's),
-- within Kit.Food.Eat.Reach of your root as the server holds a Pick (HandRules.reaches); each carries its own table's
-- key, so its Pick names it.
--   scene:toLocal(position) -> x, y, z       a world point in the table's frame
--   scene:toWorld(x, y, z) -> Vector3
--   scene:pickableOf(instance) -> Pickable?  the pickable a part belongs to (a ray's hit), by its nearest read ancestor
--   scene:landingWorld(spot, at) -> Vector3  a landing in the world: on the table top, or (on foot) at the spot's height;
--                                            on a Plate or a Scrap spot raised over its Pivot by Spots.raise, as the
--                                            server lays it (the ghost stands where the item will)
--   scene fields: key (nil on foot), spotKey [listed id] = table key and spotId [listed id] = its own spot id (on
--   foot), frame, rect, spots { Spots.Spot }, spotConfig [spotId] = Configuration, standing, pickables,
--   modelOf [Pickable] = the Model or slab it was read from, entryOf [Pickable] = its entry (nil for a grill piece),
--   pickableAt [Instance] = the Pickable read from that Model or slab (modelOf's inverse)
-- t is Kit.Food.Hand. ModuleScript at ReplicatedStorage.DalbitFood.HandScene. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandScene.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hand = require("./Hand")
local Spots = require("./Spots")
local HandAim = require("./HandAim")
local HandTarget = require("./HandTarget")
local HandRules = require("./HandRules")
local HandStand = require("./HandStand")
local Grill = require("./Grill")
local TableDetail = require("./TableDetail")
local FoodModels = require("./FoodModels")
-- the clients' copy of Kit (ReplicatedStorage.DalbitShared.Kit; the names are PlaceNames' Shared and Kit)
local SHARED = table.freeze({ Folder = "DalbitShared", Kit = "Kit" })
type Kit = typeof(require(ReplicatedStorage.DalbitShared.Kit)) -- a type only, never run
local Kit = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.Kit)) :: Kit

local E, D = Kit.Food.Eat, Kit.Food.Detail
local SA = Spots.ATTR
local live = TableDetail.live
-- how far over a Plate's or a Scrap's Pivot a point landing stands (Spots.raise), the server's lay's
local HEIGHTS: Spots.Heights = { well = FoodModels.wellTop(), scrap = FoodModels.scrapFloor() }

local HandScene = {}
HandScene.__index = HandScene

export type Tuning = { SpotsFolder: string, EdgeMargin: number, ArmReach: number }

type Fields = {
	key: string?,
	spotKey: { [string]: string },
	spotId: { [string]: string },
	frame: CFrame,
	rect: HandAim.Rect,
	spots: { Spots.Spot },
	spotConfig: { [string]: Configuration },
	standing: { Spots.Standing },
	pickables: { HandTarget.Pickable },
	modelOf: { [HandTarget.Pickable]: Instance },
	pickableAt: { [Instance]: HandTarget.Pickable },
	entryOf: { [HandTarget.Pickable]: Instance },
	margin: number,
	reach: number,
	spotsFolder: string,
}
export type Scene = typeof(setmetatable({} :: Fields, HandScene))

local CONFIGURATION, OBJECT_VALUE, MODEL, BASE_PART = "Configuration", "ObjectValue", "Model", "BasePart"

local function root(): Instance?
	return workspace:FindFirstChild(E.WorkspaceFolder)
end

local function tableFolder(rootName: string, key: string): Instance?
	local r = root()
	local f = if r ~= nil then r:FindFirstChild(rootName) else nil
	return if f ~= nil then f:FindFirstChild(key) else nil
end

-- a spot Configuration's Pivot, or nil when it has none
local function pivotOf(config: Instance): CFrame?
	local p = config:GetAttribute(SA.Pivot)
	return if typeof(p) == "CFrame" then p else nil
end

-- the spot Configurations in a table's Spots folder (none without one)
local function spotConfigs(spotsFolder: Instance?): { Configuration }
	local out: { Configuration } = {}
	if spotsFolder == nil then
		return out
	end
	for _, c in spotsFolder:GetChildren() do
		if c:IsA(CONFIGURATION) and pivotOf(c) ~= nil then
			table.insert(out, c :: Configuration)
		end
	end
	return out
end

function HandScene.keyFor(rootPart: BasePart, seat: Instance?, t: Tuning): string?
	local r = root()
	local all = if r ~= nil then r:FindFirstChild(t.SpotsFolder) else nil
	if all == nil then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, tableSpots in all:GetChildren() do
		for _, c in spotConfigs(tableSpots) do
			local ref = c:FindFirstChild(SA.Seat)
			if seat ~= nil and ref ~= nil and ref:IsA(OBJECT_VALUE) and (ref :: ObjectValue).Value == seat then
				return tableSpots.Name
			end
			local p = pivotOf(c)
			if p ~= nil then
				local d = (p.Position - rootPart.Position).Magnitude
				if d < bestD then
					best, bestD = tableSpots.Name, d
				end
			end
		end
	end
	return best
end

function HandScene.hasFrame(key: string, t: Tuning): boolean
	local spotsFolder = tableFolder(t.SpotsFolder, key)
	if spotsFolder == nil then
		return false
	end
	return typeof(spotsFolder:GetAttribute(SA.Pivot)) == "CFrame" or #spotConfigs(spotsFolder) > 0
end

-- a frame at `at` turned as `turn` (flattened to yaw), Y up
local function yawFrame(at: Vector3, turn: CFrame): CFrame
	local across = Vector3.new(turn.XVector.X, 0, turn.XVector.Z)
	if across.Magnitude < 1e-6 then
		across = Vector3.xAxis
	end
	return CFrame.fromMatrix(at, across.Unit, Vector3.yAxis)
end

-- the frame from the folder's own Pivot, else the first spot's turn at the spots' centre and lowest, else the seat's
-- turn at its top; nil with none of them
local function frameOf(spotsFolder: Instance?, configs: { Configuration }, seat: Instance?): CFrame?
	local own = if spotsFolder ~= nil then spotsFolder:GetAttribute(SA.Pivot) else nil
	if typeof(own) == "CFrame" then
		return own
	end
	if #configs > 0 then
		local sum, low = Vector3.zero, math.huge
		for _, c in configs do
			local p = pivotOf(c) :: CFrame
			sum += p.Position
			low = math.min(low, p.Position.Y)
		end
		local centre = sum / #configs
		return yawFrame(Vector3.new(centre.X, low, centre.Z), pivotOf(configs[1]) :: CFrame)
	end
	if seat ~= nil and seat:IsA(BASE_PART) then
		local part = seat :: BasePart
		return yawFrame(part.Position + Vector3.yAxis * (part.Size.Y / 2), part.CFrame)
	end
	return nil
end

-- a spot's record in the frame: its centre and its footprint's extent along the frame's axes
local function spotRecord(frame: CFrame, c: Configuration): Spots.Spot?
	local kind = c:GetAttribute(SA.Kind)
	local p = pivotOf(c)
	if type(kind) ~= "string" or Spots.ACCEPTS[kind :: Spots.Kind] == nil or p == nil then
		return nil
	end
	local size = c:GetAttribute(SA.Size)
	local s = if typeof(size) == "Vector3" then size else Vector3.zero
	local rel = frame:ToObjectSpace(p)
	local ex = math.abs(rel.XVector.X) * s.X + math.abs(rel.ZVector.X) * s.Z
	local ez = math.abs(rel.XVector.Z) * s.X + math.abs(rel.ZVector.Z) * s.Z
	local capacity = c:GetAttribute(SA.Capacity)
	return {
		id = c.Name,
		kind = kind :: Spots.Kind,
		centre = { x = rel.Position.X, z = rel.Position.Z },
		size = { x = ex, z = ez },
		capacity = if type(capacity) == "number" then capacity else math.huge,
	}
end

-- the folder's own Size as HandAim.area's width and depth, or nil when it has none
local function ownSize(spotsFolder: Instance?): HandAim.Size2?
	local own = if spotsFolder ~= nil then spotsFolder:GetAttribute(SA.Size) else nil
	return if typeof(own) == "Vector3" then { x = own.X, z = own.Z } else nil
end

local warnedEmpty: { [string]: boolean } = {}

-- the scene's record on a frame, read once
local function build(key: string?, frame: CFrame, seat: Instance?, t: Tuning): Scene
	local self: Fields = {
		key = key,
		spotKey = {},
		spotId = {},
		frame = frame,
		rect = { cx = 0, cz = 0, hx = 0, hz = 0 },
		spots = {},
		spotConfig = {},
		standing = {},
		pickables = {},
		modelOf = {},
		pickableAt = {},
		entryOf = {},
		margin = t.EdgeMargin,
		reach = t.ArmReach,
		spotsFolder = t.SpotsFolder,
	}
	local scene = setmetatable(self, HandScene)
	scene:refresh(nil, seat, nil)
	return scene
end

function HandScene.new(key: string?, seat: Instance?, t: Tuning): Scene?
	if key == nil then
		return build(nil, CFrame.identity, seat, t) -- on foot: the world's frame
	end
	local spotsFolder = tableFolder(t.SpotsFolder, key)
	local frame = frameOf(spotsFolder, spotConfigs(spotsFolder), seat)
	if frame == nil then
		if not warnedEmpty[key] then
			warnedEmpty[key] = true
			warn("HandScene: table " .. key .. " has no spots, no extent (C1) and no seat of yours; the hand stays off")
		end
		return nil
	end
	return build(key, frame, seat, t)
end

function HandScene.toLocal(self: Scene, position: Vector3): (number, number, number)
	local p = self.frame:PointToObjectSpace(position)
	return p.X, p.Y, p.Z
end

function HandScene.toWorld(self: Scene, x: number, y: number, z: number): Vector3
	return self.frame:PointToWorldSpace(Vector3.new(x, y, z))
end

function HandScene.pickableOf(self: Scene, instance: Instance): HandTarget.Pickable?
	local node: Instance? = instance
	while node ~= nil and node ~= workspace do
		local p = self.pickableAt[node]
		if p ~= nil then
			return p
		end
		node = node.Parent
	end
	return nil
end

-- the frame again (a grill table laid after you sat gets its own Pivot), then the spots in it and the area
local function readSpots(self: Scene, key: string, seat: Instance?)
	local spotsFolder = tableFolder(self.spotsFolder, key)
	local configs = spotConfigs(spotsFolder)
	local frame = frameOf(spotsFolder, configs, seat)
	if frame ~= nil then
		self.frame = frame
	end
	for _, c in configs do
		local record = spotRecord(self.frame, c)
		if record ~= nil then
			table.insert(self.spots, record)
			self.spotConfig[record.id] = c
		end
	end
	self.rect = HandAim.area(ownSize(spotsFolder), self.spots, self.margin, self.reach)
end

-- whether a table's Spots folder may hold a spot within reach of rootAt: its extent's (HandRules.extentNear), else true
local function extentNear(tableSpots: Instance, rootAt: Vector3): boolean
	local pivot, size = tableSpots:GetAttribute(SA.Pivot), tableSpots:GetAttribute(SA.Size)
	if typeof(pivot) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return true
	end
	local d = rootAt - pivot.Position
	return HandRules.extentNear(d.X, d.Z, size.X, size.Z, E.Reach)
end

-- on foot: the spots of every table you may use within reach (HandStand.listed), each by Hand.ref(key, spotId); the keys
-- listed
local function readStandSpots(self: Scene, rootAt: Vector3?, placeKey: string?): { string }
	local keys: { string } = {}
	local r = root()
	local all = if r ~= nil then r:FindFirstChild(self.spotsFolder) else nil
	if all == nil or rootAt == nil then
		return keys
	end
	for _, tableSpots in all:GetChildren() do
		local key, attr = tableSpots.Name, tableSpots:GetAttribute(SA.Class)
		local class: string? = if type(attr) == "string" then attr else nil
		local member = key == placeKey
		if HandRules.mayUse(class, member) and extentNear(tableSpots, rootAt) then
			local listedAny = false
			for _, c in spotConfigs(tableSpots) do
				local d = ((pivotOf(c) :: CFrame).Position - rootAt).Magnitude
				local record = if HandStand.listed(class, member, d, E.Reach) then spotRecord(self.frame, c) else nil
				if record ~= nil then
					local id = Hand.ref(key, record.id)
					self.spotKey[id], self.spotId[id] = key, record.id
					record.id = id
					table.insert(self.spots, record)
					self.spotConfig[id] = c
					listedAny = true
				end
			end
			if listedAny then
				table.insert(keys, key)
			end
		end
	end
	return keys
end

-- the entries standing on key's spots (Spots.ATTR.Spot), and one on its grill's spot for each grill piece; on foot each
-- by its listed id (Hand.ref(key, spotId))
local function readStanding(self: Scene, key: string)
	local listed = self.key == nil
	for _, rootName in { E.TablesFolder, Kit.Food.Table.SettingsFolder } do
		local f = tableFolder(rootName, key)
		if f ~= nil then
			for _, entry in f:GetChildren() do
				local spotId = entry:GetAttribute(SA.Spot)
				-- a lifted entry (in a hand) no longer stands on its spot
				if type(spotId) == "string" and entry:GetAttribute(D.Attr.Held) ~= true then
					table.insert(self.standing, { spot = if listed then Hand.ref(key, spotId) else spotId })
				end
			end
		end
	end
	local grill = tableFolder(E.GrillsFolder, key)
	if grill == nil then
		return
	end
	for _, s in self.spots do
		local own = if listed then self.spotKey[s.id] == key else true
		if s.kind == Spots.KIND.Grill and own then
			-- the grill's room is its grate slots (C4): a piece stands once per slot it takes
			for _, slab in grill:GetChildren() do
				if slab:GetAttribute(Grill.ATTR.Id) ~= nil then
					local slots = slab:GetAttribute(Grill.ATTR.Slots)
					for _ = 1, if type(slots) == "number" then slots else 1 do
						table.insert(self.standing, { spot = s.id })
					end
				end
			end
		end
	end
end

-- whether an entry stands on a Plate spot naming this seat
local function onOwnPlate(self: Scene, entry: Instance, seat: Instance?): boolean
	local spotId = entry:GetAttribute(SA.Spot)
	local config = if type(spotId) == "string" then self.spotConfig[spotId] else nil
	if seat == nil or config == nil or config:GetAttribute(SA.Kind) ~= Spots.KIND.Plate then
		return false
	end
	local ref = config:FindFirstChild(SA.Seat)
	return ref ~= nil and ref:IsA(OBJECT_VALUE) and (ref :: ObjectValue).Value == seat
end

local function addPickable(
	self: Scene,
	from: Instance,
	cf: CFrame,
	size: Vector3,
	key: string,
	id: string,
	pieceId: string?
): HandTarget.Pickable
	local x, y, z = self:toLocal(cf.Position)
	local p: HandTarget.Pickable = {
		key = key,
		id = id,
		pieceId = pieceId,
		kind = nil,
		x = x,
		z = z,
		top = y + size.Y / 2,
		radius = math.max(size.X, size.Z) / 2,
		ownPlate = false,
	}
	table.insert(self.pickables, p)
	self.modelOf[p] = from
	self.pickableAt[from] = p
	return p
end

-- a table's class as the client reads it: its Spots folder's Class (a laid grill table's, an Open table's extent), else
-- nil (HandRules.mayPick counts it Assigned, as Tables does an unmarked place)
local function classOf(self: Scene, key: string): string?
	local f = tableFolder(self.spotsFolder, key)
	local class = if f ~= nil then f:GetAttribute(SA.Class) else nil
	return if type(class) == "string" then class else nil
end

-- whether the hand may take an entry lying at key: HandRules.mayPick (yours: the hand's table or your place's), within
-- Kit.Food.Eat.Reach of your root, as the server judges a Pick
local function mayTake(self: Scene, entry: Instance, key: string, rootAt: Vector3?, placeKey: string?): boolean
	if not HandRules.mayPick(key, classOf(self, key), key == self.key or key == placeKey) then
		return false
	end
	local pivot = entry:GetAttribute(D.Attr.Pivot)
	local d = if rootAt ~= nil and typeof(pivot) == "CFrame" then (pivot.Position - rootAt).Magnitude else nil
	return HandRules.reaches(d, E.Reach)
end

-- the entries' models TableDetail built, at any table: every one HandRules.mayPick lets you take, within reach
local function readEntries(self: Scene, character: Model?, seat: Instance?, placeKey: string?)
	local primary = if character ~= nil then character.PrimaryPart else nil
	local rootAt = if primary ~= nil then primary.Position else nil
	for model, entry in live.entryOf do
		local m, e = model :: Instance, entry :: Instance
		local key, id = m:GetAttribute(D.Attr.TableKey), m:GetAttribute(D.Attr.ItemId)
		local mine = character ~= nil and m:IsDescendantOf(character)
		if m:IsA(MODEL) and m.Name ~= E.HeldName and type(key) == "string" and type(id) == "string" and not mine then
			if mayTake(self, e, key, rootAt, placeKey) then
				local cf, size = (m :: Model):GetBoundingBox()
				local p = addPickable(self, m, cf, size, key, id, nil)
				-- the entry's own Hand.ITEM kind (Hand.ENTRY.Item) where the server wrote one, else its FoodKind's
				local item, foodKind = e:GetAttribute(Hand.ENTRY.Item), e:GetAttribute(D.Attr.FoodKind)
				local kind = if type(item) == "string" then item else foodKind
				p.kind = if type(kind) == "string" then Hand.itemKind(kind) else nil
				-- the plate spots are this table's (spot ids repeat across tables)
				p.ownPlate = key == self.key and onOwnPlate(self, e, seat)
				self.entryOf[p] = e
			end
		end
	end
end

-- a table's grill pieces: the hand's own table's; on foot, a listed table's within reach of rootAt
local function readGrill(self: Scene, key: string, rootAt: Vector3?)
	local grill = tableFolder(E.GrillsFolder, key)
	if grill == nil then
		return
	end
	for _, slab in grill:GetChildren() do
		local pieceId = slab:GetAttribute(Grill.ATTR.Id)
		if slab:IsA(BASE_PART) and pieceId ~= nil then
			local part = slab :: BasePart
			local d = if rootAt ~= nil then (part.Position - rootAt).Magnitude else nil
			if self.key ~= nil or HandRules.reaches(d, E.Reach) then
				addPickable(self, part, part.CFrame, part.Size, key, part.Name, tostring(pieceId))
			end
		end
	end
end

function HandScene.refresh(self: Scene, character: Model?, seat: Instance?, placeKey: string?)
	table.clear(self.spots)
	table.clear(self.spotConfig)
	table.clear(self.spotKey)
	table.clear(self.spotId)
	table.clear(self.standing)
	table.clear(self.pickables)
	table.clear(self.modelOf)
	table.clear(self.pickableAt)
	table.clear(self.entryOf)
	local primary = if character ~= nil then character.PrimaryPart else nil
	local rootAt = if primary ~= nil then primary.Position else nil
	local key = self.key
	local keys: { string } = if key ~= nil then { key } else readStandSpots(self, rootAt, placeKey)
	if key ~= nil then
		readSpots(self, key, seat)
	end
	for _, k in keys do
		readStanding(self, k)
	end
	readEntries(self, character, seat, placeKey)
	for _, k in keys do
		readGrill(self, k, rootAt)
	end
end

function HandScene.landingWorld(self: Scene, spot: Spots.Spot, at: Spots.Point): Vector3
	local config: Configuration? = self.spotConfig[spot.id]
	local pivot = if config ~= nil then pivotOf(config) else nil
	local raise = Spots.raise(spot.kind, HEIGHTS)
	if pivot == nil or (self.key ~= nil and raise == nil) then
		return self:toWorld(at.x, 0, at.z)
	end
	local y = if raise ~= nil then pivot:PointToWorldSpace(Vector3.new(0, raise, 0)).Y else pivot.Position.Y
	local flat = if self.key == nil then Vector3.new(at.x, 0, at.z) else self:toWorld(at.x, 0, at.z)
	return Vector3.new(flat.X, y, flat.Z)
end

return HandScene
