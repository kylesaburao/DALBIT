--!strict
-- The DANCE HUD's sliders (DanceHud: the speed slider and, in ECLIPSE, the camera-shake slider; both from here, so they
-- look alike). A slider section: a quieter heading (Secondary) with its value lit (Primary, DancePlay.label's "1.5×") on
-- the right, RowGap above a SliderHitHeight touch area with a dim LED rail, a brighter LED fill and a small eclipse knob.
-- The rail is inset by the knob's radius and rim at both ends, so the knob stays inside the panel at min and max, and at
-- the top, so the knob sits RowGap under the heading and the touch area reaches below the rail. Dragging snaps to step
-- within min..max (smooth with no step, DanceHudLayout.valueAt) and calls onChange with the new value; the knob is set
-- directly so it follows the pointer. With read, a value (nil when unset) shows as read's first result, and read's
-- second, a list of values, are the rail's notches: a drag snaps to the nearest (read's pick) and each shows as a
-- full-bright LED tick across the rail, KnobSize / 2 tall so the knob covers the one it sits on.
--
--   DanceHudSlider.new(w, config, spec) -> Slider
--     spec: { parent, name (its heading), min, max, step?, value? (shown first), onChange(value), read? }
--     slider.show(value?)      shows a value (what read gives for it, with read)
--     slider.connections       its input connections (the touch area's and UserInputService's), the HUD's to hold
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudSlider. Mirror of studio/club/client/DanceHudSlider.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local N = require(script.Parent.DanceHudNames)
local DanceHudConfig = require(script.Parent.DanceHudConfig)
local DanceHudLayout = require(script.Parent.DanceHudLayout)
local DanceHudWidgets = require(script.Parent.DanceHudWidgets)
local HudText = require(ReplicatedStorage.DalbitPlayer.HudText) :: any
local DancePlay = require(ReplicatedStorage.DalbitPlayer.DancePlay) :: any

local DanceHudSlider = {}

export type Read = (number?) -> (number, { number }?)
export type Spec = {
	parent: Instance,
	name: string,
	min: number,
	max: number,
	step: number?,
	value: number?,
	onChange: (number) -> (),
	read: Read?,
}
export type Slider = { show: (number?) -> (), connections: { RBXScriptConnection } }

local NO_NOTCHES: { number } = table.freeze({})

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

-- the touch area, its rail and fill, and the knob over them
local function parts(
	w: DanceHudWidgets.Widgets,
	c: DanceHudConfig.Config,
	box: Frame
): (TextButton, Frame, Frame, Frame)
	local track = HudText.new(N.Class.TextButton) :: TextButton
	track.Size = UDim2.new(1, 0, 0, c.hitH)
	track.BackgroundTransparency = 1
	track.LayoutOrder = w.nextOrder()
	track.Parent = box
	local railInset = c.knobSize // 2 + c.stroke
	local rail = Instance.new("Frame")
	rail.AnchorPoint = Vector2.new(0, 0.5)
	rail.Position = UDim2.fromOffset(railInset, railInset)
	rail.Size = UDim2.new(1, -railInset * 2, 0, c.stroke)
	rail.BackgroundColor3 = c.ledColor
	rail.BackgroundTransparency = c.dimAlpha
	rail.BorderSizePixel = 0
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = c.ledColor
	fill.BorderSizePixel = 0
	fill.Parent = rail
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(c.knobSize, c.knobSize)
	knob.ZIndex = fill.ZIndex + 1 -- over the rail's notch ticks, made later at the fill's
	knob.BackgroundColor3 = c.panelColor
	knob.BorderSizePixel = 0
	w.corner(knob, DanceHudWidgets.ROUND)
	local knobRim = w.hairline(knob)
	knobRim.Transparency = 0
	knob.Parent = rail
	rail.Parent = track
	return track, rail, fill, knob
end

-- the notch ticks on `rail`, made as needed and kept for reuse
local function notcher(c: DanceHudConfig.Config, rail: Frame, min: number, max: number): ({ number }) -> ()
	local ticks: { Frame } = {}
	return function(values: { number })
		for i, v in values do
			if i > #ticks then
				local made = Instance.new("Frame")
				made.AnchorPoint = Vector2.new(0.5, 0.5)
				made.Size = UDim2.fromOffset(c.stroke, c.knobSize // 2)
				made.BackgroundColor3 = c.ledColor
				made.BorderSizePixel = 0
				made.Parent = rail
				table.insert(ticks, made)
			end
			local tick = ticks[i]
			tick.Position = UDim2.fromScale(DanceHudLayout.fractionOf(v, min, max), 0.5)
			tick.Visible = true
		end
		for i = #values + 1, #ticks do
			ticks[i].Visible = false
		end
	end
end

function DanceHudSlider.new(w: DanceHudWidgets.Widgets, c: DanceHudConfig.Config, spec: Spec): Slider
	local min, max, read = spec.min, spec.max, spec.read
	local box = w.section(spec.parent)
	local _, _, valueLabel = w.row(box, spec.name, N.Role.Secondary, "", N.Role.Primary)
	local track, rail, fill, knob = parts(w, c, box)
	local notch = notcher(c, rail, min, max)

	local function show(v: number?)
		local shown: number, notches: { number }? = v :: number, nil
		if read ~= nil then
			shown, notches = read(v)
		end
		local fraction = DanceHudLayout.fractionOf(shown, min, max)
		fill.Size = UDim2.fromScale(fraction, 1)
		knob.Position = UDim2.fromScale(fraction, 0.5)
		notch(if notches ~= nil then notches else NO_NOTCHES)
		HudText.text(valueLabel, DancePlay.label(shown))
	end

	local dragging = false
	local function dragTo(x: number)
		local fraction = DanceHudLayout.fraction(x, rail.AbsolutePosition.X, rail.AbsoluteSize.X)
		local v = DanceHudLayout.valueAt(fraction, min, max, spec.step)
		if read ~= nil then
			v = (read(v))
		end
		show(v)
		spec.onChange(v)
	end
	local connections = {
		track.InputBegan:Connect(function(input: InputObject)
			if isPointer(input) then
				dragging = true
				dragTo(input.Position.X)
			end
		end),
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if dragging and isMove(input) then
				dragTo(input.Position.X)
			end
		end),
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if isPointer(input) then
				dragging = false
			end
		end),
	}

	show(spec.value)
	return { show = show, connections = connections }
end

return table.freeze(DanceHudSlider)
