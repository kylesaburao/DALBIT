--!strict
-- The tablets (part of the food loop, Food.server): one per grill (FoodModels.tablet, attributes Kit.Grills.Key and
-- Kit.Food.Menu.PlaceAttribute), at the grill Part's TabletAt CFrame or else at the table's unseated end, with a
-- ProximityPrompt that opens the MENU panel (MenuServer.showMenu) for a player whose place is at that table
-- (Setting.assigned, brief 22 item 32; their client alone shows it); and one at each tablet place's Attachment
-- (Tables.syncPlaces; its WorldCFrame), its key the place's key and its Place the place's menu place, with the same
-- prompt for a diner authorized by Tables.destination; built again when the Attachment, its place or its
-- Table.TabletPlaceTabletAttribute changes (none where that is false, Tables.hasTablet), destroyed when it goes. Every
-- seat of a tablet place also carries its own MENU prompt (the tablet prompt's words and look, tagged
-- Table.SeatPromptTag, shown to its occupant alone by ReplicatedStorage.DalbitFood.SeatMenuClient): its occupant's
-- press opens MENU for the seat's key.
-- Each tablet is dressed with its meshes where they are ready (FoodMeshModels.dress as Kit.Food.Mesh.TabletRecipe, brief
-- 72: its Screen, ScreenRow parts and Tablet slab kept, the slab unseen, so the prompt and the screen client find them).
-- Each tablet Model carries (6b3 C8) Table.ClassAttribute (Tables.classOf), TabletScreen.ATTR.TableNumber (a grill's
-- Setting.numberOf; none at a tablet place), TabletScreen.ATTR.Screen (TableWatch.screenFor: MENU, ON ITS WAY while
-- an order to the table is in progress, THANK YOU once a meal there asked for the check) and TabletScreen.ATTR.OrderLine
-- (the coming orders' items as one row, MenuLayout.orderLine over TableWatch.orderLines; none with nothing coming),
-- which each client's TabletScreenClient draws; the server writes no note on the screen. It also carries (brief 71)
-- OrderRowRules.ATTR.Row, the table's open items for the row each client draws over the tablet: written by FoodOrderRow
-- (its header has the shape), once a pass, for every tablet, NPC parties' tickets included.
-- Open tables (Tables.classOf Open) get their Spots/<key> extent (SettingSpots.open: Pivot, Size, Class), their scrap dish
-- (an entry in Settings/<key>, which ClearOpenTable leaves) and a Stand spot per seat as their place is registered or
-- changes, and lose the spots and the dish when the place goes, stops being Open, or at reset.
-- The bare ledges' set-down anchors (Tables.syncSetDowns) get their Open surface and Ledge spot from LedgeSpots as the
-- places are synced, and lose them on reset; the staff's clearing below walks the Open places and Tables.setDownKeys()
-- (TableWatch.clearKeys), so what is set down on a ledge is cleared like an Open table's.
-- Open tables: one that holds food (an entry under Tables/<key> not in a hand) with no player
-- Tables.near for Kit.Food.Open.ClearAfter posts FoodBus.postJob(Service.KIND.ClearOpenTable, key) (TableWatch.
-- clearStep). Only a matching completion with the same loose entries and continued vacancy clears the table.
-- With no FoodBus.postJob or JobDone (Life not running) or no Service.KIND.ClearOpenTable it warns once and posts
-- nothing; a post that returns nil (no server covers the table) warns once per table and tries again after ClearAfter.
--
--   FoodTablets.new(m, world, st) -> FoodTablets   m: { Kit, Tables, Setting, FoodRules, FoodModels, MenuServer,
--       FoodBus, Kitchen, TableItems, shared }; world: FoodWorld's; st: FoodState's
--   placeTablet(key)            a grill's tablet at its spot (tabletSpot), listing the default place's menu; marks the
--       key's tablet tried (false) first, so a table with no spot gets none
--   syncPlaceTablets()          the tablet places' tablets and every tablet place seat's MENU prompt, made to match
--       Tables.syncPlaces, and the set-down anchors' Spots made to match Tables.syncSetDowns (LedgeSpots.sync)
--   placeOf(key) -> string      the place a table serves: a tablet place's own, else its tablet's, else the default
--   loose(key)                  snapshot of delivered entries outside hands
--   stillLoose(key, entry)      the same entry is still loose at this table
--   notes(says)                 one pass: each tablet's Screen (and a TableNumber not yet known), its order row, then the
--       Open tables' clearing and the bonds' step; says: key -> { onItsWay, checked } over the meals seated now (only
--       checked is read)
--   usePickups(pickup)          where FoodTray's pickups are (FoodTray.pickup): the order row's carry starts there
--   reset()                     forgets the tablet places' records, the Open tables' clearing, the order row's tickets,
--       the bonds and the meal summaries' tallies, and drops the ledges' spots (a new Building)
--   poured(char, target)        a pour's end (FoodHooks.poured): a table's bond hears it (FoodBond)
--   eatConnected(eat, meals)    Eat has connected (FoodHooks.eatConnected; meals is FoodMeals'): the bond hears the sips, and
--       each bite gets its moment and each wrap its book (EatMomentsWorld)
--   checked(player, key, origin?)   a CHECK (FoodHooks.onCheck): the player's bond MOON is paid and the table's meal summary
--       written on its tablet (FoodBondWorld.checked)
-- The tables' bonds and meal summaries are FoodBondWorld's (FoodBond, FoodSummary): built here, stepped by notes and reset.
-- Values: Kit.Food.Table (PromptName, ActionText, ObjectText, HoldDuration, Distance, Reach, SeatPromptTag,
-- TabletInset, ClassAttribute), Kit.Food.Menu (DefaultPlace, PlaceAttribute), Kit.Grills (Key, Tag, TabletAt),
-- Kit.Detail.GRATE_DROP, Kit.Food.Open.ClearAfter, Kit.Food.Detail.Attr.Held.
local ServerStorage = game:GetService("ServerStorage")

local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame) -- Kit's sibling (m.Kit is DalbitBuild's)
local FoodNames = require("./FoodNames")
local FoodOrderRow = require("./FoodOrderRow")
local FoodState = require("./FoodState")
local FoodBondWorld = require("./FoodBondWorld")
local EatMomentsWorld = require("./EatMomentsWorld")
local TableWatch = require("./TableWatch")
local SettingSpots = require("./SettingSpots")
local LedgeSpots = require("./LedgeSpots")
local EatNames = require("./EatNames")

