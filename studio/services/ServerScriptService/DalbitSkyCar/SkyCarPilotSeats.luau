--!strict
-- The player cars' seats and prompts on the server (brief 69 items 13, 18, 29 and 35): the FLY and RIDE prompts, the
-- seats' occupancy and the one seating rule. Thin glue: SkyCarPilotServer decides who sits where; this module makes the
-- prompts, reports each seat's change and seats whom it is told to.
--   SkyCarPilotSeats.attach(car, on)   a player car's FLY and RIDE prompts on each boarding point (SkyCarPilotNames.Prompt;
--                                       on.fly(player) and on.ride(player) on Triggered) and each seat's Occupant change
--                                       (on.seat(i, left, sat): the Humanoid that left seat i, the one now in it), every
--                                       connection and prompt in the car's own scope, cleaned by car.clean; the seats
--                                       guarded at once
--   SkyCarPilotSeats.fleet(fleetCar, onFly) -> (() -> (), { ProximityPrompt })
--                                       FLY prompts on a fleet car's boarding points, onFly(player) on Triggered; returns
--                                       the function that removes them and the prompts (for SkyCarPilotSeats.dock)
--   SkyCarPilotSeats.dock(prompts, docked)   a fleet car's FLY prompts enabled exactly while it is Docked
--   SkyCarPilotSeats.prompts(car, on)  a player car's prompts enabled (resting where it was left) or not (in a scripted
--                                       flight or leaving)
--   SkyCarPilotSeats.guard(car)        the one seating rule: every free seat of a player car is Disabled, so nobody sits
--                                       by touch; an occupied seat is never Disabled (that would eject its occupant)
--   SkyCarPilotSeats.sit(car, i, humanoid, valid?)   seats humanoid in seat i on purpose: freed from any seat first (Sit off, the
--                                       sit a frame later), the seat enabled just before Seat:Sit, while it is alive and the
--                                       seat is free and valid still permits boarding
-- The prompts: FLY a hold of Kit.SkyCar.Pilot.FlyHold on Kit.SkyCar.Pilot.FlyKey and FlyPad (apart from RIDE's key, so
-- both show), its text Kit.SkyCar.Pilot.Words.Fly; RIDE a press on the engine's key, Kit.SkyCar.Words.Ride; both reach
-- SkyCarSpots.reach over the car's seats and boarding points, as the fleet's RIDE does. Every client sees FLY; the
-- local SkyCarPilotLink hides it from a player who may not fly and stands its pill under RIDE's (item 68: the two share
-- each boarding point), and the server checks every press again. A fleet car's RIDE is the fleet's (SkyCarRiders),
-- destroyed by SkyCarFleet.release before a player car's own is made, so a car carries one RIDE per boarding point.
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotSeats. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotSeats.luau.
local RunService = game:GetService("RunService")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")
local SkyCarPilotNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarCar = require("./SkyCarCar")
local SkyCarPilotCars = require("./SkyCarPilotCars")
local SkyCarSpots = require("./SkyCarSpots")

type PilotCar = SkyCarPilotCars.PilotCar
type Vec = SkyCarTypes.Vec

export type On = {
	fly: (player: Player) -> (),
	ride: (player: Player) -> (),
	seat: (i: number, left: Humanoid?, sat: Humanoid?) -> (),
}

