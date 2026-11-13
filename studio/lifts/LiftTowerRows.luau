--!strict
-- The Seoul towers' lift banks (brief 42 answers 6, 10, 19, 26, 49 and 104; brief 64 items 21 and 22): one bank or more
-- per tower, each its cars (1호기, 2호기 and on: the numbers with Kit.Lifts.Display's CarUnit) on a lift wall of
-- its own, its directory plate titled with the tower's names, its staff teleports in the Towers group under the tower.
-- On a tower of several banks every bank's plate lists all of the tower's stops, lowest first, each marked with the
-- names of the bank that serves it (Kit.Lifts.TowerBanks by the bank's wall, Core for the tower's own bank); a wall
-- with no names there leaves each plate listing its own bank's floors, with a problem line. A rider changes banks on
-- foot between two stops at one level (SKY GATE's park: the core's SkyFloor and each leg's LegPark stop).
-- The rows are the towers' landings (studio/context/seoul_towers_lift.py's lifts_row, one per tower and landing):
-- SeoulPlan.Towers.Lifts[towerKey][floorKey], every z above the street. A tower's stops are its rows' floor keys:
-- Lobby and SkyFloor on every tower with a bank (a tower with no rows, absent or an empty table, has none: GUST, whose
-- way up is the house's lifts), the rest optional (Terrace; SKY GATE's legs' LegPark1, LegPark2 and LegTerrace1 to
-- LegTerrace6). Each stop's role, an entry of Kit.Lifts.TowerFloors (cfg.roles), is its row's role field, or its floor
-- key when the row names none: Lobby (figure L, 로비 LOBBY), SkyFloor (전망대 SKY DECK), Terrace (테라스 TERRACE),
-- SKY GATE's leg stops' own, and SkyGarden (the Sky Garden's names, Kit.SkyGarden.Name), which SKY GATE's SkyFloor row
-- names, so its three park stops read alike. A role with a label (the lobby's) is the stop's figure with the ground's
-- counter (Kit.Lifts.GroundN); any other stop's figure and counter are its row's storey. Each floor's key is
-- <towerKey>_<floorKey> and its names its role's; the tower's names are SeoulPlan.Towers.Facade.towers' (key, nameKo,
-- nameEn). A row's path is the
-- LiftLobby model's dotted path, with or without its leading Workspace segment; a Tower's lobby is the path under
-- Workspace. The shaft's sizes are the house's (Plan's LIFT_SIZE, LIFT_DOOR, LIFT_DOOR_H, LIFT_PITCH, LOBBY_WALL and
-- the shaft depth from LOBBY and CORE), which the landing is built from.
-- A row's plan numbers other than z (faceX, inward, door1Y, pitch, doors, callPanel, directory, teleport, depth, panelD
-- and bayWidth) are in its bank's frame's local plan coordinates (LiftFrame): the unturned layout, across local plan x,
-- which the bank's turn and pivot turn into the world (the built point is pivot + rotate(turn)(local - pivot)); a row
-- with neither field is unturned, its local coordinates the plan's.
-- A row carries, each required (a missing one or a wrong type refuses its bank):
--   z: number                 its finished floor's level above the street
--   path: string              its LiftLobby model's dotted path
--   faceX: number             the lift wall's hall face, local x (the wall stands across local plan x)
--   inward: number            +1 or -1 along local x, into the hall
--   door1Y: number            the first door's middle along the wall, local y; pitch (Plan's LIFT_PITCH) to the next
--   pitch: number, doors: number   the doors' pitch and count (the bank's cars)
--   callPanel, directory, teleport: { x, y, z }   the call panel's place (on the wall: x is faceX), the directory
--                             plate's (its y the plate's centre, its x the cladding's face) and the staff teleport's
--                             landing
--   storey: number            a whole number: the stop's figure and counter, for a stop whose role has no label
-- and may carry, each optional (a wrong type refuses its bank):
--   wall: string     letters and digits: the lift wall it stands on, naming its bank <towerKey>_<wall> (and its
--                    names, Kit.Lifts.TowerBanks[wall]); rows without one are the tower's own bank, named <towerKey>
--                    (its names TowerBanks.Core). SKY GATE's legs' rows give LegA (the -x leg) and LegB (the +x leg)
--   depth: number    the shaft's depth (> 0), used for the bank in place of the house's; one apart from the house's by
--                    more than DEPTH_TOL is used with a problem line naming the bank
--   framed: boolean  its floor's doors have architraves (TowerFloor.framed); absent, false
--   role: string     its stop's role, a key of Kit.Lifts.TowerFloors (one it names that is not there refuses its bank);
--                    absent, its floor key
--   panelD: number   the depth (>= 0) of the cladding on the hall's return wall past the directory bay: the plate's far
--                    edge stays clear of the cladding's face by Kit.Lifts.Directory.Margin, the plate centred on the
--                    row's directory point; a plate that cannot clear it is placed as without, with a problem line
--   bayWidth: number the directory bay's clear width (> 0) along the wall, the last door's opening's far edge to the
--                    cladding's face, which places that face for panelD's clearance; absent, the return wall stands
--                    as far past the directory point as the last door's opening is before it, and the cladding's face
--                    panelD in from it
--   turn: number     the bank's frame's turn, degrees counter-clockwise seen from above (plan x toward plan y)
--   pivot: { x, y }  the plan point the frame turns about; turn and pivot come together (one alone refuses the bank)
-- A bank is its rows, lowest first: two or more, all on one lift wall. Rows of one bank that differ in it (faceX,
-- inward, door1Y, pitch, doors, the call panel's and directory's y, turn and pivot (given by all its rows alike or by
-- none), and an optional field given by two rows with two values) refuse the bank; so does one stop alone, or a row that cannot be read. It reads depth, panelD and bayWidth
-- from the first of its rows that gives each, its door geometry from its lowest row, and its home is its lowest stop;
-- its cars are <bank><Kit.Lifts.CarName><i>. Pure Luau: no Roblox API, the plan passed in, so the offline tests drive
-- it (studio/lifts/tests/liftfields.luau and towerbanks.luau). It builds new tables and never changes the plan's.
--   LiftTowerRows.Key                    -- the plan's and the rows' keys it reads
--   LiftTowerRows.config(lifts, plan, frameW) -> Cfg   the values a bank is built with, from Kit.Lifts (its
--       TowerFloors, TowerBanks, TeleportGroup, CarName, GroundN and Directory.Margin), Plan and
--       Kit.Detail.LIFT_FRAME_W
--   LiftTowerRows.towers(plan, cfg) -> ({ Tower }, { string })   every tower's banks, the towers in the names' order
--       (the rest by key), a tower's banks by their lowest stop, and a problem line for each tower left out (rows
--       with no SkyFloor or Lobby row; a tower with no rows has no bank and no problem line), each bank left out (a row it cannot read or with no role, a wall not across local plan
--       x or not the house's shaft, a turn without a pivot or a pivot without a turn, two rows' walls apart, one stop alone), each tower built without its directory (no
--       names), and each bank built with a depth apart from the house's or with its plate placed as without panelD (it
--       cannot clear the panel), and each tower whose plates list their own stops (a wall with no names); none at all
--       when plan has no Towers.Lifts
--   LiftTowerRows.seoul(plan, cfg) -> ({ Tower }, { LiftFields.Chip }, { string })   every bank the Seoul plan gives
--       (the towers' banks, then LiftFields.towers' lifts below the street), their staff teleport chips (the Towers
--       group's, a tower's every stop under its heading, lowest first; then the Below group's, its lift-free stops
--       first) and every problem line
-- Types: Role, Cfg. LiftTowers.check judges the banks at server start (LiftBanks.towers), not here.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftTowerRows. Mirror of studio/lifts/LiftTowerRows.luau in the
-- project folder.
local LiftFields = require("./LiftFields")
local LiftFrame = require("./LiftFrame")
local LiftGeometry = require("./LiftGeometry")
local LiftTowers = require("./LiftTowers")

