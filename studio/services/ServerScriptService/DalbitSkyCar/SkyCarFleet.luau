--!strict
-- The sky car's fleet (brief 68; docs/detail-notes/68/runtime.md "The cars", "The car's states" and "The path"): one
-- SkyCarMachine per car, fed its events and its outputs applied; the cars pivoted on the server; the car attributes the
-- clients read. Thin glue: the machine decides, SkyCarRiders runs the riders and the prompt.
--   SkyCarFleet.start(world, deps) -> Fleet   clones a car per Home pad (SkyCarBuild, Kit.SkyCar.CarName .. n) into
--       Workspace[Kit.SkyCar.Names.CarFolder] and starts them Docked. deps.failed(player, verb) answers that player's
--       verb Failed (SkyCarRiders' SKIP that fails in its own thread)
--   fleet.state                    the shared state (SkyCarCar.State), owned and written here
--   fleet.fire(car, event, dest?, instant?) -> (boolean, string?)
--       one event to the car's machine; ctx.riders is its occupied seats, ctx.padFree whether the destination's
--       Arrival pad is free or this car's; the outputs applied in order. False and the machine's reason when refused
--   fleet.event(car, player, event) -> boolean   a SkyCarRide event for a player's rider (SkyCarRiders.event): whether
--                                  it did its work
--   fleet.carOf(player) -> Car?    the car whose seat holds the player
--   fleet.hold(car, on)            an NPC trip's hold on a car: it counts as near and offers players no seat
--   fleet.watch(fn) -> () -> ()    fn(car) after each of a car's state changes; the returned function stops it
--   fleet.now() -> number          the server clock (workspace:GetServerTimeNow())
--   fleet.release(car) -> Built    brief 69 item 5, a fleet car a player took: out of the fleet (its list, its tick and
--                                  its machine), its RIDE prompts destroyed and its connections (car's own scope) cleaned,
--                                  the fleet's attributes cleared (RELEASED: all but RestAt and State, which the player
--                                  car's glue writes next); the Built handed to that glue
--   fleet.replace(bay, pad) -> Car?   brief 69 item 6: a new fleet car for that Home pad, flying in from the sky point
--                                  over it (SkyCarPilotPlace.skyPad, out along the pad's out) as a flight home
--                                  (SkyCarCar.new arriving; seats locked until its touchdown docks it); nil, warned,
--                                  for a pad that is no Home pad
--   fleet.pause(car, on)           brief 69 item 68, a replacement's approach held while a player car is on it: on, a
--                                  car with a flight holds its pose (each Heartbeat its Start moves on by the time since,
--                                  SkyCarPilotPlace.heldStart, and is written to the Start attribute, so every client's
--                                  pose holds too); off, the flight goes on from that pose. A landing or a release ends it
--   fleet.stop()                   every connection cleaned
-- The outputs: StartCountdown and CancelCountdown set car.countdownEnds; LockSeats and UnlockSeats set car.locked, and
-- SkyCarCar.guardSeats disables the free seats of a locked or held car; ReservePad and FreePad go through SkyCarPads on state.res, and a
-- freed pad gives PadFreed to each car Holding for that bay, in id order; Depart first sets out anyone standing in the
-- cabin (SkyCarRiders.clearCabin, item 98: the anchored car would shove them), then starts the flight (below); SetOut is
-- SkyCarRiders.setOut. Chime is the clients' (they chime on the State attribute); the timers are the machine's.
-- The cabin is cleared again at the flight's Start, once (car.startCleared: false when depart plans the flight, true at
-- the first tick posing it): the doors close over DoorTime and Start can follow Depart by up to SinkTime, so a player
-- may step in between.
-- Each Heartbeat, per car: a timer that fell due (SkyCarMachine.due) is fired, except that a countdown ending with no
-- occupant is Emptied, so a car never flies off empty; a flight under way is pivoted to SkyCarPath.pose and its end
-- fires PathEnd (SkyCarSteering.frame: SkyCarPath.pose raised by its steer-round, brief 69 item 17); any other car is
-- parked.
-- Parked: the server computes the hover itself with SkyCarPose (by the car's state: on its pad, or at HoverLow while
-- Boarding and before a flight's Start) and pivots the car to its rest pad plus the hover whenever the hover moves, so
-- the server's car is where seated riders sit and where clients draw it. Near (a player's root within
-- Kit.SkyCar.BoardReach of the car's Root, or an NPC trip's hold) is written to the car when it changes.
-- A departure writes From and To (the pads' CFrames: touchdown point, flat out), FromClimb, ToClimb and Start, then the
-- State; its plan starts from car.restLook, which is RestAt's look as written, so every client plans from the same
-- start heading (SkyCarPath.plan's startLook). A touchdown rests the car with the heading it arrived with
-- (SkyCarPath.restLook: the car has no front, item 70) and writes that rest to RestAt, the pad's touchdown point facing
-- it; RestAt is written nowhere else but the build, so it holds through each flight.
-- Start is never earlier than the parked car's rise to HoverLow, at most Kit.SkyCar.SinkTime after it began rising
-- (SkyCarPose.readyIn), so no flight lifts off from its pad; till Start the car stays parked
-- and SkyCarPath.pose clamps t, holding the lift's start. Each player aboard is asked to stream the destination
-- in (RequestStreamAroundAsync under pcall, bounded by the flight's time), so it is in before touchdown opens the doors.
-- Attributes on each car (SkyCarNames.Attr): State, Dest, DestName, AtName (the bay it stands at or flies from),
-- CountdownEnds (while Boarding) and Dests at every state change; HomeName once; RestAt at the build and each landing;
-- Near when it changes.
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarFleet. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarFleet.luau.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")
local SkyCarMachine = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarMachine")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarPads = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPads")
local SkyCarPath = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local SkyCarPose = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPose")
local SkyCarRide = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarRide")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarBuild = require("./SkyCarBuild")
local SkyCarCar = require("./SkyCarCar")
local SkyCarPilotPlace = require("./SkyCarPilotPlace")
local SkyCarRiders = require("./SkyCarRiders")
local SkyCarSpots = require("./SkyCarSpots")
local SkyCarSteering = require("./SkyCarSteering")
local SkyCarWorld = require("./SkyCarWorld")

type Car = SkyCarCar.Car
type State = SkyCarCar.State
type Pad = SkyCarTypes.Pad
type CarEvent = SkyCarTypes.CarEvent

export type Deps = { failed: (player: Player, verb: SkyCarTypes.Verb) -> () }
export type Fleet = {
	state: State,
	fire: (car: Car, event: CarEvent, dest: string?, instant: boolean?) -> (boolean, string?),
	event: (car: Car, player: Player, event: SkyCarRide.Event) -> boolean,
	carOf: (player: Player) -> Car?,
	hold: (car: Car, on: boolean) -> (),
	watch: (fn: (car: Car) -> ()) -> () -> (),
	now: () -> number,
	stop: () -> (),
	release: (car: Car) -> SkyCarBuild.Built,
	replace: (bay: string, pad: string) -> Car?,
	pause: (car: Car, on: boolean) -> (),
}

local C = Kit.SkyCar
local ATTR = SkyCarNames.Attr
local CAR, EVENT = SkyCarNames.State, SkyCarNames.Event
local OUT = SkyCarMachine.Out
local MODULE = "DalbitSkyCar.SkyCarFleet: "

local say = SayOnce.new(warn)
-- the attributes a released car loses: everything the fleet writes but its rest and state
local RELEASED = table.freeze({
	ATTR.Dest,
	ATTR.DestName,
	ATTR.AtName,
	ATTR.CountdownEnds,
	ATTR.Dests,
	ATTR.HomeName,
	ATTR.Near,
	ATTR.From,
	ATTR.To,
	ATTR.FromClimb,
	ATTR.ToClimb,
	ATTR.Start,
})

local SkyCarFleet = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function playerNear(state: State, car: Car): boolean
	local at = car.root.Position
	for _, p in state.players do
		local character = p.Character
		local root = if character ~= nil then character.PrimaryPart else nil
		if root ~= nil and (root.Position - at).Magnitude <= C.BoardReach then
			return true
		end
	end
	return false
end

-- the attributes a state change writes
local function publish(state: State, car: Car)
	local m, model = car.machine, car.model
	local dest = m.dest
	local bay = if dest ~= nil then state.bays[dest] else nil
	model:SetAttribute(ATTR.State, m.state)
	model:SetAttribute(ATTR.Dest, dest)
	model:SetAttribute(ATTR.DestName, if bay ~= nil then bay.name else nil)
	local at = state.bays[m.bay]
	model:SetAttribute(ATTR.AtName, if at ~= nil then at.name else nil)
	model:SetAttribute(ATTR.CountdownEnds, if m.state == CAR.Boarding then car.countdownEnds else nil)
	model:SetAttribute(ATTR.Dests, SkyCarSpots.destsText(SkyCarCar.dests(state, car), SkyCarNames.Dests))
end

-- each player aboard asks for the destination to stream in, bounded by the time till touchdown
local function streamAhead(car: Car, to: Pad, within: number)
	local at = Vector3.new(to.pos.x, to.pos.y, to.pos.z)
	for _, humanoid in car.occupants do
		local player = Players:GetPlayerFromCharacter(humanoid.Parent)
		if player ~= nil then
			task.spawn(pcall, player.RequestStreamAroundAsync, player, at, within)
		end
	end
end

local function depart(car: Car, from: Pad, to: Pad)
	local plan = SkyCarPath.plan(from, to, C, car.restLook)
	local t = now()
	local start = t + SkyCarPose.readyIn(car.levels, C)
	car.plan, car.to, car.start = plan, to, start
	car.startCleared = false
	local model = car.model
	model:SetAttribute(ATTR.From, SkyCarCar.padFrame(from))
	model:SetAttribute(ATTR.To, SkyCarCar.padFrame(to))
	model:SetAttribute(ATTR.FromClimb, from.climb)
	model:SetAttribute(ATTR.ToClimb, to.climb)
	model:SetAttribute(ATTR.Start, start)
	streamAhead(car, to, start - t + SkyCarPath.duration(plan))
end

-- the car's rest: the pad, the heading as RestAt carries it, and RestAt itself
local function setRest(car: Car, pad: Pad, look: SkyCarTypes.Vec)
	local restAt = SkyCarCar.restFrame(pad, 0, look)
	car.rest, car.restLook = pad, SkyCarCar.lookOf(restAt)
	car.model:SetAttribute(ATTR.RestAt, restAt)
end

local function lockSeats(car: Car, locked: boolean)
	car.locked = locked
	SkyCarCar.guardSeats(car)
end

function SkyCarFleet.start(world: SkyCarWorld.World, deps: Deps): Fleet
	local scope = Scope.new()
	local state: State = { bays = world.bays, cars = {}, byId = {}, res = {}, players = Players:GetPlayers() }
	local watchers: { [{}]: (car: Car) -> () } = {}
	-- each paused car's flight: the server clock its Start was last moved on at (fleet.pause)
	local paused: { [Car]: number } = {}
	local fleet = {} :: Fleet
	local riders: SkyCarRiders.Riders
	local steering = SkyCarSteering.new(C)

	local function changed(car: Car)
		publish(state, car)
		riders.carState(car)
		for _, fn in table.clone(watchers) do
			fn(car)
		end
	end

	local function padFree(car: Car, bay: string?): boolean
		local holder = if bay ~= nil then SkyCarPads.holder(state.res, bay) else nil
		return holder == nil or holder == car.id
	end

	local function applyOut(car: Car, o: SkyCarMachine.Output, freed: { string })
		if o.kind == OUT.StartCountdown then
			car.countdownEnds = o.endsAt
		elseif o.kind == OUT.CancelCountdown then
			car.countdownEnds = nil
		elseif o.kind == OUT.LockSeats then
			lockSeats(car, true)
		elseif o.kind == OUT.UnlockSeats then
			lockSeats(car, false)
		elseif o.kind == OUT.ReservePad then
			if not SkyCarPads.reserve(state.res, o.bay, car.id) then
				say(o.bay, MODULE .. car.id .. ": the Arrival pad of " .. o.bay .. " was reserved by another car")
			end
		elseif o.kind == OUT.FreePad then
			SkyCarPads.free(state.res, o.bay, car.id)
			table.insert(freed, o.bay)
		elseif o.kind == OUT.Depart then
			riders.clearCabin(car)
			depart(car, SkyCarCar.pad(state, car, o.from), SkyCarCar.pad(state, car, o.to))
		elseif o.kind == OUT.SetOut then
			riders.setOut(car)
		end
	end

	function fleet.fire(car: Car, event: CarEvent, dest: string?, instant: boolean?): (boolean, string?)
		local m = car.machine
		local before = m.state
		local want = if dest ~= nil then dest else m.dest
		local ctx: SkyCarMachine.Ctx =
			{ dest = dest, riders = SkyCarCar.riders(car), instant = instant == true, padFree = padFree(car, want) }
		local outs, refusal = SkyCarMachine.fire(m, event, ctx, now())
		if refusal ~= nil then
			return false, refusal
		end
		local freed: { string } = {}
		for _, o in outs do
			applyOut(car, o, freed)
		end
		if m.state ~= before then
			changed(car)
		end
		for _, bay in freed do
			for _, other in state.cars do
				if other.machine.state == CAR.Holding and other.machine.dest == bay then
					fleet.fire(other, EVENT.PadFreed, nil, false)
				end
			end
		end
		return true, nil
	end

	riders = SkyCarRiders.new(state, {
		fire = function(car: Car, event: CarEvent, dest: string?): boolean
			local ok, refusal = fleet.fire(car, event, dest, false)
			if not ok then
				say(
					event .. tostring(refusal),
					MODULE .. "a rider's " .. event .. " was refused: " .. tostring(refusal)
				)
			end
			return ok
		end,
		failed = deps.failed,
		now = now,
	})

	local function park(car: Car, t: number)
		local near = car.held or car.playerNear
		if near ~= car.near then
			car.near = near
			car.model:SetAttribute(ATTR.Near, near)
		end
		local look = car.look
		look.state, look.near, look.now, look.motion = car.machine.state, near, t, nil
		SkyCarPose.step(car.levels, look, C)
		if car.levels.hover ~= car.hover then
			car.hover = car.levels.hover
			car.model:PivotTo(SkyCarCar.restFrame(car.rest, car.hover, car.restLook))
		end
	end

	local function land(car: Car, plan: SkyCarPath.Plan, to: Pad)
		paused[car] = nil
		car.plan, car.to = nil, nil
		setRest(car, to, SkyCarPath.restLook(plan))
		car.model:PivotTo(SkyCarCar.restFrame(to, car.levels.hover, car.restLook))
		car.hover = car.levels.hover
		local ok, refusal = fleet.fire(car, EVENT.PathEnd, nil, false)
		if not ok then
			say(EVENT.PathEnd .. tostring(refusal), MODULE .. "a flight's end was refused: " .. tostring(refusal))
		end
	end

	local function due(car: Car, t: number)
		local event: CarEvent? = SkyCarMachine.due(car.machine, t)
		if event == nil then
			return
		end
		if event == EVENT.CountdownEnd and SkyCarCar.riders(car) == 0 then
			event = EVENT.Emptied
		end
		local ok, refusal = fleet.fire(car, event, nil, false)
		if not ok then
			say(event .. tostring(refusal), MODULE .. "a due " .. event .. " was refused: " .. tostring(refusal))
		end
	end

	local function tick()
		local t = now()
		for _, car in state.cars do
			car.playerNear = playerNear(state, car)
			due(car, t)
			local plan, to = car.plan, car.to
			local heldAt = paused[car]
			if heldAt ~= nil and plan ~= nil then
				car.start = SkyCarPilotPlace.heldStart(car.start, heldAt, t)
				paused[car] = t
				car.model:SetAttribute(ATTR.Start, car.start)
			end
			if plan ~= nil and to ~= nil and t >= car.start then
				if not car.startCleared then
					car.startCleared = true
					riders.clearCabin(car)
				end
				local since = t - car.start
				if since >= SkyCarPath.duration(plan) then
					land(car, plan, to)
				else
					car.model:PivotTo(steering.frame(car, plan, since, t))
				end
			else
				park(car, t)
			end
		end
	end

	function fleet.event(car: Car, player: Player, event: SkyCarRide.Event): boolean
		return riders.event(car, player, event)
	end

	function fleet.carOf(player: Player): Car?
		local character = player.Character
		for _, car in state.cars do
			for _, humanoid in car.occupants do
				if humanoid.Parent == character then
					return car
				end
			end
		end
		return nil
	end

	function fleet.pause(car: Car, on: boolean)
		local heldAt = paused[car]
		if on and heldAt == nil and car.plan ~= nil then
			paused[car] = now()
		elseif not on and heldAt ~= nil then
			paused[car] = nil
			car.start = SkyCarPilotPlace.heldStart(car.start, heldAt, now())
			car.model:SetAttribute(ATTR.Start, car.start)
		end
	end

	function fleet.hold(car: Car, on: boolean)
		car.held = on
		SkyCarCar.guardSeats(car)
		riders.prompt(car)
	end

	function fleet.watch(fn: (car: Car) -> ()): () -> ()
		local key = {}
		watchers[key] = fn
		return function()
			watchers[key] = nil
		end
	end

	fleet.now = now
	fleet.state = state

	function fleet.stop()
		scope:clean()
	end

	local folder = SkyCarBuild.folder(workspace)
	-- each car's own connections' cleanup (its scope's clean), run when it leaves the fleet (release) or the fleet stops
	local carCleans: { [Car]: () -> () } = {}
	local function addCar(car: Car, home: Pad)
		car.model:SetAttribute(ATTR.HomeName, world.bays[home.bay].name)
		car.model:SetAttribute(ATTR.Near, false)
		table.insert(state.cars, car)
		state.byId[car.id] = car
		publish(state, car)
		local carScope = Scope.new()
		carCleans[car] = function()
			carScope:clean()
		end
		riders.attach(car, carScope)
	end
	for i, home in world.homes do
		local built = SkyCarBuild.car(folder, C.CarName .. tostring(i), world.template, SkyCarCar.padFrame(home))
		local car = SkyCarCar.new(built, home, now())
		setRest(car, home, home.out)
		car.model:PivotTo(SkyCarCar.restFrame(home, car.hover, car.restLook))
		addCar(car, home)
	end
	scope:add(function()
		for _, clean in carCleans do
			clean()
		end
	end)

	-- ---------------------------------------------------------------- brief 69: a car taken, a car to replace it
	local carsMade = #world.homes
	function fleet.release(car: Car): SkyCarBuild.Built
		local i = table.find(state.cars, car)
		if i ~= nil then
			table.remove(state.cars, i)
		end
		state.byId[car.id] = nil
		paused[car] = nil
		local clean = carCleans[car]
		carCleans[car] = nil
		if clean ~= nil then
			clean()
		end
		for _, prompt in car.prompts do
			prompt:Destroy()
		end
		table.clear(car.prompts)
		for _, name in RELEASED do
			car.model:SetAttribute(name, nil)
		end
		return { model = car.model, root = car.root, seats = car.seats, rideAts = car.rideAts }
	end

	function fleet.replace(bay: string, pad: string): Car?
		local home: Pad? = nil
		for _, h in world.homes do
			if h.bay == bay and h.id == pad then
				home = h
			end
		end
		if home == nil then
			say(bay .. pad, MODULE .. "no Home pad " .. pad .. " in bay " .. bay .. " to replace a taken car at")
			return nil
		end
		carsMade += 1
		local sky = SkyCarPilotPlace.skyPad(home.pos, home.out, C)
		local made = SkyCarBuild.car(folder, C.CarName .. tostring(carsMade), world.template, SkyCarCar.padFrame(sky))
		local car = SkyCarCar.new(made, home, now(), true)
		setRest(car, sky, sky.out)
		lockSeats(car, true)
		depart(car, sky, home)
		addCar(car, home)
		return car
	end

	scope:add(Players.PlayerAdded:Connect(function(player: Player)
		table.insert(state.players, player)
	end))
	scope:add(Players.PlayerRemoving:Connect(function(player: Player)
		local i = table.find(state.players, player)
		if i ~= nil then
			table.remove(state.players, i)
		end
		riders.forget(player)
	end))
	scope:add(RunService.Heartbeat:Connect(tick))
	return fleet
end

return table.freeze(SkyCarFleet)
