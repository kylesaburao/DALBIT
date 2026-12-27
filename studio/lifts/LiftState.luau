--!strict
-- The lifts' runtime state (Lifts' split, docs/ops/architecture.md P6 and P7): every value the runtime's modules share,
-- in one record a require of Lifts makes once (LiftState.new) and hands to LiftCars, LiftLoop, LiftArrive and
-- LiftDepart. Owner: Lifts (ServerScriptService.DalbitLifts.Lifts). No module keeps state of its own, so each require
-- of Lifts runs on its own record.
--
-- The rule: every reader reads a field through the record (S.banks, S.ready), never a local copy of it, since Lifts.start
-- replaces some (banks, halls) and others change as the lifts run (started, ready, clock, nextScan, serviceHandle).
--
-- Fields, each with its writer:
--   started, ready     -- Lifts.start: started at its call, ready once the banks run
--   live               -- floor key -> true for Moonlight's floors the lifts serve (the tickets'); Lifts.start
--   banks, cars        -- the banks Lifts runs (LiftBanks') and car name -> its record; Lifts.start
--   halls              -- ReplicatedStorage.DalbitLifts' HallsName Configuration (LiftConfig.make); Lifts.start
--   tickets            -- NPC ticket record -> true; LiftArrive and LiftDepart add and end them
--   partyCalls         -- callKey -> its Call: every party departing one floor one way shares one call, on one passenger
--                      -- bank, or on the service bank for its riders; LiftDepart
--   carried            -- player -> how a ride's move carried them; LiftCars (moveTo, setOut, rescue, forgetRider) and
--                      -- LiftLoop (RideStart)
--   clock              -- the last time handed to the dispatches; now
--   nextScan           -- when the next Scan runs; LiftLoop.heartbeat
--   serviceHandle      -- Lifts.service's handle once made; Lifts.service
--   requests           -- LiftRequest's per-player limiter (LiftLoop.onRequest), keyed by the action; Lifts.start drops
--                      -- a leaving player's record
--   now()              -- the server clock, never going backwards (Dispatch asserts it), made once per record so the
--                      -- one function is handed to LiftBanks and every Dispatch call. Every Dispatch call reads it at
--                      -- the call: a time read earlier is never passed on, since any call in between (a ticket's
--                      -- finish) may have handed the dispatch a later one
--
--   LiftState.new() -> Runtime                    the record, empty and not started
--   LiftState.waitFor(done, deadline) -> boolean  waits until done() or the os.clock deadline, polling every Scan
--   LiftState.stateOf(car) -> State               the car's Dispatch.state
--   LiftState.aboardIn(car, roster?) -> { [Model]: BasePart }   everyone aboard car (LiftBodies.aboardIn, at the car's floor);
--       roster supplied only during a synchronous scan, otherwise read afresh.
--       While a moving car (Kit.Lifts.Kind.Moving) rides, the players aboard as it started (car.boarded) who are still
--       live characters: their clients carry them with the gliding car, which the server leaves at its start floor
--   LiftState.callKey(service, floor, dir) -> string   a party call's key (LiftDepart's joinCall, LiftLoop's HallServed)
--   LiftState.shuffled(S) -> { Bank }             the banks 6a's tickets ride, in a random order
-- Types: Runtime, TicketRec, Call, Carried. Kit values: Kit.Lifts (Scan, Ways, hallName, RequestGap, Kind).
-- ModuleScript at ServerScriptService.DalbitLifts.LiftState. Mirror of studio/lifts/LiftState.luau in the project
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
local LiftGeometry = require("./LiftGeometry")
local LiftRules = require("./LiftRules")
local LiftTypes = require("./LiftTypes")
-- the shared limiter and its warning, from their fixed paths (types only, never run)
type LimiterApi = typeof(require(ReplicatedStorage.DalbitShared.Limiter))
type SayOnceApi = typeof(require(ReplicatedStorage.DalbitShared.SayOnce))
local shared = ReplicatedStorage:WaitForChild(N.Module.Shared)
local Limiter = require(shared:WaitForChild(N.Module.Limiter)) :: LimiterApi
local SayOnce = require(shared:WaitForChild(N.Module.SayOnce)) :: SayOnceApi

local L = Kit.Lifts
local ACTION = N.Action

local LiftState = {}

type State = Dispatch.State
type Bank = LiftBanks.Bank
type Car = LiftBanks.Car
type Point = LiftGeometry.Point
-- an NPC ticket's record (tend, overrule, spots): its car and floor, and as it applies: expires (an arrival's
-- reservation's end), shutUntil (when a car held shut opens) and unshut, hold (a hold on the doors, Dispatch.hold's
-- key), untilEmpty (held till no NPC is in the cab), spots (the plan points it gave out); finish ends it
export type TicketRec = {
	car: Car,
	floor: string,
	expires: number?,
	shutUntil: number?,
	hold: boolean?,
	untilEmpty: boolean?,
	spots: { Point }?,
	lost: boolean?, -- an arrival's car was taken by a player's hall call (Dispatch's Unreserved): it is not this one's
	finish: () -> (),
	unshut: () -> (),
}
-- a party call (joinCall): its key, bank, floor and way, its car's name once known, when it was last pressed and how
-- many parties wait on it
export type Call = { key: string, bank: Bank, floor: string, dir: number, car: string?, t0: number, parties: number }
-- a player carried by a ride's move: the car, the floor it carried them to and their root in its Cab's frame
export type Carried = { car: Car, floor: string, offset: CFrame }
-- the shared Limiter's record for players (DalbitShared.Limiter's Limiter<Player>)
type Requests = { allow: (who: Player, act: string, now: number) -> boolean, forget: (who: Player) -> () }
export type Runtime = {
	started: boolean,
	ready: boolean,
	live: { [string]: boolean },
	banks: { Bank },
	cars: { [string]: Car },
	tickets: { [TicketRec]: boolean },
	partyCalls: { [string]: Call },
	carried: { [Player]: Carried },
	halls: Configuration?,
	clock: number,
	nextScan: number,
	serviceHandle: LiftTypes.ServiceHandle?,
	requests: Requests,
	now: () -> number,
}

function LiftState.new(): Runtime
	local S: Runtime
	S = {
		started = false,
		ready = false,
		live = {},
		banks = {},
		cars = {},
		tickets = {},
		partyCalls = {},
		carried = {},
		halls = nil,
		clock = 0,
		nextScan = 0,
		serviceHandle = nil,
		requests = Limiter.new(LiftRules.requestGaps(ACTION, L.RequestGap), SayOnce.new(warn)),
		now = function(): number
			S.clock = math.max(S.clock, workspace:GetServerTimeNow())
			return S.clock
		end,
	}
	return S
end

-- waits until done() or the os.clock deadline, polling every Scan; whether done() came true
function LiftState.waitFor(done: () -> boolean, deadline: number): boolean
	while not done() do
		if os.clock() >= deadline then
			return false
		end
		task.wait(L.Scan)
	end
	return true
end

-- everyone aboard car: model -> root (LiftBodies.aboardIn, at the car's floor); while a moving car rides, its boarded
-- players still live (in the game, alive, on the same character)
function LiftState.aboardIn(car: Car, roster: { Player }?): { [Model]: BasePart }
	local boarded = car.boarded
	if car.bank.kind == L.Kind.Moving and boarded ~= nil and Dispatch.state(car.bank.d, car.name).riding then
		local out: { [Model]: BasePart } = {}
		for model in boarded do
			local humanoid, root = LiftBodies.rootOf(if model.Parent ~= nil then model else nil)
			local player = Players:GetPlayerFromCharacter(model)
			if player ~= nil and humanoid ~= nil and humanoid.Health > 0 and root ~= nil then
				out[model] = root
			end
		end
		return out
	end
	return LiftBodies.aboardIn(car.cab, car.shaft, car.at, car.bank.levels[car.at], car.bank.frame, roster)
end

function LiftState.stateOf(car: Car): State
	return Dispatch.state(car.bank.d, car.name)
end

-- a party call's key: "<floor>_<Ways[dir]>" on the passenger banks (one call across both, Lifts.assignedCar's), the
-- service bank's lamp name (Kit.Lifts.hallName) for its riders, which Lifts.assignedCar never reads
function LiftState.callKey(service: Bank?, floor: string, dir: number): string
	return if service ~= nil then L.hallName(service.name, floor, dir) else LiftRules.partyKey(floor, L.Ways[dir])
end

-- the banks 6a's tickets ride, in a random order
function LiftState.shuffled(S: Runtime): { Bank }
	local list: { Bank } = {}
	for _, bank in S.banks do
		if bank.tickets then
			table.insert(list, bank)
		end
	end
	return LiftRules.shuffle(list, math.random)
end

return table.freeze(LiftState)