local LiftTowerRows = {}

type Tower = LiftTowers.Tower
type TowerFloor = LiftTowers.TowerFloor

LiftTowerRows.Key = table.freeze({
	Towers = "Towers",
	Lifts = "Lifts",
	Facade = "Facade",
	List = "towers",
	Key = "key",
	NameKo = "nameKo",
	NameEn = "nameEn",
	Lobby = "Lobby",
	Terrace = "Terrace",
	SkyFloor = "SkyFloor",
	Wall = "wall",
	Role = "role", -- a row's role (a key of Kit.Lifts.TowerFloors), when it is not the row's floor key
	Core = "Core", -- the tower's own bank's names' key (Kit.Lifts.TowerBanks), for rows that give no wall
	Workspace = "Workspace", -- a row's path may start at it; a Tower's lobby is the path under it
})

-- a floor's role names (Kit.Lifts.TowerFloors' entry): its Korean and English names, for the lobby its figure, and for
-- a stop whose rows a generator writes from Kit its storey (the rows carry it as their storey, which the stop shows)
export type Role = { ko: string, en: string, label: string?, storey: number? }
-- the values a bank is built with: group (its teleports' TeleportGroup), below (the levels below's), roles (by floor
-- key), carName (Kit.Lifts.CarName, after the bank's name and before the car's number), groundN (the lobby's counter
-- number), wall, size, depth, door, height and pitch (the house's shaft: Plan's), gap (the directory plate clear of the
-- last door's opening: an architrave and the directory's margin) and margin (Kit.Lifts.Directory.Margin)
export type Cfg = {
	group: string,
	below: string,
	roles: { [string]: Role },
	banks: { [string]: Names },
	carName: string,
	groundN: number,
	wall: number,
	size: number,
	depth: number,
	door: number,
	height: number,
	pitch: number,
	gap: number,
	margin: number,
}

