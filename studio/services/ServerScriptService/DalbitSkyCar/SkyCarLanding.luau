--!strict
-- Server geometry for a player car. At its actual or projected root, require a level
-- deck, leg and belly support and one unoccupied standing footprint per body.
-- Path checks include the other vehicles omitted from static geometry casts.
local ServerScriptService = game:GetService("ServerScriptService")
local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local Flight = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarFlight")
local Names = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local Types = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local V = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local Cabin = require("./SkyCarCabin")
local Cars = require("./SkyCarPilotCars")
local Place = require("./SkyCarPilotPlace")
local LiftBodies = require(ServerScriptService.DalbitLifts.LiftBodies)

type Glue = Cars.Glue
type Car = Cars.PilotCar
type Vec = Types.Vec
local C, F, P = Kit.SkyCar, Kit.SkyCar.Flight, Kit.SkyCar.Pilot
local vec = Cabin.vec
local Landing = {}

function Landing.vector(p: Vec): Vector3
	return Vector3.new(p.x, p.y, p.z)
end

function Landing.pads(glue: Glue): { Types.Pad }
	local all: { Types.Pad } = {}
	for _, bay in glue.fleet.state.bays do
		table.insert(all, bay.arrival)
		for _, home in bay.homes do
			table.insert(all, home)
		end
	end
	return all
end

local function others(glue: Glue, car: Car): { Types.Pose }
	local list: { Types.Pose } = {}
	local function add(cf: CFrame)
		table.insert(list, { pos = vec(cf.Position), look = vec(cf.LookVector), up = vec(cf.UpVector) })
	end
	for _, other in glue.state.cars do
		if other ~= car then
			add(other.root.CFrame)
		end
	end
	for _, other in glue.fleet.state.cars do
		add(other.root.CFrame)
	end
	return list
end

local function apart(vehicles: { Types.Pose }, a: Vec, b: Vec, look: Vec, size: Vec, otherSize: Vec): boolean
	for _, pose in vehicles do
		if not Place.passes(a, b, look, size, pose, otherSize) then
			return false
		end
	end
	return true
end

function Landing.clear(glue: Glue, car: Car, path: { Vec }, fixed: Vec?): boolean
	local size = glue.state.size
	local dimensions, heading = Place.sweepHull(vec(size), car.restLook, fixed)
	local hull = Landing.vector(dimensions)
	local vehicles = others(glue, car)
	for i = 2, #path do
		if not apart(vehicles, path[i - 1], path[i], heading, dimensions, vec(size)) then
			return false
		end
	end
	local rotation = CFrame.lookAt(Vector3.zero, Landing.vector(heading))
	if fixed == nil and not glue.probe.open(Landing.vector(path[1]), hull, rotation) then
		return false
	end
	return glue.probe.sweep(path, hull, rotation)
end

local function bounds(car: Car, name: string): (Vector3?, Vector3?)
	local part = car.model:FindFirstChild(name, true)
	if part == nil or not part:IsA(Names.Class.BasePart) then
		return nil, nil
	end
	local box = Cabin.boxIn(car.root.CFrame, part :: BasePart)
	local at = V.flat(V.scale(V.add(box.min, box.max), 0.5))
	return Landing.vector(at), Landing.vector(V.sub(box.max, box.min))
end

local function deck(glue: Glue, car: Car, frame: CFrame): boolean
	local p = frame.Position
	local ground = glue.probe.below(p + Vector3.yAxis * F.ProbeLift, F.ExitDrop + F.ProbeLift)
	local extents = glue.state.size

	if
		ground == nil
		or ground.Y > p.Y + F.LegLevel
		or not glue.probe.open(p + Vector3.yAxis * math.max(0, ground.Y + C.HoverLow - p.Y), extents, frame.Rotation)
	then
		return false
	end
	local depth = 0
	for _, leg in Names.Part.Legs do
		local at, size = bounds(car, leg.Pad)
		if at == nil or size == nil or not glue.probe.level(frame, at, size, ground.Y) then
			return false
		end
		depth = size.Y
	end
	local centre, size = bounds(car, Names.Part.Body.Shell)
	if centre == nil or size == nil then
		return false
	end
	for _, cell in Flight.cells(size.X / 2, size.Z / 2) do
		local offset = centre + Vector3.new(cell.x, 0, cell.z)
		if not glue.probe.level(frame, offset, Vector3.new(2 * cell.halfX, depth, 2 * cell.halfZ), ground.Y) then
			return false
		end
	end
	return true
end

local function support(glue: Glue, vehicles: { Types.Pose }, ignore: Model?, height: number): Place.Support
	return function(door: Vec, point: Vec): Vec?
		local floor = glue.probe.stand(Landing.vector(door), Landing.vector(point), height)
		if floor == nil then
			return nil
		end
		local footprint = Vector3.new(C.ExitGap * 2, height, C.ExitGap * 2)
		for model, root in LiftBodies.rootsIn(CFrame.new(floor + Vector3.yAxis * height / 2), footprint) do
			local offset = root.Position - floor
			if model ~= ignore and Vector3.new(offset.X, 0, offset.Z).Magnitude + V.TINY < C.ExitGap then
				return nil
			end
		end
		local size = glue.state.size
		local clearance = V.new(C.ExitGap, height, C.ExitGap)
		if not apart(vehicles, door, vec(floor), V.new(0, 0, -1), clearance, vec(size)) then
			return nil
		end
		return vec(floor)
	end
end

function Landing.exits(glue: Glue, car: Car, frame: CFrame, count: number, height: number): { Place.Exit }?
	local vehicles = others(glue, car)
	if
		not apart(
			vehicles,
			vec(frame.Position),
			vec(frame.Position),
			vec(frame.LookVector),
			vec(glue.state.size),
			vec(glue.state.size)
		) or not deck(glue, car, frame)
	then
		return nil
	end
	local doors: { Vec } = {}
	for _, at in car.rideAts do
		table.insert(doors, vec(frame:PointToWorldSpace(at.Position)))
	end
	return Place.exits(
		doors,
		vec(frame.Position),
		P.ExitOut,
		C.ExitGap,
		count,
		glue.state.size.Z / 2,
		support(glue, vehicles, nil, height)
	)
end

function Landing.valid(glue: Glue, car: Car, exit: Place.Exit, model: Model, height: number): boolean
	local vehicles = others(glue, car)
	if
		not apart(
			vehicles,
			vec(car.root.Position),
			vec(car.root.Position),
			vec(car.root.CFrame.LookVector),
			vec(glue.state.size),
			vec(glue.state.size)
		)
	then
		return false
	end
	local floor = support(glue, vehicles, model, height)(exit.door, V.new(exit.floor.x, exit.door.y, exit.floor.z))
	return floor ~= nil and math.abs(floor.y - exit.floor.y) <= V.TINY and deck(glue, car, car.root.CFrame)
end

return table.freeze(Landing)
