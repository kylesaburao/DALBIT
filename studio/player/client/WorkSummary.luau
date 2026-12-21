--!strict
-- A category is one focusable action with independently fitted title and
-- status. Updating a service status preserves the button and its selection.
local Fusion = require("../Packages/Fusion")
local HudButton = require("./HudButton")
local HudLook = require("./HudLook")
local N = require("./HudNames")
local Props = require("./HudProps")
local HudType = require("./HudType")
local Types = require("./HudTypes")
local Metrics = require("./HudFontMetrics")
local Summary = {}
function Summary.mount(
	scope: Props.Scope,
	frame: Frame,
	compact: Fusion.Value<boolean>,
	action: Fusion.Value<Types.ButtonSpec>,
	status: Fusion.Value<string>
)
	local button = HudButton.Button(scope, {
		spec = scope:Computed(function(use): Types.ButtonSpec
			local spec = table.clone(use(action))
			spec.text = nil
			return spec
		end),
		width = N.Width.Panel,
		screenCompact = compact,
	})
	button.Parent = frame
	local title = Fusion.peek(action).text or ""
	local label = HudType.Label(scope, { spec = { tier = N.Tier.Control, text = title }, compact = compact, fit = {} })
	local value = HudType.Label(scope, {
		spec = scope:Computed(function(use): Types.TextSpec
			return { tier = N.Tier.Control, text = use(status), align = N.Align.Right }
		end),
		compact = compact,
		fit = {},
	})
	local arrow = HudType.Label(
		scope,
		{ spec = { tier = N.Tier.Heading, text = "›", align = N.Align.Right }, compact = compact }
	)
	label.Parent = button
	value.Parent = button
	arrow.Parent = button
	arrow.AnchorPoint = Vector2.new(1, 0.5)
	local hairline = HudLook.number(HudLook.Name.Hairline)
	scope:New("Frame")({
		Parent = button,
		BackgroundColor3 = HudLook.color(HudLook.Name.Led),
		BackgroundTransparency = HudLook.number(HudLook.Name.RuleTransparency),
		AnchorPoint = Vector2.yAxis,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, hairline),
		BorderSizePixel = 0,
	})
	scope:Observer(compact):onBind(function()
		local s = HudLook.screen(Fusion.peek(compact))
		local gap = s.Gap
		local w = math.ceil(Metrics.width(string.upper(title), s.Support)) + gap
		label.Position = UDim2.fromOffset(gap, 0)
		label.Size = UDim2.fromOffset(w, s.Target)
		value.Position = UDim2.fromOffset(w + gap, 0)
		value.Size = UDim2.new(1, -w - 3 * gap - s.Symbol, 1, 0)
		arrow.Position = UDim2.new(1, -gap, 0.5, 0)
	end)
end
return table.freeze(Summary)
