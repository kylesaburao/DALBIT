--!strict
-- The lifts' banks at start (phase 5o; the tower banks, brief 42 answers 6, 10, 19, 26 and 49): the records Lifts runs
-- (Bank, Car), the floors each bank serves and their lobbies, a bank's cars, Dispatch and call panels, and its landing
-- leaves tagged for the clients. Lifts.start calls it once (Lifts' header has the contract); every bank's own values
-- (its floors and levels, doors, numbers and home: LiftGeometry.Served) live on its record, none here.
--   LiftBanks.moonFloors() -> (floors, lobbies)   Moonlight's live floors (Kit.Lifts.Floors not closed, Kit.Lifts.Closed,
--       whose lobby is built: a path under Workspace.Dalbit.Building, else under Workspace), lowest first, and their
--       lobbies; none (warned) when Workspace.Dalbit.Building is missing
--   LiftBanks.moonlight(specs, built, doors, shafts, service, states, now) -> { Bank }   Moonlight's banks
--   LiftBanks.tagLandings(lobbies, doors, carOf, landings, frame, names?), LiftBanks.tagServiceLandings(lobbies, spec,
--       car); LiftBanks.tagLeaves(floor, parts, doors, carOf, landing, frame, names), one floor's leaves among parts
--       (names: the leaves' and seam strips' names, LiftBanks.HOUSE_LEAVES for the house's and the tower banks')
--   LiftBanks.bank(spec, setups, panels, served, frame, states, now) -> Bank   a bank started on cars and call panels
--       already built (the tower and Moonlight banks', and the park lift's: ParkLift); a moving bank's cars each
--       welded into one assembly, its Cab the anchored root and its leaves apart
--   LiftBanks.towers() -> { TowerRun }   the tower banks of Kit.Lifts.Towers and the Seoul plan's (SeoulBanks.read:
--       none where no SeoulPlan is) that are valid (LiftTowers.check) and whose every lobby is in Workspace, each with
--       its doors, shafts and floors (its frame's local plan numbers) and its frame (LiftTowers.frame); a bank or
--       record left out warns why
--   LiftBanks.tower(run, folder, states, now) -> Bank   a tower bank built (LiftBuild.tower, turned by its frame),
--       started and its landing leaves tagged
-- Every bank carries its frame (LiftFrame; Moonlight's LiftFrame.IDENTITY): its doors and shafts are in the frame's
-- local plan numbers, which the runtime turns into world points through it (LiftParts.onFloor, LiftParts.facing) and a
-- body's world point back through it (LiftBodies.localXY); and each of its floors' landing (LiftBodies.landing: the
-- frame the floor stands on and its level there), through which those points stand on that floor.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftBanks. Mirror of studio/lifts/LiftBanks.luau in the project
-- folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local Dispatch = require("./Dispatch")
local LiftBodies = require("./LiftBodies")
local LiftBuild = require("./LiftBuild")
local LiftFrame = require("./LiftFrame")
local LiftGeometry = require("./LiftGeometry")
local LiftParts = require("./LiftParts")
local LiftRules = require("./LiftRules")
local LiftTowers = require("./LiftTowers")
local LiftTypes = require("./LiftTypes")
-- a lift floor's landing (Kit's sibling), waited for by name
type FloorLandingApi = typeof(require(ServerStorage.DalbitBuild.FloorLanding))
local FloorLanding =
	require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.FloorLanding)) :: FloorLandingApi
local SeoulBanks = require("./SeoulBanks")

local L = Kit.Lifts
local ATTR = N.Attr

local LiftBanks = {}

type Door = LiftGeometry.Door
type Served = LiftGeometry.Served
-- a ride's arrival wait (Lifts' loadRide): its number, the players it waits on (player -> their character then), and
-- whether it waits on the settle (settling, released at settleAt)
export type Wait = { ride: number, players: { [Player]: Model }, settling: boolean, settleAt: number? }
-- the ride's destination focus: the landing part added for each player (focus.players)
export type Focus = { part: BasePart, players: { [Player]: boolean } }
-- a call panel at a floor: its faceplate, its buttons by way and which are lit, and whether either is (Lit)
export type Panel =
	{ part: BasePart, buttons: { [number]: LiftBuild.Button }, lit: { [number]: boolean }, any: boolean }