local C, P = Kit.SkyCar, Kit.SkyCar.Pilot
local PROMPT = SkyCarPilotNames.Prompt
local MODULE = "DalbitSkyCar.SkyCarPilotSeats: "
-- the Seat property whose change is a sit or a leave (the engine's name)
local OCCUPANT = "Occupant"

local say = SayOnce.new(warn)

local SkyCarPilotSeats = {}

local function keyCode(name: string): Enum.KeyCode?
	for _, code in Enum.KeyCode:GetEnumItems() do
		if code.Name == name then
			return code
		end
	end
	say(name, MODULE .. "no Enum.KeyCode " .. name .. "; FLY keeps the engine's key")
	return nil
end

local function vec(v: Vector3): Vec
	return SkyCarVec.new(v.X, v.Y, v.Z)
end

local function reach(seats: { Seat }, rideAts: { Attachment }): number
	local s, r = {}, {}
	for _, seat in seats do
		table.insert(s, vec(seat.Position))
	end
	for _, at in rideAts do
		table.insert(r, vec(at.WorldPosition))
	end
	return SkyCarSpots.reach(s, r, C.PromptDistance, C.PromptMargin)
end

local function prompt(at: Attachment, name: string, text: string, distance: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = text
	p.MaxActivationDistance = distance
	p.RequiresLineOfSight = false
	p.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	if name == PROMPT.Fly then
		p.HoldDuration = P.FlyHold
		local key, pad = keyCode(P.FlyKey), keyCode(P.FlyPad)
		if key ~= nil then
			p.KeyboardKeyCode = key
		end
		if pad ~= nil then
			p.GamepadKeyCode = pad
		end
	end
	p.Parent = at
	return p
end

function SkyCarPilotSeats.guard(car: PilotCar)
	for _, seat in car.seats do
		local free = seat.Occupant == nil
		if seat.Disabled ~= free then
			seat.Disabled = free
		end
	end
end

function SkyCarPilotSeats.prompts(car: PilotCar, on: boolean)
	for _, p in car.prompts do
		p.Enabled = on
	end
end

function SkyCarPilotSeats.attach(car: PilotCar, on: On)
	local scope = Scope.new()
	local distance = reach(car.seats, car.rideAts)
	for _, at in car.rideAts do
		local fly = scope:add(prompt(at, PROMPT.Fly, P.Words.Fly, distance))
		local ride = scope:add(prompt(at, PROMPT.Ride, C.Words.Ride, distance))
		table.insert(car.prompts, fly)
		table.insert(car.prompts, ride)
		scope:add(fly.Triggered:Connect(on.fly))
		scope:add(ride.Triggered:Connect(on.ride))
	end
	for i, seat in car.seats do
		scope:add(seat:GetPropertyChangedSignal(OCCUPANT):Connect(function()
			local left, sat = car.occupants[i], seat.Occupant
			if sat ~= nil then
				car.occupants[i] = sat
			else
				car.occupants[i] = nil
			end
			SkyCarPilotSeats.guard(car)
			on.seat(i, left, sat)
		end))
	end
	car.clean = function()
		table.clear(car.prompts)
		scope:clean()
	end
	SkyCarPilotSeats.guard(car)
end

function SkyCarPilotSeats.dock(prompts: { ProximityPrompt }, docked: boolean)
	for _, p in prompts do
		p.Enabled = docked
	end
end

function SkyCarPilotSeats.fleet(fleetCar: SkyCarCar.Car, onFly: (player: Player) -> ()): (() -> (), { ProximityPrompt })
	local scope = Scope.new()
	local list: { ProximityPrompt } = {}
	local distance = reach(fleetCar.seats, fleetCar.rideAts)
	for _, at in fleetCar.rideAts do
		local fly = scope:add(prompt(at, PROMPT.Fly, P.Words.Fly, distance))
		table.insert(list, fly)
		scope:add(fly.Triggered:Connect(onFly))
	end
	return function()
		scope:clean()
	end, list
end

local function alive(h: Humanoid): boolean
	return h.Parent ~= nil and h.Health > 0
end

function SkyCarPilotSeats.sit(car: PilotCar, i: number, humanoid: Humanoid, valid: (() -> boolean)?)
	local seat = car.seats[i]
	local function sit()
		if alive(humanoid) and seat.Occupant == nil and (valid == nil or valid()) then
			seat.Disabled = false
			seat:Sit(humanoid)
		end
	end
	if humanoid.SeatPart ~= nil then
		humanoid.Sit = false
		RunService.Heartbeat:Once(sit)
	else
		sit()
	end
end

return table.freeze(SkyCarPilotSeats)
