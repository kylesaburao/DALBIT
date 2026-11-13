--!strict
-- The tower banks (brief 42 answers 6, 10, 19, 26 and 49): lift banks in other towers, declared by data
-- (Kit.Lifts.Towers, a list of Tower records), each run by the lifts' runtime as Moonlight's banks are, on floors,
-- doors and cars of its own. Pure Luau: no Roblox API, values passed in, so the offline tests drive it
-- (studio/lifts/tests/towers.luau). A tower bank's floors never enter Kit.Lifts.Floors, so no NPC, food, teleport or
-- house code that reads that table sees them; its keys are its own, unique across every bank, and the figure its
-- displays show is the floor's label, apart from its key. A tower bank takes no NPC tickets, starts its cars at its
-- home floor and starts on its own lobbies alone (Lifts.start: a bank whose lobby is missing warns and stays off).
-- The Seoul plan's banks join Kit's at server start (SeoulBanks, by LiftBanks.towers): the towers' from their lift rows
-- (SeoulPlan.Towers.Lifts, through LiftTowerRows: NEEDLE's and SKY GATE's; GUST has none) and the lifts below the stadium's street from
-- SeoulPlan.Below.LiftFields (studio/context/seoul_below_lifts.py, through LiftFields: their levels made absolute,
-- their group checked as TeleportGroup.Below).
--   LiftTowers.Reserved           -- the names Moonlight's lifts hold (Taken's seeds: banks, cars, floors)
--   LiftTowers.taken(banks, cars, floors) -> Taken   the names in use, for check
--   LiftTowers.problems(tower, taken, cfg) -> { string }   what is wrong with one tower's data (none: it is valid;
--                                  its names then join taken)
--   LiftTowers.check(towers, taken, cfg) -> ({ Tower }, { string })   the valid towers, and every problem of the rest
--   LiftTowers.keys(tower) -> { string }          its floor keys, lowest first
--   LiftTowers.frame(tower) -> LiftFrame.Frame   its frame (LiftFrame.IDENTITY when it gives none)
--   LiftTowers.wall(tower) -> LiftGeometry.WallSpec; LiftTowers.doors(tower) -> { Door }, its cars' doors in order
--   LiftTowers.shafts(tower, doors, cfg) -> { Shaft }   the car behind each door
--   LiftTowers.spec(tower) -> LiftGeometry.BankSpec      the bank the runtime starts
--   LiftTowers.served(tower, cfg) -> LiftGeometry.Served  its floors and look for the build
--   LiftTowers.panelAt(tower, doors) -> number   its call panel's centre along the wall
--   LiftTowers.groups(towers) -> { string }; LiftTowers.teleports(towers, group) -> { Teleport }   the staff teleport
--                                  points of the towers in a group (the sky panel's tower chips), world plan points
-- A tower's numbers (its doors, directory and floors' teleports) are in its frame's local plan coordinates (LiftFrame:
-- its turn about its pivot; none, the plan's own), so every wall is across local plan x; the runtime turns them into
-- the world through the frame (LiftBanks, LiftBuild, Lifts), and teleports gives its points in the world.
-- Types: Tower, TowerFloor, TowerDoors, TowerDirectory, DirectoryStop, Taken, CheckCfg, Teleport.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftTowers. Mirror of studio/lifts/LiftTowers.luau in the project
-- folder.
local LiftFrame = require("./LiftFrame")
local LiftGeometry = require("./LiftGeometry")

local LiftTowers = {}

type Door = LiftGeometry.Door