-- a bank: its name, its Dispatch (d), its cars, its panels (floor -> Panel), its live floors (lowest first), serves
-- (floor -> true for those), landings (floor -> its landing: LiftBodies.landing), levels (floor -> its level on its
-- landing's frame, for every z its runtime reads on that floor), heights (floor -> its world height, for comparing
-- floors: FloorLanding.height), served (its floors and look),
-- tickets (arrive and a passenger depart choose among it), service (the service bank), halls (its Halls attributes as
-- last set), opened (the service bank's BindableEvent: (floor) as its car's doors finish opening), frame (the turn
-- and pivot its doors' and shafts' local plan numbers are laid out in: LiftFrame), kind (how its cars ride:
-- Kit.Lifts.Kind's) and motion (a moving bank's: its spec's)
export type Bank = {
	name: string,
	d: Dispatch.Dispatcher,
	cars: { Car },
	panels: { [string]: Panel },
	floors: { string },
	serves: { [string]: boolean },
	landings: { [string]: LiftBodies.Landing },
	levels: { [string]: number },
	levelsByPlate: { [LiftBodies.Plate]: { [string]: number } },
	heights: { [string]: number },
	served: Served,
	tickets: boolean,
	service: boolean,
	halls: { [string]: string? },
	opened: BindableEvent?,
	frame: LiftFrame.Frame,
	kind: string,
	motion: LiftGeometry.Motion?,
}
-- a car: LiftBuild's record's pieces, and its bank, doors (floor -> its landing door), shaft, state (its Cars.<car>
-- Configuration), shown (the state attributes as last set), at (the floor it stands at), landing (floor -> its
-- landing's leaves there), lit (its panel's buttons as last lit), fixtures (what LiftBuild built under its model),
-- loads, arrival, focus and rideCab (LiftCars.loadRide, the residence ride's destination Cab until moveTo),
-- boarded (RideStart's players), npcs (the Scan's), doorSince
-- (Lifts.doorBlocks' memory) and glide (a moving car's ride: its model's pivot at the start and the end, RideStart to
-- RideEnd)
export type Car = {
	name: string,
	model: Model,
	cab: BasePart,
	hum: AudioPlayer,
	chime: AudioPlayer,
	buttons: LiftBuild.CarButtons,
	doorways: { LiftBuild.Doorway },
	slots: { LiftTypes.Slot },
	bank: Bank,
	doors: { [string]: Door },
	shaft: LiftGeometry.Cab,
	state: Configuration,
	shown: { [string]: unknown },
	at: string,
	landing: { [string]: { BasePart } },
	lit: { [LiftBuild.Button]: boolean },
	fixtures: { [Instance]: boolean },
	loads: number,
	arrival: Wait?,
	focus: Focus?,
	rideCab: CFrame?,
	boarded: { [Model]: CFrame }?,
	npcs: boolean,
	doorSince: { [Model]: number },
	glide: Glide?,
}
-- a moving car's ride (LiftLoop's RideStart): its model's pivot where it starts and where it ends
export type Glide = { from: CFrame, to: CFrame }
-- a car for bank: LiftBuild's record, its landing door on each floor and its shaft
export type CarSetup = { record: LiftBuild.CarRecord, doors: { [string]: Door }, shaft: LiftGeometry.Cab }
-- a tower bank ready to start (LiftBanks.towers): its data, spec, floors and look, doors, shafts, lobbies and frame
export type TowerRun = {
	tower: LiftTowers.Tower,
	spec: LiftGeometry.BankSpec,
	served: Served,
	doors: { Door },
	shafts: { LiftGeometry.Shaft },
	lobbies: { [string]: Instance },
	frame: LiftFrame.Frame,
}

-- what separates the names in a dotted path (a lobby's)
local PATH_DOT = "."
-- an instance under root by a dotted path, or nil
local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for _, name in string.split(path, PATH_DOT) do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end

function LiftBanks.moonFloors(): ({ string }, { [string]: Instance })
	local lobbies: { [string]: Instance } = {}
	local floors: { string } = {}
	local dalbit = workspace:FindFirstChild(N.Inst.Dalbit)
	local building = if dalbit ~= nil then dalbit:FindFirstChild(N.Inst.Building) else nil
	if building == nil then
		warn("LiftBanks: Workspace.Dalbit.Building is missing: Moonlight's lifts stay off")
		return floors, lobbies
	end
	local keys: { string } = {}
	for key in L.Floors do
		table.insert(keys, key)
	end
	for _, key in LiftGeometry.open(keys, L.isClosed) do
		local f = L.Floors[key]
		local lobby = if f.lobby ~= nil then find(building, f.lobby) or find(workspace, f.lobby) else nil
		if lobby ~= nil then
			lobbies[key] = lobby
			table.insert(floors, key)
		end
	end
	LiftRules.byLevel(floors, function(key: string): number
		return L.Floors[key].z
	end)
	return floors, lobbies
end

-- the leaf (a part with LiftShut) part belongs to: itself or its nearest such ancestor, or nil
local function leafOf(part: Instance): BasePart?
	local node: Instance? = part
	while node ~= nil do
		if node:IsA(N.Class.BasePart) and node:GetAttribute(ATTR.LiftShut) ~= nil then
			return node :: BasePart
		end
		node = node.Parent
	end
	return nil
end

-- a moving car's model made one assembly (docs/ops/rules.md "A moving object moves as one unit"): every part welded (a
-- WeldConstraint under the part) and unanchored onto its root, so code moves only the roots: the Cab (anchored, the
-- car's root: LiftGlide glides it, a PivotTo of the model still moves it) for every static part, and each leaf (a part
-- with LiftShut, anchored: LiftDoors sets it from the Cab) for a part under it, so a leaf is its own small assembly
local function weldToCab(model: Model, cab: BasePart)
	for _, d in model:GetDescendants() do
		if d:IsA(N.Class.BasePart) and d ~= cab and d:GetAttribute(ATTR.LiftShut) == nil then
			local part = d :: BasePart
			local leaf = leafOf(part)
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = if leaf ~= nil then leaf else cab, part
			weld.Parent = part
			part.Anchored = false
		end
	end
end

-- a car's record for bank from its setup: its state Configuration (under states: Bank, Number, Floors, Kind and, for a
-- moving bank, GlideSoft, its model welded into one assembly on its Cab: weldToCab), at its bank's home floor
local function carRecord(setup: CarSetup, bank: Bank, states: Folder): Car
	local built = setup.record
	local state = Instance.new("Configuration")
	state.Name = built.name
	state:SetAttribute(ATTR.Bank, bank.name)
	state:SetAttribute(ATTR.Number, bank.served.numbers[built.name])
	state:SetAttribute(ATTR.Floors, table.concat(bank.floors, N.Separator))
	state:SetAttribute(ATTR.Kind, bank.kind)
	local motion = bank.motion
	if motion ~= nil then
		state:SetAttribute(ATTR.GlideSoft, motion.soft)
		weldToCab(built.model, built.cab)
	end
	state.Parent = states
	-- what LiftBuild built under the car's model: anything else parented there later is cargo (Lifts' carriesCargo)
	local fixtures: { [Instance]: boolean } = {}
	for _, child in built.model:GetChildren() do
		fixtures[child] = true
	end
	return {
		name = built.name,
		model = built.model,
		cab = built.cab,
		hum = built.hum,
		chime = built.chime,
		buttons = built.buttons,
		doorways = built.doorways,
		slots = built.slots,
		bank = bank,
		doors = setup.doors,
		shaft = setup.shaft,
		state = state,
		shown = {},
		at = bank.served.home,
		landing = {},
		lit = {},
		fixtures = fixtures,
		loads = 0,
		arrival = nil,
		focus = nil,
		rideCab = nil,
		boarded = nil,
		npcs = false,
		doorSince = {},
		glide = nil,
	}
