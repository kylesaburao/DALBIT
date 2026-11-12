--!strict
-- The house Text primitive (brief 61 item 179; docs/ui-spec/moonlight-hud/components.md section 2 "Text"): a text on
-- one of the seven tiers (Kit.Display.TextTiers: Figure, Title, Value, Action, Heading, Meta, Control) at a strength,
-- made and set through HudText, which stays the only text maker. A tier's size and role are Kit.Display's
-- Tier<Name>Size and Tier<Name>Role (HudLook.tier); a strength is HudTypeRules.look's (pure, offline tested).
-- API (HudTypes.TypeApi):
--   HudType.text(parent, spec: HudTypes.TextSpec) -> TextLabel   one line on spec.tier at spec.strength (default Full),
--       its words in capitals unless spec.keep (a HudText.Keep reason), aligned spec.align (default Left); clear, as
--       wide and tall as its words (AutomaticSize XY): you set Position, AnchorPoint and LayoutOrder
--   HudType.set(label, spec)          new words, tier and strength on a text HudType.text made; a tier of another text
--       size rescales it (HudText.scale, the made size's ratio)
--   HudType.look(tier, strength?) -> HudTypes.TierLook   a tier's text size name and text role at a strength
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudType. Mirror of studio/player/client/HudType.luau in the project
-- folder.
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local HudTypeRules = require("./HudTypeRules")
local HudTypes = require("./HudTypes")

-- the tier a text was made on (an attribute on it), so set can rescale it to another tier's size
local ATTR = table.freeze({ Tier = "HudTypeTier" })
-- a text size's px: Kit.Display's <Size>TextSize
local SIZE_SUFFIX = "TextSize"

local ALIGN: { [HudNames.Align]: Enum.TextXAlignment } = table.freeze({
	[HudNames.Align.Left] = Enum.TextXAlignment.Left,
	[HudNames.Align.Right] = Enum.TextXAlignment.Right,
})

-- each tier by its name, so the attribute's string is checked against HudNames
local T = HudNames.Tier
local TIER_LIST: { HudNames.Tier } = { T.Figure, T.Title, T.Value, T.Action, T.Heading, T.Meta, T.Control }
local TIERS: { [string]: HudNames.Tier } = {}
for _, tier: HudNames.Tier in TIER_LIST do
	TIERS[tier] = tier
end
table.freeze(TIERS)

local function look(tier: HudNames.Tier, strength: HudNames.Strength?): HudTypes.TierLook
	return HudTypeRules.look(HudLook.tier(tier), strength)
end

local function align(label: TextLabel, a: HudNames.Align?)
	label.TextXAlignment = ALIGN[if a ~= nil then a else HudNames.Align.Left]
end

local function text(parent: Instance, spec: HudTypes.TextSpec): TextLabel
	local l = look(spec.tier, spec.strength)
	local keep = spec.keep
	local opts: HudText.Options = { text = spec.text, size = l.size, role = l.role, keep = keep }
	local label: TextLabel = HudText.new("TextLabel", nil, opts)
	label.AutomaticSize = Enum.AutomaticSize.XY
	align(label, spec.align)
	label:SetAttribute(ATTR.Tier, spec.tier)
	label.Parent = parent
	return label
end

local function px(size: HudNames.TextSizeName): number
	return HudLook.number(size .. SIZE_SUFFIX)
end

local function set(label: TextLabel, spec: HudTypes.TextSpec)
	local l = look(spec.tier, spec.strength)
	local madeName = label:GetAttribute(ATTR.Tier)
	local made: HudNames.Tier? = if type(madeName) == "string" then TIERS[madeName] else nil
	if made ~= nil then
		HudText.scale(label, px(l.size) / px(HudLook.tier(made).size))
	else
		warn("HudType.set: " .. label:GetFullName() .. " wasn't made by HudType.text; its size stays as it is")
	end
	HudText.role(label, l.role)
	HudText.text(label, spec.text)
	align(label, spec.align)
end

local HudType: HudTypes.TypeApi = table.freeze({ text = text, set = set, look = look })

return HudType