-- a point of a row: local plan x and y, and z above the street
type Point = { x: number, y: number, z: number }
-- a landing's row (lifts_row), once checked
type Row = {
	z: number,
	path: string,
	faceX: number,
	inward: number,
	door1Y: number,
	pitch: number,
	doors: number,
	callPanel: Point,
	directory: Point,
	teleport: Point,
	storey: number?,
	wall: string?,
	depth: number?,
	framed: boolean?,
	role: string?,
	panelD: number?,
	bayWidth: number?,
	turn: number?,
	pivot: LiftFrame.Pivot?,
}
-- a bank's stop: key (its row's floor key), role (its names, Kit's) and its checked row
type Landing = { key: string, role: Role, row: Row }
-- a bank's rows as read: id (its name), landings (lowest first) and why it is refused (nil: it is not)
type BankRows = { id: string, wall: string, landings: { Landing }, why: string? }
-- a tower's names (its directory's title)
type Names = { ko: string, en: string }
-- a tower's banks as built: its key, its names (or none) and its banks
type TowerBanks = { key: string, names: Names?, banks: { Tower } }

local TABLE, STRING, NUMBER, BOOLEAN = "table", "string", "number", "boolean"
local PROBLEM = "LiftTowerRows: %s: %s"
-- a row's depth within this of the house's is the same depth: both come from one formula, the row's through the plan
-- export, which rounds its numbers
local DEPTH_TOL = 1e-3
local KEY_JOIN = "_" -- between a tower's key and its floor's (a floor key) or its wall's (a bank), as the levels below
local PATH_DOT = "." -- between a path's names
local WALL_NAME = "^%w+$" -- a wall's name: letters and digits, so its bank's name stays a valid attribute name's part

local Key = LiftTowerRows.Key
local ROOT = Key.Workspace .. PATH_DOT
-- the stops every tower with rows has: a tower without either builds no bank
local REQUIRED: { string } = table.freeze({ Key.Lobby, Key.SkyFloor })

-- the fields a row carries, by their types, and its points' fields
local ROW_FIELDS: { [string]: string } = table.freeze({
	z = NUMBER,
	path = STRING,
	faceX = NUMBER,
	inward = NUMBER,
	door1Y = NUMBER,
	pitch = NUMBER,
	doors = NUMBER,
	callPanel = TABLE,
	directory = TABLE,
	teleport = TABLE,
})
-- the fields a row may carry, by their types
local OPTIONAL_FIELDS: { [string]: string } = table.freeze({
	wall = STRING,
	depth = NUMBER,
	framed = BOOLEAN,
	role = STRING,
	panelD = NUMBER,
	bayWidth = NUMBER,
	turn = NUMBER,
	pivot = TABLE,
})
local POINTS: { string } = table.freeze({ "callPanel", "directory", "teleport" })
local POINT_FIELDS: { string } = table.freeze({ "x", "y", "z" })

-- t's field key, or nil when t is not a table
local function field(t: unknown, key: string): unknown
	if type(t) ~= TABLE then
		return nil
	end
	return (t :: { [string]: unknown })[key]
