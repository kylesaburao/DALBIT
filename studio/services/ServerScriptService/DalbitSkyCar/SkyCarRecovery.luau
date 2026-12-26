--!strict
-- PilotCar's recovery owner. Begin holds the car, tick inspects one candidate or
-- placement batch, and only an empty, cleared dismissal emits SetDownDone.
-- A newer dismissal inherits unfinished bodies but never the old operation's callbacks.
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local Names = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local PilotNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames")
local Pilots = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilots")
local Path = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local V = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local Cabin = require("./SkyCarCabin")
local Cars = require("./SkyCarPilotCars")
local Frames = require("./SkyCarCar")
local Flights = require("./SkyCarPilotFlights")
local Place = require("./SkyCarPilotPlace")
local Seats = require("./SkyCarPilotSeats")
local Landing = require("./SkyCarLanding")
local LiftBodies = require(ServerScriptService.DalbitLifts.LiftBodies)

type Glue = Cars.Glue
type Car = Cars.PilotCar
type Operation = Cars.Recovery
local C, P = Kit.SkyCar, Kit.SkyCar.Pilot
local vec = Cabin.vec
local say = SayOnce.new(warn)
local Recovery = {}

local function current(glue: Glue, car: Car, op: Operation): boolean
	local record = Pilots.car(glue.state.reg, car.id)
	return car.recovery == op
		and glue.state.cars[car.id] == car
		and car.model.Parent ~= nil
		and record ~= nil
		and record.state == (if op.dismiss then Pilots.State.Leaving else Pilots.State.Waiting)
end

function Recovery.begin(car: Car, dismiss: boolean)
	local prior = car.recovery
	car.recovery = {
		dismiss = dismiss,
		points = {},
		index = 1,
		releasing = {},
		confirmed = if prior ~= nil then table.clone(prior.confirmed) else {},
		unresolved = if prior ~= nil then table.clone(prior.unresolved) else {},
	}
	car.model:SetAttribute(PilotNames.Attr.Recovering, true)
	car.flight = nil
	car.seating = nil
	car.pilot = nil
	car.motion = nil
	Seats.prompts(car, false)
	Flights.hold(car)
end

local function live(h: Humanoid, model: Model): boolean
	return h.Parent == model
		and model.Parent ~= nil
		and h.Health > 0
		and model:FindFirstChildOfClass(Names.Class.Humanoid) == h
end

local function aboard(car: Car, h: Humanoid): boolean
	for _, seat in car.seats do
		if seat.Occupant == h then
			return true
		end
	end
	return false
end

local function heightOf(h: Humanoid): number
	local root = h.RootPart
	return if root ~= nil then math.max(Kit.Plan.AVATAR_H, 2 * h.HipHeight + root.Size.Y) else Kit.Plan.AVATAR_H
end

