--!strict
-- A tablet place's delivered pieces at a seat with no top of 6b2's own (brief 23 answer 11; docs/detail-notes/6b/
-- interfaces.md, TabletPlace): the one call 6b2's laying makes for the pieces it found no spot for in front of the seat.
--
--   SeatServe.plan(key, seat, pieces, pending) -> placements, left. No side effects. Each placement
--     names its piece, spot and optional hand-off. Bars holds these spots until the complete tray lands.
--   SeatServe.handOver(occupant, key, entry) -> boolean after every piece is on the table.
--   SeatServe.lay(key, seat, pieces) -> laid { entry }, handed entry?, left { piece }
--     key: the seat's tablet place key (Tables.ofSeat(seat)); pieces: FoodRules.layPieces' shape, { recipe, kind?
--     (FoodModels.footprint's kind; the recipe when nil), cutKind?, count?, attrs (Kit.Food.Detail.Attr's names, with
--     FoodItem and FoodKind, Level or Fill) }. Every entry is a TableItems entry under Workspace.DalbitFood/Tables/<key>
--     (made by TableItems.table with no Centre when missing), with a Seed and its seat (TableItems.seat).
--     1. The nearest top within the diner's reach (FoodRules.seatSpots on Kit.Food.Table.SeatTop: casts straight down
--        round the seat from SeatTop.Over over the floor under it, any height Min over that floor, a low lounge table
--        included), in sight of the seat: each piece at its spot on that top's own face (seatSpots' own-face rule, so
--        never on another top at its height, such as the next lounger's side table), the biggest footprint first (a
--        plate before the drinks), each nearest the seat of what is left. A top where no piece fits is no top.
--     2. The tablet of Tables.tabletKeyOf(key, the seat, SeatTop.Reach) (the key's own, else the nearest of its place
--        with one, within reach of the seat): every other piece on its top round the tablet's foot (the Attachment's
--        height, the casts from SeatTop.Clear over it, clear of the tablet), in sight of the seat.
--     3. With no top (1), or no tablet within reach (2): the first glass of the rest (FoodRules.handFirst) is laid on
--        the floor beside the seat (its put-back place) and handed to the seat's occupant as if they picked it up: a
--        player's through Eat.handPick (the hand's pick: a tool out is put away, the glass becomes a carried Tool within
--        Kit.Food.Tools.Max, brief 37), an NPC's through Eat.pick; when the pick is refused (HANDS FULL, a full hand) it
--        stays there for them, with a warning naming the reason (once a server per occupant kind and reason, as NPC
--        rounds at the loungers repeat it).
--     4. Every piece nothing above took, with the glass of 3: on the open floor beside the seat (FoodRules.seatSpots
--        at the floor's height: nothing standing there), in sight of the seat, the biggest footprint first, each
--        nearest the seat of what is left.
--     left: the pieces with no room even on the floor, not laid.
-- The top casts skip the characters, the house NPCs, Workspace.DalbitFood (and 6b2's Kit.Bars.Folder when there), every
-- Seat, the furniture of any other seat (a Model holding a Seat whose nearest Model it is: a lounger, a sofa, a stool,
-- a booth), so a neighbour's lounger or a sofa's arm is no top, and the seat's own seat and back. Its own furniture is
-- every such Model holding the seat: its nearest Model when that holds no other Seat (a lounger, a stool, a chair) is
-- skipped whole; any other (a booth, a banquette run, a sofa, the banquette run round a chair's table: one Model for
-- several seats and their table) only by each part standing no higher than the seat's top or with its centre not in
-- front of the seat's front edge, so the table it holds is a top. The floor casts skip only the characters, the NPCs
-- and those folders. A spot is in sight of the seat when NpcWalk.sees says so (no wall or glass between, at a
-- standing body's middle height, Kit.Npc.AgentHeight / 2, over each). The casts respect CanCollide, as 6b2's own do.
-- ModuleScript at ServerScriptService.DalbitFood.SeatServe. Mirror of
-- studio/services/ServerScriptService/DalbitFood/SeatServe.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame)
local here = script.Parent
local FoodRules = require("./FoodRules")
local Tables = require("./Tables")
local Eat = require("./Eat")
local shared = ReplicatedStorage:WaitForChild("DalbitFood")
local TableItems = require(shared:WaitForChild("TableItems"))
local FoodModels = require(shared:WaitForChild("FoodModels"))

local T, E, A = Kit.Food.Table, Kit.Food.Eat, Kit.Food.Detail.Attr
local CFG = T.SeatTop
-- ServerScriptService, which holds DalbitFood
type NpcWalkT = typeof(require(game.ServerScriptService.DalbitNpcs.NpcWalk))
local NpcWalk = require(here.Parent:WaitForChild(CFG.Sight.Folder):WaitForChild(CFG.Sight.Module)) :: NpcWalkT

local SeatServe = {}

type Part = BasePart
type Skip = { Instance }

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

-- how many Seats have a Model as their nearest Model: a seat's furniture has one or more
local seatCounts: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local function seatsOf(m: Model): number
	if seatCounts[m] == nil then
		local n = 0
		for _, d in m:GetDescendants() do
			if d:IsA("Seat") and modelOf(d) == m then
				n += 1
			end
		end
		seatCounts[m] = n
	end
	return seatCounts[m]
end

-- the top of a part's world bounding box
local function topOf(part: Part): number
	local c, s = part.CFrame, part.Size
	return c.Position.Y
		+ (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2
end

-- what every cast skips: the food and the bars' folders, the characters and the house NPCs
local function bodies(): Skip
	local skip: Skip = { workspace:FindFirstChild(E.WorkspaceFolder) :: Instance }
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
	return skip
end

-- a plate point and height in the world, through the building frame (the seat's plate terms are the frame's: a seat
-- off the Building, the jeongja's, goes to the plate and back the same way, so its points land where they were)
local function world(x: number, y: number, z: number): Vector3
	return BuildingFrame.toWorld(Kit.Building, x, y, z)
end

-- a cast straight down from fromZ to toZ (plate z) at a plate point: the hit's height (plate z), or nil; a part met that
-- passes(part) says is no hit is skipped for the rest of this lay
local function caster(skip: Skip, passes: (Part) -> boolean)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = skip
	return function(x: number, y: number, fromZ: number, toZ: number): number?
		local from = world(x, y, fromZ)
		local down = Vector3.new(0, -(fromZ - toZ), 0)
		while true do
			local hit = workspace:Raycast(from, down, params)
			if not hit then
				return nil
			end
			if not passes(hit.Instance) then
				return hit.Position.Y - Kit.Building.y0
			end
			table.insert(skip, hit.Instance)
			params.FilterDescendantsInstances = skip
		end
	end
end

-- the top casts for one lay at seat (the header's skips)
local function topCaster(seat: Seat)
	local skip = bodies()
	local own = modelOf(seat)
	if not own or seatsOf(own) == 1 then
		table.insert(skip, own or seat)
	end
	local seatTop = topOf(seat)
	return caster(skip, function(part)
		if part:IsA("Seat") then
			return true
		end
		local m = modelOf(part)
		if not m or seatsOf(m) == 0 then
			return false
		elseif not seat:IsDescendantOf(m) then
			return true -- another seat's furniture
		end
		-- the seat's own furniture with others' seats and their table: only its seat and back are passed
		return topOf(part) <= seatTop + CFG.Tol or -seat.CFrame:PointToObjectSpace(part.Position).Z <= seat.Size.Z / 2
	end)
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

local function radii(pieces: { any }): { number }
	local out = {}
	for i, piece in pieces do
		out[i] = FoodModels.footprint(piece.kind or piece.recipe, piece.cutKind, piece.count)
	end
	return out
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

-- the kinds of occupant a glass is handed to, the hand-off warning's first key
local OCCUPANT = table.freeze({ Player = "Player", Npc = "Npc" })

-- the hand-off warnings said so far, by occupant kind and reason: SeatServe's own once-a-server log
local handWarned: { [string]: boolean } = {}
local function warnHand(kind: string, reason: string, message: string)
	local k = kind .. "/" .. reason
	if handWarned[k] ~= true then
		handWarned[k] = true
		warn("SeatServe: " .. message .. " (said once a server for a " .. kind .. " and this reason)")
	end
end

-- the glass laid at entry to the occupant's hand (the header's 3): true when it is in their hand
function SeatServe.handOver(occupant: Instance, key: string, entry: Instance): boolean
	local kind = if Players:GetPlayerFromCharacter(occupant) ~= nil then OCCUPANT.Player else OCCUPANT.Npc
	local ok, picked, why = pcall(function(): (boolean, string?)
		if kind == OCCUPANT.Player then
			return Eat.handPick(occupant, key, entry.Name)
		end
		return Eat.pick(occupant, entry)
	end)
	local stays = "the glass for " .. occupant.Name .. " stays beside the seat, its pick "
	if not ok then
		local err = tostring(picked)
		warnHand(kind, err, stays .. "failed: " .. err)
		return false
	elseif picked ~= true then
		local reason = tostring(why)
		warnHand(kind, reason, stays .. "was refused: " .. reason)
		return false
	end
	return true
end

type Placement = { piece: any, spot: any, hand: boolean }
function SeatServe.plan(key: string, seat: Seat, pieces: { any }, pending: { any }): ({ Placement }, { any })
	local laid: { Placement }, left = {}, {}
	if #pieces == 0 then
		return laid, left
	end
	local function taken(x: number, y: number): { any }
		local used = takenNear(x, y)
		table.move(pending, 1, #pending, #used + 1, used)
		for _, placement in laid do
			local spot = placement.spot
			table.insert(used, { x = spot.x, y = spot.y, r = radii({ placement.piece })[1] })
		end
		return used
	end
	local cast = topCaster(seat)
	local cf = seat.CFrame
	local sx, sy, sz = TableItems.planPoint(cf.Position, Kit.Building)
	local floor = cast(sx, sy, sz, sz - CFG.Reach) or (sz - seat.Size.Y / 2)
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	look = if look.Magnitude > 0 then look.Unit else Vector3.zAxis
	local lx, ly = TableItems.planDirection(look, Kit.Building)
	local s = { x = sx, y = sy, floor = floor, lx = lx, ly = ly }
	-- a cast's height where the seat sees it, else nil
	local sight = table.clone(Kit.Npc)
	sight.FloorExclude = bodies()
	local function seen(
		c: (number, number, number, number) -> number?,
		fromZ: number,
		toZ: number
	): (number, number) -> number?
		return function(x, y)
			local z = c(x, y, fromZ, toZ)
			if z and NpcWalk.sees(seat, world(x, y, z), sight) then
				return z
			end
			return nil
		end
	end
	-- 1. the nearest top in reach
	local spots, top = FoodRules.seatSpots(s, radii(pieces), seen(cast, floor + CFG.Over, floor), taken(sx, sy), CFG)
	local rest = {}
	for i, piece in pieces do
		local at = spots[i]
		if at then
			table.insert(laid, { piece = piece, spot = at, hand = false })
		else
			table.insert(rest, piece)
		end
	end
	if #rest == 0 then
		return laid, left
	end
	-- 2. the tablet in reach; 3. else, or with no top, the first glass to the hand
	local tabletKey = Tables.tabletKeyOf(key, cf.Position, CFG.Reach)
	local anchor = tabletKey and Tables.anchorOf(tabletKey)
	local hand = if top == nil or not anchor then FoodRules.handFirst(rest, A) else nil
	local onFloor = {}
	if hand then
		table.insert(onFloor, table.remove(rest, hand))
	end
	if anchor then
		local acf = anchor.WorldCFrame
		local ax, ay, az = TableItems.planOf(acf)
		local occupied = taken(ax, ay)
		table.insert(occupied, { x = ax, y = ay, r = Kit.Food.Models.Tablet.W / 2 })
		local alx, aly = TableItems.planDirection(acf.LookVector, Kit.Building)
		local tspots = FoodRules.seatSpots(
			{ x = ax, y = ay, floor = az - CFG.Min, lx = alx, ly = aly },
			radii(rest),
			seen(topCaster(seat), az + CFG.Clear, az - CFG.Min),
			occupied,
			CFG,
			az
		)
		for i, piece in rest do
			local at = tspots[i]
			if at then
				table.insert(laid, { piece = piece, spot = at, hand = false })
			else
				table.insert(onFloor, piece)
			end
		end
	else
		table.move(rest, 1, #rest, #onFloor + 1, onFloor)
	end
	if #onFloor == 0 then
		return laid, left
	end
	-- 4. the open floor beside the seat: every part met there is a hit, so the seat and its furniture are no room
	local open = caster(bodies(), function()
		return false
	end)
	local fspots =
		FoodRules.seatSpots(s, radii(onFloor), seen(open, floor + CFG.Over, floor - CFG.Min), taken(sx, sy), CFG, floor)
	for i, piece in onFloor do
		local at = fspots[i]
		if at ~= nil then
			table.insert(laid, { piece = piece, spot = at, hand = hand ~= nil and i == 1 })
		else
			table.insert(left, piece)
		end
	end
	return laid, left
end

function SeatServe.lay(key: string, seat: Seat, pieces: { any }): ({ Instance }, Instance?, { any })
	local placements, left = SeatServe.plan(key, seat, pieces, {})
	local root = tablesRoot()
	local folder = root:FindFirstChild(key) or TableItems.table(root, key, nil)
	local handed, laid = nil, {}
	local occupant = seat.Occupant and seat.Occupant.Parent
	for _, placement in placements do
		local at = placement.spot
		local entry = add(folder, seat, placement.piece, at.x, at.y, at.z, at.yaw)
		table.insert(laid, entry)
		if placement.hand and occupant ~= nil and SeatServe.handOver(occupant, key, entry) then
			handed = entry
		end
	end
	return laid, handed, left
end

return SeatServe
