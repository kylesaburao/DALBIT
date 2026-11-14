--!strict
-- MixStripLayout: where each part of the hall DJ panel's centre wave strip sits, pure numbers at scale 1 (no Roblox API;
-- requires MixNames and MixStripConfig). The strip is one slot across the top of the panel: lane A over lane B over the phase
-- row, each lane with its deck's tag at the left and its beats-to-next-phrase box in the gutter at the right, the phase
-- meter's cells between the A and B zones and its readout in the gutter (WaveStrip.dc.html "Parts and rules").
--   MixStripLayout.height(profile) -> number          the slot's height: two lanes, the phase row and the seam between them
--   MixStripLayout.laneWidth(profile, width) -> number   the lane's width in a strip of `width`
--   MixStripLayout.build(profile, width) -> Layout    every rect relative to the strip's top left
--       lane / tag / hint / count   by deck id; the lane is its outer box (ring included)
--       zone                        by deck id: the letter A at the meter's left end, B at its right
--       cells                       the meter's cell area between the zones; cell: the cell's width; step: cell and gap
--       readout                     the phase readout's box in the gutter
-- Types: Rect, Layout. Tested by tests/mix_strip_layout.luau.
local MixNames = require("./MixNames")
local MixStripConfig = require("./MixStripConfig")

local Deck = MixNames.Deck
local Columns, Phase, SEAM = MixStripConfig.Columns, MixStripConfig.Phase, MixStripConfig.Seam

export type Rect = { x: number, y: number, w: number, h: number }
export type Profile = MixStripConfig.Profile
export type Layout = {
	height: number,
	lane: { [string]: Rect },
	tag: { [string]: Rect },
	hint: { [string]: Rect },
	count: { [string]: Rect },
	zone: { [string]: Rect },
	cells: Rect,
	cell: number,
	step: number,
	readout: Rect,
}

local MixStripLayout = {}

function MixStripLayout.height(profile: Profile): number
	return 2 * profile.Lane + 2 * SEAM + profile.Phase
end

function MixStripLayout.laneWidth(profile: Profile, width: number): number
	return width - profile.Tag - Columns.Gap - Columns.Gap - Columns.Gutter
end

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

function MixStripLayout.build(profile: Profile, width: number): Layout
	local laneW = MixStripLayout.laneWidth(profile, width)
	local laneX = profile.Tag + Columns.Gap
	local gutterX = laneX + laneW + Columns.Gap
	local layout: Layout = {
		height = MixStripLayout.height(profile),
		lane = {},
		tag = {},
		hint = {},
		count = {},
		zone = {},
		cells = rect(0, 0, 0, 0),
		cell = 0,
		step = 0,
		readout = rect(0, 0, 0, 0),
	}
	for row, id in { Deck.A, Deck.B } do
		local y = (row - 1) * (profile.Lane + SEAM)
		layout.lane[id] = rect(laneX, y, laneW, profile.Lane)
		layout.tag[id] = rect(0, y + (profile.Lane - profile.Tag) / 2, profile.Tag, profile.Tag)
		local boxY = y + (profile.Lane - Columns.CountH) / 2
		layout.hint[id] = rect(gutterX, boxY, Columns.Hint, Columns.CountH)
		layout.count[id] = rect(gutterX + Columns.Hint + Columns.HintGap, boxY, Columns.CountW, Columns.CountH)
	end
	local phaseY = 2 * (profile.Lane + SEAM)
	layout.zone[Deck.A] = rect(laneX, phaseY, Phase.Zone, profile.Phase)
	layout.zone[Deck.B] = rect(laneX + laneW - Phase.Zone, phaseY, Phase.Zone, profile.Phase)
	local cellsW = laneW - 2 * Phase.Zone
	layout.cells = rect(laneX + Phase.Zone, phaseY, cellsW, profile.Phase)
	layout.cell = (cellsW - (Phase.Cells - 1) * SEAM) / Phase.Cells
	layout.step = layout.cell + SEAM
	layout.readout = rect(gutterX, phaseY, Columns.Gutter, profile.Phase)
	return layout
end

return table.freeze(MixStripLayout)
