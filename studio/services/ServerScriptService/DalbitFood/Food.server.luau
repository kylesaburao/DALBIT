-- The food loop at the grill tables (phase 6b1, brief 22 stage A: A1, A3 and A4's wiring; docs/detail-notes/6b-design.md
-- decisions 1-23; the runtime contract docs/detail-notes/6b/interfaces.md). Values: Kit.Food (Table, Grill, Eat, Menu,
-- Kitchen, Models); the pure rules are FoodRules, the grills' registry Tables, the live setting Setting.
--
-- At start: the registry (Tables.start: every grill table's grill tagged and its Grill record made; the trench's
-- sections join as they come), each grill table's empty setting registered with Setting (the chunk
-- Kit.Food.Table.SettingPrefix<x>_<y> sharing its model's <x>_<y>, else the nearest unmatched one within SettingReach),
-- the meat's tones published as a Configuration under ReplicatedStorage.DalbitFood (FoodModels.publishTones; Eat
-- publishes Kit.Food.Grill as its GrillJson), Workspace.<Eat.WorkspaceFolder> with Grills, Tables and Tablets, the remote
-- Remotes.<Eat.RemoteGrill> and ServerStorage.<Eat.ServerFolder>.<Table.MealEvent>. Again on a new Building.
--
-- Every Table.Tick:
--   sittings: a grill whose seats have any occupant is sat (Setting.seat lays a place per diner, at their first seat
--   there: a diner who moves seats keeps theirs; CHECK releases it, Setting.release); once
--   none has for SittingGrace, and no player's place is held there (Setting.held: a player away keeps it for
--   Kit.Food.Place.Hold), its sitting ends: Setting.clear, and the table's food and grill pieces go;
--   tablets: one per grill (FoodModels.tablet, attributes GrillKey and Place), at the grill Part's TabletAt CFrame or
--   else at the table's unseated end, with a ProximityPrompt that opens the MENU panel (MenuServer.showMenu) for a
--   player whose place is at that table (Setting.assigned, brief 22 item 32; their client alone shows it);
--   tablet places (Tables.syncPlaces: the tagged Kit.Food.Table.TabletPlaceName Attachments, Tables' header): a tablet
--   at each place's Attachment (its WorldCFrame), its GrillKey the place's key and its Place the place's menu place,
--   with the same prompt for a player seated on one of its seats; built again when the Attachment or its place
--   changes, destroyed when it goes; none for an Attachment with T.TabletPlaceTabletAttribute = false. Every seat of a
--   tablet place also carries its own MENU prompt (the tablet prompt's words and look, tagged T.SeatPromptTag, shown
--   to its occupant alone by ReplicatedStorage.DalbitFood.SeatMenuClient): its occupant's press opens MENU for the
--   seat's key. OpenMenu's `where` at a tablet place is hooks.whereOf's (its title and the seat's number); A place's key has no grill and no setting: no sitting, grill act, laying of a
--   delivered tray, banchan or refill runs for it; its orders, open orders, CHECK, note and meals run as a grill's;
--   meals: a player's sitting at a grill table, from their first sit there to Kit.Food.Place.Hold after they last sat
--   there (their place's hold; SittingGrace at a tablet place, which holds no place); seated at any grill, the meal is
--   their place's table (Setting.placeOf), so it stays there while they sit in another table's chair on an offer or
--   after KEEP, and follows a SWITCH (brief 22 item 38);
--   when it ends it fires MealComplete (player, mealId, { items, bites, checked }) if it had a served ticket and a bite
--   or sip (FoodRules.mealComplete; a bite or sip is a change of the character's SipAt), drops the player's open
--   tickets and closes their panel;
--   open orders: each seated player's tickets at their table go to the panel (MenuServer.showOrders) when a state
--   changes (FoodRules.stateWord), with whether the check was asked for and the open items (the player's, the table's
--   and its seated diners: openAt, which hooks.openOf gives MenuServer to hold an order to the caps); the gift state goes
--   with them (MenuServer.showGifts: whether FoodBus.giftRule is set, and the tables a gift may go to, FoodRules.giftTargets); the tablet's
--   note follows the table's tickets and check (FoodRules.tabletNote).
-- The MENU panel's hooks (MenuServer.hooks): a player orders and asks for the check only at the table they sit at (a
-- grill's or a tablet place's); the panel and the Order remote take the table's place (a tablet place's own, else its
-- tablet's); an order's basket goes to the kitchen as its classes (FoodRules.classes) through FoodBus.order, isPlayer,
-- with the basket as its payload and the table's place as its `place` (a gift's too); a refill item (MenuData's `refill`) in the basket fills the table's banchan dishes again when its
-- tray arrives and lays no new ones; CHECK marks the meal checked, shows THANK YOU and 0 WON on the tablet and takes the
-- table's finished dishes (FoodRules.finished) away; a gift goes to FoodBus.gift from a player seated at another table.
-- A gift's delivered items carry GiftFrom and GiftName, and a GiftCard entry (GiftFrom, GiftName) stands beside the first
-- of them.
-- Delivered trays (FoodBus.Delivered, from Life) at a grill are laid on its table as TableItems entries (data; each client's
-- TableDetail builds them, full near and simple far) in Workspace.<folder>.Tables.<GrillKey>, at the spots Setting.spot
-- gives: FoodRules.layPieces' pieces (the one rule of what a tray lays: a MeatPlate per meat item, a StewPot, a Plate,
-- SojuBottles and a SojuGlass per drink, Banchan dishes or the table's dishes full again), each with a Seed. A grill
-- table's folders (Tables', Grills') carry Centre and Floor (TableItems.table); a tablet place's carry neither (judged
-- per entry). A tray for a tablet place's key is not laid here (6b2 lays FoodRules.layPieces' pieces at the seat).
-- The grill (Remotes.Grill: ("place", key, the MeatPlate entry's id), ("flip" | "take", key, pieceId); anyone seated at
-- that table): the table's Grill record is the truth; each piece is one server Part, its slab (FoodModels.slab: the
-- cut's L by W by Kit.Food.Detail.SlabT), Workspace.<folder>.Grills.<GrillKey>.Piece_<id> on a free spot of the cooking
-- plane, carrying Grill.encode's attributes and MeatClass; the clicks' target and the far look (near clients build the
-- meat on it). A flip turns the slab over about its long axis; a take removes it and lays the piece, frozen, as a Piece
-- entry on the taker's plate (Setting.plateOf's entry). NPC diners and passing staff grill through FoodBus.npcGrill and
-- FoodBus.help (Life calls them); FoodBus.keyOf(seat) is a seat's grill key only (Tables.grillKeyOf: a party with
-- none orders no raw meat) and FoodBus.placeOf(seat) its table's key and place, a grill's or a tablet place's. Grill time is workspace:GetServerTimeNow() (the clients decode by it); the kitchen's
-- is Life's os.clock().
-- A player's tray lays its entries with Owner (their UserId). Moving a place to another table (Setting.onMoved, brief 22
-- item 38): the meal, the held glass or bottle, the player's own drinks (Owner theirs, a Kit.Food.Table.PersonalClasses
-- class) and their open drink orders follow (FoodBus.move: a ticket holding other classes too is split); when the old
-- table is left with nobody seated or held and nobody else sits at the new one (FoodRules.shared), all its open orders,
-- its grill pieces (as many as the new grill holds, the rest onto the player's plate) and its table food follow, and
-- the old table resets to its empty setting. Otherwise the shared things stay and clear as usual.
-- Script at ServerScriptService.DalbitFood.Food. Mirror of studio/services/ServerScriptService/DalbitFood/Food.server.luau
-- in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local T, E, G, MODELS, N = Kit.Food.Table, Kit.Food.Eat, Kit.Food.Grill, Kit.Food.Models, Kit.Grills
local A = Kit.Food.Detail.Attr
local here = script.Parent
local Tables = require(here:WaitForChild("Tables"))
local Setting = require(here:WaitForChild("Setting"))
local FoodRules = require(here:WaitForChild("FoodRules"))
local MenuServer = require(here:WaitForChild("MenuServer"))
local shared = ReplicatedStorage:WaitForChild("DalbitFood")
local Grill = require(shared:WaitForChild("Grill"))
local FoodModels = require(shared:WaitForChild("FoodModels"))
local TableItems = require(shared:WaitForChild("TableItems"))
local npcs = ServerScriptService:WaitForChild("DalbitNpcs")
local FoodBus = require(npcs:WaitForChild("FoodBus"))
local Kitchen = require(npcs:WaitForChild("Kitchen"))

local rng = Random.new()
local function now(): number
	return workspace:GetServerTimeNow()
end

-- plan coordinates of a world point (Kit.world's axes)
local function planOf(v: Vector3): (number, number, number)
	return v.X, -v.Z, v.Y - Kit.Y0
end

-- the plan bearing (degrees) of a world direction
local function bearing(v: Vector3): number
	return math.deg(math.atan2(-v.Z, v.X))
end

local function folder(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

-- ---------------------------------------------------------------- published values
-- the meat's tones (FoodModels.publishTones: FoodTone.publish over its ramp, the Configuration the clients read)
do
	local publishTones = (FoodModels :: any).publishTones
	local ok, err = pcall(function()
		assert(publishTones, "FoodModels has no publishTones")
		publishTones(shared)
	end)
	if not ok then
		warn("Food: the meat's tones were not published: " .. tostring(err))
	end
end

-- ---------------------------------------------------------------- folders, remotes, the meal event
local function fresh(parent: Instance, name: string): Folder
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	return folder(parent, name)
end
local root = fresh(workspace, E.WorkspaceFolder)
local grillsRoot, tablesRoot, tabletsRoot = folder(root, E.GrillsFolder), folder(root, E.TablesFolder),
	folder(root, T.TabletsFolder)
local settingsRoot = folder(root, T.SettingsFolder) -- the live setting's pieces (Setting's), each table's under its key

local remotes = shared:WaitForChild(Kit.Food.Menu.RemotesName)
local grillRemote = remotes:FindFirstChild(E.RemoteGrill)
if not grillRemote then
	grillRemote = Instance.new("RemoteEvent")
	grillRemote.Name = E.RemoteGrill
	grillRemote.Parent = remotes
end

local serverFolder = folder(ServerStorage, E.ServerFolder)
local function event(name: string): BindableEvent
	local old = serverFolder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local e = Instance.new("BindableEvent")
	e.Name = name
	e.Parent = serverFolder
	return e
end
local mealEvent, giftEvent = event(T.MealEvent), event(T.GiftEvent)

-- ---------------------------------------------------------------- per table state (a grill's or a tablet place's)
-- key -> { sat, lastSat, occupied (count), pieces { [id] = slab Part }, shownDown
-- { [id] = side }, spots { [id] = slot index }, nextPlace, tablet }
local state = {}
local function stateOf(key: string)
	local s = state[key]
	if not s then
		s = { sat = false, lastSat = 0, occupied = 0, pieces = {}, shownDown = {}, spots = {}, nextPlace = 0 }
		state[key] = s
	end
	return s
end

-- a table's folder under a root (Tables, Grills), made with its Centre (the cooking plane's) and Floor; a tablet
-- place's (no plane) with neither, so each client judges its entries one by one (TableDetail)
local function keyFolder(root: Instance, key: string): Instance
	local plane = Tables.plane(key)
	return root:FindFirstChild(key) or TableItems.table(root, key, if plane then plane.Position else nil)
end

local function tableFolder(key: string): Instance
	return keyFolder(tablesRoot, key)
end

local function grillFolder(key: string): Instance
	return keyFolder(grillsRoot, key)
end

local function hasFood(key: string): boolean
	return #TableItems.entries(tablesRoot:FindFirstChild(key)) > 0
end

-- the table key (a grill's or a tablet place's) of the seat a player sits on, and the seat
local function seatOf(player: Player): (string?, Seat?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return Tables.ofSeat(seat), seat :: any
end

-- ---------------------------------------------------------------- the food on the table
-- the next spot on the table for a delivered model of a kind (FoodModels.footprint: its radius on the table top): the
-- setting's to give (Setting.spot), clear of the places
local function spotFor(key: string, kind: string, cutKind: string?, n: number?): (number, number, number, number)
	return Setting.spot(key, FoodModels.footprint(kind, cutKind, n))
end

-- the entries laid by the tray being laid now (a gift's are marked with its giver), the table it is laid at, and the
-- gift's payload when it is one
local laid = {}
local layingKey: string? = nil
local layingGift: any = nil

-- lays one of FoodRules.layPieces' pieces at the next spot for its footprint (FoodModels.footprint's kind, cutKind
-- and count), with its attrs and a seed
local function layEntry(key: string, piece): Instance
	local x, y, z, yaw = spotFor(key, piece.kind, piece.cutKind, piece.count)
	local all = { [A.Seed] = rng:NextInteger(1, 1e6) }
	for k, v in piece.attrs do
		all[k] = v
	end
	local entry = TableItems.add(tableFolder(key), piece.recipe, TableItems.pivot(x, y, z, yaw), all)
	table.insert(laid, entry)
	-- a gift's card stands on the spot after its first item's
	if layingGift and #laid == 1 and layingKey then
		local cx, cy, cz, cyaw = spotFor(layingKey, "GiftCard")
		TableItems.add(tableFolder(layingKey), "GiftCard", TableItems.pivot(cx, cy, cz, cyaw),
			{ [A.GiftFrom] = layingGift.giftFrom, [A.GiftName] = layingGift.giftName })
	end
	return entry
end

-- weighted key of { [key] = weight }
local function pick(weights: { [string]: number }): string
	local total, names = 0, {}
	for k, w in weights do
		total += w
		table.insert(names, k)
	end
	table.sort(names)
	local r = rng:NextNumber() * total
	for _, k in names do
		r -= weights[k]
		if r <= 0 then
			return k
		end
	end
	return names[#names]
end

local menuItems = MenuServer.items
local function menuItem(itemKey: string)
	for _, item in menuItems do
		if item.key == itemKey then
			return item
		end
	end
	return nil
end

-- a table's banchan dishes: the setting's, under Settings/<key>, and any laid under Tables/<key>
local function banchanOf(key: string): { Instance }
	local out = {}
	for _, root in { tablesRoot, settingsRoot } do
		for _, entry in TableItems.entries(root:FindFirstChild(key)) do
			if entry:GetAttribute(A.FoodKind) == "Banchan" then
				table.insert(out, entry)
			end
		end
	end
	return out
end

-- a delivered tray on its grill table: FoodRules.layPieces' pieces at the setting's spots, and the table's banchan
-- dishes full again when it says so
local function lay(tray)
	table.clear(laid)
	local key = tray.key
	if type(key) ~= "string" or not Tables.grillOf(key) then
		return
	end
	local payload = tray.payload
	layingKey = key
	layingGift = if type(payload) == "table" and payload.giftFrom ~= nil then payload else nil
	local dishes = banchanOf(key)
	local pieces, refill, unknown = FoodRules.layPieces(tray, menuItems, Kit, #dishes > 0, pick)
	if #unknown > 0 then
		warn("Food: no laying rule for " .. table.concat(unknown, ", ") .. " at " .. key)
	end
	if refill then
		for _, entry in dishes do
			TableItems.set(entry, { [A.Level] = MODELS.Levels[1] })
		end
	end
	for _, piece in pieces do
		layEntry(key, piece)
	end
	-- a player's tray: each entry carries its orderer's UserId (their own drinks follow them to another table)
	local owner = tray.owner
	if typeof(owner) == "Instance" and owner:IsA("Player") then
		for _, entry in laid do
			TableItems.set(entry, { [A.Owner] = owner.UserId })
		end
	end
end

-- ---------------------------------------------------------------- the grill's mirrors
-- the spots of a grill's cooking area for its largest cut (FoodRules.grillSpots, GrillGap between), nearest the centre
-- first; the grill holds no more pieces than it has spots (its record's cap)
local spotCache = {}
local function spotsOf(key: string): { Vector3 }
	if spotCache[key] then
		return spotCache[key]
	end
	local _, r, half, round = Tables.plane(key)
	local L, W = 0, 0
	for _, cut in MODELS.Cuts do
		L, W = math.max(L, cut.L), math.max(W, cut.W)
	end
	local out = {}
	for _, at in FoodRules.grillSpots(round == true, r :: number, (half :: Vector2).X, (half :: Vector2).Y, L + T.GrillGap,
		W + T.GrillGap) do
		table.insert(out, Vector3.new(at.x, 0, at.z))
	end
	if #out == 0 then
		out = { Vector3.zero } -- a grill smaller than one piece takes one, at its centre
	end
	local rec = Tables.grillOf(key)
	if rec then
		rec.cap = math.min(rec.cap, #out)
	end
	spotCache[key] = out
	return out
end

local function encode(inst: Instance, piece)
	for k, v in Grill.encode(piece) do
		inst:SetAttribute(k, v)
	end
end

-- the meat's tone class of a piece: its menu item's (MenuData's `meat`) when it names one, else its cut's
local function meatClassOf(piece): string
	local item = menuItem(piece.cut)
	return (item and item.meat) or MODELS.Cuts[T.CutKind[piece.cls]].Class
end

-- the piece's slab, side 1 down, its foot at plan (x, y, z) turned by yaw
local function buildPiece(parent: Instance, piece, x: number, y: number, z: number, yaw: number): BasePart
	local cutKind = T.CutKind[piece.cls]
	local class = meatClassOf(piece)
	local cf = TableItems.pivot(x, y, z, yaw) * CFrame.new(0, Kit.Food.Detail.SlabT[cutKind] / 2, 0)
	local slab = FoodModels.slab(parent, "Piece_" .. piece.id, cutKind, class, cf)
	slab:SetAttribute(A.MeatClass, class)
	encode(slab, piece)
	return slab
end

local function mirrorPlace(key: string, piece)
	local s = stateOf(key)
	local plane = Tables.plane(key) :: CFrame
	local used = {}
	for _, i in s.spots do
		used[i] = true
	end
	local spots = spotsOf(key)
	local at = 1
	for i = 1, #spots do
		if not used[i] then
			at = i
			break
		end
	end
	s.spots[piece.id] = at
	local x, y, z = planOf(plane:PointToWorldSpace(spots[at]))
	s.pieces[piece.id] = buildPiece(grillFolder(key), piece, x, y, z, bearing(plane.RightVector))
	s.shownDown[piece.id] = 1
end

local function mirrorUpdate(key: string, piece)
	local s = stateOf(key)
	local slab = s.pieces[piece.id]
	if not slab then
		return
	end
	encode(slab, piece)
	if s.shownDown[piece.id] ~= piece.down then
		slab.CFrame *= CFrame.Angles(math.pi, 0, 0) -- over about its long axis, through its middle
		s.shownDown[piece.id] = piece.down
	end
end

local function forget(key: string, id: number)
	local s = stateOf(key)
	if s.pieces[id] then
		s.pieces[id]:Destroy()
	end
	s.pieces[id], s.shownDown[id], s.spots[id] = nil, nil, nil
end

-- a taken piece on the taker's plate, frozen: a Piece entry at the plate's well, its Down side down; nowhere when the
-- seat has no plate
local function onPlate(key: string, piece, seat: Seat?)
	local plate = seat and Setting.plateOf(key, seat)
	local pivot = plate and plate:GetAttribute(A.Pivot)
	if typeof(pivot) ~= "CFrame" then
		return
	end
	local v = MODELS.Plate
	local x, y, z = planOf(pivot.Position)
	local attrs = Grill.encode(piece)
	attrs[A.FoodKind], attrs[A.FoodItem], attrs[A.MeatClass] = E.Piece, piece.cut, meatClassOf(piece)
	attrs[A.Seed] = piece.id
	local entry = TableItems.add(tableFolder(key), "Piece", TableItems.pivot(x, y, z + v.FootH + v.WellT,
		rng:NextNumber() * 360), attrs)
	TableItems.seat(entry, seat) -- whose plate it is on: it goes when that diner's place ends (placeEnded)
end

-- the grill's three acts, on its record and its mirrors; each returns the piece, or nil
local GrillAct = {}
function GrillAct.place(key: string, id: any): any?
	local rec = Tables.grillOf(key)
	local f = tablesRoot:FindFirstChild(key)
	local source = rec and f and type(id) == "string" and f:FindFirstChild(id)
	if not source or source:GetAttribute(A.FoodKind) ~= "Meat" then
		return nil
	end
	local left = source:GetAttribute(A.Pieces) or 0
	local cls = source:GetAttribute(A.Class)
	if left <= 0 or not G.Classes[cls] then
		return nil
	end
	local piece = Grill.place(rec, source:GetAttribute(A.FoodItem) or "", cls, now())
	if not piece then
		return nil -- the grill is full
	end
	if left <= 1 then
		TableItems.remove(source)
	else
		TableItems.set(source, { [A.Pieces] = left - 1 })
	end
	mirrorPlace(key, piece)
	return piece
end
function GrillAct.flip(key: string, id: any): any?
	local rec = Tables.grillOf(key)
	local piece = rec and type(id) == "number" and Grill.flip(rec, id, now())
	if piece then
		mirrorUpdate(key, piece)
	end
	return piece or nil
end
function GrillAct.take(key: string, id: any, seat: Seat?): any?
	local rec = Tables.grillOf(key)
	local piece = rec and type(id) == "number" and Grill.take(rec, id, now())
	if piece then
		forget(key, piece.id)
		onPlate(key, piece, seat)
	end
	return piece or nil
end

-- a player's grill act: seated at that table (the contract: anyone seated there, any piece)
local lastGrill = {}
grillRemote.OnServerEvent:Connect(function(player: Player, action: any, key: any, arg: any)
	if type(action) ~= "string" or not GrillAct[action] or type(key) ~= "string" then
		return
	end
	local t = os.clock()
	if t - (lastGrill[player] or -math.huge) < E.Gaps.grill then
		return
	end
	lastGrill[player] = t
	local seatKey, seat = seatOf(player)
	if seatKey ~= key then
		return
	end
	local ok, err = pcall(GrillAct[action], key, arg, seat)
	if not ok then
		warn("Food: grill " .. action .. " at " .. key .. ": " .. tostring(err))
	end
end)

-- ---------------------------------------------------------------- NPC diners and staff at the grill (Life calls these)
local function occupiedSeats(key: string): { Seat }
	local out = {}
	for _, seat in Tables.seatsOf(key) do
		if seat.Occupant then
			table.insert(out, seat)
		end
	end
	return out
end

local function meatPlate(key: string): Instance?
	for _, entry in TableItems.entries(tablesRoot:FindFirstChild(key)) do
		if entry:GetAttribute(A.FoodKind) == "Meat" and (entry:GetAttribute(A.Pieces) or 0) > 0 then
			return entry
		end
	end
	return nil
end

local function npcGrill(key: string, r: Random): { any }
	local rec = Tables.grillOf(key)
	if not rec then
		return {}
	end
	local s, t, done = stateOf(key), now(), {}
	if #rec.pieces < T.NpcOnGrill and t >= s.nextPlace then
		local source = meatPlate(key)
		if source and GrillAct.place(key, source.Name) then
			table.insert(done, { kind = "place" })
			s.nextPlace = t + r:NextNumber(T.NpcPlaceGap[1], T.NpcPlaceGap[2])
		end
	end
	for _, a in Grill.npcStep(rec, t, r, G) do
		if a.kind == "flip" and GrillAct.flip(key, a.id) then
			table.insert(done, a)
		elseif a.kind == "take" then
			local seats = occupiedSeats(key)
			local seat = if #seats > 0 then seats[r:NextInteger(1, #seats)] else nil
			if GrillAct.take(key, a.id, seat) then
				table.insert(done, a)
			end
		elseif a.kind == "burn" then
			table.insert(done, a)
		end
	end
	return done
end

local function help(key: string): any?
	local rec = Tables.grillOf(key)
	local a = rec and Grill.helpStep(rec, now(), G)
	if a and GrillAct.flip(key, a.id) then
		return a
	end
	return nil
end

-- ---------------------------------------------------------------- tablets
-- where the tablet's foot stands, turned as the diners face (a world CFrame): the grill Part's TabletAt, else the
-- table's unseated end: the long axis is the one its seats spread less across; the end is the top's furthest reach
-- along it (the parts whose top is the table top), TabletInset in, turned as a diner facing that end
local function tabletSpot(key: string): CFrame?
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
	local sx, sz = 0, 0
	for _, seat in Tables.seatsOf(key) do
		local d = seat.Position - centre
		sx += math.abs(d.X)
		sz += math.abs(d.Z)
	end
	local along = if sx > sz then Vector3.zAxis else Vector3.xAxis
	local reach = 0
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= N.Tag then
			local cf, size = p.CFrame, p.Size
			local half = Vector3.new(
				math.abs(cf.XVector.X) * size.X + math.abs(cf.YVector.X) * size.Y + math.abs(cf.ZVector.X) * size.Z,
				math.abs(cf.XVector.Y) * size.X + math.abs(cf.YVector.Y) * size.Y + math.abs(cf.ZVector.Y) * size.Z,
				math.abs(cf.XVector.Z) * size.X + math.abs(cf.YVector.Z) * size.Y + math.abs(cf.ZVector.Z) * size.Z) / 2
			if math.abs(p.Position.Y + half.Y - topY) <= Kit.Detail.GRATE_DROP / 2 then
				reach = math.max(reach, math.abs((p.Position - centre):Dot(along)) + math.abs(half:Dot(along)))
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

-- a table's tablet at `at` (its foot, turned as its diners face), carrying the table's key (Kit.Grills.Key) and its menu
-- place, with its note and its MENU prompt; it becomes the key's state's tablet
local function buildTablet(key: string, at: CFrame, place: string)
	local s = stateOf(key)
	-- built unturned at its spot, then pivoted onto the CFrame (its pivot is its foot)
	local x, y, z = planOf(at.Position)
	local built = FoodModels.tablet(tabletsRoot, x, y, z, 0)
	built.model:PivotTo(at)
	built.model.Name = "Tablet_" .. key
	built.model:SetAttribute(N.Key, key)
	built.model:SetAttribute(Kit.Food.Menu.PlaceAttribute, place)
	-- the tablet's note: a line or two of words on its screen (FoodModels.note), off until there is one
	s.note, s.noteText = FoodModels.note(built.screen), nil
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = T.PromptName
	prompt.ActionText = T.ActionText
	prompt.ObjectText = T.ObjectText
	prompt.HoldDuration = T.HoldDuration
	prompt.MaxActivationDistance = T.Distance
	prompt.RequiresLineOfSight = false
	prompt.Parent = built.tablet
	prompt.Triggered:Connect(function(player: Player)
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		-- only the table's diners (item 32: their place is there, seated or away within its hold), or at a tablet place
		-- (which holds no place) a player seated on its seats; the clients hide it from everyone else (PlaceClient)
		local mine = if Tables.placeOf(key) then seatOf(player) == key else Setting.assigned(player, key)
		if mine and rootPart
			and (rootPart.Position - built.tablet.Position).Magnitude <= T.Distance + T.Reach then
			MenuServer.showMenu(player, key)
		end
	end)
	s.tablet = built.model
end

-- a grill's tablet: at its spot (tabletSpot), listing the default place's menu
local function placeTablet(key: string)
	stateOf(key).tablet = false -- tried: a table with no spot gets none
	local at = tabletSpot(key)
	if at then
		buildTablet(key, at, Kit.Food.Menu.DefaultPlace)
	end
end

-- the tablet places' tablets (Tables.syncPlaces): one at each place's Attachment (its WorldCFrame), listing its place's
-- menu, but none where the Attachment says T.TabletPlaceTabletAttribute = false (Tables.hasTablet); built again when
-- its Attachment, place or that attribute changes, and gone with its place; then the seats' MENU prompts
local placeTablets: { [string]: { anchor: Attachment, place: string, tablet: boolean } } = {}
-- every tablet place seat's own MENU prompt (the tablet prompt's words and look, tagged T.SeatPromptTag; SeatMenuClient
-- shows it to the seat's occupant alone): a press by the seat's occupant opens MENU for the key it was made for while
-- the seat is still that key's. Seat -> { prompt, key }
local seatPrompts: { [Seat]: { prompt: ProximityPrompt, key: string } } = {}
local function seatPrompt(seat: Seat, key: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = T.PromptName
	prompt.ActionText = T.ActionText
	prompt.ObjectText = T.ObjectText
	prompt.HoldDuration = T.HoldDuration
	prompt.MaxActivationDistance = T.Distance
	prompt.RequiresLineOfSight = false
	prompt:AddTag(T.SeatPromptTag)
	prompt.Triggered:Connect(function(player: Player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and seat.Occupant == humanoid and Tables.ofSeat(seat) == key then
			MenuServer.showMenu(player, key)
		end
	end)
	prompt.Parent = seat
	return prompt
end

local function syncSeatPrompts()
	local want: { [Seat]: string } = {}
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

local function syncPlaceTablets()
	Tables.syncPlaces()
	local live = {}
	for _, key in Tables.places() do
		live[key] = true
		local anchor, place = Tables.anchorOf(key) :: Attachment, Tables.placeOf(key) :: string
		local tablet = Tables.hasTablet(key)
		local had = placeTablets[key]
		if not had or had.anchor ~= anchor or had.place ~= place or had.tablet ~= tablet then
			local s = state[key]
			if s and s.tablet then
				s.tablet:Destroy()
			end
			state[key] = nil
			-- tried once: a failed build is not retried every pass
			placeTablets[key] = { anchor = anchor, place = place, tablet = tablet }
			if tablet then
				local ok, err = pcall(buildTablet, key, anchor.WorldCFrame, place)
				if not ok then
					warn("Food: the tablet at " .. key .. ": " .. tostring(err))
				end
			end
		end
	end
	syncSeatPrompts()
	for key in placeTablets do
		if not live[key] then
			local s = state[key]
			if s and s.tablet then
				s.tablet:Destroy()
			end
			state[key], placeTablets[key] = nil, nil
		end
	end
end

-- ---------------------------------------------------------------- the empty settings of the grill tables
local function matchSettings(building: Instance)
	local chunks, byName = {}, {}
	for _, d in building:GetDescendants() do
		if d:IsA("Model") and string.sub(d.Name, 1, #T.SettingPrefix) == T.SettingPrefix then
			table.insert(chunks, d)
			byName[d.Name] = byName[d.Name] or {}
			table.insert(byName[d.Name], d)
		end
	end
	local taken = {}
	local function nearest(list, at: Vector3, reach: number): Model?
		local best, bestD = nil, reach
		for _, c in list do
			if not taken[c] then
				local d = (c:GetBoundingBox().Position - at).Magnitude
				if d <= bestD then
					best, bestD = c, d
				end
			end
		end
		return best
	end
	-- named matches first, so a singleton's distance match never takes a named table's chunk
	local later = {}
	for _, key in Tables.all() do
		local model = Tables.modelOf(key)
		local plane = Tables.plane(key)
		if model and plane then
			local name = FoodRules.settingName(model.Name, T)
			local chunk = name and byName[name] and nearest(byName[name], plane.Position, math.huge)
			if chunk then
				taken[chunk] = key
			else
				table.insert(later, key)
			end
		end
	end
	for _, key in later do
		local chunk = nearest(chunks, (Tables.plane(key) :: CFrame).Position, T.SettingReach)
		if chunk then
			taken[chunk] = key
		elseif not Setting.registered(key) then -- a setting marked SettingOf (Setting.start) needs no chunk
			warn("Food: no empty setting found for " .. key)
		end
	end
	for chunk, key in taken do
		local parts = {}
		for _, p in chunk:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(parts, p)
			end
		end
		Setting.register(key, parts)
	end
end

-- ---------------------------------------------------------------- sittings
local function clearTable(key: string)
	local rec = Tables.grillOf(key)
	if rec then
		for _, p in table.clone(rec.pieces) do
			Grill.take(rec, p.id, now())
		end
	end
	local s = stateOf(key)
	for id in table.clone(s.pieces) do
		forget(key, id)
	end
	for _, entry in TableItems.entries(tablesRoot:FindFirstChild(key)) do
		TableItems.remove(entry)
	end
end

local function sittings(t: number)
	for _, key in Tables.all() do
		local s = stateOf(key)
		local n = #occupiedSeats(key)
		if n > 0 then
			-- every pass while sat: a diner who sat down since gets a plate (it lays only the missing ones)
			s.sat = true
			Setting.seat(key, t)
			s.lastSat = t
		elseif s.sat and Setting.held(key) then
			-- a player's place is held while they are away (Kit.Food.Place.Hold): the sitting stays, the table is kept
			Setting.seat(key, t)
		elseif s.sat and t - s.lastSat >= T.SittingGrace then
			s.sat = false
			Setting.clear(key)
			clearTable(key)
		end
		s.occupied = n
		if s.tablet == nil then
			placeTablet(key)
		end
	end
end

-- ---------------------------------------------------------------- meals and the players' orders
local giftCount = 0 -- gifts sent: each its own ticket owner
-- player -> { key, startMs, items { [itemKey] = n }, bites, served, checked, billed (a server was asked to bring the check), lastAt, sent (the orders last sent) }
local meals = {}

local function endMeal(player: Player)
	local meal = meals[player]
	if not meal then
		return
	end
	meals[player] = nil
	if FoodRules.mealComplete(meal) then
		mealEvent:Fire(player, FoodRules.mealId(meal.key, player.UserId, meal.startMs),
			{ items = meal.items, bites = meal.bites, checked = meal.checked })
	end
	if FoodBus.kitchen then
		-- only the meal's table's: food orders left at another table by a move of their place are that table's (item 38)
		Kitchen.drop(FoodBus.kitchen, player, meal.key)
	end
	if player.Parent then
		MenuServer.showMenu(player, nil)
	end
end

-- The items a player has open at the table `key` (brief 22 item 30): over their tickets there that the panel lists (a
-- state word: sent, cooking, chef's plate or on its way), each ticket's share of its order's basket; a delivered ticket
-- has no state word and frees its items. A gift's ticket is not the player's (its owner is the gift's), so it is not
-- counted.
local function openItems(player: Player, key: string): number
	local n = 0
	if FoodBus.kitchen then
		for _, ticket in Kitchen.of(FoodBus.kitchen, player) do
			local payload = ticket.payload
			if ticket.key == key and type(payload) == "table" and type(payload.basket) == "table"
				and FoodRules.stateWord(ticket.state, T, ticket.chefPlate) then
				for _, count in FoodRules.basketOf(payload.basket, menuItems, ticket.items, T) do
					n += count
				end
			end
		end
	end
	return n
end

-- The open items at the table `key` for `player` (MenuData's Open, what MenuServer holds an order to and the panel
-- counts): the player's, the table's (every player whose meal is at that table, and the player), and its diners seated
-- now (its occupied seats, a grill's or a tablet place's). `tables` caches the table's count per key within one pass.
local function openAt(player: Player, key: string, tables: { [string]: number }?): { player: number, table: number, seated: number }
	local mine = openItems(player, key)
	local all = tables and tables[key]
	if all == nil then
		all = 0
		for other, meal in meals do
			if meal.key == key and other ~= player then
				all += openItems(other, key)
			end
		end
		all += mine
		if tables then
			tables[key] = all
		end
	end
	return { player = mine, table = all, seated = #occupiedSeats(key) }
end

-- Sends the player's open orders at their table (whether the check was asked for, and the open items `open`) when they
-- changed; returns whether any is on its way to the table.
local function openOrders(player: Player, meal, open): boolean
	local onItsWay = false
	local list, sig = {}, {}
	if FoodBus.kitchen then
		for _, ticket in Kitchen.of(FoodBus.kitchen, player) do
			local payload = ticket.payload
			if ticket.key == meal.key and type(payload) == "table" and type(payload.basket) == "table" then
				local word = FoodRules.stateWord(ticket.state, T, ticket.chefPlate)
				if word then
					table.insert(list, { id = ticket.id, items = FoodRules.basketOf(payload.basket, menuItems, ticket.items, T),
						state = word })
					table.insert(sig, ticket.id .. word)
					onItsWay = onItsWay or word == Kit.Food.Menu.TabletNoteState
				end
			end
		end
	end
	table.insert(sig, tostring(meal.checked))
	table.insert(sig, open.player .. "/" .. open.table .. "/" .. open.seated)
	local signature = table.concat(sig, ",")
	if signature ~= meal.sent then
		meal.sent = signature
		MenuServer.showOrders(player, meal.key, list, meal.checked, open)
	end
	return onItsWay
end

-- Sends the player the gift state: whether gifts are on and the tables a gift may go to, when it changed. `rows` lists
-- every grill { key, seated, number }.
local function openGifts(player: Player, meal, rows)
	local on = FoodBus.giftRule ~= nil
	local targets = if on then FoodRules.giftTargets(rows, meal.key, Kit.Food.Menu) else {}
	local signature = FoodRules.giftSignature(on, targets)
	if signature ~= meal.giftSent then
		meal.giftSent = signature
		MenuServer.showGifts(player, on, targets)
	end
end

-- every grill's { key, seated (the diners on its seats), number (its plate's: Setting.numberOf) }, for the gift lists
local function grillRows(): { any }
	local rows = {}
	for _, key in Tables.all() do
		table.insert(rows, { key = key, seated = #occupiedSeats(key), number = Setting.numberOf(key) })
	end
	return rows
end

-- the tablets' notes: each table's tablet shows what its seated players' meals say (FoodRules.tabletNote), set when it
-- changes. `says` is key -> { onItsWay, checked } over the meals seated now.
local function tabletNotes(says: { [string]: { onItsWay: boolean, checked: boolean } })
	for key, s in state do
		if s.note then
			local say = says[key]
			local lines = FoodRules.tabletNote(say ~= nil and say.onItsWay, say ~= nil and say.checked, Kit.Food.Menu)
			local text = if lines then table.concat(lines, "\n") else ""
			if text ~= s.noteText then
				s.noteText = text
				FoodModels.setNote(s.note, lines)
			end
		end
	end
end

local function mealsStep(t: number)
	local says, rows, tables = {}, nil, {}
	for _, player in Players:GetPlayers() do
		-- at a grill the meal is the player's place's (Setting.placeOf), so it follows a SWITCH and stays at their table
		-- while they sit in another's chair on an offer or after KEEP (item 38); a tablet place keeps the seated rule
		local seatKey = seatOf(player)
		local key = if seatKey and not Tables.placeOf(seatKey) then Setting.placeOf(player) or seatKey else seatKey
		local meal = meals[player]
		if key and meal and meal.key ~= key then
			endMeal(player)
			meal = nil
		end
		if key and not meal then
			meal = { key = key, startMs = math.floor(t * 1000), items = {}, bites = 0, served = 0, checked = false, billed = false,
				lastAt = t, sent = nil }
			meals[player] = meal
		end
		if meal then
			if key == meal.key then
				meal.lastAt = t
				local onItsWay = openOrders(player, meal, openAt(player, key, tables))
				rows = rows or grillRows()
				openGifts(player, meal, rows)
				local say = says[key] or { onItsWay = false, checked = false }
				say.onItsWay, say.checked = say.onItsWay or onItsWay, say.checked or meal.checked
				says[key] = say
			elseif t - meal.lastAt >= (if Tables.placeOf(meal.key) then T.SittingGrace else Kit.Food.Place.Hold) then
				-- the meal lasts while their place holds (a tablet place holds none)
				endMeal(player)
			end
		end
	end
	tabletNotes(says)
end

-- a bite or sip: the character's SipAt changes (the Eat slice sets it)
local function watch(player: Player, character: Model)
	character:GetAttributeChangedSignal(E.SipAtAttribute):Connect(function()
		local meal = meals[player]
		if meal then
			meal.bites += 1
		end
	end)
end
local function joined(player: Player)
	if player.Character then
		watch(player, player.Character)
	end
	player.CharacterAdded:Connect(function(c)
		watch(player, c)
	end)
end
for _, p in Players:GetPlayers() do
	joined(p)
end
Players.PlayerAdded:Connect(joined)
Players.PlayerRemoving:Connect(function(player)
	local ok, err = pcall(endMeal, player)
	if not ok then
		warn("Food: " .. player.Name .. "'s meal: " .. tostring(err))
	end
	lastGrill[player] = nil
	Setting.equip(player, nil)
	Setting.leave(player)
end)

-- the MENU panel's hooks
local hooks = MenuServer.hooks
function hooks.mayOrderAt(player: Player, key: string): boolean
	return (seatOf(player)) == key
end
-- the check: seated there, or their place is there (a CHECK the server takes just after its diner stood still reaches
-- the meal, item 41)
function hooks.mayCheckAt(player: Player, key: string): boolean
	return (seatOf(player)) == key or Setting.assigned(player, key)
end
local function toKitchen(player: Player, key: string, items, payload)
	local _, seat = seatOf(player)
	if not FoodBus.order then
		warn("Food: no kitchen running for " .. player.Name .. "'s order")
		return
	end
	local tickets = FoodBus.order({ owner = player, key = key, seat = seat, items = items, payload = payload,
		place = hooks.placeOf(key) })
	if not tickets then
		warn("Food: " .. key .. " is at no table the house serves")
	end
end
function hooks.onOrder(player: Player, key: string, basket: { [string]: number })
	-- an order at their place: a place re-taken after a CHECK holds again (item 41: Setting.ordered, on builder1's
	-- 40-builder1 until item 36's Build lands; until then Setting has no such call)
	if Setting.ordered then
		Setting.ordered(player, key)
	end
	toKitchen(player, key, FoodRules.classes(basket, menuItems, T), { basket = basket })
end
-- the place a table serves: a tablet place's own, else its tablet's, else the default
function hooks.placeOf(key: string): string
	local s = state[key]
	local tablet = s and s.tablet
	return Tables.placeOf(key) or (tablet and tablet:GetAttribute(Kit.Food.Menu.PlaceAttribute))
		or Kit.Food.Menu.DefaultPlace
end
-- the panel's title row at a tablet place (OpenMenu's where): its own words or its place's, and the player's seat's
-- number among its seats; nil at a grill (the panel reads the player's Dine there)
function hooks.whereOf(player: Player, key: string)
	local place = Tables.placeOf(key)
	if not place then
		return nil
	end
	local _, seat = seatOf(player)
	return FoodRules.where(Tables.titleOf(key), place, Tables.seatsOf(key), seat, Kit.Food.Menu)
end
-- the open items an order is held to (MenuData.full): counted now, so the player's last order is in them
function hooks.openOf(player: Player, key: string)
	return openAt(player, key)
end
-- a panel opened: its orders and gifts go out again at the next pass
function hooks.onOpen(player: Player, _key: string)
	local meal = meals[player]
	if meal then
		meal.sent, meal.giftSent = nil, nil
	end
end

-- the finished dishes, glasses and plates on a table go (what a server clearing the table takes)
local function clearFinished(key: string)
	for _, entry in TableItems.entries(tablesRoot:FindFirstChild(key)) do
		if FoodRules.finished(entry:GetAttribute(A.Level), entry:GetAttribute(A.Fill), entry:GetAttribute(A.Pieces),
			MODELS.Levels) then
			TableItems.remove(entry)
		end
	end
end
-- the check (decision 41), asked for once a sitting: the tablet and the panel show it at the next pass, and the table is
-- cleared; a server brings it (FoodBus.bill). A press while the bill is not yet posted (no server covered the table, or
-- the player had no seat) asks for it again
function hooks.onCheck(player: Player, key: string)
	local meal = meals[player]
	if not (meal and meal.key == key) then
		return
	end
	-- where the check is brought: their seat there, or, stood already, their place's seat (read before the release)
	local seatKey, seat = seatOf(player)
	if seatKey ~= key then
		local placeKey, placeSeat = Setting.placeOf(player)
		seat = if placeKey == key then placeSeat else nil
	end
	if not meal.checked then
		meal.checked = true
		meal.sent = nil
		Setting.release(key, player) -- their place is no longer theirs (item 27)
		clearFinished(key)
	end
	if not meal.billed then
		meal.billed = FoodBus.bill ~= nil and seat ~= nil and FoodBus.bill(seat) == true
	end
end
-- a gift to another table's seated party (FoodBus.gift runs the rule 6c sets)
function hooks.onGift(player: Player, toKey: string, itemKey: string): (boolean, string?)
	local reason = FoodRules.giftRefusal((seatOf(player)), toKey)
	if reason then
		return false, reason
	end
	return FoodBus.gift(player, toKey, itemKey)
end

-- the Players seated at a grill
local function seatedPlayers(key: string): { Player }
	local out = {}
	for _, seat in occupiedSeats(key) do
		local player = Players:GetPlayerFromCharacter(seat.Occupant.Parent)
		if player then
			table.insert(out, player)
		end
	end
	return out
end

-- a gift (FoodBus.gift, past its rule): a ticket for a table with a seated party, at player priority
FoodBus.sendGift = function(from: Player, key: string, itemKey: string, payload): (boolean, string?)
	if not Tables.grillOf(key) then
		return false, "NotATable"
	end
	local seats = occupiedSeats(key)
	if #seats == 0 then
		return false, "NobodySeated"
	end
	if not menuItem(itemKey) then
		return false, "UnknownItem"
	end
	if not FoodBus.order then
		return false, "NotRunning"
	end
	giftCount += 1
	local tickets = FoodBus.order({ owner = "Gift:" .. from.UserId .. ":" .. giftCount, key = key, seat = seats[1],
		items = FoodRules.classes({ [itemKey] = 1 }, menuItems, T), payload = payload, isPlayer = true,
		place = hooks.placeOf(key) })
	return tickets ~= nil, if tickets then nil else "NotServed"
end

FoodBus.Delivered.Event:Connect(function(tray)
	local ok, err = pcall(lay, tray)
	if not ok then
		warn("Food: laying a tray at " .. tostring(tray.key) .. ": " .. tostring(err))
	end
	local payload = tray.payload
	if ok and type(payload) == "table" and payload.giftFrom ~= nil then
		for _, entry in laid do
			TableItems.set(entry, { [A.GiftFrom] = payload.giftFrom, [A.GiftName] = payload.giftName })
		end
		local itemKey = type(payload.basket) == "table" and next(payload.basket)
		giftEvent:Fire(payload.giftFrom, tray.key, itemKey, seatedPlayers(tray.key))
	end
	-- a player's tray counts toward their meal wherever it was laid (an order left at the old table after a move)
	local player = tray.owner
	local meal = typeof(player) == "Instance" and meals[player]
	if meal then
		meal.served += 1
		if type(tray.payload) == "table" and type(tray.payload.basket) == "table" then
			for itemKey, n in FoodRules.basketOf(tray.payload.basket, menuItems, tray.items, T) do
				meal.items[itemKey] = (meal.items[itemKey] or 0) + n
			end
		end
	end
end)

-- ---------------------------------------------------------------- moving a place (brief 22 item 38)
-- An entry laid again on another table: under its Tables folder, at the spot Setting gives its footprint
-- (FoodRules.footprintOf, as layPieces gives it), its Pivot there; a later put-back of a held one lands there. One with
-- no footprint (FoodModels.footprint knows no such kind) stays where it is, with a warning.
local function relayEntry(entry: Instance, toKey: string)
	local kind, cutKind, n = FoodRules.footprintOf(entry:GetAttributes(), T, A)
	local ok, x, y, z, yaw = pcall(spotFor, toKey, kind, cutKind, n)
	if not ok then
		warn("Food: " .. tostring(kind) .. " " .. entry.Name .. " has no spot at " .. toKey .. ": " .. tostring(x))
		return
	end
	TableItems.set(entry, { [A.Pivot] = TableItems.pivot(x, y, z, yaw) })
	entry.Parent = tableFolder(toKey)
end

-- Setting.onMoved: the player's place went from table fromKey to toSeat at table toKey (Setting moved the setting and
-- the pieces on their plate). Their meal follows; what is in their hand and their own drinks (FoodRules.personal) go
-- to the new table; their open drink orders follow (FoodRules.ticketMove, FoodBus.move). When the old table's shared
-- things follow too (FoodRules.shared): every open order there, the grill's pieces (Grill.adopt while the new grill has
-- room, the rest onto the player's plate as taken pieces), and the table's food at the new table's spots (banchan
-- only where it has no dishes); then the old table resets to its empty setting.
local function placeMoved(player: Player, fromKey: string, toKey: string, toSeat: Seat, info)
	local meal = meals[player]
	if meal and meal.key == fromKey then
		meal.key = toKey
		meal.sent, meal.giftSent = nil, nil
	end
	-- a panel open at the old table goes on at the new one, so its orders and CHECK reach this meal
	MenuServer.follow(player, fromKey, toKey)
	local shared = FoodRules.shared(info, Setting.held(fromKey))
	-- open orders
	local k = FoodBus.kitchen
	if k and FoodBus.move then
		local place = hooks.placeOf(toKey)
		for _, ticket in table.clone(k.tickets) do
			if ticket.key == fromKey then
				local how, classes = FoodRules.ticketMove(ticket, player, shared, T)
				if how then
					FoodBus.move(ticket, classes, toKey, toSeat, place)
				end
			end
		end
	end
	-- what is in their hand: a glass or bottle from the old table's food goes with them (the place glass went with
	-- the setting); the held copy names the table its entry is at now
	local character = player.Character
	local copy = character and character:FindFirstChild(E.HeldName)
	local heldId = copy and copy:GetAttribute(A.ItemId)
	if heldId then
		local fromFolder = tablesRoot:FindFirstChild(fromKey)
		local entry = fromFolder and fromFolder:FindFirstChild(heldId)
		if entry then
			relayEntry(entry, toKey)
		end
		entry = TableItems.find(toKey, heldId)
		if entry then
			copy:SetAttribute(A.TableKey, toKey)
		end
	end
	-- their own drinks (not in another diner's hand)
	for _, entry in TableItems.entries(tablesRoot:FindFirstChild(fromKey)) do
		if entry:GetAttribute(A.Held) ~= true
			and FoodRules.personal(entry:GetAttributes(), player.UserId, menuItems, T, A) then
			relayEntry(entry, toKey)
		end
	end
	if not shared then
		return
	end
	local fromRec, toRec = Tables.grillOf(fromKey), Tables.grillOf(toKey)
	if fromRec and toRec then
		spotsOf(toKey) -- the new grill's cap: no more pieces than its spots
		local t = now()
		local ids = {}
		for _, piece in fromRec.pieces do
			table.insert(ids, piece.id)
		end
		table.sort(ids)
		for _, id in ids do
			local piece = Grill.take(fromRec, id, t)
			forget(fromKey, id)
			local adopted = piece and Grill.adopt(toRec, piece, t)
			if adopted then
				mirrorPlace(toKey, adopted)
			elseif piece then
				onPlate(toKey, piece, toSeat)
			end
		end
	end
	local hasDishes = #banchanOf(toKey) > 0
	for _, entry in TableItems.entries(tablesRoot:FindFirstChild(fromKey)) do
		local kind = entry:GetAttribute(A.FoodKind)
		if entry:GetAttribute(A.Held) ~= true and kind ~= E.Piece and not (kind == "Banchan" and hasDishes) then
			relayEntry(entry, toKey)
		end
	end
	stateOf(fromKey).sat = false
	Setting.clear(fromKey)
	clearTable(fromKey)
end

-- one diner's place ended while the table stays sat (item 41's stand after a CHECK, a diner leaving): the pieces on
-- their plate go with it, as their setting returns to the empty one
local function placeEnded(_diner, key: string, seat: Seat?)
	for _, entry in TableItems.entries(tablesRoot:FindFirstChild(key)) do
		if seat and entry:GetAttribute(A.FoodKind) == E.Piece and entry:GetAttribute(A.Held) ~= true
			and TableItems.read(entry)[Kit.Food.Detail.SeatRef] == seat then
			TableItems.remove(entry)
		end
	end
end
-- Setting.onEnded is builder1's (40-builder1, landing with item 36's Build); until then a place's end leaves its plate
if Setting.onEnded then
	Setting.onEnded(function(diner, key, seat)
		local ok, err = pcall(placeEnded, diner, key, seat)
		if not ok then
			warn("Food: ending a place at " .. tostring(key) .. ": " .. tostring(err))
		end
	end)
end

Setting.onMoved(function(player, fromKey, toKey, toSeat, info)
	local ok, err = pcall(placeMoved, player, fromKey, toKey, toSeat, info)
	if not ok then
		warn("Food: moving " .. tostring(player) .. "'s place from " .. tostring(fromKey) .. " to " .. tostring(toKey)
			.. ": " .. tostring(err))
	end
end)

-- ---------------------------------------------------------------- start and the loop
-- eating, pouring and the toast (the client slice's Eat): its Configuration, the Act and ToastCue remotes, its bridge
do
	local ok, err = pcall(function()
		require(here:WaitForChild("Eat")).connect(remotes, Tables, Setting)
	end)
	if not ok then
		warn("Food: Eat did not connect: " .. tostring(err))
	end
end
FoodBus.keyOf = Tables.grillKeyOf
-- the key and menu place of a Seat's table (a grill's or a tablet place's), or nil
FoodBus.placeOf = function(seat: Seat): (string?, string?)
	local key = Tables.ofSeat(seat)
	if not key then
		return nil, nil
	end
	return key, hooks.placeOf(key)
end
-- a tray for the service car's rack (ServiceLift.load wants a Model with a PrimaryPart): the board is its base
FoodBus.trayFor = function(ticketId: number): Model
	local built = FoodModels.tray(nil, 0, 0, 0, 0, { seed = ticketId })
	built.model.PrimaryPart = built.model:FindFirstChild("Board") :: BasePart
	return built.model
end
FoodBus.hasFood = hasFood
FoodBus.npcGrill = npcGrill
FoodBus.help = help

local dalbit = workspace:WaitForChild("Dalbit")
local building = nil
local function newBuilding(b: Instance)
	for _, key in Tables.all() do
		Setting.clear(key)
	end
	for _, f in { grillsRoot, tablesRoot, tabletsRoot } do
		f:ClearAllChildren()
	end
	table.clear(state)
	table.clear(placeTablets)
	table.clear(spotCache)
	Tables.start(b)
	matchSettings(b)
	building = b
end

Setting.start()
Setting.connect(remotes)
while true do
	local ok, err = pcall(function()
		local b = dalbit:FindFirstChild("Building")
		if b and b ~= building then
			newBuilding(b)
		end
		if building then
			local t = now()
			sittings(t)
			syncPlaceTablets()
			mealsStep(t)
		end
	end)
	if not ok then
		warn("Food: " .. tostring(err))
	end
	task.wait(T.Tick)
end
