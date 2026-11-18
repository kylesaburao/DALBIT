--!strict
-- The reaction a bite earns (brief 74 item 4), pure Luau with no Roblox API.
--
--   ToolReact.of(facts, company, cfg) -> Result   the use gesture, the optional reaction (a second, short track that
--       starts when the use ends), the sound and the word for one bite or sip. The food type is cfg.ByKind[facts.kind]
--       (Crunch, Slurp, Chew, Sip); the grades override it in cfg.Order (Burnt gives Grimace, PERFECT gives Nod: the
--       first that applies wins); a sip with others seated (company.others)
--       layers Aside; facts.left picks each clip's Left key; word is cfg.Word (Kit.Food.Eat.Word.Text) for a PERFECT
--       grade only. use is the type's clip; sound is the reaction's when it has one, else the type's. An unknown kind
--       errors (a Kit.Food.Eat.React.ByKind gap)
--   ToolReact.reaction(grade, order) -> string?   the first name in order that applies, nil when none does
-- Types: Facts, Company, Clip, Cfg, Result. Values: cfg is Kit.Food.Eat.React (ByKind, Order, Clips, Sounds) with Word set from Kit.Food.Eat.Word.Text.
-- ModuleScript at ReplicatedStorage.DalbitFood.ToolReact. Mirror of studio/services/ReplicatedStorage/DalbitFood/ToolReact.luau.
local EatDepthNames = require("./EatDepthNames")

-- the Tool's attributes a bite reads: Hand.ITEM kind, item id, ToolAttr.Grade, whether the player is
-- LEFT-HANDED
export type Facts = {
	kind: string,
	item: string?,
	grade: EatDepthNames.Grade?,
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
	Word: string?,
}
-- use: the Kit.Npc.Anim key of the gesture; reaction: its follow-up clip key; sound: a Kit.Sound.Assets key
export type Result = { use: string, reaction: string?, aside: string?, sound: string, word: string? }

local ToolReact = {}

-- the reaction names Cfg.Order holds, each tied to the fact that makes it apply
local REACTION = table.freeze({ Grimace = "Grimace", Nod = "Nod" })
local SIP = "Sip"
local ASIDE = "Aside"

local function applies(name: string, grade: string?): boolean
	if name == REACTION.Grimace then
		return grade == EatDepthNames.GRADE.Burnt
	elseif name == REACTION.Nod then
		return grade == EatDepthNames.GRADE.Perfect
	end
	return false
end

-- ToolReact.reaction(grade, order) -> string?   the first name in order (Kit.Food.Eat.React.Order) that applies
-- to the bite's grade, nil when none does
function ToolReact.reaction(grade: string?, order: { string }): string?
	for _, name in order do
		if applies(name, grade) then
			return name
		end
	end
	return nil
end

local function clipKey(cfg: Cfg, name: string, left: boolean): string
	local clip = assert(cfg.Clips[name], "ToolReact: no clip " .. name)
	if left then
		return clip.Left
	end
	return clip.Key
end

function ToolReact.of(facts: Facts, company: Company, cfg: Cfg): Result
	local foodType = assert(cfg.ByKind[facts.kind], "ToolReact: no type for kind " .. facts.kind)
	local reaction = ToolReact.reaction(facts.grade, cfg.Order)
	local aside: string? = nil
	if foodType == SIP and company.others then
		aside = clipKey(cfg, ASIDE, facts.left)
	end
	local word: string? = nil
	if facts.grade == EatDepthNames.GRADE.Perfect then
		word = cfg.Word
	end
	local soundKey = if reaction ~= nil and cfg.Sounds[reaction] ~= nil then reaction else foodType
	return {
		use = clipKey(cfg, foodType, facts.left),
		reaction = if reaction ~= nil then clipKey(cfg, reaction, facts.left) else nil,
		aside = aside,
		sound = assert(cfg.Sounds[soundKey], "ToolReact: no sound " .. soundKey),
		word = word,
	}
end

return ToolReact
