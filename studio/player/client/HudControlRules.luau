--!strict
-- Bounded slider values and space left for a panel body after fixed rows.
-- Called by HudSlider and HudEdgePanel. Tested by tests/hud_controls.luau.
local HudTypes = require("./HudTypes")
local HudControlRules = {}

function HudControlRules.snap(spec: HudTypes.SliderSpec, value: number): number
	if value >= spec.max then
		return spec.max
	end
	return math.clamp(spec.min + math.round((value - spec.min) / spec.step) * spec.step, spec.min, spec.max)
end

-- Keep the content clear of a selection stroke drawn inside the hit area.
function HudControlRules.rowInset(ringWidth: number, focusGap: number): number
	return ringWidth + focusGap
end

function HudControlRules.rail(
	width: number,
	style: { MeterLabel: number, MeterValue: number, Gap: number }
): (number, number)
	local left = style.MeterLabel + style.Gap
	return left, math.max(0, width - left - style.Gap - style.MeterValue)
end

function HudControlRules.tabs(compact: boolean, visible: boolean?): boolean
	return if visible ~= nil then visible else compact
end

-- Only the body gets surplus height. The caller reserves enough height for
-- fixed rows and actions when choosing the panel's compact composition.
function HudControlRules.body(
	height: number,
	pad: number,
	rows: number,
	target: number,
	gap: number,
	footerHeight: number?
): (number, number, number)
	local top = pad + rows * (target + gap)
	local footer = math.max(0, footerHeight or 0)
	local footerTop = height - pad - footer
	local bottom = if footer > 0 then footerTop - gap else footerTop
	return top, math.max(0, bottom - top), footerTop
end

return table.freeze(HudControlRules)
