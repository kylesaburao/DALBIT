--!strict
-- The player cars' shared state on the server (brief 69; docs/ops/architecture.md P6): the registry SkyCarPilots keeps
-- and each player car's record, made once by SkyCarPilotServer and handed to its parts. Each field names its one writer.
--   SkyCarPilotCars.new(folder, template) -> State
--   SkyCarPilotCars.add(state, id, owner, built) -> PilotCar   a record for a built car, its Owner and Tail attributes written
--   SkyCarPilotCars.passengers(car) -> number   the players aboard besides the pilot (SkyCarPilots' "riders")
--   SkyCarPilotCars.aboard(car) -> { Humanoid }   everyone seated, pilot included
--   SkyCarPilotCars.of(state, model) -> PilotCar?   the record of a car Model
-- State's fields: reg (SkyCarPilots' registry; SkyCarPilots alone changes it, through SkyCarPilotServer's fire), cars
-- (by registry number; SkyCarPilotServer adds and drops), folder (the sky cars' Workspace folder), template (the car's
-- template) and size (its extents, for the open-spot test), set once.
-- PilotCar's fields and their writer: id, owner, model, root, seats, rideAts, built (set once at add); clean (the car's
-- connections' and prompts' cleanup, SkyCarPilotSeats.attach's), prompts (FLY and RIDE, SkyCarPilotSeats), occupants
-- (by seat index), pilotSeat (the seat its pilot last took) and pilot (the pilot's Humanoid while seated at the
-- controls), motion and restPosition (pilot tenure and last stopped position, Board initializes and Server samples), all SkyCarPilotSeats'; recovery (one operation, SkyCarRecovery), seating (pilot seat attempt, Board); flight and restLook (SkyCarPilotFlights).
-- Glue: the parts' one shared context, made by SkyCarPilotServer (its functions' writer) and read by SkyCarPilotApply
-- and SkyCarPilotBoard: state, fleet (SkyCarFleet's), probe (SkyCarPilotProbe's), now (the server clock), fire (one event
-- driven through SkyCarPilotEffects, its effects applied, then each owner marked dirty sent their Section; the first
-- event's refusal back), dirty (owners whose Section changed: SkyCarPilotApply marks them), failed (a Failed reply),
-- spots (the summon spot found before Summon fires, by owner: SkyCarPilotServer writes it, SkyCarPilotApply takes it),
-- access (a player's SkyCarPilotRules.Access), bump (a goal's stat bumped for a UserId), attach (SkyCarPilotBoard's: a
-- player car's prompts and seats), fleetFly (SkyCarPilotBoard's: a fleet car's FLY prompts) and fleetPrompts (each
-- fleet car's FLY prompts and their cleanup, by its id: SkyCarPilotBoard's) and replacing (the fleet replacements until
-- they land, items 6 and 68: SkyCarPilotApply adds each Replace; SkyCarPilotServer's tick calls SkyCarFleet.replace
-- once its approach is clear, sets car and its airborne corridor cache, pauses and resumes its flight and drops it once landed or gone).
-- Types: State, PilotCar, Flight, Spot, Replacing, Glue.
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotCars. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotCars.luau.
local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarPath = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local SkyCarPilotNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames")
local SkyCarPilots = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilots")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarPilotRules = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotRules")
local SkyCarBuild = require("./SkyCarBuild")
local SkyCarCar = require("./SkyCarCar")
local SkyCarFleet = require("./SkyCarFleet")
local SkyCarPilotCheck = require("./SkyCarPilotCheck")
local SkyCarPilotPlace = require("./SkyCarPilotPlace")
local SkyCarPilotProbe = require("./SkyCarPilotProbe")

type Vec = SkyCarTypes.Vec
type Pad = SkyCarTypes.Pad

