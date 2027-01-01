--!strict
-- The lifts' Heartbeat (Lifts' split; Lifts' header has the contract: the events, the Scan, the buttons, the client
-- values and LiftRequest): each Heartbeat the Scan and the NPC tickets every Scan s, then each bank's arrivals, its
-- dispatch's step and events, its cars' state attributes and buttons and its call panels; and a client's LiftRequest.
-- Each call takes the shared record (S: LiftState.Runtime) as its first argument; this module keeps none of its own.
--   LiftLoop.heartbeat(S)                   one Heartbeat (Lifts.start connects it), one player roster per synchronous Scan
--   LiftLoop.onRequest(S, player, car, action, floor)   LiftRequest's handler (Lifts.start connects it)
--   LiftLoop.publish(S, car)                car's state attributes and its panel's buttons, each set only when it
--                                           changes (a stationary ride's RideCab or a moving car's GlideFrom and GlideTo: RideStart
--                                           notes them); an empty car standing at another floor (summoned) moved
--                                           there first (LiftArrive's summonCar too)
-- Kit values: Kit.Lifts (Scan, SettleHold, Ways, hallName, HeldAttribute, PlayerAttribute, Kind and the geometry's).
-- ModuleScript at ServerScriptService.DalbitLifts.LiftLoop. Mirror of studio/lifts/LiftLoop.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local Dispatch = require("./Dispatch")
local LiftBanks = require("./LiftBanks")
local LiftBodies = require("./LiftBodies")
local LiftBuild = require("./LiftBuild")
local LiftCars = require("./LiftCars")
local LiftGeometry = require("./LiftGeometry")
local LiftRules = require("./LiftRules")
local LiftState = require("./LiftState")

local L = Kit.Lifts
local ATTR, ACTION = N.Attr, N.Action
local inside = LiftBodies.inside
local aboardIn, stateOf, callKey = LiftState.aboardIn, LiftState.stateOf, LiftState.callKey
local collide, boardedIn, moveTo, setOut = LiftCars.collide, LiftCars.boardedIn, LiftCars.moveTo, LiftCars.setOut
local loadRide, unfocus, arrive, rescue = LiftCars.loadRide, LiftCars.unfocus, LiftCars.arrive, LiftCars.rescue
local inDoorway = LiftCars.inDoorway

local LiftLoop = {}

type Runtime = LiftState.Runtime
type TicketRec = LiftState.TicketRec
type State = Dispatch.State
type Event = Dispatch.Event
type Bank = LiftBanks.Bank
type Car = LiftBanks.Car

local EVENT = Dispatch.Event
local function onEvent(S: Runtime, e: Event)
	local car = S.cars[e.car]
	if e.kind == EVENT.DoorsOpening then
		collide(car, e.floor, false)
		car.arrival = nil -- loaded, or ArrivalLoadMax passed: a later Loaded for this ride is ignored
	elseif e.kind == EVENT.DoorsClosed then
		collide(car, e.floor, true)
	elseif e.kind == EVENT.RideStart then
		car.hum:Play()
		car.boarded = nil -- the riders by the cab, not a ride before's
		local riders = aboardIn(car)
		if car.bank.kind == L.Kind.Moving then
			-- the car's glide (its clients move it: LiftGlide); the server moves it at RideEnd
			local pivot, landings = car.model:GetPivot(), car.bank.landings
			car.glide = { from = pivot, to = LiftBodies.carry(landings[car.at], landings[e.to], pivot) }
		end
		car.boarded = boardedIn(riders, car)
		loadRide(S, car, e.to, e.duration, riders)
		for player, rec in S.carried do
			if rec.car == car then
				S.carried[player] = nil
			end
		end
	elseif e.kind == EVENT.DoorsOpen then
		local opened = car.bank.opened
		if opened ~= nil then
			opened:Fire(e.floor)
		end
	elseif e.kind == EVENT.RideEnd then
		moveTo(S, car, e.at)
		unfocus(car) -- the riders' characters stand at the destination now: their own focus covers it
		local arrival = car.arrival
		if arrival ~= nil and arrival.settling then
			arrival.settleAt = S.now() + L.SettleHold -- the carried riders stand in the cab from the move
		end
		car.hum:Stop()
		car.chime:Play()
	elseif e.kind == EVENT.Strand then
		setOut(S, car, e.floor)
	elseif e.kind == EVENT.Unreserved then
		-- a player's hall call took an arrival's car before it stood ready: that ticket waits for another (Lifts.arrive)
		for rec in S.tickets do
			if rec.car == car then
				rec.lost = true
			end
		end
	elseif e.kind == EVENT.HallServed then
		-- a party call's car, when it was locked and served in one input (the lamp never named it)
		local rec = S.partyCalls[callKey(if car.bank.service then car.bank else nil, e.floor, e.dir)]
		if rec ~= nil and rec.bank == car.bank and rec.car == nil and e.t >= rec.t0 then
			rec.car = e.car
		end
	end
end

-- the car panel's buttons from its state s: a floor's lit while it is one of the car's calls, open while the doors
-- open, close while they close; each set only when it changes
local function carButtons(car: Car, s: State)
	local open, close, calls = LiftRules.buttonsWant(s.calls, s.doors)
	local want = { [car.buttons.open] = open, [car.buttons.close] = close }
	for key, button in car.buttons.floors do
		want[button] = calls[key] == true
	end
	for button, lit in want do
		if (car.lit[button] == true) ~= lit then
			car.lit[button] = lit
			LiftBuild.light(button, lit)
		end
	end
end

-- the car's state attributes, each set only when it changes, and its panel's buttons with them; an empty car standing at
-- another floor (summoned) is moved there first
local function publish(S: Runtime, car: Car)
	local shown = car.shown
	if
		car.arrival == nil
		and shown[ATTR.Ride] == nil
		and shown[ATTR.Floor] == car.at
		and shown[ATTR.Riding] == false
		and shown[ATTR.Loading] == false
		and shown[ATTR.Dir] == 0
		and shown[ATTR.DoorState] == Dispatch.Door.Closed
		and shown[ATTR.Calls] == ""
		and Dispatch.idleFloor(car.bank.d, car.name) == car.at
	then
		return
	end
	local s = stateOf(car)
	if not s.riding and s.floor ~= car.at then
		moveTo(S, car, s.floor)
	end
	local values = LiftRules.stateValues(s, ATTR, L.HeldAttribute)
	values[ATTR.Calls] = table.concat(s.calls, N.Separator)
	local arrival = car.arrival
	values[ATTR.Ride] = if arrival ~= nil then arrival.ride else nil
	-- One attribute selects the stationary ride effect. Missing data cannot start the rumble.
	if s.riding and car.bank.kind == L.Kind.Teleport then
		values[ATTR.RideCab] = if car.rideCab ~= nil then car.rideCab else false
	end
	local glide = car.glide
	values[ATTR.GlideFrom] = if s.riding and glide ~= nil then glide.from else nil
	values[ATTR.GlideTo] = if s.riding and glide ~= nil then glide.to else nil
	if values[ATTR.Calls] ~= car.shown[ATTR.Calls] or values[ATTR.DoorState] ~= car.shown[ATTR.DoorState] then
		carButtons(car, s)
	end
	-- each changed key written, and the keys absent from values (a standing car's ride, a shut car's door times) cleared
	for _, change in LiftRules.changes(car.shown, values) do
		car.shown[change.name] = change.value
		car.state:SetAttribute(change.name, change.value)
	end
end

-- the call panels' buttons, each lit while its bank's hall call its way waits at their floor (the panel's Lit while
-- either does); and the bank's calls on the Halls Configuration, <bank>_<floor>_<Ways[way]> (Dispatch.shown): the car
-- the call is locked to, or that served it while its doors are open there for it (brief 26 item 10: a call taken at
-- once by a car standing open shows it too), "" lit and unassigned, absent otherwise. Each set only when it changes.
-- The buttons go out as the call is served (lit); the LEDs and the coming car's pulse read Halls
local function callButtons(S: Runtime, bank: Bank)
	local lamps = S.halls :: Configuration -- made before the dispatches step (Lifts.start)
	for floor, panel in bank.panels do
		for way, button in panel.buttons do
			local lit = Dispatch.lit(bank.d, floor, way)
			if (panel.lit[way] == true) ~= lit then
				panel.lit[way] = lit
				LiftBuild.light(button, lit)
			end
		end
		local any = Dispatch.lit(bank.d, floor)
		if panel.any ~= any then
			panel.any = any
			panel.part:SetAttribute(ATTR.Lit, any)
		end
	end
	for _, floor in bank.floors do
		for way in L.Ways do
			local attr = L.hallName(bank.name, floor, way)
			local lamp = Dispatch.shown(bank.d, floor, way)
			if bank.halls[attr] ~= lamp then
				bank.halls[attr] = lamp
				lamps:SetAttribute(attr, lamp)
			end
		end
	end
end

-- who is in each Cab (occupied, the players' LiftCar, and whether any NPC is: car.npcs) and who stands in each open or
-- closing doorway (blocked: a body in the doorway whose root is not in the Cab)
local function scan(S: Runtime)
	local inCar: { [Player]: string } = {}
	local roster = Players:GetPlayers()
	for _, car in S.cars do
		local riders = aboardIn(car, roster)
		Dispatch.occupied(car.bank.d, car.name, next(riders) ~= nil)
		car.npcs = false
		local players = false
		for model in riders do
			local player = Players:GetPlayerFromCharacter(model)
			if player ~= nil then
				inCar[player] = car.name
				players = true
			else
				car.npcs = true
			end
		end
		Dispatch.aboard(car.bank.d, car.name, players, S.now())
		-- the doorway's bodies whatever the doors do, so a reopen or a shutting never restarts a body's count
		local present: { Model } = {}
		for model, root in inDoorway(car) do
			if LiftGeometry.holdsDoor(true, inside(car.cab, root.Position)) then
				table.insert(present, model)
			end
		end
		if LiftGeometry.doorBlocks(car.doorSince, present, stateOf(car).doors, S.now(), L) then
			Dispatch.blocked(car.bank.d, car.name, S.now())
		end
	end
	for _, player in roster do
		if player:GetAttribute(L.PlayerAttribute) ~= inCar[player] then
			player:SetAttribute(L.PlayerAttribute, inCar[player])
		end
		if inCar[player] == nil then
			rescue(S, player)
		end
	end
end

-- whether a hold ticket's hold has ended: Dispatch has let it go (its time, or a rider's overrule), or it holds till the
-- party is out and the party has stepped out (the Scan's NPC riders): the doors may close
local function letGo(rec: TicketRec): boolean
	return LiftRules.letGo(rec.hold, function(): boolean
		return Dispatch.holding(rec.car.bank.d, rec.car.name, rec)
	end, rec.untilEmpty, rec.car.npcs)
end

-- the NPC tickets: an arrival's reservation ends at its time, and its car held shut at the floor opens at its shut
-- time (rec.shutUntil: SettleHold from ticket.open, at the latest the ticket's timeout and SettleHold past standing
-- ready); a hold (Dispatch.hold: a boarding party's, BoardHold at most, or a landed party's, ExitHold at most) ends with
-- Dispatch's (its time, or a rider's overrule), or once no NPC is left in the cab for a hold till the party is out
local STEP = LiftRules.Step
local function tend(S: Runtime)
	local clockNow = os.clock()
	for rec in S.tickets do
		local step = LiftRules.ticketStep(rec.expires, rec.shutUntil, clockNow, function(): boolean
			return letGo(rec)
		end)
		if step == STEP.Unshut then
			rec.unshut()
		elseif step == STEP.Finish then
			rec.finish()
		end
	end
end

-- a rider's request (a floor, or close): every NPC ticket's hold on the car ends now, an arrival's reservation too
local function overrule(S: Runtime, car: Car)
	for rec in S.tickets do
		if rec.car == car and rec.lost ~= true then
			rec.finish()
		end
	end
	Dispatch.overrule(car.bank.d, car.name, S.now())
end

-- a client's request. Loaded (with a ride's number): the player's client has the ride's destination streamed in, taken
-- while the car's arrival wait is that ride's and waits on them (loadRide; a lagging client's position does not
-- matter); taken once per player and ride, it needs no limit, and a stale one never uses up the next. The HUD's,
-- through the limiter once the action checks out (requests: one per action's gap), honoured while the player is aboard
-- the car (aboardIn), a floor only when the car's bank serves it; a floor or close request overrules every NPC hold on
-- the car first
local function onRequest(S: Runtime, player: Player, carName: unknown, action: unknown, floor: unknown)
	local car = if type(carName) == "string" then S.cars[carName] else nil
	if car == nil then
		return
	end
	if action == ACTION.Loaded then
		local w = car.arrival
		if w ~= nil and w.ride == floor and (w.players[player] :: Model?) ~= nil then
			w.players[player] = nil
			arrive(S, car)
		end
		return
	end
	local honoured = LiftRules.honoured(action, floor, car.bank.serves, ACTION)
	if honoured == nil or not S.requests.allow(player, honoured, os.clock()) then
		return
	end
	local character = player.Character
	if character == nil or (aboardIn(car)[character] :: BasePart?) == nil then
		return
	end
	local d = car.bank.d
	if honoured == ACTION.Floor then
		overrule(S, car)
		Dispatch.car(d, car.name, floor :: string, S.now())
	elseif honoured == ACTION.Open then
		Dispatch.doorOpen(d, car.name, S.now())
	elseif honoured == ACTION.Close then
		overrule(S, car)
		Dispatch.doorClose(d, car.name, S.now())
	end
end

-- each Heartbeat: the Scan and the tickets every Scan s, then each bank's arrivals, its dispatch's step and events, its
-- cars' state and its call panels
local function heartbeat(S: Runtime)
	local t = S.now()
	if t >= S.nextScan then
		S.nextScan = t + L.Scan
		scan(S)
		tend(S)
	end
	for _, bank in S.banks do
		for _, car in bank.cars do
			arrive(S, car)
		end
		for _, e in Dispatch.step(bank.d, S.now()) do
			onEvent(S, e)
		end
		for _, car in bank.cars do
			publish(S, car)
		end
		callButtons(S, bank)
	end
end

LiftLoop.heartbeat = heartbeat
LiftLoop.onRequest = onRequest
LiftLoop.publish = publish

return table.freeze(LiftLoop)
