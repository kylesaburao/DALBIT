--!strict
-- A departing party's ticket and the parties' hall calls (Lifts' split; Lifts' header has the contract, Lifts.depart
-- and Lifts.assignedCar): every party departing one floor one way shares one call on one bank (S.partyCalls), pressed
-- again when its car served it but left, shut there or is kept for a player; the car that stands open for it is held
-- for the party's step in (BoardHold), and with a ride, given the party's car call and held open at the landing
-- (ExitHold). The tickets' records go in S.tickets, which LiftLoop tends each Scan. Each call takes the shared record
-- (S: LiftState.Runtime) as its first argument; this module keeps none of its own.
--   LiftDepart.depart(S, floor, n, timeout, to?, bank?) -> DepartTicket?   Lifts.depart's body
--   LiftDepart.assignedCar(S, floor, dir) -> string?   Lifts.assignedCar's body
-- Kit values: Kit.Lifts (Service.Bank, Service.Floors, Ways, Numbers, BoardHold, ExitHold).
-- ModuleScript at ServerScriptService.DalbitLifts.LiftDepart. Mirror of studio/lifts/LiftDepart.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local Dispatch = require("./Dispatch")
local LiftBanks = require("./LiftBanks")
local LiftBodies = require("./LiftBodies")
local LiftCars = require("./LiftCars")
local LiftGeometry = require("./LiftGeometry")
local LiftRules = require("./LiftRules")
local LiftState = require("./LiftState")
local LiftTypes = require("./LiftTypes")

local L = Kit.Lifts
local DOOR = Dispatch.Door
local inside = LiftBodies.inside
local waitFor, stateOf, shuffled, callKey = LiftState.waitFor, LiftState.stateOf, LiftState.shuffled, LiftState.callKey
local spots, stepOutAt, exitsAt, inDoor = LiftCars.spots, LiftCars.stepOutAt, LiftCars.exitsAt, LiftCars.inDoor

local LiftDepart = {}

type Runtime = LiftState.Runtime
type TicketRec = LiftState.TicketRec
type Call = LiftState.Call
type State = Dispatch.State
type Bank = LiftBanks.Bank
type Car = LiftBanks.Car
type DepartTicket = LiftTypes.DepartTicket

-- presses a party call's hall button on its bank, learning its car when the press locks it to one or a car takes it
-- at once
-- a hall call's lamp while lit and not yet locked to a car (Dispatch.hall's and Dispatch.lamp's)
local UNASSIGNED = LiftRules.UNASSIGNED
local function press(S: Runtime, call: Call)
	call.t0 = S.now()
	local id = Dispatch.hall(call.bank.d, call.floor, call.dir, call.t0)
	call.car = if id ~= UNASSIGNED then id else nil
end

-- the party call at floor way dir, joined: the one parties already wait on, else a new one, pressed: on the service
-- bank when given, else on the passenger bank whose lamp that way is lit (a player's call), else one with a car free
-- there (not riding, reserved or kept), else either (of the banks the tickets ride)
local function joinCall(S: Runtime, floor: string, dir: number, service: Bank?): Call
	local key = callKey(service, floor, dir)
	local joined = S.partyCalls[key]
	if joined ~= nil then
		joined.parties += 1
		return joined
	end
	local bank: Bank
	if service ~= nil then
		bank = service
	else
		bank = LiftRules.pickBank(shuffled(S), function(b: Bank): boolean
			for _, c in b.cars do
				if LiftRules.carFree(stateOf(c), floor) then
					return true
				end
			end
			return false
		end, function(b: Bank): boolean
			return Dispatch.lit(b.d, floor, dir)
		end)
	end
	local call: Call = { key = key, bank = bank, floor = floor, dir = dir, car = nil, t0 = 0, parties = 1 }
	S.partyCalls[key] = call
	press(S, call)
	return call
end

-- a party stops waiting on its call; the call is forgotten once no party waits on it
local function leaveCall(S: Runtime, call: Call)
	call.parties -= 1
	if call.parties == 0 then
		S.partyCalls[call.key] = nil
	end
end

-- the car a party waiting on call boards, or nil while there is none to board: once its locked car has served the
-- call (the lamp no longer names it), that car standing open at the call's floor, not reserved or kept. Its car known
-- from the lamp; one that has served the call but left, shut its doors there or is kept for a player has the call
-- pressed again (that car again, or another).
local BOARD = LiftRules.Board
local function boardable(S: Runtime, call: Call): Car?
	local lamp = Dispatch.lamp(call.bank.d, call.floor, call.dir)
	call.car = LiftRules.lampCar(call.car, lamp)
	local name = call.car
	local step = LiftRules.boardStep(name, lamp, function(id: string): State
		return stateOf(S.cars[id])
	end, call.floor)
	if step == BOARD.Board then
		return S.cars[name :: string]
	elseif step == BOARD.Press then
		press(S, call)
	end
	return nil
end

-- The number (Kit.Lifts.Numbers) of the car the NPC parties' call at floor way dir is locked to (or was served by,
-- while a party still waits for it to open), nil while no party's call waits there or it has no car yet
local function assignedCar(S: Runtime, floor: string, dir: number): string?
	local way = L.Ways[dir]
	local call = if way ~= nil then S.partyCalls[LiftRules.partyKey(floor, way)] else nil
	if call == nil then
		return nil
	end
	call.car = LiftRules.lampCar(call.car, Dispatch.lamp(call.bank.d, floor, dir))
	local name = call.car
	return if name ~= nil then L.Numbers[name] else nil
