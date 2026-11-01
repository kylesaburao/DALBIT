--!strict
-- The lifts' runtime decisions on plain values (ServerScriptService.DalbitLifts.Lifts' pure half beside LiftGeometry's
-- geometry): no Roblox API, every value passed in, so the offline tests (studio/lifts/tests/liftrules.luau) drive them.
-- Lifts re-exports the module as Lifts.Rules and calls these from its Heartbeat, Scan and tickets.
--
--   LiftRules.stateValues(s, names, held) -> { [attr]: value }   the car state attributes LiftClient reads, from a
--       Dispatch.State: names maps each field to its attribute name (LiftNames.Attr), held names the held attribute
--       (Kit.Lifts.HeldAttribute); a value nil in s is absent
--   LiftRules.changes(shown, values) -> { Change }   what to write so the attributes last shown become values: every
--       name whose value differs, then every name shown and absent from values (value nil: cleared)
--   LiftRules.partyKey(floor, way) -> string   a passenger party call's key, "<floor>_<way>" (way: Kit.Lifts.Ways')
--   LiftRules.buttonsWant(calls, doors) -> (open, close, lit)   a car panel's buttons from its state: open while the
--       doors open, close while they close, lit[floor] for each of its car calls
--   LiftRules.honoured(action, floor, serves, actions) -> string?   a rider's HUD request checked: actions.Floor with a
--       string floor serves names, actions.Open or actions.Close; nil for anything else
--   LiftRules.requestGaps(actions, press) -> { [action]: seconds }   LiftRequest's per-player gaps for the shared
--       limiter (DalbitShared.Limiter): press for each HUD action (Floor, Open, Close)
--   LiftRules.letGo(hold, holding, untilEmpty, npcs) -> boolean   whether an NPC hold ticket's hold has ended:
--       holding() false for a Dispatch hold, or no NPC left in the cab for a hold till the party is out
--   LiftRules.ticketStep(expires, shutUntil, now, letGo) -> Step   an NPC ticket each Scan: Finish once its reservation
--       expired, else Unshut once its shut time passed, else Finish when letGo(), else Keep
--   LiftRules.lampCar(known, lamp) -> string?   a party call's car: the one known, else the car its lamp names
--   LiftRules.carFree(s, floor) -> boolean   a car standing at floor, not riding, reserved or kept
--   LiftRules.boardStep(name, lamp, stateOf, floor) -> Board   a party call's car (name, its lamp's text now) to board:
--       Board when it has served the call and stands open there, free; Wait while it has not served it, or opens there;
--       Press when it served the call but left, shut there or is kept (the call is pressed again)
--   LiftRules.pickBank(choices, free, lit) -> bank   a new party call's bank: the last of choices lit that way, else the
--       last with a car free at the floor, else the first
--   LiftRules.shuffle(list, random) -> list   list in a random order, in place (random(i) -> 1..i)
--   LiftRules.byLevel(floors, level) -> floors   floors sorted lowest first, in place
-- Constants: LiftRules.Step (Keep, Unshut, Finish), LiftRules.Board (Board, Wait, Press), LiftRules.UNASSIGNED (a hall
-- lamp lit and not yet locked to a car, Dispatch.hall's and Dispatch.lamp's). Types: StateNames, Actions, Change.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftRules. Mirror of studio/lifts/LiftRules.luau in the project
-- folder.
local Dispatch = require("./Dispatch")

type State = Dispatch.State

local LiftRules = {}

local DOOR = Dispatch.Door

LiftRules.Step = table.freeze({ Keep = "Keep", Unshut = "Unshut", Finish = "Finish" })
LiftRules.Board = table.freeze({ Board = "Board", Wait = "Wait", Press = "Press" })
LiftRules.UNASSIGNED = ""

-- what joins a passenger party call's floor and way in its key
local CALL_JOIN = "_"

-- the attribute names of a car state's fields (LiftNames.Attr's)
export type StateNames = {
	Floor: string,
	Dir: string,
	Riding: string,
	RideFrom: string,
	RideTo: string,
	RideT0: string,
	RideDuration: string,
	DoorState: string,
	DoorT0: string,
	DoorFrom: string,
	DoorDuration: string,
	Loading: string,
}
-- the HUD's request actions (LiftNames.Action's)
export type Actions = { Floor: string, Open: string, Close: string }
-- one attribute write: its name and value (nil clears it)
export type Change = { name: string, value: unknown }

