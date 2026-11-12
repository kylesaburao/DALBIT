--!strict
-- DjLineScreen: where the DJ LINE disc stands and what the panel beside it keeps clear of, in its GUI's px (brief 61 items
-- 159 and 165.4; the DjLine and PhoneDjLine boards' "Panel placement"). Pure Luau on numbers, no Roblox API; requires EdgeSlot.
-- The client (DjLine) hands the result to MixLinePanelLayout.place; the offline tests (studio/player/tests/dj_panel_clear.luau)
-- run the same two steps.
--   DjLineScreen.rail(input) -> Rail
--     input: order (Kit.Display.EdgeButtons), name (the DJ LINE disc's), present (EdgeSlot.shown), keep (the
--       EdgeCoverAttribute's value), w and h (the GUI's size), s (the HUD scale), spacing (EdgeSlot.Spacing), jump (the jump
--       button's box in the GUI, nil off touch), safeRight (the device's safe inset at the GUI's right, px), phone, runGap (Kit.Player.SprintDiscGap: the RUN disc's gap left of the
--       jump button, a share of its size)
--     rail: slot (the disc's EdgeSlot place, nil when it isn't present), shown (it is drawn: present and not under another
--       panel's cover, EdgeSlot.shows), right (the left edge of the rail's leftmost column; on a phone the disc's own
--       column, as the other discs hide while its panel is open), discTop (the disc's top), controls (the touch controls the
--       panel keeps clear of off a phone: the jump button and the RUN disc, ButtonSize at the HUD scale, centred on the jump
--       button runGap of its size left of it; none on a phone, where they hide while the panel is open, or off touch)
-- Types: Box, Input, Rail. ModuleScript at ReplicatedStorage.DalbitPlayer.DjLineScreen. Mirror of
-- studio/player/client/DjLineScreen.luau in the project folder.
local EdgeSlot = require("./EdgeSlot")

export type Box = { x: number, y: number, w: number, h: number }
export type Input = {
	order: string,
	name: string,
	present: { [string]: boolean },
	keep: unknown,
	w: number,
	h: number,
	s: number,
	spacing: EdgeSlot.Spacing,
	jump: Box?,
	safeRight: number,
	phone: boolean,
	runGap: number,
}
export type Rail = { slot: EdgeSlot.Slot?, shown: boolean, right: number, discTop: number, controls: { Box } }

local SEPARATOR = ","
local HALF = 0.5

local DjLineScreen = {}

function DjLineScreen.rail(input: Input): Rail
	local jumpTop = if input.jump ~= nil then input.jump.y else nil
	local slot = if input.present[input.name] == true
		then EdgeSlot.place(
			input.order,
			input.name,
			input.present,
			input.h,
			input.s,
			input.spacing,
			jumpTop,
			input.safeRight
		)
		else nil
	if slot == nil then
		return { slot = nil, shown = false, right = input.w, discTop = input.h * HALF, controls = {} }
	end
	local right = input.w - slot.inset - slot.size
	if not input.phone then
		for _, other in string.split(input.order, SEPARATOR) do
			if input.present[other] ~= false then
				local o = EdgeSlot.place(
					input.order,
					other,
					input.present,
					input.h,
					input.s,
					input.spacing,
					jumpTop,
					input.safeRight
				)
				if o ~= nil then
					right = math.min(right, input.w - o.inset - o.size)
				end
			end
		end
	end
	local controls: { Box } = {}
	local jump = input.jump
	if jump ~= nil and not input.phone then
		local size = input.spacing.ButtonSize * input.s
		table.insert(controls, jump)
		table.insert(controls, {
			x = jump.x - input.runGap * jump.w - size,
			y = jump.y + (jump.h - size) * HALF,
			w = size,
			h = size,
		})
	end
	return {
		slot = slot,
		shown = EdgeSlot.shows(input.name, input.keep),
		right = right,
		discTop = input.h * HALF - slot.rise - slot.size * HALF,
		controls = controls,
	}
end

return table.freeze(DjLineScreen)
