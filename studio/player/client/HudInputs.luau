--!strict
-- The shared HUD's value inputs (docs/detail-notes/36/hud-components.md "HudInputs"; the spec's design-system.md 5.7,
-- 5.12 to 5.14): stepper, switch, slider and text field. Every look value is Kit.Display's through HudLook, every text a
-- HudText text, every place from HudLayout (pure). Sizes are px at Kit.Display.ReferenceHeight: put an input under its
-- panel's UIScale.
-- API:
--   HudInputs.drag(band, owner, move, finish) -> stop: pointer capture until release, stop or owner destruction.
--   HudInputs.stepper(parent, opts: StepperOptions) -> Stepper: a RowActionWidth x ChipHeight capsule (the 85% glass,
--     a RingWidth ring inside its edge, a RingWidth padding inside that), StepperButtonWidth minus and plus buttons
--     (HudIcons minus and plus) and the readout between ("2 / 10"). Minus is off (Disabled) at min, plus at max; the
--     ring is lit above 0. onChange(value) on a press, never for a value set by code.
--     HudInputs.setValue(stepper, value), HudInputs.setMax(stepper, max).
--   HudInputs.switch(parent, opts: SwitchOptions) -> Switch: SwitchWidth x SwitchHeight with a SwitchThumb thumb
--     (HudLayout.switchThumb); off: the resting ring and the thumb at the resting text strength; on: the lit ring (or
--     `accent`), the thumb full and right. onChange(on) on a press. HudInputs.setOn(switch, on).
--   HudInputs.slider(parent, opts: SliderOptions) -> Slider: a label row in the Primary role (the label left,
--     readout(value) right: two boxes, each as wide as its words), a SliderHitHeight band holding a RailHeight rail (RailFill, a Hairline RailBorder line),
--     an Led (or `accent`) fill and a KnobSize knob (glass, a lit ring) that end at HudLayout.knob; notches (0..1)
--     on the rail and tick labels under it (HudLayout.tick: first pinned left, last pinned right, the rest on their
--     notch). Drag by mouse or touch, or tap anywhere along the band; while dragged the value snaps to the nearest
--     of `snaps`.
--     onChange(value, final): final false while dragging, true once on release; never for a value set by code.
--     Width is yours (root.Size X). HudInputs.setValue(slider, value).
--     HudInputs.setNotches(slider, notches?, snaps?, ticks?): redraws the notches and tick labels and replaces the snap
--     list in place (no rebuild; value, drag and width kept); nil for any of them means none, as at construction. The
--     root's height follows whether ticks are shown.
--   HudInputs.field(parent, opts: FieldOptions) -> Field: a ChipHeight pill (glass, a FieldRing ring), its TextBox
--     (`field.box`, Chip text, keep default HudText.Keep.Typed, the placeholder in the Secondary role). onSubmit(text)
--     when Enter ends the typing. Width is yours.
--   HudInputs.destroy(handle): destroys its root, which ends every connection it holds.
-- Handles hold only connections on their own instances, so root:Destroy() ends them; a slider's drag connects to
-- UserInputService only while a drag lasts, and its root's Destroying ends a drag in progress.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudInputs. Mirror of studio/player/client/HudInputs.luau in the project
-- folder.
local UserInputService = game:GetService("UserInputService")

local HudIcons = require("./HudIcons")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")

local N = HudLook.Name
local WARN = "DalbitPlayer.HudInputs: "

local HudInputs = {}

-- the handles setValue tells apart
local KIND = table.freeze({ Stepper = "Stepper" :: "Stepper", Slider = "Slider" :: "Slider" })

-- a stepper's readout: the value and the most
local READOUT_FORMAT = "%d / %d"

export type StepperOptions = { value: number, max: number, min: number?, onChange: ((value: number) -> ())? }
export type Stepper = {
	kind: "Stepper",
	root: Frame,
	ring: UIStroke,
	minus: TextButton,
	minusIcon: Frame,
	plusIcon: Frame,
	plus: TextButton,
	readout: TextLabel,
	value: number,
	min: number,
	max: number,
}

export type SwitchOptions = { on: boolean, accent: Color3?, onChange: ((on: boolean) -> ())? }
export type Switch = { root: TextButton, ring: UIStroke, thumb: Frame, on: boolean, accent: Color3? }

