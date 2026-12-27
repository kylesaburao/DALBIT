--!strict
-- The grills' and tablet places' registry (phase 6b1; docs/detail-notes/6b/interfaces.md, "Tables" and "TabletPlace"),
-- and the tables' classes and access (6b3 C8): every grill a diner cooks on, by its GrillKey, with its seats, its size
-- class, its cooking plane and its Grill record (ReplicatedStorage.DalbitFood.Grill, one per grill, created here). The
-- names are Kit.Grills': a grill is a Part tagged Tag with the attributes Key and Size (a Kit.Food.Grill.Capacity key);
-- its top face's centre is the cooking plane's centre, its X and Z sizes the cooking area. Its seats are the targets of
-- the ObjectValues in the Folder (SeatList) its ObjectValue Seats points at (the communal trench's sections, which
-- arrive tagged), or else the Seats under its nearest ancestor Model holding any.
--
-- For the grill tables (the Building's models named by Kit.Food.Table.Kinds that carry Kit.Motion.SeatedAttribute, their
-- grill top's centre) start adds that Part itself, named Kit.Grills.Tag in the table's model: invisible, no collision or
-- query, its top on the grate (that centre less Kit.Detail.GRATE_DROP), as wide as the grill's pan
-- (Kit.Food.Table.GrillPan, the grate's diameter), turned with the building frame (Kit.Building's yaw) so its axes are
-- the plate's as a built grill Part's are; its Key is the model's name and its Size FoodRules.sizeOf its seats. Its
-- centre, SizzleAt, is a point the Build carries onto the frame, so it stands in the world as read.
--
--   Tables.start(building)      -- tags the Building's grill tables and registers every tagged grill, now and as they
--                               -- come (the trench's); again on a new Building (the old registry is dropped)
--   Tables.all()                -- the grill keys, sorted
--   Tables.grillOf(key)         -- the grill's Grill record
--   Tables.size(key)            -- its GrillSize
--   Tables.seatsOf(key)         -- its Seats (a grill's or a tablet place's)
--   Tables.ofSeat(seat)         -- the grill or tablet place key a Seat belongs to, or nil
--   Tables.plane(key)           -- the cooking plane's centre (a CFrame, +Y up), its inscribed radius, its half
--                               -- extents (X, Z in the plane's frame) and whether it is round (a grill table's pan)
--                               -- or its rectangle (a trench section)
--   Tables.partOf(key)          -- the grill's Part
--   Tables.modelOf(key)         -- the table's Model (the Seats' holder), or nil for a trench section
--   Tables.plateOf(key, seat)   -- the diner's Plate entry (Setting.plateOf)
--   Tables.grillKeyOf(seat)     -- the grill key a Seat belongs to, or nil (nil at a tablet place's seats)
--
-- Tablet places (decisions 24-30; Kit.Food.Table's TabletPlace names): a place with a tablet and no grill (the glass
-- bar, UMBRA, ECLIPSE, the cart, the jeongja) is an Attachment named TabletPlaceName, tagged TabletPlaceTag, anywhere in
-- the Workspace, with its TabletPlaceAttribute (a Kit.Food.Menu.Places entry) and TabletPlaceKeyAttribute (its key), and
-- an ObjectValue TabletPlaceSeats naming its seats (a Folder of ObjectValues to the Seats, as a trench section's, or a
-- Folder or Model holding them). A tablet place's key has seats, a place and an anchor: ofSeat and seatsOf answer for it
-- as for a grill's; it has no grill, no size, no plane, no Part, no Model and no setting (grillOf, size, plane, partOf,
-- modelOf are nil, and it is not in all()). A key is a grill's or a place's, never both: the one registered first keeps
-- it.
--   Tables.syncPlaces()         -- reads every tagged Attachment and makes the places the registry's: new ones in, gone
--                               -- ones out, a changed place, anchor, class or seat list taken again (the runtime calls
--                               -- it every pass, so a place added or removed later follows within a pass)
--   Tables.places()             -- the tablet places' keys, sorted
--   Tables.placeOf(key)         -- a tablet place's menu place, or nil (a grill's key, or none)
--   Tables.anchorOf(key)        -- a tablet place's Attachment, or nil
--   Tables.titleOf(key)         -- a tablet place's own title-row words (its T.TabletPlaceTitleAttribute), or nil
--   Tables.hasTablet(key)       -- whether a tablet place builds a tablet (false for T.TabletPlaceTabletAttribute =
--                               -- false; false for a grill's key or none)
--   Tables.tabletKeyOf(key, from?, reach?) -- the key whose tablet takes a tablet place's pieces with no top
--                               -- (FoodRules.tabletKey: its own, else another key of its place with a tablet), or nil;
--                               -- with from (a seat's position) and reach, only a tablet whose anchor is within reach
--                               -- of from: its own, else the nearest
--
-- Set-down anchors (C8; Kit.Food.Table's SetDown names, Kit.setDowns writes them): a bare ledge or rail with no seats is
-- an Attachment named SetDownName, tagged SetDownTag, on its top, with its key (SetDownKeyAttribute) and the area its
-- Ledge spot takes (SetDownSizeAttribute, a flat Vector3 in the Attachment's axes). Its key is an Open surface of its own:
-- classOf says Open and boxOf is the Attachment's area, so near, inReach and staffReach answer for it; it has no seats, no
-- place, no tablet, no grill and is not in all() or places(). A key a grill, a place or an earlier set-down holds is
-- refused (the registered anchor keeps it).
--   Tables.syncSetDowns()       -- reads every tagged Attachment and makes the set-downs the registry's (the runtime calls
--                               -- it every pass beside syncPlaces)
--   Tables.setDownKeys()        -- frozen sorted set-down keys for this refresh, walked by staff clearing alongside
--                               -- Open surface IDs (FoodTablets.clearOpen)
--   Tables.setDownOf(key)       -- { key, anchor, pivot (the Attachment's world CFrame, Y up), size (its flat Vector3) }, or nil
--   Tables.setSetDowns(list)    -- the registry's pure core, which syncSetDowns drives and the offline tests call with
--                               -- stand-ins (list: { { key, anchor, pivot, size } }); it returns the keys it refused,
--                               -- key -> "taken"
--
-- Group keys own orders. The same key addresses the primary surface. Extra surface IDs are internal.
--   Tables.surfaces()           -- frozen sorted surface IDs for this refresh, distinct from the groups in places()
--   Tables.surfaceSeats(id), surface(id)   local registry for Spots and staff
--   Tables.destination(player,key)  authorized tablet destination, seated or standing
--   Tables.destinationFor(key,seat?)   server resolution without a player (staff and NPCs)
--   Tables.current(d)   same anchor, geometry and seat, independent of diner reach
-- Classes and access (C8; Kit.Food.Table.Class, Kit.Food.Open):
--   Tables.CLASS                -- Kit.Food.Table.Class: Assigned, Open
--   Tables.SCREEN               -- the tablet's Screen values (TabletScreen.SCREEN, their one definition)
--   Tables.classOf(key)         -- Assigned for a grill's key; a tablet place's class from its Attachment's
--                               -- T.ClassAttribute (Open, or Assigned where it says so or says nothing); Open for a
--                               -- set-down's; nil for no key
--   Tables.isMember(player, key) -- Open: true. Assigned: Setting.assigned (a held place, or the party's lead) or seated
--                               -- on one of its seats
--   Tables.staffReach(character, key) -- the root within Kit.Food.Open.Reach of the table's edge, standing or not, seated or
--                               -- not (the staff presses of TABLESIDE GRILL); Tables.staffReachOf(distance?, O) is its pure rule
--   Tables.near(character, key) -- Assigned: seated at key. Open: an occupant at that exact top, or a root within Kit.Food.Open.Reach of its
--                               -- edge (boxOf), standing still or not (who keeps an Open table from clearing)
--   Tables.inReach(character, key) -- near, and at an Open table standing still (the root's flat speed under
--                               -- Kit.Food.Open.StillSpeed): the hand's reach
--   Tables.mayOrder(player, key) -- Assigned: orderOf (isMember's facts, less a seat at a grill table while the
--                               -- player's place is held at another: KEEP lays nothing at the new seat, item 38). Open:
--                               -- near (an order is a press on the MENU, not the hand's)
--   Tables.boxOf(key)           -- the surface's flat footprint (Box): a grill's Part; a tablet place's Attachment's
--                               -- parent Part, else the anchor as a point; a set-down's pivot and size
-- Pure (plain values; the offline tests drive them):
--   Tables.memberOf(class, assigned, seatedHere) -> boolean
--   Tables.orderOf(class, isTabletPlace, assigned, seatedHere, placeElsewhere) -> boolean   memberOf, except a seat at
--                               -- an Assigned grill table (not a tablet place) orders nothing while the player's place
--                               -- (Setting.placeOf) is at another key: their orders follow that place
--   Tables.edgeDistance(box, x, z) -> number      studs from a flat point to the box's edge, 0 inside
--   Tables.reachOf(class, seatedHere, distance?, speed?, O) -> boolean   O: Kit.Food.Open; a nil speed skips the still
--                               -- check (near), a nil distance is out of reach
--
--   Tables.configure(T, grillCfg, names, menu?, open?, motion?) / Tables.add(key, part, seats, size, model) /
--   Tables.setPlaces(list) / Tables.reset()
--                               -- the registry's pure core, which start and syncPlaces drive and the offline tests
--                               -- call with stand-ins (T: Kit.Food.Table; grillCfg: Kit.Food.Grill; names: Kit.Grills;
--                               -- menu: Kit.Food.Menu; open: Kit.Food.Open; motion: Kit.Motion;
--                               -- list: { { key, place, anchor, seats, name?, tablet?, class? } }, the places now; it
--                               -- returns the keys it refused, key -> "taken")
-- Mirror of studio/services/ServerScriptService/DalbitFood/Tables.luau in the project folder.

-- this module's folder and ReplicatedStorage.DalbitFood (nil offline, where the cross-folder requires are relative paths)
type GrillT = typeof(require("../../ReplicatedStorage/DalbitFood/Grill"))
type TabletScreenT = typeof(require("../../ReplicatedStorage/DalbitFood/TabletScreen"))
type KitT = typeof(require(game.ServerStorage.DalbitBuild.Kit))
local thisScript = script
local here = if thisScript then thisScript.Parent else nil
local FoodNames = require("./FoodNames")
local FoodRules = require("./FoodRules")
local RIG, MODULE = FoodNames.RIG, FoodNames.MODULE
-- the shared module FoodNames does not name
local NAMES = table.freeze({ TabletScreen = "TabletScreen", LifeGeo = "LifeGeo" })
local shared = if here ~= nil then game:GetService("ReplicatedStorage"):WaitForChild(MODULE.Shared) else nil
local Grill: GrillT = require(
	if shared ~= nil then shared:WaitForChild(MODULE.Grill) else "../../ReplicatedStorage/DalbitFood/Grill"
) :: GrillT
local TabletScreen: TabletScreenT = require(
	if shared ~= nil then shared:WaitForChild(NAMES.TabletScreen) else "../../ReplicatedStorage/DalbitFood/TabletScreen"
) :: TabletScreenT

-- Instances, CFrames and Grill records, typed as any so the offline luau-analyze, which has no Roblox type definitions,
-- reports only real problems
type Inst = any

local TableSurfaces = require("./TableSurfaces")
export type Destination = TableSurfaces.Destination
local Tables = {}

export type Class = string
export type Classes = { Assigned: Class, Open: Class }
-- a surface's flat footprint: its centre (cx, cz), its own X axis flattened (ax, az, a unit vector) and its half extents
-- along that axis (hx) and the one across it (hz); a point has both half extents 0
export type Box = { cx: number, cz: number, ax: number, az: number, hx: number, hz: number }
export type OpenCfg = { Reach: number, StillSpeed: number }

type Entry = { key: string, part: Inst, seats: { Inst }, size: string, grill: Inst, model: Inst? }
export type SetDown = { key: string, anchor: Inst, pivot: Inst, size: Inst }
type Place = TableSurfaces.Place
type FloorAt = (Vector3) -> string?
local floorAt: FloorAt? = nil
local registry = TableSurfaces.new()

local T: any, grillCfg: any, N: any, M: any, O: any, MOTION: any = nil, nil, nil, nil, nil, nil
local entries: { [string]: Entry } = {}
local placeEntries = registry.groups
local setDownEntries: { [string]: SetDown } = {}
local EMPTY_KEYS: { string } = table.freeze({})
local surfaceIds, ledgeKeys = EMPTY_KEYS, EMPTY_KEYS
local seatKey: { [Inst]: string } = {}
local connections: { RBXScriptConnection } = {}

Tables.SCREEN = TabletScreen.SCREEN
-- the classes are Kit's: on the server from the first require (the end of this file), offline once configure is called
Tables.CLASS = nil :: Classes?

function Tables.configure(t: any, g: any, names: any, menu: any?, open: any?, motion: any?, floor: FloorAt?)
	floorAt = floor
	T, grillCfg, N, M = t, g, names, menu
	if open ~= nil then
		O = open
	end
	if motion ~= nil then
		MOTION = motion
	end
	if t ~= nil and t.Class ~= nil then
		Tables.CLASS = t.Class
	end
end

function Tables.reset()
	table.clear(entries)
	registry = TableSurfaces.new()
	placeEntries = registry.groups
	table.clear(setDownEntries)
	surfaceIds, ledgeKeys = EMPTY_KEYS, EMPTY_KEYS
	table.clear(seatKey)
end

-- registers a grill: its record is made here; a key already taken by another Part (or a place) keeps the first
-- (nil, "taken")
function Tables.add(key: string, part: Inst, seats: { Inst }, size: string, model: Inst?): (Entry?, string?)
	local old = entries[key]
	if (old ~= nil and old.part ~= part) or registry.tops[key] ~= nil then
		return nil, "taken"
	end
	if old ~= nil then
		return old, nil
	end
	local entry: Entry =
		{ key = key, part = part, seats = seats, size = size, grill = Grill.new(size, grillCfg), model = model }
	entries[key] = entry
	for _, seat in seats do
		seatKey[seat] = key
	end
	return entry, nil
end

function Tables.remove(key: string)
	local entry = entries[key]
	if entry ~= nil then
		for _, seat in entry.seats do
			if seatKey[seat] == key then
				seatKey[seat] = nil
			end
		end
		entries[key] = nil
	end
end

local function sortedView<V>(records: { [string]: V }): { string }
	local keys: { string } = {}
	for key in records do
		table.insert(keys, key)
	end
	table.sort(keys)
	return table.freeze(keys)
end

-- the places now, as the registry's: a key a grill holds, or one an earlier record in `list` took, is refused unless
-- the registered place's own anchor carries it (that one is kept); a seat a grill holds stays the grill's
function Tables.setPlaces(list: { Place }): { [string]: string }
	for seat in registry.atSeat do
		if entries[seatKey[seat]] == nil then
			seatKey[seat] = nil
		end
	end
	local refused
	registry, refused = TableSurfaces.collect(registry, list, entries, seatKey)
	placeEntries = registry.groups
	surfaceIds = sortedView(registry.tops)
	return refused
end

-- the set-downs now, as the registry's: a key a grill, a place or an earlier record in `list` holds is refused, unless the
-- registered set-down's own anchor carries it (that one is kept)
function Tables.setSetDowns(list: { SetDown }): { [string]: string }
	local refused: { [string]: string }, keep: { [string]: SetDown } = {}, {}
	for _, r in list do
		local old, kept = setDownEntries[r.key], keep[r.key]
		local wins = kept == nil or (old ~= nil and old.anchor == r.anchor and kept.anchor ~= r.anchor)
		if entries[r.key] == nil and registry.tops[r.key] == nil and wins then
			if kept ~= nil then
				refused[r.key] = "taken"
			end
			keep[r.key] = r
		else
			refused[r.key] = "taken"
		end
	end
	table.clear(setDownEntries)
	for key, r in keep do
		setDownEntries[key] = { key = key, anchor = r.anchor, pivot = r.pivot, size = r.size }
	end
	ledgeKeys = sortedView(setDownEntries)
	return refused
end

function Tables.setDownKeys(): { string }
	return ledgeKeys
end

function Tables.setDownOf(key: string): SetDown?
	return setDownEntries[key]
end

function Tables.surfaces(): { string }
	return surfaceIds
end

function Tables.surfaceSeats(id: string): { Seat }
	local top = registry.tops[id]
	return if top ~= nil then top.seats else {}
end

function Tables.surface(id: string): Destination?
	return TableSurfaces.surface(registry, id, nil)
end

function Tables.current(d: Destination): boolean
	return TableSurfaces.current(registry, d)
		and (
			here == nil
			or (
				d.anchor:IsDescendantOf(workspace)
				and d.anchor:HasTag(T.TabletPlaceTag)
				and (d.seat == nil or d.seat:IsDescendantOf(workspace))
			)
		)
end

function Tables.destinationFor(key: string, seat: Seat?): Destination?
	local id = if seat ~= nil then registry.atSeat[seat] else key
	local d = if id ~= nil then TableSurfaces.surface(registry, id, seat) else nil
	if d == nil or d.key ~= key or not Tables.current(d) then
		return nil
	end
	if seat == nil and (not d.tablet or d.class ~= T.Class.Open or d.size.X <= 0 or d.size.Z <= 0) then
		return nil
	end
	return d
end

function Tables.places(): { string }
	local out = {}
	for key in placeEntries do
		table.insert(out, key)
	end
	table.sort(out)
	return out
end

function Tables.placeOf(key: string): string?
	local e = placeEntries[key]
	return if e ~= nil then e.place else nil
end

function Tables.anchorOf(key: string): Inst?
	local e = registry.tops[key]
	return if e ~= nil then e.anchor else nil
end

function Tables.titleOf(key: string): string?
	local e = placeEntries[key]
	return if e ~= nil then e.name else nil
end

function Tables.hasTablet(key: string): boolean
	local e = placeEntries[key]
	return e ~= nil and e.tablet == true
end

function Tables.tabletKeyOf(key: string, from: Inst?, reach: number?): string?
	local places: { [string]: { place: string, tablet: boolean, d: number? } } = {}
	for k, e in placeEntries do
		places[k] = {
			place = e.place,
			tablet = e.tablet == true,
			d = if from ~= nil then (e.anchor.WorldPosition - from).Magnitude else nil,
		}
	end
	return FoodRules.tabletKey(key, places, if from ~= nil then reach else nil)
end

function Tables.grillKeyOf(seat: Inst): string?
	local key = if seat ~= nil then seatKey[seat] else nil
	return if key ~= nil and entries[key] ~= nil then key else nil
end

function Tables.all(): { string }
	local out = {}
	for key in entries do
		table.insert(out, key)
	end
	table.sort(out)
	return out
end

function Tables.grillOf(key: string): Inst?
	local e = entries[key]
	return if e ~= nil then e.grill else nil
end

function Tables.size(key: string): string?
	local e = entries[key]
	return if e ~= nil then e.size else nil
end

function Tables.seatsOf(key: string): { Inst }
	local e = entries[key]
	if e ~= nil then
		return e.seats
	end
	local p = placeEntries[key]
	return if p ~= nil then p.seats else {}
end

function Tables.ofSeat(seat: Inst): string?
	return if seat ~= nil then seatKey[seat] else nil
end

function Tables.partOf(key: string): Inst?
	local e = entries[key]
	return if e ~= nil then e.part else nil
end

function Tables.modelOf(key: string): Inst?
	local e = entries[key]
	return if e ~= nil then e.model else nil
end

function Tables.plane(key: string): (Inst?, number?, Inst?, boolean?)
	local e = entries[key]
	if e == nil then
		return nil, nil, nil, nil
	end
	local p = e.part
	return p.CFrame * CFrame.new(0, p.Size.Y / 2, 0),
		math.min(p.Size.X, p.Size.Z) / 2,
		Vector2.new(p.Size.X / 2, p.Size.Z / 2),
		p:GetAttribute(T.RoundAttribute) == true
end

-- Setting requires this module, so it is required on first use and typed by the calls made here (a typed require
-- of it would be a cycle)
type SettingCalls = {
	plateOf: (key: string, seat: Inst) -> Instance?,
	assigned: (player: Inst, key: string) -> boolean,
	placeOf: (player: Inst) -> (string?, Inst?),
}
local function settingModule(): SettingCalls
	assert(here ~= nil, "Tables: Setting is required on the server only")
	return require(here:WaitForChild(MODULE.Setting)) :: SettingCalls
end

function Tables.plateOf(key: string, seat: Inst): Inst?
	return settingModule().plateOf(key, seat)
end

-- ---------------------------------------------------------------- classes and access: the pure rules
local function classes(): Classes
	return assert(Tables.CLASS, "Tables: Kit.Food.Table.Class not configured")
end

function Tables.memberOf(class: Class, assigned: boolean, seatedHere: boolean): boolean
	if class == classes().Open then
		return true
	end
	return assigned or seatedHere
end

function Tables.orderOf(
	class: Class,
	isTabletPlace: boolean,
	assigned: boolean,
	seatedHere: boolean,
	placeElsewhere: boolean
): boolean
	if class == classes().Open or assigned then
		return true
	end
	if seatedHere and placeElsewhere and not isTabletPlace then
		return false
	end
	return Tables.memberOf(class, assigned, seatedHere)
end

function Tables.edgeDistance(box: Box, x: number, z: number): number
	local dx, dz = x - box.cx, z - box.cz
	local u = dx * box.ax + dz * box.az -- along the box's X
	local v = -dx * box.az + dz * box.ax -- across it
	local ou, ov = math.max(math.abs(u) - box.hx, 0), math.max(math.abs(v) - box.hz, 0)
	return math.sqrt(ou * ou + ov * ov)
end

function Tables.reachOf(class: Class, seatedHere: boolean, distance: number?, speed: number?, o: OpenCfg): boolean
	if class ~= classes().Open then
		return seatedHere
	end
	if distance == nil or (not seatedHere and distance > o.Reach) then
		return false
	end
	return speed == nil or speed < o.StillSpeed
end

-- a staff player's reach at any table: within O.Reach of its edge, standing or not, seated or not (O: Kit.Food.Open)
function Tables.staffReachOf(distance: number?, o: OpenCfg): boolean
	return distance ~= nil and distance <= o.Reach
end

-- ---------------------------------------------------------------- classes and access: the game's
function Tables.classOf(key: string): Class?
	local C = Tables.CLASS
	if C == nil then
		return nil
	end
	if entries[key] ~= nil then
		return C.Assigned
	end
	local e = registry.tops[key]
	if e == nil then
		return if setDownEntries[key] ~= nil then C.Open else nil
	end
	return if e.class == C.Open then C.Open else C.Assigned
end

-- the footprint of a frame (a CFrame) and its size, flattened
local function frameBox(cf: Inst, size: Inst): Box
	local x = cf.XVector
	local len = math.sqrt(x.X * x.X + x.Z * x.Z)
	local ax = if len > 0 then x.X / len else 1
	local az = if len > 0 then x.Z / len else 0
	return { cx = cf.Position.X, cz = cf.Position.Z, ax = ax, az = az, hx = size.X / 2, hz = size.Z / 2 }
end

-- a Part's footprint, flattened
local function partBox(p: Inst): Box
	return frameBox(p.CFrame, p.Size)
end

function Tables.boxOf(key: string): Box?
	local e = entries[key]
	if e ~= nil then
		return partBox(e.part)
	end
	local setDown = setDownEntries[key]
	if setDown ~= nil then
		return frameBox(setDown.pivot, setDown.size)
	end
	local top = registry.tops[key]
	if top ~= nil and top.pivot ~= nil and top.size ~= nil then
		return frameBox(top.pivot, top.size)
	end
	local anchor = Tables.anchorOf(key)
	if anchor == nil then
		return nil
	end
	local parent = anchor.Parent
	if parent ~= nil and parent:IsA("BasePart") then
		return partBox(parent)
	end
	local at = anchor.WorldPosition
	return { cx = at.X, cz = at.Z, ax = 1, az = 0, hx = 0, hz = 0 }
end

-- whether the character sits on one of key's seats
local function seatedAt(character: Inst, key: string): boolean
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(RIG.Humanoid) else nil
	local seat = if humanoid ~= nil then humanoid.SeatPart else nil
	if seat == nil or seat.Occupant ~= humanoid then
		return false
	end
	if registry.tops[key] ~= nil then
		return registry.atSeat[seat] == key
	end
	return seatKey[seat] == key
end

-- the root's flat distance to key's edge and its flat speed, or nil (no root, no footprint)
local function rootFacts(character: Inst, key: string, checkFloor: boolean): (number?, number?)
	local root = if character ~= nil then character:FindFirstChild(RIG.Root) else nil
	local box = Tables.boxOf(key)
	if root == nil or box == nil then
		return nil, nil
	end
	local p, v = root.Position, root.AssemblyLinearVelocity
	if checkFloor then
		local top, ledge = registry.tops[key], setDownEntries[key]
		local pivot = if top ~= nil then top.pivot elseif ledge ~= nil then ledge.pivot else nil
		local floor = floorAt
		local level = if floor ~= nil then floor(p) else nil
		if pivot == nil or floor == nil or level == nil or floor(pivot.Position) ~= level then
			return nil, nil
		end
	end
	return Tables.edgeDistance(box, p.X, p.Z), math.sqrt(v.X * v.X + v.Z * v.Z)
end

function Tables.isMember(player: Inst, key: string): boolean
	local class = Tables.classOf(key)
	if class == nil then
		return false
	end
	if class == classes().Open then
		return true
	end
	if placeEntries[key] ~= nil then
		local d = Tables.destination(player, key)
		return d ~= nil and d.seat ~= nil
	end
	return Tables.memberOf(class, settingModule().assigned(player, key) == true, seatedAt(player.Character, key))
end

local function reach(character: Inst, key: string, still: boolean): boolean
	local class = Tables.classOf(key)
	if class == nil or O == nil then
		return false
	end
	local distance, speed = rootFacts(character, key, class == classes().Open)
	local moving = if still then (if speed ~= nil then speed else math.huge) else nil
	return Tables.reachOf(class, seatedAt(character, key), distance, moving, O)
end

-- the character's root is within Kit.Food.Open.Reach of the table's edge, standing or not: the staff presses' reach (never
-- the diner's hand, which stays seated-only at an Assigned table)
function Tables.staffReach(character: Inst, key: string): boolean
	if Tables.classOf(key) == nil or O == nil then
		return false
	end
	local distance = rootFacts(character, key, false)
	return Tables.staffReachOf(distance, O)
end

function Tables.near(character: Inst, key: string): boolean
	return reach(character, key, false)
end

function Tables.inReach(character: Inst, key: string): boolean
	return reach(character, key, true)
end

function Tables.destination(player: Player, key: string): Destination?
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(RIG.Humanoid) :: Humanoid? else nil
	if humanoid == nil then
		return nil
	end
	local seat = humanoid.SeatPart
	if seat ~= nil and (not seat:IsA("Seat") or seat.Occupant ~= humanoid) then
		return nil
	end
	local d = Tables.destinationFor(key, seat :: Seat?)
	if d == nil or (d.class == classes().Open and not Tables.near(character, d.surface)) then
		return nil
	end
	return d
end

-- Held pours and the hand scene follow the recipient's seat. Assigned access stays group-wide.
function Tables.handKey(character: Inst, key: string?): string?
	if key == nil or Tables.classOf(key) ~= classes().Open then
		return key
	end
	local humanoid = character:FindFirstChildOfClass(RIG.Humanoid)
	local seat = if humanoid ~= nil then humanoid.SeatPart else nil
	if seat == nil or seat.Occupant ~= humanoid then
		return nil
	end
	local d = Tables.destinationFor(key, seat)
	return if d ~= nil then d.surface else nil
end

-- Loose entries live under their TABLE key. Revalidate their physical ID before using it for access.
function Tables.entrySurface(key: string, entry: Instance): string?
	local id = entry:GetAttribute(T.SurfaceAttribute)
	if id == nil then
		return key
	end
	local top = if type(id) == "string" then registry.tops[id] else nil
	return if top ~= nil and top.key == key then top.surface else nil
end

function Tables.mayOrder(player: Inst, key: string): boolean
	if registry.tops[key] ~= nil then
		return Tables.destination(player, key) ~= nil
	end
	local class = Tables.classOf(key)
	if class == nil then
		return false
	end
	if class == classes().Open then
		return false
	end
	local setting = settingModule()
	local placeKey = setting.placeOf(player)
	return Tables.orderOf(
		class,
		Tables.placeOf(key) ~= nil,
		setting.assigned(player, key) == true,
		seatedAt(player.Character, key),
		placeKey ~= nil and placeKey ~= key
	)
end

-- ---------------------------------------------------------------- the Roblox side
local function seatsUnder(holder: Inst): { Inst }
	local out = {}
	for _, d in holder:GetDescendants() do
		if d:IsA("Seat") then
			table.insert(out, d)
		end
	end
	return out
end

-- the seats an ObjectValue names: the targets of the ObjectValues in the Folder it points at, and any Seat under it
local function seatsNamed(ref: Inst?): { Inst }?
	if ref == nil or not ref:IsA("ObjectValue") or ref.Value == nil then
		return nil
	end
	local out = {}
	for _, v in ref.Value:GetChildren() do
		if v:IsA("ObjectValue") and v.Value ~= nil and v.Value:IsA("Seat") then
			table.insert(out, v.Value)
		end
	end
	for _, seat in seatsUnder(ref.Value) do
		if not table.find(out, seat) then
			table.insert(out, seat)
		end
	end
	return out
end

-- a tagged grill Part's seats (the contract's two ways) and the Model holding them
local function seatsFor(part: Inst): ({ Inst }, Inst?)
	local named = seatsNamed(part:FindFirstChild(N.Seats))
	if named ~= nil then
		return named, nil
	end
	local node = part.Parent
	while node ~= nil and node ~= workspace do
		if node:IsA("Model") then
			local seats = seatsUnder(node)
			if #seats > 0 then
				return seats, node
			end
		end
		node = node.Parent
	end
	return {}, nil
end

local function register(part: Inst)
	if not part:IsA("BasePart") then
		return
	end
	local key, size = part:GetAttribute(N.Key), part:GetAttribute(N.Size)
	if type(key) ~= "string" or type(size) ~= "string" or not grillCfg.Capacity[size] then
		warn("Tables: a tagged grill without a good " .. N.Key .. " and " .. N.Size .. ": " .. part:GetFullName())
		return
	end
	local seats, model = seatsFor(part)
	local _, why = Tables.add(key, part, seats, size, model)
	if why ~= nil then
		warn("Tables: two grills share the key " .. key .. "; the first is kept: " .. part:GetFullName())
	end
end

local function isGrillTable(m: Inst): boolean
	if not m:IsA("Model") or typeof(m:GetAttribute(MOTION.SeatedAttribute)) ~= "Vector3" then
		return false
	end
	for _, pattern in T.Kinds do
		if string.find(m.Name, pattern) then
			return true
		end
	end
	return false
end

-- the grill table's grill Part, added once (a second start finds it), turned as the Building (turn: the frame's yaw,
-- nil at the identity frame), so its axes are the table's as a built grill Part's are
local function tagTable(m: Inst, D: any, turn: CFrame?)
	local part = m:FindFirstChild(N.Tag)
	if part == nil then
		local pan = m:FindFirstChild(T.GrillPan, true)
		if pan == nil then
			warn("Tables: no " .. T.GrillPan .. " in " .. m:GetFullName())
			return
		end
		local r = pan.Size.Y / 2 -- a Kit.cylinder's local X is its axis: Y and Z are its diameter
		local top = m:GetAttribute(MOTION.SeatedAttribute) - Vector3.new(0, D.GRATE_DROP, 0)
		part = Instance.new("Part")
		part.Name = N.Tag
		part.Size = Vector3.new(2 * r, D.COPLANAR_SET, 2 * r)
		local at = CFrame.new(top - Vector3.new(0, D.COPLANAR_SET / 2, 0))
		part.CFrame = if turn ~= nil then at * turn else at
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Transparency, part.CastShadow = 1, false
		part:SetAttribute(N.Key, m.Name)
		part:SetAttribute(N.Size, FoodRules.sizeOf(#seatsUnder(m), T))
		part:SetAttribute(T.RoundAttribute, true) -- the pan's circle; a built grill Part (the trench's) is its rectangle
		part.Parent = m
	end
	if not part:HasTag(N.Tag) then
		part:AddTag(N.Tag)
	end
end

-- a tablet place's class from its Attachment: one of CLASS, else Assigned (none given), or Assigned with a warning once
-- per anchor (a value that is none of them)
local warnedClass: { [Inst]: boolean } = {}
local function classOfAnchor(anchor: Inst): Class
	local C = classes()
	local value = anchor:GetAttribute(T.ClassAttribute)
	if value == C.Open or value == C.Assigned then
		warnedClass[anchor] = nil
		return value
	end
	if value ~= nil and warnedClass[anchor] == nil then
		warnedClass[anchor] = true
		warn(
			"Tables: a tablet place's "
				.. T.ClassAttribute
				.. " "
				.. tostring(value)
				.. " is none of Kit.Food.Table.Class; it is Assigned: "
				.. anchor:GetFullName()
		)
	end
	return C.Assigned
end

-- forgets the warnings of anchors no longer in the Workspace
local function pruneWarned(map: { [Inst]: any })
	for anchor in map do
		if not anchor:IsDescendantOf(workspace) then
			map[anchor] = nil
		end
	end
end

-- the tablet places in the Workspace now; one with bad attributes is left out, with a warning once per reason
local warned: { [Inst]: string } = {}
local warnedKeys: { [string]: boolean } = {}
function Tables.syncPlaces()
	local CollectionService = game:GetService("CollectionService")
	local list: { Place } = {}
	for _, anchor in CollectionService:GetTagged(T.TabletPlaceTag) do
		if anchor:IsA("Attachment") and anchor.Name == T.TabletPlaceName and anchor:IsDescendantOf(workspace) then
			local attrs = anchor:GetAttributes()
			local r, why = FoodRules.tabletPlace(attrs, T, M)
			local id, frame, size =
				attrs[T.SurfaceAttribute], attrs[T.SurfaceFrameAttribute], attrs[T.SurfaceSizeAttribute]
			if
				id ~= nil
				and (
					type(id) ~= "string"
					or id == ""
					or #id > M.MaxKeyLength
					or typeof(frame) ~= "CFrame"
					or typeof(size) ~= "Vector3"
				)
			then
				r, why = nil, "invalid surface"
			end
			if r ~= nil then
				table.insert(list, {
					key = r.key,
					place = r.place,
					anchor = anchor,
					name = r.name,
					tablet = r.tablet,
					class = classOfAnchor(anchor),
					surface = id,
					pivot = if id == nil then anchor.WorldCFrame else anchor.WorldCFrame * frame,
					size = if id == nil then Vector3.zero else size,
					seats = seatsNamed(anchor:FindFirstChild(T.TabletPlaceSeats)) or {},
				})
				warned[anchor] = nil
			elseif warned[anchor] ~= tostring(why) then
				local reason = tostring(why)
				warned[anchor] = reason
				warn("Tables: a tablet place left out (" .. reason .. "): " .. anchor:GetFullName())
			end
		end
	end
	pruneWarned(warned)
	pruneWarned(warnedClass)
	local refused = Tables.setPlaces(list)
	for key in refused do
		if not warnedKeys[key] then
			warnedKeys[key] = true
			warn("Tables: a tablet place's key " .. key .. " is taken by a grill or another place; the first is kept")
		end
	end
	for key in warnedKeys do
		if refused[key] == nil then
			warnedKeys[key] = nil
		end
	end
end

-- the set-downs in the Workspace now; one with a bad key or size is left out, with a warning once per reason
local warnedSetDown: { [Inst]: string } = {}
local warnedSetDownKeys: { [string]: boolean } = {}
function Tables.syncSetDowns()
	local CollectionService = game:GetService("CollectionService")
	local list: { SetDown } = {}
	for _, anchor in CollectionService:GetTagged(T.SetDownTag) do
		if anchor:IsA("Attachment") and anchor.Name == T.SetDownName and anchor:IsDescendantOf(workspace) then
			local key, size = anchor:GetAttribute(T.SetDownKeyAttribute), anchor:GetAttribute(T.SetDownSizeAttribute)
			if type(key) == "string" and key ~= "" and typeof(size) == "Vector3" then
				table.insert(list, { key = key, anchor = anchor, pivot = anchor.WorldCFrame, size = size })
				warnedSetDown[anchor] = nil
			elseif warnedSetDown[anchor] == nil then
				warnedSetDown[anchor] = "bad"
				warn(
					"Tables: a set-down left out (its "
						.. T.SetDownKeyAttribute
						.. " is no name or its "
						.. T.SetDownSizeAttribute
						.. " no Vector3): "
						.. anchor:GetFullName()
				)
			end
		end
	end
	pruneWarned(warnedSetDown)
	local refused = Tables.setSetDowns(list)
	for key in refused do
		if not warnedSetDownKeys[key] then
			warnedSetDownKeys[key] = true
			warn(
				"Tables: a set-down's key "
					.. key
					.. " is taken by a grill, a place or another set-down; the first is kept"
			)
		end
	end
	for key in warnedSetDownKeys do
		if refused[key] == nil then
			warnedSetDownKeys[key] = nil
		end
	end
end

local function kit(): KitT
	return require(game:GetService("ServerStorage"):WaitForChild(MODULE.Build):WaitForChild(MODULE.Kit)) :: KitT
end

-- the frame's yaw as a turn about world +Y, nil at the identity frame (BuildingFrame, Kit's sibling)
local function frameTurn(Kit: KitT): CFrame?
	local BuildingFrame = require(game:GetService("ServerStorage").DalbitBuild.BuildingFrame)
	if BuildingFrame.isIdentity(Kit.Building) then
		return nil
	end
	return CFrame.Angles(0, BuildingFrame.yawRadians(Kit.Building), 0)
end

function Tables.start(building: Inst)
	local CollectionService = game:GetService("CollectionService")
	local Kit = kit()
	type LifeGeo = typeof(require(game.ServerScriptService.DalbitNpcs.LifeGeo))
	local LifeGeo =
		require(game:GetService("ServerScriptService"):WaitForChild(MODULE.Npcs):WaitForChild(NAMES.LifeGeo)) :: LifeGeo
	Tables.configure(
		Kit.Food.Table,
		Kit.Food.Grill,
		Kit.Grills,
		Kit.Food.Menu,
		Kit.Food.Open,
		Kit.Motion,
		LifeGeo.floorAt
	)
	local tag = N.Tag
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	Tables.reset()
	local turn = frameTurn(Kit)
	for _, d in building:GetDescendants() do
		if isGrillTable(d) then
			xpcall(tagTable, function(err)
				warn("Tables: " .. d:GetFullName() .. ": " .. tostring(err))
			end, d, Kit.Detail, turn)
		end
	end
	-- only this Building's grills: an old one still standing keeps its own
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsDescendantOf(building) then
			register(part)
		end
	end
	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
			-- a section built later may set its attributes just after the tag
			task.defer(function()
				if part:IsDescendantOf(building) then
					register(part)
				end
			end)
		end)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part)
			local key = part:GetAttribute(N.Key)
			if type(key) == "string" and entries[key] ~= nil and entries[key].part == part then
				Tables.remove(key)
			end
		end)
	)
end

-- the classes, the Open tables' values and the motion names from the first require on the server (Kit is there before
-- any script runs), so access reads them before start
if here ~= nil then
	local Kit = kit()
	Tables.CLASS = Kit.Food.Table.Class
	O, MOTION = Kit.Food.Open, Kit.Motion
end

return Tables
