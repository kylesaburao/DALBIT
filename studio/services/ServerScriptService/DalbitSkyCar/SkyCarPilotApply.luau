--!strict
-- SkyCarPilots' effects applied in the world (brief 69 items 5-7, 9-11, 13, 23, 26, 27, 31 and 38), one at a time in the
-- order SkyCarPilotEffects.drive hands them over. Thin glue: the machine decided; this module only does it.
--   SkyCarPilotApply.apply(glue, effect) -> { Fire }?   one effect; the follow-up events it asks for (SetDownDone when a
--                                                       car failed to spawn), else nil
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
--   SetDown, Sink   SkyCarRecovery owns the held car until a supported release or safe rest
--   FlyOff         the empty, cleared car flies away and is forgotten
--   StartCooldown  the player's Section is pushed (item 26)
--   the goals      Kit.Profile.SkyCounters' stat bumped once for the pilot (items 38, 41, 58)
--   StartReserve, CancelReserve   nothing: the registry keeps the reserve and SkyCarPilotServer's tick asks it
-- The prompts: after every effect that starts, ends or drops a scripted flight or sends the car off, the car's FLY and
-- RIDE prompts are settled by the one rule (SkyCarPilotBoard.settle: SkyCarPilotCheck.promptsOn).
-- Times: a drop-in, a set-down or sink and a fly-off each last their own Kit.SkyCar.Pilot time (DropTime, SetDownTime,
-- FlyOffTime), planned through SkyCarPilotPlace.moveConfig.
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotApply. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau.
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
local SkyCarPilotBoard = require("./SkyCarPilotBoard")
local SkyCarPilotCars = require("./SkyCarPilotCars")
local SkyCarPilotEffects = require("./SkyCarPilotEffects")
local SkyCarPilotFlights = require("./SkyCarPilotFlights")
local SkyCarPilotPlace = require("./SkyCarPilotPlace")

type Glue = SkyCarPilotCars.Glue
type PilotCar = SkyCarPilotCars.PilotCar
type Effect = SkyCarPilots.Effect
type Fire = SkyCarPilotEffects.Fire
type Vec = SkyCarTypes.Vec
type Pad = SkyCarTypes.Pad

local SkyCarRecovery = require("./SkyCarRecovery")
local C, P = Kit.SkyCar, Kit.SkyCar.Pilot
local OUT, EVENT = SkyCarPilots.Out, SkyCarPilots.Event
local ATTR, STATE = SkyCarPilotNames.Attr, SkyCarNames.State
local MODULE = "DalbitSkyCar.SkyCarPilotApply: "

local say = SayOnce.new(warn)

local SkyCarPilotApply = {}

local function vec(v: Vector3): Vec
	return SkyCarVec.new(v.X, v.Y, v.Z)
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

local function flyOff(glue: Glue, car: PilotCar)
	local from = SkyCarPilotFlights.here(car, C.Climb)
	local sky = SkyCarPilotPlace.skyPad(from.pos, car.restLook, C)
	SkyCarPilotFlights.fly(car, from, sky, STATE.Returning, P.FlyOffTime, glue.now(), function()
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
		elseif car ~= nil then
			return { { event = EVENT.OwnerLeft, ctx = { player = car.owner } } }
		end
	elseif e.kind == OUT.SetLock then
		local car = carOf(glue, e.car, e.kind)
		if car ~= nil then
			car.model:SetAttribute(ATTR.Locked, e.locked)
		end
	elseif e.kind == OUT.SetDown then
		local car = glue.state.cars[e.car]
		if car ~= nil then
			glue.dirty[car.owner] = true
			car.model:SetAttribute(ATTR.Outside, nil)
			SkyCarRecovery.begin(car, true)
			return nil
		end
		-- a car never built (its spawn found no spot): nothing to set down
		local record = SkyCarPilots.car(glue.state.reg, e.car)
		local owner = if record ~= nil then record.owner else nil
		return if owner ~= nil then { { event = EVENT.SetDownDone, ctx = { player = owner, car = e.car } } } else nil
	elseif e.kind == OUT.Sink then
		local car = carOf(glue, e.car, e.kind)
		if car ~= nil then
			SkyCarRecovery.begin(car, false)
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
