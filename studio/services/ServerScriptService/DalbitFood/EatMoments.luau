--!strict
-- What a bite was, said to everyone (brief 74 items 2 and 3; part of the food loop). It hears each bite Eat.onAct
-- reports with its ActInfo (EatHold.ActInfo, the 4th argument), names the bite's moment, pays a PERFECT piece and tells
-- the clients. Pure Luau with no Roblox API: the runtime (EatMomentsWorld) passes its deps in, so tests drive it offline.
--
--   EatMoments.new(deps) -> EatMoments   deps: { react: ToolReact's cfg (Kit.Food.Eat.React with Word), perfectPoints
--       (Kit.Profile.Earn.Perfect), playerOf(char) -> player? (nil for an NPC diner), notePerfect(player) ->
--       string? (the meal's `<mealId>:<n>` for one more PERFECT piece, nil with no meal or at Kit.Profile.Perfect.Cap:
--       FoodMeals.notePerfect), grant(player, id, points) -> boolean (a play grant with no toast), newWrap(player, info) ->
--       boolean (FoodWraps.discover: whether the bite's wrap is a classic the player had not found), fire(char, moment)
--       (BiteMoment to all clients) }
--   onAct(char, act, item, info?)   an act: with no info (a sip, a pick, a pour) nothing is said; a bite by a player gets
--       one Moment through deps.fire. The act is Eat.onAct's listener, so it is spawned apart from the eater
--   EatMoments.perfect(info) -> boolean   whether the bite pays PERFECT: the first bite of a meat Piece graded Perfect, or
--       of a Wrap holding a PERFECT piece (info.perfect). Once per piece, so the cap counts pieces (decision, item 23);
--       a grill side never grades Perfect (BiteRules.grade)
--   EatMoments.reactionOf(info, cfg) -> string?   the Kit.Food.Eat.React.Sounds key the others hear at the eater: Burnt
--       gives Grimace, hot gives Huff, PERFECT gives Nod (cfg.Order), nil for none. It reads ToolReact.of's clip for the
--       bite, so the order of reactions has one home
-- A bite's Moment: NewWrap when it is the first bite of a classic wrap new to the player (its reaction the Sounds key
-- NewWrap), else Perfect when EatMoments.perfect, else Bite. A PERFECT bite is still named Perfect after the meal's cap
-- or with no profile: the cap and the profile limit the pay, never the word. The grant id is
-- EatDepthNames.GRANT.Perfect .. notePerfect's `<mealId>:<n>`, so each piece pays once.
-- Types: Deps, EatMoments. Values: Kit.Food.Eat.React, Kit.Profile.Earn.Perfect.
-- ModuleScript at ServerScriptService.DalbitFood.EatMoments. Mirror of
-- studio/services/ServerScriptService/DalbitFood/EatMoments.luau.
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")
local EatHold = require("./EatHold")
local Hand = require("../../ReplicatedStorage/DalbitFood/Hand")
local ToolReact = require("../../ReplicatedStorage/DalbitFood/ToolReact")

type Inst = any

export type Deps = {
	react: ToolReact.Cfg,
	perfectPoints: number,
	playerOf: (char: Inst) -> Inst?,
	notePerfect: (player: Inst) -> string?,
	grant: (player: Inst, id: string, points: number) -> boolean,
	newWrap: (player: Inst, info: EatHold.ActInfo) -> boolean,
	fire: (char: Inst, moment: EatDepthNames.Moment) -> (),
}
export type EatMoments = {
	onAct: (char: Inst, act: string, item: string?, info: EatHold.ActInfo?) -> (),
}

local MOMENT, GRANT = EatDepthNames.MOMENT, EatDepthNames.GRANT
local NEW_WRAP = EatDepthNames.MOMENT.NewWrap -- the Sounds key of a new wrap's sound is the moment's own name

local EatMomentsModule = {}

function EatMomentsModule.perfect(info: EatHold.ActInfo): boolean
	if info.first ~= true then
		return false
	end
	if info.kind == Hand.ITEM.Piece then
		return info.grade == EatDepthNames.GRADE.Perfect
	end
	return info.kind == Hand.ITEM.Wrap and info.perfect == true
end

function EatMomentsModule.reactionOf(info: EatHold.ActInfo, cfg: ToolReact.Cfg): string?
	local kind = info.kind
	if kind == nil or cfg.ByKind[kind] == nil then
		return nil -- a kind with no food type has no reaction (ToolReact.of would refuse it)
	end
	-- hot is judged by ToolReact against a clock: hotUntil one second past a now of zero is hot, nil is not
	local result = ToolReact.of({
		kind = kind,
		item = nil,
		grade = info.grade :: EatDepthNames.Grade?,
		hotUntil = if info.hot == true then 1 else nil,
		now = 0,
		left = false,
	}, { others = false }, cfg)
	if result.reaction == nil then
		return nil
	end
	for _, name in cfg.Order do
		if cfg.Clips[name].Key == result.reaction then
			return name
		end
	end
	return nil
end

function EatMomentsModule.new(deps: Deps): EatMoments
	local function onAct(char: Inst, _act: string, _item: string?, info: EatHold.ActInfo?)
		if info == nil then
			return
		end
		local player = deps.playerOf(char)
		if player == nil then
			return
		end
		local perfect = EatMomentsModule.perfect(info)
		if perfect then
			local suffix = deps.notePerfect(player)
			if suffix ~= nil then
				deps.grant(player, GRANT.Perfect .. suffix, deps.perfectPoints)
			end
		end
		local moment: EatDepthNames.Moment
		if deps.newWrap(player, info) then
			moment = { kind = MOMENT.NewWrap, reaction = NEW_WRAP }
		else
			moment = {
				kind = if perfect then MOMENT.Perfect else MOMENT.Bite,
				reaction = EatMomentsModule.reactionOf(info, deps.react),
			}
		end
		deps.fire(char, moment)
	end
	return { onAct = onAct }
end

return table.freeze(EatMomentsModule)
