--!strict
-- The Seoul towers' lift banks (brief 42 answers 6, 10, 19, 26, 49 and 104): one bank per tower, two cars (1호기 and
-- 2호기: the numbers 1 and 2 with Kit.Lifts.Display's CarUnit) between its ground lobby (figure L, 로비 LOBBY), its
-- terrace when it has one (its storey as the figure, 테라스 TERRACE) and its sky deck (its real storey as the figure,
-- 전망대 SKY DECK), its directory plate titled with the tower's names, its staff teleports in the Towers group. The
-- rows are s4's (studio/context/seoul_towers_lift.py's lifts_row, one per tower and landing):
-- SeoulPlan.Towers.Lifts[towerKey][floorKey], floorKey Lobby, Terrace (optional: a tower without one has the two
-- other stops) or SkyFloor, every z above the street; the Terrace and SkyFloor rows carry storey, their figure and
-- counter. Each floor's key is <towerKey>_<floorKey> and its names Kit.Lifts.TowerFloors[floorKey]; the tower's
-- names are SeoulPlan.Towers.Facade.towers' (key, nameKo, nameEn). A row's path is the LiftLobby model's dotted path,
-- with or without its leading Workspace segment; a Tower's lobby is the path under Workspace. The shaft's sizes are the
-- house's (Plan's LIFT_SIZE, LIFT_DOOR, LIFT_DOOR_H, LIFT_PITCH, LOBBY_WALL and the shaft depth from LOBBY and CORE),
-- which s4 builds the landing from. A row may also carry, each optional (a wrong type refuses the bank):
--   depth: number    the shaft's depth (> 0), used for the bank in place of the house's; one apart from the house's by
--                    more than DEPTH_TOL is used with a problem line naming the tower
--   framed: boolean  its floor's doors have architraves (TowerFloor.framed); absent, false
--   panelD: number   the depth (>= 0) of the cladding on the hall's return wall past the directory bay: the plate's far
--                    edge stays clear of the cladding's face by Kit.Lifts.Directory.Margin, the plate centred on the
--                    row's directory point; a plate that cannot clear it is placed as without, with a problem line
--   bayWidth: number the directory bay's clear width (> 0) along the wall, the last door's opening's far edge to the
--                    cladding's face, which places that face for panelD's clearance; absent, the return wall stands
--                    as far past the directory point as the last door's opening is before it, and the cladding's face
--                    panelD in from it
-- A bank's rows are one lift wall: rows that differ in it (an optional field given by two rows with two values
-- included) refuse the bank. It reads depth, panelD and bayWidth from the first of its rows, lowest first, that gives
-- each. Pure Luau: no Roblox API, the plan passed in, so the offline tests drive it
-- (studio/lifts/tests/liftfields.luau). It builds new tables and never changes the plan's.
--   LiftTowerRows.Key                    -- the plan's and the rows' keys it reads
--   LiftTowerRows.config(lifts, plan, frameW) -> Cfg   the values a bank is built with, from Kit.Lifts, Plan and
--       Kit.Detail.LIFT_FRAME_W
--   LiftTowerRows.towers(plan, cfg) -> ({ Tower }, { string })   a bank per tower with its Lobby and SkyFloor rows
--       (and its Terrace row, when it has one), in the names' order (the rest by key), and a problem line for each
--       tower left out (no SkyFloor row yet, a row that is not a plan-x wall or not the house's shaft, two rows' walls
--       apart), built without its directory (no names), built with a
--       depth apart from the house's or with its plate placed as without panelD (it cannot clear the panel); none at
--       all when plan has no Towers.Lifts
--   LiftTowerRows.seoul(plan, cfg) -> ({ Tower }, { LiftFields.Chip }, { string })   every bank the Seoul plan gives
--       (the towers' banks, then LiftFields.towers' lifts below the street), their staff teleport chips (the Towers
--       group's, then the Below group's, its lift-free stops first) and every problem line
-- Types: Role, Cfg. LiftTowers.check judges the banks at server start (LiftBanks.towers), not here.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftTowerRows. Mirror of studio/lifts/LiftTowerRows.luau in the
-- project folder.
local LiftFields = require("./LiftFields")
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
	Workspace = "Workspace", -- a row's path may start at it; a Tower's lobby is the path under it
})