-- a scripted flight (a drop-in, a set-down, a sink, a fly-off): its plan from Start, the pad it ends on and what follows
export type Flight = {
	plan: SkyCarPath.Plan,
	start: number,
	to: Pad,
	done: () -> (),
	clear: ((Vector3, number) -> boolean)?,
}
export type Recovery = {
	dismiss: boolean,
	points: { Vec },
	index: number,
	releasing: { [Humanoid]: boolean },
	confirmed: { [Humanoid]: boolean },
	unresolved: { [Humanoid]: Model },
}
export type PilotCar = {
	id: number,
	owner: number,
	built: SkyCarBuild.Built,
	model: Model,
	root: BasePart,
	seats: { Seat },
	rideAts: { Attachment },
	clean: () -> (),
	prompts: { ProximityPrompt },
	occupants: { [number]: Humanoid },
	pilotSeat: number?,
	pilot: Humanoid?,
	motion: SkyCarPilotCheck.Motion?,
	restPosition: Vector3,
	recovery: Recovery?,
	seating: {}?,
	flight: Flight?,
	restLook: Vec,
}
-- where a summoned car settles: the ground point under its centre and the flat way out from the player
export type Spot = { ground: Vector3, away: Vector3 }
export type FleetPrompts = { clean: () -> (), prompts: { ProximityPrompt } }
-- a fleet replacement for a Home pad: the pad's bay and id (SkyCarPilots' Replace), the pad, the flight in to it
-- (SkyCarPilotPlace.approach) and its whole corridor (SkyCarPilotPlace.corridor), and the new fleet car once it flies
-- (nil while it waits to start)
export type Replacing = {
	bay: string,
	pad: string,
	home: SkyCarTypes.Pad,
	plan: SkyCarPath.Plan,
	path: { Vec },
	cache: SkyCarPilotPlace.CorridorCache?,
	car: SkyCarCar.Car?,
}
export type State = {
	reg: SkyCarPilots.Registry,
	cars: { [number]: PilotCar },
	folder: Instance,
	template: Model,
	size: Vector3,
}

export type Glue = {
	state: State,
	fleet: SkyCarFleet.Fleet,
	probe: SkyCarPilotProbe.Probe,
	now: () -> number,
	fire: (event: SkyCarPilots.PilotEvent, ctx: SkyCarPilots.Ctx) -> string?,
	dirty: { [number]: boolean },
	failed: (player: Player, what: string, reason: SkyCarPilotNames.Reason) -> (),
	spots: { [number]: Spot },
	access: (player: Player) -> SkyCarPilotRules.Access,
	bump: (userId: number, stat: string) -> (),
	attach: (car: PilotCar) -> (),
	fleetFly: (fleetCar: SkyCarCar.Car) -> (),
	fleetPrompts: { [string]: FleetPrompts },
	replacing: { Replacing },
}

local SkyCarPilotCars = {}

function SkyCarPilotCars.new(folder: Instance, template: Model): State
	return {
		reg = SkyCarPilots.new(Kit.SkyCar),
		cars = {},
		folder = folder,
		template = template,
		size = template:GetExtentsSize(),
	}
end

local function noop() end

function SkyCarPilotCars.add(state: State, id: number, owner: number, built: SkyCarBuild.Built): PilotCar
	local look = built.root.CFrame.LookVector
	local car: PilotCar = {
		id = id,
		owner = owner,
		built = built,
		model = built.model,
		root = built.root,
		seats = built.seats,
		rideAts = built.rideAts,
		clean = noop,
		prompts = {},
		occupants = {},
		pilotSeat = nil,
		pilot = nil,
		motion = nil,
		restPosition = built.root.Position,
		recovery = nil,
		seating = nil,
		flight = nil,
		restLook = SkyCarVec.new(look.X, 0, look.Z),
	}
	built.model:SetAttribute(SkyCarPilotNames.Attr.Owner, owner)
	-- no pilot yet: the tail at the last end (SkyCarPilotBoard writes the pilot's own on sitting)
	built.model:SetAttribute(SkyCarPilotNames.Attr.Tail, SkyCarNames.thrusterEnd(#SkyCarNames.Part.Cruise))
	state.cars[id] = car
	return car
end

function SkyCarPilotCars.aboard(car: PilotCar): { Humanoid }
	local list: { Humanoid } = {}
	for _, h in car.occupants do
		table.insert(list, h)
	end
	return list
end

function SkyCarPilotCars.passengers(car: PilotCar): number
	local n = 0
	for _, h in car.occupants do
		if h ~= car.pilot then
			n += 1
		end
	end
	return n
end

function SkyCarPilotCars.of(state: State, model: Instance): PilotCar?
	for _, car in state.cars do
		if car.model == model then
			return car
		end
	end
	return nil
end

return table.freeze(SkyCarPilotCars)
