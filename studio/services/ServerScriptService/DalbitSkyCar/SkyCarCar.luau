--!strict
-- The sky car server's records (brief 68; docs/detail-notes/68/runtime.md; docs/ops/architecture.md P6): one car's
-- record, the fleet's shared state, and the small reads every glue module makes of them. SkyCarFleet makes the state
-- once and owns it; each field names its one writer below.
--   SkyCarCar.new(built, home, now, arriving?) -> Car   a car Docked on its Home pad, its levels settled; arriving, a
--                                            car flying in to it (SkyCarMachine.returning: a fleet replacement, brief 69
--                                            item 6)
--   SkyCarCar.riders(car) -> number          its occupied seats, players and NPCs alike (occupancy is the truth)
--   SkyCarCar.atArrival(car) -> boolean      it stands at (or flies from) another bay's Arrival pad
--   SkyCarCar.dests(state, car) -> { Dest }  the bays its prompt may name (SkyCarPads.destinations), with their names
--   SkyCarCar.pad(state, car, ref) -> Pad    the pad a SkyCarMachine.PadRef names
--   SkyCarCar.padFrame(pad) -> CFrame        a pad as a CFrame: at its touchdown point, looking along its flat out
--   SkyCarCar.restFrame(pad, hover, look) -> CFrame
--                                            the Root of a car parked on pad, hover studs up, facing look (its rest
--                                            heading; SkyCarSpots.rest)
--   SkyCarCar.lookOf(cf) -> Vec              a CFrame's look as a Vec: the rest heading read back from the RestAt
--                                            CFrame, as every client reads it, so the server plans from the same input
--   SkyCarCar.frame(pose) -> CFrame          a SkyCarTypes.Pose as a CFrame: the one place a Pose becomes a CFrame
--   SkyCarCar.seatAt(car, humanoid) -> number?   the seat the humanoid occupies in this car
--   SkyCarCar.nearestRideAt(car, at) -> Attachment   the car's boarding point nearer the position at (SkyCarSpots.nearest)
--   SkyCarCar.guardSeats(car)                    the one rule for who may sit: a seat with no Occupant is Disabled
--                                                while the car is locked or held for an NPC trip, so nobody sits there
--                                                by touch or press; an occupied seat is never Disabled (that would
--                                                eject its occupant). Whoever seats someone on purpose (a reseat, a
--                                                trip's guest) enables that seat just before Seat:Sit
-- Car's fields and their writer: id, model, root, seats, rideAts (the boarding points, Door1.RideAt and Door2.RideAt),
-- home (SkyCarBuild's, set once); prompts (one RIDE prompt on each boarding point) and reach (their
-- MaxActivationDistance, SkyCarSpots.reach over the built seats and boarding points), both SkyCarRiders';
-- machine, rest (the pad it rests on), restLook (the heading it rests with, the next flight's start heading), plan, to,
-- start, startCleared (whether the flight's Start has set out the cabin), levels, look, hover, near, playerNear, held, locked, countdownEnds (SkyCarFleet);
-- occupants, satAt, riders, promptDest (SkyCarRiders). The cars' connections are in SkyCarFleet's scope.
-- State's fields: bays, cars (in id order), byId, res (the Arrival pads' reservations), players (in the server, for the
-- near test), all written by SkyCarFleet.
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarCar. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarCar.luau.
local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SkyCarMachine = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarMachine")
local SkyCarPads = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPads")
local SkyCarPath = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local SkyCarPose = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPose")
local SkyCarRide = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarRide")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarBuild = require("./SkyCarBuild")
local SkyCarSpots = require("./SkyCarSpots")

type Pad = SkyCarTypes.Pad
type Pose = SkyCarTypes.Pose
type Vec = SkyCarTypes.Vec

export type Car = {
	id: string,
	model: Model,
	root: BasePart,
	seats: { Seat },
	rideAts: { Attachment },
	home: Pad,
	prompts: { ProximityPrompt },
	reach: number,
	machine: SkyCarMachine.Car,
	rest: Pad,
	restLook: Vec,
	plan: SkyCarPath.Plan?,
	to: Pad?,
	start: number,
	startCleared: boolean,
	levels: SkyCarPose.Levels,
	look: SkyCarPose.Look,
	hover: number,
	near: boolean,
	playerNear: boolean,
	held: boolean,
	locked: boolean,
	countdownEnds: number?,
	occupants: { [number]: Humanoid },
	satAt: { [number]: number? },
	riders: { [Player]: SkyCarRide.Rider },
	promptDest: string?,
}

export type State = {
	bays: SkyCarPads.Bays,
	cars: { Car },
	byId: { [string]: Car },
	res: SkyCarPads.Reservations,
	players: { Player },
}

local C = Kit.SkyCar
local ROLE = SkyCarNames.Role

local SkyCarCar = {}

function SkyCarCar.new(built: SkyCarBuild.Built, home: Pad, now: number, arriving: boolean?): Car
	local machine = if arriving == true
		then SkyCarMachine.returning(built.model.Name, home.bay, home.id, C)
		else SkyCarMachine.new(built.model.Name, home.bay, home.id, C)
	local look: SkyCarPose.Look = {
		state = machine.state,
		motion = nil,
		seated = {},
		near = false,
		axes = {},
		ranges = {},
		now = now,
	}
	local levels = SkyCarPose.settled(look, C)
	return {
		id = built.model.Name,
		model = built.model,
		root = built.root,
		seats = built.seats,
		rideAts = built.rideAts,
		home = home,
		prompts = {},
		reach = C.PromptDistance,
		machine = machine,
		rest = home,
		restLook = home.out,
		plan = nil,
		to = nil,
		start = now,
		startCleared = false,
		levels = levels,
		look = look,
		hover = levels.hover,
		near = false,
		playerNear = false,
		held = false,
		locked = false,
		countdownEnds = nil,
		occupants = {},
		satAt = look.seated,
		riders = {},
		promptDest = nil,
	}
end

function SkyCarCar.riders(car: Car): number
	local n = 0
	-- The seat may already have changed before its Occupant signal is delivered.
	for _, seat in car.seats do
		if seat.Occupant ~= nil then
			n += 1
		end
	end
	return n
end

function SkyCarCar.atArrival(car: Car): boolean
	return car.machine.bay ~= car.machine.homeBay
end

function SkyCarCar.dests(state: State, car: Car): { SkyCarRide.Dest }
	local out: { SkyCarRide.Dest } = {}
	local m = car.machine
	for _, key in SkyCarPads.destinations(state.bays, m.bay, m.homeBay, SkyCarCar.atArrival(car)) do
		table.insert(out, { key = key, name = state.bays[key].name })
	end
	return out
end

function SkyCarCar.pad(state: State, car: Car, ref: SkyCarMachine.PadRef): Pad
	if ref.role == ROLE.Arrival then
		return assert(SkyCarPads.arrival(state.bays, ref.bay), "SkyCarCar: no Arrival pad at a bay the machine named")
	end
	return car.home
end

function SkyCarCar.frame(pose: Pose): CFrame
	return CFrame.new(SkyCarSpots.matrix(pose))
end

function SkyCarCar.restFrame(pad: Pad, hover: number, look: Vec): CFrame
	return SkyCarCar.frame(SkyCarSpots.rest(pad, hover, look))
end

function SkyCarCar.padFrame(pad: Pad): CFrame
	return SkyCarCar.restFrame(pad, 0, pad.out)
end

function SkyCarCar.lookOf(cf: CFrame): Vec
	local look = cf.LookVector
	return SkyCarVec.new(look.X, look.Y, look.Z)
end

function SkyCarCar.seatAt(car: Car, humanoid: Humanoid): number?
	for i, h in car.occupants do
		if h == humanoid then
			return i
		end
	end
	return nil
end

function SkyCarCar.nearestRideAt(car: Car, at: Vector3): Attachment
	local points: { Vec } = {}
	for i, rideAt in car.rideAts do
		local p = rideAt.WorldPosition
		points[i] = SkyCarVec.new(p.X, p.Y, p.Z)
	end
	local i = assert(SkyCarSpots.nearest(points, SkyCarVec.new(at.X, at.Y, at.Z)), "SkyCarCar: a car with no RideAt")
	return car.rideAts[i]
end

function SkyCarCar.guardSeats(car: Car)
	local closed = car.locked or car.held
	for _, seat in car.seats do
		local occupant: Humanoid? = seat.Occupant
		local disabled = closed and occupant == nil
		if seat.Disabled ~= disabled then
			seat.Disabled = disabled
		end
	end
end

return table.freeze(SkyCarCar)
