--!strict
-- HandScene: one table as the hand sees it, read from the place (phase 6b3-A; contract C1). Thin Roblox glue: it reads
-- the spots under Workspace.DalbitFood/Spots/<key> (Spots.ATTR), the entries under Tables/<key> and Settings/<key>, the
-- grill pieces under Grills/<key> and the models TableDetail built for them, and turns them into the plain records the
-- pure helpers take, in the table's frame (the surface's axes, y up from its top: HandAim's).
--   The frame and area: the Spots/<key> folder's own Pivot and Size where it has them; otherwise the first spot's
-- turn, at the spots' centre and lowest top, over the union of their footprints, EdgeMargin wider.
--   The key the hand is on: the table whose spot names your seat (Spots.ATTR.Seat), else the table nearest your root.
--
--   HandScene.keyFor(root, seat, t) -> key?
--   HandScene.new(key, t) -> Scene?          nil when the table has no spots (a warning names it)
--   scene:refresh(character, seat)           pickables, standing entries and spots again (at ScanRate, and on a click)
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

export type Tuning = { SpotsFolder: string, EdgeMargin: number }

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

local function spotConfigs(spotsFolder: Instance): { Configuration }
	local out = {}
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

-- the frame from the folder's own Pivot, else the first spot's turn (flattened to yaw) at the spots' centre and lowest
local function frameOf(spotsFolder: Instance, configs: { Configuration }): CFrame
	local own = spotsFolder:GetAttribute(SA.Pivot)
	if typeof(own) == "CFrame" then
		return own
	end
	local sum, low = Vector3.zero, math.huge
	for _, c in configs do
		local p = pivotOf(c) :: CFrame
		sum += p.Position
		low = math.min(low, p.Position.Y)
	end
	local first = pivotOf(configs[1]) :: CFrame
	local across = Vector3.new(first.XVector.X, 0, first.XVector.Z)
	if across.Magnitude < 1e-6 then
		across = Vector3.xAxis
	end
	local centre = sum / #configs
	return CFrame.fromMatrix(Vector3.new(centre.X, low, centre.Z), across.Unit, Vector3.yAxis)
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

local function rectOf(spotsFolder: Instance, spots: { Spots.Spot }, margin: number): HandAim.Rect
	local own = spotsFolder:GetAttribute(SA.Size)
	if typeof(own) == "Vector3" then
		return { cx = 0, cz = 0, hx = own.X / 2 + margin, hz = own.Z / 2 + margin }
	end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, s in spots do
		x0, x1 = math.min(x0, s.centre.x - s.size.x / 2), math.max(x1, s.centre.x + s.size.x / 2)
		z0, z1 = math.min(z0, s.centre.z - s.size.z / 2), math.max(z1, s.centre.z + s.size.z / 2)
	end
	return { cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, hx = (x1 - x0) / 2 + margin, hz = (z1 - z0) / 2 + margin }
end

local warnedEmpty: { [string]: boolean } = {}

function HandScene.new(key: string, t: Tuning): Scene?
	local spotsFolder = tableFolder(t.SpotsFolder, key)
	local configs = if spotsFolder ~= nil then spotConfigs(spotsFolder) else {}
	if spotsFolder == nil or #configs == 0 then
		if not warnedEmpty[key] then
			warnedEmpty[key] = true
			warn("HandScene: table " .. key .. " has no spots (C1); the hand stays off there")
		end
		return nil
	end
	local self: Fields = {
		key = key,
		frame = frameOf(spotsFolder, configs),
		rect = { cx = 0, cz = 0, hx = 0, hz = 0 },
		spots = {},
		spotConfig = {},
		standing = {},
		pickables = {},
		modelOf = {},
		pickableAt = {},
		entryOf = {},
		margin = t.EdgeMargin,
		spotsFolder = t.SpotsFolder,
	}
	local scene = setmetatable(self, HandScene)
	scene:refresh(nil, nil)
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

local function readSpots(self: Scene)
	table.clear(self.spots)
	table.clear(self.spotConfig)
	local spotsFolder = tableFolder(self.spotsFolder, self.key)
	if spotsFolder == nil then
		return
	end
	for _, c in spotConfigs(spotsFolder) do
		local record = spotRecord(self.frame, c)
		if record ~= nil then
			table.insert(self.spots, record)
			self.spotConfig[record.id] = c
		end
	end
	self.rect = rectOf(spotsFolder, self.spots, self.margin)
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

local function addPickable(self: Scene, from: Instance, cf: CFrame, size: Vector3, id: string, pieceId: string?)
	local x, y, z = self:toLocal(cf.Position)
	local p: HandTarget.Pickable = {
		key = self.key,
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

local function readPickables(self: Scene, character: Model?, seat: Instance?)
	table.clear(self.pickables)
	table.clear(self.modelOf)
	table.clear(self.pickableAt)
	table.clear(self.entryOf)
	for model, entry in live.entryOf do
		local m = model :: Instance
		if m:IsA(MODEL) and m.Name ~= E.HeldName and m:GetAttribute(D.Attr.TableKey) == self.key then
			local id = m:GetAttribute(D.Attr.ItemId)
			if type(id) == "string" and (character == nil or not m:IsDescendantOf(character)) then
				local cf, size = (m :: Model):GetBoundingBox()
				local p = addPickable(self, m, cf, size, id, nil)
				-- the entry's own Hand.ITEM kind (Hand.ENTRY.Item) where the server wrote one, else its FoodKind's
				local e = entry :: Instance
				local item, foodKind = e:GetAttribute(Hand.ENTRY.Item), e:GetAttribute(D.Attr.FoodKind)
				local kind = if type(item) == "string" then item else foodKind
				p.kind = if type(kind) == "string" then Hand.itemKind(kind) else nil
				p.ownPlate = onOwnPlate(self, entry :: Instance, seat)
				self.entryOf[p] = entry :: Instance
			end
		end
	end
	local grill = tableFolder(E.GrillsFolder, self.key)
	if grill == nil then
		return
	end
	for _, slab in grill:GetChildren() do
		local pieceId = slab:GetAttribute(Grill.ATTR.Id)
		if slab:IsA(BASE_PART) and pieceId ~= nil then
			local part = slab :: BasePart
			addPickable(self, part, part.CFrame, part.Size, part.Name, tostring(pieceId))
		end
	end
end

function HandScene.refresh(self: Scene, character: Model?, seat: Instance?)
	readSpots(self)
	readStanding(self)
	readPickables(self, character, seat)
end

return HandScene