end

function LiftTowerRows.config(
	lifts: {
		TeleportGroup: { Towers: string, Below: string },
		TowerFloors: { [string]: Role },
		TowerBanks: { [string]: Names },
		CarName: string,
		GroundN: number,
		Directory: { Margin: number },
	},
	plan: {
		LIFT_SIZE: number,
		LIFT_DOOR: number,
		LIFT_DOOR_H: number,
		LIFT_PITCH: number,
		LOBBY_WALL: number,
		LOBBY: { number },
		CORE: { number },
		CORE_WALL: number,
	},
	frameW: number
): Cfg
	return {
		group = lifts.TeleportGroup.Towers,
		below = lifts.TeleportGroup.Below,
		roles = lifts.TowerFloors,
		banks = lifts.TowerBanks,
		carName = lifts.CarName,
		groundN = lifts.GroundN,
		wall = plan.LOBBY_WALL,
		size = plan.LIFT_SIZE,
		-- Moonlight's shaft depth, the lift wall's back face to the core wall's inner face, as s4's SHAFT_D
		depth = (plan.LOBBY[1] - plan.LOBBY_WALL) - (plan.CORE[1] + plan.CORE_WALL),
		door = plan.LIFT_DOOR,
		height = plan.LIFT_DOOR_H,
		pitch = plan.LIFT_PITCH,
		gap = frameW + lifts.Directory.Margin,
		margin = lifts.Directory.Margin,
	}
end

