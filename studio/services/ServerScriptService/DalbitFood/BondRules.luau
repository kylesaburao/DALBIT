--!strict
-- STUB (brief 74 S3): one table's bond for a meal, a pure state machine with no Roblox API. Errors "not yet" until S3
-- builds it. FoodBond feeds it events and applies its outputs.
--
--   BondRules.new() -> State   bond 0, no toast yet, no empty glasses, nobody counted as having drunk
--   BondRules.step(state, event, now, cfg) -> Out   applies one event (mutating state) and returns the bond's change and
--       an NPC reaction. Polite (+cfg.Polite each): a pour for another (Poured, not intoOwner); a refill within
--       cfg.RefillSeconds of its glass emptying (Refilled); a diner's first drink after the first toast (Drank, once a
--       diner). Breaches (-cfg.Breach each): a pour into your own glass with others seated (Poured, intoOwner and
--       othersSeated); a glass empty past the window (Tick, once an emptying); a drink before the first toast (Drank,
--       once). Toasted marks the first toast
--   BondRules.moonFor(bond, cap) -> number   the MOON each player's CHECK pays: the bond clamped to 0..cap (decision Q8)
-- Types: State, Event, Out, Cfg. Values: cfg is Kit.Food.Eat.Etiquette with Kit.Profile.Bond (Polite, Breach, Cap).
-- ModuleScript at ServerScriptService.DalbitFood.BondRules. Mirror of
-- studio/services/ServerScriptService/DalbitFood/BondRules.luau.

-- the empty glasses by key to the time each emptied; who has drunk, by diner key
export type State = {
	bond: number,
	toasted: boolean,
	empty: { [string]: number },
	drank: { [string]: boolean },
	breached: { [string]: boolean },
}
export type Event =
	{ kind: "Poured", by: string, intoOwner: boolean, othersSeated: boolean }
	| { kind: "Emptied", glass: string }
	| { kind: "Refilled", glass: string }
	| { kind: "Drank", who: string }
	| { kind: "Toasted" }
	| { kind: "Tick" }
-- delta the bond moved by; react the NPC reaction (an EatDepthNames.NPC_REACT value) to play, if any
export type Out = { delta: number, react: string? }
export type Cfg = { RefillSeconds: number, Polite: number, Breach: number }

local BondRules = {}

function BondRules.new(): State
	error("BondRules.new: not yet")
end

function BondRules.step(_state: State, _event: Event, _now: number, _cfg: Cfg): Out
	error("BondRules.step: not yet")
end

function BondRules.moonFor(_bond: number, _cap: number): number
	error("BondRules.moonFor: not yet")
end

return BondRules
