--!strict
-- The sky car's NPC trips (brief 68 answers 12, 19 and 39; docs/detail-notes/68/proposals.md (b), the API Life drives,
-- shaped like the Lifts contract): a ticket per party, on the same SkyCarMachine as players' trips (Ride with instant:
-- no countdown, the same path, Landed, then home empty).
--   SkyCarTrips.ready(fromBay, toBay) -> boolean   both bays built and a car free at fromBay
--   SkyCarTrips.book(fromBay, toBay, size) -> Trip?
--       holds a free car at fromBay and its first size seats (in SkyCarNames.Part.Seats' order, the boarding order); nil
--       when none is free or size is not a whole number from 1 to Kit.SkyCar.Seats. A free car is one of fromBay's own,
--       Docked at home, held by no trip, with no seat taken and no player within Kit.SkyCar.BoardReach: players always
--       come first. A held car counts as near (it sinks for boarding) and offers players no seat (its prompts hide) until
--       its trip is Done
--   SkyCarTrips.seat(trip, humanoid, index) -> boolean
--       sits the guest in its held seat while the trip is Waiting (the NPC's Seated state enabled for the sit, as
--       NpcBody.sitDown does, and the seat enabled: a held car's free seats are Disabled); false when the seat is another's or the trip has gone
--   SkyCarTrips.go(trip)          the car rides to toBay at once (SkyCarMachine's Ride with instant). Its flight starts
--                                 once the parked car has settled at HoverLow (SkyCarFleet: at most Kit.SkyCar.SinkTime
--                                 after it began sinking), so it never lifts off from HoverHigh
--   SkyCarTrips.unseat(trip, humanoid) -> CFrame?
--       after Landed: the guest freed from its seat and stood at its exit point (DalbitLifts' LiftBodies.place), its
--       Seated state disabled again; the exit point, or nil when the guest is not in one of the trip's seats
--   SkyCarTrips.finish(trip)      the party is off: guests still seated are set out at their board points (before go)
--                                 or their exit points (after it); the hold ends; the car rests and dwells, then flies
--                                 home empty
--   SkyCarTrips.bind(fleet)       SkyCar.server's one call once the fleet runs; before it (or with the sky car off)
--                                 ready is false and book nil, silently and with no yield
-- Trip (proposals.md (b)): id, fromBay, toBay, seats (held, one per guest), boardPoints (by the car's side on the deck,
-- facing each seat: SkyCarSpots.boardPoint, Kit.SkyCar.BoardOut), exitPoints (SkyCarPads.exitPoints by toBay's Arrival
-- pad, facing the lobby), state ("Waiting", "Boarding", "Flying", "Landed", "Done") and Changed (fires on every state
-- change). The state follows the car: Boarding from go until it flies, Flying, Landed; Done at finish, or when the car
-- leaves for home with the trip not finished.
-- State: the bound fleet and each open trip's car and Changed event, SkyCarTrips' own (SkyCar.server binds the fleet).
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarTrips. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarTrips.luau.
local ServerScriptService = game:GetService("ServerScriptService")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarPads = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPads")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarCar = require("./SkyCarCar")
local SkyCarFleet = require("./SkyCarFleet")
local SkyCarSpots = require("./SkyCarSpots")
local LiftBodies = require(ServerScriptService.DalbitLifts.LiftBodies)

type Car = SkyCarCar.Car
type Fleet = SkyCarFleet.Fleet

export type TripState = "Waiting" | "Boarding" | "Flying" | "Landed" | "Done"
export type Trip = {
	id: number,
	fromBay: string,
	toBay: string,
	seats: { Seat },
	boardPoints: { CFrame },
	exitPoints: { CFrame },
	state: TripState,
	Changed: RBXScriptSignal,
}

local C = Kit.SkyCar
local CAR, EVENT = SkyCarNames.State, SkyCarNames.Event
local MODULE = "DalbitSkyCar.SkyCarTrips: "
local TripStates = table.freeze({
	Waiting = "Waiting" :: TripState,
	Boarding = "Boarding" :: TripState,
	Flying = "Flying" :: TripState,
	Landed = "Landed" :: TripState,
	Done = "Done" :: TripState,
})

local say = SayOnce.new(warn)

type Open = { car: Car, changed: BindableEvent }

local bound: Fleet? = nil
local open: { [Trip]: Open } = {}
local lastId = 0

local SkyCarTrips = {}
SkyCarTrips.State = TripStates

local function setState(trip: Trip, to: TripState)
	local o = open[trip]
	if trip.state == to or o == nil then
		return
	end
	trip.state = to
	o.changed:Fire(to)
	if to == TripStates.Done then
		open[trip] = nil
		local fleet = bound
		if fleet ~= nil then
			fleet.hold(o.car, false)
		end
		-- deferred, so the Done just fired reaches its handlers first
		task.defer(o.changed.Destroy, o.changed)
	end
end

-- a trip's state from its car's: Boarding until it flies, then Flying and Landed; leaving for home ends it
local function follow(car: Car)
	for trip, o in table.clone(open) do
		if o.car ~= car or trip.state == TripStates.Waiting then
			continue
		end
		local s = car.machine.state
		if s == CAR.Flying and trip.state == TripStates.Boarding then
			setState(trip, TripStates.Flying)
		elseif s == CAR.Landed and trip.state == TripStates.Flying then
			setState(trip, TripStates.Landed)
		elseif s == CAR.Returning or s == CAR.Docked then
			setState(trip, TripStates.Done)
		end
	end
end

function SkyCarTrips.bind(fleet: Fleet)
	bound = fleet
	fleet.watch(follow)
end

local function freeCar(fleet: Fleet, bay: string): Car?
	for _, car in fleet.state.cars do
		local m = car.machine
		local free = m.homeBay == bay and m.bay == bay and m.state == CAR.Docked
		if free and not car.held and not car.playerNear and SkyCarCar.riders(car) == 0 then
			return car
		end
	end
	return nil
end

function SkyCarTrips.ready(fromBay: string, toBay: string): boolean
	local fleet = bound
	if fleet == nil or fromBay == toBay then
		return false
	end
	local bays = fleet.state.bays
	return bays[fromBay] ~= nil and bays[toBay] ~= nil and freeCar(fleet, fromBay) ~= nil
end

local function vec(v: Vector3): SkyCarTypes.Vec
	return SkyCarVec.new(v.X, v.Y, v.Z)
end

function SkyCarTrips.book(fromBay: string, toBay: string, size: number): Trip?
	local fleet = bound
	if fleet == nil or not SkyCarTrips.ready(fromBay, toBay) then
		return nil
	end
	if size < 1 or size > C.Seats or size ~= math.floor(size) then
		say(MODULE .. "size", MODULE .. "a booking's size is not a whole number from 1 to the seats; refused")
		return nil
	end
	local car = freeCar(fleet, fromBay) :: Car
	local arrival = SkyCarPads.arrival(fleet.state.bays, toBay) :: SkyCarTypes.Pad
	local exits = SkyCarPads.exitPoints(arrival, size, C)
	local right = vec(car.root.CFrame.RightVector)
	local seats, boardPoints, exitPoints = {}, {}, {}
	for i = 1, size do
		local seat = car.seats[i]
		seats[i] = seat
		local point =
			SkyCarSpots.boardPoint(vec(seat.Position), vec(car.root.Position), right, C.BoardOut, car.rest.pos.y)
		boardPoints[i] = SkyCarCar.frame(point)
		exitPoints[i] = SkyCarCar.frame(exits[i])
	end
	lastId += 1
	local changed = Instance.new("BindableEvent")
	local trip: Trip = {
		id = lastId,
		fromBay = fromBay,
		toBay = toBay,
		seats = seats,
		boardPoints = boardPoints,
		exitPoints = exitPoints,
		state = TripStates.Waiting,
		Changed = changed.Event,
	}
	open[trip] = { car = car, changed = changed }
	fleet.hold(car, true)
	return trip
end

function SkyCarTrips.seat(trip: Trip, humanoid: Humanoid, index: number): boolean
	local seat: Seat? = trip.seats[index]
	if open[trip] == nil or trip.state ~= TripStates.Waiting or seat == nil then
		return false
	end
	local occupant: Humanoid? = seat.Occupant
	if occupant ~= nil and occupant ~= humanoid then
		return false
	end
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
	seat.Disabled = false
	seat:Sit(humanoid)
	return true
end

function SkyCarTrips.go(trip: Trip)
	local o, fleet = open[trip], bound
	if o == nil or fleet == nil or trip.state ~= TripStates.Waiting then
		say(MODULE .. "go", MODULE .. "go on a trip that is not Waiting; ignored")
		return
	end
	setState(trip, TripStates.Boarding)
	local ok, refusal = fleet.fire(o.car, EVENT.Ride, trip.toBay, true)
	if not ok then
		say(MODULE .. tostring(refusal), MODULE .. "a trip's ride was refused: " .. tostring(refusal))
		setState(trip, TripStates.Done)
	end
end

-- the guest out of its seat and stood at cf, its Seated state off again
local function standAt(humanoid: Humanoid, cf: CFrame)
	local model = humanoid.Parent
	if model ~= nil and model:IsA("Model") then
		LiftBodies.place(model, cf)
	end
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
end

function SkyCarTrips.unseat(trip: Trip, humanoid: Humanoid): CFrame?
	if trip.state ~= TripStates.Landed then
		return nil
	end
	for i, seat in trip.seats do
		if seat.Occupant == humanoid then
			standAt(humanoid, trip.exitPoints[i])
			return trip.exitPoints[i]
		end
	end
	return nil
end

function SkyCarTrips.finish(trip: Trip)
	if open[trip] == nil then
		return
	end
	local points = if trip.state == TripStates.Waiting then trip.boardPoints else trip.exitPoints
	for i, seat in trip.seats do
		local occupant: Humanoid? = seat.Occupant
		if occupant ~= nil then
			standAt(occupant, points[i])
		end
	end
	setState(trip, TripStates.Done)
end

return table.freeze(SkyCarTrips)
