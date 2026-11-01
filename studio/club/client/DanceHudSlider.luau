--!strict
-- The DANCE HUD's sliders (DanceHud: the speed slider and, in ECLIPSE, the camera-shake slider under it): each is the
-- shared HudInputs.slider (ReplicatedStorage.DalbitPlayer.HudInputs: label, readout, snaps, notches and ticks; its LED
-- fill, as the spec's slider, no accent), built once. The speed slider's notches are the steps of the dance playing
-- (DancePlay's reading: they change with the dance and the track's tempo); a new set of notches goes to
-- HudInputs.setNotches, which redraws them in place (value, drag and width kept). This wrapper is the one place that
-- converts between the slider's 0..1 and the value's min..max (DanceHudLayout.fractionOf and valueAt).
-- The readout is the caller's words for the value (the speed's multiple, DanceHudRules.timesText: "1X", "1.5X"; the
-- shake's percent, DanceHudRules.percentText: "40%"); the rail's labels are the caller's ticks. A drag snaps to the
-- notches when there are any, else to step within min..max (smooth with no step), and calls onChange with the value
-- read gives for it (the step the dance picks, for the speed slider in ECLIPSE).
--
--   DanceHudSlider.new(spec) -> Slider
--     spec: { parent, order (its LayoutOrder), label (its heading), min, max, step?, value? (shown first),
--             readout(value) (the readout's words), onChange(value), read, ticks? }
--     read(value?) -> (shown, notches?)   what a value shows as and the notches (values) to draw with it
--     ticks: { { text, at } } (at 0..1 along the rail), kept through every change of notches
--     slider.root              the shared slider's root (shown or hidden whole)
--     slider.show(value?)      shows a value (what read gives for it), its notches redrawn when read's changed
-- Nothing here holds a connection: the shared slider's end with its root.
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudSlider. Mirror of studio/club/client/DanceHudSlider.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DanceHudLayout = require("./DanceHudLayout")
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
	readout: (number) -> string,
	onChange: (number) -> (),
	read: Read,
	ticks: { Tick }?,
}
export type Slider = { root: Frame, show: (number?) -> () }

function DanceHudSlider.new(spec: Spec): Slider
	local min, max, step, read = spec.min, spec.max, spec.step, spec.read
	local stepSnaps = if step ~= nil
		then DanceHudLayout.fractions(DanceHudLayout.ticks(min, max, step), min, max)
		else nil

	-- notches (values) as the slider's 0..1, and the snaps they give: the notches, else the steps
	local function along(notches: { number }?): ({ number }?, { number }?)
		local at = if notches ~= nil then DanceHudLayout.fractions(notches, min, max) else nil
		return at, if at ~= nil then at else stepSnaps
	end

	local shown, notches = read(spec.value) -- notches: the notches drawn, as values
	local at, snaps = along(notches)
	local slider = HudInputs.slider(spec.parent, {
		label = spec.label,
		value = DanceHudLayout.fractionOf(shown, min, max),
		readout = function(fraction: number): string
			return spec.readout(DanceHudLayout.valueAt(fraction, min, max, step))
		end,
		snaps = snaps,
		notches = at,
		ticks = spec.ticks,
		onChange = function(f: number)
			spec.onChange((read(DanceHudLayout.valueAt(f, min, max, step))))
		end,
	})
	slider.root.LayoutOrder = spec.order

	local function show(value: number?)
		local v, steps = read(value)
		if not DanceHudLayout.sameList(steps, notches) then
			notches = steps
			local newAt, newSnaps = along(steps)
			HudInputs.setNotches(slider, newAt, newSnaps, spec.ticks)
		end
		HudInputs.setValue(slider, DanceHudLayout.fractionOf(v, min, max))
	end

	return { root = slider.root, show = show }
end

return table.freeze(DanceHudSlider)
