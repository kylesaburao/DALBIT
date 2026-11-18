--!strict
-- The park lift's bank (brief 66 items 21.2, 21.3 and 21.33; Kit.Lifts.Park's comment has the built pieces' names and
-- the markers' meaning): one car between the two fixed cabs gust-hall's hall build makes, run by the lifts' runtime as
-- every bank is (Lifts.start; Lifts' header has the contract): its own Dispatch, the house's stationary ride, a call
-- panel and a floor display at each stop, the stops' landing leaves sliding on their own walls, the HUD. Lifts.start
-- reads it (ParkLift.read) before it publishes the client values, so its stops join Config as a bank group (Tower_<bank>,
-- each stop's N_, Ko_, En_ and Fig_), and starts it (ParkLift.start) beside the other banks.
--   ParkLift.read() -> Run?   the built pieces found by name (Kit.Lifts.Park.Names) under the Building's root
--       (Workspace.Dalbit.Building), and when it is missing or lacks a piece, once more under Workspace, and read into
--       the bank's numbers: each stop's level (its cab floor's top), its leaves and seam strips (each piece to the stop
--       whose cab floor is nearer), its landing door (ParkGeometry.door, from its leaves), doorway and fittings'
--       markers, the car's footprint, floors and spec. Every marker found is hidden (Transparency 1, CanQuery and
--       CanTouch off: the hall build sets only its collision), and each cab floor, which only gives its stop's level
--       and the footprint, stops colliding too (the moving cab's floor is the rider's). Nil, the bank off: silently when the place holds no
--       piece at all (before the hall build lands); warned when some are found and a cab floor or marker is missing
--       or found more than once, or a stop has no leaf
--   ParkLift.start(run, folder, states, now) -> Bank   the bank built and started: into folder (Workspace.<Kit.Lifts.
--       Folder>) the car (CarName: an invisible Cab on the home stop's cab floor, CabH tall, with the hum and chime, and
--       the operating panel at Names.Panel, and the moving cab's glass parts: ParkCab's layout, built here; its car
--       leaves tagged to the car and their stop, each in that stop's doorway) and a landing per stop (Landing_<stop>: the call panel at its call marker,
--       the floor display at its display marker); its Dispatch, prompts and car state (LiftBanks.bank); each stop's
--       leaves tagged to the car, sliding along their own door's wall (LiftBanks.tagLeaves, a stop at a time, by the
--       park lift's leaf names)
-- The car (LiftBanks.Car) is the service car's kind: a door per stop (car.doors), a doorway per stop (serves: that stop,
-- no leaves of its own: the stops' leaves are its landing leaves) in its Cab's frame, its footprint in plate terms.
-- Both stops stand on Kit.Lifts.Park.Frame (LiftBodies.landing), so a ride moves the car and its riders straight down
-- or up between the two cabs. The bank's numbers are plate terms on that frame (an unturned bank: LiftFrame.IDENTITY).
-- Each fitting is built facing local plan +x at the plan origin, then set on its marker: the marker's place along the
-- wall and its facing (its LookVector), at the stop's cab floor's height.
-- ModuleScript at ServerScriptService.DalbitLifts.ParkLift. Mirror of studio/lifts/ParkLift.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type BuildingFrameApi = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))
type FloorLandingApi = typeof(require(ServerStorage.DalbitBuild.FloorLanding))
local build = ServerStorage:WaitForChild(N.Module.Build)
local Kit = require(build:WaitForChild(N.Module.Kit)) :: KitApi
local BuildingFrame = require(build:WaitForChild(N.Module.BuildingFrame)) :: BuildingFrameApi
local FloorLanding = require(build:WaitForChild(N.Module.FloorLanding)) :: FloorLandingApi
local LiftBanks = require("./LiftBanks")
local LiftBodies = require("./LiftBodies")
local LiftFrame = require("./LiftFrame")
local LiftGeometry = require("./LiftGeometry")
local LiftParts = require("./LiftParts")
local ParkCab = require("./ParkCab")
local ParkGeometry = require("./ParkGeometry")

local L = Kit.Lifts
local PARK = L.Park
local NAMES = PARK.Names
local PART, ATTR = N.Part, N.Attr
local Axis = LiftGeometry.Axis
local MODULE = "ParkLift: "

local ParkLift = {}

