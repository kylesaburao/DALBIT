--!strict
-- Which eating hint is due (brief 74 item 14), pure Luau with no Roblox API.
--
--   HintRules.due(state, seen) -> HintId?   the first hint, in Kit.Settings.Hints.Ids order (the order below, which the tests hold to Kit's), whose trigger holds and that
--       is not in seen: Eat, the first food tool out; Wrap, a cooked piece out with a leaf on the player's plate; Blow,
--       a hot piece out
--   HintRules.text(id, device, words) -> string   a hint's words (Kit.Food.Eat.Hints): Eat's by device
-- Types: State, Device, Words. Seen is the settings flags' reading, { [HintId]: boolean }.
-- ModuleScript at ReplicatedStorage.DalbitFood.HintRules. Mirror of studio/services/ReplicatedStorage/DalbitFood/HintRules.luau.
local EatDepthNames = require("./EatDepthNames")

export type HintId = EatDepthNames.HintId
export type Device = "Keyboard" | "Touch" | "Gamepad"
-- what the client knows: a food tool is out, its kind is a cooked piece, it is hot, a leaf lies on the player's plate
export type State = { toolOut: boolean, cookedPiece: boolean, hot: boolean, leafOnPlate: boolean }
export type Words = { Eat: { [string]: string }, Wrap: string, Blow: string }

local HintRules = {}

local HINT = EatDepthNames.HINT

function HintRules.due(state: State, seen: { [string]: boolean }): HintId?
	if state.toolOut and not seen[HINT.Eat] then
		return HINT.Eat
	elseif state.toolOut and state.cookedPiece and state.leafOnPlate and not seen[HINT.Wrap] then
		return HINT.Wrap
	elseif state.toolOut and state.hot and not seen[HINT.Blow] then
		return HINT.Blow
	end
	return nil
end

function HintRules.text(id: HintId, device: Device, words: Words): string
	if id == HINT.Eat then
		return words.Eat[device]
	elseif id == HINT.Wrap then
		return words.Wrap
	end
	return words.Blow
end

return HintRules
