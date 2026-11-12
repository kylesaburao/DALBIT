--!strict
-- The house Text primitive (brief 61 items 179 and 184; docs/ui-spec/moonlight-hud/components.md section 2 "Text"), a
-- Fusion component: a text on one of the seven tiers (Kit.Display.TextTiers: Figure, Title, Value, Action, Heading,
-- Meta, Control) at a strength. HudText makes the label and sets its words, size and role (it stays the only text
-- maker); the component follows its spec state through a Fusion Observer. A tier's size and role are Kit.Display's
-- Tier<Name>Size and Tier<Name>Role (HudLook.tier); a strength is HudTypeRules.look's (pure, offline tested).
-- API (HudProps.TypeApi):
--   HudType.Label(scope, { spec: UsedAs<HudTypes.TextSpec> }) -> TextLabel   one line on spec.tier at spec.strength
--       (default Full), its words in capitals unless spec.keep (a HudText.Keep reason, fixed at the first spec), aligned
--       spec.align (default Left); clear, as wide and tall as its words (AutomaticSize XY). A spec of another tier
--       rescales it (HudText.scale, the ratio of the tier's px to the made size's). Cleaned with scope.
--   HudType.look(tier, strength?) -> HudTypes.TierLook   a tier's text size name and text role at a strength
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudType. Mirror of studio/player/client/HudType.luau in the project
-- folder.
local Fusion = require("../Packages/Fusion")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudTypeRules = require("./HudTypeRules")
local HudTypes = require("./HudTypes")

local peek = Fusion.peek

-- a text size's px: Kit.Display's <Size>TextSize
local SIZE_SUFFIX = "TextSize"

local ALIGN: { [HudNames.Align]: Enum.TextXAlignment } = table.freeze({
	[HudNames.Align.Left] = Enum.TextXAlignment.Left,
	[HudNames.Align.Right] = Enum.TextXAlignment.Right,
})

local function look(tier: HudNames.Tier, strength: HudNames.Strength?): HudTypes.TierLook
	return HudTypeRules.look(HudLook.tier(tier), strength)
end

local function px(size: HudNames.TextSizeName): number
	return HudLook.number(size .. SIZE_SUFFIX)
end

local function Label(scope: HudProps.Scope, props: HudProps.TextProps): TextLabel
	local first: HudTypes.TextSpec = peek(props.spec)
	local made = look(first.tier, first.strength)
	local opts: HudText.Options = { text = first.text, size = made.size, role = made.role, keep = first.keep }
	local label: TextLabel = HudText.new("TextLabel", nil, opts)
	label.AutomaticSize = Enum.AutomaticSize.XY
	table.insert(scope, label)
	scope:Observer(props.spec):onBind(function()
		local spec: HudTypes.TextSpec = peek(props.spec)
		local l = look(spec.tier, spec.strength)
		HudText.scale(label, px(l.size) / px(made.size))
		HudText.role(label, l.role)
		HudText.text(label, spec.text)
		label.TextXAlignment = ALIGN[if spec.align ~= nil then spec.align else HudNames.Align.Left]
	end)
	return label
end

local HudType: HudProps.TypeApi = table.freeze({ Label = Label, look = look })

return HudType
