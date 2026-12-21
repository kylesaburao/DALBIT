--!strict
-- Flush circular end of a capsule. The caller owns the single outer stroke,
-- focus and hit target. EndCap returns its drawing and a guarded route action.
-- Non-navigation prompts keep their native hold timing.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Fusion = require("../Packages/Fusion")
local HudLook = require("./HudLook")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudIcons = require("./HudIcons")
local Kit = require("../DalbitShared/Kit")
local CENTER = Vector2.new(0.5, 0.5)
local PROP = table.freeze({ State = "GuiState", Visible = "Visible" })
local function reduced(): boolean
	return Players.LocalPlayer:GetAttribute(Kit.House.ReduceMotion) == true
end
local function EndCap(scope: HudProps.Scope, props: HudProps.EndCapProps): (Frame, (() -> ()) -> ())
	local button = props.button
	local side = if props.right == true then 1 else 0
	local disc = scope:New("Frame")({
		AnchorPoint = Vector2.new(side, 0.5),
		Position = UDim2.fromScale(side, 0.5),
		Size = UDim2.fromScale(1, 1),
		[Fusion.Children] = { scope:New("UIAspectRatioConstraint")({ DominantAxis = Enum.DominantAxis.Height }) },
	}) :: Frame
	HudLook.corner(disc)
	-- Clip the separator to the inward half. The other half shares the pill perimeter.
	local clip = scope:New("Frame")({
		Parent = disc,
		ClipsDescendants = true,
		BackgroundTransparency = 1,
		Position = UDim2.fromScale((1 - side) / 2, 0),
		Size = UDim2.fromScale(0.5, 1),
	}) :: Frame
	local arc = scope:New("Frame")({
		Parent = clip,
		Position = UDim2.fromScale(side - 1, 0),
		Size = UDim2.fromScale(2, 1),
		BackgroundTransparency = 1,
	}) :: Frame
	HudLook.corner(arc)
	local style = HudLook.screen(Fusion.peek(props.compact))
	local edge = HudLook.stroke(
		arc,
		HudLook.color(HudLook.Name.Led),
		style.EndArcTransparency,
		HudLook.number(HudLook.Name.Hairline)
	)
	edge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	local scale = scope:New("UIScale")({}) :: UIScale
	local kids: { Fusion.Child } = { scale, props.content }
	local glyph = scope:New("Frame")({
		Parent = disc,
		AnchorPoint = CENTER,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = kids,
	}) :: Frame
	local active: { Tween } = {}
	local pending: thread? = nil
	local focused = false
	local function stop()
		for _, tween in active do
			tween:Cancel()
			tween:Destroy()
		end
		table.clear(active)
	end
	local function draw()
		stop()
		local pressed = pending ~= nil or button.GuiState == Enum.GuiState.Press
		local hover = focused or button.GuiState == Enum.GuiState.Hover
		local color = if pressed then style.EndPress elseif hover then style.EndHover else style.EndRest
		local shift = if hover and not pressed then style.EndShift * (1 - 2 * side) else 0
		local role = if pressed then HudText.Role.Inverted else HudText.Role.Primary
		for _, child in glyph:GetChildren() do
			if child:IsA("TextLabel") then
				HudText.role(child, role)
			elseif child:IsA("Frame") then
				HudIcons.tint(child, role)
			end
		end
		if reduced() then
			disc.BackgroundColor3 = color
			scale.Scale = 1
			glyph.Position = UDim2.fromScale(0.5, 0.5)
			return
		end
		local duration = if pressed then style.EndPressSeconds else style.EndHoverSeconds
		local transform = TweenInfo.new(if pressed then style.EndScaleSeconds else style.EndHoverSeconds)
		table.insert(active, TweenService:Create(disc, TweenInfo.new(duration), { BackgroundColor3 = color }))
		table.insert(active, TweenService:Create(scale, transform, { Scale = if pressed then style.EndScale else 1 }))
		table.insert(active, TweenService:Create(glyph, transform, { Position = UDim2.new(0.5, shift, 0.5, 0) }))
		for _, tween in active do
			tween:Play()
		end
	end
	local function clear()
		if pending ~= nil then
			task.cancel(pending)
			pending = nil
		end
		stop()
	end
	disc.BackgroundColor3 = style.EndRest
	table.insert(scope, button:GetPropertyChangedSignal(PROP.State):Connect(draw))
	table.insert(
		scope,
		button.SelectionGained:Connect(function()
			focused = true
			draw()
		end)
	)
	table.insert(
		scope,
		button.SelectionLost:Connect(function()
			focused = false
			draw()
		end)
	)
	table.insert(
		scope,
		button:GetPropertyChangedSignal(PROP.Visible):Connect(function()
			if not button.Visible then
				clear()
			else
				draw()
			end
		end)
	)
	table.insert(scope, clear)
	local function route(action: () -> ())
		if pending ~= nil then
			return
		end
		pending = task.delay(if reduced() then 0 else style.EndHoldSeconds, function()
			pending = nil
			draw()
			if button.Visible and button.Interactable and button:IsDescendantOf(game) then
				action()
			end
		end)
		draw()
	end
	return disc, route
end

-- The two diagonals of the approved right/left glyph on its 24-unit grid.
local LEG = 7 / 24
local function Arrow(scope: HudProps.Scope, compact: HudProps.UsedAs<boolean>, left: boolean?): Frame
	local root = scope:New("Frame")({
		AnchorPoint = CENTER,
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Size = scope:Computed(function(use): UDim2
			local px = HudLook.screen(use(compact)).Symbol
			return UDim2.fromOffset(px, px)
		end),
	}) :: Frame
	local thickness = HudLook.number(HudLook.Name.IconStroke)
	for _, direction in { -1, 1 } do
		local leg = scope:New("Frame")({
			Parent = root,
			Name = HudIcons.Child.Segment,
			AnchorPoint = CENTER,
			Position = UDim2.fromScale(0.5, 0.5 + direction * LEG / 2),
			Size = UDim2.new(LEG * math.sqrt(2), thickness, 0, thickness),
			Rotation = direction * (if left == true then 45 else -45),
			BackgroundColor3 = HudLook.color(HudLook.Name.Led),
		}) :: Frame
		HudLook.corner(leg)
	end
	return root
end
return table.freeze({ EndCap = EndCap, Arrow = Arrow })
