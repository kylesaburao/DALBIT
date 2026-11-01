--!strict
-- The DANCE HUD's sliders (DanceHud: the speed slider and, in ECLIPSE, the camera-shake slider under it; both from here,
-- so they look alike), drawn to the HUD spec's slider (docs/ui-spec/moonlight-hud/panels/05-dance.html: .rail, .fill,
-- .knob, .notch and the tick labels). Replace with b3 shared HudInputs.slider when it lands (it takes the value as
-- 0..1, a readout function, notches and ticks as 0..1 and onChange(value, final)): this module is the one place.
-- A slider section, RowGap between its rows: its heading and, right-aligned, its readout (both Primary at
-- LabelTextSize; the readout in multiples, DanceHudRules.timesText: "1X", "1.5X"); the rail, RailHeight tall across the
-- row (an LED fill at RailFillTransparency inside a StrokeThickness edge at RailBorderTransparency, fully round), the
-- lit fill from its left to the knob's centre, the KnobSize knob (the panel's ink in a full LED ring) whole inside the
-- rail's ends (DanceHudLayout.along), and a SliderHitHeight touch area across it; then, with ticks, a LabelHeight row of
-- their labels in the Secondary role (DanceHudLayout.tickPlace: the first pinned left, the last right, the rest centred
-- on their value). Dragging snaps to step within min..max (smooth with no step, DanceHudLayout.valueAt) and calls
-- onChange with the new value; the knob is set directly so it follows the pointer. With read, a value (nil when unset)
-- shows as read's first result, and read's second, a list of values, are the rail's notches: a drag snaps to the
-- nearest (read's pick) and each shows as a BorderThickness x NotchHeight tick at NotchTransparency under the fill.
--
--   DanceHudSlider.new(w, config, spec) -> Slider
--     spec: { parent, name (its heading), min, max, step?, value? (shown first), onChange(value), read?, ticks? }
--     ticks: { { text, at } } (at 0..1 along the rail)
--     slider.root              its section (shown or hidden whole)
--     slider.show(value?)      shows a value (what read gives for it, with read)
--     slider.connections       its input connections (the touch area's and UserInputService's), the HUD's to hold
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudSlider. Mirror of studio/club/client/DanceHudSlider.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local DanceHudLayout = require("./DanceHudLayout")
local DanceHudRules = require("./DanceHudRules")
local DanceHudWidgets = require("./DanceHudWidgets")
local HudText = require(ReplicatedStorage.DalbitPlayer.HudText)

local DanceHudSlider = {}

type Config = DanceHudConfig.Config

export type Read = (number?) -> (number, { number }?)
export type Tick = { text: string, at: number }
export type Spec = {
	parent: Instance,
	name: string,
	min: number,
	max: number,
	step: number?,
	value: number?,
	onChange: (number) -> (),
	read: Read?,
	ticks: { Tick }?,
}
export type Slider = { root: Frame, show: (number?) -> (), connections: { RBXScriptConnection } }
type Parts = { holder: Frame, fill: Frame, knob: Frame, hit: TextButton }

local NO_NOTCHES: { number } = table.freeze({})

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

-- a frame at a z, clear unless coloured
local function frame(parent: Instance, z: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

-- the rail's holder across the row, and in it the rail, the fill, the knob and the touch area, in that order up
local function parts(w: DanceHudWidgets.Widgets, c: Config, box: Frame): Parts
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, c.railH)
	holder.LayoutOrder = w.nextOrder()
	local rail = frame(holder, 1)
	rail.Position = UDim2.fromOffset(c.stroke, c.stroke)
	rail.Size = UDim2.new(1, -2 * c.stroke, 1, -2 * c.stroke)
	rail.BackgroundColor3 = c.ledColor
	rail.BackgroundTransparency = c.railFillAlpha
	w.corner(rail, DanceHudWidgets.ROUND)
	local edge = w.hairline(rail)
	edge.Thickness, edge.Transparency = c.stroke, c.railEdgeAlpha
	local fill = frame(holder, 3)
	fill.Position = UDim2.fromOffset(0, c.stroke)
	fill.BackgroundColor3 = c.ledColor
	fill.BackgroundTransparency = 0
	w.corner(fill, DanceHudWidgets.ROUND)
	local knob = frame(holder, 4)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(c.knobSize - 2 * c.border, c.knobSize - 2 * c.border) -- its ring outward: KnobSize
	knob.BackgroundColor3 = c.panelColor
	knob.BackgroundTransparency = c.panelAlpha
	w.corner(knob, DanceHudWidgets.ROUND)
	w.hairline(knob).Transparency = 0
	local hit = HudText.new(N.Class.TextButton) :: TextButton
	hit.AnchorPoint = Vector2.new(0, 0.5)
	hit.Position = UDim2.fromScale(0, 0.5)
	hit.Size = UDim2.new(1, 0, 0, c.hitH)
	hit.BackgroundTransparency = 1
	hit.ZIndex = 5
	hit.Parent = holder
	holder.Parent = box
	return { holder = holder, fill = fill, knob = knob, hit = hit }
end

-- the notch ticks on the rail's holder, made as needed and kept for reuse
local function notcher(c: Config, holder: Frame, min: number, max: number): ({ number }) -> ()
	local ticks: { Frame } = {}
	return function(values: { number })
		for i, v in values do
			if i > #ticks then
				local made = frame(holder, 2)
				made.AnchorPoint = Vector2.new(0.5, 0.5)
				made.Size = UDim2.fromOffset(c.border, c.notchH)
				made.BackgroundColor3 = c.ledColor
				made.BackgroundTransparency = c.notchAlpha
				table.insert(ticks, made)
			end
			local scale, offset = DanceHudLayout.along(DanceHudLayout.fractionOf(v, min, max), c.knobSize)
			local tick = ticks[i]
			tick.Position = UDim2.new(scale, offset, 0.5, 0)
			tick.Visible = true
		end
		for i = #values + 1, #ticks do
			ticks[i].Visible = false
		end
	end
end

-- the ticks' labels under the rail
local function tickRow(w: DanceHudWidgets.Widgets, c: Config, box: Frame, ticks: { Tick })
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, c.labelH)
	row.LayoutOrder = w.nextOrder()
	for i, t in ticks do
		local place = DanceHudLayout.tickPlace(i, #ticks, t.at, c.knobSize)
		local label = w.label(row, t.text, UDim2.fromScale(0, 1), N.Role.Secondary)
		label.AutomaticSize = Enum.AutomaticSize.X
		label.AnchorPoint = Vector2.new(place.anchor, 0)
		label.Position = UDim2.new(place.scale, place.offset, 0, 0)
	end
	row.Parent = box
end

function DanceHudSlider.new(w: DanceHudWidgets.Widgets, c: Config, spec: Spec): Slider
	local min, max, read = spec.min, spec.max, spec.read
	local box = w.section(spec.parent)
	local _, _, valueLabel = w.row(box, spec.name, N.Role.Primary, "", N.Role.Primary)
	local p = parts(w, c, box)
	local notch = notcher(c, p.holder, min, max)
	local ticks = spec.ticks
	if ticks ~= nil then
		tickRow(w, c, box, ticks)
	end

	local function show(v: number?)
		local shown: number, notches: { number }? = v :: number, nil
		if read ~= nil then
			shown, notches = read(v)
		end
		local scale, offset = DanceHudLayout.along(DanceHudLayout.fractionOf(shown, min, max), c.knobSize)
		p.fill.Size = UDim2.new(scale, offset, 1, -2 * c.stroke)
		p.knob.Position = UDim2.new(scale, offset, 0.5, 0)
		notch(if notches ~= nil then notches else NO_NOTCHES)
		HudText.text(valueLabel, DanceHudRules.timesText(shown, c.decimals, N.Word.Times))
	end

	local dragging = false
	local function dragTo(x: number)
		local width = p.holder.AbsoluteSize.X
		local knobW = p.knob.AbsoluteSize.X * c.knobSize / (c.knobSize - 2 * c.border) -- on screen, its ring included
		local fraction = DanceHudLayout.railFraction(x, p.holder.AbsolutePosition.X, width, knobW)
		local v = DanceHudLayout.valueAt(fraction, min, max, spec.step)
		if read ~= nil then
			v = (read(v))
		end
		show(v)
		spec.onChange(v)
	end
	local connections = {
		p.hit.InputBegan:Connect(function(input: InputObject)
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
	return { root = box, show = show, connections = connections }
end

return table.freeze(DanceHudSlider)
