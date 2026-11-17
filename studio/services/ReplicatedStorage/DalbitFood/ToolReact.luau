--!strict
-- STUB (brief 74 S1): the reaction a bite earns, pure Luau with no Roblox API. Errors "not yet" until S1 builds it.
--
--   ToolReact.of(facts, company, cfg) -> Result   the use gesture, the optional reaction (a second, short track that
--       starts when the use ends), the sound and the word for one bite or sip. The food type is cfg.ByKind[facts.kind]
--       (Crunch, Slurp, Chew, Sip); the grades override it in cfg.Order (Burnt gives Grimace, hot gives Huff, PERFECT
--       gives Nod: the first that applies wins); a sip with others seated (company.others) layers Aside; facts.left picks
--       each clip's Left key; word is Kit.Food.Eat.Word.Text for PERFECT only
-- Types: Facts, Company, Clip, Cfg, Result. Values: cfg is Kit.Food.Eat.React (ByKind, Order, Clips, Sounds).
-- ModuleScript at ReplicatedStorage.DalbitFood.ToolReact. Mirror of studio/services/ReplicatedStorage/DalbitFood/ToolReact.luau.
local EatDepthNames = require("./EatDepthNames")

-- the Tool's attributes a bite reads: Hand.ITEM kind, item id, ToolAttr.Grade, ToolAttr.HotUntil (server time), now,
-- whether the player is LEFT-HANDED
export type Facts = {
	kind: string,
	item: string?,
	grade: EatDepthNames.Grade?,
	hotUntil: number?,
	now: number,
	left: boolean,
}
-- the diners at the eater's table besides them (players and NPCs seated)
export type Company = { others: boolean }
export type Clip = { Key: string, Left: string }
export type Cfg = {
	ByKind: { [string]: string },
	Order: { string },
	Clips: { [string]: Clip },
	Sounds: { [string]: string },
}
-- use: the Kit.Npc.Anim key of the gesture; reaction: its follow-up clip key; sound: a Kit.Sound.Assets key
export type Result = { use: string, reaction: string?, aside: string?, sound: string, word: string? }

local ToolReact = {}

function ToolReact.of(_facts: Facts, _company: Company, _cfg: Cfg): Result
	error("ToolReact.of: not yet")
end

return ToolReact
