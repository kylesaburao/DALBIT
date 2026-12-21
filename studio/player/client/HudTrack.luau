--!strict
-- Selectable tabs share one field. Keep stable focus targets, including
-- when the measured labels need more than one group.
local Fusion = require("../Packages/Fusion")
local HudChips = require("./HudChips")
local HudFocus = require("./HudFocus")
local HudLook = require("./HudLook")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local Rules = require("./HudTrackRules")
local function Track(scope: HudProps.Scope, props: HudProps.TrackProps): (Frame, { TextButton })
	local led = HudLook.color(HudLook.Name.Led)
	local root = scope:New("Frame")({
		BackgroundColor3 = led,
		BackgroundTransparency = HudLook.number(HudLook.Name.TrackFillTransparency),
		BorderSizePixel = 0,
	}) :: Frame
	HudLook.corner(root)
	local buttons: { TextButton } = {}
	local width = scope:Value(root.AbsoluteSize.X)
	table.insert(
		scope,
		root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			width:set(root.AbsoluteSize.X)
		end)
	)
	local group = scope:Computed(function(use)
		local style = HudLook.screen(use(props.compact))
		return Rules.layout(props.labels, use(props.selected), use(width), style)
	end)
	local function add(label: string, index: number?, back: boolean): TextButton
		local button: TextButton = HudText.new("TextButton", root, { text = label })
		button.BorderSizePixel = 0

		HudLook.corner(button)
		HudChips.focus(button)
		local function target(): number?
			local page = Fusion.peek(group)
			return if index ~= nil then index elseif back then page.previous else page.following
		end
		local function draw()
			local style = HudLook.screen(Fusion.peek(props.compact))
			local page = Fusion.peek(group)
			local cell = if index ~= nil then page.cells[index] else nil
			local selected = index ~= nil and Fusion.peek(props.selected) == index
			button.BackgroundColor3 = if selected and props.accent ~= nil then props.accent else led
			button.Visible = if index ~= nil then cell ~= nil else target() ~= nil
			if not button.Visible then
				return
			end
			button.Position = if cell ~= nil
				then UDim2.fromOffset(cell.x, 0)
				elseif back then UDim2.new()
				else UDim2.new(1, -style.Target, 0, 0)
			button.Size = UDim2.new(0, if cell ~= nil then cell.w else style.Target, 1, 0)
			button.BackgroundTransparency = if selected
				then 0
				elseif button.GuiState == Enum.GuiState.Press then HudLook.number(
					HudLook.Name.SelectedFillTransparency
				)
				elseif button.GuiState == Enum.GuiState.Hover then HudLook.number(
					HudLook.Name.HighlightTransparency
				)
				else 1
			HudText.role(button, if selected then HudText.Role.Inverted else HudText.Role.Primary)
			HudText.pixels(
				button,
				if index == nil then style.Feature elseif selected then style.Action else style.Support
			)
		end
		scope:Observer(group):onBind(draw)
		table.insert(scope, button:GetPropertyChangedSignal("GuiState"):Connect(draw))
		table.insert(
			scope,
			HudFocus.bind(button, function()
				local pick = target()
				if pick ~= nil and button.Visible then
					props.onPick(pick)
				end
			end)
		)
		return button
	end
	add("‹", nil, true)
	for index, label in props.labels do
		table.insert(buttons, add(label, index, false))
	end
	add("›", nil, false)
	scope:Observer(props.compact):onBind(function()
		root.Size = UDim2.new(1, 0, 0, HudLook.screen(Fusion.peek(props.compact)).Target)
	end)
	return root, buttons
end
local HudTrack: HudProps.TrackApi = table.freeze({ Track = Track })
return HudTrack
