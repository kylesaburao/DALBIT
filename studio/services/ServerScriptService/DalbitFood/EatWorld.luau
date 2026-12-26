--!strict
-- The game's world for Eat's acts (part of Eat; phase 6b1, brief 31 B0): the Roblox side of Eat.core's world of
-- functions, minus the held model (EatHeldModel adds that). What lies on a table is TableItems entries under
-- Workspace.<Eat.WorkspaceFolder>/<TablesFolder>/<GrillKey> and <Table.SettingsFolder>/<GrillKey>; an entry's place is
-- its Pivot.
--
--   EatWorld.new(m) -> world   m: { V (Kit.Food.Eat), A (Kit.Food.Detail.Attr), Kit, Tables, FoodModels, Grill,
--       TableItems, TableDetail }; world has now, spawn, alive, isPlayer, seatKey, tableOf, kindOf, distance, level,
--       setLevel, fill, item, recipeOf, setHeld, setSipAt, play, seats, occupant, glassFor, bottleFor, near and
--       seatInfo; tableOf and distance read holderOf, which EatHeldModel adds; world.gesture is Toast.gesture, set by
--       Eat.connect; setHeld also tells world.pairIn (Eat.connect's, PairInHand's) whether the held kind rides on chopsticks
-- Values: Kit.Food.Eat (WorkspaceFolder, TablesFolder, Piece, Reach, the held attributes, Anims), Kit.Food.Table
-- .SettingsFolder, Kit.Food.Detail.Attr, Kit.Npc.Anim and Kit.Npc.Tag.
local EatNames = require("./EatNames")
local PairInHand = require("./PairInHand")

local KIND, RIG = EatNames.KIND, EatNames.RIG

-- the world's values, as Eat.core's modules name them (EatHold.Diner, EatHold.Entry): Instances, typed as any so the
-- offline luau-analyze, which has no Roblox type definitions, reports only real problems
type Diner = any -- a character Model
type Entry = any -- a TableItems entry (or a held model)
type Inst = any -- any other Instance (a part, a folder, a Humanoid)
type SeatRef = any -- a Seat

local EatWorld = {}