-- the shared state's types (FoodState's)
type State = FoodState.State
type Clear = typeof(TableWatch.newClear())

local RIG, PREFIX, MODULE = FoodNames.RIG, FoodNames.PREFIX, FoodNames.MODULE
-- between the keys of the set-down record joined to compare it
local SEP = ","

-- the modules found here that FoodNames does not name: the tablet's screen names (ReplicatedStorage.DalbitFood) and the
-- NPC runtime's job kinds (ServerScriptService.DalbitNpcs)
local NAMES = table.freeze({
	TabletScreen = "TabletScreen",
	MenuLayout = "MenuLayout",
	Service = "Service",
	FoodMeshModels = "FoodMeshModels",
})
-- their types, from their fixed places (a type only, never run)
type TabletScreen = typeof(require(game.ReplicatedStorage.DalbitFood.TabletScreen))
type MenuLayout = typeof(require(game.ReplicatedStorage.DalbitFood.MenuLayout))
type FoodMeshModels = typeof(require(game.ReplicatedStorage.DalbitFood.FoodMeshModels))
type Service = typeof(require(game.ServerScriptService.DalbitNpcs.Service))
type Spots = typeof(require(game.ReplicatedStorage.DalbitFood.Spots))

-- Instances and CFrames, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only
-- real problems
type Inst = any

export type Says = { [string]: { onItsWay: boolean, checked: boolean } }

