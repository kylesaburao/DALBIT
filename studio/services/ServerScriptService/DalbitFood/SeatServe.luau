-- A tablet place's delivered pieces at a seat with no top of 6b2's own (brief 23 answer 11; docs/detail-notes/6b/
-- interfaces.md, TabletPlace): the one call 6b2's laying makes for the pieces it found no spot for in front of the seat.
--
--   SeatServe.lay(key, seat, pieces) -> laid { entry }, handed entry?, left { piece }
--     key: the seat's tablet place key (Tables.ofSeat(seat)); pieces: FoodRules.layPieces' shape, { recipe, kind?
--     (FoodModels.footprint's kind; the recipe when nil), cutKind?, count?, attrs (Kit.Food.Detail.Attr's names, with
--     FoodItem and FoodKind, Level or Fill) }. Every entry is a TableItems entry under Workspace.DalbitFood/Tables/<key>
--     (made by TableItems.table with no Centre when missing), with a Seed and its seat (TableItems.seat).
--     1. The nearest top within the diner's reach (FoodRules.seatSpots on Kit.Food.Table.SeatTop: casts straight down
--        round the seat, any height Min over the floor under the seat, a low lounge table included): each piece at its
--        spot there.
--     2. No top within reach (a lounger): the first glass (FoodRules.handFirst) is laid on the floor beside the seat (its
--        put-back place, within reach) and handed to the seat's occupant through Eat.pick, as if they picked it up; when
--        the pick is refused (a full hand) it stays there for them.
--     3. Every other piece with no spot: at the tablet of Tables.tabletKeyOf(key) (the key's own, else another key of
--        the same place with one), on its top round the tablet's foot (the Attachment's height, clear of the tablet).
--     left: the pieces nowhere could take (no top and no tablet of that place, or no room), not laid.
-- The casts skip the characters, the house NPCs, Workspace.DalbitFood (and 6b2's Kit.Bars.Folder when there), every
-- Seat, and the furniture of any seat (a Model holding a Seat whose nearest Model it is: a lounger, a sofa, a stool), so
-- a neighbour's lounger or a sofa's arm is no top; they respect CanCollide, as 6b2's own casts do.
-- ModuleScript at ServerScriptService.DalbitFood.SeatServe. Mirror of
-- studio/services/ServerScriptService/DalbitFood/SeatServe.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local here = script.Parent
local FoodRules = require(here:WaitForChild("FoodRules"))
local Tables = require(here:WaitForChild("Tables"))
local Eat = require(here:WaitForChild("Eat"))
local shared = ReplicatedStorage:WaitForChild("DalbitFood")
local TableItems = require(shared:WaitForChild("TableItems"))
local FoodModels = require(shared:WaitForChild("FoodModels"))

local T, E, A = Kit.Food.Table, Kit.Food.Eat, Kit.Food.Detail.Attr
local CFG = T.SeatTop

local SeatServe = {}

local function tablesRoot(): Instance
	return workspace:WaitForChild(E.WorkspaceFolder):WaitForChild(E.TablesFolder)
end

-- the Model a part belongs to, nearest first
local function modelOf(inst: Instance): Model?
	local node = inst.Parent
	while node and node ~= workspace do
		if node:IsA("Model") then
			return node
		end
		node = node.Parent
	end
	return nil
end

-- whether a Model is a seat's furniture: it holds a Seat whose nearest Model it is
local furniture: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function isFurniture(m: Model): boolean
	if furniture[m] == nil then
		local yes = false
		for _, d in m:GetDescendants() do
			if d:IsA("Seat") and modelOf(d) == m then
				yes = true
				break
			end
		end
		furniture[m] = yes
	end
	return furniture[m]
end

-- a cast for one lay: straight down from `from` height (world Y), skipping what the header says; the hit's height over
-- Kit.Y0 (plan z), or nil
local function caster(seat: Seat)
	local skip: { Instance } = { workspace:FindFirstChild(E.WorkspaceFolder) :: Instance }
	local bars = Kit.Bars and workspace:FindFirstChild(Kit.Bars.Folder)
	if bars then
		table.insert(skip, bars)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, npc in CollectionService:GetTagged(Kit.Npc.Tag) do
		table.insert(skip, npc)
	end
	local own = modelOf(seat)
	table.insert(skip, own or seat)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = skip
	-- each rejected Seat or furniture joins the skip list for the rest of this lay
	return function(x: number, y: number, fromZ: number, toZ: number): number?
		local from = Kit.world(x, y, fromZ)
		local down = Vector3.new(0, -(fromZ - toZ), 0)
		while true do
			local hit = workspace:Raycast(from, down, params)
			if not hit then
				return nil
			end
			local part = hit.Instance
			local m = modelOf(part)
			if part:IsA("Seat") then
				table.insert(skip, part)
			elseif m and isFurniture(m) then
				table.insert(skip, m)
			else
				return hit.Position.Y - Kit.Y0
			end
			params.FilterDescendantsInstances = skip
		end
	end
end

-- what already stands round a point as taken room ({ x, y, r }): every entry under Tables' folders within reach of it
local function takenNear(x: number, y: number): { any }
	local out = {}
	for _, folder in tablesRoot():GetChildren() do
		for _, entry in TableItems.entries(folder) do
			local at = entry:GetAttribute(A.Pivot)
			if typeof(at) == "CFrame" then
				local ex, ey = TableItems.planOf(at)
				if (ex - x) ^ 2 + (ey - y) ^ 2 <= (CFG.Reach + CFG.Step) ^ 2 then
					local ok, r = pcall(FoodModels.footprint, entry:GetAttribute(A.Recipe))
					table.insert(out, { x = ex, y = ey, r = if ok then r else 0 })
				end
			end
		end
	end
	return out
end

local function radiusOf(piece): number
	return FoodModels.footprint(piece.kind or piece.recipe, piece.cutKind, piece.count)
end

local function add(folder: Instance, seat: Seat, piece, x: number, y: number, z: number, yaw: number): Instance
	local attrs = { [A.Seed] = math.random(1, 1e6) }
	for k, v in piece.attrs do
		attrs[k] = v
	end
	local entry = TableItems.add(folder, piece.recipe, TableItems.pivot(x, y, z, yaw), attrs)
	TableItems.seat(entry, seat)
	return entry
end

function SeatServe.lay(key: string, seat: Seat, pieces: { any }): ({ Instance }, Instance?, { any })
	local laid, left = {}, {}
	if #pieces == 0 then
		return laid, nil, left
	end
	local root = tablesRoot()
	local folder = root:FindFirstChild(key) or TableItems.table(root, key, nil)
	local cast = caster(seat)
	local cf = seat.CFrame
	local sx, sy, sz = cf.Position.X, -cf.Position.Z, cf.Position.Y - Kit.Y0
	local seatTop = sz + seat.Size.Y / 2
	local floor = cast(sx, sy, sz, sz - CFG.Reach) or (sz - seat.Size.Y / 2)
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	look = if look.Magnitude > 0 then look.Unit else Vector3.zAxis
	local s = { x = sx, y = sy, floor = floor, lx = look.X, ly = -look.Z }
	local radii = {}
	for i, piece in pieces do
		radii[i] = radiusOf(piece)
	end
	local spots, top = FoodRules.seatSpots(s, radii, function(x, y)
		return cast(x, y, seatTop + CFG.Over, floor)
	end, takenNear(sx, sy), CFG)
	local rest = {}
	local hand = if top == nil then FoodRules.handFirst(pieces, A) else nil
	for i, piece in pieces do
		local at = spots[i]
		if at then
			table.insert(laid, add(folder, seat, piece, at.x, at.y, at.z, at.yaw))
		elseif i ~= hand then
			table.insert(rest, piece)
		end
	end
	local handed = nil
	if hand then
		-- on the floor beside the seat, off its right side by its half width and the glass's footprint
		local right = cf.RightVector
		local off = seat.Size.X / 2 + radii[hand]
		local entry = add(folder, seat, pieces[hand], sx + right.X * off, sy - right.Z * off, floor,
			math.deg(math.atan2(-look.X, -look.Z)))
		table.insert(laid, entry)
		local occupant = seat.Occupant and seat.Occupant.Parent
		if occupant then
			local ok, picked = pcall(Eat.pick, occupant, entry)
			handed = if ok and picked then entry else nil
		end
	end
	if #rest == 0 then
		return laid, handed, left
	end
	local tabletKey = Tables.tabletKeyOf(key)
	local anchor = tabletKey and Tables.anchorOf(tabletKey)
	if not anchor then
		return laid, handed, rest
	end
	local acf = anchor.WorldCFrame
	local ax, ay, az = TableItems.planOf(acf)
	local taken = takenNear(ax, ay)
	table.insert(taken, { x = ax, y = ay, r = Kit.Food.Models.Tablet.W / 2 })
	local restRadii = {}
	for i, piece in rest do
		restRadii[i] = radiusOf(piece)
	end
	local tcast = caster(seat)
	local tspots = FoodRules.seatSpots({ x = ax, y = ay, floor = az - CFG.Min, lx = acf.LookVector.X,
		ly = -acf.LookVector.Z }, restRadii, function(x, y)
		return tcast(x, y, az + CFG.Over, az - CFG.Min)
	end, taken, CFG, az)
	for i, piece in rest do
		local at = tspots[i]
		if at then
			table.insert(laid, add(folder, seat, piece, at.x, at.y, at.z, at.yaw))
		else
			table.insert(left, piece)
		end
	end
	return laid, handed, left
end

return SeatServe