end

-- The bank of spec on served's floors in frame: its Dispatch (the ride times by served's counter numbers, or a moving
-- bank's one ride time: spec.motion), its cars
-- (setups, in spec's order) and its call panels (floor -> LiftBuild's), whose prompts make a player's hall call (now:
-- the server clock Lifts hands its dispatches); LiftBanks.bank, which the park lift (ParkLift) starts its bank by
local function bank(
	spec: LiftGeometry.BankSpec,
	setups: { CarSetup },
	panels: { [string]: LiftParts.CallPanel },
	served: Served,
	frame: LiftFrame.Frame,
	states: Folder,
	now: () -> number
): Bank
	local rideFloors: { [string]: { n: number } } = {}
	for key, f in served.floors do
		rideFloors[key] = { n = f.n }
	end
	local rideCfg = { Floors = rideFloors, NearFloors = L.NearFloors, RideNear = L.RideNear, RideFar = L.RideFar }
	local motion = spec.motion
	local cfg: Dispatch.Cfg = {
		floors = spec.floors,
		ride = function(from: string, to: string): number
			return if motion ~= nil then motion.ride else LiftGeometry.ride(rideCfg, from, to)
		end,
		dwell = L.Dwell,
		doorTime = L.SlideTime,
		reopenLimit = L.ReopenLimit,
		strandTimeout = L.StrandTimeout,
		arrivalLoadMax = L.ArrivalLoadMax,
	}
	local homes = {}
	for _, name in spec.cars do
		homes[name] = spec.home
	end
	local b: Bank = {
		name = spec.name,
		d = Dispatch.new(cfg, table.clone(spec.cars), homes),
		cars = {},
		panels = {},
		floors = spec.floors,
		serves = {},
		landings = {},
		levels = {},
		levelsByPlate = {},
		heights = {},
		served = served,
		tickets = spec.tickets,
		service = spec.service,
		halls = {},
		opened = nil,
		frame = frame,
		kind = if motion ~= nil then motion.kind else L.Kind.Teleport,
		motion = motion,
	}
	for _, key in spec.floors do
		local landing = LiftBodies.landing(key, served.floors[key].z)
		b.serves[key] = true
		b.landings[key] = landing
		b.levels[key] = landing.z
		local levels = b.levelsByPlate[landing.frame] or {}
		levels[key] = landing.z
		b.levelsByPlate[landing.frame] = levels
		b.heights[key] = FloorLanding.height(landing)
	end
	for k, setup in setups do
		assert(setup.record.name == spec.cars[k], "LiftBanks: car " .. setup.record.name .. " is not its bank's")
		table.insert(b.cars, carRecord(setup, b, states))
	end
	for _, floor in spec.floors do
		local panel = panels[floor]
		b.panels[floor] = { part = panel.part, buttons = panel.buttons, lit = {}, any = false }
		-- a hall call its way, unless the player is a rider (no calls from inside a car)
		for way, prompt in panel.prompts do
			-- the prompt's: it ends with the prompt (a rebuild destroys the panels)
			prompt.Triggered:Connect(function(player: Player)
				if player:GetAttribute(L.PlayerAttribute) == nil then
					Dispatch.hall(b.d, floor, way, now(), true) -- a player's call: it may take a reserved car
				end
			end)
		end
	end
	return b
