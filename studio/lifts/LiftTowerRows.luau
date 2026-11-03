--!strict
-- The Seoul towers' lift banks (brief 42 answers 6, 10, 19, 26 and 49): one bank per tower, two cars (1호기 and 2호기:
-- the numbers 1 and 2 with Kit.Lifts.Display's CarUnit) between its ground lobby (figure L, 로비 LOBBY) and its sky
-- deck (its real storey as the figure, 전망대 SKY DECK), its directory plate titled with the tower's names, its staff
-- teleports in the Towers group. The rows are s4's (studio/context/seoul_towers_lobby.py's lifts_row, one per tower
-- and landing): SeoulPlan.Towers.Lifts[towerKey][floorKey], floorKey Lobby or SkyFloor, every z above the street; the
-- names are SeoulPlan.Towers.Facade.towers' (key, nameKo, nameEn). The shaft's sizes are not in a row: they are the
-- house's (Plan's LIFT_SIZE, LIFT_DOOR, LIFT_DOOR_H, LIFT_PITCH, LOBBY_WALL and the shaft depth from LOBBY and CORE),
-- which s4 builds the landing from. Pure Luau: no Roblox API, the plan passed in, so the offline tests drive it
-- (studio/lifts/tests/liftfields.luau). It builds new tables and never changes the plan's.
--   LiftTowerRows.Key                    -- the plan's and the rows' keys it reads
--   LiftTowerRows.config(lifts, plan, frameW) -> Cfg   the values a bank is built with, from Kit.Lifts, Plan and
--       Kit.Detail.LIFT_FRAME_W
--   LiftTowerRows.towers(plan, cfg) -> ({ Tower }, { string })   a bank per tower with both rows, in the names' order
--       (the rest by key), and a problem line for each tower left out (no SkyFloor row yet, a row that is not a plan-x
--       wall or not the house's shaft, the two rows' walls apart) or built without its directory (no names); none at
--       all when plan has no Towers.Lifts
--   LiftTowerRows.seoul(plan, cfg) -> ({ Tower }, { LiftFields.Chip }, { string })   every bank the Seoul plan gives
--       (the towers' banks, then LiftFields.towers' lifts below the street), their staff teleport chips (the Towers
--       group's, then the Below group's) and every problem line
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
	SkyFloor = "SkyFloor",
	Workspace = "Workspace", -- a row's path starts at it; a Tower's lobby is the path under it
})

-- a floor's role names (Kit.Lifts.TowerFloors' entry): its Korean and English names and, for the lobby, its figure
export type Role = { ko: string, en: string, label: string? }
-- the values a bank is built with: group (its teleports' TeleportGroup), below (the levels below's), roles (by floor
-- key), carName (Kit.Lifts.CarName, after the tower's key and before the car's number), groundN (the lobby's counter
-- number), wall, size, depth, door, height and pitch (the house's shaft: Plan's), gap (the directory plate clear of the
-- last door's opening: an architrave and the directory's margin)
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
}

local TABLE, STRING, NUMBER = "table", "string", "number"
local PROBLEM = "LiftTowerRows: %s: %s"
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
	}
end

