-- The live table setting (phase 6b1, decisions 7 and 43; brief 22 A5 and item 22, builder1; the contract:
-- docs/detail-notes/6b/interfaces.md, "Setting" and item 22). While a grill is sat, only a seat whose diner's place is
-- laid hides its empty place (brief 22 item 40, the user: "only their own place changes from the empty setting to their
-- full place"; the rules SettingPieces): each empty-setting part is a seat's place's or the table's, by
-- Kit.Food.Table.PlaceReach and PlaceToward round each seat's plate (the empty setting's plate nearest the seat),
-- worked out per table from the parts' positions and cached. A seat's parts hide (Transparency 1, CanQuery off; never
-- destroyed) while a place is laid there and get back their exact values when it goes; every other seat keeps its empty
-- place. The table-wide parts (the shot glasses, napkin and utensil boxes, call button, menu card, bud vase, and the
-- table number, Kit.Food.Table.KeepVisible) stay shown through the sitting, but for one standing where the grill or a
-- centre entry is laid, which hides till the sitting ends (the table number never hides). The live setting is laid as
-- data: TableItems entries (Configurations, no parts) in
-- Workspace.<Kit.Food.Eat.WorkspaceFolder>.<Kit.Food.Table.SettingsFolder>.<GrillKey>, the folder carrying Centre and
-- Floor (TableItems.table); each client's TableDetail builds them, full near and simple far (SettingRecipes for
-- Utensils, Dish, ToolRest, Basket; FoodModels' recipes for Plate, SojuGlass, Banchan). Kit.Food.Setting:
--   a place at each seat as its diner sits: a Plate where the empty setting had its plate nearest that seat (with its
--   seat, TableItems.seat), Utensils (chopsticks on a rest) on the diner's right lying toward the grill,
--   the place glass (a SojuGlass: FoodKind Glass, Fill 0, its seat) on the left toward the grill and the Dish on the
--   left toward the diner; a place that does not fit so takes its side pieces to the other side;
--   the centre once: the ToolRest (the scissors, decor), the Banchan (Food: its Kit.Finish.Banchan index; FoodKind
--   Banchan, FoodItem Kit.Food.Setting.BanchanItem, Level full; Banchan at a table, SmallBanchan at a table of at most
--   SmallSeats, TrenchBanchan for every TrenchStools stools at a trench section), the Basket and the scrap dish (a
--   ScrapDish, SettingSpots.dish: the table's one, which scraps are laid in until a server empties it), each in the free
--   spot nearest the grill.
-- One place per diner (brief 22 items 27-29; the rules PlaceRules): a diner (the Player, else the NPC's character) has
-- a place at the first seat they take at the table, laid there unless that seat has one already; moving to another seat
-- at the table lays nothing and moves nothing, unless a player chooses SWITCH on their client's card (item 29), which
-- moves the whole place (Setting.move). A diner claims a seat only once settled in it (PlaceRules.settled: on it two
-- passes running, not sliding along a bench, Kit.Npc.SlidingAttribute), so a bench's open end, sat on for a moment
-- before the slide, is never a first seat. A player keeps their place until they pay the check (Setting.release), leave
-- the server (Setting.leave), take a seat at another table, or have been off this table's seats for
-- Kit.Food.Place.Hold; an NPC until it takes another table or has been off it for Kit.Food.Table.SittingGrace. A player
-- who stays seated after the check takes their seat again as a checked place (item 41): it ends as they stand, with no
-- hold, until they order again (Setting.ordered). A diner sitting down after that is new. A laid place no diner holds
-- and nobody sits on ends: its entries go and its seat's empty place shows again (a place released while its diner
-- still sits stays, for their next claim). Each player with a place gets the Folder Kit.Food.Place.DineFolder (its
-- table's name, their seat's number, Away, their place's Seat and the table's numbered seats with their mats), read by
-- their client's PlaceClient.
-- Every seat's place is planned when the table is first sat, so a later diner's place is kept clear; then every seat's
-- empty-setting parts are reserved in the layout (shown or hidden: SettingLayout.reserve, a piece may touch them but
-- not overlap them), the centre is laid, and then every table-wide part left shown is reserved too. A centre piece with
-- no room otherwise goes over reserved parts (a 2-top's corners are tight), and those parts hide till the sitting ends;
-- a seat's plate never does (its planned plate covers it). So no delivered item ever lands on a shown empty part. The
-- rays that find the top skip the empty setting's parts but the table number (as when they were all hidden), so the
-- reserved circles alone keep the shown parts clear: a part's circles cover its footprint (SettingPieces.circles). The
-- table's free spots (SettingLayout: a grid on the top, tested with rays) are what is left, nearest the grill first,
-- and Setting.spot hands them to the delivered food. When the sitting ends the entries go, the spots free, and every
-- hidden part gets back its exact values. An entry's Pivot is the piece's foot, turned as Kit.yaw turns its plan yaw;
-- Seed fixes its random look.
--
-- A grill's empty setting is registered under its key: by the runtime (the grill tables' TableSetting_<x>_<y> chunks,
-- matched in ServerScriptService.DalbitFood.Food), and by start for every part, or every BasePart of a Model or Folder,
-- carrying the attribute Kit.Grills.SettingOf = "<GrillKey>" (the trench's sections, the west soban), now and as they
-- come. A part destroyed (a Building swap) is dropped at the next register or seat.
--
--   Setting.start()                 -- registers the attribute-marked settings now and as they appear
--   Setting.register(key, parts)    -- adds parts to the grill's empty setting (while it is sat, hidden at once when
--                                   -- their seat's place is laid or they stand under the centre)
--   Setting.registered(key)         -- whether the grill has empty-setting parts registered
--   Setting.seat(key, now?)         -- lays the centre and a place for each new diner, ends the places no one holds,
--                                   -- hides the empty places under laid ones, and keeps the flair to the diners;
--                                   -- called every pass while sat (now: the caller's clock, os.clock() by default)
--   Setting.release(key, diner)     -- the diner's place is no longer theirs (the check); a player still seated takes
--                                   -- their seat as a new, checked first seat at the next pass (item 41)
--   Setting.ordered(player, key)    -- the player ordered at that table: their checked place, or the one they take
--                                   -- next there, holds as usual again (Food calls it with each order)
--   Setting.leave(player)           -- a player leaving the server: their place is no longer theirs
--   Setting.unassign(key, player) -> boolean -- the host desk's RELEASE: the player's place, the desk's hold and
--                                   -- their move offer at that one table end, with no CHECK mark; true when the
--                                   -- place or the hold was theirs
--   Setting.forgetAt(key, player, offers, published) -> boolean -- unassign's pure part: the player's move offer to
--                                   -- that table and their published Seats folder for it go; true when an offer ended
--   Setting.held(key)               -- whether a player's place is held there (the runtime keeps the sitting while it is)
--   Setting.assigned(player, key)   -- whether the player's place is at that table (its tablet is theirs, item 32), or
--                                   -- the host desk holds that table for them (Setting.lead)
--   Setting.lead(player, key?)      -- the table HostDesk holds for a led party member or an invitee on their way
--                                   -- (brief 29), counted by assigned before they sit; nil ends it (as leave does)
--   Setting.placeOf(player)         -- the player's place wherever they sit (seated or away within its hold): its
--                                   -- table's grill key and its seat, or nil
--   Setting.numberOf(key)           -- the table's number from its number plate's digits (chunk-matched and SettingOf
--                                   -- settings alike), or nil: the one source of table numbers
--   Setting.placeOf(player)         -- the player's place wherever they sit (seated or away within its hold): its
--                                   -- table's grill key and its seat, or nil
--   Setting.move(player, seat)      -- SWITCH: their place moves to the seat they sit on at its table (item 29), or at
--                                   -- another table where they hold an offer (item 38, moveAcross)
--   Setting.onEnded(fn) -> unhook   -- fn(diner, key, seat) as one place ends while its table may stay sat (a hold run
--                                   -- out, the stand after an unordered CHECK, a diner leaving, a place cleared for a
--                                   -- move across tables; diner nil for a preview's place): Food clears that seat's
--                                   -- plate pieces
--   Setting.onMoved(fn) -> unhook   -- fn(player, fromKey, toKey, toSeat, { oldEmpty, newOccupied, shared }) after a
--                                   -- move across tables: oldEmpty and newOccupied count every other diner's place,
--                                   -- seated or away within its hold; shared = oldEmpty and not newOccupied
--   Setting.connect(remotes)        -- makes Remotes.<Kit.Food.Place.Remote> and takes the client's (Kit.Food.Place.SwitchAction, seat):
--                                   -- the action admitted first (PlaceRules.admit), then one per Kit.Food.Place.SwitchGap
--                                   -- per player (DalbitShared.Limiter, forgotten in Setting.leave); a refusal warns once
--                                   -- per reason on the server, with no answer to the client
--   Setting.clear(key)              -- the entries go, the spots free, the empty setting comes back
--   Setting.plateOf(key, seat)      -- the Plate entry of the diner on that seat (their place's), else the seat's
--                                   -- unless another diner's place is there (PlaceRules.placeSeatOf), or nil
--   Setting.spot(key, r)            -- x, y, z, yaw: the plan point (and bearing from the grill) of the free spot
--                                   -- nearest the grill for a delivered item of footprint radius r, taken till clear;
--                                   -- with none free (or the table not sat), the next spot on a ring just past the
--                                   -- grill's rim
--   Setting.preview(key)            -- seat's setting with a place at every seat, sat or not (checks; the next pass
--                                   -- ends those no one sits at)
--   Setting.report(key)             -- how it fitted: { places = { [the seat's path under the table, "#n" where it
--                                   -- repeats] = "laid"|"mirrored"|"over" }, missing, entries, ring }
--   Setting.supports(y, ny, top, cfg) -- whether a face at height y, normal up part ny, counts as the top (pure)
--   Setting.hide(parts, keep) / Setting.restore(memo) -- the pure bookkeeping (plain stand-ins in the offline tests)
--   Setting.show(parts, want, hidden, keep) -- hides the parts in want (but keep's names) and restores the others,
--                                   -- hidden { [part] = memo entry } kept between calls (pure, as hide)
-- A player's tableware flair (6c's, builder5; the clients' TableDetail.flairFor builds it):
--   Setting.equip(player, set?)     -- the player's set { Chopsticks?, Cup?, Plate? } (item ids); nil clears it; a
--                                   -- seated player's place changes at once, then the flair hook runs
--   Setting.pairHeld(player, held)  -- the player's hand holds a pair (PairInHand: the seat CHOPSTICKS out, or a food on
--                                   -- the chopsticks): their place's laid chopsticks are Held while it does, so the
--                                   -- clients hide them (brief 74 item 39d); a place laid or moved later keeps it
--   Setting.setOf(player)           -- the set, or nil
--   Setting.flairOf(player)         -- the set's Chopsticks id (Kit.Profile.Flair.CHOPSTICKS), or nil: the look of the
--                                   -- seated CHOPSTICKS Tool (brief 74 item 35)
--   Setting.onFlair(fn)             -- fn(player, flairOf(player)) runs after every equip (the food server wires
--                                   -- ToolActs.flair, which rebuilds the player's seat CHOPSTICKS); one hook, set again
--                                   -- replaces it
-- A player's Chopsticks, Cup and Plate (Kit.Food.Setting.Slots) are written as FlairId on their place's Utensils,
-- SojuGlass and Plate entries while the place is theirs. Each slot's house size is Kit.Food.Setting.<Slot> (a Vector3).
-- Mirror of studio/services/ServerScriptService/DalbitFood/Setting.luau in the project folder.
local Setting = {}
local CounterSeats = require("./CounterSeats")

type Memo = { { part: any, Transparency: number, CanQuery: boolean } }
type Place = { [string]: any } -- slot or piece -> its entry
-- at: the diner's sitting order (earliest lowest); checked: a place re-taken after the CHECK, with no order since
type Owner = { seat: any, lastAt: number, at: number?, checked: boolean? }
type Pieces = { owners: { [any]: number }, seatOf: { [any]: number }, seats: number } -- SettingPieces' anchors
type State = {
	parts: { any },
	sat: boolean,
	hidden: { [any]: any }, -- part -> its memo entry (Setting.hide's), while hidden
	pieces: Pieces?, -- whose place each part is (piecesOf), till the parts or the seats change
	under: { [any]: boolean }, -- the table-wide parts under the grill or a centre entry
	centreAt: { { number } }?, -- the grill's and the centre entries' circles, once the centre is laid
	checked: { [any]: boolean }, -- players the CHECK released, till they claim again (PlaceRules.claim's checked)
	layout: any?,
	top: number?, -- the table top's world Y
	restOn: ((circles: { { number } }) -> number)?, -- the highest top face under a piece's circles (topFor)
	plans: { [any]: any }, -- seat -> its place's planned pieces
	places: { [any]: Place },
	diners: { [any]: any }, -- seat -> the diner whose place was laid there (Setting.onEnded's diner)
	owners: { [any]: Owner }, -- diner -> the seat of their place
	seated: { [any]: any }, -- seat -> its diner, at the last pass
	numbers: { [any]: number }?, -- seat -> its number (PlaceRules.number), once laid out
	centre: { [string]: any }?,
	missing: { string }?, -- the centre pieces with no room (Setting.report)
	ring: number, -- spots handed out on the fallback ring
	taken: { [any]: any }, -- player -> the seat holding another diner's place they sit on with none (tellTaken)
}

local states: { [string]: State } = {}
local leads: { [any]: string } = {} -- player -> the table the host desk holds for them (Setting.lead)
local flair: { [any]: any } = {}
local flairHook: ((player: any, flairId: string?) -> ())? = nil -- Setting.onFlair's
local pairHeld: { [any]: boolean } = {} -- player -> true while their hand holds a pair (Setting.pairHeld)
local sitOrder = 0 -- counts sittings, so the earliest-seated diner has the lowest

local function stateOf(key: string): State
	local s = states[key]
	if not s then
		s = {
			parts = {},
			sat = false,
			hidden = {},
			under = {},
			checked = {},
			plans = {},
			places = {},
			diners = {},
			owners = {},
			seated = {},
			ring = 0,
			taken = {},
		}
		states[key] = s
	end
	return s
end

-- hides every part not named in keep, remembering its exact values; returns the memo
function Setting.hide(parts: { any }, keep: { [string]: boolean }): Memo
	local memo = {}
	for _, p in parts do
		if not keep[p.Name] then
			table.insert(memo, { part = p, Transparency = p.Transparency, CanQuery = p.CanQuery })
			p.Transparency = 1
			p.CanQuery = false
		end
	end
	return memo
end

-- puts back what hide changed, exactly
function Setting.restore(memo: Memo)
	for _, m in memo do
		m.part.Transparency = m.Transparency
		m.part.CanQuery = m.CanQuery
	end
end

-- hides each part in want (but those named in keep) not hidden yet, restores each hidden one not in want, and forgets
-- the hidden parts no longer in parts
function Setting.show(parts: { any }, want: { [any]: boolean }, hidden: { [any]: any }, keep: { [string]: boolean })
	local there = {}
	for _, p in parts do
		there[p] = true
		if want[p] and not keep[p.Name] then
			if not hidden[p] then
				hidden[p] = Setting.hide({ p }, keep)[1]
			end
		elseif hidden[p] then
			Setting.restore({ hidden[p] })
			hidden[p] = nil
		end
	end
	for p in hidden do
		if not there[p] then
			hidden[p] = nil
		end
	end
end

-- ---------------------------------------------------------------- the game's modules (required on first use, so the
-- offline tests load this module without a game)
local mods
local function M()
	if not mods then
		local ServerStorage = game:GetService("ServerStorage")
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local here = script.Parent
		local shared = ReplicatedStorage:WaitForChild("DalbitFood")
		mods = {
			Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit")),
			BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame),
			Tables = require(here:WaitForChild("Tables")),
			FoodModels = require(shared:FindFirstChild("FoodModels") or here:WaitForChild("FoodModels")),
			SettingModels = require(shared:WaitForChild("SettingModels")),
			TableItems = require(shared:WaitForChild("TableItems")),
			SettingLayout = require(here:WaitForChild("SettingLayout")),
			PlaceRules = require(here:WaitForChild("PlaceRules")),
			SettingPieces = require(here:WaitForChild("SettingPieces")),
			FoodRules = require(here:WaitForChild("FoodRules")),
			SettingSpots = require(here.SettingSpots),
			Players = game:GetService("Players"),
			CollectionService = game:GetService("CollectionService"),
		}
	end
	return mods
end

local function alive(p): boolean
	return p.Parent ~= nil
end

local function prune(s: State)
	for i = #s.parts, 1, -1 do
		if not alive(s.parts[i]) then
			table.remove(s.parts, i)
			s.pieces = nil
		end
	end
end

-- ---------------------------------------------------------------- the empty setting's pieces (item 40, SettingPieces)
-- the empty setting's plate nearest the seat, or nil
local function platePart(s: State, seat: BasePart): BasePart?
	local plateName = M().Kit.Food.Table.SettingPlate
	local best, bestD = nil, math.huge
	for _, p in s.parts do
		if p.Name == plateName and alive(p) then
			local d = (p.Position - seat.Position).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end

-- whose place each part is: an anchor per seat's plate (its centre, and the level direction from the seat to it), the
-- parts but the table number's placed by SettingPieces.owners; kept till the parts or the number of the table's seats
-- change
local function piecesOf(s: State, key: string): Pieces
	local m = M()
	local T = m.Kit.Food.Table
	local seats = m.Tables.seatsOf(key)
	if s.pieces and s.pieces.seats == #seats then
		return s.pieces
	end
	local anchors, at, seatOf = {}, {}, {}
	for _, seat in seats do
		local plate = platePart(s, seat)
		if plate then
			local i = at[plate]
			if not i then
				local f = Vector3.new(plate.Position.X - seat.Position.X, 0, plate.Position.Z - seat.Position.Z)
				f = if f.Magnitude > 0 then f.Unit else Vector3.zero
				table.insert(anchors, { plate.Position.X, plate.Position.Z, f.X, f.Z })
				i = #anchors
				at[plate] = i
			end
			seatOf[seat] = i
		end
	end
	local centres = {}
	for _, p in s.parts do
		if not T.KeepVisible[p.Name] then
			centres[p] = { p.Position.X, p.Position.Z }
		end
	end
	local out = {
		owners = m.SettingPieces.owners(centres, anchors, T.PlaceReach, T.PlaceToward),
		seatOf = seatOf,
		seats = #seats,
	}
	s.pieces = out
	return out
end

-- a part's footprint on the top for SettingPieces.circles: a cylinder's disc (widened by its axis' lean), else the
-- rectangle round its box seen from above, along the box axis that spans furthest across the level
local function footprint(p: BasePart): { number }
	local cf, size, at = p.CFrame, p.Size, p.Position
	if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
		local axis = cf.RightVector -- a cylinder's length is its local X
		local lean = Vector3.new(axis.X, 0, axis.Z).Magnitude
		return { at.X, at.Z, math.max(size.Y, size.Z) / 2 + lean * size.X / 2 }
	end
	local axes = { cf.RightVector * size.X / 2, cf.UpVector * size.Y / 2, cf.LookVector * size.Z / 2 }
	local d = Vector3.zero
	for _, a in axes do
		local flat = Vector3.new(a.X, 0, a.Z)
		if flat.Magnitude > d.Magnitude then
			d = flat
		end
	end
	d = if d.Magnitude > 0 then d.Unit else Vector3.xAxis
	local e = Vector3.new(-d.Z, 0, d.X)
	local hl, hw = 0, 0
	for _, a in axes do
		hl += math.abs(a:Dot(d))
		hw += math.abs(a:Dot(e))
	end
	return { at.X, at.Z, d.X, d.Z, 2 * hl, 2 * hw }
end

-- keeps parts' circles in the table's layout (SettingLayout.reserve: touched, never overlapped): a seat's parts always;
-- a table-wide part once the centre is laid, unless it stands under the grill or a centre entry (then it hides till
-- the sitting ends; never the table number)
local function reserve(s: State, key: string, parts: { any })
	local layout = s.layout
	if not layout then
		return
	end
	local m = M()
	local keep = m.Kit.Food.Table.KeepVisible
	local owners = piecesOf(s, key).owners
	for _, p in parts do
		if owners[p] ~= nil or s.centreAt then
			local circles = m.SettingPieces.circles(footprint(p))
			if owners[p] == nil and not keep[p.Name] and m.SettingPieces.meets(circles, s.centreAt :: any) then
				s.under[p] = true
			else
				layout:reserve(circles, p)
			end
		end
	end
end

-- shows and hides the empty setting's parts as the sitting stands (SettingPieces.hidden); all shown when not sat
local function showPieces(s: State, key: string)
	local m = M()
	local want = {}
	if s.sat then
		local pieces = piecesOf(s, key)
		local laid = {}
		for seat in s.places do
			local i = pieces.seatOf[seat]
			if i then
				laid[i] = true
			end
		end
		want = m.SettingPieces.hidden(pieces.owners, laid, s.under)
	end
	Setting.show(s.parts, want, s.hidden, m.Kit.Food.Table.KeepVisible)
end

function Setting.register(key: string, parts: { any })
	local s = stateOf(key)
	prune(s)
	local added = {}
	for _, p in parts do
		if not table.find(s.parts, p) then
			table.insert(s.parts, p)
			table.insert(added, p)
		end
	end
	if #added > 0 then
		s.pieces = nil
		if s.sat then
			reserve(s, key, added)
			showPieces(s, key)
		end
	end
end

function Setting.registered(key: string): boolean
	local s = states[key]
	return s ~= nil and #s.parts > 0
end

local function child(parent: Instance, name: string): Instance
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Instance
end

local function settingsFolder(key: string): Instance
	local food = M().Kit.Food
	return child(child(child(workspace, food.Eat.WorkspaceFolder), food.Table.SettingsFolder), key)
end

-- ---------------------------------------------------------------- the layout
-- a world direction's plan bearing (degrees) on the Building, as Kit.yaw takes it
local function bearing(v: Vector3): number
	local m = M()
	return m.TableItems.planBearing(v, m.Kit.Building)
end

-- rays that skip the food folder, the diners, the NPCs and the table's empty setting but its table number (the layout's
-- circles keep the shown parts clear: reserve)
local function rayParams(s: State): RaycastParams
	local m = M()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = {}
	local keep = m.Kit.Food.Table.KeepVisible
	for _, p in s.parts do
		if not keep[p.Name] then
			table.insert(skip, p)
		end
	end
	local food = workspace:FindFirstChild(m.Kit.Food.Eat.WorkspaceFolder)
	if food then
		table.insert(skip, food)
	end
	for _, p in m.Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, npc in m.CollectionService:GetTagged(m.Kit.Npc.Tag) do
		table.insert(skip, npc)
	end
	params.FilterDescendantsInstances = skip
	return params
end

-- the table top's world Y: the empty setting's plates' feet (a Kit.cylinder's local X is its height); without them,
-- the highest level face rays find within Lift and Drop of the grill's cooking plane where each seat's plate would
-- stand (a plate's width past the grill's rim toward the seat); else the cooking plane
local function topOf(s: State, key: string, plane: CFrame, panR: number): number
	local m = M()
	local plateName = m.Kit.Food.Table.SettingPlate
	local y = nil
	for _, p in s.parts do
		if p.Name == plateName and alive(p) then
			local foot = p.Position.Y - p.Size.X / 2
			y = if y then math.min(y, foot) else foot
		end
	end
	if y then
		return y
	end
	local cfg = m.Kit.Food.Setting
	local params = rayParams(s)
	local c = plane.Position
	local d = panR + cfg.RimT + cfg.Gap + m.FoodModels.footprint("Plate")
	for _, seat in m.Tables.seatsOf(key) do
		local toward = Vector3.new(seat.Position.X - c.X, 0, seat.Position.Z - c.Z)
		if toward.Magnitude > 0 then
			local at = c + toward.Unit * d
			local hit = workspace:Raycast(
				Vector3.new(at.X, c.Y + cfg.Lift, at.Z),
				Vector3.new(0, -(cfg.Lift + cfg.Drop), 0),
				params
			)
			if hit and hit.Normal.Y > cfg.Level then
				y = if y then math.max(y, hit.Position.Y) else hit.Position.Y
			end
		end
	end
	return y or c.Y
end

-- whether a face at height y (its normal's up part ny) counts as the table's top `top`: level, at most TopTolerance
-- above it and at most TopStep plus TopTolerance under it (the border band round the field)
function Setting.supports(y: number, ny: number, top: number, cfg): boolean
	return ny > cfg.Level and y <= top + cfg.TopTolerance and y >= top - cfg.TopStep - cfg.TopTolerance
end

-- the table top's faces under (x, z), from rays down from cfg.Lift above the top (rayParams' skips; the table number
-- is queryable and fails): onTop(x, z, r) for the layout, every ray at the circle's centre and Rays points round its
-- rim meeting a face that supports; restOn(circles) the height of the highest face under a piece's circles (its foot)
local function topFor(s: State, top: number, cfg)
	local params = rayParams(s)
	local down = Vector3.new(0, -(cfg.Lift + cfg.Drop), 0)
	local function face(x: number, z: number): number?
		local hit = workspace:Raycast(Vector3.new(x, top + cfg.Lift, z), down, params)
		if hit and Setting.supports(hit.Position.Y, hit.Normal.Y, top, cfg) then
			return hit.Position.Y
		end
		return nil
	end
	local function round(x: number, z: number, r: number, each: (number?) -> boolean): boolean
		if not each(face(x, z)) then
			return false
		end
		for k = 0, cfg.Rays - 1 do
			local a = 2 * math.pi * k / cfg.Rays
			if not each(face(x + r * math.cos(a), z + r * math.sin(a))) then
				return false
			end
		end
		return true
	end
	local function onTop(x: number, z: number, r: number): boolean
		return round(x, z, r, function(y)
			return y ~= nil
		end)
	end
	local function restOn(circles: { { number } }): number
		local high = nil
		for _, c in circles do
			round(c[1], c[2], c[3], function(y)
				if y and (high == nil or y > high) then
					high = y
				end
				return true
			end)
		end
		return high or top
	end
	return onTop, restOn
end

local ORDER = { "Plate", "Utensils", "Cup", "Dish" }
-- how a place was fitted (Setting.report): as laid out, mirrored, or over whatever was there
local FIT = { "laid", "mirrored" }

-- a place's pieces round plate centre p (world, on the top) for a diner facing f, with right `right` (unit, level):
-- each { at (the piece's point), circles { {x, z, r} } }; side 1 lays the utensils on the diner's right, -1 mirrors
local function placePieces(p: Vector3, f: Vector3, right: Vector3, side: number)
	local m = M()
	local cfg = m.Kit.Food.Setting
	local plateR = m.FoodModels.footprint("Plate")
	local cupR = m.FoodModels.footprint("SojuGlass")
	local uL, uW = m.SettingModels.half("Utensils")
	local dL, dW = m.SettingModels.half("Dish")
	local gap = cfg.Gap
	local function at(a: number, b: number): Vector3
		return p + right * a + f * b
	end
	local pieces = {}
	pieces.Plate = { at = p, circles = { { p.X, p.Z, plateR } } }
	-- the utensils: a capsule along f, a row of circles of its half width
	local ua = side * (plateR + gap + uW)
	local uc = {}
	local n = math.max(1, math.ceil((uL - uW) / uW))
	for i = 0, n do
		local q = at(ua, -uL + uW + 2 * (uL - uW) * i / n)
		table.insert(uc, { q.X, q.Z, uW })
	end
	pieces.Utensils = { at = at(ua, 0), circles = uc }
	local fore = cfg.Fore * plateR
	local g = at(-side * (plateR + gap + cupR), fore)
	pieces.Cup = { at = g, circles = { { g.X, g.Z, cupR } } }
	-- the dish lies along f, toward the diner
	local dc = at(-side * (plateR + gap + dW), -fore)
	local dish = {}
	for _, e in { -1, 1 } do
		local q = dc + f * (e * (dL - dW))
		table.insert(dish, { q.X, q.Z, dW })
	end
	pieces.Dish = { at = dc, circles = dish }
	return pieces
end

-- every circle of a place's pieces (but the plate's, with butPlate)
local function circlesOf(pieces, butPlate: boolean?): { { number } }
	local all = {}
	for _, name in ORDER do
		if not (butPlate and name == "Plate") then
			for _, c in pieces[name].circles do
				table.insert(all, c)
			end
		end
	end
	return all
end

-- plans every seat's place on the layout: as laid out, else mirrored, else as laid out over whatever is there
local function planPlaces(s: State, key: string, centre: Vector3)
	local m = M()
	local cfg = m.Kit.Food.Setting
	local plateR = m.FoodModels.footprint("Plate")
	for _, seat in m.Tables.seatsOf(key) do
		local plate = platePart(s, seat)
		local seatAt = Vector3.new(seat.Position.X, s.top, seat.Position.Z)
		local p
		if plate then
			p = Vector3.new(plate.Position.X, s.top, plate.Position.Z)
		else
			-- no empty-setting plate to stand in for: between the seat and the grill, past the grill's rim
			local toward = seatAt - centre
			local _, panR = m.Tables.plane(key)
			local d = panR + cfg.RimT + cfg.Gap + plateR
			p = centre + (if toward.Magnitude > 0 then toward.Unit else Vector3.xAxis) * d
		end
		local f = p - seatAt
		if f.Magnitude < cfg.Gap then
			f = centre - seatAt
		end
		f = Vector3.new(f.X, 0, f.Z).Unit
		local right = f:Cross(Vector3.yAxis)
		local chosen = nil
		-- the plate keeps the empty setting's spot as the build laid it (on a 2-top it reaches the rim's flush edge, and it
		-- may overhang the border band), so only a plate of our own placing is tested, for clearance
		local plateFits = plate ~= nil or s.layout:clear(p.X, p.Z, plateR)
		for i, side in { 1, -1 } do
			local pieces = placePieces(p, f, right, side)
			if plateFits and s.layout:fitsAll(circlesOf(pieces, true)) then
				chosen = pieces
				chosen.fit = FIT[i]
				break
			end
		end
		if not chosen then
			chosen = placePieces(p, f, right, 1)
			chosen.fit = "over"
		end
		s.layout:takeAll(circlesOf(chosen))
		chosen.f = f
		s.plans[seat] = chosen
	end
end

-- builds the table's layout (once a sitting): the grill, every seat's planned place, then every seat's empty-setting
-- parts (reserve)
local function layoutOf(s: State, key: string)
	if s.layout then
		return s.layout
	end
	local m = M()
	local plane, panR = m.Tables.plane(key)
	if not plane then
		return nil
	end
	local cfg = m.Kit.Food.Setting
	s.top = topOf(s, key, plane, panR)
	local centre = Vector3.new(plane.Position.X, s.top, plane.Position.Z)
	local reach = 0
	for _, seat in m.Tables.seatsOf(key) do
		reach = math.max(reach, (Vector3.new(seat.Position.X, s.top, seat.Position.Z) - centre).Magnitude)
	end
	local onTop, restOn = topFor(s, s.top :: number, cfg)
	s.restOn = restOn
	s.layout = m.SettingLayout.new(cfg, centre.X, centre.Z, panR, reach, onTop)
	planPlaces(s, key, centre)
	reserve(s, key, s.parts)
	m.TableItems.table(settingsFolder(key), key, centre)
	m.SettingSpots.table(m, key, centre, reach)
	return s.layout
end

-- a piece's pivot: its foot at the world point v on the top, turned by plate yaw on the Building (the frame's yaw added)
local function pivotAt(v: Vector3, yaw: number): CFrame
	local Kit = M().Kit
	return CFrame.new(v) * Kit.yaw(yaw + Kit.Building.yaw)
end

-- the point v lowered or raised onto the highest top face under the piece's circles: a piece over the border band
-- stands on it, one reaching the field stands on the field
local function footOn(s: State, v: Vector3, circles: { { number } }): Vector3
	return Vector3.new(v.X, if s.restOn then s.restOn(circles) else v.Y, v.Z)
end

-- ---------------------------------------------------------------- laying (entries)
-- lays the centre: the tool rest, the banchan, the basket, each nearest the grill, touching the empty setting's parts
-- but over none; a piece with no room so goes over them (SettingLayout's over: a 2-top's corners are tight), and the
-- empty parts it covers hide till the sitting ends (under; a seat's plate never, its planned place's plate covers it);
-- a piece with no room even so is left out (warned)
local function layCentre(s: State, key: string, layout)
	local m = M()
	local cfg = m.Kit.Food.Setting
	local E = m.Kit.Food.Eat
	local folder = settingsFolder(key)
	local grill = layout:taken()[1]
	local centre = Vector3.new(grill[1], s.top, grill[2])
	local before = #layout:taken()
	local laid = {}
	local missing = {}
	local rng = Random.new(#key)
	local function overs(tags: { any })
		for _, p in tags do
			s.under[p] = true
		end
	end
	local function spotFor(r: number, name: string): (Vector3?, number?)
		local x, z, tags = layout:nearest(r, true)
		overs(tags)
		if not x then
			table.insert(missing, name)
			return nil
		end
		local v = Vector3.new(x, s.top, z)
		return v, bearing(v - centre)
	end
	-- the tool rest lies across the line from the grill (its length tangent to the grill): a row of circles its half
	-- width across, along it
	local tl, tw = m.SettingModels.half("Tools")
	local function toolShape(px: number, pz: number)
		local out = {}
		local d = Vector3.new(px, 0, pz) - Vector3.new(centre.X, 0, centre.Z)
		if d.Magnitude < tw then
			return { { px, pz, tl } } -- at the centre: no tangent (the grill's clearance rules it out)
		end
		local t = d.Unit:Cross(Vector3.yAxis)
		local n = math.max(1, math.ceil((tl - tw) / tw))
		for i = 0, n do
			local q = Vector3.new(px, 0, pz) + t * (-(tl - tw) + 2 * (tl - tw) * i / n)
			table.insert(out, { q.X, q.Z, tw })
		end
		return out
	end
	local tx, tz, tags = layout:nearestShape(toolShape, true)
	overs(tags)
	if tx then
		local v = Vector3.new(tx, s.top, tz)
		local yaw = bearing(v - centre) + 90
		laid.ToolRest = m.TableItems.add(folder, "ToolRest", pivotAt(footOn(s, v, toolShape(tx, tz)), yaw), {})
	else
		table.insert(missing, "ToolRest")
	end
	local seats = #m.Tables.seatsOf(key)
	local n = cfg.Banchan
	if m.Tables.size(key) == m.Kit.Grills.Communal.Size then
		n = math.ceil(seats * cfg.TrenchBanchan / cfg.TrenchStools)
	elseif seats <= cfg.SmallSeats then
		n = cfg.SmallBanchan
	end
	local foods = #m.Kit.Finish.Banchan
	for i = 1, n do
		local r = m.FoodModels.footprint("Banchan")
		local v, yaw = spotFor(r, "Banchan")
		if v then
			m.TableItems.add(folder, "Banchan", pivotAt(footOn(s, v, { { v.X, v.Z, r } }), yaw :: number), {
				Seed = rng:NextInteger(1, 1e6),
				Food = (i - 1) % foods + 1,
				[E.KindAttribute] = "Banchan",
				[E.ItemAttribute] = cfg.BanchanItem,
				[E.LevelAttribute] = m.Kit.Food.Models.Levels[1],
			})
		end
	end
	local basketR = (m.SettingModels.half("Basket"))
	local v, yaw = spotFor(basketR, "Basket")
	if v then
		laid.Basket = m.TableItems.add(
			folder,
			"Basket",
			pivotAt(footOn(s, v, { { v.X, v.Z, basketR } }), yaw :: number),
			{ Seed = rng:NextInteger(1, 1e6) }
		)
	end
	laid.ScrapDish = m.SettingSpots.dish(m, folder, spotFor, function(at: Vector3, turn: number, r: number): CFrame
		return pivotAt(footOn(s, at, { { at.X, at.Z, r } }), turn)
	end)
	if #missing > 0 then
		warn("Setting: no room at " .. key .. " for " .. table.concat(missing, ", "))
	end
	s.centre = laid
	s.missing = missing
	m.SettingSpots.centre(m, key, laid)
	-- the table-wide parts: hidden where the grill or a centre entry stands, else kept clear (reserve)
	local at = { grill }
	for i = before + 1, #layout:taken() do
		table.insert(at, layout:taken()[i])
	end
	s.centreAt = at
	local wide = {}
	local owners = piecesOf(s, key).owners
	for _, p in s.parts do
		if owners[p] == nil then
			table.insert(wide, p)
		end
	end
	reserve(s, key, wide)
end

-- lays the seat's place from its plan: entries by slot (Plate, Chopsticks: the Utensils, Cup: the SojuGlass) and Dish
local function layPlace(s: State, key: string, seat: BasePart)
	local m = M()
	local E = m.Kit.Food.Eat
	local plan = s.plans[seat]
	if not plan then
		return
	end
	local folder = settingsFolder(key)
	local yawF = bearing(plan.f)
	local rng = Random.new(#key + #s.places)
	local place = {}
	place.Plate = m.TableItems.add(folder, "Plate", pivotAt(plan.Plate.at, 0), {})
	m.TableItems.seat(place.Plate, seat)
	local function foot(name: string): Vector3
		return footOn(s, plan[name].at, plan[name].circles)
	end
	place.Chopsticks = m.TableItems.add(folder, "Utensils", pivotAt(foot("Utensils"), yawF), {})
	place.Cup = m.TableItems.add(folder, "SojuGlass", pivotAt(foot("Cup"), yawF), {
		[E.KindAttribute] = "Glass",
		[E.FillAttribute] = 0,
	})
	m.TableItems.seat(place.Cup, seat)
	-- its wells along the diner's line, the ssamjang nearer the diner
	place.Dish = m.TableItems.add(folder, "Dish", pivotAt(foot("Dish"), yawF + 180), { Seed = rng:NextInteger(1, 1e6) })
	s.places[seat] = place
	m.SettingSpots.place(m, key, seat, place)
end

-- ---------------------------------------------------------------- flair (written as FlairId; the clients wear it)
-- the place's diner: the earliest-seated diner whose place it is, or nil
local function ownerOf(s: State, placeSeat: any): any?
	local best, bestAt = nil, math.huge
	for diner, o in s.owners do
		if o.seat == placeSeat and (o.at or math.huge) < bestAt then
			best, bestAt = diner, o.at or math.huge
		end
	end
	return best
end

-- the place carries its diner's flair (none for a place nobody holds, or an NPC's: flair is keyed by Player)
local function dress(s: State, placeSeat: any)
	local place = s.places[placeSeat]
	if not place then
		return
	end
	local m = M()
	local diner = ownerOf(s, placeSeat)
	local set = diner and flair[diner]
	for _, slot in m.Kit.Food.Setting.Slots do
		local entry = place[slot]
		local want = set and set[slot]
		if entry and entry.Parent and m.TableItems.read(entry).FlairId ~= want then
			-- a nil in the table would set nothing: NONE clears the attribute
			m.TableItems.set(entry, { FlairId = if want ~= nil then want else m.TableItems.NONE })
		end
	end
	-- the diner's own pair hides while their hand holds a pair (brief 74 item 39d): the entry is Held, as a held item is
	local utensils = place[m.Kit.Profile.Flair.CHOPSTICKS]
	local hidden = diner ~= nil and pairHeld[diner] == true
	local held = m.Kit.Food.Detail.Attr.Held
	if utensils ~= nil and utensils.Parent ~= nil and (utensils:GetAttribute(held) == true) ~= hidden then
		m.TableItems.set(utensils, { [held] = if hidden then true else m.TableItems.NONE })
	end
end

local function dressAll(s: State)
	for placeSeat in s.places do
		dress(s, placeSeat)
	end
end

-- ---------------------------------------------------------------- the diners' places (brief 22 items 27-29)
local function isPlayer(diner: any): boolean
	return typeof(diner) == "Instance" and diner:IsA("Player")
end

-- how long a diner's place holds while they are away: a player's Kit.Food.Place.Hold, an NPC's SittingGrace
local function holdOf(diner: any): number
	local food = M().Kit.Food
	return if isPlayer(diner) then food.Place.Hold else food.Table.SittingGrace
end

-- the table's number plate (Kit.Food.Table.NumberPlate among its empty setting's parts) and its number, or nil
local function numberPlate(s: State): (BasePart?, number?)
	local name = M().Kit.Food.Table.NumberPlate
	for _, p in s.parts do
		if p.Name == name then
			local label = p:FindFirstChildWhichIsA("TextLabel", true)
			return p, label and tonumber(label.Text)
		end
	end
	return nil, nil
end

-- a communal counter section's seat numbers: its seats' numbers across the whole counter (CounterSeats.number over
-- every section's seats, bug 5), worked out on each call so a section registered later is counted
local function counterNumbersOf(key: string): { [any]: number }
	local m = M()
	local prefix = m.Kit.Grills.Communal.Key
	local seats = {}
	for _, k in m.Tables.all() do
		if CounterSeats.isCounter(k, prefix) then
			for _, seat in m.Tables.seatsOf(k) do
				local x, y = m.TableItems.planPoint(seat.Position, m.Kit.Building)
				table.insert(seats, { seat = seat, x = x, y = y })
			end
		end
	end
	local across = CounterSeats.number(seats)
	local out = {}
	for _, seat in m.Tables.seatsOf(key) do
		out[seat] = across[seat]
	end
	return out
end

-- the table's seat numbers (PlaceRules.number, in plan): from the seat nearest the number plate, else from the seat
-- furthest plan north; a communal counter section's from counterNumbersOf
local function numbersOf(s: State, key: string): { [any]: number }
	if CounterSeats.isCounter(key, M().Kit.Grills.Communal.Key) then
		return counterNumbersOf(key)
	end
	if s.numbers then
		return s.numbers
	end
	local m = M()
	local plane = m.Tables.plane(key)
	local seats, from = {}, nil
	for _, seat in m.Tables.seatsOf(key) do
		local x, y = m.TableItems.planPoint(seat.Position, m.Kit.Building)
		local p = { seat, x, y }
		table.insert(seats, p)
		if not from or p[3] > from[2] then
			from = { p[2], p[3] }
		end
	end
	local plate = numberPlate(s)
	if plate then
		local x, y = m.TableItems.planPoint(plate.Position, m.Kit.Building)
		from = { x, y }
	end
	local cx, cy = m.TableItems.planPoint((plane :: CFrame).Position, m.Kit.Building)
	s.numbers = if from then m.PlaceRules.number(seats, { cx, cy }, from) else {}
	return s.numbers :: { [any]: number }
end

-- a seat's planned place's mat: its centre on the top (X the diner's right, -Z toward the grill) and size, round its
-- pieces' footprints and MatMargin
local function matOf(s: State, seat: any): (CFrame?, Vector3?)
	local plan = s.plans[seat]
	if not plan then
		return nil, nil
	end
	local margin = M().Kit.Food.Place.MatMargin
	local p, f = plan.Plate.at, plan.f
	local right = f:Cross(Vector3.yAxis)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, c in circlesOf(plan) do
		local d = Vector3.new(c[1] - p.X, 0, c[2] - p.Z)
		local a, b = d:Dot(right), d:Dot(f)
		x0, x1 = math.min(x0, a - c[3]), math.max(x1, a + c[3])
		z0, z1 = math.min(z0, b - c[3]), math.max(z1, b + c[3])
	end
	local mid = p + right * ((x0 + x1) / 2) + f * ((z0 + z1) / 2)
	local at = CFrame.fromMatrix(Vector3.new(mid.X, s.top or p.Y, mid.Z), right, Vector3.yAxis)
	return at, Vector3.new(x1 - x0 + 2 * margin, 0, z1 - z0 + 2 * margin)
end

-- the player's Dine folder (Kit.Food.Place): their place's table, seat and away state, and the table's seats; gone
-- when they have no place
-- whether another diner holds a place at the table, seated or away within its hold (item 38: JOIN, and a shared move
-- only from a table no one else holds a place at)
local function anyoneBut(s: State, but: any): boolean
	for diner in s.owners do
		if diner ~= but then
			return true
		end
	end
	return false
end

local publishedKey: { [any]: string } = {} -- player -> the table whose Seats folder is up
local offers: { [any]: { key: string, seat: any } } = {} -- player -> the seat at another table they settled in
-- the SWITCH remote's per-player limiter (Setting.connect makes it; Setting.leave forgets a leaving player)
local switches: { forget: (any) -> () }? = nil
local function publish(player: any)
	local m = M()
	local P = m.Kit.Food.Place
	local key, s = nil, nil
	for k, st in states do
		if st.owners[player] then
			key, s = k, st
			break
		end
	end
	local dine = player:FindFirstChild(P.DineFolder)
	if not (s and key and player.Parent) then
		if dine then
			dine:Destroy()
		end
		publishedKey[player] = nil
		return
	end
	local o = s.owners[player]
	if not dine then
		dine = Instance.new("Folder")
		dine.Name = P.DineFolder
		dine.Parent = player
	end
	local numbers = numbersOf(s, key)
	if publishedKey[player] ~= key or not dine:FindFirstChild(P.SeatsFolder) then
		publishedKey[player] = key
		local old = dine:FindFirstChild(P.SeatsFolder)
		if old then
			old:Destroy()
		end
		local seats = Instance.new("Folder")
		seats.Name = P.SeatsFolder
		for seat, n in numbers do
			local v = Instance.new("ObjectValue")
			v.Name = tostring(n)
			v.Value = seat
			local at, size = matOf(s, seat)
			v:SetAttribute(P.MatAttribute, at)
			v:SetAttribute(P.MatSizeAttribute, size)
			v.Parent = seats
		end
		seats.Parent = dine
	end
	for _, v in (dine :: Instance):FindFirstChild(P.SeatsFolder):GetChildren() do
		if v:IsA("ObjectValue") then
			v:SetAttribute(P.HeldAttribute, not m.PlaceRules.free(s.owners, v.Value, player))
		end
	end
	local _, number = numberPlate(s)
	-- a table whose plate carries no digits (the lower floor's) has no name to show: its label gives the seat alone
	dine:SetAttribute(P.TableAttribute, if number then m.FoodRules.tableName(number, key, m.Kit.Food.Menu) else "")
	dine:SetAttribute(P.KeyAttribute, key)
	local ref = dine:FindFirstChild(P.PlaceRef)
	if not ref then
		ref = Instance.new("ObjectValue")
		ref.Name = P.PlaceRef
		ref.Parent = dine
	end
	(ref :: ObjectValue).Value = o.seat
	local away = true
	for _, d in s.seated do
		if d == player then
			away = false
		end
	end
	-- the away ring's start: o.lastAt (the server time, frozen while they are off the table's seats) is when the hold counts from
	dine:SetAttribute(P.AwaySinceAttribute, if away then o.lastAt else nil)
	dine:SetAttribute(P.AwayAttribute, away)
	dine:SetAttribute(P.SeatAttribute, numbers[o.seat]) -- the client reads the rest when it changes
	-- the offer (item 38): the seat they settled in at another table, while they still sit there
	local offer = offers[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if offer and not (humanoid and humanoid.SeatPart == offer.seat) then
		offers[player], offer = nil, nil
	end
	local offerRef = dine:FindFirstChild(P.OfferRef)
	local there = offer and states[offer.key]
	if offer and there then
		if not offerRef then
			offerRef = Instance.new("ObjectValue")
			offerRef.Name = P.OfferRef
			offerRef.Parent = dine
		end
		(offerRef :: ObjectValue).Value = offer.seat
		local _, theirNumber = numberPlate(there)
		local at, size = matOf(there, offer.seat)
		dine:SetAttribute(
			P.OfferTableAttribute,
			if theirNumber then m.FoodRules.tableName(theirNumber, offer.key, m.Kit.Food.Menu) else ""
		)
		dine:SetAttribute(P.OfferJoinAttribute, anyoneBut(there, player))
		dine:SetAttribute(P.OfferHeldAttribute, not m.PlaceRules.free(there.owners, offer.seat, player))
		dine:SetAttribute(P.OfferMatAttribute, at)
		dine:SetAttribute(P.OfferMatSizeAttribute, size)
		dine:SetAttribute(P.OfferSeatAttribute, numbersOf(there, offer.key)[offer.seat]) -- last: the client asks then
	else
		if offerRef then
			offerRef:Destroy()
		end
		dine:SetAttribute(P.OfferSeatAttribute, nil)
		for _, name in
			{
				P.OfferTableAttribute,
				P.OfferJoinAttribute,
				P.OfferHeldAttribute,
				P.OfferMatAttribute,
				P.OfferMatSizeAttribute,
			}
		do
			dine:SetAttribute(name, nil)
		end
	end
end

-- every player holding a place at s, or in `also`, published again
local function publishAll(s: State, also: { any }?)
	for diner in s.owners do
		if isPlayer(diner) then
			publish(diner)
		end
	end
	for _, diner in also or {} do
		if isPlayer(diner) then
			publish(diner)
		end
	end
end

-- ---------------------------------------------------------------- the sitting
-- a place's entries go
local function drop(place: Place)
	M().SettingSpots.drop(M(), place)
	for _, entry in place do
		if typeof(entry) == "Instance" and entry.Parent then
			M().TableItems.remove(entry)
		end
	end
end

-- Setting.onEnded's hooks: fn(diner, key, seat) as one place ends at a table (vacate, or a place no one holds cleared
-- for a move across tables)
local endedFns: { (any, string, any) -> () } = {}
local function ended(s: State, key: string, seat: any)
	local diner = s.diners[seat]
	s.diners[seat] = nil
	for _, fn in table.clone(endedFns) do
		task.spawn(fn, diner, key, seat)
	end
end

-- every laid place no diner holds and nobody sits on (by the last pass) ends: its entries go, and its seat's empty
-- place shows again at the next showPieces; Setting.onEnded's hooks run for each. True when one did.
local function vacate(s: State, key: string): boolean
	local held = {}
	for _, o in s.owners do
		held[o.seat] = true
	end
	local any = false
	for seat, place in s.places do
		if not held[seat] and s.seated[seat] == nil then
			drop(place)
			s.places[seat] = nil
			ended(s, key, seat)
			any = true
		end
	end
	return any
end

-- the players with no place at the table settled on another diner's place (PlaceRules.blocked): each one's Player
-- carries that place's mat (Kit.Food.Place.TakenMatSizeAttribute, then TakenMatAttribute) while they sit there, for
-- their client's note; nil once they stand, claim or the table clears (settled nil: everyone's goes)
local function tellTaken(s: State, settled: { [any]: any }?)
	local P = M().Kit.Food.Place
	local now = if settled ~= nil then M().PlaceRules.blocked(s.owners, settled) else {}
	for diner, seat in now do
		if isPlayer(diner) and s.taken[diner] ~= seat then
			s.taken[diner] = seat
			local at, size = matOf(s, seat)
			diner:SetAttribute(P.TakenMatSizeAttribute, size)
			diner:SetAttribute(P.TakenMatAttribute, at) -- last: the client shows the note then
		end
	end
	for diner in s.taken do
		if now[diner] == nil then
			s.taken[diner] = nil
			diner:SetAttribute(P.TakenMatAttribute, nil)
			diner:SetAttribute(P.TakenMatSizeAttribute, nil)
		end
	end
end

function Setting.seat(key: string, now: number?)
	local s = stateOf(key)
	local m = M()
	prune(s)
	s.sat = true
	local layout = layoutOf(s, key)
	if not layout then
		return
	end
	local t = now or os.clock()
	local sliding = m.Kit.Npc.SlidingAttribute
	local seated, present, slidingSet = {}, {}, {}
	local moved = false
	for _, seat in m.Tables.seatsOf(key) do
		local h = seat.Occupant
		local char = h and h.Parent
		local diner = char and (m.Players:GetPlayerFromCharacter(char) or char)
		seated[seat] = diner
		if diner then
			present[diner] = true -- on the table's seats: their place holds, settled or not
		end
		-- a diner sliding along a bench is not yet in its seat: it claims none on the way
		if diner and char:GetAttribute(sliding) then
			slidingSet[diner] = true
		end
		if s.seated[seat] ~= diner then
			moved = true
		end
	end
	-- only a diner on the same seat two passes running claims it (the open end before a bench slide never does)
	local settled = m.PlaceRules.settled(s.seated, seated, slidingSet)
	s.seated = seated
	-- a player whose place is at another table claims nothing here: their client asks first (item 38), and their place
	-- stays held there until they choose SWITCH (Setting.move) or it ends
	local offered = {}
	for seat, diner in settled do
		if isPlayer(diner) then
			local placeKey = Setting.placeOf(diner)
			if placeKey and placeKey ~= key then
				settled[seat] = nil
				offered[diner] = true
				local was = offers[diner]
				if not (was and was.key == key and was.seat == seat) then
					offers[diner] = { key = key, seat = seat }
					publish(diner)
				end
			end
		end
	end
	for diner, offer in offers do
		if offer.key == key and not offered[diner] then
			offers[diner] = nil
			publish(diner)
		end
	end
	local claims, dropped = m.PlaceRules.claim(s.owners, settled, t, holdOf, present, s.checked)
	local others = {}
	for _, c in claims do
		sitOrder += 1
		s.owners[c.diner].at = sitOrder
		-- a diner has one place in the house: an NPC's seat taken here ends its place at any other table (a player's
		-- never comes here while they hold one: the offer above)
		for otherKey, other in states do
			if otherKey ~= key and other.owners[c.diner] then
				local was = other.owners[c.diner].seat
				other.owners[c.diner] = nil
				dress(other, was)
				table.insert(others, other)
			end
		end
		if not s.places[c.seat] then
			layPlace(s, key, c.seat)
		end
		s.diners[c.seat] = c.diner
	end
	-- the centre comes with the table's first place: a player sitting here on an offer (their place elsewhere) lays none
	if not s.centre and next(s.owners) ~= nil then
		layCentre(s, key, layout)
	end
	tellTaken(s, settled)
	local gone = vacate(s, key)
	if moved or gone or #claims > 0 or #dropped > 0 then
		dressAll(s)
	end
	showPieces(s, key)
	for _, other in others do
		publishAll(other)
	end
	publishAll(s, dropped)
end

-- the player's place, wherever they sit: its table's key and its seat, or nil
function Setting.placeOf(player: any): (string?, any?)
	for key, s in states do
		local o = s.owners[player]
		if o then
			return key, o.seat
		end
	end
	return nil, nil
end

-- whether the player is a diner of the table: their place is there, seated or away within its hold (item 32: only they
-- get its tablet), or the host desk holds the table for them on their way (Setting.lead)
function Setting.assigned(player: any, key: string): boolean
	local s = states[key]
	return (s ~= nil and s.owners[player] ~= nil) or leads[player] == key
end

-- the table the host desk holds for a player on their way to it (brief 29), or nil to end it
function Setting.lead(player: any, key: string?)
	leads[player] = key
end

function Setting.numberOf(key: string): number?
	local s = states[key]
	if not s then
		return nil
	end
	prune(s)
	local _, number = numberPlate(s)
	return number
end

-- whether a player's place is held at the table (the sitting lasts while it is, seated or not)
function Setting.held(key: string): boolean
	local s = states[key]
	if s then
		for diner in s.owners do
			if isPlayer(diner) then
				return true
			end
		end
	end
	return false
end

function Setting.release(key: string, diner: any)
	local s = states[key]
	local o = s and s.owners[diner]
	if o then
		s.owners[diner] = nil
		-- item 41: the place they take again while still seated is a checked one (PlaceRules.claim)
		if isPlayer(diner) then
			s.checked[diner] = true
		end
		dress(s, o.seat)
		vacate(s, key)
		showPieces(s, key)
		publishAll(s, { diner })
	end
end

-- the player ordered at the table: a checked place there, or the one they take next, holds as usual (item 41)
function Setting.ordered(player: any, key: string)
	local s = states[key]
	if s then
		M().PlaceRules.ordered(s.owners, s.checked, player)
	end
end

-- the player's place at one table is no longer theirs and their CHECK mark there goes (Setting.leave's and
-- Setting.unassign's per-table part): a place nobody sits on ends, one they still sit on stays for their next claim.
-- True when they held a place there.
local function unplace(s: State, key: string, player: any): boolean
	s.checked[player] = nil
	local o = s.owners[player]
	if o == nil then
		return false
	end
	s.owners[player] = nil
	dress(s, o.seat)
	vacate(s, key)
	showPieces(s, key)
	return true
end

-- a player leaving the server: their place everywhere is no longer theirs
function Setting.leave(player: any)
	for key, s in states do
		unplace(s, key, player)
	end
	local limiter = switches
	if limiter ~= nil then
		limiter.forget(player)
	end
	publishedKey[player] = nil
	leads[player] = nil
	offers[player] = nil
	pairHeld[player] = nil
end

-- the player's client records for one table (Setting.unassign's, pure: the tables passed in): their move offer to a
-- seat there ends, and the Seats folder published for it is no longer theirs. True when an offer ended.
function Setting.forgetAt(
	key: string,
	player: any,
	offerOf: { [any]: { key: string, seat: any } },
	published: { [any]: string }
): boolean
	if published[player] == key then
		published[player] = nil
	end
	local offer = offerOf[player]
	if offer ~= nil and offer.key == key then
		offerOf[player] = nil
		return true
	end
	return false
end

-- the host desk's RELEASE (bug 6): the player's place, the desk's hold and their move offer at that table end, as if
-- they had never sat there, with no CHECK mark (still seated, they claim a new place at the next pass). True when the
-- place or the hold was theirs.
function Setting.unassign(key: string, player: any): boolean
	local released = false
	local offerEnded = Setting.forgetAt(key, player, offers, publishedKey)
	local s = states[key]
	if s ~= nil and unplace(s, key, player) then
		released = true
		publishAll(s, { player })
	elseif offerEnded and isPlayer(player) then
		publish(player)
	end
	if leads[player] == key then
		leads[player] = nil
		released = true
	end
	return released
end

-- moves a place's entries from its seat's plan to another seat's, its spots with them (SettingSpots.move), and the
-- pieces on its plate with the plate (fromKey: the table the place comes from, when it moves across tables: its
-- entries go to this table's folders)
local function relay(s: State, key: string, place: Place, to: any, fromKey: string?)
	local m = M()
	local A = m.Kit.Food.Detail.Attr
	local plan = s.plans[to]
	if not plan then
		return
	end
	local yawF = bearing(plan.f)
	local folder = settingsFolder(key)
	local function put(entry: Instance?, at: CFrame)
		if entry and entry.Parent then
			m.TableItems.set(entry, { [A.Pivot] = at })
			if entry.Parent ~= folder then
				entry.Parent = folder
			end
		end
	end
	local function foot(name: string): Vector3
		return footOn(s, plan[name].at, plan[name].circles)
	end
	local plate = place.Plate
	local was = plate and plate.Parent and plate:GetAttribute(A.Pivot)
	local plateAt = pivotAt(plan.Plate.at, 0)
	put(plate, plateAt)
	put(place.Chopsticks, pivotAt(foot("Utensils"), yawF))
	put(place.Cup, pivotAt(foot("Cup"), yawF))
	put(place.Dish, pivotAt(foot("Dish"), yawF + 180))
	for _, entry in { place.Plate, place.Cup } do
		if entry and entry.Parent then
			m.TableItems.seat(entry, to)
		end
	end
	m.SettingSpots.move(m, if fromKey ~= nil then fromKey else key, key, to, place)
	if typeof(was) ~= "CFrame" then
		return
	end
	-- the pieces lying on the plate (Food's onPlate lays them at its centre) go with it, seated at the new seat
	local E = m.Kit.Food.Eat
	local food = workspace:FindFirstChild(E.WorkspaceFolder)
	local tables = food and food:FindFirstChild(E.TablesFolder)
	local plateR = m.FoodModels.footprint("Plate")
	local shift = plateAt.Position - was.Position
	local into = nil -- this table's Tables folder, made when a piece comes from another table
	for _, entry in m.TableItems.entries(tables and tables:FindFirstChild(fromKey or key)) do
		local at = entry:GetAttribute(A.Pivot)
		if entry:GetAttribute(A.FoodKind) == E.Piece and typeof(at) == "CFrame" then
			local d = at.Position - was.Position
			if Vector2.new(d.X, d.Z).Magnitude <= plateR then
				m.TableItems.set(entry, { [A.Pivot] = at + shift })
				m.TableItems.seat(entry, to) -- whoever moves an entry seats it: the place's end clears it by its seat
				if fromKey and fromKey ~= key then
					into = into
						or m.TableItems.table(
							child(child(workspace, E.WorkspaceFolder), E.TablesFolder),
							key,
							Vector3.new(plateAt.Position.X, s.top or plateAt.Position.Y, plateAt.Position.Z)
						)
					entry.Parent = into
				end
			end
		end
	end
end

function Setting.onEnded(fn: (any, string, any) -> ()): () -> ()
	table.insert(endedFns, fn)
	return function()
		local i = table.find(endedFns, fn)
		if i then
			table.remove(endedFns, i)
		end
	end
end

local movedFns: { (any, string, string, any, any) -> () } = {}
function Setting.onMoved(fn: (any, string, string, any, any) -> ()): () -> ()
	table.insert(movedFns, fn)
	return function()
		local i = table.find(movedFns, fn)
		if i then
			table.remove(movedFns, i)
		end
	end
end

-- SWITCH to another table (item 38): the player's place (its entries, the pieces on its plate) moves from table
-- fromKey to the seat they sit on at table key; a place there that no diner holds is cleared first. onMoved runs after.
local function moveAcross(player: any, fromKey: string, key: string, toSeat: any): boolean
	local m = M()
	local a, s = states[fromKey], states[key]
	local o = a and a.owners[player]
	if not (o and s and layoutOf(s, key) and s.plans[toSeat]) or not m.PlaceRules.free(s.owners, toSeat, player) then
		return false
	end
	-- only to the seat the server offered them (item 38): settled there, not on their first pass
	if not m.PlaceRules.offered(offers[player], key, toSeat) then
		return false
	end
	local left = s.places[toSeat]
	if left then
		drop(left)
		s.places[toSeat] = nil
		ended(s, key, toSeat)
	end
	local place = a.places[o.seat]
	if place then
		relay(s, key, place, toSeat, fromKey)
		a.places[o.seat] = nil
		s.places[toSeat] = place
	end
	a.diners[o.seat] = nil
	s.diners[toSeat] = player
	a.owners[player] = nil
	sitOrder += 1
	s.owners[player] = { seat = toSeat, lastAt = o.lastAt, at = sitOrder, checked = o.checked }
	offers[player] = nil
	vacate(a, fromKey)
	showPieces(a, fromKey)
	showPieces(s, key)
	dressAll(a)
	dressAll(s)
	publishAll(a)
	publish(player)
	local info = { oldEmpty = not anyoneBut(a, player), newOccupied = anyoneBut(s, player) }
	info.shared = info.oldEmpty and not info.newOccupied
	for _, fn in table.clone(movedFns) do
		task.spawn(fn, player, fromKey, key, toSeat, info)
	end
	return true
end

-- SWITCH (items 29 and 38): the player's place moves to the seat they sit on, at its table (a place left there by an
-- earlier diner goes to the player's old seat) or at another (moveAcross), when no other diner's place is there. True
-- when it moved.
function Setting.move(player: any, toSeat: any): boolean
	local m = M()
	local key = typeof(toSeat) == "Instance" and m.Tables.ofSeat(toSeat)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (key and humanoid and humanoid.SeatPart == toSeat) then
		return false
	end
	local fromKey = Setting.placeOf(player)
	if fromKey and fromKey ~= key then
		return moveAcross(player, fromKey, key :: string, toSeat)
	end
	local s = states[key]
	local o = s and s.owners[player]
	if not (s and o and o.seat ~= toSeat) then
		return false
	end
	if not m.PlaceRules.free(s.owners, toSeat, player) then
		return false
	end
	local from = o.seat
	local mine, left = s.places[from], s.places[toSeat]
	if mine then
		relay(s, key :: string, mine, toSeat)
	end
	if left then
		relay(s, key :: string, left, from)
	end
	s.places[toSeat], s.places[from] = mine, left
	s.diners[toSeat], s.diners[from] = s.diners[from], s.diners[toSeat]
	o.seat = toSeat
	vacate(s, key :: string)
	showPieces(s, key :: string)
	dressAll(s)
	publishAll(s)
	return true
end

-- the client's remote (Kit.Food.Place.Remote under remotes): (Kit.Food.Place.SwitchAction, seat). Once, from the runtime.
local connected = false
-- the class a SWITCH's seat must be, and the reasons a message is refused after admission (warned once each)
local SEAT_CLASS = "Seat"
local REFUSED = table.freeze({ NotSeat = "Setting.NotSeat", Move = "Setting.Move" })
function Setting.connect(remotes: Instance)
	if connected then
		return
	end
	connected = true
	local place = M().Kit.Food.Place
	local name, switchAction = place.Remote, place.SwitchAction
	local remote = remotes:FindFirstChild(name)
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remotes
	end
	local shared = game:GetService("ReplicatedStorage").DalbitShared
	local Limiter = require(shared.Limiter)
	local SayOnce = require(shared.SayOnce)
	local gaps = M().PlaceRules.switchGaps(place)
	local limiter: Limiter.Limiter<Player> = Limiter.new(gaps, SayOnce.new(warn))
	switches = limiter
	local say = SayOnce.new(warn)
	-- the server's lifetime: connected once, never dropped
	local _switched = (remote :: RemoteEvent).OnServerEvent:Connect(
		function(player: Player, action: unknown, seat: unknown)
			if typeof(seat) ~= "Instance" or not seat:IsA(SEAT_CLASS) then
				say(REFUSED.NotSeat, "Setting: a Place message whose seat is not a Seat is dropped")
				return
			end
			local act = M().PlaceRules.admit(action, gaps, function(a: string): boolean
				return limiter.allow(player, a, os.clock())
			end, say)
			if act ~= switchAction then
				return
			end
			if not Setting.move(player, seat) then
				say(REFUSED.Move, "Setting: a SWITCH was refused (not on that seat, no offer for it, or a place there)")
			end
		end
	)
end

-- A fully set table for checks: the sitting's setting with a place laid at every seat, sat or not.
function Setting.preview(key: string)
	Setting.seat(key)
	local s = states[key]
	if s and s.layout then
		for _, seat in M().Tables.seatsOf(key) do
			if not s.places[seat] then
				layPlace(s, key, seat)
			end
		end
		showPieces(s, key)
	end
end

-- How the table's setting fitted (after seat or preview): { places = { [the seat's path, numbered] =
-- "laid"|"mirrored"|"over" }, missing = { centre pieces with no room }, entries = the entries laid, ring = the spots
-- handed out on the fallback ring (no free spot left) }.
function Setting.report(key: string)
	local s = states[key]
	local out = { places = {}, missing = {}, entries = 0, ring = 0 }
	if not s then
		return out
	end
	out.ring = s.ring
	for seat, plan in s.plans do
		-- the seat's path under the table, numbered where it repeats (a bench's seats, the soban's cushions)
		local full = seat:GetFullName()
		local at = string.find(full, "." .. key .. ".", 1, true)
		local name = if at then string.sub(full, at + #key + 2) else full
		local k, n = name, 1
		while out.places[k] ~= nil do
			n += 1
			k = name .. "#" .. n
		end
		out.places[k] = plan.fit
	end
	out.missing = s.missing or {}
	local food = workspace:FindFirstChild(M().Kit.Food.Eat.WorkspaceFolder)
	local settings = food and food:FindFirstChild(M().Kit.Food.Table.SettingsFolder)
	local mine = settings and settings:FindFirstChild(key)
	if mine then
		out.entries = #M().TableItems.entries(mine)
	end
	return out
end

function Setting.clear(key: string)
	local s = states[key]
	if not s then
		return
	end
	local food = workspace:FindFirstChild(M().Kit.Food.Eat.WorkspaceFolder)
	local settings = food and food:FindFirstChild(M().Kit.Food.Table.SettingsFolder)
	local mine = settings and settings:FindFirstChild(key)
	if mine then
		for _, entry in M().TableItems.entries(mine) do
			M().TableItems.remove(entry)
		end
	end
	M().SettingSpots.clear(M(), key)
	s.layout, s.top, s.restOn, s.centre, s.missing, s.ring, s.numbers = nil, nil, nil, nil, nil, 0, nil
	s.sat, s.centreAt = false, nil
	table.clear(s.under)
	table.clear(s.checked)
	table.clear(s.plans)
	table.clear(s.places)
	table.clear(s.diners)
	tellTaken(s, nil)
	local gone = {}
	for diner in s.owners do
		table.insert(gone, diner)
	end
	table.clear(s.owners)
	table.clear(s.seated)
	publishAll(s, gone)
	showPieces(s, key)
end

function Setting.spot(key: string, r: number): (number, number, number, number)
	local s = stateOf(key)
	local m = M()
	local cfg = m.Kit.Food.Setting
	-- a table not sat has no live setting: no layout is made over it
	local layout = if s.sat then layoutOf(s, key) else nil
	local plane, panR = m.Tables.plane(key)
	local top = s.top or (plane :: CFrame).Position.Y
	local centre = Vector3.new(plane.Position.X, top, plane.Position.Z)
	local v
	if layout then
		local x, z = layout:nearest(r)
		if x then
			v = Vector3.new(x, top, z)
		end
	end
	if not v then
		-- no free spot: round a ring just past the grill's rim from plate east, an item's width apart
		local ringR = panR + cfg.RimT + cfg.Gap + r
		local a = s.ring * 2 * (r + cfg.Gap) / ringR
		s.ring += 1
		v = centre + m.BuildingFrame.toWorldVector(m.Kit.Building, math.cos(a), math.sin(a), 0) * ringR
	end
	-- top itself, not v.Y (a Vector3 holds it to float32)
	local x, y, z = m.TableItems.planPoint({ X = v.X, Y = top, Z = v.Z }, m.Kit.Building)
	return x, y, z, bearing(v - centre)
end

function Setting.plateOf(key: string, seat: any): Instance?
	local s = states[key]
	if s == nil then
		return nil
	end
	local placeSeat = M().PlaceRules.placeSeatOf(s.owners, seat, s.seated[seat])
	if placeSeat == nil then
		-- a placeless diner on another diner's held place: no plate (a query; FoodGrill warns where a piece is lost)
		return nil
	end
	local place = s.places[placeSeat]
	local entry = if place ~= nil then place.Plate else nil
	return if entry ~= nil and entry.Parent ~= nil then entry else nil
end

-- every BasePart a marked instance stands for
local function partsOf(d: Instance): { BasePart }
	if d:IsA("BasePart") then
		return { d }
	end
	local out = {}
	if d:IsA("Model") or d:IsA("Folder") then
		for _, p in d:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(out, p)
			end
		end
	end
	return out
end

local started = false
function Setting.start()
	if started then
		return
	end
	started = true
	local attr = M().Kit.Grills.SettingOf
	local function look(d: Instance)
		local key = d:GetAttribute(attr)
		if type(key) == "string" then
			Setting.register(key, partsOf(d))
		end
	end
	for _, d in workspace:GetDescendants() do
		look(d)
	end
	workspace.DescendantAdded:Connect(function(d)
		-- a Model's parts are added after it: its key is read once it is filled
		if d:GetAttribute(attr) ~= nil then
			task.defer(look, d)
		end
	end)
end

-- ---------------------------------------------------------------- flair (6c)
function Setting.equip(player: any, set: any?)
	flair[player] = set
	for _, s in states do
		if s.owners[player] then
			dressAll(s)
		end
	end
	if flairHook ~= nil then
		flairHook(player, Setting.flairOf(player))
	end
end

-- the player's hand holds a pair (PairInHand) or lets it go: their laid chopsticks are hidden or shown again
function Setting.pairHeld(player: any, held: boolean)
	if held then
		pairHeld[player] = true
	else
		pairHeld[player] = nil
	end
	for _, s in states do
		if s.owners[player] then
			dressAll(s)
		end
	end
end

function Setting.setOf(player: any): any?
	return flair[player]
end

function Setting.flairOf(player: any): string?
	local set = flair[player]
	return if set ~= nil then set[M().Kit.Profile.Flair.CHOPSTICKS] else nil
end

function Setting.onFlair(fn: ((player: any, flairId: string?) -> ())?)
	flairHook = fn
end

return Setting