-- A tower floor: z (its finished floor's level), lobby (the dotted path of its lift lobby under Workspace, holding its
-- landing leaves, parts named Kit.Lifts.DoorName, and nothing more is needed of it: a slide gate with no wall above
-- serves), ko and en (its names on the displays and the directory), label (the figure its displays, panels and HUD
-- show: "L", "88"), n (its counter number, unique in the bank: a ride's counter runs between the two), framed (its
-- doors have architraves: the held strip sits on them) and teleport (the staff teleport's local plan point { x, y } on
-- it)
export type TowerFloor = {
	z: number,
	lobby: string,
	ko: string,
	en: string,
	label: string,
	n: number,
	framed: boolean,
	teleport: { number }?,
}
-- A tower bank's doors, all in one landing wall (the same on every floor), in its frame's local plan coordinates: axis
-- (LiftGeometry.Axis.X: the wall across local plan x; local plan y is not built), face (the wall's hall face, local x),
-- inward (+1 or -1 along local x, into the hall), wall (its thickness), a0 (the first shaft's low edge along the wall,
-- local y), pitch (shaft to shaft), size (a shaft's
-- width), depth (from the wall's back face to the shaft's back), door (a door's width), height (a door's height), carH
-- (the cabs' height, floor to ceiling; Kit.Lifts.CarH when nil) and panel (the call panel's centre along the wall; nil
-- puts it between the first two doors, so a one-car bank must give it)
export type TowerDoors = {
	axis: string,
	face: number,
	inward: number,
	wall: number,
	a0: number,
	pitch: number,
	size: number,
	depth: number,
	door: number,
	height: number,
	carH: number?,
	panel: number?,
}
-- a stop a directory plate lists from another bank of its tower: its floor key, its figure (label), its names (ko,
-- en) and the names of the bank that serves it (bankKo, bankEn)
export type DirectoryStop = { key: string, label: string, ko: string, en: string, bankKo: string, bankEn: string }
-- a tower bank's directory plate on each of its landings: its title's names (the tower's), its span along the
-- landing wall, a0 to a1 (plan y), on what covers the wall, clad deep, and the stops it lists: stops (a tower of
-- several banks: every stop of the tower, lowest first, each with its bank's names) or, when nil, its own bank's floors
export type TowerDirectory = {
	ko: string,
	en: string,
	a0: number,
	a1: number,
	clad: number,
	stops: { DirectoryStop }?,
}
-- A tower bank: id (its bank's name: the car states' Bank, the hall lamps' prefix), group (the staff teleport group
-- its floors' chips list under), cars (names, each unique across every bank, and numbers, the bank's own, in door
-- order), home (the floor its cars start at), floors (key -> TowerFloor, two or more), doors, directory (or none),
-- tickets (false: no NPC tickets ride it) and frame (the turn and pivot its numbers are laid out in: LiftFrame; none,
-- unturned)
export type Tower = {
	id: string,
	group: string,
	cars: { names: { string }, numbers: { string } },
	home: string,
	floors: { [string]: TowerFloor },
	doors: TowerDoors,
	directory: TowerDirectory?,
	tickets: boolean,
	frame: LiftFrame.Frame?,
}
-- the names in use: bank names, car names and floor keys, each -> true
export type Taken = { banks: { [string]: boolean }, cars: { [string]: boolean }, floors: { [string]: boolean } }
-- Kit's values a tower is checked against: the car's clearances (CarGap, CarFront, CarWall), the default cab height
-- (CarH), the call panel's width (CallPanelW) and a door's architrave width (FrameW)
export type CheckCfg = {
	CarGap: number,
	CarFront: number,
	CarWall: number,
	CarH: number,
	CallPanelW: number,
	FrameW: number,
}
-- a staff teleport point (Kit.Lifts.ExtraTeleports' entries, merged by the staff panel's owner): the floor's key, its
-- figure and English name, its tower's id, its group (the tower's: Towers, Below) and the point (plan x, y and the
-- floor's level z, studs)
export type Teleport = {
	key: string,
	label: string,
	en: string,
	tower: string,
	group: string,
	x: number,
	y: number,
	z: number,
}

local NUMBER, STRING, BOOLEAN, TABLE = "number", "string", "boolean", "table"
local PROBLEM = "LiftTowers: %s: %s"

-- the fields a TowerFloor and a TowerDoors carry, by their types (problems checks Kit's plain data against them)
local FLOOR_FIELDS = table.freeze({
	z = NUMBER,
	lobby = STRING,
	ko = STRING,
	en = STRING,
	label = STRING,
	n = NUMBER,
	framed = BOOLEAN,
})
local DOOR_FIELDS = table.freeze({
	axis = STRING,
	face = NUMBER,
	inward = NUMBER,
	wall = NUMBER,
	a0 = NUMBER,
	pitch = NUMBER,
	size = NUMBER,
	depth = NUMBER,
	door = NUMBER,
	height = NUMBER,
})
local DIRECTORY_FIELDS = table.freeze({ ko = STRING, en = STRING, a0 = NUMBER, a1 = NUMBER, clad = NUMBER })
local STOP_FIELDS =
	table.freeze({ key = STRING, label = STRING, ko = STRING, en = STRING, bankKo = STRING, bankEn = STRING })

-- the names a tower must not take: every name Moonlight's lifts hold is seeded by the caller (LiftTowers.taken)
function LiftTowers.taken(banks: { string }, cars: { string }, floors: { string }): Taken
	local t: Taken = { banks = {}, cars = {}, floors = {} }
	for _, name in banks do
		t.banks[name] = true
	end
	for _, name in cars do
		t.cars[name] = true
	end
	for _, key in floors do
		t.floors[key] = true
	end
	return t
end

-- each field of record (a plain table) whose type is not fields' entry for it: a problem line each, into out
local function fieldProblems(record: unknown, fields: { [string]: string }, what: string, out: { string })
	if type(record) ~= TABLE then
		table.insert(out, string.format(PROBLEM, what, "is not a table"))
		return
	end
	local r = record :: { [string]: unknown }
	for name, kind in fields do
		if type(r[name]) ~= kind then
			table.insert(out, string.format(PROBLEM, what, name .. " is not a " .. kind))
		end
	end
end

-- whether span [a0, a1] along the wall, widened by margin each side, overlaps any of doors' openings
local function overlapsDoor(doors: { Door }, a0: number, a1: number, margin: number): boolean
	for _, door in doors do
		if a1 + margin > door.a0 and a0 - margin < door.a1 then
			return true
		end
	end
	return false
end

-- the cars' problems: one or more, names unique across every bank, a number each, unique in the bank
local function carProblems(t: Tower, taken: Taken, out: { string })
	local cars = t.cars
	if type(cars) ~= TABLE or type(cars.names) ~= TABLE or type(cars.numbers) ~= TABLE then
		table.insert(out, string.format(PROBLEM, t.id, "cars has no names and numbers"))
		return
	end
	if #cars.names < 1 or #cars.numbers ~= #cars.names then
		table.insert(out, string.format(PROBLEM, t.id, "needs one car or more, and a number for each"))
	end
	local seen: { [string]: boolean }, numbers: { [string]: boolean } = {}, {}
	for k, name in cars.names do
		if taken.cars[name] or seen[name] then
			table.insert(out, string.format(PROBLEM, t.id, "car " .. name .. " is another car's name"))
		end
		seen[name] = true
		local number = cars.numbers[k]
		if number ~= nil and numbers[number] then
			table.insert(out, string.format(PROBLEM, t.id, "two cars are numbered " .. number))
		end
		if number ~= nil then
			numbers[number] = true
		end
	end
end

-- the floors' problems: two or more, keys unique across every bank, each floor's fields, labels and counter numbers
-- unique in the bank, the home among them
local function floorProblems(t: Tower, taken: Taken, out: { string })
	if type(t.floors) ~= TABLE then
		table.insert(out, string.format(PROBLEM, t.id, "has no floors"))
		return
	end
	local count, labels, numbers = 0, {}, {}
	for key, f in t.floors do
		count += 1
		local what = t.id .. " floor " .. key
		if taken.floors[key] then
			table.insert(out, string.format(PROBLEM, what, "is another bank's floor key"))
		end
		local before = #out
		fieldProblems(f, FLOOR_FIELDS, what, out)
		if #out == before then
			if labels[f.label] or numbers[f.n] then
				table.insert(out, string.format(PROBLEM, what, "shares its label or number with another floor"))
			end
			labels[f.label], numbers[f.n] = true, true
			local tp = f.teleport
			if tp ~= nil and (type(tp[1]) ~= NUMBER or type(tp[2]) ~= NUMBER) then
				table.insert(out, string.format(PROBLEM, what, "teleport is not a plan point"))
			end
		end
	end
	if count < 2 then
		table.insert(out, string.format(PROBLEM, t.id, "needs two floors or more"))
	end
	if type(t.home) ~= STRING or t.floors[t.home] == nil then
		table.insert(out, string.format(PROBLEM, t.id, "home is not one of its floors"))
	end
end

-- the directory's stops' problems, when it lists them: a list of stops, each its fields, every floor of the bank's own
-- among them
local function stopProblems(t: Tower, out: { string })
	local stops = (t.directory :: TowerDirectory).stops
	if stops == nil then
		return
	end
	if type(stops) ~= TABLE then
		table.insert(out, string.format(PROBLEM, t.id .. " directory", "stops is not a list"))
		return
	end
	local listed: { [string]: boolean } = {}
	for k, stop in stops do
		local before = #out
		fieldProblems(stop, STOP_FIELDS, t.id .. " directory stop " .. tostring(k), out)
		if #out == before then
			listed[stop.key] = true
		end
	end
	if type(t.floors) ~= TABLE then
		return -- floorProblems names it
	end
	for key in t.floors do
		if not listed[key] then
			table.insert(out, string.format(PROBLEM, t.id .. " directory", "stops lacks its own floor " .. key))
		end
	end
end

-- the doors' problems: their fields, a wall across local plan x, a door narrower than its shaft, shafts that do not overlap, a cab
-- with room inside, doors under the cab's ceiling, a call panel clear of the doors (given for one car) and a directory
-- plate clear of every architrave, with its stops (stopProblems) when it lists them
local function doorProblems(t: Tower, cfg: CheckCfg, out: { string })
	local before = #out
	fieldProblems(t.doors, DOOR_FIELDS, t.id .. " doors", out)
	if #out > before or type(t.cars) ~= TABLE or type(t.cars.names) ~= TABLE then
		return
	end
	local d = t.doors
	local carH = if d.carH ~= nil then d.carH else cfg.CarH
	local rules: { { boolean | string } } = {
		{ d.axis == LiftGeometry.Axis.X, "doors are only built in a wall across its frame's local plan x" },
		{ d.inward == 1 or d.inward == -1, "inward is not +1 or -1" },
		{ d.door < d.size and d.pitch >= d.size, "a door is not narrower than its shaft, or the shafts overlap" },
		{ d.depth > 2 * cfg.CarGap + cfg.CarFront + cfg.CarWall, "the shaft is too shallow for a cab" },
		{ d.height < carH, "the doors reach the cab's ceiling" },
		{ #t.cars.names > 1 or d.panel ~= nil, "a one-car bank needs its call panel's place (panel)" },
	}
	for _, rule in rules do
		if rule[1] ~= true then
			table.insert(out, string.format(PROBLEM, t.id, rule[2] :: string))
		end
	end
	if #out > before then
		return
	end
	local doors = LiftTowers.doors(t)
	local panel = LiftTowers.panelAt(t, doors)
	if overlapsDoor(doors, panel, panel, cfg.CallPanelW / 2 + cfg.FrameW) then
		table.insert(out, string.format(PROBLEM, t.id, "the call panel stands on a door"))
	end
	local dir = t.directory
	if dir ~= nil then
		local start = #out
		fieldProblems(dir, DIRECTORY_FIELDS, t.id .. " directory", out)
		if #out == start and (dir.a1 <= dir.a0 or overlapsDoor(doors, dir.a0, dir.a1, cfg.FrameW)) then
			table.insert(out, string.format(PROBLEM, t.id, "the directory plate is empty or stands on a door"))
		end
		stopProblems(t, out)
	end
end

-- What is wrong with tower's data against the names already taken and Kit's values (cfg); none when it is valid, and
-- then its bank, car and floor names join taken
function LiftTowers.problems(tower: Tower, taken: Taken, cfg: CheckCfg): { string }
	local out: { string } = {}
	if type(tower) ~= TABLE or type(tower.id) ~= STRING or tower.id == "" then
		return { string.format(PROBLEM, tostring(tower), "has no id") }
	end
	if taken.banks[tower.id] then
		table.insert(out, string.format(PROBLEM, tower.id, "is another bank's name"))
	end
	if type(tower.group) ~= STRING then
		table.insert(out, string.format(PROBLEM, tower.id, "has no teleport group"))
	end
	if tower.tickets ~= false then
		table.insert(out, string.format(PROBLEM, tower.id, "tickets must be false: no NPC tickets ride a tower bank"))
	end
	local frame = tower.frame
	local frameWhy = if frame ~= nil
		then (if type(frame) == TABLE then LiftFrame.problem(frame.turn, frame.pivot) else "is not a table")
		else nil
	if frameWhy ~= nil then
		table.insert(out, string.format(PROBLEM, tower.id .. " frame", frameWhy))
	end
	carProblems(tower, taken, out)
	floorProblems(tower, taken, out)
	doorProblems(tower, cfg, out)
	if #out == 0 then
		taken.banks[tower.id] = true
		for _, name in tower.cars.names do
			taken.cars[name] = true
		end
		for key in tower.floors do
			taken.floors[key] = true
		end
	end
	return out
end

-- the valid towers of towers, in order, and every problem of the others (each left out)
function LiftTowers.check(towers: { Tower }, taken: Taken, cfg: CheckCfg): ({ Tower }, { string })
	local valid, problems = {}, {}
	for _, tower in towers do
		local found = LiftTowers.problems(tower, taken, cfg)
		if #found == 0 then
			table.insert(valid, tower)
		else
			table.move(found, 1, #found, #problems + 1, problems)
		end
	end
	return valid, problems
end

-- tower's floor keys, lowest first
function LiftTowers.keys(tower: Tower): { string }
	local keys = {}
	for key in tower.floors do
		table.insert(keys, key)
	end
	table.sort(keys, function(a: string, b: string): boolean
		return tower.floors[a].z < tower.floors[b].z
	end)
	return keys
end

function LiftTowers.frame(tower: Tower): LiftFrame.Frame
	local frame = tower.frame
	return if frame ~= nil then frame else LiftFrame.IDENTITY
end

-- tower's landing wall as LiftGeometry.wallDoors reads it, a door per car
function LiftTowers.wall(tower: Tower): LiftGeometry.WallSpec
	local d = tower.doors
	return {
		axis = d.axis,
		face = d.face,
		inward = d.inward,
		wall = d.wall,
		a0 = d.a0,
		pitch = d.pitch,
		size = d.size,
		door = d.door,
		count = #tower.cars.names,
	}
end

-- tower's doors, car k's the k-th, lowest along the wall first
function LiftTowers.doors(tower: Tower): { Door }
	return LiftGeometry.wallDoors(LiftTowers.wall(tower))
end

-- the car behind each of doors (LiftTowers.doors'), its shaft depth deep behind the wall (cfg: CarGap, CarWall,
-- CarFront)
function LiftTowers.shafts(tower: Tower, doors: { Door }, cfg: LiftGeometry.CarCfg): { LiftGeometry.Shaft }
	local d = tower.doors
	local out = {}
	for k, door in doors do
		local back = door.face - door.inward * (d.wall + d.depth)
		out[k] = LiftGeometry.shaftAt(door, d.wall, back, d.size, cfg)
	end
	return out
end

-- the bank Lifts.start runs for tower: its cars behind its doors in order, every floor of its own, lowest first, no
-- tickets, its own home
function LiftTowers.spec(tower: Tower): LiftGeometry.BankSpec
	local doors = {}
	for k in tower.cars.names do
		doors[k] = k
	end
	return {
		name = tower.id,
		cars = table.clone(tower.cars.names),
		doors = doors,
		floors = LiftTowers.keys(tower),
		tickets = false,
		home = tower.home,
		service = false,
	}
end

-- tower's floors and look for its build and runtime (cfg: CarH, the default cab height): its own floors and car
-- numbers, its doors' height and its home
function LiftTowers.served(tower: Tower, cfg: { CarH: number }): LiftGeometry.Served
	local floors: { [string]: LiftGeometry.FloorRec } = {}
	for key, f in tower.floors do
		floors[key] = { z = f.z, n = f.n, ko = f.ko, en = f.en, label = f.label, framed = f.framed }
	end
	local numbers: { [string]: string } = {}
	for k, name in tower.cars.names do
		numbers[name] = tower.cars.numbers[k]
	end
	local carH = tower.doors.carH
	return {
		floors = floors,
		numbers = numbers,
		doorH = tower.doors.height,
		carH = if carH ~= nil then carH else cfg.CarH,
		home = tower.home,
	}
end

-- the call panel's centre along tower's wall: its panel, else between its first two doors (doors: LiftTowers.doors')
function LiftTowers.panelAt(tower: Tower, doors: { Door }): number
	local panel = tower.doors.panel
	if panel ~= nil then
		return panel
	end
	return (doors[1].a1 + doors[2].a0) / 2
end

-- the teleport groups of towers, each once, in the order they first appear
function LiftTowers.groups(towers: { Tower }): { string }
	local out, seen = {}, {}
	for _, tower in towers do
		if not seen[tower.group] then
			seen[tower.group] = true
			table.insert(out, tower.group)
		end
	end
	return out
end

-- every staff teleport point of the towers in group: tower by tower in towers' order, each tower's floors lowest
-- first, the floors with a teleport only, each point turned into the world by its tower's frame
function LiftTowers.teleports(towers: { Tower }, group: string): { Teleport }
	local out: { Teleport } = {}
	for _, tower in towers do
		if tower.group == group then
			local frame = LiftTowers.frame(tower)
			for _, key in LiftTowers.keys(tower) do
				local f = tower.floors[key]
				local given = f.teleport
				if given ~= nil then
					local tp = LiftFrame.toWorld(frame, given)
					table.insert(out, {
						key = key,
						label = f.label,
						en = f.en,
						tower = tower.id,
						group = group,
						x = tp[1],
						y = tp[2],
						z = f.z,
					})
				end
			end
		end
	end
	return out
end

return table.freeze(LiftTowers)
