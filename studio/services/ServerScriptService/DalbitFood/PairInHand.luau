--!strict
-- PairInHand: whether a diner's hand holds a pair of chopsticks, so the table's own laid pair hides (brief 74 item 39d;
-- docs/detail-notes/74/two-tools-contract.md section 2). Pure Luau, driven by tests/pair_in_hand.luau. A hand holds a
-- pair from two sources, and the pair is held while either is on:
--   Seat  the seat CHOPSTICKS Tool is out (ToolWorld's gripSeatTool and letGoSeatTool)
--   Load  a food rides on the chopsticks: the character's HeldKind (EatWorld.setHeld) is a food, which Hand.utensilFor
--         gives the chopsticks (not a drink, a dish or a photocard)
-- The tracker keeps each holder's sources and says when the held state changes; the caller (Eat.connect's world.pairIn)
-- passes that to Setting.pairHeld, which marks the diner's laid chopsticks Kit.Food.Detail.Attr.Held.
--
--   PairInHand.SOURCE                     { Seat, Load }
--   PairInHand.loadOnPair(kind) -> boolean   a HeldKind (a Hand.ITEM kind's name, or nil for none) that rides on chopsticks
--   PairInHand.new() -> Tracker
--   Tracker.set(who, source, on) -> boolean?   the source on or off for the holder; the new held state when it changed,
--       else nil
--   Tracker.held(who) -> boolean
--   Tracker.forget(who) -> boolean?        every source off for the holder; the new held state when it changed, else nil
-- Types: Source, Tracker.
-- ModuleScript at ServerScriptService.DalbitFood.PairInHand.
local Hand = require("../../ReplicatedStorage/DalbitFood/Hand")

export type Source = "Seat" | "Load"
export type Tracker = {
	set: (who: any, source: Source, on: boolean) -> boolean?,
	held: (who: any) -> boolean,
	forget: (who: any) -> boolean?,
}

local PairInHand = {}

PairInHand.SOURCE = table.freeze({
	Seat = "Seat" :: Source,
	Load = "Load" :: Source,
})

function PairInHand.loadOnPair(kind: string?): boolean
	if kind == nil then
		return false
	end
	local item: Hand.ItemKind? = Hand.itemKind(kind)
	return item ~= nil and Hand.utensilFor(item) == Hand.UTENSIL.Chopsticks
end

function PairInHand.new(): Tracker
	local on: { [any]: { [string]: boolean } } = {}
	setmetatable(on, { __mode = "k" })

	local function held(who: any): boolean
		local sources = on[who]
		if sources == nil then
			return false
		end
		for _, isOn in sources do
			if isOn then
				return true
			end
		end
		return false
	end

	local function set(who: any, source: Source, isOn: boolean): boolean?
		local before = held(who)
		local sources = on[who]
		if sources == nil then
			sources = {}
			on[who] = sources
		end
		sources[source] = isOn
		local after = held(who)
		return if after ~= before then after else nil
	end

	local function forget(who: any): boolean?
		local before = held(who)
		on[who] = nil
		return if before then false else nil
	end

	return { set = set, held = held, forget = forget }
end

return table.freeze(PairInHand)