-- why row (one of s4's) cannot be read, or nil when it can; sky: whether it is a sky floor's (it then needs storey)
local function rowRefusal(row: unknown, sky: boolean, cfg: Cfg): string?
	if type(row) ~= TABLE then
		return "is not a table"
	end
	local r = row :: { [string]: unknown }
	for name, kind in ROW_FIELDS do
		if type(r[name]) ~= kind then
			return name .. " is not a " .. kind
		end
	end
	for _, name in POINTS do
		for _, axis in POINT_FIELDS do
			if type(field(r[name], axis)) ~= NUMBER then
				return name .. " is not a point"
			end
		end
	end
	local storey = r.storey
	if sky and (type(storey) ~= NUMBER or storey ~= math.floor(storey :: number)) then
		return "storey (the sky floor's figure) is not a whole number"
	end
	local ok = row :: Row
	local rules: { { boolean | string } } = {
		{ ok.inward == 1 or ok.inward == -1, "inward is not +1 or -1" },
		{ ok.callPanel.x == ok.faceX, "its call panel is off its wall: only a wall across plan x is built" },
		{ ok.inward * (ok.directory.x - ok.faceX) >= 0, "its directory plate stands behind its wall" },
		{ ok.pitch == cfg.pitch, "its pitch is not the house's shafts' (Plan LIFT_PITCH)" },
		{ ok.doors >= 1 and ok.doors == math.floor(ok.doors), "doors is not a count of cars" },
	}
	for _, rule in rules do
		if rule[1] ~= true then
			return rule[2] :: string
		end
	end
	if string.find(ok.path, ROOT, 1, true) ~= 1 then
		return "its path is not under " .. Key.Workspace
	end
	return nil
end

-- whether the two rows' walls are one: a tower's landings stack, so its bank has one wall
local function sameWall(a: Row, b: Row): boolean
	return a.faceX == b.faceX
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
		lobby = string.sub(row.path, #ROOT + 1),
		ko = role.ko,
		en = role.en,
		label = label,
		n = n,
		framed = false, -- s4's landing has no architraves: the held strips sit tight round the openings
		teleport = { row.teleport.x, row.teleport.y },
	}
end

-- the bank of tower key from its two checked rows; names its directory's title (none: no plate)
local function towerOf(key: string, lobby: Row, sky: Row, rootZ: number, names: { ko: string, en: string }?, cfg: Cfg)
	local lobbyRole, skyRole = cfg.roles[Key.Lobby], cfg.roles[Key.SkyFloor]
	local storey = sky.storey :: number
	local floors: { [string]: TowerFloor } = {
		[key .. KEY_JOIN .. Key.Lobby] = floorOf(lobby, rootZ, lobbyRole, lobbyRole.label :: string, cfg.groundN),
		[key .. KEY_JOIN .. Key.SkyFloor] = floorOf(sky, rootZ, skyRole, tostring(storey), storey),
	}
	local carNames, numbers = {}, {}
	for i = 1, lobby.doors do
		table.insert(carNames, key .. cfg.carName .. i)
		table.insert(numbers, tostring(i))
	end
	-- the plate in the bay past the last door, centred on the row's directory point, clear of that door by gap
	local lastA1 = lobby.door1Y + (lobby.doors - 1) * lobby.pitch + cfg.door / 2
	local half = lobby.directory.y - lastA1 - cfg.gap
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
			depth = cfg.depth,
			door = cfg.door,
			height = cfg.height,
			panel = lobby.callPanel.y,
		},
		directory = if names ~= nil
			then {
				ko = names.ko,
				en = names.en,
				a0 = lobby.directory.y - half,
				a1 = lobby.directory.y + half,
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

-- the bank of tower key from its rows, or nil and why
local function bankOf(
	key: string,
	rows: unknown,
	rootZ: number,
	names: { ko: string, en: string }?,
	cfg: Cfg
): (Tower?, string?)
	local lobby, sky = field(rows, Key.Lobby), field(rows, Key.SkyFloor)
	if sky == nil then
		return nil, "has no " .. Key.SkyFloor .. " row yet: no bank"
	end
	local checks: { { key: string, row: unknown, sky: boolean } } = {
		{ key = Key.Lobby, row = lobby, sky = false },
		{ key = Key.SkyFloor, row = sky, sky = true },
	}
	for _, check in checks do
		local why = rowRefusal(check.row, check.sky, cfg)
		if why ~= nil then
			return nil, "its " .. check.key .. " row: " .. why .. ": no bank"
		end
	end
	if not sameWall(lobby :: Row, sky :: Row) then
		return nil, "its two rows' lift walls differ: no bank"
	end
	return towerOf(key, lobby :: Row, sky :: Row, rootZ, names, cfg), nil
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
		local tower, why = bankOf(key, (lifts :: { [string]: unknown })[key], rootZ :: number, names[key], cfg)
		if tower ~= nil then
			table.insert(out, tower)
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
	local belowChips = LiftFields.chips(towers, cfg.below)
	table.move(belowChips, 1, #belowChips, #chips + 1, chips)
	return towers, chips, problems
end

return table.freeze(LiftTowerRows)