end

-- the same door on each of floors
local function everyFloor(floors: { string }, door: Door): { [string]: Door }
	local out: { [string]: Door } = {}
	for _, key in floors do
		out[key] = door
	end
	return out
end

-- Moonlight's banks (Lifts.banks' specs, on built: LiftBuild.build's): a passenger car's one door (doors[i],
-- Lifts.doors) at every floor in its shaft (shafts[i]), the service car's door on each of its floors (service's), each
-- bank's call panels
function LiftBanks.moonlight(
	specs: { LiftGeometry.BankSpec },
	built: LiftBuild.Built,
	doors: { Door },
	shafts: { LiftGeometry.Shaft },
	service: LiftBuild.ServiceBuild?,
	states: Folder,
	now: () -> number
): { Bank }
	local out: { Bank } = {}
	for b, spec in specs do
		local setups: { CarSetup } = {}
		local panels: { [string]: LiftParts.CallPanel } = {}
		local builtService = built.service
		if spec.service then
			-- the service bank is there only with its build
			assert(service ~= nil and builtService ~= nil, "LiftBanks: the service bank has no service car built")
			local svcDoors: { [string]: Door } = {}
			for _, key in spec.floors do
				svcDoors[key] = service.doors[key]
				panels[key] = builtService.landings[key].panel
			end
			setups[1] = { record = builtService.car, doors = svcDoors, shaft = service.shaft }
		else
			for k, i in spec.doors do
				setups[k] = { record = built.cars[i], doors = everyFloor(spec.floors, doors[i]), shaft = shafts[i] }
			end
			for _, key in spec.floors do
				panels[key] = built.landings[key].panels[b]
			end
		end
		local made = bank(spec, setups, panels, LiftParts.MOONLIGHT, LiftFrame.IDENTITY, states, now)
		if spec.service then
			made.opened = Instance.new("BindableEvent")
		end
		out[b] = made
	end
	return out
end

