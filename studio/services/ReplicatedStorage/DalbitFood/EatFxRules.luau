--!strict
-- What a bite shows and sounds like to everyone nearby (brief 74 items 1, 2 and 4), pure Luau with no Roblox API, so
-- the offline test (tests/eat_fx_rules.luau) drives it with its own values. EatFxClient is the glue.
--   The BiteMoment remote (server to every client: (character, moment)) carries what a bite was. A client parses it
-- (a character Model, a kind in EatDepthNames.MOMENT, a reaction that is a Kit.Food.Eat.React.Sounds key), shows the
-- PERFECT word over the eater within the word's distance and plays the bite's sound at the eater:
--   - the eater's own client already played its use's and reaction's sounds when it pressed (HandTools), so it hears
--     only what only the server knows, a NEW WRAP's;
--   - everyone else hears the moment's reaction sound, or a NEW WRAP's.
--   Steam shows on a hot piece, on a Tool's copy (its ToolAttr.HotUntil, server time) and on a frozen grill piece laid
-- on a plate (its entry's Grill.ATTR sides and DownAt, not blown cool). Both ask BiteRules.hotAt.
--
--   EatFxRules.parse(isModel, raw, sounds) -> Moment?        nil for a character that is no Model, a non-table raw, an
--                                                            unknown kind; a reaction not a key of `sounds` is dropped
--   EatFxRules.soundKey(moment, own, newWrapKey) -> string?   the React.Sounds key to play at the eater, nil for none
--   EatFxRules.soundShare(moment, wordVolume) -> number       the share of the pick's own volume: a PERFECT bite's
--                                                            (wordVolume), else 1
--   EatFxRules.wordShown(distance, reach) -> boolean          whether an eater `distance` studs away shows the word
--   EatFxRules.toolHotUntil(hotUntil, now) -> number?         the Tool's hot end while it is hot at now, else nil
--   EatFxRules.plateHotUntil(piece, cooledAt, seconds, now) -> number?   a laid grill piece's hot end while it is hot
--   EatFxRules.entryHotUntil(attrs, cooledName, heldName, seconds, now) -> number?   the same for a table entry's attributes
--                                                            (Grill.decode's Class, sides, Frozen and DownAt; its
--                                                            `cooledName` attribute; `heldName` the attribute true
--                                                            while it is in a hand): nil for an entry that is no
--                                                            frozen grill piece, or one held in a hand
-- Types: Moment (EatDepthNames'), Piece (BiteRules'). A held entry is hidden on the table (its Tool steams instead). Values: sounds is Kit.Food.Eat.React.Sounds; wordVolume and reach
-- are Kit.Food.Eat.Word's Volume and Distance; seconds is Kit.Food.Eat.Hot.Seconds.
-- ModuleScript at ReplicatedStorage.DalbitFood.EatFxRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/EatFxRules.luau.
local BiteRules = require("./BiteRules")
local EatDepthNames = require("./EatDepthNames")
local Grill = require("./Grill")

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

function EatFxRules.toolHotUntil(hotUntil: any, now: number): number?
	if type(hotUntil) == "number" and BiteRules.hotAt(hotUntil, nil, now) then
		return hotUntil
	end
	return nil
end

function EatFxRules.plateHotUntil(piece: BiteRules.Piece, cooledAt: any, seconds: number, now: number): number?
	local hotUntil = BiteRules.hotUntil(piece, seconds)
	local cooled = if type(cooledAt) == "number" then cooledAt else nil
	if BiteRules.hotAt(hotUntil, cooled, now) then
		return hotUntil
	end
	return nil
end

function EatFxRules.entryHotUntil(
	attrs: { [string]: any },
	cooledName: string,
	heldName: string,
	seconds: number,
	now: number
): number?
	local piece = Grill.decode(attrs)
	if piece == nil or not piece.frozen or attrs[heldName] == true then
		return nil
	end
	local bite: BiteRules.Piece = {
		class = piece.cls,
		secs1 = piece.secs[1],
		secs2 = piece.secs[2],
		frozen = piece.frozen,
		downAt = piece.downAt,
	}
	return EatFxRules.plateHotUntil(bite, attrs[cooledName], seconds, now)
end

return table.freeze(EatFxRules)
