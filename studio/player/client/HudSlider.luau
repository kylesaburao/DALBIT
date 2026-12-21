--!strict
-- One physical-pixel value row. The caller owns the value and active state.
-- Pointer capture ends when active goes false or the Fusion scope closes.
local Fusion = require("../Packages/Fusion")
local HudChips = require("./HudChips")
local HudFocus = require("./HudFocus")
local HudInputs = require("./HudInputs")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudProps = require("./HudProps")
local HudTypes = require("./HudTypes")
local HudText = require("./HudText")
local Rules = require("./HudControlRules")

local function Slider(scope: HudProps.Scope, props: HudProps.SliderProps): TextButton
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	table.insert(scope, root)
	local N = HudLook.Name
	local inset = Rules.rowInset(HudLook.number(N.RingWidth), HudLook.number(N.ButtonFocusGap))
	HudChips.focus(root, nil, true, HudLook.screen(false).ControlRadius)
	local label: TextLabel = HudText.new("TextLabel", root)
	local value: TextLabel = HudText.new("TextLabel", root)
	label.TextXAlignment = Enum.TextXAlignment.Left
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.AnchorPoint = Vector2.new(1, 0)
	label.Position = UDim2.fromOffset(inset, 0)
	value.Position = UDim2.new(1, -inset, 0, 0)
	root.BackgroundTransparency = 1
	local led = HudLook.color(HudLook.Name.Led)
	local accent = props.accent or led
	local rail =
		scope:New("Frame")({ Parent = root, AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = led }) :: Frame
	local fill = scope:New("Frame")({ Parent = rail, BackgroundColor3 = accent }) :: Frame
	local thumb = scope:New("Frame")({ Parent = rail, AnchorPoint = Vector2.new(0.5, 0.5) }) :: Frame
	HudLook.corner(thumb)
	local ring = HudLook.stroke(thumb, accent, 0, HudLook.number(HudLook.Name.RingWidth))
	ring.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	local function update()
		local spec: HudTypes.SliderSpec = Fusion.peek(props.spec)
		local style = HudLook.screen(Fusion.peek(props.compact))
		root.Size = UDim2.new(1, 0, 0, style.Target)
		label.Size = UDim2.new(0, style.MeterLabel - inset, 1, 0)
		value.Size = UDim2.new(0, style.MeterValue - inset, 1, 0)
		HudText.text(label, spec.label)
		HudText.pixels(label, style.Action)
		HudText.text(value, spec.format(spec.value))
		HudText.pixels(value, style.Figure)
		if props.accent ~= nil then
			HudText.accent(value, props.accent)
		end
		local left, width = Rules.rail(root.AbsoluteSize.X, style)
		rail.Position = UDim2.new(0, left, 0.5, 0)
		rail.Size = UDim2.fromOffset(width, style.MeterThickness)
		rail.BackgroundTransparency = style.EdgeTransparency
		thumb.Size = UDim2.fromOffset(style.Symbol, style.Symbol)
		thumb.BackgroundColor3 = style.Glass
		local scale, offset = HudLayout.knobSpan(style.Symbol, HudLayout.share(spec.value, spec.min, spec.max))
		fill.Size = UDim2.new(scale, offset, 1, 0)
		thumb.Position = UDim2.new(scale, offset, 0.5, 0)
	end
	scope:Observer(props.spec):onBind(update)
	scope:Observer(props.compact):onChange(update)
	table.insert(scope, root:GetPropertyChangedSignal("AbsoluteSize"):Connect(update))
	local function change(spec: HudTypes.SliderSpec, raw: number)
		local nextValue = Rules.snap(spec, raw)
		if nextValue ~= spec.value and (props.active == nil or Fusion.peek(props.active)) then
			spec.onChange(nextValue)
		end
	end
	local stop = HudInputs.drag(root, root, function(x: number)
		local spec: HudTypes.SliderSpec = Fusion.peek(props.spec)
		local share = HudLayout.valueAt(x - rail.AbsolutePosition.X, rail.AbsoluteSize.X, thumb.AbsoluteSize.X)
		change(spec, spec.min + share * (spec.max - spec.min))
	end, function() end, function(x: number)
		return x >= rail.AbsolutePosition.X and x <= rail.AbsolutePosition.X + rail.AbsoluteSize.X
	end)
	table.insert(scope, stop)
	if props.active ~= nil then
		scope:Observer(props.active):onChange(stop)
	end
	table.insert(
		scope,
		HudFocus.bind(root, function() end, function(direction: number)
			local spec: HudTypes.SliderSpec = Fusion.peek(props.spec)
			change(spec, spec.value + direction * spec.step)
		end)
	)
	return root
end
local HudSlider: HudProps.SliderApi = table.freeze({ Slider = Slider })
return HudSlider