-- The names a bank's landing leaves and seam strips go by (tagLeaves): the house's and the tower banks' are
-- Kit.Lifts.DoorName and Seam.name (LiftBanks.HOUSE_LEAVES), the park lift's its own (Kit.Lifts.Park.Names)
export type LeafNames = { door: string, seam: string }
LiftBanks.HOUSE_LEAVES = table.freeze({ door = L.DoorName, seam = L.Seam.name }) :: LeafNames

-- The landing leaves and seam strips among parts (names' door and seam) on floor, standing on its landing at, each to
-- the door of doors whose middle is nearest (carOf(i): door i's car), tagged for the clients, each sliding the half of
-- the door its leaf shuts along its door's wall; the leaves collide while the doors are shut (the strips are decor).
-- The doors are in frame's local plan numbers (each its wall's middle x along its normal and its mid along the wall:
-- LiftGeometry.at) and the leaves stand in the world on their floor's landing, so each door's middle and its wall's way
-- are frame's through that landing.
function LiftBanks.tagLeaves(
	floor: string,
	parts: { Instance },
	doors: { Door },
	carOf: (number) -> Car,
	at: LiftBodies.Landing,
	frame: LiftFrame.Frame,
	names: LeafNames
)
	local world = LiftParts.onFloor
	-- a door's middle in the world on the landing, and its wall's way there
	local function middle(door: Door): Vector3
		local p = LiftGeometry.at(door, door.x :: number, door.mid)
		return world(frame, at, p[1], p[2])
	end
	local function along(door: Door): Vector3
		local v = LiftGeometry.at(door, 0, 1)
		return world(frame, at, v[1], v[2]) - world(frame, at, 0, 0)
	end
	for _, leaf in parts do
		local isLeaf = leaf.Name == names.door
		if (isLeaf or leaf.Name == names.seam) and leaf:IsA(N.Class.BasePart) then
			local part = leaf :: BasePart
			local best, bestD = 1, math.huge
			for i, door in doors do
				local d = (part.Position - middle(door)).Magnitude
				if d < bestD then
					best, bestD = i, d
				end
			end
			local car, door = carOf(best), doors[best]
			local leaves = car.landing[floor]
			if leaves == nil then
				leaves = {}
				car.landing[floor] = leaves
			end
			if isLeaf then
				table.insert(leaves, part)
			end
			part:SetAttribute(ATTR.LiftCar, car.name)
			part:SetAttribute(ATTR.LiftFloor, floor)
			part:SetAttribute(ATTR.LiftSlide, LiftBuild.slide(part, middle(door), along(door), (door.a1 - door.a0) / 2))
			CollectionService:AddTag(part, L.LeafTag)
		end
	end
end

-- The landing leaves and their seam strips of each lobby (lobbies: floor -> its lobby; landings: floor -> its landing),
-- found by names (HOUSE_LEAVES when nil) among its descendants and tagged by tagLeaves. Only a bank's own lobbies and
-- doors are passed, so a leaf goes to a car of its own bank.
function LiftBanks.tagLandings(
	lobbies: { [string]: Instance },
	doors: { Door },
	carOf: (number) -> Car,
	landings: { [string]: LiftBodies.Landing },
	frame: LiftFrame.Frame,
	names: LeafNames?
)
	local leafNames = if names ~= nil then names else LiftBanks.HOUSE_LEAVES
	for floor, lobby in lobbies do
		LiftBanks.tagLeaves(floor, lobby:GetDescendants(), doors, carOf, landings[floor], frame, leafNames)
	end
end

-- the service lift's landing leaves on each of its floors (car: its car): the Service.DoorName parts in the Doors model
-- beside the floor's lobby (Core.floor's), tagged for the clients, rising with the car's gate (LiftBuild.rise) and
-- colliding while the doors are shut
function LiftBanks.tagServiceLandings(lobbies: { [string]: Instance }, spec: LiftGeometry.BankSpec, car: Car)
	local rise = LiftBuild.rise(L.Service.DoorH)
	for _, floor in spec.floors do
		local parent = lobbies[floor].Parent
		local doorsModel = if parent ~= nil then parent:FindFirstChild(N.Inst.Doors) else nil
		local leaves: { BasePart } = {}
		local found: { Instance } = if doorsModel ~= nil then doorsModel:GetChildren() else {}
		for _, leaf in found do
			if leaf.Name == L.Service.DoorName and leaf:IsA(N.Class.BasePart) then
				local part = leaf :: BasePart
				table.insert(leaves, part)
				part:SetAttribute(ATTR.LiftCar, car.name)
				part:SetAttribute(ATTR.LiftFloor, floor)
				part:SetAttribute(ATTR.LiftSlide, rise)
				CollectionService:AddTag(part, L.LeafTag)
			end
		end
		if #leaves == 0 then
			warn("LiftBanks: no " .. L.Service.DoorName .. " leaves beside the " .. floor .. " lobby")
		end
		car.landing[floor] = leaves
	end
