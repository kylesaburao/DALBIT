--!strict
-- What a bite shows and sounds like to everyone nearby (brief 74 items 2 and 4), pure Luau with no Roblox API, so
-- the offline test (tests/eat_fx_rules.luau) drives it with its own values. EatFxClient is the glue.
--   The BiteMoment remote (server to every client: (character, moment)) carries what a bite was. A client parses it
-- (a character Model, a kind in EatDepthNames.MOMENT, a reaction that is a Kit.Food.Eat.React.Sounds key), shows the
-- PERFECT word over the eater within the word's distance and plays the bite's sound at the eater:
--   - the eater's own client already played its use's and reaction's sounds when it pressed (HandTools), so it hears
--     only what only the server knows, a NEW WRAP's;
--   - everyone else hears the moment's reaction sound, or a NEW WRAP's.
--
--   EatFxRules.parse(isModel, raw, sounds) -> Moment?        nil for a character that is no Model, a non-table raw, an
--                                                            unknown kind; a reaction not a key of `sounds` is dropped
--   EatFxRules.soundKey(moment, own, newWrapKey) -> string?   the React.Sounds key to play at the eater, nil for none
--   EatFxRules.soundShare(moment, wordVolume) -> number       the share of the pick's own volume: a PERFECT bite's
--                                                            (wordVolume), else 1
--   EatFxRules.wordShown(distance, reach) -> boolean          whether an eater `distance` studs away shows the word
-- Types: Moment (EatDepthNames'). Values: sounds is Kit.Food.Eat.React.Sounds; wordVolume and reach are
-- Kit.Food.Eat.Word's Volume and Distance.
-- ModuleScript at ReplicatedStorage.DalbitFood.EatFxRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/EatFxRules.luau.
local EatDepthNames = require("./EatDepthNames")

export type Moment = EatDepthNames.Moment

local EatFxRules = {}

local MOMENT = EatDepthNames.MOMENT
local KIND_KEY = "kind"
local REACTION_KEY = "reaction"

function EatFxRules.parse(isModel: boolean, raw: any, sounds: { [string]: string }): Moment?
	if not isModel or type(raw) ~= "table" then
		return nil
	end
	local kind = raw[KIND_KEY]
	if kind ~= MOMENT.Perfect and kind ~= MOMENT.NewWrap and kind ~= MOMENT.Bite then
		return nil
	end
	local reaction = raw[REACTION_KEY]
	return {
		kind = kind,
		reaction = if type(reaction) == "string" and sounds[reaction] ~= nil then reaction else nil,
	}
end

function EatFxRules.soundKey(moment: Moment, own: boolean, newWrapKey: string): string?
	if moment.kind == MOMENT.NewWrap then
		return newWrapKey
	end
	return if own then nil else moment.reaction
end

function EatFxRules.soundShare(moment: Moment, wordVolume: number): number
	return if moment.kind == MOMENT.Perfect then wordVolume else 1
end

function EatFxRules.wordShown(distance: number, reach: number): boolean
	return distance <= reach
end

return table.freeze(EatFxRules)
