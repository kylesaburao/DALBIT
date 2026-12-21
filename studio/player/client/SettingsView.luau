--!strict
-- Settings' two sections, in configuration order. Desktop shows both with headings.
-- Compact uses the same controls under one selected tab. Positions are canvas pixels,
-- independent of the height HudLayout.panel gives the scrolling body.
-- Offline coverage: studio/player/tests/settings_view.luau
local HudFontMetrics = require("./HudFontMetrics")
local HudLayout = require("./HudLayout")
local Layout = require("./HudRailLayout")
local SettingsRules = require("./SettingsRules")

local SettingsView = {}
SettingsView.Labels = table.freeze({ "SOUND", "CONTROLS" })
SettingsView.Tab = table.freeze({ Sound = 1, Controls = 2 })

export type Metrics = {
	Target: number,
	Pad: number,
	Gap: number,
	SectionGap: number,
	Meta: number,
	Inner: number,
	MeterLabel: number,
	MeterValue: number,
	Action: number,
}
export type Page = {
	rows: { [string]: number },
	headings: { [number]: number },
	body: number,
	height: number,
	width: number,
	minimum: HudLayout.Minimum,
}

-- The combined desktop list and each compact tab have independent scroll
-- positions. Clamp both touches dragged past an edge and restores after resize.
local DESKTOP = 0
function SettingsView.scrollKey(compact: boolean, selected: number): number
	return if compact then selected else DESKTOP
end

function SettingsView.scrollY(position: number?, canvas: number, window: number): number
	return math.clamp(position or 0, 0, math.max(0, canvas - window))
end

function SettingsView.detail(on: boolean): string
	return if on then "ON" else "OFF"
end

function SettingsView.page(
	rules: SettingsRules.Rules,
	compact: boolean,
	selected: number,
	m: Metrics,
	switchWidth: number
): Page
	local rows, headings = {}, {}
	local y = 0
	local columns = m.MeterLabel + m.MeterValue
	-- Keep a readable width across both tabs even while chat is open.
	for _, name in rules.order do
		if rules.kinds[name] == SettingsRules.KIND.Toggle then
			local label = SettingsRules.labelOf(rules, name)
			columns = math.max(columns, math.ceil(HudFontMetrics.width(label, m.Action)) + switchWidth + m.Gap)
		end
	end
	local previous: number? = nil
	for _, name in rules.order do
		local section = if rules.kinds[name] == SettingsRules.KIND.Slider
			then SettingsView.Tab.Sound
			else SettingsView.Tab.Controls
		if compact and section ~= selected then
			continue
		end
		if not compact and previous ~= section then
			if previous ~= nil then
				y += m.SectionGap - m.Gap
			end
			headings[section] = y
			y += SettingsView.headingHeight(m) + m.Gap
		end
		rows[name] = y
		y += m.Target + m.Gap
		previous = section
	end
	local body = math.max(0, y - m.Gap)
	-- Header and optional tab track stay above the body.
	local fixed = (if compact then 2 else 1) * (m.Target + m.Gap) + 2 * m.Pad
	return {
		rows = rows,
		headings = headings,
		body = body,
		height = body + fixed,
		minimum = { w = columns + m.Target + 2 * (m.Gap + m.Pad), h = fixed + m.Target },
		width = m.Inner + 2 * m.Pad,
	}
end

function SettingsView.headingHeight(m: Metrics): number
	return m.Meta + m.Gap
end

SettingsView.rail = Layout.rail
SettingsView.midpoint = Layout.midpoint

return table.freeze(SettingsView)
