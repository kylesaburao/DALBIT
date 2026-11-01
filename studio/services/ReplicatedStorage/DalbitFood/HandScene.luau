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
--
--   HandScene.keyFor(root, seat, t) -> key?
--   HandScene.new(key, seat, t) -> Scene?    nil when the table has no spots, no extent and you have no seat (a warning
--                                            names it)
--   scene:refresh(character, seat, placeKey) the frame, pickables, standing entries and spots again (at ScanRate, and
--                                            on a click); placeKey: your Dine place's table (Kit.Food.Place.KeyAttribute)
--   Pickables: the hand's own table's grill pieces, and the entries at any table HandRules.mayPick lets you take (the
-- user, 2026-11-01: everything except items not part of your table group; yours are the hand's table and your place's),
-- within Kit.Food.Eat.Reach of your root as the server holds a Pick (HandRules.reaches); each carries its own table's
-- key, so its Pick names it.
--   scene:toLocal(position) -> x, y, z       a world point in the table's frame
--   scene:toWorld(x, y, z) -> Vector3
--   scene:pickableOf(instance) -> Pickable?  the pickable a part belongs to (a ray's hit), by its nearest read ancestor
--   scene fields: key, frame, rect, spots { Spots.Spot }, spotConfig [spotId] = Configuration, standing, pickables,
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
local Grill = require("./Grill")
local TableDetail = require("./TableDetail")
-- the clients' copy of Kit (ReplicatedStorage.DalbitShared.Kit; the names are PlaceNames' Shared and Kit)
local SHARED = table.freeze({ Folder = "DalbitShared", Kit = "Kit" })
type Kit = typeof(require(ReplicatedStorage.DalbitShared.Kit)) -- a type only, never run
local Kit = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.Kit)) :: Kit

local E, D = Kit.Food.Eat, Kit.Food.Detail
local SA = Spots.ATTR
local live = TableDetail.live

local HandScene = {}
HandScene.__index = HandScene

export type Tuning = { SpotsFolder: string, EdgeMargin: number, ArmReach: number }

type Fields = {
	key: string,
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

function HandScene.new(key: string, seat: Instance?, t: Tuning): Scene?
	local spotsFolder = tableFolder(t.SpotsFolder, key)
	local frame = frameOf(spotsFolder, spotConfigs(spotsFolder), seat)
	if frame == nil then
		if not warnedEmpty[key] then
			warnedEmpty[key] = true
			warn("HandScene: table " .. key .. " has no spots, no extent (C1) and no seat of yours; the hand stays off")
		end
		return nil
	end
	local self: Fields = {
		key = key,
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
local function readSpots(self: Scene, seat: Instance?)
	table.clear(self.spots)
	table.clear(self.spotConfig)
	local spotsFolder = tableFolder(self.spotsFolder, self.key)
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

-- the entries standing on spots (Spots.ATTR.Spot), and one on the grill's spot for each grill piece
local function readStanding(self: Scene)
	table.clear(self.standing)
	for _, rootName in { E.TablesFolder, Kit.Food.Table.SettingsFolder } do
		local f = tableFolder(rootName, self.key)
		if f ~= nil then
			for _, entry in f:GetChildren() do
				local spotId = entry:GetAttribute(SA.Spot)
				-- a lifted entry (in a hand) no longer stands on its spot
				if type(spotId) == "string" and entry:GetAttribute(D.Attr.Held) ~= true then
					table.insert(self.standing, { spot = spotId })
				end
			end
		end
	end
	local grill = tableFolder(E.GrillsFolder, self.key)
	if grill == nil then
		return
	end
	for _, s in self.spots do
		if s.kind == Spots.KIND.Grill then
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

-- the hand's own table's grill pieces
local function readGrill(self: Scene)
	local grill = tableFolder(E.GrillsFolder, self.key)
	if grill == nil then
		return
	end
	for _, slab in grill:GetChildren() do
		local pieceId = slab:GetAttribute(Grill.ATTR.Id)
		if slab:IsA(BASE_PART) and pieceId ~= nil then
			local part = slab :: BasePart
			addPickable(self, part, part.CFrame, part.Size, self.key, part.Name, tostring(pieceId))
		end
	end
end

function HandScene.refresh(self: Scene, character: Model?, seat: Instance?, placeKey: string?)
	readSpots(self, seat)
	readStanding(self)
	table.clear(self.pickables)
	table.clear(self.modelOf)
	table.clear(self.pickableAt)
	table.clear(self.entryOf)
	readEntries(self, character, seat, placeKey)
	readGrill(self)
end

return HandScene
