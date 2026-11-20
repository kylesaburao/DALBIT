--!strict
-- A bite's moment on the hotbar ring (brief 74 item 15), pure Luau with no Roblox API, so the offline test
-- (tests/hotbar_moment.luau) drives it with its own seconds.
--   A PERFECT bite or a NEW WRAP flashes the equipped ring; any other bite pulses it softly. The ring (HotbarRing.ring)
-- draws a moment's level; this decides the kind and how the level falls away. With Reduce Motion on there is no
-- moment at all: the ring holds its lit strength.
--
--   HotbarMoment.kindOf(moment) -> MomentKind   Flash for EatDepthNames.MOMENT.Perfect and NewWrap, Pulse otherwise
--   HotbarMoment.seconds(kind, cfg) -> number   the moment's length: cfg.Flash.Seconds or cfg.Pulse.Seconds
--   HotbarMoment.level(kind, elapsed, cfg, reduceMotion) -> number?   0..1 elapsed seconds after the moment began: 1
--       at its start, easing to 0 at its end (a Pulse's peak is cfg.Pulse.Depth); nil once it is over, with elapsed
--       before it began, or with reduceMotion
-- Types: MomentKind, Cfg. Values: cfg is Kit.Food.Eat (Flash, Pulse); reduceMotion is the player's Kit.House.ReduceMotion.
-- ModuleScript at ReplicatedStorage.DalbitFood.HotbarMoment. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HotbarMoment.luau.
local EatDepthNames = require("./EatDepthNames")
local HotbarRing = require("./HotbarRing")

export type MomentKind = HotbarRing.MomentKind
export type Cfg = { Flash: { Seconds: number }, Pulse: { Seconds: number, Depth: number } }

local HotbarMoment = {}

local KIND = HotbarRing.MOMENT
local MOMENT = EatDepthNames.MOMENT

function HotbarMoment.kindOf(moment: EatDepthNames.MomentKind): MomentKind
	if moment == MOMENT.Perfect or moment == MOMENT.NewWrap then
		return KIND.Flash
	end
	return KIND.Pulse
end

function HotbarMoment.seconds(kind: MomentKind, cfg: Cfg): number
	return if kind == KIND.Flash then cfg.Flash.Seconds else cfg.Pulse.Seconds
end

function HotbarMoment.level(kind: MomentKind, elapsed: number, cfg: Cfg, reduceMotion: boolean): number?
	if reduceMotion or elapsed < 0 then
		return nil
	end
	local length = HotbarMoment.seconds(kind, cfg)
	if length <= 0 or elapsed >= length then
		return nil
	end
	local left = 1 - elapsed / length
	local peak = if kind == KIND.Flash then 1 else cfg.Pulse.Depth
	return peak * left * left
end

return table.freeze(HotbarMoment)
