-- The game's world for Eat's acts (part of Eat; phase 6b1, brief 31 B0): the Roblox side of Eat.core's world of
-- functions, minus the held model (EatHeldModel adds that). What lies on a table is TableItems entries under
-- Workspace.<Eat.WorkspaceFolder>/<TablesFolder>/<GrillKey> and <Table.SettingsFolder>/<GrillKey>; an entry's place is
-- its Pivot.
--
--   EatWorld.new(m) -> world   m: { V (Kit.Food.Eat), A (Kit.Food.Detail.Attr), Kit, Tables, FoodModels, Grill,
--       TableItems, TableDetail }; world has now, spawn, alive, isPlayer, seatKey, tableOf, kindOf, distance, level,
--       setLevel, fill, item, recipeOf, setHeld, setSipAt, play, seats, occupant, glassFor, bottleFor, near and
--       seatInfo; tableOf and distance read holderOf, which EatHeldModel adds; world.gesture is Toast.gesture, set by
--       Eat.connect
-- Values: Kit.Food.Eat (WorkspaceFolder, TablesFolder, Piece, Reach, the held attributes, Anims), Kit.Food.Table
-- .SettingsFolder, Kit.Food.Detail.Attr, Kit.Npc.Anim and Kit.Npc.Tag.
local EatWorld = {}

function EatWorld.new(m)
	local V, A, Kit, Tables, Grill, TableItems = m.V, m.A, m.Kit, m.Tables, m.Grill, m.TableItems
	local Players = game:GetService("Players")
	local CollectionService = game:GetService("CollectionService")

	local world = {}

	local function root(char): BasePart?
		return char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
	end
	local function humanoid(char): Humanoid?
		return char and char:FindFirstChildOfClass("Humanoid")
	end
	local function foodFolder(name: string): Instance?
		local f = workspace:FindFirstChild(V.WorkspaceFolder)
		return f and f:FindFirstChild(name)
	end
	-- the table roots entries lie under: the delivered food's and the live setting's
	local function roots(): { Instance }
		local out = {}
		for _, name in { V.TablesFolder, Kit.Food.Table.SettingsFolder } do
			local f = foodFolder(name)
			if f then
				table.insert(out, f)
			end
		end
		return out
	end

	function world.now()
		return workspace:GetServerTimeNow()
	end
	world.spawn = task.spawn
	function world.alive(char)
		local h = humanoid(char)
		return h ~= nil and h.Health > 0 and char.Parent ~= nil
	end
	function world.isPlayer(char)
		return Players:GetPlayerFromCharacter(char) ~= nil
	end
	function world.seatKey(char)
		local h = humanoid(char)
		local seat = h and h.SeatPart
		return seat and Tables.ofSeat(seat)
	end
	-- the grill an entry belongs to: its holder's table, or the <GrillKey> folder it lies in
	function world.tableOf(entry)
		local holder = world.holderOf(entry)
		if holder then
			return world.seatKey(holder)
		end
		local f = entry.Parent
		if f and table.find(roots(), f.Parent) then
			return f.Name
		end
		return nil
	end
	-- a Grill-encoded piece is a piece whatever else it carries: taken (Frozen), it is eaten; on the grill, the Grill
	-- remote's
	function world.kindOf(entry)
		if entry:GetAttribute(Grill.ATTR.Id) ~= nil then
			return if entry:GetAttribute(Grill.ATTR.Frozen) == true then V.Piece else nil
		end
		return entry:GetAttribute(A.FoodKind)
	end
	-- an entry's place: its holder's while held, else its Pivot
	local function placeOf(entry): Vector3?
		local holder = world.holderOf(entry)
		if holder then
			local r = root(holder)
			return r and r.Position
		end
		local pivot = entry:GetAttribute(A.Pivot)
		return if typeof(pivot) == "CFrame" then pivot.Position else nil
	end
	function world.distance(char, entry)
		local r, at = root(char), placeOf(entry)
		return r and at and (r.Position - at).Magnitude
	end
	function world.level(entry)
		return entry:GetAttribute(A.Level)
	end
	function world.setLevel(entry, level)
		TableItems.set(entry, { [A.Level] = level })
	end
	function world.fill(model)
		return model:GetAttribute(A.Fill) or 1
	end
	function world.item(entry)
		return entry:GetAttribute(A.FoodItem) or entry:GetAttribute(Grill.ATTR.Cut)
	end
	function world.recipeOf(entry)
		return entry:GetAttribute(A.Recipe)
	end
	function world.setHeld(char, item, kind)
		char:SetAttribute(V.HeldItemAttribute, item)
		char:SetAttribute(V.HeldKindAttribute, kind)
	end
	function world.setSipAt(char, t)
		char:SetAttribute(V.SipAtAttribute, t)
	end
	function world.play(char, act)
		local id = Kit.Npc.Anim[V.Anims[act]]
		if id and id ~= 0 then
			world.gesture(char, id)
		end
	end
	function world.seats(key)
		return Tables.seatsOf(key) or {}
	end
	function world.occupant(seat)
		local h = seat.Occupant
		return h and h.Parent
	end
	-- the entries of a kind lying free on the table (the delivered food and the live setting's), within Reach of the
	-- character; the best by `best` (default: the nearest)
	local function nearest(key, char, kind: string, best: ((Instance) -> number)?)
		local r = root(char)
		if not r then
			return nil
		end
		local pick, score = nil, math.huge
		for _, rootFolder in roots() do
			for _, entry in TableItems.entries(rootFolder:FindFirstChild(key)) do
				local at = entry:GetAttribute(A.Pivot)
				if entry:GetAttribute(A.FoodKind) == kind and entry:GetAttribute(A.Held) ~= true
					and typeof(at) == "CFrame" then
					local dist = (at.Position - r.Position).Magnitude
					local s = if best then best(entry) else dist
					if dist <= V.Reach and s < score then
						pick, score = entry, s
					end
				end
			end
		end
		return pick
	end
	function world.glassFor(key, char)
		return nearest(key, char, "Glass")
	end
	function world.bottleFor(key, char)
		return nearest(key, char, "Bottle", function(b)
			return -world.fill(b)
		end)
	end
	function world.near(char, radius)
		local out = {}
		local r = root(char)
		if not r then
			return out
		end
		local function consider(c)
			local cr = root(c)
			if cr and (cr.Position - r.Position).Magnitude <= radius then
				table.insert(out, c)
			end
		end
		for _, p in Players:GetPlayers() do
			if p.Character then
				consider(p.Character)
			end
		end
		for _, npc in CollectionService:GetTagged(Kit.Npc.Tag) do
			consider(npc)
		end
		return out
	end
	function world.seatInfo(seat)
		local key = Tables.ofSeat(seat)
		return key, key and Tables.seatsOf(key)
	end
	return world
end

return EatWorld
