--!strict
-- The DANCE HUD's sliders (DanceHud: the speed slider and, in ECLIPSE, the camera-shake slider under it): each is the
-- shared HudInputs.slider (ReplicatedStorage.DalbitPlayer.HudInputs: label, readout, snaps, notches and ticks; its LED
-- fill, as the spec's slider, no accent), held in a holder frame so it can be rebuilt in place. The speed slider's notches are the steps of the dance playing
-- (DancePlay's reading: they change with the dance and the track's tempo) and HudInputs.slider takes its notches only
-- when built, so a new set of notches rebuilds it (never during a drag: the rebuild waits for the next show after the
-- release). This wrapper is the one place that converts between the slider's 0..1 and the value's min..max
-- (DanceHudLayout.fractionOf and valueAt).
-- The readout and the rail's labels are multiples (DanceHudRules.timesText: "1X", "1.5X"). A drag snaps to the
-- notches when there are any, else to step within min..max (smooth with no step), and calls onChange with the value
-- read gives for it (the step the dance picks, for the speed slider in ECLIPSE).
--
--   DanceHudSlider.new(spec) -> Slider
--     spec: { parent, order (its LayoutOrder), label (its heading), min, max, step?, value? (shown first), decimals
--             (the readout's), onChange(value), read, ticks? }
--     read(value?) -> (shown, notches?)   what a value shows as and the notches (values) to draw with it
--     ticks: { { text, at } } (at 0..1 along the rail)
--     slider.root              its holder (shown or hidden whole)
--     slider.show(value?)      shows a value (what read gives for it), rebuilding when read's notches changed
-- Nothing here holds a connection: the shared slider's end with its root.
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudSlider. Mirror of studio/club/client/DanceHudSlider.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./DanceHudNames")
local DanceHudLayout = require("./DanceHudLayout")
local DanceHudRules = require("./DanceHudRules")
local HudInputs = require(ReplicatedStorage.DalbitPlayer.HudInputs)

local DanceHudSlider = {}

export type Read = (number?) -> (number, { number }?)
export type Tick = HudInputs.Tick
export type Spec = {
	parent: Instance,
	order: number,
	label: string,
	min: number,
	max: number,
	step: number?,
	value: number?,
	decimals: number,
	onChange: (number) -> (),
	read: Read,
	ticks: { Tick }?,
}
export type Slider = { root: Frame, show: (number?) -> () }

function DanceHudSlider.new(spec: Spec): Slider
	local min, max, step, read = spec.min, spec.max, spec.step, spec.read
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.LayoutOrder = spec.order
	local stepSnaps = if step ~= nil
		then DanceHudLayout.fractions(DanceHudLayout.ticks(min, max, step), min, max)
		else nil

	local function readout(fraction: number): string
		return DanceHudRules.timesText(DanceHudLayout.valueAt(fraction, min, max, step), spec.decimals, N.Word.Times)
	end

	local slider: HudInputs.Slider? = nil
	local notches: { number }? = nil -- the notches drawn, as values
	local dragging = false

	local function build(fraction: number)
		if slider ~= nil then
			slider.root:Destroy()
		end
		local at = if notches ~= nil then DanceHudLayout.fractions(notches, min, max) else nil
		slider = HudInputs.slider(holder, {
			label = spec.label,
			value = fraction,
			readout = readout,
			snaps = if at ~= nil then at else stepSnaps,
			notches = at,
			ticks = spec.ticks,
			onChange = function(f: number, final: boolean)
				dragging = not final
				spec.onChange((read(DanceHudLayout.valueAt(f, min, max, step))))
			end,
		})
	end

	local function show(value: number?)
		local shown, steps = read(value)
		local fraction = DanceHudLayout.fractionOf(shown, min, max)
		local current = slider
		if current == nil or (not dragging and not DanceHudLayout.sameList(steps, notches)) then
			notches = steps
			build(fraction)
		else
			HudInputs.setValue(current, fraction)
		end
	end

	show(spec.value)
	holder.Parent = spec.parent
	return { root = holder, show = show }
end

return table.freeze(DanceHudSlider)
