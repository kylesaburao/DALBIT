--!strict
-- One table's bond for a meal (brief 74 items 9 and 10), a pure state machine with no Roblox API. FoodBond feeds it
-- events and applies its outputs.
--
--   BondRules.new() -> State   bond 0, no toast yet, no empty glasses, nobody counted as having drunk
--   BondRules.step(state, event, now, cfg) -> Out   applies one event (mutating state) and returns the bond's change and
--       an NPC reaction. Polite (+cfg.Polite each): a pour for another (Poured, not intoOwner); a refill within
--       cfg.RefillSeconds of its glass emptying (Refilled); a diner's first drink after the first toast (Drank, once a
--       diner). Breaches (-cfg.Breach each): a pour into your own glass with others seated (Poured, intoOwner and
--       othersSeated); a glass empty past the window (Tick, once an emptying); a drink before the first toast (Drank,
--       once). Toasted marks the first toast. Emptied stamps a glass; a late
--       Refilled earns nothing and ends that emptying. Each glass's emptying and each diner's early drink breach once
--   BondRules.forget(state, glass)   a glass that is gone (cleared from the table): its emptying and its breach are forgotten,
--       so a glass nobody can refill never breaches
--   BondRules.moonFor(bond, cap) -> number   the MOON each player's CHECK pays: the bond clamped to 0..cap (decision Q8); a solo diner earns it the same way
-- Types: State, Event, Out, Cfg. Values: cfg is Kit.Food.Eat.Etiquette with Kit.Profile.Bond (Polite, Breach, Cap).
-- ModuleScript at ServerScriptService.DalbitFood.BondRules. Mirror of
-- studio/services/ServerScriptService/DalbitFood/BondRules.luau.

local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")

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

local EARLY_PREFIX = "early:"

function BondRules.new(): State
	return { bond = 0, toasted = false, empty = {}, drank = {}, breached = {} }
end

function BondRules.step(state: State, event: Event, now: number, cfg: Cfg): Out
	local delta = 0
	if event.kind == "Poured" then
		if not event.intoOwner then
			delta = cfg.Polite
		elseif event.othersSeated then
			delta = -cfg.Breach
		end
	elseif event.kind == "Emptied" then
		state.empty[event.glass] = now
		state.breached[event.glass] = nil
	elseif event.kind == "Refilled" then
		local at = state.empty[event.glass]
		if at ~= nil and now - at <= cfg.RefillSeconds and not state.breached[event.glass] then
			delta = cfg.Polite
		end
		state.empty[event.glass] = nil
		state.breached[event.glass] = nil
	elseif event.kind == "Drank" then
		if not state.toasted then
			if not state.breached[EARLY_PREFIX .. event.who] then
				state.breached[EARLY_PREFIX .. event.who] = true
				delta = -cfg.Breach
			end
		elseif not state.drank[event.who] then
			state.drank[event.who] = true
			delta = cfg.Polite
		end
	elseif event.kind == "Toasted" then
		state.toasted = true
	elseif event.kind == "Tick" then
		for glass, at in state.empty do
			if now - at > cfg.RefillSeconds and not state.breached[glass] then
				state.breached[glass] = true
				delta -= cfg.Breach
			end
		end
	end
	state.bond += delta
	local react: string? = nil
	if delta > 0 then
		react = EatDepthNames.NPC_REACT.Laugh
	elseif delta < 0 then
		react = EatDepthNames.NPC_REACT.Tilt
	end
	return { delta = delta, react = react }
end

function BondRules.forget(state: State, glass: string)
	state.empty[glass] = nil
	state.breached[glass] = nil
end

function BondRules.moonFor(bond: number, cap: number): number
	return math.clamp(bond, 0, cap)
end

return BondRules
