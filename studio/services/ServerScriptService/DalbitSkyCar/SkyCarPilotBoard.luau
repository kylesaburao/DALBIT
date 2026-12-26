--!strict
-- Boarding the player cars (brief 69 items 5-7, 11, 13, 18, 29 and 35): the FLY and RIDE presses, the pilot's seat,
-- each seat's change and the pilot's EXIT. Thin glue over SkyCarPilots (through glue.fire), SkyCarPilotRules and
-- SkyCarPilotPlace; SkyCarPilotSeats makes the prompts and seats whom it is told to.
--   SkyCarPilotBoard.attach(glue, car)       a player car's prompts and seats (SkyCarPilotSeats.attach), wired below
--   SkyCarPilotBoard.fleetFly(glue, fleetCar)   a fleet car's FLY prompts (SkyCarPilotSeats.fleet), shown while Docked
--   SkyCarPilotBoard.docked(glue, fleetCar)  its FLY prompts follow its state (SkyCarFleet.watch)
--   SkyCarPilotBoard.seatPilot(glue, car, player)   the SeatPilot effect: the free bench centre nearest the player
--                                            (SkyCarPilotPlace.pilotSeat, item 29) becomes car.pilotSeat and they are
--                                            sat in it; when they are not sat there after Kit.SkyCar.Pilot.SitWait, the
--                                            car counts as left (PilotLeft)
--   SkyCarPilotBoard.exit(glue, player)      the pilot's EXIT (item 18): after validating the car and exits, they are placed on a
--                                            supported spot; else Failed TooHigh
--   SkyCarPilotBoard.pilotCar(glue, player) -> PilotCar?   the car the player sits in at the controls
--   SkyCarPilotBoard.settle(glue, car)       the car's FLY and RIDE prompts by the one rule, SkyCarPilotCheck.promptsOn:
--                                            shown exactly while it has no scripted flight and its record is not Leaving
--                                            (or gone); SkyCarPilotApply settles after each effect that moves or sends
--                                            off a car, and the pilot taking the controls mid-sink settles here
-- The presses: FLY on a fleet car fires Take with the fleet car as SkyCarPilots reads it (Docked on its Home pad,
-- booked by an NPC trip as SkyCarTrips' hold marks it, everyone aboard counted) and on a player car Take of that car;
-- RIDE on a player car asks SkyCarPilotRules.canRide (stopped by the server's speed, the LOCK, the owner's friends by
-- SkyCarPilotProbe) and seats the player in the free seat nearest them that SkyCarPilotPlace.passengerSeat allows. A
-- refusal answers Failed with the prompt's name and its reason.
-- A seat's change, one rule for every way in or out:
--   - whoever leaves gets their mass back (SkyCarBuild.riderMass); the pilot leaving holds the car where it is while it
--     still flies under them (unanchored: SkyCarPilotFlights.hold, RestAt and State before the pilot clears; a car
--     already held, as a set-down holds it, is never held again, so its scripted flight goes on) and fires PilotLeft
--     while the car is Piloted, with high set when the car is not low (item 59: it sinks);
--     a passenger leaving up high (not low by the server's ray), alive, while nobody sets them out, is sat again in that
--     seat (item 18: the seats stay locked up high);
--   - whoever sits is made massless; the owner sitting in car.pilotSeat while the car is Piloted takes the controls
--     (SkyCarBuild.setMode Piloted, then setPilot; Outside cleared; Tail written, the end of the pilot's bench); anyone else sitting while a pilot flies refreshes
--     the pilot's network ownership (setPilot again);
--   - then Riders with the passengers aboard (the reserve runs only empty, item 11).
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotBoard. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotBoard.luau.
local Players = game:GetService("Players")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarPilotNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames")
local SkyCarPilotRules = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotRules")
local SkyCarPilots = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilots")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarBuild = require("./SkyCarBuild")
local SkyCarCar = require("./SkyCarCar")
local SkyCarPilotCars = require("./SkyCarPilotCars")
local SkyCarPilotCheck = require("./SkyCarPilotCheck")
local SkyCarPilotFlights = require("./SkyCarPilotFlights")
local SkyCarPilotPlace = require("./SkyCarPilotPlace")
local SkyCarPilotSeats = require("./SkyCarPilotSeats")
local SkyCarSpots = require("./SkyCarSpots")
local SkyCarRecovery = require("./SkyCarRecovery")

type Glue = SkyCarPilotCars.Glue
type PilotCar = SkyCarPilotCars.PilotCar
type Vec = SkyCarTypes.Vec

local C, P = Kit.SkyCar, Kit.SkyCar.Pilot
local EVENT, TARGET, CARSTATE = SkyCarPilots.Event, SkyCarPilots.Target, SkyCarPilots.State
local PROMPT, ATTR, REASON = SkyCarPilotNames.Prompt, SkyCarPilotNames.Attr, SkyCarPilotNames.Reason
local MODULE = "DalbitSkyCar.SkyCarPilotBoard: "
local CENTRES = SkyCarPilotPlace.centres(C.Seats, C.SeatsPerBench)

local say = SayOnce.new(warn)

local SkyCarPilotBoard = {}

local function vec(v: Vector3): Vec
	return SkyCarVec.new(v.X, v.Y, v.Z)
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	local found = if character ~= nil then character:FindFirstChildOfClass(SkyCarNames.Class.Humanoid) else nil
	if found == nil or not found:IsA(SkyCarNames.Class.Humanoid) then
		return nil
	end
	local h = found :: Humanoid
	return if h.Health > 0 then h else nil
end

local function alive(h: Humanoid): boolean
	return h.Parent ~= nil and h.Health > 0
end

local function taken(car: PilotCar): { [number]: boolean }
	local out: { [number]: boolean } = {}
	for i in car.occupants do
		out[i] = true
	end
	return out
end

local function seatSpots(car: PilotCar): { Vec }
	local out: { Vec } = {}
	for i, seat in car.seats do
		out[i] = vec(seat.Position)
	end
	return out
end

local function take(glue: Glue, player: Player, target: SkyCarPilots.Target)
	local refusal = glue.fire(EVENT.Take, { player = player.UserId, access = glue.access(player), target = target })
	if refusal ~= nil then
		glue.failed(player, PROMPT.Fly, SkyCarPilotCheck.reason(refusal))
	end
end

function SkyCarPilotBoard.fleetFly(glue: Glue, fleetCar: SkyCarCar.Car)
	local clean, prompts = SkyCarPilotSeats.fleet(fleetCar, function(player: Player)
		local m = fleetCar.machine
		take(glue, player, {
			kind = TARGET.Fleet,
			fleet = {
				id = fleetCar.id,
				bay = fleetCar.home.bay,
				pad = fleetCar.home.id,
				docked = m.state == SkyCarNames.State.Docked and m.bay == m.homeBay,
				booked = fleetCar.held,
				riders = SkyCarCar.riders(fleetCar),
			},
		})
	end)
	glue.fleetPrompts[fleetCar.id] = { clean = clean, prompts = prompts }
	SkyCarPilotBoard.docked(glue, fleetCar)
end

function SkyCarPilotBoard.docked(glue: Glue, fleetCar: SkyCarCar.Car)
	local entry = glue.fleetPrompts[fleetCar.id]
	if entry ~= nil then
		SkyCarPilotSeats.dock(entry.prompts, fleetCar.machine.state == SkyCarNames.State.Docked)
	end
end

local function ride(glue: Glue, car: PilotCar, player: Player)
	local record = SkyCarPilots.car(glue.state.reg, car.id)
	local h = humanoidOf(player)
	if record == nil or record.state == CARSTATE.Leaving or car.flight ~= nil or car.recovery ~= nil or h == nil then
		glue.failed(player, PROMPT.Ride, REASON.NoCar)
		return
	end
	if table.find(SkyCarPilotCars.aboard(car), h) ~= nil then
		return -- already aboard
	end
	local before = h.SeatPart
	local friends: { [number]: boolean } = {}
	if record.locked and player.UserId ~= car.owner then
		friends[player.UserId] = glue.probe.friends(player, car.owner)
	end
	local function eligible(): string?
		local root = h.RootPart
		local near = false
		if root ~= nil and glue.state.cars[car.id] == car then
			for _, prompt in car.prompts do
				local at = prompt.Parent
				if
					prompt.Enabled
					and at ~= nil
					and at:IsA("Attachment")
					and (at.WorldPosition - root.Position).Magnitude <= prompt.MaxActivationDistance
				then
					near = true
					break
				end
			end
		end
		local same = player.Parent == Players and humanoidOf(player) == h and glue.state.cars[car.id] == car
		if
			not SkyCarPilotCheck.boardable(
				record,
				SkyCarPilots.car(glue.state.reg, car.id),
				car.flight ~= nil or car.recovery ~= nil,
				same,
				near
			)
		then
			return SkyCarPilots.Refusal.NotDocked
		end
		return SkyCarPilotRules.canRide({
			passengers = SkyCarPilotCars.passengers(car),
			stopped = glue.probe.stopped(car.root),
			locked = record.locked,
			player = player.UserId,
			owner = car.owner,
			friends = friends,
		}, C)
	end
	if h.SeatPart ~= before then
		return
	end
	local refusal = eligible()
	local occupied = taken(car)
	local closed = table.clone(occupied)
	for i in car.seats do
		closed[i] = not SkyCarPilotPlace.passengerSeat(occupied, CENTRES, i)
	end
	local root = h.RootPart
	local i = if refusal == nil and root ~= nil
		then SkyCarSpots.nearestSeat(seatSpots(car), closed, vec(root.Position))
		else nil
	if refusal ~= nil or i == nil then
		glue.failed(player, PROMPT.Ride, SkyCarPilotCheck.reason(refusal or SkyCarPilotRules.Refusal.Full))
		return
	end
	SkyCarPilotSeats.sit(car, i, h, function()
		return h.SeatPart == nil and eligible() == nil and SkyCarPilotPlace.passengerSeat(taken(car), CENTRES, i)
	end)
end

function SkyCarPilotBoard.seatPilot(glue: Glue, car: PilotCar, player: Player)
	local token = {}
	car.seating = token
	local function current(): boolean
		return glue.state.cars[car.id] == car and car.seating == token and car.recovery == nil
	end
	local h = humanoidOf(player)
	local root = if h ~= nil then h.RootPart else nil
	local i = if root ~= nil
		then SkyCarPilotPlace.pilotSeat(seatSpots(car), taken(car), CENTRES, vec(root.Position))
		else nil
	if h ~= nil and i ~= nil then
		car.pilotSeat = i
		SkyCarPilotSeats.sit(car, i, h, function()
			return current() and humanoidOf(player) == h
		end)
	else
		say(car.id .. "seat", MODULE .. "car " .. car.id .. ": no pilot to seat or no free bench centre")
	end
	task.delay(P.SitWait, function()
		local record = SkyCarPilots.car(glue.state.reg, car.id)
		if current() and car.pilot == nil and record ~= nil and record.state == CARSTATE.Piloted then
			car.seating = nil
			glue.fire(EVENT.PilotLeft, {
				player = car.owner,
				car = car.id,
				riders = SkyCarPilotCars.passengers(car),
				high = SkyCarRecovery.safe(glue, car, nil) == nil,
			})
		end
	end)
end

local function pilotLeft(glue: Glue, car: PilotCar)
	car.seating = nil
	car.pilot = nil
	car.motion = nil
	if not car.root.Anchored then
		SkyCarPilotFlights.hold(car)
	end
	local record = SkyCarPilots.car(glue.state.reg, car.id)
	if record ~= nil and record.state == CARSTATE.Piloted then
		glue.fire(EVENT.PilotLeft, {
			player = car.owner,
			car = car.id,
			riders = SkyCarPilotCars.passengers(car),
			high = SkyCarRecovery.safe(glue, car, nil) == nil,
		})
	end
end

local function sat(glue: Glue, car: PilotCar, i: number, h: Humanoid)
	local character = h.Parent
	if character ~= nil and character:IsA(SkyCarNames.Class.Model) then
		SkyCarBuild.riderMass(character :: Model, true)
	end
	local player = if character ~= nil then Players:GetPlayerFromCharacter(character) else nil
	local record = SkyCarPilots.car(glue.state.reg, car.id)
	local piloted = record ~= nil and record.state == CARSTATE.Piloted
	local flying = car.pilot
	if player ~= nil and player.UserId == car.owner and i == car.pilotSeat and piloted and flying == nil then
		car.pilot = h
		car.motion = { moving = false, travelling = false }
		car.restPosition = car.root.Position
		car.flight = nil
		SkyCarPilotBoard.settle(glue, car)
		car.model:SetAttribute(ATTR.Outside, nil)
		car.model:SetAttribute(ATTR.Tail, SkyCarPilotPlace.tailEnd(i, C.SeatsPerBench))
		SkyCarBuild.setMode(car.built, SkyCarBuild.Mode.Piloted)
		SkyCarBuild.setPilot(car.built, player)
	elseif flying then
		SkyCarBuild.setPilot(car.built, Players:GetPlayerByUserId(car.owner))
	end
end

local function left(glue: Glue, car: PilotCar, i: number, h: Humanoid)
	local character = h.Parent
	if character ~= nil and character:IsA(SkyCarNames.Class.Model) then
		SkyCarBuild.riderMass(character :: Model, false)
	end
	local op = car.recovery
	if op ~= nil and (op.releasing[h] == true or op.confirmed[h] == true) then
		return
	end
	local owner = if h == car.pilot then Players:GetPlayerByUserId(car.owner) else nil
	local allowed = alive(h) and SkyCarRecovery.safe(glue, car, h) ~= nil
	if h == car.pilot and (not alive(h) or owner == nil or owner.Character ~= character or allowed) then
		pilotLeft(glue, car)
		return
	end
	if alive(h) and not allowed then
		if op ~= nil and character ~= nil and character:IsA("Model") then
			op.unresolved[h] = character
		end
		local player = if character ~= nil then Players:GetPlayerFromCharacter(character) else nil
		SkyCarPilotSeats.sit(car, i, h, function()
			return glue.state.cars[car.id] == car
				and SkyCarPilots.car(glue.state.reg, car.id) ~= nil
				and h.Parent == character
				and (player == nil or player.Character == character)
				and car.recovery == op
				and (op == nil or (op.releasing[h] ~= true and op.confirmed[h] ~= true))
				and h.SeatPart == nil
		end)
	end
end

function SkyCarPilotBoard.attach(glue: Glue, car: PilotCar)
	SkyCarPilotSeats.attach(car, {
		fly = function(player: Player)
			if car.recovery == nil and car.flight == nil and glue.state.cars[car.id] == car then
				take(glue, player, { kind = TARGET.Player, car = car.id })
			end
		end,
		ride = function(player: Player)
			ride(glue, car, player)
		end,
		seat = function(i: number, gone: Humanoid?, now: Humanoid?)
			if gone ~= nil then
				left(glue, car, i, gone)
			end
			if now ~= nil then
				sat(glue, car, i, now)
			end
			if SkyCarPilots.car(glue.state.reg, car.id) ~= nil then
				glue.fire(EVENT.Riders, { player = car.owner, car = car.id, riders = SkyCarPilotCars.passengers(car) })
			end
		end,
	})
end

function SkyCarPilotBoard.settle(glue: Glue, car: PilotCar)
	local record = SkyCarPilots.car(glue.state.reg, car.id)
	local leaving = record == nil or record.state == CARSTATE.Leaving
	SkyCarPilotSeats.prompts(car, SkyCarPilotCheck.promptsOn(car.flight ~= nil or car.recovery ~= nil, leaving))
end

function SkyCarPilotBoard.pilotCar(glue: Glue, player: Player): PilotCar?
	local h = humanoidOf(player)
	if h == nil then
		return nil
	end
	for _, car in glue.state.cars do
		if car.pilot == h then
			return car
		end
	end
	return nil
end

function SkyCarPilotBoard.exit(glue: Glue, player: Player)
	local car = SkyCarPilotBoard.pilotCar(glue, player)
	if car == nil then
		glue.failed(player, SkyCarPilotNames.Verb.Exit, REASON.NoCar)
		return
	end
	local pilot = car.pilot
	local refusal = SkyCarPilotRules.canExit(pilot ~= nil and SkyCarRecovery.exit(glue, car, pilot))
	if refusal ~= nil then
		glue.failed(player, SkyCarPilotNames.Verb.Exit, SkyCarPilotCheck.reason(refusal))
	end
end

return table.freeze(SkyCarPilotBoard)