-- Read Seat.Occupant as well as the callback cache. An unseated rider awaiting
-- their final stand remains in the batch even if the cabin query loses them.
function Recovery.safe(glue: Glue, car: Car, extra: Humanoid?): { Place.Exit }?
	if car.recovery ~= nil or car.flight ~= nil or not glue.probe.low(car.root) then
		return nil
	end
	local riders = Cars.aboard(car)
	if extra ~= nil and table.find(riders, extra) == nil then
		table.insert(riders, extra)
	end
	local height = Kit.Plan.AVATAR_H
	for _, h in riders do
		height = math.max(height, heightOf(h))
	end
	return Landing.exits(glue, car, Flights.heldFrame(car), #riders, height)
end

local function ownSeat(car: Car, h: Humanoid): Seat?
	for _, seat in car.seats do
		if h.SeatPart == seat then
			return seat
		end
	end
	return nil
end

local function canRelease(car: Car, h: Humanoid): boolean
	local seat = ownSeat(car, h)
	return if h.SeatPart == nil then not aboard(car, h) else seat ~= nil and seat.Occupant == h
end

local function roster(car: Car, op: Operation): ({ Humanoid }?, number, number)
	local standing = Cabin.standing(car)
	if standing == nil then
		return nil, 0, 0
	end
	local people: { Humanoid } = {}
	local height = Kit.Plan.AVATAR_H
	local retired: { [Humanoid]: boolean } = {}
	local function add(h: Humanoid?)
		if
			h ~= nil
			and retired[h] ~= true
			and h.Health > 0
			and h.Parent ~= nil
			and (h.SeatPart == nil or ownSeat(car, h) ~= nil)
			and table.find(people, h) == nil
		then
			table.insert(people, h)
			height = math.max(height, heightOf(h))
		end
	end
	for h, model in op.unresolved do
		local seat = ownSeat(car, h)
		if not live(h, model) or (h.SeatPart ~= nil and seat == nil) then
			op.unresolved[h] = nil
			retired[h] = true
		elseif not canRelease(car, h) then
			-- Neither the stale SeatPart nor its replacement occupant authorizes a release.
			return nil, 0, 0
		elseif seat then
			op.unresolved[h] = nil
		else
			add(h)
		end
	end
	for _, model in standing do
		add((LiftBodies.rootOf(model)))
	end
	local loose = #people
	for _, seat in car.seats do
		add(seat.Occupant)
	end
	for _, h in car.occupants do
		if op.confirmed[h] ~= true then
			add(h)
		end
	end
	return people, loose, height
end

local function place(glue: Glue, car: Car, op: Operation, h: Humanoid, exit: Place.Exit)
	local model = h.Parent
	if not current(glue, car, op) or model == nil or not model:IsA("Model") or not canRelease(car, h) then
		return
	end
	local player = Players:GetPlayerFromCharacter(model)
	local root = h.RootPart
	local floor = Landing.vector(exit.floor)
	local origin = car.root.CFrame
	op.unresolved[h] = model
	op.releasing[h] = true
	local function valid(): boolean
		return current(glue, car, op)
			and car.root.CFrame == origin
			and op.releasing[h] == true
			and live(h, model)
			and (player == nil or player.Character == model)
			and h.RootPart == root
			and canRelease(car, h)
			and Landing.valid(glue, car, exit, model, heightOf(h))
	end
	LiftBodies.place(model, CFrame.new(floor), nil, {
		valid = valid,
		done = function(stood: boolean)
			if not current(glue, car, op) then
				return
			end
			if
				stood
				and valid()
				and root ~= nil
				and not h.Sit
				and h.SeatPart == nil
				and V.len(vec(root.Position - floor - Vector3.yAxis * (h.HipHeight + root.Size.Y / 2)))
					<= Cabin.EXIT_CLEAR
			then
				op.unresolved[h] = nil
				op.confirmed[h] = true
			else
				say(car.id .. "retry", "SkyCarRecovery: placement incomplete, retrying car " .. car.id)
			end
			op.releasing[h] = nil
		end,
	})
end

-- An explicit EXIT holds first, then releases only the requesting pilot. The
-- normal PilotLeft event puts the car into Waiting before placement can yield.
function Recovery.exit(glue: Glue, car: Car, pilot: Humanoid): boolean
	local exits = Recovery.safe(glue, car, pilot)
	if exits == nil then
		return false
	end
	Recovery.begin(car, false)
	local op = car.recovery
	glue.fire(Pilots.Event.PilotLeft, { player = car.owner, car = car.id, riders = Cars.passengers(car) })
	if op ~= nil and current(glue, car, op) then
		place(glue, car, op, pilot, exits[1])
	end
	return true
end

-- A floor can disappear between unsit and the delayed stand. Secure loose
-- bodies in free seats before searching again, never move through a stander.
local function secure(glue: Glue, car: Car, op: Operation, h: Humanoid)
	local model = h.Parent
	if model == nil or not model:IsA("Model") or h.SeatPart ~= nil then
		return
	end
	local player = Players:GetPlayerFromCharacter(model)
	for i, seat in car.seats do
		if seat.Occupant == nil then
			op.unresolved[h] = model
			Seats.sit(car, i, h, function()
				return current(glue, car, op)
					and live(h, model)
					and op.releasing[h] ~= true
					and h.SeatPart == nil
					and (player == nil or player.Character == model)
			end)
			return
		end
	end
	say(car.id .. "loose", "SkyCarRecovery: holding car " .. car.id .. " for a safe cabin exit")
end

-- If a ceiling prevents a level turn, descend in the original column first.
-- Prove the lower turn and transfer as well. After the descent, tick rechecks
-- the whole site and the roster before committing the next leg.
local function stage(glue: Glue, car: Car, plan: Path.Plan, heading: SkyCarTypes.Vec, size: SkyCarTypes.Vec): Path.Plan?
	local at = plan.liftFrom
	local level = plan.to.pos.y + C.Climb
	if level >= at.y then
		return nil
	end
	local lower = V.new(at.x, level, at.z)
	local nextFrom = Place.spotPad(lower, car.restLook, C)
	local nextTo = table.clone(plan.to)
	if not Place.transfer(nextFrom, nextTo, lower, C) then
		return nil
	end
	local config = Place.moveConfig(C, P.SetDownTime)
	local ok, transfer = pcall(Path.plan, nextFrom, nextTo, config, car.restLook)
	if
		not ok
		or not Landing.clear(glue, car, { at, lower }, car.restLook)
		or not Landing.clear(glue, car, { lower, lower }, nil)
		or not Landing.clear(glue, car, Place.corridor(transfer, transfer.liftTime, size), heading)
	then
		return nil
	end
	local target = Place.spotPad(V.sub(lower, V.scale(V.UP, C.HoverLow)), car.restLook, C)
	local accepted, descent = pcall(Path.plan, Flights.here(car, C.HoverLow), target, config, car.restLook, true)
	return if accepted then descent else nil
end

local function search(glue: Glue, car: Car, op: Operation, count: number, height: number)
	local size = vec(glue.state.size)
	local at = vec(car.root.Position)
	local pads = Landing.pads(glue)
	local room = math.sqrt(size.x ^ 2 + size.z ^ 2) + P.ApproachMargin
	if op.index > #op.points then
		if #op.points > 0 then
			say(car.id .. "held", "SkyCarRecovery: no clear route for car " .. car.id .. ", retrying")
		end
		op.points = Place.destinations(at, pads, P, room, car.restLook)
		op.index = 1
	end
	local point = op.points[op.index]
	op.index += 1
	local ground = glue.probe.deep(Landing.vector(point))
	if ground == nil then
		return
	end
	local to = Place.spotPad(vec(ground), car.restLook, C)
	local vertical = ground.X == car.root.Position.X and ground.Z == car.root.Position.Z
	local from = Flights.here(car, C.HoverLow)
	if not vertical and not Place.transfer(from, to, at, C) then
		return
	end
	local ok, plan = pcall(Path.plan, from, to, Place.moveConfig(C, P.SetDownTime), car.restLook, vertical)
	if not ok then
		say(car.id .. "plan", "SkyCarRecovery: refused path for car " .. car.id .. ": " .. tostring(plan))
		return
	end
	local heading = Path.restLook(plan)
	for _, pad in pads do
		if
			not Place.passes(
				plan.landTo,
				plan.landTo,
				heading,
				size,
				{ pos = pad.pos, look = pad.out, up = V.UP },
				size
			)
		then
			return
		end
	end
	local destination = Frames.restFrame(to, C.HoverLow, heading)
	if Landing.exits(glue, car, destination, count, height) == nil then
		return
	end
	if
		(not vertical and not Landing.clear(glue, car, { at, plan.p0 }, nil))
		or not Landing.clear(glue, car, Place.corridor(plan, plan.liftTime, size), heading)
	then
		if vertical then
			return
		end
		local descent = stage(glue, car, plan, heading, size)
		if descent == nil then
			return
		end
		plan, heading, vertical = descent, car.restLook, true
	end
	op.points = {}
	Flights.recover(car, plan, glue.now(), vertical, function(nextPosition: Vector3, since: number)
		local standing = Cabin.standing(car)
		return current(glue, car, op)
			and standing ~= nil
			and #standing == 0
			and next(op.unresolved) == nil
			and Landing.clear(
				glue,
				car,
				{ vec(car.root.Position), vec(nextPosition) },
				if vertical or since >= plan.liftTime then heading else nil
			)
	end)
end

function Recovery.tick(glue: Glue, car: Car)
	local op = car.recovery
	if op == nil or car.flight ~= nil or not current(glue, car, op) or next(op.releasing) ~= nil then
		return
	end
	local people, loose, height = roster(car, op)
	if people == nil then
		return
	end
	local count = #people
	if count > 0 or not op.dismiss then
		local exits = if glue.probe.low(car.root) then Landing.exits(glue, car, car.root.CFrame, count, height) else nil
		if exits == nil then
			if loose == 0 then
				search(glue, car, op, count, height)
			else
				secure(glue, car, op, people[1])
			end
			return
		end
		local releasing = if op.dismiss then count else loose
		if releasing > 0 then
			for i = 1, releasing do
				place(glue, car, op, people[i], exits[i])
			end
			return
		end
	end
	car.recovery = nil
	car.model:SetAttribute(PilotNames.Attr.Recovering, nil)
	if op.dismiss then
		glue.fire(Pilots.Event.SetDownDone, { player = car.owner, car = car.id })
	else
		glue.fire(Pilots.Event.Riders, { player = car.owner, car = car.id, riders = Cars.passengers(car) })
		Seats.prompts(car, true)
	end
end

return table.freeze(Recovery)
