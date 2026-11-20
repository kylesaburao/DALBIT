--!strict
-- The PlayKit play recipes' world (brief 83 item 5): the player's steps a recipe takes, through what the game itself
-- uses, so a recipe states what the player does and reads what the game shows. Server only, Play only; each side effect
-- is recorded for undo first (PlayKitUndo): PlayKit.close() removes the entries laid and restores the attributes written
-- and the player's position; what the game did with them (a strip grilled, food eaten) is not restored. EatCall skips
-- HandServer's access, reach and rate checks, so a step is the Eat call a hand act makes, not the remote. Food recipes only.
--   PlayKitRecipeWorld.open(player) -> World   a World for that player: errors when there is no character with a
--                                  humanoid and a root part, or no ServerStorage.<Eat.ServerFolder>.<CallName> bridge
--   World.sit()                    keeps the player's seat when it is at such a table, else sits them at the first free Seat
--                                  of one (freed from any seat first); sets World.key (the table's grill key) and World.seat
--   World.lay(recipe, attrs) -> Configuration   lays a TableItems entry of `recipe` with `attrs` on the table the
--                                  player sits at, on the table top between the Seat and the grill, each entry the World
--                                  lays NAMES.Slots places apart sideways in turn: what a delivered dish is
--   World.clearHand()              puts back what the hand holds (the live Eat's drop), so a step starts empty-handed
--   World.cutStrip(pieceId, at) -> ok, why   takes the SCISSORS Tool out and makes the hand's Cut of that grill piece
--   World.set(entry, attrs)        writes entry attributes (TableItems.set), recording the old values for undo
--   World.call(name, ...)          a live Eat call through ServerStorage.<Kit.Food.Eat.ServerFolder>.<CallName> (Eat.CALLS:
--                                  handPick, handPlace, eat, sip, spoon, drop, ...): the hand's own acts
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
	cutStrip: (pieceId: string, at: number) -> (boolean, string),
	waitFor: (done: () -> boolean, timeoutS: number) -> boolean,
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

	function self.call(name: string, ...: any): ...any
		return call:Invoke(name, ...)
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

	-- a seat's grill key, from the live Eat
	local function keyOf(seat: Seat): string?
		local key = self.call(NAMES.SeatInfo, seat)
		return if type(key) == "string" then key else nil
	end

	function self.sit()
		local current = body.SeatPart
		if current ~= nil and current:IsA("Seat") then
			local key = keyOf(current)
			if key ~= nil then
				self.key, self.seat = key, current
				return
			end
		end
		local rootModel = Workspace:FindFirstChild(PlaceNames.Root) or Workspace
		for _, d in rootModel:GetDescendants() do
			if d:IsA("Seat") and d.Occupant == nil then
				local key = keyOf(d)
				if key ~= nil then
					sitAt(d)
					self.key, self.seat = key, d
					return
				end
			end
		end
		error("PlayKitRecipeWorld: no free Seat at a grill table the live Eat knows")
	end

	local function grillPart(): BasePart
		for _, part in CollectionService:GetTagged(EAT.GrillTag) do
			if part:GetAttribute(EAT.GrillKeyAttribute) == self.key and part:IsA("BasePart") then
				return part
			end
		end
		error("PlayKitRecipeWorld: no grill Part for " .. self.key)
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
		local mid = seat.Position:Lerp(grill.Position, 0.5)
		local top = grill.Position.Y + grill.Size.Y / 2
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

	-- puts back whatever the hand holds, so the next step starts with an empty hand
	function self.clearHand()
		for _ = 1, NAMES.MaxDrops do
			if self.call(NAMES.HeldOf, character) == nil then
				return
			end
			self.call(NAMES.Drop, character)
		end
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