export type FoodTablets = {
	placeTablet: (key: string) -> (),
	syncPlaceTablets: () -> (),
	placeOf: (key: string) -> string,
	loose: (key: string) -> { Inst },
	stillLoose: (key: string, entry: Inst) -> boolean,
	notes: (says: Says) -> (),
	usePickups: (pickup: (id: number) -> FoodOrderRow.Pick?) -> (),
	reset: () -> (),
	poured: (char: Inst, target: Inst) -> (),
	eatConnected: (eat: Inst, meals: Inst) -> (),
	checked: (player: Inst, key: string, origin: FoodState.Origin?) -> (),
}

local FoodTabletsModule = {}

function FoodTabletsModule.new(m: any, world: any, st: State): FoodTablets
	local Kit, Tables, Setting, FoodRules, FoodModels, MenuServer =
		m.Kit, m.Tables, m.Setting, m.FoodRules, m.FoodModels, m.MenuServer
	local FoodBus, Kitchen, TableItems = m.FoodBus, m.Kitchen, m.TableItems
	local T, N, A = Kit.Food.Table, Kit.Grills, Kit.Food.Detail.Attr
	local TabletScreen = require(m.shared:WaitForChild(NAMES.TabletScreen)) :: TabletScreen
	local SCREEN, SCREEN_ATTR = TabletScreen.SCREEN, TabletScreen.ATTR
	local MenuLayout = require(m.shared:WaitForChild(NAMES.MenuLayout)) :: MenuLayout
	local FoodMeshModels = require(m.shared:WaitForChild(NAMES.FoodMeshModels)) :: FoodMeshModels
	local Spots = require(m.shared:WaitForChild(EatNames.MODULE.Spots)) :: Spots
	-- the set-down keys LedgeSpots has written (the bare ledges' spots)
	local ledgesWritten: LedgeSpots.Written = {}
	local ledgeDeps: LedgeSpots.Deps = { Tables = Tables, TableItems = TableItems, Spots = Spots, Kit = Kit }
	-- the set-down keys as of the last pass, joined
	local setDownsSeen = ""
	local DataModel = game
	local Players, ServerScriptService = DataModel:GetService("Players"), DataModel:GetService("ServerScriptService")
	-- every warning of this module goes out here
	local function report(why: string)
		warn("FoodTablets: " .. why)
	end

	-- where the tablet's foot stands, turned as the diners face (a world CFrame): the grill Part's TabletAt, else the
	-- table's unseated end: the long axis is the one its seats spread less across, in plate terms (TableItems.longAxis
	-- in Kit.Building); the end is the top's furthest reach along it (each part whose top is the table top, by its own
	-- extent along the axis), TabletInset in, turned as a diner facing that end
	local function tabletSpot(key: string): Inst?
		local part = Tables.partOf(key)
		local at = part and part:GetAttribute(N.TabletAt)
		if typeof(at) == "CFrame" then
			return at
		end
		local model = Tables.modelOf(key)
		local plane = Tables.plane(key)
		if not model or not plane then
			return nil
		end
		local centre = plane.Position
		local topY = centre.Y + Kit.Detail.GRATE_DROP
		local offsets = {}
		for _, seat in Tables.seatsOf(key) do
			table.insert(offsets, seat.Position - centre)
		end
		local ax, ay = TableItems.longAxis(offsets, Kit.Building)
		local along = BuildingFrame.toWorldVector(Kit.Building, ax, ay, 0)
		local reach = 0
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Name ~= N.Tag then
				local cf, size = p.CFrame, p.Size
				-- the part's half extent along the axis (X) and up (Y)
				local half = Vector3.new(
					math.abs(cf.XVector:Dot(along)) * size.X
						+ math.abs(cf.YVector:Dot(along)) * size.Y
						+ math.abs(cf.ZVector:Dot(along)) * size.Z,
					math.abs(cf.XVector.Y) * size.X + math.abs(cf.YVector.Y) * size.Y + math.abs(cf.ZVector.Y) * size.Z,
					0
				) / 2
				if math.abs(p.Position.Y + half.Y - topY) <= Kit.Detail.GRATE_DROP / 2 then
					reach = math.max(reach, math.abs((p.Position - centre):Dot(along)) + half.X)
				end
			end
		end
		if reach <= T.TabletInset then
			return nil
		end
		local mid = Vector3.new(centre.X, topY, centre.Z)
		local spot = mid + along * (reach - T.TabletInset)
		return CFrame.lookAt(spot, spot + (spot - mid))
	end

	-- a MENU prompt with the tablet's words and look, unparented (its Triggered dies with it)
	local function menuPrompt(): Inst
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = T.PromptName
		prompt.ActionText = T.ActionText
		prompt.ObjectText = T.ObjectText
		prompt.HoldDuration = T.HoldDuration
		prompt.MaxActivationDistance = T.Distance
		prompt.RequiresLineOfSight = false
		return prompt
	end

	-- a table's tablet at `at` (its foot, turned as its diners face), carrying the table's key (Kit.Grills.Key) and its
	-- menu place, with its note and its MENU prompt; it becomes the key's state's tablet
	local function buildTablet(key: string, at: Inst, place: string)
		local s = FoodState.stateOf(st, key)
		-- built unturned at its spot, then pivoted onto the CFrame (its pivot is its foot)
		local x, y, z = world.planOf(at.Position)
		local built = FoodModels.tablet(world.tabletsRoot, x, y, z, 0)
		FoodMeshModels.dress(built.model, Kit.Food.Mesh.TabletRecipe, {})
		built.model:PivotTo(at)
		built.model.Name = PREFIX.Tablet .. key
		built.model:SetAttribute(N.Key, key)
		built.model:SetAttribute(Kit.Food.Menu.PlaceAttribute, place)
		-- what its screen shows (TabletScreenClient draws it): its class, its number and MENU until the next pass
		built.model:SetAttribute(T.ClassAttribute, Tables.classOf(key))
		built.model:SetAttribute(SCREEN_ATTR.TableNumber, if Tables.placeOf(key) then nil else Setting.numberOf(key))
		built.model:SetAttribute(SCREEN_ATTR.Screen, SCREEN.Menu)
		local prompt = menuPrompt()
		prompt.Parent = built.tablet
		prompt.Triggered:Connect(function(player: Inst)
			local character = player.Character
			local rootPart = character and character:FindFirstChild(RIG.Root)
			-- An orderable place and the press share one authority. A stale device cannot open another top.
			local mine = if Tables.placeOf(key) ~= nil
				then Tables.mayOrder(player, key)
				else Setting.assigned(player, key)
			if
				s.tablet == built.model
				and mine
				and rootPart
				and (rootPart.Position - built.tablet.Position).Magnitude <= T.Distance + T.Reach
			then
				MenuServer.showMenu(player, key)
			end
		end)
		s.tablet = built.model
	end

	local function placeTablet(key: string)
		FoodState.stateOf(st, key).tablet = false -- tried: a table with no spot gets none
		local at = tabletSpot(key)
		if at then
			buildTablet(key, at, Kit.Food.Menu.DefaultPlace)
		end
	end

	-- the tablet places' records: what each tablet was built for (tried once: a failed build is not retried every pass)
	local placeTablets: { [string]: { anchor: Inst, place: string, tablet: boolean, class: string? } } = {}
	-- every tablet place seat's MENU prompt: a press by the seat's occupant opens MENU for the key it was made for
	-- while the seat is still that key's. Seat -> { prompt, key }
	local seatPrompts: { [Inst]: { prompt: Inst, key: string } } = {}
	local function seatPrompt(seat: Inst, key: string): Inst
		local prompt = menuPrompt()
		prompt:AddTag(T.SeatPromptTag)
		prompt.Triggered:Connect(function(player: Inst)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass(RIG.Humanoid)
			if humanoid and seat.Occupant == humanoid and Tables.ofSeat(seat) == key then
				MenuServer.showMenu(player, key)
			end
		end)
		prompt.Parent = seat
		return prompt
	end

	local function syncSeatPrompts()
		local want: { [Inst]: string } = {}
		for _, key in Tables.places() do
			for _, seat in Tables.seatsOf(key) do
				if Tables.ofSeat(seat) == key then
					want[seat] = key
				end
			end
		end
		for seat, rec in seatPrompts do
			if want[seat] ~= rec.key or rec.prompt.Parent ~= seat then
				rec.prompt:Destroy()
				seatPrompts[seat] = nil
			end
		end
		for seat, key in want do
			if not seatPrompts[seat] and seat.Parent then
				seatPrompts[seat] = { prompt = seatPrompt(seat, key), key = key }
			end
		end
	end

	local function dropTablet(key: string)
		local s = st.tables[key]
		if s and s.tablet then
			s.tablet:Destroy()
		end
		FoodState.drop(st, key)
	end

	-- an Open table's extent on its Spots/<key> folder (C1, SettingSpots.open), written as the place is registered or
	-- changes; a place no longer Open loses its Spots folder
	local function syncExtent(key: string, class: string?, wasOpen: boolean)
		if class == Tables.CLASS.Open then
			local ok, why = SettingSpots.open(m, key, world.settingsRoot)
			if not ok then
				report(tostring(why))
			end
		elseif wasOpen then
			SettingSpots.openGone(m, key, world.settingsRoot)
		end
	end

	local function syncPlaceTablets()
		Tables.syncPlaces()
		Tables.syncSetDowns()
		LedgeSpots.sync(ledgeDeps, ledgesWritten)
		-- an Open place's Stand spots may lie on a ledge (SettingSpots.open), so they are written again when the ledges change
		local setDowns = table.concat(Tables.setDownKeys(), SEP)
		if setDowns ~= setDownsSeen then
			setDownsSeen = setDowns
			for key, had in placeTablets do
				if had.class == Tables.CLASS.Open then
					syncExtent(key, had.class, true)
				end
			end
		end
		local live = {}
		for _, key in Tables.surfaces() do
			live[key] = true
			local anchor, place = Tables.anchorOf(key), Tables.placeOf(key)
			local tablet, class = Tables.hasTablet(key), Tables.classOf(key)
			local had = placeTablets[key]
			if not had or had.anchor ~= anchor or had.place ~= place or had.tablet ~= tablet or had.class ~= class then
				dropTablet(key)
				placeTablets[key] = { anchor = anchor, place = place, tablet = tablet, class = class }
				syncExtent(key, class, had ~= nil and had.class == Tables.CLASS.Open)
				if tablet then
					xpcall(buildTablet, function(err: any)
						report("the tablet at " .. key .. ": " .. tostring(err))
					end, key, anchor.WorldCFrame, place)
				end
			end
		end
		syncSeatPrompts()
		for key, had in placeTablets do
			if not live[key] then
				dropTablet(key)
				syncExtent(key, nil, had.class == Tables.CLASS.Open)
				placeTablets[key] = nil
			end
		end
	end

	local function placeOf(key: string): string
		local s = st.tables[key]
		local tablet: any = if s ~= nil then s.tablet else nil
		local fromTablet = if tablet then tablet:GetAttribute(Kit.Food.Menu.PlaceAttribute) else nil
		return Tables.placeOf(key) or fromTablet or Kit.Food.Menu.DefaultPlace
	end

	-- the keys with an order in progress (a ticket the panel lists: sent, cooking, the chef's plate or on its way), over
	-- every player's tickets, each with its tickets' menu items ({ [itemKey] = count }, FoodRules.basketOf)
	local function comingKeys(): { [string]: { { [string]: number } } }
		local coming: { [string]: { { [string]: number } } } = {}
		local kitchen = FoodBus.kitchen
		if kitchen == nil then
			return coming
		end
		for _, player in Players:GetPlayers() do
			for _, ticket in Kitchen.of(kitchen, player) do
				if type(ticket.key) == "string" and FoodRules.stateWord(ticket.state, T, ticket.chefPlate) ~= nil then
					local baskets = coming[ticket.key] or {}
					coming[ticket.key] = baskets
					local payload = ticket.payload
					if type(payload) == "table" and type(payload.basket) == "table" then
						table.insert(baskets, FoodRules.basketOf(payload.basket, MenuServer.items, ticket.items, T))
					end
				end
			end
		end
		return coming
	end

	-- a tablet's order line: the coming items as one row, nil with none to name
	local function orderLine(baskets: { { [string]: number } }?): string?
		if baskets == nil then
			return nil
		end
		local line = MenuLayout.orderLine(Kit.Food.Menu, TableWatch.orderLines(baskets, MenuServer.items))
		return if line ~= "" then line else nil
	end

	-- each tablet's Screen, written when it changes; a grill's TableNumber once its number plate is known
	local function screens(says: Says)
		local coming = comingKeys()
		for key, s in st.tables do
			local tablet: Inst = s.tablet
			if tablet then
				local say = says[key]
				local screen = TableWatch.screenFor(coming[key] ~= nil, say ~= nil and say.checked, SCREEN)
				if tablet:GetAttribute(SCREEN_ATTR.Screen) ~= screen then
					tablet:SetAttribute(SCREEN_ATTR.Screen, screen)
				end
				local line = orderLine(coming[key])
				if tablet:GetAttribute(SCREEN_ATTR.OrderLine) ~= line then
					tablet:SetAttribute(SCREEN_ATTR.OrderLine, line)
				end
				if tablet:GetAttribute(SCREEN_ATTR.TableNumber) == nil and not Tables.placeOf(key) then
					tablet:SetAttribute(SCREEN_ATTR.TableNumber, Setting.numberOf(key))
				end
			end
		end
	end

	-- ---------------------------------------------------------------- the Open tables' clearing (C6 ClearOpenTable)
	local clears: { [string]: Clear } = {}
	local warned: { [string]: boolean } = {}
	local jobDone: Inst? = nil -- FoodBus.JobDone's connection, once there is one
	local function warnOnce(id: string, why: string)
		if warned[id] == nil then
			warned[id] = true
			report(why)
		end
	end

	-- the ClearOpenTable kind (the NPC runtime's Service.KIND), or nil
	local function clearKind(): string?
		local npcs = ServerScriptService:FindFirstChild(MODULE.Npcs)
		local module = if npcs ~= nil then npcs:FindFirstChild(NAMES.Service) else nil
		local Service = if module ~= nil then require(module) :: Service else nil
		local kinds = if Service ~= nil then Service.KIND else nil
		return if kinds ~= nil then kinds.ClearOpenTable else nil
	end

	-- the entries on the table not in a hand
	local function stillLoose(key: string, entry: Inst): boolean
		return entry.Parent ~= nil
			and entry.Parent == world.tablesRoot:FindFirstChild(key)
			and entry:GetAttribute(A.Held) ~= true
	end

	local function loose(key: string, surface: string?): { Inst }
		local out = {}
		for _, entry in TableItems.entries(world.tablesRoot:FindFirstChild(key)) do
			if stillLoose(key, entry) and (surface == nil or Tables.entrySurface(key, entry) == surface) then
				table.insert(out, entry)
			end
		end
		return out
	end

	local function looseAt(id: string): { Inst }
		local top = Tables.surface(id)
		return if top ~= nil then loose(top.key, id) else loose(id)
	end

	local anchors: { [string]: Inst } = {}
	local function activeAnchor(id: string): Inst?
		local ledge = Tables.setDownOf(id)
		local a = if ledge ~= nil then ledge.anchor else Tables.anchorOf(id)
		return if a ~= nil and a:IsDescendantOf(workspace) then a else nil
	end

	local function anyoneNear(key: string): boolean
		for _, player in Players:GetPlayers() do
			if player.Character ~= nil and Tables.near(player.Character, key) then
				return true
			end
		end
		return false
	end

	local function cancel(key: string, rec: Clear)
		local pending = rec.id ~= nil
		TableWatch.cancel(rec)
		if pending then
			local kind = clearKind()
			if kind ~= nil and FoodBus.dropJob ~= nil then
				FoodBus.dropJob(kind, key, nil)
			else
				warnOnce("cancel" .. key, "cannot cancel Open table job at " .. key .. " while Life is unavailable")
			end
		end
	end

	local function onJobDone(kind: string, done: any)
		if type(done) ~= "table" or done.kind ~= kind or type(done.key) ~= "string" or done.spot ~= nil then
			return
		end
		local key = done.key
		local rec = clears[key]
		if rec == nil or rec.id ~= done.id then
			return
		end
		local entries = looseAt(key)
		local open = Tables.classOf(key) == Tables.CLASS.Open
			and anchors[key] ~= nil
			and activeAnchor(key) == anchors[key]
		if TableWatch.finish(rec, done.id, entries, not open or anyoneNear(key)) then
			for _, entry in entries do
				TableItems.remove(entry)
			end
		end
	end

	local function post(kind: string, key: string, rec: Clear, now: number, entries: { Inst })
		local id = FoodBus.postJob(kind, key, nil, nil)
		if id == nil then
			TableWatch.retry(rec, now)
			warnOnce(
				"post" .. key,
				"nobody can clear the Open table " .. key .. " (FoodBus.postJob found no server or seat)"
			)
		else
			TableWatch.track(rec, id, entries)
			warned["post" .. key] = nil
		end
	end

	local function clearOpen(now: number)
		local openPlaces: { string } = {}
		for _, key in Tables.surfaces() do
			if Tables.classOf(key) == Tables.CLASS.Open then
				table.insert(openPlaces, key)
			end
		end
		local open = TableWatch.clearKeys(openPlaces, Tables.setDownKeys())
		for key, rec in clears do
			if not table.find(open, key) or anchors[key] ~= activeAnchor(key) then
				anchors[key] = nil
				cancel(key, rec)
				clears[key] = nil
			end
		end
		if #open == 0 then
			return
		end
		local kind = clearKind()
		if FoodBus.postJob == nil or FoodBus.JobDone == nil or kind == nil then
			warnOnce(
				"life",
				"Open tables are not cleared while FoodBus.postJob, FoodBus.JobDone or the ClearOpenTable kind is missing (is Life running?)"
			)
			return
		end
		if jobDone == nil then
			-- lasts as long as this script, as FoodBus.Delivered's connection does
			jobDone = FoodBus.JobDone.Event:Connect(function(done: any)
				onJobDone(kind :: string, done)
			end)
		end
		for _, key in open do
			local anchor = activeAnchor(key)
			if anchor == nil then
				continue
			end
			anchors[key] = anchor
			local rec = clears[key] or TableWatch.newClear()
			clears[key] = rec
			local entries = looseAt(key)
			local near = #entries > 0 and anyoneNear(key)
			if rec.id ~= nil and (near or not TableWatch.current(rec, entries)) then
				cancel(key, rec)
			end
			if TableWatch.clearStep(rec, #entries > 0, near, now, Kit.Food.Open.ClearAfter) then
				post(kind :: string, key, rec, now, entries)
			end
		end
	end

	local bondWorld = FoodBondWorld.new(m, world, st)
	local momentsWorld = EatMomentsWorld.new(m, world)
	-- the tablets' order rows (brief 71): a failure is reported and leaves the rest of the pass alone
	local orderRow = FoodOrderRow.new(m, world, st)
	local function notes(says: Says)
		screens(says)
		xpcall(orderRow.step, function(err: any)
			report("the order rows: " .. tostring(err))
		end)
		clearOpen(world.now())
		bondWorld.step()
	end

	return {
		placeTablet = placeTablet,
		syncPlaceTablets = syncPlaceTablets,
		placeOf = placeOf,
		loose = loose,
		stillLoose = stillLoose,
		notes = notes,
		usePickups = orderRow.usePickups,
		poured = bondWorld.poured,
		eatConnected = function(eat: Inst, meals: Inst)
			bondWorld.eatConnected(eat)
			momentsWorld.eatConnected(eat, meals)
		end,
		checked = bondWorld.checked,
		reset = function()
			orderRow.reset()
			LedgeSpots.reset(ledgeDeps, ledgesWritten)
			setDownsSeen = ""
			bondWorld.reset()
			for key, had in placeTablets do
				syncExtent(key, nil, had.class == Tables.CLASS.Open)
			end
			table.clear(placeTablets)
			for key, rec in clears do
				cancel(key, rec)
			end
			table.clear(clears)
			table.clear(anchors)
		end,
	}
end

return table.freeze(FoodTabletsModule)