type Door = LiftGeometry.Door
type Box = ParkGeometry.Box
type Bank = LiftBanks.Bank
type Car = LiftBanks.Car
-- a stop as read: its key, its landing (on Park.Frame at its cab floor's level), its leaves and seam strips, its door
-- and doorway (plate terms), its doors' height over its cab floor and its fittings' markers
export type Stop = {
	key: string,
	landing: LiftBodies.Landing,
	leaves: { BasePart },
	door: Door,
	doorway: LiftGeometry.Rect,
	doorH: number,
	call: BasePart,
	display: BasePart,
}
-- the lift as read: its stops by key, the operating panel's marker, the car's footprint, the bank's floors and look,
-- and its spec
export type Run = {
	stops: { [string]: Stop },
	panel: BasePart,
	shaft: LiftGeometry.Cab,
	served: LiftGeometry.Served,
	spec: LiftGeometry.BankSpec,
}

local FRAME = Kit.Frames[PARK.Frame]
-- the park lift's leaf and seam names, for LiftBanks.tagLeaves
local LEAVES: LiftBanks.LeafNames = table.freeze({ door = NAMES.Door, seam = NAMES.Seam })

-- part's box in plate terms on the park lift's frame: its eight corners' extents
local function boxOf(part: BasePart): Box
	local h = part.Size / 2
	local b: Box = { x0 = math.huge, y0 = math.huge, z0 = math.huge, x1 = -math.huge, y1 = -math.huge, z1 = -math.huge }
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local x, y, z = BuildingFrame.toPlate(FRAME, part.CFrame * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z))
				b.x0, b.y0, b.z0 = math.min(b.x0, x), math.min(b.y0, y), math.min(b.z0, z)
				b.x1, b.y1, b.z1 = math.max(b.x1, x), math.max(b.y1, y), math.max(b.z1, z)
			end
		end
	end
	return b
end

-- every piece named in Names under root, in one pass: name -> its parts
local function pieces(root: Instance): { [string]: { BasePart } }
	local out: { [string]: { BasePart } } = {}
	for _, name in NAMES do
		out[name] = {}
	end
	for _, d in root:GetDescendants() do
		local list = out[d.Name]
		if list ~= nil and d:IsA(N.Class.BasePart) then
			table.insert(list, d :: BasePart)
		end
	end
	return out
end