-- a floor's role names (Kit.Lifts.TowerFloors' entry): its Korean and English names, for the lobby its figure, and for
-- the terrace its storey (the context plan's rows carry it as their storey, which the stop shows)
export type Role = { ko: string, en: string, label: string?, storey: number? }
-- the values a bank is built with: group (its teleports' TeleportGroup), below (the levels below's), roles (by floor
-- key), carName (Kit.Lifts.CarName, after the tower's key and before the car's number), groundN (the lobby's counter
-- number), wall, size, depth, door, height and pitch (the house's shaft: Plan's), gap (the directory plate clear of the
-- last door's opening: an architrave and the directory's margin) and margin (Kit.Lifts.Directory.Margin)
export type Cfg = {
	group: string,
	below: string,
	roles: { [string]: Role },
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

-- a point of a row: plan x, y and z above the street
type Point = { x: number, y: number, z: number }
-- an s4 row (lifts_row), once checked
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
	depth: number?,
	framed: boolean?,
	panelD: number?,
	bayWidth: number?,
}
-- a bank's stop: key (its row's floor key), storey (its figure and counter are its row's storey; else its role's label
-- and the ground's counter) and optional (a tower may have no row for it)
type Stop = { key: string, storey: boolean, optional: boolean }
-- a stop with its checked row
type Landing = { stop: Stop, row: Row }

local TABLE, STRING, NUMBER, BOOLEAN = "table", "string", "number", "boolean"
local PROBLEM = "LiftTowerRows: %s: %s"
-- a row's depth within this of the house's is the same depth: both come from one formula, the row's through s4's
-- plan export, which rounds its numbers
local DEPTH_TOL = 1e-3
local KEY_JOIN = "_" -- between a tower's key and its floor's (a floor key), as the levels below join theirs
local PATH_DOT = "." -- between a path's names

local Key = LiftTowerRows.Key
local ROOT = Key.Workspace .. PATH_DOT

-- the fields an s4 row carries, by their types, and its points' fields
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
-- the fields an s4 row may carry, by their types
local OPTIONAL_FIELDS: { [string]: string } = table.freeze({
	depth = NUMBER,
	framed = BOOLEAN,
	panelD = NUMBER,
	bayWidth = NUMBER,
})
-- a bank's stops, lowest first
local STOPS: { Stop } = table.freeze({
	table.freeze({ key = Key.Lobby, storey = false, optional = false }),
	table.freeze({ key = Key.Terrace, storey = true, optional = true }),
	table.freeze({ key = Key.SkyFloor, storey = true, optional = false }),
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

-- why row (one of s4's) cannot be read, or nil when it can; storey: whether its stop's figure is its storey (it then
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
	local ok = row :: Row
	local rules: { { boolean | string } } = {
		{ ok.inward == 1 or ok.inward == -1, "inward is not +1 or -1" },
		{ ok.callPanel.x == ok.faceX, "its call panel is off its wall: only a wall across plan x is built" },
		{ ok.inward * (ok.directory.x - ok.faceX) >= 0, "its directory plate stands behind its wall" },
		{ ok.pitch == cfg.pitch, "its pitch is not the house's shafts' (Plan LIFT_PITCH)" },
		{ ok.doors >= 1 and ok.doors == math.floor(ok.doors), "doors is not a count of cars" },
		{ ok.depth == nil or ok.depth > 0, "depth is not positive" },
		{ ok.panelD == nil or ok.panelD >= 0, "panelD is negative" },
		{ ok.bayWidth == nil or ok.bayWidth > 0, "bayWidth is not positive" },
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

-- whether the two rows' walls are one: a tower's landings stack, so its bank has one wall (an optional value given by
-- one row only is the bank's)
local function sameWall(a: Row, b: Row): boolean
	return a.faceX == b.faceX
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
local function namesOf(towers: unknown): ({ [string]: { ko: string, en: string } }, { string })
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
		-- absent: s4's landing has no architraves, so the held strips sit tight round the openings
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

-- landing's floor at rootZ: its row's storey as its figure and counter, or its role's label and the ground's counter
local function landingFloor(landing: Landing, rootZ: number, cfg: Cfg): TowerFloor
	local role = cfg.roles[landing.stop.key]
	if landing.stop.storey then
		local storey = landing.row.storey :: number
		return floorOf(landing.row, rootZ, role, tostring(storey), storey)
	end
	return floorOf(landing.row, rootZ, role, role.label :: string, cfg.groundN)
end

-- the bank of tower key from its checked landings (lowest first, the Lobby's first); names its directory's title
-- (none: no plate); a note on the tower (built, not as its rows say) goes in notes
local function towerOf(
	key: string,
	landings: { Landing },
	rootZ: number,
	names: { ko: string, en: string }?,
	cfg: Cfg,
	notes: { string }
): Tower
	local lobby = landings[1].row
	local floors: { [string]: TowerFloor } = {}
	for _, landing in landings do
		floors[key .. KEY_JOIN .. landing.stop.key] = landingFloor(landing, rootZ, cfg)
	end
	local carNames, numbers = {}, {}
	for i = 1, lobby.doors do
		table.insert(carNames, key .. cfg.carName .. i)
		table.insert(numbers, tostring(i))
	end
	local depth, depthNote = depthOf(landings, cfg)
	local panelD = bankValue(landings, function(r: Row): number?
		return r.panelD
	end)
	local bayWidth = bankValue(landings, function(r: Row): number?
		return r.bayWidth
	end)
	local a0, a1, plateNote = plateSpan(lobby, panelD, bayWidth, cfg)
	if depthNote ~= nil then
		table.insert(notes, depthNote)
	end
	if plateNote ~= nil and names ~= nil then
		table.insert(notes, plateNote)
	end
	local tower: Tower = {
		id = key,
		group = cfg.group,
		cars = { names = carNames, numbers = numbers },
		home = key .. KEY_JOIN .. Key.Lobby,
		floors = floors,
		doors = {
			axis = LiftGeometry.Axis.X,
			face = lobby.faceX,
			inward = lobby.inward,
			wall = cfg.wall,
			a0 = lobby.door1Y - cfg.size / 2,
			pitch = lobby.pitch,
			size = cfg.size,
			depth = depth,
			door = cfg.door,
			height = cfg.height,
			panel = lobby.callPanel.y,
		},
		directory = if names ~= nil
			then {
				ko = names.ko,
				en = names.en,
				a0 = a0,
				a1 = a1,
				clad = lobby.inward * (lobby.directory.x - lobby.faceX),
			}
			else nil,
		tickets = false,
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

-- the bank of tower key from its rows, or nil and why; a note on a bank built goes in notes
local function bankOf(
	key: string,
	rows: unknown,
	rootZ: number,
	names: { ko: string, en: string }?,
	cfg: Cfg,
	notes: { string }
): (Tower?, string?)
	if field(rows, Key.SkyFloor) == nil then
		return nil, "has no " .. Key.SkyFloor .. " row yet: no bank"
	end
	local landings: { Landing } = {}
	for _, stop in STOPS do
		local row = field(rows, stop.key)
		if row ~= nil or not stop.optional then
			local why = rowRefusal(row, stop.storey, cfg)
			if why ~= nil then
				return nil, "its " .. stop.key .. " row: " .. why .. ": no bank"
			end
			table.insert(landings, { stop = stop, row = row :: Row })
		end
	end
	for i, a in landings do
		for j = i + 1, #landings do
			local b = landings[j]
			if not sameWall(a.row, b.row) then
				return nil, string.format("its %s and %s rows' lift walls differ: no bank", a.stop.key, b.stop.key)
			end
		end
	end
	return towerOf(key, landings, rootZ, names, cfg, notes), nil
end

function LiftTowerRows.towers(plan: unknown, cfg: Cfg): ({ Tower }, { string })
	local out: { Tower }, problems: { string } = {}, {}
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
	for _, key in orderOf(lifts :: { [unknown]: unknown }, named) do
		local notes: { string } = {}
		local tower, why = bankOf(key, (lifts :: { [string]: unknown })[key], rootZ :: number, names[key], cfg, notes)
		if tower ~= nil then
			table.insert(out, tower)
			for _, note in notes do
				table.insert(problems, string.format(PROBLEM, key, note))
			end
			if tower.directory == nil then
				table.insert(problems, string.format(PROBLEM, key, "has no names in Towers.Facade: no directory plate"))
			end
		else
			table.insert(problems, string.format(PROBLEM, key, why :: string))
		end
	end
	return out, problems
end

function LiftTowerRows.seoul(plan: unknown, cfg: Cfg): ({ Tower }, { LiftFields.Chip }, { string })
	local towers, problems = LiftTowerRows.towers(plan, cfg)
	local below, belowProblems = LiftFields.towers(plan, cfg.below)
	table.move(below, 1, #below, #towers + 1, towers)
	table.move(belowProblems, 1, #belowProblems, #problems + 1, problems)
	local chips = LiftFields.chips(towers, cfg.group)
	local stops, stopProblems = LiftFields.stops(plan, cfg.below)
	table.move(stops, 1, #stops, #chips + 1, chips)
	table.move(stopProblems, 1, #stopProblems, #problems + 1, problems)
	local belowChips = LiftFields.chips(towers, cfg.below)
	table.move(belowChips, 1, #belowChips, #chips + 1, chips)
	return towers, chips, problems
end

return table.freeze(LiftTowerRows)