function EatWorld.new(m: any): any
	local V, A, Kit, Tables, Grill, TableItems = m.V, m.A, m.Kit, m.Tables, m.Grill, m.TableItems
	local Players = game:GetService("Players")
	local CollectionService = game:GetService("CollectionService")

	local world: any = {}

	local function root(char: Diner?): Inst?
		if char == nil then
			return nil
		end
		return char.PrimaryPart or char:FindFirstChild(RIG.Root)
	end
	local function humanoid(char: Diner?): Inst?
		if char == nil then
			return nil
		end
		return char:FindFirstChildOfClass(RIG.Humanoid)
	end
	local function foodFolder(name: string): Inst?
		local f = workspace:FindFirstChild(V.WorkspaceFolder)
		return if f ~= nil then f:FindFirstChild(name) else nil
	end
	-- the table roots entries lie under: the delivered food's and the live setting's
	local function roots(): { Inst }
		local out = {}
		for _, name in { V.TablesFolder, Kit.Food.Table.SettingsFolder } do
			local f = foodFolder(name)
			if f ~= nil then
				table.insert(out, f)
			end
		end
		return out
	end

	function world.now(): number
		return workspace:GetServerTimeNow()
	end
	world.spawn = task.spawn
	function world.alive(char: Diner): boolean
		local h = humanoid(char)
		return h ~= nil and h.Health > 0 and char.Parent ~= nil
	end
	function world.isPlayer(char: Diner): boolean
		return Players:GetPlayerFromCharacter(char) ~= nil
	end
	function world.seatKey(char: Diner): string?
		local h = humanoid(char)
		local seat = if h ~= nil then h.SeatPart else nil
		return if seat ~= nil then Tables.ofSeat(seat) else nil
	end
	-- the grill an entry belongs to: its holder's table, or the <GrillKey> folder it lies in
	function world.tableOf(entry: Entry): string?
		local holder = world.holderOf(entry)
		if holder ~= nil then
			return world.seatKey(holder)
		end
		local f = entry.Parent
		if f ~= nil and table.find(roots(), f.Parent) ~= nil then
			return f.Name
		end
		return nil
	end
	-- a Grill-encoded piece is a piece whatever else it carries: taken (Frozen), it is eaten; on the grill, the Grill
	-- remote's
	function world.kindOf(entry: Entry): string?
		if entry:GetAttribute(Grill.ATTR.Id) ~= nil then
			return if entry:GetAttribute(Grill.ATTR.Frozen) == true then V.Piece else nil
		end
		return entry:GetAttribute(A.FoodKind)
	end
	-- an entry's place: its holder's while held, else its Pivot
	local function placeOf(entry: Entry)
		local holder = world.holderOf(entry)
		if holder ~= nil then
			local r = root(holder)
			return if r ~= nil then r.Position else nil
		end
		local pivot = entry:GetAttribute(A.Pivot)
		return if typeof(pivot) == "CFrame" then pivot.Position else nil
	end
	function world.distance(char: Diner, entry: Entry): number?
		local r, at = root(char), placeOf(entry)
		return if r ~= nil and at ~= nil then (r.Position - at).Magnitude else nil
	end
	function world.level(entry: Entry): string?
		return entry:GetAttribute(A.Level)
	end
	function world.setLevel(entry: Entry, level: string)
		TableItems.set(entry, { [A.Level] = level })
	end
	function world.fill(model: Entry): number
		return model:GetAttribute(A.Fill) or 1
	end
	function world.item(entry: Entry): string?
		return entry:GetAttribute(A.FoodItem) or entry:GetAttribute(Grill.ATTR.Cut)
	end
	function world.recipeOf(entry: Entry): string?
		return entry:GetAttribute(A.Recipe)
	end
	function world.setHeld(char: Diner, item: string?, kind: string?)
		char:SetAttribute(V.HeldItemAttribute, item)
		char:SetAttribute(V.HeldKindAttribute, kind)
		local pairIn = world.pairIn
		if pairIn ~= nil then
			pairIn(char, PairInHand.SOURCE.Load, PairInHand.loadOnPair(kind))
		end
	end
	function world.setSipAt(char: Diner, t: number, source: Entry)
		local player = Players:GetPlayerFromCharacter(char)
		if player ~= nil and world.bite ~= nil then
			world.bite(player, source)
		end
		char:SetAttribute(V.SipAtAttribute, t)
	end
	function world.play(char: Diner, act: string)
		local id = Kit.Npc.Anim[V.Anims[act]]
		if id ~= nil and id ~= 0 then
			world.gesture(char, id)
		end
	end
	function world.seats(key: string): { SeatRef }
		return Tables.seatsOf(key) or {}
	end
	function world.occupant(seat: SeatRef): Entry?
		local h = seat.Occupant
		return if h ~= nil then h.Parent else nil
	end
	-- the entries of a kind lying free on the table (the delivered food and the live setting's), within Reach of the
	-- character; the best by `best` (default: the nearest)
	local function nearest(key: string, char: Diner, kind: string, best: ((Entry) -> number)?): Entry?
		local r = root(char)
		if r == nil then
			return nil
		end
		local pick, score = nil, math.huge
		for _, rootFolder in roots() do
			for _, entry in TableItems.entries(rootFolder:FindFirstChild(key)) do
				local at = entry:GetAttribute(A.Pivot)
				if
					entry:GetAttribute(A.FoodKind) == kind
					and entry:GetAttribute(A.Held) ~= true
					and typeof(at) == "CFrame"
				then
					local dist = (at.Position - r.Position).Magnitude
					local s = if best ~= nil then best(entry) else dist
					if dist <= V.Reach and s < score then
						pick, score = entry, s
					end
				end
			end
		end
		return pick
	end
	function world.glassFor(key: string, char: Diner): Entry?
		return nearest(key, char, KIND.Glass)
	end
	function world.bottleFor(key: string, char: Diner): Entry?
		return nearest(key, char, KIND.Bottle, function(b)
			return -world.fill(b)
		end)
	end
	function world.near(char: Diner, radius: number): { Diner }
		local out = {}
		local r = root(char)
		if r == nil then
			return out
		end
		local function consider(c: Diner)
			local cr = root(c)
			if cr ~= nil and (cr.Position - r.Position).Magnitude <= radius then
				table.insert(out, c)
			end
		end
		for _, p in Players:GetPlayers() do
			if p.Character ~= nil then
				consider(p.Character)
			end
		end
		for _, npc in CollectionService:GetTagged(Kit.Npc.Tag) do
			consider(npc)
		end
		return out
	end
	function world.seatInfo(seat: SeatRef): (string?, { SeatRef }?)
		local key = Tables.ofSeat(seat)
		return key, if key ~= nil then Tables.seatsOf(key) else nil
	end
	return world
end

return EatWorld
