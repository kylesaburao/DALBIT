--!strict
-- SeatToolRules: the seated tools' state machine (brief 74 item 35; docs/detail-notes/74/two-tools-contract.md section
-- 1). Pure Luau with no Roblox API, so the offline test (tests/seat_tool_rules.luau) drives every state and event once.
-- Seated at a table, a player holds CHOPSTICKS on the hotbar, and SCISSORS too where the table has a grill (the user,
-- brief 74 item 39); off every seat, neither. One event covers every way onto a seat (Sat, with the table's key and
-- whether it has a grill) and one every way off it (Stood: standing, jumping, death, a teleport, leaving).
--
--   States: Away (no seat tools), Seated (at key, holding gear).
--   Events: Sat(key, grill), Stood.
--   Transitions (STEP): Away + Sat -> Seated, give want; Seated + Sat -> Seated at the new key, give what it wants and
--   the player lacks, take what it doesn't want; Seated + Stood -> Away, take all; Away + Stood -> Away, nothing. A
--   malformed event (an unknown kind, a Sat with no key) keeps the state and moves nothing; the caller warns.
--
--   SeatToolRules.STATE, SeatToolRules.EVENT     the state and event kinds by name
--   SeatToolRules.away() -> State                the start: no seat, no tools
--   SeatToolRules.want(grill) -> { Gear }        the seat tools a seat gives (ToolNames.GEAR values, CHOPSTICKS first)
--   SeatToolRules.step(state, event, have?) -> Step   the next state and the tools to give and take; have (the tools
--                                                the player still holds, default the state's) lets a caller whose
--                                                Tools went with an old character give them again
-- Types: Gear, StateKind, EventKind, State, Event, Step.
-- ModuleScript at ServerScriptService.DalbitFood.SeatToolRules. Mirror of
-- studio/services/ServerScriptService/DalbitFood/SeatToolRules.luau.
local ToolNames = require("../../ReplicatedStorage/DalbitFood/ToolNames")

export type Gear = ToolNames.SeatGear
export type StateKind = "Away" | "Seated"
export type EventKind = "Sat" | "Stood"
export type State = { kind: StateKind, key: string?, gear: { Gear } }
export type Event = { kind: EventKind, key: string?, grill: boolean? }
export type Step = { state: State, give: { Gear }, take: { Gear } }

local SeatToolRules = {}

-- the kinds, typed here once (a frozen table's fields read back as plain strings)
local AWAY: StateKind, SEATED: StateKind = "Away", "Seated"
local SAT: EventKind, STOOD: EventKind = "Sat", "Stood"
SeatToolRules.STATE = table.freeze({ Away = AWAY, Seated = SEATED })
SeatToolRules.EVENT = table.freeze({ Sat = SAT, Stood = STOOD })

local CHOPSTICKS: Gear, SCISSORS: Gear = ToolNames.GEAR.Chopsticks :: Gear, ToolNames.GEAR.Scissors :: Gear

function SeatToolRules.away(): State
	return { kind = AWAY, key = nil, gear = {} }
end

function SeatToolRules.want(grill: boolean): { Gear }
	if grill then
		return { CHOPSTICKS, SCISSORS }
	end
	return { CHOPSTICKS }
end

-- the gear in a and not in b, in a's order
local function without(a: { Gear }, b: { Gear }): { Gear }
	local out: { Gear } = {}
	for _, g in a do
		if table.find(b, g) == nil then
			table.insert(out, g)
		end
	end
	return out
end

-- every transition moves to a set of tools: the step gives what the player lacks and takes what it no longer wants
local function toward(kind: StateKind, key: string?, want: { Gear }, have: { Gear }): Step
	return {
		state = { kind = kind, key = key, gear = table.clone(want) },
		give = without(want, have),
		take = without(have, want),
	}
end

-- the transition table: each event's next state and the tools it wants, whatever the state now (Away and Seated
-- alike: a Sat while seated is a move to another seat, a Stood while away changes nothing)
local STEP: { [string]: (event: Event) -> (StateKind, string?, { Gear }) } = {
	[SAT] = function(event: Event)
		return SEATED, event.key, SeatToolRules.want(event.grill == true)
	end,
	[STOOD] = function(_event: Event)
		return AWAY, nil, {}
	end,
}

function SeatToolRules.step(state: State, event: Event, have: { Gear }?): Step
	local rule = STEP[event.kind]
	local held = if have ~= nil then have else state.gear
	if rule == nil or (event.kind == SAT and event.key == nil) then
		return toward(state.kind, state.key, state.gear, held) -- a malformed event keeps the state
	end
	local kind, key, want = rule(event)
	return toward(kind :: StateKind, key, want, held)
end

return table.freeze(SeatToolRules)