export type Tick = { text: string, at: number }
export type SliderOptions = {
	label: string,
	value: number,
	readout: (value: number) -> string,
	snaps: { number }?,
	notches: { number }?,
	ticks: { Tick }?,
	accent: Color3?,
	onChange: ((value: number, final: boolean) -> ())?,
}
export type Slider = {
	kind: "Slider",
	root: Frame,
	rail: Frame,
	fill: Frame,
	knob: Frame,
	readoutText: TextLabel,
	readout: (value: number) -> string,
	value: number,
	snaps: { number }?,
	notches: { Frame },
	ticks: { TextLabel },
}

export type FieldOptions = {
	text: string?,
	placeholder: string?,
	keep: string?,
	onSubmit: ((text: string) -> ())?,
}
export type Field = { root: Frame, box: TextBox }

-- ---------------------------------------------------------------- shared parts

-- the 85% glass face every input sits on
local function glass(gui: GuiObject)
	gui.BackgroundColor3 = HudLook.color(N.Glass)
	gui.BackgroundTransparency = HudLook.number(N.ButtonTransparency)
	gui.BorderSizePixel = 0
end

-- a house ring (HudText's ring roles) drawn inside the edge, so the spec's border-box sizes hold
local function ring(gui: GuiObject, role: string): UIStroke
	local r = HudText.ring(gui, role)
	r.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	return r
end

local function label(parent: Instance, opts: HudText.Options, alignment: Enum.TextXAlignment): TextLabel
	local t: TextLabel = HudText.new("TextLabel", nil, opts)
	t.Size = UDim2.fromScale(1, 1)
	t.TextXAlignment = alignment
	t.Parent = parent
	return t
end

-- ---------------------------------------------------------------- stepper

-- the icon a stepper button shows (HudIcons minus or plus, the small size), centred on it
local function glyph(button: TextButton, isPlus: boolean): Frame
	local icon =
		HudIcons.new(button, if isPlus then HudIcons.Name.plus else HudIcons.Name.minus, { size = HudNames.IconSize.S })
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	return icon
end

local function paintStepper(stepper: Stepper)
	local atMin, atMax = stepper.value <= stepper.min, stepper.value >= stepper.max
	stepper.minus.Active, stepper.plus.Active = not atMin, not atMax
	HudIcons.tint(stepper.minusIcon, if atMin then HudText.Role.Disabled else HudText.Role.Primary)
	HudIcons.tint(stepper.plusIcon, if atMax then HudText.Role.Disabled else HudText.Role.Primary)
	HudText.text(stepper.readout, string.format(READOUT_FORMAT, stepper.value, stepper.max))
	HudText.ringRole(stepper.ring, if stepper.value > 0 then HudText.RingRole.Lit else HudText.RingRole.Rest)
end

local function stepperButton(
	root: Frame,
	x: number,
	width: number,
	height: number,
	isPlus: boolean
): (TextButton, Frame)
	local button: TextButton = HudText.new("TextButton", nil)
	button.BackgroundTransparency = 1
	button.AnchorPoint = Vector2.new(0, 0.5)
	button.Position = UDim2.new(0, x, 0.5, 0)
	button.Size = UDim2.fromOffset(width, height)
	local icon = glyph(button, isPlus)
	button.Parent = root
	return button, icon
end

function HudInputs.stepper(parent: Instance?, opts: StepperOptions): Stepper
	local width, height = HudLook.number(N.RowActionWidth), HudLook.number(N.ChipHeight)
	local ringW = HudLook.number(N.RingWidth)
	-- the spec's padding inside the ring is one ring width (calculations section 3: 2 border + 2 padding a side)
	local parts = HudLayout.stepper(width, ringW, ringW, HudLook.number(N.StepperButtonWidth))
	local inner = height - 2 * (ringW + ringW) -- inside the ring and its padding
	local root = Instance.new("Frame")
	root.Size = UDim2.fromOffset(width, height)
	glass(root)
	HudLook.corner(root)
	local minus, minusIcon = stepperButton(root, parts.minusX, parts.button, inner, false)
	local plus, plusIcon = stepperButton(root, parts.plusX, parts.button, inner, true)
	local stepper: Stepper = {
		kind = KIND.Stepper,
		root = root,
		ring = ring(root, HudText.RingRole.Rest),
		minus = minus,
		minusIcon = minusIcon,
		plusIcon = plusIcon,
		plus = plus,
		readout = HudText.new("TextLabel", nil, { size = HudText.Size.Label }),
		value = opts.value,
		min = if opts.min ~= nil then opts.min else 0,
		max = opts.max,
	}
	stepper.readout.Position = UDim2.fromOffset(parts.readoutX, 0)
	stepper.readout.Size = UDim2.new(0, parts.readout, 1, 0)
	stepper.readout.Parent = root
	local function step(by: number)
		local nextValue = math.clamp(stepper.value + by, stepper.min, stepper.max)
		if nextValue == stepper.value then
			return
		end
		stepper.value = nextValue
		paintStepper(stepper)
		if opts.onChange ~= nil then
			opts.onChange(nextValue)
		end
	end
	stepper.minus.Activated:Connect(function()
		step(-1)
	end)
	stepper.plus.Activated:Connect(function()
		step(1)
	end)
	HudInputs.setValue(stepper, opts.value)
	if parent ~= nil then
		root.Parent = parent
	end
	return stepper
end

-- ---------------------------------------------------------------- switch

local function paintSwitch(switch: Switch)
	local width, height = HudLook.number(N.SwitchWidth), HudLook.number(N.SwitchHeight)
	local thumbPx = HudLook.number(N.SwitchThumb)
	switch.thumb.Position = UDim2.new(0, HudLayout.switchThumb(width, height, thumbPx, switch.on), 0.5, 0)
	switch.thumb.BackgroundTransparency = if switch.on then 0 else HudLook.number(N.TextSecondaryTransparency)
	HudText.ringRole(switch.ring, if switch.on then HudText.RingRole.Lit else HudText.RingRole.Rest)
	if switch.on and switch.accent ~= nil then
		switch.ring.Color = switch.accent
	end
end

function HudInputs.switch(parent: Instance?, opts: SwitchOptions): Switch
	local thumbPx = HudLook.number(N.SwitchThumb)
	local root: TextButton = HudText.new("TextButton", nil)
	root.Size = UDim2.fromOffset(HudLook.number(N.SwitchWidth), HudLook.number(N.SwitchHeight))
	glass(root)
	HudLook.corner(root)
	local thumb = Instance.new("Frame")
	thumb.AnchorPoint = Vector2.new(0, 0.5)
	thumb.Size = UDim2.fromOffset(thumbPx, thumbPx)
	thumb.BackgroundColor3 = HudLook.color(N.Led)
	thumb.BorderSizePixel = 0
	HudLook.corner(thumb)
	thumb.Parent = root
	local switch: Switch =
		{ root = root, ring = ring(root, HudText.RingRole.Rest), thumb = thumb, on = opts.on, accent = opts.accent }
	root.Activated:Connect(function()
		switch.on = not switch.on
		paintSwitch(switch)
		if opts.onChange ~= nil then
			opts.onChange(switch.on)
		end
	end)
	paintSwitch(switch)
	if parent ~= nil then
		root.Parent = parent
	end
	return switch
end

function HudInputs.setOn(switch: Switch, on: boolean)
	switch.on = on
	paintSwitch(switch)
end

-- ---------------------------------------------------------------- slider

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

-- A drag on `band` by mouse or touch: a press anywhere along it starts one and moves to the press, the pointer moves
-- it while held (on or off the band), and its release ends it. move(x) gets the pointer's screen x; finish() runs once
-- on release. UserInputService is connected only while a drag lasts; `owner`'s Destroying ends one in progress.
function HudInputs.drag(
	band: GuiButton,
	owner: Instance,
	move: (x: number) -> (),
	finish: () -> (),
	accepts: ((number) -> boolean)?
): () -> ()
	local dragging: InputObject? = nil -- the touch or the mouse button dragging it
	local changed: RBXScriptConnection? = nil
	local ended: RBXScriptConnection? = nil
	local function stop()
		dragging = nil
		if changed ~= nil then
			changed:Disconnect()
			changed = nil
		end
		if ended ~= nil then
			ended:Disconnect()
			ended = nil
		end
	end
	local function onChanged(input: InputObject)
		local held = dragging
		if held == nil then
			return
		end
		if
			input == held
			or (
				held.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseMovement
			)
		then
			move(input.Position.X)
		end
	end
	local function onEnded(input: InputObject)
		local held = dragging
		if
			held ~= nil
			and (
				input == held
				or (
					input.UserInputType == held.UserInputType
					and input.UserInputType == Enum.UserInputType.MouseButton1
				)
			)
		then
			stop()
			finish()
		end
	end
	band.InputBegan:Connect(function(input: InputObject)
		if not isPointer(input) or (accepts ~= nil and not accepts(input.Position.X)) then
			return
		end
		stop()
		dragging = input
		changed = UserInputService.InputChanged:Connect(onChanged)
		ended = UserInputService.InputEnded:Connect(onEnded)
		move(input.Position.X)
	end)
	owner.Destroying:Connect(stop)
	return stop
end

local function paintSlider(slider: Slider)
	local scale, offset = HudLayout.knobSpan(HudLook.number(N.KnobSize), slider.value)
	slider.fill.Size = UDim2.new(scale, offset, 1, 0)
	slider.knob.Position = UDim2.new(scale, offset, 0.5, 0)
	HudText.text(slider.readoutText, slider.readout(slider.value))
end

local function rail(band: GuiObject, accent: Color3?): (Frame, Frame, Frame)
	local railH, knobPx = HudLook.number(N.RailHeight), HudLook.number(N.KnobSize)
	local lit = if accent ~= nil then accent else HudLook.color(N.Led)
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0, 0.5)
	r.Position = UDim2.fromScale(0, 0.5)
	r.Size = UDim2.new(1, 0, 0, railH)
	r.BackgroundColor3 = HudLook.color(N.Led)
	r.BackgroundTransparency = HudLook.number(N.RailFillTransparency)
	r.BorderSizePixel = 0
	HudLook.corner(r)
	local edge =
		HudLook.stroke(r, HudLook.color(N.Led), HudLook.number(N.RailBorderTransparency), HudLook.number(N.Hairline))
	edge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	r.Parent = band
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = lit
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	HudLook.corner(fill)
	fill.Parent = r
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(knobPx, knobPx)
	knob.ZIndex = 3
	glass(knob)
	knob.BackgroundTransparency = 0
	HudLook.corner(knob)
	local knobRing = HudLook.stroke(knob, lit, 0, HudLook.number(N.RingWidth))
	knobRing.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	knob.Parent = r
	return r, fill, knob