-- the one part named name among found, or nil with the reason
local function one(found: { [string]: { BasePart } }, name: string): (BasePart?, string?)
	local list = found[name]
	if #list ~= 1 then
		return nil, tostring(#list) .. " parts named " .. name .. ", not one"
	end
	return list[1], nil
end

-- a marker hidden: the hall build sets its collision alone
local function hide(marker: BasePart)
	marker.Transparency = 1
	marker.CanQuery = false
	marker.CanTouch = false
end

-- a cab floor kept as a marker of its stop's level and the footprint: hidden and not colliding
local function retire(floor: BasePart)
	hide(floor)
	floor.CanCollide = false
end

-- the middle of a cab floor's top face
local function topOf(floor: BasePart): Vector3
	return floor.CFrame * Vector3.new(0, floor.Size.Y / 2, 0)
end

-- the stops' cab floors and markers (each marker hidden), or nil with the reason
local function markers(found: { [string]: { BasePart } }): ({ [string]: { [string]: BasePart } }?, string?)
	local out: { [string]: { [string]: BasePart } } = {}
	for _, part in found[NAMES.Panel] do
		hide(part)
	end
	for key, stop in PARK.Stops do
		local parts: { [string]: BasePart } = {}
		for _, name in { stop.cabFloor, stop.call, stop.display } do
			local part, why = one(found, name)
			if part == nil then
				return nil, why
			end
			parts[name] = part
			if name == stop.cabFloor then
				retire(part)
			else
				hide(part)
			end
		end
		out[key] = parts
	end
	return out, nil
end

-- the leaves and seam strips among found, each to the stop whose cab floor's top is nearer: stop -> its pieces
local function leavesByStop(
	found: { [string]: { BasePart } },
	floors: { [string]: BasePart }
): { [string]: { BasePart } }
	local out: { [string]: { BasePart } } = {}
	for key in floors do
		out[key] = {}
	end
	for _, name in { NAMES.Door, NAMES.Seam } do
		for _, part in found[name] do
			local best, bestD = nil, math.huge
			for key, floor in floors do
				local d = (part.Position - topOf(floor)).Magnitude
				if d < bestD then
					best, bestD = key, d
				end
			end
			table.insert(out[best :: string], part)
		end
	end
	return out
end

-- one stop read from its cab floor, its own leaves and seam strips and its markers, or nil when it has no leaf
local function readStop(
	key: string,
	floor: BasePart,
	own: { BasePart },
	call: BasePart,
	display: BasePart
): (Stop?, Box)
	local cab = boxOf(floor)
	local boxes: { Box } = {}
	local top = -math.huge
	for _, part in own do
		if part.Name == NAMES.Door then
			local b = boxOf(part)
			table.insert(boxes, b)
			top = math.max(top, b.z1)
		end
	end
	if #boxes == 0 then
		return nil, cab
	end
	return {
		key = key,
		landing = LiftBodies.landing(key, cab.z1),
		leaves = own,
		door = ParkGeometry.door(cab, boxes),
		doorway = { 0, 0, 0, 0 }, -- set once the car's footprint is known (ParkLift.read)
		doorH = top - cab.z1,
		call = call,
		display = display,
	},
		cab
end

-- whether found holds any piece at all
local function anyOf(found: { [string]: { BasePart } }): boolean
	for _, list in found do
		if #list > 0 then
			return true
		end
	end
	return false
end

-- the lift read from the pieces under root, or nil with the reason (nil too when root holds no piece at all)
local function readUnder(root: Instance): (Run?, string?)
	local found = pieces(root)
	if not anyOf(found) then
		return nil, nil
	end
	local parts, why = markers(found)
	local panel, panelWhy = one(found, NAMES.Panel)
	if parts == nil or panel == nil then
		return nil, if why ~= nil then why else panelWhy
	end
	local floors: { [string]: BasePart } = {}
	for key, stop in PARK.Stops do
		floors[key] = parts[key][stop.cabFloor]
	end
	local byStop = leavesByStop(found, floors)
	local stops: { [string]: Stop } = {}
	local levels: { [string]: number } = {}
	local doors: { Door } = {}
	local home: Box? = nil
	for key, stop in PARK.Stops do
		local read, cab = readStop(key, floors[key], byStop[key], parts[key][stop.call], parts[key][stop.display])
		if read == nil then
			return nil, "no " .. NAMES.Door .. " by " .. stop.cabFloor
		end
		stops[key] = read
		levels[key] = read.landing.z
		table.insert(doors, read.door)
		if key == PARK.MAIN then
			home = cab
		end
	end
	local shaft = ParkGeometry.shaft(home :: Box, doors)
	for _, stop in stops do
		stop.doorway = ParkGeometry.doorway(stop.door, shaft)
	end
	return {
		stops = stops,
		panel = panel :: BasePart,
		shaft = shaft,
		served = ParkGeometry.served(PARK, levels, stops[PARK.MAIN].doorH),
		spec = ParkGeometry.spec(PARK, levels),
	},
		nil
end

function ParkLift.read(): Run?
	local dalbit = workspace:FindFirstChild(N.Inst.Dalbit)
	local building = if dalbit ~= nil then dalbit:FindFirstChild(N.Inst.Building) else nil
	if building ~= nil then
		local run = readUnder(building)
		if run ~= nil then
			return run
		end
	end
	-- Workspace holds the Building too: its reason is the whole place's
	local run, why = readUnder(workspace)
	if run == nil and why ~= nil then
		warn(MODULE .. why .. ": the park lift stays off")
	end
	return run
end

-- construction space's anchor of a fitting built facing local plan +x at the plan origin, floor z 0: +Z out of its
-- wall, +Y up
local ANCHOR = CFrame.fromMatrix(Kit.world(0, 0, 0), Vector3.new(0, 0, -1), Vector3.new(0, 1, 0), Vector3.new(1, 0, 0))

-- a fitting's model m (built at ANCHOR) set on marker at landing's floor height: the marker's place, out along its
-- LookVector, up its UpVector
local function setOn(m: Model, marker: BasePart, landing: LiftBodies.Landing)
	local at = marker.CFrame
	local p = Vector3.new(at.Position.X, FloorLanding.height(landing), at.Position.Z)
	local out, up = at.LookVector, at.UpVector
	m:PivotTo(CFrame.fromMatrix(p, up:Cross(out), up, out) * ANCHOR:Inverse() * m:GetPivot())
end

-- the moving cab's parts (ParkCab.layout) built into m on the home stop's level z, each in its kind's finish; the
-- ceiling carries the LiftCar light and each car leaf is tagged to the car, sliding half the door's span along its wall.
-- Returns each stop's car leaves
local function cabParts(m: Model, cab: BasePart, run: Run, z: number): { [string]: { BasePart } }
	local doors: { [string]: Door } = {}
	for key, stop in run.stops do
		doors[key] = stop.door
	end
	local leaves: { [string]: { BasePart } } = {}
	for _, piece in ParkCab.layout(PARK, run.shaft.inner, z, doors, run.served.doorH) do
		local b = piece.box
		local part = Kit.box(m, piece.name, b.x0, b.y0, b.z0, b.x1, b.y1, b.z1, Kit.SeoulTowers.Finish[piece.finish])
		if piece.kind == ParkCab.Kind.Ceiling then
			Kit.light(part, N.Kit.Light)
		elseif piece.kind == ParkCab.Kind.Leaf then
			local door = doors[piece.stop :: string]
			local at = LiftGeometry.at(door, door.x :: number, door.mid)
			local way = LiftGeometry.at(door, 0, 1)
			local mid = Kit.world(at[1], at[2], z)
			local along = Kit.world(way[1], way[2], 0) - Kit.world(0, 0, 0)
			LiftParts.tagLeaf(part, m.Name, cab, LiftParts.slide(part, mid, along, (door.a1 - door.a0) / 2), piece.stop)
			local own = leaves[piece.stop :: string]
			if own == nil then
				own = {}
				leaves[piece.stop :: string] = own
			end
			table.insert(own, part)
		end
	end
	return leaves
end

-- the car: its Cab on the home stop's cab floor, a doorway per stop, and the operating panel at its marker; parented
-- into folder
local function car(run: Run, folder: Instance): LiftParts.CarRecord
	local home = run.stops[PARK.MAIN]
	local m, flush = Kit.chunk(PARK.CarName)
	-- Persistent, as every car: the cab a rider stands in is there wherever the server moves it
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local z = home.landing.z
	local cab, hum, chime = LiftParts.cabin(m, run.shaft.inner, z, z + PARK.CabH)
	-- each stop's doorway in the cab's frame: the ride is a straight rise, so the cab stands to each the same way
	local leaves = cabParts(m, cab, run, z)
	local doorways: { LiftParts.Doorway } = {}
	for key, stop in run.stops do
		table.insert(doorways, LiftParts.doorway(cab, stop.doorway, z, stop.doorH, leaves[key], { [key] = true }))
	end
	LiftParts.onLanding(m, home.landing)
	local panel = Instance.new("Model")
	panel.Name = PART.CarPanel
	local buttons = LiftParts.carPanel(panel, Axis.X, 0, 1, 0, 0, run.spec.floors, run.served)
	setOn(panel, run.panel, home.landing)
	panel.Parent = m
	flush(folder)
	return {
		name = m.Name,
		model = m,
		cab = cab,
		hum = hum,
		chime = chime,
		buttons = buttons,
		doorways = doorways,
		slots = {},
	}
end

-- stop's landing fittings into folder: the call panel at its call marker and the floor display at its display marker
local function landing(run: Run, stop: Stop, folder: Instance): LiftParts.CallPanel
	local floors, served = run.spec.floors, run.served
	local ways = LiftParts.waysAt(floors, stop.key)
	local m, flush = Kit.chunk(N.Prefix.Landing .. stop.key)
	local callModel = Instance.new("Model")
	local panel = LiftParts.callPanel(callModel, Axis.X, 0, 1, 0, 0, ways, PARK.Bank, stop.key, served.numbers)
	setOn(callModel, stop.call, stop.landing)
	local displayModel = Instance.new("Model")
	local half = (stop.door.a1 - stop.door.a0) / 2
	local screen = LiftParts.display(
		displayModel,
		PART.Display,
		0,
		1,
		{ -half, half },
		L.Display.z0,
		PARK.CarName,
		served.home,
		floors,
		served
	)
	screen:SetAttribute(ATTR.LiftFloor, stop.key)
	local halls = {}
	for _, way in ways do
		table.insert(halls, L.hallName(PARK.Bank, stop.key, way))
	end
	screen:SetAttribute(ATTR.Halls, table.concat(halls, N.Separator))
	setOn(displayModel, stop.display, stop.landing)
	for _, part in { callModel, displayModel } do
		for _, child in part:GetChildren() do
			child.Parent = m
		end
	end
	flush(folder)
	return panel
end

function ParkLift.start(run: Run, folder: Instance, states: Folder, now: () -> number): Bank
	local record = car(run, folder)
	local doors: { [string]: Door } = {}
	local panels: { [string]: LiftParts.CallPanel } = {}
	for key, stop in run.stops do
		doors[key] = stop.door
		panels[key] = landing(run, stop, folder)
	end
	local setup: LiftBanks.CarSetup = { record = record, doors = doors, shaft = run.shaft }
	local b = LiftBanks.bank(run.spec, { setup }, panels, run.served, LiftFrame.IDENTITY, states, now)
	local function carOf(_: number): Car
		return b.cars[1]
	end
	for key, stop in run.stops do
		local parts: { Instance } = {}
		for _, leaf in stop.leaves do
			table.insert(parts, leaf)
		end
		LiftBanks.tagLeaves(key, parts, { stop.door }, carOf, b.landings[key], LiftFrame.IDENTITY, LEAVES)
	end
	return b
end

return table.freeze(ParkLift)
