--!strict
-- The records the lifts hand to other systems (ServerScriptService.DalbitLifts.Lifts' contract): the tickets
-- Lifts.arrive and Lifts.depart return, the service lift's handle (Lifts.service) and a rack place on it (Slot). Types
-- only, no values and no Roblox API at load, so the offline tests and other systems' modules can name them. Lifts
-- re-exports each under the same name (Lifts.ArriveTicket, ...); State is Dispatch's, a car's state as Dispatch.state
-- reports it.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftTypes. Mirror of studio/lifts/LiftTypes.luau in the project
-- folder.
local Dispatch = require("./Dispatch")

export type State = Dispatch.State

-- a place on the service car's rack (LiftBuild.service's): its shelf part and the Attachment a tray stands on
export type Slot = { part: BasePart, at: Attachment }

-- Lifts.arrive's ticket: the car summoned shut to floor for a party (Lifts' contract has each call's meaning)
export type ArriveTicket = {
	floor: string,
	car: string,
	spots: { CFrame },
	ready: () -> boolean,
	open: () -> boolean,
	aboard: (Vector3) -> boolean,
	stepOut: (number) -> { Vector3 },
	done: () -> (),
}

-- Lifts.depart's ticket: a hall call's car standing open for a party, and its ride to `to` when given
export type DepartTicket = {
	floor: string,
	car: string,
	spots: { CFrame },
	exits: { CFrame },
	holding: () -> boolean,
	aboard: (Vector3) -> boolean,
	inDoor: (BasePart) -> boolean,
	stepIn: (number) -> { Vector3 },
	stepOut: (number) -> { Vector3 },
	release: () -> (),
	gone: () -> boolean,
	close: () -> (),
	landed: (number) -> boolean,
	exiting: () -> boolean,
	out: () -> (),
}

-- the service lift's handle (Lifts.service): its live floors, its car's model and rack places, its state, a hall call
-- (call), a car call (send) and its doors' openings (opened: (floor))
export type ServiceHandle = {
	floors: { string },
	model: Model,
	slots: { Slot },
	state: () -> State,
	call: (string, number?) -> (),
	send: (string) -> (),
	opened: RBXScriptSignal,
}

return table.freeze({})