end

-- the notches on the rail: RingWidth wide, half the rail tall, at the resting ring's strength
local function notches(r: Frame, at: { number }): { Frame }
	local knobPx, railH = HudLook.number(N.KnobSize), HudLook.number(N.RailHeight)
	local drawn = {}
	for _, v in at do
		local scale, offset = HudLayout.knobSpan(knobPx, v)
		local notch = Instance.new("Frame")
		notch.AnchorPoint = Vector2.new(0.5, 0.5)
		notch.Position = UDim2.new(scale, offset, 0.5, 0)
		notch.Size = UDim2.fromOffset(HudLook.number(N.RingWidth), railH / 2)
		notch.BackgroundColor3 = HudLook.color(N.Led)
		notch.BackgroundTransparency = HudLook.number(N.RingTransparency)
		notch.BorderSizePixel = 0
		notch.ZIndex = 1
		notch.Parent = r
		table.insert(drawn, notch)
	end
	return drawn
end

-- the tick labels under the band, a LabelHeight row at y
local function ticks(root: Frame, y: number, list: { Tick }): { TextLabel }
	local knobPx, rowH = HudLook.number(N.KnobSize), HudLook.number(N.LabelHeight)
	local drawn = {}
	for i, tick in list do
		local scale, offset, anchor = HudLayout.tickSpan(i, #list, tick.at, knobPx)
		local t: TextLabel = HudText.new("TextLabel", nil, {
			text = tick.text,
			size = HudText.Size.Label,
			role = HudText.Role.Secondary,
		})
		t.AnchorPoint = Vector2.new(anchor, 0)
		t.Position = UDim2.new(scale, offset, 0, y)
		t.Size = UDim2.fromOffset(0, rowH)
		t.AutomaticSize = Enum.AutomaticSize.X
		t.Parent = root
		table.insert(drawn, t)
	end
	return drawn
end

-- a slider's height: its label row, its band and, when it has ticks, their row
local function sliderHeight(tickCount: number): number
	local rowH = HudLook.number(N.LabelHeight)
	return rowH + HudLook.number(N.SliderHitHeight) + (if tickCount > 0 then rowH else 0)
end

function HudInputs.slider(parent: Instance?, opts: SliderOptions): Slider
	local rowH, bandH = HudLook.number(N.LabelHeight), HudLook.number(N.SliderHitHeight)
	local tickList = if opts.ticks ~= nil then opts.ticks else {}
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.Size = UDim2.new(1, 0, 0, sliderHeight(#tickList))
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, rowH)
	row.Parent = root
	-- the title at the left and the readout at the right, each as wide as its words: two boxes that never overlap
	local title = label(
		row,
		{ text = opts.label, size = HudText.Size.Label, role = HudText.Role.Primary },
		Enum.TextXAlignment.Left
	)
	local readoutText = label(row, { size = HudText.Size.Label }, Enum.TextXAlignment.Right)
	for _, t in { title, readoutText } do
		t.Size = UDim2.fromOffset(0, rowH)
		t.AutomaticSize = Enum.AutomaticSize.X
	end
	readoutText.AnchorPoint = Vector2.new(1, 0)
	readoutText.Position = UDim2.fromScale(1, 0)
	local band: TextButton = HudText.new("TextButton", nil)
	band.BackgroundTransparency = 1
	band.Position = UDim2.fromOffset(0, rowH)
	band.Size = UDim2.new(1, 0, 0, bandH)
	band.Parent = root
	local r, fill, knob = rail(band, opts.accent)
	local slider: Slider = {
		kind = KIND.Slider,
		root = root,
		rail = r,
		fill = fill,
		knob = knob,
		readoutText = readoutText,
		readout = opts.readout,
		value = HudLayout.clamp01(opts.value),
		snaps = opts.snaps,
		notches = notches(r, if opts.notches ~= nil then opts.notches else {}),
		ticks = ticks(root, rowH + bandH, tickList),
	}
	HudInputs.drag(band, root, function(x: number)
		local raw = HudLayout.valueAt(x - r.AbsolutePosition.X, r.AbsoluteSize.X, knob.AbsoluteSize.X)
		local v = HudLayout.snap(raw, slider.snaps)
		if v == slider.value then
			return
		end
		slider.value = v
		paintSlider(slider)
		if opts.onChange ~= nil then
			opts.onChange(v, false)
		end
	end, function()
		if opts.onChange ~= nil then
			opts.onChange(slider.value, true)
		end
	end)
	paintSlider(slider)
	if parent ~= nil then
		root.Parent = parent
	end
	return slider
end

-- ---------------------------------------------------------------- field

function HudInputs.field(parent: Instance?, opts: FieldOptions): Field
	local root = Instance.new("Frame")
	root.Size = UDim2.new(1, 0, 0, HudLook.number(N.ChipHeight))
	glass(root)
	HudLook.corner(root)
	local edge =
		HudLook.stroke(root, HudLook.color(N.Led), HudLook.number(N.FieldRingTransparency), HudLook.number(N.RingWidth))
	edge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, HudLook.number(N.ChipPaddingX))
	inset.PaddingRight = UDim.new(0, HudLook.number(N.ChipPaddingX))
	inset.Parent = root
	local keep = if opts.keep ~= nil then opts.keep else HudText.Keep.Typed
	local box: TextBox = HudText.new("TextBox", nil, { text = opts.text, size = HudText.Size.Chip, keep = keep })
	box.BackgroundTransparency = 1
	box.ClearTextOnFocus = false
	box.Size = UDim2.fromScale(1, 1)
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextTruncate = Enum.TextTruncate.AtEnd
	if opts.placeholder ~= nil then
		HudText.placeholder(box, opts.placeholder)
	end
	box.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed and opts.onSubmit ~= nil then
			opts.onSubmit(box.Text)
		end
	end)
	box.Parent = root
	if parent ~= nil then
		root.Parent = parent
	end
	return { root = root, box = box }