function LiftRules.stateValues(s: State, names: StateNames, held: string): { [string]: unknown }
	return {
		[names.Floor] = s.floor,
		[names.Dir] = s.dir,
		[names.Riding] = s.riding,
		[names.RideFrom] = s.from,
		[names.RideTo] = s.to,
		[names.RideT0] = s.t0,
		[names.RideDuration] = s.duration,
		[names.DoorState] = s.doors,
		[names.DoorT0] = s.doorT0,
		[names.DoorFrom] = s.doorFrom,
		[names.DoorDuration] = s.doorDuration,
		[names.Loading] = s.loading,
		[held] = s.held,
	}
end

function LiftRules.changes(shown: { [string]: unknown }, values: { [string]: unknown }): { Change }
	local out: { Change } = {}
	for name, value in values do
		if shown[name] ~= value then
			table.insert(out, { name = name, value = value })
		end
	end
	for name in shown do
		if values[name] == nil then
			table.insert(out, { name = name, value = nil })
		end
	end
	return out
end

function LiftRules.partyKey(floor: string, way: string): string
	return floor .. CALL_JOIN .. way
end

function LiftRules.buttonsWant(calls: { string }, doors: string): (boolean, boolean, { [string]: boolean })
	local lit: { [string]: boolean } = {}
	for _, key in calls do
		lit[key] = true
	end
	return doors == DOOR.Opening, doors == DOOR.Closing, lit
end

function LiftRules.honoured(action: unknown, floor: unknown, serves: { [string]: boolean }, actions: Actions): string?
	if action == actions.Floor then
		return if type(floor) == "string" and serves[floor] == true then actions.Floor else nil
	elseif action == actions.Open then
		return actions.Open
	elseif action == actions.Close then
		return actions.Close
	end
	return nil
end

function LiftRules.requestGaps(actions: Actions, press: number): { [string]: number }
	return table.freeze({
		[actions.Floor] = press,
		[actions.Open] = press,
		[actions.Close] = press,
	})
end

function LiftRules.letGo(hold: boolean?, holding: () -> boolean, untilEmpty: boolean?, npcs: boolean): boolean
	return (hold == true and not holding()) or (untilEmpty == true and not npcs)
end

function LiftRules.ticketStep(expires: number?, shutUntil: number?, now: number, letGo: () -> boolean): string
	local expired = expires ~= nil and now >= expires
	if not expired and shutUntil ~= nil and now >= shutUntil then
		return LiftRules.Step.Unshut
	elseif expired or letGo() then
		return LiftRules.Step.Finish
	end
	return LiftRules.Step.Keep
end

function LiftRules.lampCar(known: string?, lamp: string?): string?
	if known == nil and lamp ~= nil and lamp ~= LiftRules.UNASSIGNED then
		return lamp
	end
	return known
end

function LiftRules.carFree(s: State, floor: string): boolean
	return not s.reserved and not s.kept and not s.riding and s.floor == floor
end

function LiftRules.boardStep(name: string?, lamp: string?, stateOf: (string) -> State, floor: string): string
	if name == nil or lamp == name then
		return LiftRules.Board.Wait
	end
	local s = stateOf(name)
	local there = LiftRules.carFree(s, floor)
	if there and s.doors == DOOR.Open then
		return LiftRules.Board.Board
	elseif not (there and s.doors == DOOR.Opening) then
		return LiftRules.Board.Press
	end
	return LiftRules.Board.Wait
end

function LiftRules.pickBank<B>(choices: { B }, free: (B) -> boolean, lit: (B) -> boolean): B
	local bank = choices[1]
	for _, b in choices do
		if free(b) then
			bank = b
		end
	end
	for _, b in choices do
		if lit(b) then
			bank = b
		end
	end
	return bank
end

function LiftRules.shuffle<T>(list: { T }, random: (number) -> number): { T }
	for i = #list, 2, -1 do
		local j = random(i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

function LiftRules.byLevel(floors: { string }, level: (string) -> number): { string }
	table.sort(floors, function(a: string, b: string): boolean
		return level(a) < level(b)
	end)
	return floors
end

return table.freeze(LiftRules)
