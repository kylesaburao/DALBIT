--!strict
-- One hit target and focus stop across the full row. Parent state owns
-- the value. An optional detail (ON / OFF) stays beside the switch.
local Fusion = require("../Packages/Fusion")
local HudChips = require("./HudChips")
local HudFocus = require("./HudFocus")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudTypes = require("./HudTypes")
local Rules = require("./HudControlRules")

local N = HudLook.Name

local function Toggle(scope: HudProps.Scope, props: HudProps.ToggleProps): TextButton
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	table.insert(scope, root)
	local inset = Rules.rowInset(HudLook.number(N.RingWidth), HudLook.number(N.ButtonFocusGap))
	local radius = HudLook.screen(false).ControlRadius
	HudChips.focus(root, nil, true, radius)
	HudLook.corner(root, radius)
	root.BackgroundColor3 = HudLook.color(N.Led)
	local width, height, thumbPx =
		HudLook.number(N.SwitchWidth), HudLook.number(N.SwitchHeight), HudLook.number(N.SwitchThumb)
	local track = scope:New("Frame")({
		Parent = root,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -inset, 0.5, 0),
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, height),
	}) :: Frame
	HudLook.corner(track)
	local ring = HudText.ring(track, HudText.RingRole.Rest)
	ring.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	local thumb = scope:New("Frame")({
		Parent = track,
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = HudLook.color(N.Led),
		Size = UDim2.fromOffset(thumbPx, thumbPx),
	}) :: Frame
	HudLook.corner(thumb)
	local label: TextLabel = HudText.new("TextLabel", root)
	label.Position = UDim2.fromOffset(inset, 0)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	local detail: TextLabel = HudText.new("TextLabel", root, { role = HudText.Role.Secondary })
	detail.TextXAlignment = Enum.TextXAlignment.Right
	detail.AnchorPoint = Vector2.new(1, 0)
	local compact = props.compact
	local function update()
		local spec: HudTypes.ToggleSpec = Fusion.peek(props.spec)
		local style = HudLook.screen(if compact ~= nil then Fusion.peek(compact) else false)
		root.Size = UDim2.new(1, 0, 0, if compact ~= nil then style.Target else HudLook.number(N.ButtonHeight))
		root.BackgroundTransparency = if root.GuiState == Enum.GuiState.Press
			then HudLook.number(N.SelectedFillTransparency)
			elseif root.GuiState == Enum.GuiState.Hover then HudLook.number(N.HighlightTransparency)
			else 1
		local reserve = inset + width + style.Gap
		local detailWidth = style.Target - 2 * inset
		detail.Position = UDim2.new(1, -reserve, 0, 0)
		detail.Size = UDim2.new(0, detailWidth, 1, 0)
		label.Size = UDim2.new(1, -inset - reserve - (if spec.detail ~= nil then detailWidth + style.Gap else 0), 1, 0)
		HudText.text(label, spec.label)
		HudText.pixels(label, style.Action)
		HudText.text(detail, spec.detail or "")
		HudText.pixels(detail, style.Meta)
		thumb.Position = UDim2.new(0, HudLayout.switchThumb(width, height, thumbPx, spec.on), 0.5, 0)
		thumb.BackgroundTransparency = if spec.on then 0 else HudLook.number(N.TextSecondaryTransparency)
		HudText.ringRole(ring, if spec.on then HudText.RingRole.Lit else HudText.RingRole.Rest)
	end
	scope:Observer(props.spec):onBind(update)
	if compact ~= nil then
		scope:Observer(compact):onChange(update)
	end
	table.insert(scope, root:GetPropertyChangedSignal("GuiState"):Connect(update))
	table.insert(
		scope,
		HudFocus.bind(root, function()
			local spec: HudTypes.ToggleSpec = Fusion.peek(props.spec)
			spec.onChange(not spec.on)
		end)
	)
	return root
end
local HudToggle: HudProps.ToggleApi = table.freeze({ Toggle = Toggle })
return HudToggle
