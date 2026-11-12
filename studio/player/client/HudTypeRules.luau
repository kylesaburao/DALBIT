--!strict
-- The house text tiers' strength rule and step-down rule (brief 61 items 179 and 186.3; docs/ui-spec/moonlight-hud/
-- components.md section 1.2 and 2 "Text"). Pure Luau, no Roblox API: HudType reads a tier's full look from
-- Kit.Display (HudLook.tier) and applies a strength and the step down here, MoonType applies its own tiers' strengths
-- here, and the offline test (studio/player/tests/hud_type.luau) drives it on Kit.Display's tiers.
--   HudTypeRules.look(full, strength?) -> HudTypes.TierLook   a tier at a strength (HudNames.Strength): Full (default)
--       the tier's own look, Rest its size in the Secondary role, Dim its size in the Disabled role. An unknown
--       strength is the caller's error and raises
--   HudTypeRules.fit(tier, words, width, widthOf, pxOf) -> HudNames.Tier   the tier a text of one line shows at in
--       `width` px (item 186.3: a text steps down one tier before it cuts): `tier` when `words` (as shown, in their
--       case) fit it, else the next tier down (Title to Value, Value to Heading) whether or not they fit there (past
--       it the label cuts them at their end); a tier with no step down stays. widthOf(text, px) measures a one-row
--       text (HudFontMetrics.width), pxOf(tier) is a tier's text size
--   HudTypeRules.stepDown(tier) -> HudNames.Tier?   the tier a tier steps down to (Title to Value, Value to Heading;
--       nil for the rest)
--   HudTypeRules.box(words, px, widthOf) -> number   a label's own box width for one row of `words` (as shown) at px:
--       their width up to the whole px and BOX_SLACK more, so the engine never finds them a sub-pixel wider than
--       their box (a box exactly their width, as AutomaticSize gives, can read as not fitting: the in-Studio overlap
--       gate's TextOverflow on the rail discs' labels and the MOON lists' headings)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudTypeRules. Mirror of studio/player/client/HudTypeRules.luau in the
-- project folder.
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

local Strength, TextRole = HudNames.Strength, HudNames.TextRole

local HudTypeRules = {}

function HudTypeRules.look(full: HudTypes.TierLook, strength: HudNames.Strength?): HudTypes.TierLook
	local s: HudNames.Strength = if strength ~= nil then strength else Strength.Full
	if s == Strength.Full then
		return full
	elseif s == Strength.Rest then
		return { size = full.size, role = TextRole.Secondary }
	elseif s == Strength.Dim then
		return { size = full.size, role = TextRole.Disabled }
	end
	error("HudTypeRules.look: no strength " .. tostring(strength), 2)
end

local Tier = HudNames.Tier

local function stepDown(tier: HudNames.Tier): HudNames.Tier?
	if tier == Tier.Title then
		return Tier.Value
	elseif tier == Tier.Value then
		return Tier.Heading
	end
	return nil
end
HudTypeRules.stepDown = stepDown

function HudTypeRules.fit(
	tier: HudNames.Tier,
	words: string,
	width: number,
	widthOf: (text: string, px: number) -> number,
	pxOf: (tier: HudNames.Tier) -> number
): HudNames.Tier
	local down: HudNames.Tier? = stepDown(tier)
	if down == nil or widthOf(words, pxOf(tier)) <= width then
		return tier
	end
	return down
end

-- px past a label's rounded-up width: one device px, the engine's sub-pixel rounding of a text's advances
local BOX_SLACK = 1

function HudTypeRules.box(words: string, px: number, widthOf: (text: string, px: number) -> number): number
	return math.ceil(widthOf(words, px)) + BOX_SLACK
end

return table.freeze(HudTypeRules)