end

-- the names Moonlight's lifts hold, which no tower bank may take: its banks', its cars' and its floors' (every key
-- Kit.Lifts.Floors has or names), the park lift's among them
local function moonTaken(): LiftTowers.Taken
	local banks = table.clone(L.Banks)
	table.insert(banks, L.Service.Bank)
	table.insert(banks, L.Park.Bank)
	local cars, floors = { L.Park.CarName }, { L.MAIN, L.LOWER, L.STREET }
	for name in L.Numbers do
		table.insert(cars, name)
	end
	for key in L.Floors do
		table.insert(floors, key)
	end
	for key in L.Park.Stops do
		table.insert(floors, key)
	end
	return LiftTowers.taken(banks, cars, floors)
end

-- Kit's values a tower is checked against (LiftTowers.CheckCfg)
local function checkCfg(): LiftTowers.CheckCfg
	return {
		CarGap = L.CarGap,
		CarFront = L.CarFront,
		CarWall = L.CarWall,
		CarH = L.CarH,
		CallPanelW = L.CallPanel.w,
		FrameW = Kit.Detail.LIFT_FRAME_W,
	}
end

-- each tower floor's lobby (under Workspace, at once: the place's content is in at server start), or nil with a
-- warning naming the first missing one: the bank then stays off
local function towerLobbies(tower: LiftTowers.Tower): { [string]: Instance }?
	local lobbies: { [string]: Instance } = {}
	for key, f in tower.floors do
		local lobby = find(workspace, f.lobby)
		if lobby == nil then
			warn("LiftBanks: tower bank " .. tower.id .. "'s lobby " .. f.lobby .. " is missing: the bank stays off")
			return nil
		end
		lobbies[key] = lobby
	end
	return lobbies
end

function LiftBanks.towers(): { TowerRun }
	local list: { LiftTowers.Tower } = table.clone(L.Towers)
	local seoul, _, seoulProblems = SeoulBanks.read(Kit)
	for _, problem in seoulProblems do
		warn(problem)
	end
	table.move(seoul, 1, #seoul, #list + 1, list)
	local valid, problems = LiftTowers.check(list, moonTaken(), checkCfg())
	for _, problem in problems do
		warn(problem .. " (the bank stays off)")
	end
	local out: { TowerRun } = {}
	for _, tower in valid do
		local lobbies = towerLobbies(tower)
		if lobbies ~= nil then
			local doors = LiftTowers.doors(tower)
			table.insert(out, {
				tower = tower,
				spec = LiftTowers.spec(tower),
				served = LiftTowers.served(tower, L),
				doors = doors,
				shafts = LiftTowers.shafts(tower, doors, L),
				lobbies = lobbies,
				frame = LiftTowers.frame(tower),
			})
		end
	end
	return out
end

function LiftBanks.tower(run: TowerRun, folder: Instance, states: Folder, now: () -> number): Bank
	local spec, tower = run.spec, run.tower
	local built = LiftBuild.tower(folder, {
		bank = spec.name,
		cars = spec.cars,
		doors = run.doors,
		shafts = run.shafts,
		floors = spec.floors,
		served = run.served,
		panel = LiftTowers.panelAt(tower, run.doors),
		directory = tower.directory,
		frame = run.frame,
	})
	local setups: { CarSetup } = {}
	for k, record in built.cars do
		setups[k] = { record = record, doors = everyFloor(spec.floors, run.doors[k]), shaft = run.shafts[k] }
	end
	local panels: { [string]: LiftParts.CallPanel } = {}
	for key, landing in built.landings do
		panels[key] = landing.panel
	end
	local b = bank(spec, setups, panels, run.served, run.frame, states, now)
	LiftBanks.tagLandings(run.lobbies, run.doors, function(i: number): Car
		return b.cars[i]
	end, b.landings, run.frame)
	return b
end

LiftBanks.bank = bank

return table.freeze(LiftBanks)