end

-- ---------------------------------------------------------------- setters

-- HudInputs.setValue on a stepper (a whole value within min..max) or a slider (0..1); neither fires onChange
function HudInputs.setValue(handle: Stepper | Slider, value: number)
	if handle.kind == KIND.Stepper then
		local stepper = handle
		local held = math.clamp(value, stepper.min, stepper.max)
		if held ~= value then
			warn(WARN .. "setValue: " .. tostring(value) .. " is outside the stepper's range; shown as " .. held)
		end
		stepper.value = held
		paintStepper(stepper)
	else
		local slider = handle
		slider.value = HudLayout.clamp01(value)
		paintSlider(slider)
	end
end

function HudInputs.setNotches(slider: Slider, at: { number }?, snaps: { number }?, tickList: { Tick }?)
	for _, notch in slider.notches do
		notch:Destroy()
	end
	for _, t in slider.ticks do
		t:Destroy()
	end
	local list = if tickList ~= nil then tickList else {}
	local y = HudLook.number(N.LabelHeight) + HudLook.number(N.SliderHitHeight)
	slider.notches = notches(slider.rail, if at ~= nil then at else {})
	slider.ticks = ticks(slider.root, y, list)
	slider.snaps = snaps
	slider.root.Size = UDim2.new(slider.root.Size.X, UDim.new(0, sliderHeight(#list)))
end

function HudInputs.setMax(stepper: Stepper, max: number)
	stepper.max = math.max(max, stepper.min)
	if stepper.value > stepper.max then
		stepper.value = stepper.max
	end
	paintStepper(stepper)
end

function HudInputs.destroy(handle: Stepper | Switch | Slider | Field)
	handle.root:Destroy()
end

return HudInputs
