--!strict
-- STUB (brief 74 S4): which hint is due, pure Luau with no Roblox API. Errors "not yet" until S4 builds it.
--
--   HintRules.due(state, seen) -> HintId?   the first hint, in Kit.Settings.Hints.Ids order, whose trigger holds and that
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

function HintRules.due(_state: State, _seen: { [string]: boolean }): HintId?
	error("HintRules.due: not yet")
end

function HintRules.text(_id: HintId, _device: Device, _words: Words): string
	error("HintRules.text: not yet")
end

return HintRules