-- a row's path as the path under Workspace: its leading Workspace segment, if it has one, taken off
local function lobbyPath(path: string): string
	if string.find(path, ROOT, 1, true) == 1 then
		return string.sub(path, #ROOT + 1)
	end
	return path
end

-- why row (a landing's) cannot be read, or nil when it can; storey: whether its stop's figure is its storey (it then
-- needs one)
local function rowRefusal(row: unknown, storey: boolean, cfg: Cfg): string?
	if type(row) ~= TABLE then
		return "is not a table"
	end
	local r = row :: { [string]: unknown }
	for name, kind in ROW_FIELDS do
		if type(r[name]) ~= kind then
			return name .. " is not a " .. kind
		end
	end
	for name, kind in OPTIONAL_FIELDS do
		if r[name] ~= nil and type(r[name]) ~= kind then
			return name .. " is given but is not a " .. kind
		end
	end
	for _, name in POINTS do
		for _, axis in POINT_FIELDS do
			if type(field(r[name], axis)) ~= NUMBER then
				return name .. " is not a point"
			end
		end
	end
	local figure = r.storey
	if storey and (type(figure) ~= NUMBER or figure ~= math.floor(figure :: number)) then
		return "storey (the floor's figure) is not a whole number"
	end
	if r.turn ~= nil or r.pivot ~= nil then
		local why = LiftFrame.problem(r.turn, r.pivot)
		if why ~= nil then
			return why .. ": turn and pivot come together, the bank's frame"
		end
	end
	local ok = row :: Row
	local rules: { { boolean | string } } = {
		{ ok.inward == 1 or ok.inward == -1, "inward is not +1 or -1" },
		{ ok.callPanel.x == ok.faceX, "its call panel is off its wall: only a wall across local plan x is built" },
		{ ok.inward * (ok.directory.x - ok.faceX) >= 0, "its directory plate stands behind its wall" },
		{ ok.pitch == cfg.pitch, "its pitch is not the house's shafts' (Plan LIFT_PITCH)" },
		{ ok.doors >= 1 and ok.doors == math.floor(ok.doors), "doors is not a count of cars" },
		{ ok.depth == nil or ok.depth > 0, "depth is not positive" },
		{ ok.panelD == nil or ok.panelD >= 0, "panelD is negative" },
		{ ok.bayWidth == nil or ok.bayWidth > 0, "bayWidth is not positive" },
		{ ok.wall == nil or string.match(ok.wall, WALL_NAME) ~= nil, "wall is not a name of letters and digits" },
		{ #lobbyPath(ok.path) > 0, "its path names no model" },
	}
	for _, rule in rules do
		if rule[1] ~= true then
			return rule[2] :: string
		end
	end
	return nil
end

-- whether two rows' optional values agree: one of them not given, or both the same
local function agree(a: number?, b: number?): boolean
	return a == nil or b == nil or a == b
end

-- whether two rows' frames are one: both unturned, or the same turn about the same pivot
local function sameFrame(a: Row, b: Row): boolean
	local pa, pb = a.pivot, b.pivot
	if pa == nil or pb == nil then
		return pa == pb and a.turn == b.turn
	end
	return a.turn == b.turn and pa.x == pb.x and pa.y == pb.y
end

-- whether the two rows' walls are one: a bank's landings stack, so it has one wall in one frame (an optional value
-- given by one row only is the bank's; the frame is all its rows' or none's)
local function sameWall(a: Row, b: Row): boolean
	return a.faceX == b.faceX
		and sameFrame(a, b)
		and agree(a.depth, b.depth)
		and agree(a.panelD, b.panelD)
		and agree(a.bayWidth, b.bayWidth)
		and a.inward == b.inward
		and a.door1Y == b.door1Y
		and a.pitch == b.pitch
		and a.doors == b.doors
		and a.callPanel.y == b.callPanel.y
		and a.directory.y == b.directory.y
end

-- the tower's names by key (SeoulPlan.Towers.Facade.towers), and its keys in that order
local function namesOf(towers: unknown): ({ [string]: Names }, { string })
	local names, order = {}, {}
	local list = field(field(towers, Key.Facade), Key.List)
	if type(list) ~= TABLE then
		return names, order
	end
	for _, t in list :: { unknown } do
		local key, ko, en = field(t, Key.Key), field(t, Key.NameKo), field(t, Key.NameEn)
		if type(key) == STRING and type(ko) == STRING and type(en) == STRING then
			names[key :: string] = { ko = ko :: string, en = en :: string }
			table.insert(order, key :: string)
		end
	end
	return names, order
end

-- row as a TowerFloor at rootZ, named by role, its figure label and counter n
local function floorOf(row: Row, rootZ: number, role: Role, label: string, n: number): TowerFloor
	return {
		z = row.z + rootZ,
		lobby = lobbyPath(row.path),
		ko = role.ko,
		en = role.en,
		label = label,
		n = n,
		-- absent: the landing has no architraves, so the held strips sit tight round the openings
		framed = if row.framed ~= nil then row.framed else false,
		teleport = { row.teleport.x, row.teleport.y },
	}
end

-- the bank's value of an optional field (pick reads it off a row): the first of its rows', lowest first, that gives one
local function bankValue(landings: { Landing }, pick: (Row) -> number?): number?
	for _, landing in landings do
		local value = pick(landing.row)
		if value ~= nil then
			return value
		end
	end
	return nil
end

-- the bank's shaft depth: the rows' when they give one, else the house's; a note when the two are apart
local function depthOf(landings: { Landing }, cfg: Cfg): (number, string?)
	local depth = bankValue(landings, function(r: Row): number?
		return r.depth
	end)
	if depth == nil then
		return cfg.depth, nil
	end
	if math.abs(depth - cfg.depth) > DEPTH_TOL then
		return depth,
			string.format(
				"its rows' shaft depth %s is not the house's %s: the rows' is used",
				tostring(depth),
				tostring(cfg.depth)
			)
	end
	return depth, nil
end

-- the directory plate's span along the wall, a0 to a1, in the bay past the last door, centred on the row's directory
-- point, clear of that door's opening by gap; with panelD, its far edge also clear of the return wall's cladding's face
-- by the margin: that face bayWidth past the opening when the rows give it, else panelD in from the return wall, which
-- stands as far past the point as the opening is before it. A note when the plate cannot clear the cladding: it is then
-- placed as without panelD.
local function plateSpan(lobby: Row, panelD: number?, bayWidth: number?, cfg: Cfg): (number, number, string?)
	local lastA1 = lobby.door1Y + (lobby.doors - 1) * lobby.pitch + cfg.door / 2
	local bayHalf = lobby.directory.y - lastA1
	local half = bayHalf - cfg.gap
	local note: string? = nil
	if panelD ~= nil then
		local face = if bayWidth ~= nil then lastA1 + bayWidth else lobby.directory.y + bayHalf - panelD
		local clear = face - cfg.margin - lobby.directory.y
		if clear > 0 then
			half = math.min(half, clear)
		else
			note = "its directory plate cannot clear the return wall's panelD: placed as without it"
		end
	end
	return lobby.directory.y - half, lobby.directory.y + half, note
end

-- landing's floor at rootZ: its role's label and the ground's counter when its role has a label, else its row's
-- storey as its figure and counter
local function landingFloor(landing: Landing, rootZ: number, cfg: Cfg): TowerFloor
	local role = landing.role
	local label = role.label
	if label ~= nil then
		return floorOf(landing.row, rootZ, role, label, cfg.groundN)
	end
	local storey = landing.row.storey :: number
	return floorOf(landing.row, rootZ, role, tostring(storey), storey)
end

-- the bank id of tower key from its checked landings (lowest first: its home and its door geometry are the lowest's);
-- names its directory's title (none: no plate); a note on the bank (built, not as its rows say) goes in notes
local function towerOf(
	key: string,
	id: string,
	landings: { Landing },
	rootZ: number,
	names: Names?,
	cfg: Cfg,
	notes: { string }
): Tower
	local lowest = landings[1].row
	local floors: { [string]: TowerFloor } = {}
	for _, landing in landings do
		floors[key .. KEY_JOIN .. landing.key] = landingFloor(landing, rootZ, cfg)
	end
	local carNames, numbers = {}, {}
	for i = 1, lowest.doors do
		table.insert(carNames, id .. cfg.carName .. i)
		table.insert(numbers, tostring(i))
	end
	local depth, depthNote = depthOf(landings, cfg)
	local panelD = bankValue(landings, function(r: Row): number?
		return r.panelD
	end)
	local bayWidth = bankValue(landings, function(r: Row): number?
		return r.bayWidth
	end)
	local a0, a1, plateNote = plateSpan(lowest, panelD, bayWidth, cfg)
	if depthNote ~= nil then
		table.insert(notes, depthNote)
	end
	if plateNote ~= nil and names ~= nil then
		table.insert(notes, plateNote)
	end
	local tower: Tower = {
		id = id,
		group = cfg.group,
		cars = { names = carNames, numbers = numbers },
		home = key .. KEY_JOIN .. landings[1].key,
		floors = floors,
		doors = {
			axis = LiftGeometry.Axis.X,
			face = lowest.faceX,
			inward = lowest.inward,
			wall = cfg.wall,
			a0 = lowest.door1Y - cfg.size / 2,
			pitch = lowest.pitch,
			size = cfg.size,
			depth = depth,
			door = cfg.door,
			height = cfg.height,
			panel = lowest.callPanel.y,
		},
		directory = if names ~= nil
			then {
				ko = names.ko,
				en = names.en,
				a0 = a0,
				a1 = a1,
				clad = lowest.inward * (lowest.directory.x - lowest.faceX),
			}
			else nil,
		tickets = false,
		frame = if lowest.turn ~= nil and lowest.pivot ~= nil then LiftFrame.new(lowest.turn, lowest.pivot) else nil,
	}
	return tower
end

-- the tower keys of lifts: those names lists first, in its order, then the rest by key
local function orderOf(lifts: { [unknown]: unknown }, named: { string }): { string }
	local out, seen, rest = {}, {}, {}
	for _, key in named do
		if lifts[key] ~= nil then
			table.insert(out, key)
			seen[key] = true
		end
	end
	for key in lifts do
		if type(key) == STRING and not seen[key :: string] then
			table.insert(rest, key :: string)
		end
	end
	table.sort(rest)
	table.move(rest, 1, #rest, #out + 1, out)
	return out
end

-- a row's level for ordering: its z, or below every level when it has none (it is then refused)
local function levelOf(row: unknown): number
	local z = field(row, LiftFields.Key.Z)
	return if type(z) == NUMBER then z :: number else -math.huge
end

-- the floor keys of rows, lowest first (by key at one level)
local function rowOrder(rows: { [unknown]: unknown }): { string }
	local keys: { string } = {}
	for floorKey in rows do
		if type(floorKey) == STRING then
			table.insert(keys, floorKey :: string)
		end
	end
	table.sort(keys, function(a: string, b: string): boolean
		local za, zb = levelOf(rows[a]), levelOf(rows[b])
		if za ~= zb then
			return za < zb
		end
		return a < b
	end)
	return keys
end

-- why bank (its landings read) is refused, or nil: one stop alone, or two rows on two walls
local function bankRefusal(bank: BankRows): string?
	local landings = bank.landings
	if #landings < 2 then
		return "has one stop alone (its " .. landings[1].key .. " row): no bank"
	end
	for i, a in landings do
		for j = i + 1, #landings do
			local b = landings[j]
			if not sameWall(a.row, b.row) then
				return string.format("its %s and %s rows' lift walls differ: no bank", a.key, b.key)
			end
		end
	end
	return nil
end

-- tower key's rows (a table) read into banks, in the order their lowest rows stand; each bank's id from its rows'
-- wall, and why it is refused
local function banksOf(key: string, rows: { [unknown]: unknown }, cfg: Cfg): { BankRows }
	local banks: { BankRows }, byId: { [string]: BankRows } = {}, {}
	for _, floorKey in rowOrder(rows) do
		local row = rows[floorKey]
		local wall = field(row, Key.Wall)
		local wallKey = if type(wall) == STRING then wall :: string else Key.Core
		local id = if type(wall) == STRING then key .. KEY_JOIN .. wallKey else key
		local bank = byId[id]
		if bank == nil then
			bank = { id = id, wall = wallKey, landings = {}, why = nil }
			byId[id] = bank
			table.insert(banks, bank)
		end
		local named = field(row, Key.Role)
		local roleKey = if type(named) == STRING then named :: string else floorKey
		local role = cfg.roles[roleKey]
		local why = if role ~= nil
			then rowRefusal(row, role.label == nil, cfg)
			else "has no role in Kit.Lifts.TowerFloors (" .. roleKey .. ")"
		if bank.why ~= nil then
			continue
		elseif why ~= nil then
			bank.why = "its " .. floorKey .. " row: " .. why .. ": no bank"
		else
			table.insert(bank.landings, { key = floorKey, role = role, row = row :: Row })
		end
	end
	for _, bank in banks do
		if bank.why == nil then
			bank.why = bankRefusal(bank)
		end
	end
	return banks
end

-- why tower key has no banks at all, or nil: its rows not a table, or a stop every tower has missing
local function towerRefusal(rows: unknown): string?
	if field(rows, Key.SkyFloor) == nil then
		return "has no " .. Key.SkyFloor .. " row yet: no bank"
	end
	for _, stop in REQUIRED do
		if field(rows, stop) == nil then
			return "its " .. stop .. " row: is not a table: no bank"
		end
	end
	return nil
end

-- a stop on a directory plate, with its level (the order the plate lists them in)
type Listed = { stop: LiftTowers.DirectoryStop, z: number }

-- every built bank's plate (banks, of one tower with names; walls[k] the wall of banks[k]) lists every stop of the
-- tower, lowest first (by key at one level), each with the names of the bank that serves it; or, when a wall has no
-- names in cfg.banks, each plate lists its own bank's floors, with a note
local function listStops(banks: { Tower }, walls: { string }, cfg: Cfg): string?
	local listed: { Listed } = {}
	for k, bank in banks do
		local names = cfg.banks[walls[k]]
		if names == nil then
			return "its wall " .. walls[k] .. " has no names in Kit.Lifts.TowerBanks: each plate lists its own stops"
		end
		for floorKey, f in bank.floors do
			local stop = { key = floorKey, label = f.label, ko = f.ko, en = f.en, bankKo = names.ko, bankEn = names.en }
			table.insert(listed, { stop = stop, z = f.z })
		end
	end
	table.sort(listed, function(a: Listed, b: Listed): boolean
		if a.z ~= b.z then
			return a.z < b.z
		end
		return a.stop.key < b.stop.key
	end)
	for _, bank in banks do
		local stops: { LiftTowers.DirectoryStop } = {}
		for _, entry in listed do
			table.insert(stops, entry.stop)
		end
		(bank.directory :: LiftTowers.TowerDirectory).stops = stops
	end
	return nil
end

-- whether a tower's rows are none: a table with no rows (a tower with no bank of its own, as GUST, whose way up is the
-- house's lifts)
local function noRows(rows: unknown): boolean
	return type(rows) == TABLE and next(rows :: { [unknown]: unknown }) == nil
end

-- tower key's banks from its rows (none, and no problem line, when it has no rows); a problem line (a bank or the tower
-- refused, a note on a bank built) goes in problems
local function towerBanks(
	key: string,
	rows: unknown,
	rootZ: number,
	names: Names?,
	cfg: Cfg,
	problems: { string }
): TowerBanks
	local out: TowerBanks = { key = key, names = names, banks = {} }
	if noRows(rows) then
		return out
	end
	local why = towerRefusal(rows)
	if why ~= nil then
		table.insert(problems, string.format(PROBLEM, key, why))
		return out
	end
	local walls: { string } = {}
	for _, bank in banksOf(key, rows :: { [unknown]: unknown }, cfg) do
		if bank.why ~= nil then
			table.insert(problems, string.format(PROBLEM, bank.id, bank.why :: string))
		else
			local notes: { string } = {}
			table.insert(out.banks, towerOf(key, bank.id, bank.landings, rootZ, names, cfg, notes))
			table.insert(walls, bank.wall)
			for _, note in notes do
				table.insert(problems, string.format(PROBLEM, bank.id, note))
			end
		end
	end
	if #out.banks > 0 and names == nil then
		table.insert(problems, string.format(PROBLEM, key, "has no names in Towers.Facade: no directory plate"))
	elseif #out.banks > 1 then
		local note = listStops(out.banks, walls, cfg)
		if note ~= nil then
			table.insert(problems, string.format(PROBLEM, key, note))
		end
	end
	return out
end

-- every tower's banks the plan gives, in the names' order (the rest by key), and every problem line
local function allBanks(plan: unknown, cfg: Cfg): ({ TowerBanks }, { string })
	local out: { TowerBanks }, problems: { string } = {}, {}
	local towers = field(plan, Key.Towers)
	local lifts = field(towers, Key.Lifts)
	if lifts == nil then
		return out, problems
	end
	local rootZ = field(field(plan, LiftFields.Key.Root), LiftFields.Key.Z)
	if type(lifts) ~= TABLE or type(rootZ) ~= NUMBER then
		table.insert(problems, string.format(PROBLEM, Key.Lifts, "is not a table, or the plan's Root has no z"))
		return out, problems
	end
	local names, named = namesOf(towers)
	local byKey = lifts :: { [string]: unknown }
	for _, key in orderOf(lifts :: { [unknown]: unknown }, named) do
		table.insert(out, towerBanks(key, byKey[key], rootZ :: number, names[key], cfg, problems))
	end
	return out, problems
end

function LiftTowerRows.towers(plan: unknown, cfg: Cfg): ({ Tower }, { string })
	local sets, problems = allBanks(plan, cfg)
	local out: { Tower } = {}
	for _, set in sets do
		table.move(set.banks, 1, #set.banks, #out + 1, out)
	end
	return out, problems
end

-- a tower's staff teleport chips in group: every bank's stops, lowest first, under the tower's heading (its key and
-- English name) when it has names
local function towerChips(set: TowerBanks, group: string): { LiftFields.Chip }
	local chips = LiftFields.chips(set.banks, group)
	local names = set.names
	if names ~= nil then
		local heading: LiftFields.ChipTower = { id = set.key, label = names.en }
		for _, chip in chips do
			chip.tower = heading
		end
	end
	table.sort(chips, function(a: LiftFields.Chip, b: LiftFields.Chip): boolean
		if a.z ~= b.z then
			return a.z < b.z
		end
		return a.key < b.key
	end)
	return chips
end

function LiftTowerRows.seoul(plan: unknown, cfg: Cfg): ({ Tower }, { LiftFields.Chip }, { string })
	local sets, problems = allBanks(plan, cfg)
	local towers: { Tower }, chips: { LiftFields.Chip } = {}, {}
	for _, set in sets do
		table.move(set.banks, 1, #set.banks, #towers + 1, towers)
		local own = towerChips(set, cfg.group)
		table.move(own, 1, #own, #chips + 1, chips)
	end
	local below, belowProblems = LiftFields.towers(plan, cfg.below)
	table.move(below, 1, #below, #towers + 1, towers)
	table.move(belowProblems, 1, #belowProblems, #problems + 1, problems)
	local stops, stopProblems = LiftFields.stops(plan, cfg.below)
	table.move(stops, 1, #stops, #chips + 1, chips)
	table.move(stopProblems, 1, #stopProblems, #problems + 1, problems)
	local belowChips = LiftFields.chips(towers, cfg.below)
	table.move(belowChips, 1, #belowChips, #chips + 1, chips)
	return towers, chips, problems
end

return table.freeze(LiftTowerRows)
