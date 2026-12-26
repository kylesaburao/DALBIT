--!strict
-- SkyCarPilots' effects applied in the world (brief 69 items 5-7, 9-11, 13, 23, 26, 27, 31 and 38), one at a time in the
-- order SkyCarPilotEffects.drive hands them over. Thin glue: the machine decided; this module only does it.
--   SkyCarPilotApply.apply(glue, effect) -> { Fire }?   one effect; the follow-up events it asks for (SetDownDone when a
--                                                       set-down has nobody to set down), else nil
-- Each effect:
--   Spawn          the owner's summon spot (glue.spots, found before Summon fired) gets a new car: cloned at the sky point
--                  over it (SkyCarPilotPlace.skyPad), its Owner, Plate and (from indoors, Arrive Outside) Outside
--                  attributes written, its prompts and seats attached, and a flight down onto the spot (items 9, 23); its
--                  prompts show once it rests there
--   Adopt          the fleet car leaves the fleet (SkyCarFleet.release) with its FLY prompts, takes the player car's
--                  name, Owner and Plate, rests where it stands (SkyCarPilotFlights.hold) and gets the player car's
--                  prompts and seats (items 5, 7)
--   Replace        held in glue.replacing with its Home pad (from the fleet's bays), the flight in to it
--                  (SkyCarPilotPlace.approach) and that flight's corridor (SkyCarPilotPlace.corridor) until no player car is on that flight's path; SkyCarPilotServer's tick
--                  then has SkyCarFleet.replace fly a new fleet car in to it, and it gets its FLY prompts (items 6 and
--                  68). A pad the fleet's bays do not name goes to SkyCarFleet.replace at once, which warns
--   SeatPilot      SkyCarPilotBoard.seatPilot (item 29)
--   SetLock        the car's Locked attribute (item 13)
--   SetDown        the car held where it is (its pilot cleared) and its prompts off; with nobody aboard, SetDownDone at
--                  once; low already, everyone set out by the doors at once; else a flight straight down to the surface
--                  under it, flat or not (item 31: "sinks to a safe drop"), everyone set out there, then SetDownDone
--                  (items 27, 31); its pilot, if seated, rides it as a rider (car.pilot cleared). No surface under it within
--                  Kit.SkyCar.Flight.HeightProbe: set out where it is, warned
--   FlyOff         a flight from where it rests (lifting Kit.SkyCar.Climb) to the sky point beyond it, then the car is
--                  destroyed and forgotten (items 10, 11, 31)
--   Sink           a pilot who dropped out up high: the car held where it is and flown straight down to the surface under
--                  it by the set-down's own descent (Kit.SkyCar.Pilot.SetDownTime), its riders aboard and its prompts back
--                  once it rests; no surface under it: it stays held, warned (item 59)
--   StartCooldown  the player's Section is pushed (item 26)
--   the goals      Kit.Profile.SkyCounters' stat bumped once for the pilot (items 38, 41, 58)
--   StartReserve, CancelReserve   nothing: the registry keeps the reserve and SkyCarPilotServer's tick asks it
-- The prompts: after every effect that starts, ends or drops a scripted flight or sends the car off, the car's FLY and
-- RIDE prompts are settled by the one rule (SkyCarPilotBoard.settle: SkyCarPilotCheck.promptsOn).
-- Times: a drop-in, a set-down or sink and a fly-off each last their own Kit.SkyCar.Pilot time (DropTime, SetDownTime,
-- FlyOffTime), planned through SkyCarPilotPlace.moveConfig. A move that starts low first sets out anyone standing in the
-- cabin (SkyCarCabin.clear on the car's exit spots, as the fleet does at departure).
-- Setting out: each rider is placed (DalbitLifts' LiftBodies.place: freed from the seat, then stood) on the car's exit
-- spots (SkyCarPilotPlace.exitSpots, Kit.SkyCar.Pilot.ExitOut past each boarding point) in turn; car.settingOut stays on,
-- so none is reseated.
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotApply. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau.
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarPilotNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames")
local SkyCarPilotRules = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotRules")
local SkyCarPilots = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilots")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarCabin = require("./SkyCarCabin")
local SkyCarBuild = require("./SkyCarBuild")
local SkyCarCar = require("./SkyCarCar")
local SkyCarPilotBoard = require("./SkyCarPilotBoard")
local SkyCarPilotCars = require("./SkyCarPilotCars")
local SkyCarPilotEffects = require("./SkyCarPilotEffects")
local SkyCarPilotFlights = require("./SkyCarPilotFlights")
local SkyCarPilotPlace = require("./SkyCarPilotPlace")
local LiftBodies = require(ServerScriptService.DalbitLifts.LiftBodies)

type Glue = SkyCarPilotCars.Glue
type PilotCar = SkyCarPilotCars.PilotCar
type Effect = SkyCarPilots.Effect
type Fire = SkyCarPilotEffects.Fire
type Vec = SkyCarTypes.Vec
type Pad = SkyCarTypes.Pad
type Pose = SkyCarTypes.Pose
type CarState = SkyCarTypes.CarState

local C, P, F = Kit.SkyCar, Kit.SkyCar.Pilot, Kit.SkyCar.Flight
local OUT, EVENT = SkyCarPilots.Out, SkyCarPilots.Event
local ATTR, STATE = SkyCarPilotNames.Attr, SkyCarNames.State
local MODULE = "DalbitSkyCar.SkyCarPilotApply: "

local say = SayOnce.new(warn)

local SkyCarPilotApply = {}

local function vec(v: Vector3): Vec
	return SkyCarVec.new(v.X, v.Y, v.Z)
end

local function done(car: PilotCar): { Fire }
	return { { event = EVENT.SetDownDone, ctx = { player = car.owner, car = car.id } } }
end

local function marked(glue: Glue, car: PilotCar, plate: SkyCarPilotRules.Plate)
	car.model.Name = P.CarName .. tostring(car.id)
	car.model:SetAttribute(ATTR.Plate, SkyCarPilotRules.plateWord(plate, C))
	glue.dirty[car.owner] = true
end

local function spawn(
	glue: Glue,
	e: { car: number, owner: number, plate: SkyCarPilotRules.Plate, at: SkyCarPilots.Arrive }
): { Fire }?
	local spot = glue.spots[e.owner]
	glue.spots[e.owner] = nil
	if spot == nil then
		say(OUT.Spawn, MODULE .. "a summon came with no spot found; the car is sent off")
		return { { event = EVENT.SendAway, ctx = { player = e.owner, car = e.car } } }
	end
	local ground, away = vec(spot.ground), vec(spot.away)
	local sky = SkyCarPilotPlace.skyPad(ground, away, C)
	local state = glue.state
	local built = SkyCarBuild.car(state.folder, P.CarName .. tostring(e.car), state.template, SkyCarCar.padFrame(sky))
	local car = SkyCarPilotCars.add(state, e.car, e.owner, built)
	marked(glue, car, e.plate)
	if e.at == SkyCarPilots.Arrive.Outside then
		car.model:SetAttribute(ATTR.Outside, true)
	end
	car.restLook = sky.out
	glue.attach(car)
	local to = SkyCarPilotPlace.spotPad(ground, away, C)
	SkyCarPilotFlights.fly(car, sky, to, STATE.Flying, P.DropTime, glue.now(), function()
		SkyCarPilotBoard.settle(glue, car)
	end)
	SkyCarPilotBoard.settle(glue, car)
	return nil
end

local function adopt(
	glue: Glue,
	e: { car: number, fleet: string, owner: number, plate: SkyCarPilotRules.Plate }
): { Fire }?
	local fleetCar = glue.fleet.state.byId[e.fleet]
	if fleetCar == nil then
		say(OUT.Adopt, MODULE .. "a taken fleet car was gone before it was adopted; the take is sent off")
		return { { event = EVENT.SendAway, ctx = { player = e.owner, car = e.car } } }
	end
	local prompts = glue.fleetPrompts[e.fleet]
	glue.fleetPrompts[e.fleet] = nil
	if prompts ~= nil then
		prompts.clean()
	end
	local car = SkyCarPilotCars.add(glue.state, e.car, e.owner, glue.fleet.release(fleetCar))
	marked(glue, car, e.plate)
	SkyCarPilotFlights.hold(car)
	glue.attach(car)
	SkyCarPilotBoard.settle(glue, car)
	return nil
end

-- the car's exit spots as standing poses: each boarding point pushed Kit.SkyCar.Pilot.ExitOut out from the car
local function exitPoses(car: PilotCar): { Pose }
	local points: { Vec } = {}
	for _, at in car.rideAts do
		table.insert(points, vec(at.WorldPosition))
	end
	return SkyCarPilotPlace.exitPoses(points, vec(car.root.Position), P.ExitOut)
end

-- every rider set out on the car's exit spots in turn
local function setOut(car: PilotCar)
	car.settingOut = true
	local spots = exitPoses(car)
	for k, humanoid in SkyCarPilotCars.aboard(car) do
		local model = humanoid.Parent
		local spot = spots[(k - 1) % #spots + 1]
		if model ~= nil and model:IsA(SkyCarNames.Class.Model) and spot ~= nil then
			local player = Players:GetPlayerFromCharacter(model)
			LiftBodies.place(
				if player ~= nil then player else model :: Model,
				CFrame.new(spot.pos.x, spot.pos.y, spot.pos.z)
			)
		end
	end
end

-- a scripted move of the car: when it starts low, anyone standing in its cabin is set out first (the anchored car would
-- shove them; up high nobody is moved into the air), then the flight, seconds long
local function move(
	glue: Glue,
	car: PilotCar,
	from: Pad,
	to: Pad,
	state: CarState,
	seconds: number,
	now: number,
	onEnd: () -> (),
	verticalOnly: boolean?
)
	if glue.probe.low(car.root) then
		SkyCarCabin.clear(car, exitPoses(car))
	end
	SkyCarPilotFlights.fly(car, from, to, state, seconds, now, onEnd, verticalOnly)
end

-- the car, held where it is, flown straight down to the surface under it, then onLanded runs. False (warned) when no
-- surface lies under it within Kit.SkyCar.Flight.HeightProbe: nothing moves
local function descend(glue: Glue, car: PilotCar, kind: string, onLanded: () -> ()): boolean
	local ground = glue.probe.below(car.root.Position, F.HeightProbe, true)
	if ground == nil then
		say(kind, MODULE .. "car " .. car.id .. " found no ground under it to sink to")
		return false
	end
	local to = SkyCarPilotPlace.spotPad(vec(ground), car.restLook, C)
	local from = SkyCarPilotFlights.here(car, C.HoverLow)
	move(glue, car, from, to, STATE.Flying, P.SetDownTime, glue.now(), onLanded, true)
	return true
end

local function setDown(glue: Glue, car: PilotCar): { Fire }?
	glue.dirty[car.owner] = true
	SkyCarPilotBoard.settle(glue, car)
	car.model:SetAttribute(ATTR.Outside, nil)
	car.flight = nil -- a drop-in under way ends here; the set-down or the fly-off is the car's next flight
	SkyCarPilotFlights.hold(car)
	-- the pilot, if seated, rides the set-down as a rider: the car is no longer theirs to fly
	car.pilot = nil
	if #SkyCarPilotCars.aboard(car) == 0 then
		return done(car)
	end
	if glue.probe.low(car.root) then
		setOut(car)
		return done(car)
	end
	local landed = descend(glue, car, OUT.SetDown, function()
		setOut(car)
		glue.fire(EVENT.SetDownDone, { player = car.owner, car = car.id })
	end)
	if not landed then
		setOut(car)
		return done(car)
	end
	return nil
end

-- item 59: the pilot dropped out up high, so the car sinks to a safe drop by the set-down's own descent; its riders
-- stay aboard and its prompts come back when it rests (or at once when its flight is refused or never starts)
local function sink(glue: Glue, car: PilotCar)
	if glue.probe.low(car.root) then
		return
	end
	car.flight = nil
	SkyCarPilotFlights.hold(car)
	descend(glue, car, OUT.Sink, function()
		SkyCarPilotBoard.settle(glue, car)
	end)
	SkyCarPilotBoard.settle(glue, car)
end

local function flyOff(glue: Glue, car: PilotCar)
	local from = SkyCarPilotFlights.here(car, C.Climb)
	local sky = SkyCarPilotPlace.skyPad(from.pos, car.restLook, C)
	move(glue, car, from, sky, STATE.Returning, P.FlyOffTime, glue.now(), function()
		glue.state.cars[car.id] = nil
		car.clean()
		car.model:Destroy()
	end)
	SkyCarPilotBoard.settle(glue, car)
end

-- items 6 and 68: the replacement for a taken fleet car waits in glue.replacing until its approach is clear
local function holdReplace(glue: Glue, bay: string, pad: string)
	local bays = glue.fleet.state.bays[bay]
	local home: Pad? = nil
	if bays ~= nil then
		for _, h in bays.homes do
			if h.id == pad then
				home = h
			end
		end
	end
	if home == nil then
		-- no such Home pad: SkyCarFleet.replace warns and makes nothing
		glue.fleet.replace(bay, pad)
		return
	end
	local _, plan = SkyCarPilotPlace.approach(home, C)
	local path = SkyCarPilotPlace.corridor(plan, 0, vec(glue.state.size))
	table.insert(glue.replacing, { bay = bay, pad = pad, home = home, plan = plan, path = path, car = nil })
end

-- the car an effect names, or nil (warned) when it is gone
local function carOf(glue: Glue, id: number, kind: string): PilotCar?
	local car = glue.state.cars[id]
	if car == nil then
		say(kind, MODULE .. "a " .. kind .. " for a car with no record")
	end
	return car
end

function SkyCarPilotApply.apply(glue: Glue, e: Effect): { Fire }?
	if e.kind == OUT.Spawn then
		return spawn(glue, e)
	elseif e.kind == OUT.Adopt then
		return adopt(glue, e)
	elseif e.kind == OUT.Replace then
		holdReplace(glue, e.bay, e.pad)
	elseif e.kind == OUT.SeatPilot then
		local car = carOf(glue, e.car, e.kind)
		local player = Players:GetPlayerByUserId(e.player)
		if car ~= nil and player ~= nil then
			SkyCarPilotBoard.seatPilot(glue, car, player)
		end
	elseif e.kind == OUT.SetLock then
		local car = carOf(glue, e.car, e.kind)
		if car ~= nil then
			car.model:SetAttribute(ATTR.Locked, e.locked)
		end
	elseif e.kind == OUT.SetDown then
		local car = glue.state.cars[e.car]
		if car ~= nil then
			return setDown(glue, car)
		end
		-- a car never built (its spawn found no spot): nothing to set down
		local record = SkyCarPilots.car(glue.state.reg, e.car)
		local owner = if record ~= nil then record.owner else nil
		return if owner ~= nil then { { event = EVENT.SetDownDone, ctx = { player = owner, car = e.car } } } else nil
	elseif e.kind == OUT.Sink then
		local car = carOf(glue, e.car, e.kind)
		if car ~= nil then
			sink(glue, car)
		end
	elseif e.kind == OUT.FlyOff then
		local car = carOf(glue, e.car, e.kind)
		if car ~= nil then
			flyOff(glue, car)
		end
	elseif e.kind == OUT.StartCooldown then
		glue.dirty[e.player] = true
	elseif e.kind == OUT.FirstFlight or e.kind == OUT.RooftopLanding or e.kind == OUT.CarriedFive then
		local stat = SkyCarPilotEffects.goalStat(e.kind, Kit.Profile.SkyCounters)
		if stat ~= nil then
			glue.bump(e.pilot, stat)
		end
	end
	return nil
end

return table.freeze(SkyCarPilotApply)
