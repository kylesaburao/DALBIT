--!strict
-- An arriving party's ticket (Lifts' split; Lifts' header has the contract, Lifts.arrive): the car summoned shut to the
-- party's floor (or to the street and ridden up shut), held there till the party stands in it, then opened; a player's
-- hall call that takes the car before it stands ready sends the ticket for another. The ticket's record goes in
-- S.tickets, which LiftLoop tends each Scan. Each call takes the shared record (S: LiftState.Runtime) as its first
-- argument; this module keeps none of its own.
--   LiftArrive.arrive(S, floor, n, timeout, from?) -> ArriveTicket?   Lifts.arrive's body
-- Kit values: Kit.Lifts (OpenHold, SettleHold).
-- ModuleScript at ServerScriptService.DalbitLifts.LiftArrive. Mirror of studio/lifts/LiftArrive.luau in the project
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
local LiftLoop = require("./LiftLoop")
local LiftState = require("./LiftState")
local LiftTypes = require("./LiftTypes")

local L = Kit.Lifts
local DOOR = Dispatch.Door
local inside = LiftBodies.inside
local waitFor, stateOf, shuffled = LiftState.waitFor, LiftState.stateOf, LiftState.shuffled
local spots, stepOutAt = LiftCars.spots, LiftCars.stepOutAt
local publish = LiftLoop.publish

local LiftArrive = {}

type Runtime = LiftState.Runtime
type TicketRec = LiftState.TicketRec
type Car = LiftBanks.Car
type ArriveTicket = LiftTypes.ArriveTicket

-- an arriving party's car: summoned at start on a bank the tickets ride (moved there at once, behind its shut doors),
-- given a car call to floor when start is another floor (the ride up, shut; reserved, it lands shut at floor); nil
-- while no bank has one free
local function summonCar(S: Runtime, start: string, floor: string): Car?
	for _, bank in shuffled(S) do
		local id = Dispatch.summon(bank.d, start, S.now())
		if id ~= nil then
			local car = S.cars[id]
			publish(S, car)
			if start ~= floor then
				Dispatch.car(bank.d, car.name, floor, S.now())
			end
			return car
		end
	end
	return nil
end

-- Lifts.arrive (Lifts' contract: the ticket's meaning)
local function arrive(S: Runtime, floor: string, n: number, timeout: number, from: string?): ArriveTicket?
	local deadline = os.clock() + timeout
	if not waitFor(function()
		return S.ready
	end, deadline) or not S.live[floor] then
		return nil
	end
	-- where the car is summoned: from, when it is another live floor (the car then rides up), else floor
	local start = if from ~= nil and from ~= floor and S.live[from] then from else floor
	local summoned: Car? = nil
	waitFor(function()
		summoned = summonCar(S, start, floor)
		return summoned ~= nil
	end, deadline)
	if summoned == nil then
		return nil
	end
	-- the ticket's car: another one when a player's hall call takes it before it stands ready (standReady)
	local car: Car = summoned
	-- the reservation; shutUntil, once the car stands ready, when it opens (tend); unshut opens it
	local rec: TicketRec
	local function unshut()
		rec.shutUntil = nil
		Dispatch.open(car.bank.d, car.name, S.now())
	end
	rec = {
		car = car,
		floor = floor,
		expires = os.clock() + timeout + L.OpenHold,
		shutUntil = nil,
		unshut = unshut,
		finish = function()
			if S.tickets[rec] then
				S.tickets[rec] = nil
				if rec.lost == true then
					return -- its car went to a player's call, and no other came: there is nothing to let go
				end
				if rec.shutUntil ~= nil then
					unshut() -- a car held shut for its party never ends shut with it
				end
				Dispatch.release(car.bank.d, car.name, S.now())
			end
		end,
	}
	S.tickets[rec] = true
	local ticket: ArriveTicket
	local isReady = false
	local function standReady(): boolean
		if isReady then
			return true
		end
		isReady = waitFor(function()
			if S.tickets[rec] == nil then
				return true
			end
			local s = stateOf(car)
			if rec.lost == true or not s.reserved then
				-- taken by a player's hall call (its Unreserved maybe not yet heard): the party waits for another car
				rec.lost = true
				local again = summonCar(S, start, floor)
				if again ~= nil then
					car, rec.car, rec.lost, ticket.car = again, again, nil, again.name
				end
				return false
			end
			return not s.riding and s.floor == floor and s.doors == DOOR.Closed
		end, os.clock() + timeout) and S.tickets[rec] ~= nil
		if not isReady then
			-- the car never stood at floor for the party (or the ticket ended first): no spots, and the car is let go
			ticket.spots = {}
			rec.finish()
			return false
		end
		-- firm: no player's hall call takes the car now the party is set in it; held shut till open, the ticket's timeout
		-- at most (then it opens as if open were called)
		Dispatch.firm(car.bank.d, car.name, S.now())
		rec.shutUntil = os.clock() + timeout + L.SettleHold
		ticket.spots = spots(S, car, floor, n, true)
		return true
	end
	ticket = {
		floor = floor,
		car = car.name,
		spots = spots(S, car, floor, n, true),
		ready = standReady,
		open = function(): boolean
			if not standReady() then
				return false
			end
			local shutUntil = rec.shutUntil
			if shutUntil ~= nil then
				rec.shutUntil = math.min(shutUntil, os.clock() + L.SettleHold)
			end
			local opened = waitFor(function()
				local s = stateOf(car)
				return s.floor == floor and s.doors == DOOR.Open
			end, os.clock() + timeout)
			if not opened then
				ticket.spots = {}
			end
			return opened
		end,
		aboard = function(p: Vector3): boolean
			return inside(car.cab, p)
		end,
		stepOut = function(k: number): { Vector3 }
			return stepOutAt(car, floor, k, n)
		end,
		done = function()
			rec.finish()
		end,
	}
	return ticket
end

LiftArrive.arrive = arrive

return table.freeze(LiftArrive)