end

-- Lifts.depart (Lifts' contract: the ticket's meaning)
local function depart(
	S: Runtime,
	floor: string,
	n: number,
	timeout: number,
	to: string?,
	bankName: string?
): DepartTicket?
	assert(bankName == nil or bankName == L.Service.Bank, "Lifts.depart: bank is nil or " .. L.Service.Bank)
	assert(
		bankName == nil
			or (
				table.find(L.Service.Floors, floor) ~= nil
				and to ~= nil
				and to ~= floor
				and table.find(L.Service.Floors, to) ~= nil
			),
		"Lifts.depart: a service ride is between two of Kit.Lifts.Service.Floors"
	)
	local deadline = os.clock() + timeout
	if not waitFor(function()
		return S.ready
	end, deadline) or not S.live[floor] then
		return nil
	end
	local call: Call
	if bankName ~= nil then
		-- the service car's riders: its bank's own call, toward to (both of its live floors)
		local service: Bank? = nil
		for _, bank in S.banks do
			if bank.service then
				service = bank
			end
		end
		if service == nil or not service.serves[floor] or not service.serves[to :: string] then
			return nil
		end
		call = joinCall(S, floor, LiftGeometry.way(service.floors, floor, to), service)
	else
		-- every passenger bank serves the same live floors
		call = joinCall(S, floor, LiftGeometry.way(shuffled(S)[1].floors, floor, to))
	end
	local found: Car? = nil
	waitFor(function()
		found = boardable(S, call)
		return found ~= nil
	end, deadline)
	leaveCall(S, call)
	if found == nil then
		return nil
	end
	local car: Car = found
	-- the party's spots, clear of everyone in the car and of the spots of any other party boarding it; then its hold,
	-- BoardHold at most (none when a rider has just overruled the car's holds: the party boards as the dwell allows)
	local list, points = spots(S, car, floor, n, false)
	local rec: TicketRec
	rec = {
		car = car,
		floor = floor,
		hold = true,
		spots = points,
		unshut = function() end, -- a boarding hold is never held shut
		finish = function()
			if S.tickets[rec] then
				S.tickets[rec] = nil
				Dispatch.unhold(car.bank.d, car.name, rec, S.now())
			end
		end,
	}
	local t = S.now()
	if Dispatch.hold(car.bank.d, car.name, rec, t + L.BoardHold, t) then
		S.tickets[rec] = true
	end
	-- the ride's destination: to, when it is another live floor
	local rides = to ~= nil and to ~= floor and S.live[to] == true
	-- whether the car has left floor or shut its doors there
	local function gone(): boolean
		local s = stateOf(car)
		return s.riding or s.floor ~= floor or s.doors == DOOR.Closed
	end
	-- whether the car stands opening or open at to
	local function openAt(): boolean
		local s = stateOf(car)
		return not s.riding and s.floor == to and (s.doors == DOOR.Opening or s.doors == DOOR.Open)
	end
	local held: TicketRec? = nil
	local ticket: DepartTicket
	ticket = {
		floor = floor,
		car = car.name,
		spots = list,
		exits = {},
		holding = function(): boolean
			return S.tickets[rec] ~= nil and Dispatch.holding(car.bank.d, car.name, rec)
		end,
		aboard = function(p: Vector3): boolean
			return inside(car.cab, p)
		end,
		inDoor = function(root: BasePart): boolean
			return inDoor(car, root)
		end,
		stepIn = function(k: number): { Vector3 }
			local out = stepOutAt(car, floor, k, n)
			local back = {}
			for i = #out, 1, -1 do
				table.insert(back, out[i])
			end
			return back
		end,
		stepOut = function(k: number): { Vector3 }
			assert(rides, "Lifts: a depart ticket steps out only at the floor it rides to")
			return stepOutAt(car, to :: string, k, n)
		end,
		release = function()
			rec.finish()
		end,
		gone = gone,
		close = function()
			rec.finish()
			if rides then
				Dispatch.car(car.bank.d, car.name, to :: string, S.now()) -- the party's ride down, lit as theirs
			end
			local until_ = os.clock() + timeout
			Dispatch.doorClose(car.bank.d, car.name, S.now())
			waitFor(gone, until_)
		end,
		landed = function(limit: number): boolean
			if not rides then
				return false
			end
			if not waitFor(openAt, os.clock() + limit) then
				return false
			end
			-- held open till no NPC is left in the cab, ExitHold at most; the landing points in front of the doors for
			-- any guest still in the car once they stop standing open (ticket.exiting)
			local exit: TicketRec
			exit = {
				car = car,
				floor = to :: string,
				hold = true,
				untilEmpty = true,
				unshut = function() end, -- a landed hold is never held shut
				finish = function()
					if S.tickets[exit] then
						S.tickets[exit] = nil
						Dispatch.unhold(car.bank.d, car.name, exit, S.now())
					end
				end,
			}
			held = exit
			ticket.exits = exitsAt(car, to :: string, n)
			local tHold = S.now()
			if Dispatch.hold(car.bank.d, car.name, exit, tHold + L.ExitHold, tHold) then
				S.tickets[exit] = true
			end
			return true
		end,
		exiting = function(): boolean
			return held ~= nil and openAt()
		end,
		out = function()
			if held ~= nil then
				held.finish()
			end
		end,
	}
	return ticket
end

LiftDepart.depart = depart
LiftDepart.assignedCar = assignedCar

return table.freeze(LiftDepart)
