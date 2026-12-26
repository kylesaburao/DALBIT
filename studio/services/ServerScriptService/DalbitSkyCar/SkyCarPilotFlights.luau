--!strict
-- A player car's pose on the server when no pilot flies it (brief 69 items 9, 11, 23, 27 and 31): resting where it was
-- left, and its scripted flights (the summoned car's drop-in, a set-down, a sink, the fly-off), each a SkyCarPath
-- flight written in the attributes every client already poses a fleet flight from (SkyCarMotion: State Flying or
-- Returning with From, To, FromClimb, ToClimb, Start and RestAt), so no client needs a pose of its own. The server
-- pivots the anchored car to the same pose each tick, so seated riders sit where clients draw it.
--   SkyCarPilotFlights.fly(car, from, to, state, seconds, now, done, verticalOnly?)
--       a flight from pad from to pad to, lasting seconds (Kit.SkyCar.Pilot.DropTime, SetDownTime or FlyOffTime, planned
--       through SkyCarPilotPlace.moveConfig; the fleet's FlightTime is not used), starting now, in state
--       (SkyCarNames.State.Flying with riders aboard, Returning for an empty fly-off): RestAt the start (from's touchdown
--       point facing car.restLook), then From, To, their climbs, FlightTime (seconds, so a client plans the same
--       flight), VerticalOnly (sink or set-down) and Start, then State. done runs once at its end, after the car rests on to (rest). A plan SkyCarPath
--       refuses is warned and the car rests on to at once
--   SkyCarPilotFlights.recover(car, plan, now, clear)   publish the exact preflight plan.
--       Check each step again before moving, holding on a changed obstruction.
--   SkyCarPilotFlights.tick(car, now)   a flight under way pivoted to SkyCarPath.pose; its end rests it and runs done
--   SkyCarPilotFlights.rest(car, pad, look)   the car resting on pad facing look: RestAt, State Landed (hover 0), pivoted
--   SkyCarPilotFlights.heldFrame(car)    level pose the hold will use
--   SkyCarPilotFlights.hold(car)
--       SkyCarMotion's contract for a car its pilot leaves: RestAt and the resting State written for the pose the car is
--       in (Root's position, facing Root's flat look), then SkyCarBuild.setMode Anchored (which clears the pilot), then
--       the car pivoted level there. A car already anchored only has its rest written
--   SkyCarPilotFlights.here(car, climb) -> Pad   the car's own spot as a pad, facing car.restLook, with that climb (a
--                                       set-down's Kit.SkyCar.HoverLow, no lift; a fly-off's Kit.SkyCar.Climb)
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotFlights. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotFlights.luau.
local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarPath = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarBuild = require("./SkyCarBuild")
local SkyCarCar = require("./SkyCarCar")
local SkyCarPilotCars = require("./SkyCarPilotCars")
local SkyCarPilotPlace = require("./SkyCarPilotPlace")

type PilotCar = SkyCarPilotCars.PilotCar
type Pad = SkyCarTypes.Pad
type Vec = SkyCarTypes.Vec
type CarState = SkyCarTypes.CarState

local C = Kit.SkyCar
local ATTR, STATE = SkyCarNames.Attr, SkyCarNames.State
local MODULE = "DalbitSkyCar.SkyCarPilotFlights: "

local say = SayOnce.new(warn)

local SkyCarPilotFlights = {}

local function flatLook(cf: CFrame, fallback: Vec): Vec
	local look = SkyCarVec.unit(SkyCarVec.new(cf.LookVector.X, 0, cf.LookVector.Z))
	return if look ~= nil then look else fallback
end

function SkyCarPilotFlights.rest(car: PilotCar, pad: Pad, look: Vec)
	car.restLook = look
	local frame = SkyCarCar.restFrame(pad, 0, look)
	car.model:SetAttribute(ATTR.RestAt, frame)
	car.model:SetAttribute(ATTR.State, STATE.Landed)
	car.model:PivotTo(frame)
end

function SkyCarPilotFlights.here(car: PilotCar, climb: number): Pad
	local p = car.root.Position
	local pad = SkyCarPilotPlace.spotPad(SkyCarVec.new(p.X, p.Y, p.Z), car.restLook, C)
	pad.climb = climb
	return pad
end

function SkyCarPilotFlights.heldFrame(car: PilotCar): CFrame
	local look = flatLook(car.root.CFrame, car.restLook)
	return SkyCarCar.restFrame(SkyCarPilotFlights.here(car, C.HoverLow), 0, look)
end

function SkyCarPilotFlights.hold(car: PilotCar)
	local frame = SkyCarPilotFlights.heldFrame(car)
	car.restLook = SkyCarCar.lookOf(frame)
	car.model:SetAttribute(ATTR.RestAt, frame)
	car.model:SetAttribute(ATTR.State, STATE.Landed)
	if not car.root.Anchored then
		SkyCarBuild.setMode(car.built, SkyCarBuild.Mode.Anchored)
	end
	car.model:PivotTo(frame)
end

local function launch(
	car: PilotCar,
	plan: SkyCarPath.Plan,
	state: CarState,
	now: number,
	done: () -> (),
	verticalOnly: boolean?
)
	local from, to, seconds = plan.from, plan.to, SkyCarPath.duration(plan)
	local model = car.model
	model:SetAttribute(ATTR.RestAt, SkyCarCar.restFrame(from, 0, car.restLook))
	model:SetAttribute(ATTR.From, SkyCarCar.padFrame(from))
	model:SetAttribute(ATTR.To, SkyCarCar.padFrame(to))
	model:SetAttribute(ATTR.FromClimb, from.climb)
	model:SetAttribute(ATTR.ToClimb, to.climb)
	model:SetAttribute(ATTR.FlightTime, seconds)
	model:SetAttribute(ATTR.VerticalOnly, verticalOnly == true)
	model:SetAttribute(ATTR.Start, now)
	model:SetAttribute(ATTR.State, state)
	car.flight = { plan = plan, start = now, to = to, done = done }
end

function SkyCarPilotFlights.fly(
	car: PilotCar,
	from: Pad,
	to: Pad,
	state: CarState,
	seconds: number,
	now: number,
	done: () -> (),
	verticalOnly: boolean?
)
	local ok, plan =
		pcall(SkyCarPath.plan, from, to, SkyCarPilotPlace.moveConfig(C, seconds), car.restLook, verticalOnly)
	if not ok then
		say(tostring(plan), MODULE .. "car " .. car.id .. ": a flight SkyCarPath refuses (" .. tostring(plan) .. ")")
		SkyCarPilotFlights.rest(car, to, car.restLook)
		done()
		return
	end
	launch(car, plan, state, now, done, verticalOnly)
end

function SkyCarPilotFlights.recover(
	car: PilotCar,
	plan: SkyCarPath.Plan,
	now: number,
	vertical: boolean,
	clear: (Vector3, number) -> boolean
)
	launch(car, plan, STATE.Flying, now, function() end, vertical)
	local flight = car.flight
	if flight ~= nil then
		flight.clear = clear
	end
end

function SkyCarPilotFlights.tick(car: PilotCar, now: number)
	local flight = car.flight
	if flight == nil then
		return
	end
	local since = now - flight.start
	local clear = flight.clear
	if clear ~= nil then
		local p = SkyCarPath.pose(flight.plan, since).pos
		if not clear(Vector3.new(p.x, p.y, p.z), since) then
			car.flight = nil
			SkyCarPilotFlights.hold(car)
			return
		end
	end
	if since >= SkyCarPath.duration(flight.plan) then
		car.flight = nil
		local to = flight.to
		if clear ~= nil then
			to = table.clone(to)
			to.pos = flight.plan.landTo
		end
		SkyCarPilotFlights.rest(car, to, SkyCarPath.restLook(flight.plan))
		flight.done()
	else
		car.model:PivotTo(SkyCarCar.frame((SkyCarPath.pose(flight.plan, since))))
	end
end

return table.freeze(SkyCarPilotFlights)
