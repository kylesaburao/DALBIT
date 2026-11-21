--!strict
-- The PlayKit play recipes' world (brief 83 item 5): the player's steps a recipe takes, through what the game itself
-- uses, so a recipe states what the player does and reads what the game shows. Server only, Play only; each side effect
-- is recorded for undo first (PlayKitUndo): PlayKit.close() removes the entries laid and restores the attributes written
-- and the player's position; what the game did with them (a strip grilled, food eaten) is not restored. EatCall skips
-- HandServer's access, reach and rate checks, so a step is the Eat call a hand act makes, not the remote. Food recipes only.
--   PlayKitRecipeWorld.open(player) -> World   a World for that player: errors when there is no character with a
--                                  humanoid and a root part, or no ServerStorage.<Eat.ServerFolder>.<CallName> bridge
--   World.sit()                    keeps the player's seat when it is at a table that has a grill Part (CollectionService tag
--                                  EAT.GrillTag in the Workspace, its EAT.GrillKeyAttribute the table's key) and no one else
--                                  seated, else sits them at the free Seat nearest that table's grill, of the first such table
--                                  in key order (freed from any seat first; players and NPCs seated count; carts, lounges and
--                                  bars have no grill Part); sets World.key (the table's grill key) and World.seat
--   World.lay(recipe, attrs) -> Configuration   lays a TableItems entry of `recipe` with `attrs` on the table the
--                                  player sits at, on the table top on the way from the Seat to the grill (the middle, or
--                                  nearer the Seat so it lies within Names.Lay.ReachShare of Kit.Food.Eat.Reach of it: the live
--                                  pick holds the entry's Pivot to Reach of the root, EatHand.handPick), each entry the World
--                                  lays NAMES.Slots places apart sideways in turn: what a delivered dish is
--   World.reachNote(entry) -> string   how far the player's root is from the entry's Pivot against Kit.Food.Eat.Reach, and
--                                  whether they are seated: the evidence a refused pick adds
--   World.clearHand()              puts away what the hand holds (the live Eat's handReturn: a carried tool goes to the
--                                  hotbar, a strip lifted off the grill goes back on it; else the drop), so a step starts
--                                  empty-handed. A put-away tool stays carried (Kit.Food.Tools.Max of them at most)
--   World.standOnDrinkSpot(entry) -> ok, why   the entry stands on the seat's own Drink spot (TableItems.seatSpot, else the
--                                  Drink spot nearest the player) as a glass served there does: the place's own glass is
--                                  taken off that spot (its Spot attribute cleared), the entry's Spot set to it, each
--                                  write recorded for undo. A pick then frees the spot, so putBack has room there
--   World.putBack() -> ok, why     the hand's own Place of what it carries onto the spot its put back would pick (HandStand.putBack:
--                                  a spot of a kind that accepts the held kind (Spots.accepts) with room, nearest the player
--                                  first, the next when refused): the entry is on the table again. A free glass finds room
--                                  only on a spot that stands empty (a place's Drink spot holds its own glass; Stand and
--                                  Ledge spots belong to Open surfaces). Refused: why names each accepting kind and how
--                                  many spots of it were full, absent or refused
--   World.cutStrip(pieceId, at) -> ok, why   takes the SCISSORS Tool out and makes the hand's Cut of that grill piece
--   World.set(entry, attrs)        writes entry attributes (TableItems.set), recording the old values for undo
--   World.call(name, ...)          a live Eat call through ServerStorage.<Kit.Food.Eat.ServerFolder>.<CallName> (Eat.CALLS:
--                                  handPick, handPlace, eatHeld, pour, drop, ...): the hand's own acts. A call of an act the
--                                  game rate-limits (Kit.Food.Eat.Gaps: pick, bite and sip, pour, drop) first waits out the
--                                  gap since the last of that call, plus Timeout.GapMargin. A call of a reach act (handPick,
--                                  handPlace, handCut, pour) first sits the player back at World.seat when they are not in it
--   World.grillAt() -> Vector3     the table's grill Part's position (an area spot's `at` for a Place)
--   World.slabs() -> { BasePart }  the grill slabs under Workspace.<Eat.WorkspaceFolder>.<GrillsFolder>.<key>
--   World.settings() -> { Instance }   the entries of the table's setting (Settings/<key>): the places' plates, cups and utensils
--   World.spotOf(kind) -> string?  the id of the table's first spot of that kind (Spots.KIND), from TableItems.spotsOf
--   World.farPoint() -> Vector3?   a floor point past the detail distance (Kit.Food.Detail Radius + Hysteresis + FarMargin)
--                                  from the player, found by a raycast down at eight bearings; nil when none has a floor
--   World.goFar(point) / World.comeBack()   moves the player there (PlayKitGo.to) / back to the Seat, seated
--   World.waitFor(done, timeoutS) -> boolean   polls done() each Timeout.Poll until true or the timeout
--   PlayKitRecipeWorld.SpotKind    Spots.KIND, the kind names World.spotOf takes
-- Test: none offline (the live game); proved by a Play run. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeWorld.
-- Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeWorld.luau.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local PlayKitGo = require("./PlayKitGo")
local PlayKitGuard = require("./PlayKitGuard")
local PlayKitNames = require("./PlayKitNames")
local PlayKitRecipeNames = require("./PlayKitRecipeNames")
local PlayKitRecipeRules = require("./PlayKitRecipeRules")
local PlayKitUndo = require("./PlayKitUndo")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local PlaceNames = require(ReplicatedStorage.DalbitShared.PlaceNames)
local Spots = require(ReplicatedStorage.DalbitFood.Spots)
local TableItems = require(ReplicatedStorage.DalbitFood.TableItems)
local ToolNames = require(ReplicatedStorage.DalbitFood.ToolNames)

local Names = PlayKitRecipeNames
local EAT = Kit.Food.Eat
local DETAIL = Kit.Food.Detail

-- the names this module finds that Kit does not hold, and the bounds of its own steps
local NAMES = table.freeze({
	Humanoid = "Humanoid",
	SeatWeld = "SeatWeld",
	SeatInfo = "seatInfo",
	SitS = 3, -- seconds a sit may take to hold
	FarMargin = 15, -- studs past the detail distance a far point lies
	FarBearings = 8, -- the bearings tried, evenly round
	RayUp = 4, -- studs above the player a floor ray starts
	RayDown = 40, -- studs down it reaches
	SlotGap = 0.4, -- studs between laid entries
	Slots = 6, -- the places across before the row starts again
	NameTries = 50, -- entries laid again at most this often to find a name the setting does not hold
	MaxDrops = 4, -- puts-back tried to empty the hand
	HeldOf = "heldOf",
	Drop = "drop",
	Return = "handReturn",
	Place = "handPlace",
	Pick = "handPick",
	Pour = "pour",
	CutAct = "handCut",
	Tool = "Tool",
	Backpack = "Backpack",
})

export type World = {
	player: Player,
	character: Model,
	key: string,
	seat: Seat?,
	sit: () -> (),
	lay: (recipe: string, attrs: { [string]: any }) -> Instance,
	reachNote: (entry: Instance) -> string,
	set: (entry: Instance, attrs: { [string]: any }) -> (),
	call: (name: string, ...any) -> ...any,
	grillAt: () -> Vector3,
	slabs: () -> { BasePart },
	settings: () -> { Instance },
	spotOf: (kind: string) -> string?,
	farPoint: () -> Vector3?,
	goFar: (point: Vector3) -> (),
	comeBack: () -> (),
	clearHand: () -> (),
	standOnDrinkSpot: (entry: Instance) -> (boolean, string),
	putBack: () -> (boolean, string),
	cutStrip: (pieceId: string, at: number) -> (boolean, string),
	waitFor: (done: () -> boolean, timeoutS: number) -> boolean,
}

-- the live Eat calls whose acts the game rate-limits, and the seconds between two of them (Kit.Food.Eat.Gaps)
local GAP_OF: { [string]: number } = {
	handPick = EAT.Gaps.pick,
	eatHeld = math.max(EAT.Gaps.bite, EAT.Gaps.sip),
	pour = EAT.Gaps.pour,
	drop = EAT.Gaps.drop,
}

-- the live Eat calls the game holds to Kit.Food.Eat.Reach of the player's root: the player is seated for each
local REACH_CALLS: { [string]: boolean } = {
	[NAMES.Pick] = true,
	[NAMES.Place] = true,
	[NAMES.CutAct] = true,
	[NAMES.Pour] = true,
}

local PlayKitRecipeWorld = {}

local function waitFor(done: () -> boolean, timeoutS: number): boolean
	local from = os.clock()
	while not done() and os.clock() - from < timeoutS do
		task.wait(Names.Timeout.Poll)
	end
	return done()
end

local function child(parent: Instance, name: string): Instance
	local found = parent:FindFirstChild(name)
	if found == nil then
		error("PlayKitRecipeWorld: no " .. parent:GetFullName() .. "." .. name, 3)
	end
	return found
end

function PlayKitRecipeWorld.open(player: Player): World
	PlayKitGuard.assertPlay()
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(NAMES.Humanoid) else nil
	local root = if character ~= nil then character:FindFirstChild(PlayKitNames.Part.Root) else nil
	if character == nil or humanoid == nil or root == nil or not root:IsA("BasePart") then
		error("PlayKitRecipeWorld: the player has no character with a humanoid and a root part", 2)
	end
	local body = humanoid :: Humanoid
	local rootPart = root :: BasePart
	local call = child(ServerStorage:WaitForChild(EAT.ServerFolder), EAT.CallName) :: BindableFunction

	local self = {} :: World
	self.player, self.character, self.key, self.seat = player, character, "", nil
	self.waitFor = waitFor

	local lastAt: { [string]: number } = {}
	local ensureSeated: () -> () = function() end -- set below, once the sit is defined
	function self.call(name: string, ...: any): ...any
		if REACH_CALLS[name] == true then
			ensureSeated()
		end
		local gap, last = GAP_OF[name], lastAt[name]
		if gap ~= nil and last ~= nil then
			local wait = last + gap + Names.Timeout.GapMargin - os.clock()
			if wait > 0 then
				task.wait(wait)
			end
		end
		local results = table.pack(call:Invoke(name, ...))
		if gap ~= nil then
			lastAt[name] = os.clock()
		end
		return table.unpack(results, 1, results.n)
	end

	local function free()
		local seatPart = body.SeatPart
		body.Sit = false
		if seatPart ~= nil then
			local weld = seatPart:FindFirstChild(NAMES.SeatWeld)
			if weld ~= nil then
				weld:Destroy()
			end
		end
		waitFor(function()
			return body.SeatPart == nil
		end, NAMES.SitS)
	end

	local function sitAt(seat: Seat)
		free()
		PlayKitUndo.record(PlayKitNames.UndoKind.Property, { target = rootPart, field = "CFrame" })
		local lift = seat.Size.Y / 2 + body.HipHeight + rootPart.Size.Y / 2
		character:PivotTo(seat.CFrame * CFrame.new(0, lift, 0))
		seat:Sit(body)
		if not waitFor(function()
			return seat.Occupant == body
		end, NAMES.SitS) then
			error("the player did not sit at " .. seat:GetFullName())
		end
	end

	-- the player is at the Seat the recipes laid the table for: the act is the seated diner's, as the game judges it
	ensureSeated = function()
		local seat = self.seat
		if seat ~= nil and body.SeatPart ~= seat then
			sitAt(seat)
		end
	end

	-- the grill Parts in the Workspace (a tagged copy elsewhere is not the table)
	local function grillParts(): { BasePart }
		local out = {}
		for _, part in CollectionService:GetTagged(EAT.GrillTag) do
			if part:IsA("BasePart") and part:IsDescendantOf(Workspace) then
				table.insert(out, part)
			end
		end
		return out
	end

	local function grillPartOf(key: string): BasePart
		for _, part in grillParts() do
			if part:GetAttribute(EAT.GrillKeyAttribute) == key then
				return part
			end
		end
		error("PlayKitRecipeWorld: no grill Part for " .. key)
	end

	local function grillPart(): BasePart
		return grillPartOf(self.key)
	end

	-- the grill keys a grill Part carries: the tables with a grill, not the carts, lounges and bars the live Eat also keys
	local function grillKeys(): { [string]: boolean }
		local keys: { [string]: boolean } = {}
		for _, part in grillParts() do
			local key = part:GetAttribute(EAT.GrillKeyAttribute)
			if type(key) == "string" then
				keys[key] = true
			end
		end
		return keys
	end

	-- a seat's table from the live Eat: its key and its seats in a fixed order (nil and none for a seat at no table)
	local function tableOf(seat: Seat): (string?, { Seat })
		local key, listed = self.call(NAMES.SeatInfo, seat)
		local seats: { Seat } = {}
		if type(key) ~= "string" or type(listed) ~= "table" then
			return nil, seats
		end
		for _, s in listed do
			if typeof(s) == "Instance" and s:IsA("Seat") then
				table.insert(seats, s)
			end
		end
		table.sort(seats, function(a: Seat, b: Seat)
			return a:GetFullName() < b:GetFullName()
		end)
		return key, seats
	end

	local function isFree(seat: Seat): boolean
		return not seat.Disabled and (seat.Occupant == nil or seat.Occupant == body)
	end

	local function factsOf(key: string, seats: { Seat }, grills: { [string]: boolean }): PlayKitRecipeRules.TableFacts
		local others, open = 0, 0
		for _, seat in seats do
			if seat.Occupant ~= nil and seat.Occupant ~= body then
				others += 1
			end
			if isFree(seat) then
				open += 1
			end
		end
		return { key = key, grill = grills[key] == true, others = others, free = open }
	end

	function self.sit()
		local grills = grillKeys()
		local current = body.SeatPart
		if current ~= nil and current:IsA("Seat") then
			local key, seats = tableOf(current)
			if key ~= nil and PlayKitRecipeRules.tableFits(factsOf(key, seats, grills)) then
				self.key, self.seat = key, current
				return
			end
		end
		local rootModel = Workspace:FindFirstChild(PlaceNames.Root) or Workspace
		local facts: { PlayKitRecipeRules.TableFacts } = {}
		local seatsOf: { [string]: { Seat } } = {}
		for _, d in rootModel:GetDescendants() do
			if d:IsA("Seat") then
				local key, seats = tableOf(d)
				if key ~= nil and seatsOf[key] == nil and grills[key] == true then
					seatsOf[key] = seats
					table.insert(facts, factsOf(key, seats, grills))
				end
			end
		end
		local choice = PlayKitRecipeRules.tableChoice(facts)
		if choice == nil then
			error(
				"PlayKitRecipeWorld: no grill table with a free Seat and no one seated ("
					.. #facts
					.. " grill tables seen)"
			)
		end
		-- the free Seat nearest the table's grill: the entries are laid between it and the grill
		local grillAt = grillPartOf(choice).Position
		local open: { Seat } = {}
		local away: { number } = {}
		for _, seat in seatsOf[choice] do
			if isFree(seat) then
				table.insert(open, seat)
				table.insert(away, (seat.Position - grillAt).Magnitude)
			end
		end
		local nearest = PlayKitRecipeRules.nearestIndex(away)
		if nearest == nil then
			error("PlayKitRecipeWorld: " .. choice .. " has no free Seat")
		end
		sitAt(open[nearest])
		self.key, self.seat = choice, open[nearest]
	end

	local function tableFolder(): Instance
		local food = child(Workspace, EAT.WorkspaceFolder)
		local tables = child(food, EAT.TablesFolder)
		local found = tables:FindFirstChild(self.key)
		return if found ~= nil then found else TableItems.table(tables, self.key, grillPart().Position)
	end

	-- the table's setting folder, whose entries share the id space a client finds a model by
	local function settingFolder(): Instance?
		local settings = child(Workspace, EAT.WorkspaceFolder):FindFirstChild(Kit.Food.Table.SettingsFolder)
		return if settings ~= nil then settings:FindFirstChild(self.key) else nil
	end

	local laid = 0
	function self.lay(recipe: string, attrs: { [string]: any }): Instance
		local slot = laid % NAMES.Slots
		laid += 1
		local seat = assert(self.seat, "PlayKitRecipeWorld.lay: sit first")
		local grill = grillPart()
		-- on the way from the Seat to the grill: the middle, or nearer the Seat so the hand reaches it
		local along = grill.Position - seat.Position
		local flat = Vector3.new(along.X, 0, along.Z)
		local share = PlayKitRecipeRules.layShare(flat.Magnitude, EAT.Reach * Names.Lay.ReachShare)
		local top = grill.Position.Y + grill.Size.Y / 2
		local mid = seat.Position + flat * share
		local at = Vector3.new(mid.X, top, mid.Z)
			+ seat.CFrame.RightVector * (slot - (NAMES.Slots - 1) / 2) * NAMES.SlotGap
		local folder, setting = tableFolder(), settingFolder()
		local entry = TableItems.add(folder, recipe, CFrame.new(at), attrs)
		-- a name the setting also holds would let a client's lookup find the setting's model: lay again under the next
		local tries = 0
		while setting ~= nil and setting:FindFirstChild(entry.Name) ~= nil and tries < NAMES.NameTries do
			entry:Destroy()
			entry = TableItems.add(folder, recipe, CFrame.new(at), attrs)
			tries += 1
		end
		PlayKitUndo.record(PlayKitNames.UndoKind.Destroy, { target = entry })
		return entry
	end

	function self.reachNote(entry: Instance): string
		local pivot = entry:GetAttribute(Kit.Food.Detail.Attr.Pivot)
		local distance = if typeof(pivot) == "CFrame" then (rootPart.Position - pivot.Position).Magnitude else nil
		return PlayKitRecipeRules.reachNote(distance, EAT.Reach, body.SeatPart ~= nil)
	end

	function self.set(entry: Instance, attrs: { [string]: any })
		for field in attrs do
			PlayKitUndo.record(PlayKitNames.UndoKind.Attribute, { target = entry, field = field })
		end
		TableItems.set(entry, attrs)
	end

	function self.grillAt(): Vector3
		return grillPart().Position
	end

	function self.slabs(): { BasePart }
		local out = {}
		local food = Workspace:FindFirstChild(EAT.WorkspaceFolder)
		local grills = if food ~= nil then food:FindFirstChild(EAT.GrillsFolder) else nil
		local mine = if grills ~= nil then grills:FindFirstChild(self.key) else nil
		if mine ~= nil then
			for _, d in mine:GetChildren() do
				if d:IsA("BasePart") then
					table.insert(out, d)
				end
			end
		end
		return out
	end

	function self.settings(): { Instance }
		local folder = settingFolder()
		return if folder ~= nil then TableItems.entries(folder) else {}
	end

	function self.spotOf(kind: string): string?
		for id, spot in TableItems.spotsOf(self.key) do
			if spot.kind == kind then
				return id
			end
		end
		return nil
	end

	function self.farPoint(): Vector3?
		local away = DETAIL.Radius + DETAIL.Hysteresis + NAMES.FarMargin
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { character }
		for i = 0, NAMES.FarBearings - 1 do
			local angle = i * 2 * math.pi / NAMES.FarBearings
			local from = rootPart.Position + Vector3.new(math.cos(angle) * away, NAMES.RayUp, math.sin(angle) * away)
			local hit = Workspace:Raycast(from, Vector3.new(0, -NAMES.RayDown, 0), params)
			if hit ~= nil then
				return hit.Position
			end
		end
		return nil
	end

	function self.goFar(point: Vector3)
		free()
		PlayKitGo.to(point.X, point.Y, point.Z, player)
	end

	-- puts away whatever the hand holds, so the next step starts with an empty hand: the hand's return first (a carried tool
	-- is put away, a strip lifted off the grill goes back on it), then the drop (a carried tool refuses it)
	function self.clearHand()
		for _ = 1, NAMES.MaxDrops do
			if self.call(NAMES.HeldOf, character) == nil then
				return
			end
			self.call(NAMES.Return, character)
			if self.call(NAMES.HeldOf, character) == nil then
				return
			end
			self.call(NAMES.Drop, character)
		end
	end

	-- how many entries stand on a spot of this table: the entries of the table and its setting naming it in their Spot
	-- attribute that no hand carries (EatHandWorld.standing, which the game's room is capacity less)
	local function standingOn(spotId: string): number
		local n = 0
		local setting = settingFolder()
		local folders: { Instance } = { tableFolder() }
		if setting ~= nil then
			table.insert(folders, setting)
		end
		for _, folder in folders do
			for _, entry in TableItems.entries(folder) do
				if
					entry:GetAttribute(Spots.ATTR.Spot) == spotId
					and entry:GetAttribute(Kit.Food.Detail.Attr.Held) ~= true
				then
					n += 1
				end
			end
		end
		return n
	end

	function self.standOnDrinkSpot(entry: Instance): (boolean, string)
		local kind = Spots.KIND.Drink
		local spotId: string? = nil
		local seat = self.seat
		if seat ~= nil then
			local id, key = TableItems.seatSpot(seat, kind)
			if key == self.key then
				spotId = id
			end
		end
		if spotId == nil then
			local nearest = math.huge
			for id, spot in TableItems.spotsOf(self.key) do
				local away = (spot.pivot.Position - rootPart.Position).Magnitude
				if spot.kind == kind and away < nearest then
					spotId, nearest = id, away
				end
			end
		end
		if spotId == nil then
			return false, "the table has no " .. kind .. " spot"
		end
		local setting = settingFolder()
		local folders: { Instance } = { tableFolder() }
		if setting ~= nil then
			table.insert(folders, setting)
		end
		local freed = 0
		for _, folder in folders do
			for _, other in TableItems.entries(folder) do
				if other ~= entry and other:GetAttribute(Spots.ATTR.Spot) == spotId then
					self.set(other, { [Spots.ATTR.Spot] = TableItems.NONE })
					freed += 1
				end
			end
		end
		self.set(entry, { [Spots.ATTR.Spot] = spotId })
		return true, string.format("stands on %s, %d entries taken off it", spotId, freed)
	end

	-- the hand's Place of what it carries onto the spot the hand's own put back would pick (HandStand.putBack: the spot
	-- that accepts the held kind and has room, nearest the player first), the next one when the game refuses it. Spots
	-- of a place hold the place's glass, so a free glass finds room only where a spot stands empty
	function self.putBack(): (boolean, string)
		local held = self.call(NAMES.HeldOf, character)
		local heldKind: string = if type(held) == "string" then held else ""
		if heldKind == "" then
			return false, "the hand holds nothing"
		end
		local takes: { [string]: boolean } = {}
		for _, kind in Spots.KIND do
			if Spots.accepts(kind :: Spots.Kind, heldKind) then
				takes[kind :: string] = true
			end
		end
		local facts: { PlayKitRecipeRules.SpotFact } = {}
		for id, spot in TableItems.spotsOf(self.key) do
			table.insert(facts, {
				id = id,
				kind = spot.kind,
				away = (spot.pivot.Position - rootPart.Position).Magnitude,
				room = spot.capacity - standingOn(id),
			})
		end
		local refused: { [string]: string } = {}
		for _, fact in PlayKitRecipeRules.spotOrder(facts, takes) do
			local ok, why = self.call(NAMES.Place, character, self.key, fact.id, rootPart.Position)
			if ok == true then
				return true, "placed at " .. fact.id
			end
			refused[fact.id] = tostring(why)
		end
		return false,
			string.format(
				"no spot took the held %s: %s",
				tostring(heldKind),
				PlayKitRecipeRules.spotTally(facts, takes, refused)
			)
	end

	-- the seated SCISSORS Tool out, then the hand's Cut of a grill piece at `at` (0..1 along it)
	function self.cutStrip(pieceId: string, at: number): (boolean, string)
		local backpack = player:FindFirstChild(NAMES.Backpack)
		local tool = character:FindFirstChild(ToolNames.GEAR.Scissors)
		if tool == nil and backpack ~= nil then
			tool = backpack:FindFirstChild(ToolNames.GEAR.Scissors)
		end
		if tool == nil or not tool:IsA(NAMES.Tool) then
			return false,
				"the player has no " .. ToolNames.GEAR.Scissors .. " Tool (the seated tools are given on sitting)"
		end
		local scissors = tool :: Tool
		body:EquipTool(scissors)
		if not waitFor(function()
			return scissors.Parent == character
		end, NAMES.SitS) then
			return false, "the " .. ToolNames.GEAR.Scissors .. " Tool did not come out"
		end
		local ok, why = self.call(NAMES.CutAct, character, self.key, pieceId, at)
		return ok == true, tostring(why)
	end

	function self.comeBack()
		sitAt(assert(self.seat, "PlayKitRecipeWorld.comeBack: sit first") :: Seat)
	end

	return self
end

-- Spots, so the kind names a recipe passes are the live ones
PlayKitRecipeWorld.SpotKind = Spots.KIND

return table.freeze(PlayKitRecipeWorld)
