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
--       resizes it. Supply compact (a boolean or state) for the screen hierarchy, omit for reference tiers. With `fit` (item 186.3) it is one
--       line in a width (fit.width, px at ReferenceHeight, or with none the width its parent lays it out at, read from
--       its AbsoluteSize under its ancestors' UIScales): HudTypeRules.fit gives its tier and words (widths
--       HudFontMetrics', as shown): the spec's tier where its words fit there, else the next tier down, and past that
--       its words cut to whole words before "..." in code, so they fit whole (TextFits holds); it never wraps and sets
--       no engine truncation. Its size is then its parent's to set (no AutomaticSize). Cleaned with scope.
--   HudType.look(tier, strength?) -> HudTypes.TierLook   a tier's text size name and text role at a strength
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudType. Mirror of studio/player/client/HudType.luau in the project
-- folder.
local Fusion = require("../Packages/Fusion")
local HudFontMetrics = require("./HudFontMetrics")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudTypeRules = require("./HudTypeRules")
local HudTypes = require("./HudTypes")

local peek = Fusion.peek

-- a text size's px: Kit.Display's <Size>TextSize
local SIZE_SUFFIX = "TextSize"
-- the class and property a fitted label reads its laid-out width from
local NAME = table.freeze({ Scale = "UIScale", AbsoluteSize = "AbsoluteSize" })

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

local function tierPx(tier: HudNames.Tier): number
	return px(HudLook.tier(tier).size)
end

-- the product of the UIScales over `inst`: its AbsoluteSize over this is its size at ReferenceHeight
local function scaleOver(inst: Instance): number
	local s = 1
	local at = inst.Parent
	while at ~= nil do
		local ui = at:FindFirstChildOfClass(NAME.Scale)
		if ui ~= nil and ui:IsA(NAME.Scale) then
			-- a class name read from a table types the child as Instance; IsA has checked it is a UIScale
			s *= (ui :: UIScale).Scale
		end
		at = at.Parent
	end
	return s
end

-- the width a fitted label's words have: fit.width, else its laid-out width, kept in a state as it changes
local function roomOf(scope: HudProps.Scope, label: TextLabel, fit: HudProps.TextFit): HudProps.UsedAs<number>
	local given = fit.width
	if given ~= nil then
		return given
	end
	local own = scope:Value(math.huge)
	local function measure()
		local x = label.AbsoluteSize.X
		own:set(if x > 0 then x / scaleOver(label) else math.huge)
	end
	table.insert(scope, label:GetPropertyChangedSignal(NAME.AbsoluteSize):Connect(measure))
	measure()
	return own
end

local COMPACT = HudTypeRules.screenSizes(HudLook.screen(true))
local REGULAR = HudTypeRules.screenSizes(HudLook.screen(false))
type Shown = { spec: HudTypes.TextSpec, tier: HudNames.Tier, words: string, pixels: number }

-- the tier and words a spec shows: its own, or with `fit` HudTypeRules.fit's for its words as shown in `width`
local function shown(spec: HudTypes.TextSpec, width: number?, size: (HudNames.Tier) -> number): Shown
	if width == nil then
		return { spec = spec, tier = spec.tier, words = spec.text, pixels = size(spec.tier) }
	end
	local words = if spec.keep ~= nil then spec.text else string.upper(spec.text)
	local tier: HudNames.Tier, fitted = HudTypeRules.fit(spec.tier, words, width, HudFontMetrics.width, size)
	return { spec = spec, tier = tier, words = fitted, pixels = size(tier) }
end

local function Label(scope: HudProps.Scope, props: HudProps.TextProps): TextLabel
	local first: HudTypes.TextSpec = peek(props.spec)
	local made = look(first.tier, first.strength)
	local opts: HudText.Options = { text = first.text, size = made.size, role = made.role, keep = first.keep }
	local label: TextLabel = HudText.new("TextLabel", nil, opts)
	table.insert(scope, label)
	local fit = props.fit
	local room: HudProps.UsedAs<number>? = nil
	if fit ~= nil then
		label.AutomaticSize = Enum.AutomaticSize.None
		room = roomOf(scope, label, fit)
	else
		label.AutomaticSize = Enum.AutomaticSize.XY
	end
	local state = scope:Computed(function(use): Shown
		local spec: HudTypes.TextSpec = use(props.spec)
		local compact = props.compact
		local size = if compact == nil then tierPx elseif use(compact) then COMPACT else REGULAR
		return shown(spec, if room ~= nil then use(room) else nil, size)
	end)
	scope:Observer(state):onBind(function()
		local now = peek(state)
		local spec = now.spec
		local l = look(now.tier, spec.strength)
		HudText.pixels(label, now.pixels)
		HudText.role(label, l.role)
		HudText.text(label, now.words)
		label.TextXAlignment = ALIGN[if spec.align ~= nil then spec.align else HudNames.Align.Left]
	end)
	return label
end

local HudType: HudProps.TypeApi = table.freeze({ Label = Label, look = look })

return HudType
