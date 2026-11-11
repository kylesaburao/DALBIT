--!strict
-- The wide MOON panel's scales, breakpoint and lanes (brief 61 items 107 to 113; docs/detail-notes/61/moon-ui, note n1
-- "Breakpoints"): pure Luau on plain values, no Roblox API, so the offline tests drive it
-- (studio/player/tests/moon_layout.luau). `D` is Kit.Display's spacing system (or any block that copies it, as
-- Kit.MoonPanel does); `V` is Kit.MoonPanel's geometry. Sizes are px at ReferenceHeight ("reference px") unless named
-- device px; W and h are the viewport's device px.
--   MoonLayout.Mode.<m>                       Wide, Compact
--   MoonLayout.hudScale(h, D) -> s            the HUD scale every edge disc and HUD uses: h / ReferenceHeight within
--                                             MinScale..MaxScale (SettingsRules.scale)
--   MoonLayout.besideDisc(W, s, V) -> a       device px left beside the disc column: W - DiscColumn x s
--   MoonLayout.panelScale(W, h, D, V) -> (p, s)   the panel's own scale p = min(s, a / PanelWidthMin), and s
--   MoonLayout.mode(W, h, D, V, override?) -> Mode   Wide while p is 1 or more, else Compact; `override` (a Studio
--                                             fixture's forced mode) wins when given
--   MoonLayout.panelWidth(W, h, D, V) -> ref px   min(PanelWidthMax, a / p): the wide panel's width under UIScale p,
--                                             never wider than the room beside the disc column
--   MoonLayout.fullHeight(h, topInset, p, D, V) -> ref px   a full-height tab's panel height: PanelHeightFull, cut
--                                             only where the screen under the top inset (GuiService.TopbarInset's
--                                             height, device px) is shorter, ScreenMargin kept above and below
--   MoonLayout.columns(panelW, V) -> Columns  SHOP's lanes at that panel width: the index and pane fixed, the grid
--                                             flexing GridMin..GridMax
--   MoonLayout.compact(W, h, insets, s, D, V) -> Rect   the compact panel in device px under UIScale 1, placed in the
--                                             ScreenGui's frame inside the safe insets: ScreenMargin x s from its
--                                             left, top and bottom, and the disc column (DiscColumn x s) kept on its
--                                             right, as EdgeSlot places the discs
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonLayout. Mirror of studio/player/client/MoonLayout.luau in the
-- project folder.
local SettingsRules = require("./SettingsRules")

-- Kit.Display's spacing system, as far as the layout reads it
export type Display = {
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	ScreenMargin: number,
	ButtonGap: number,
}

-- Kit.MoonPanel's geometry, as far as the layout reads it
export type Panel = {
	PanelPadding: number,
	DiscColumn: number,
	PanelWidthMin: number,
	PanelWidthMax: number,
	PanelHeightFull: number,
	IndexWidth: number,
	GridMin: number,
	GridMax: number,
	PaneWidth: number,
	ColumnGap: number,
}

export type Mode = "Wide" | "Compact"
export type Columns = { index: number, grid: number, pane: number }
export type Insets = { top: number, left: number, right: number, bottom: number }
export type Rect = { x: number, y: number, width: number, height: number }

local MODE = table.freeze({
	Wide = "Wide" :: Mode,
	Compact = "Compact" :: Mode,
})

local MoonLayout = {}

MoonLayout.Mode = MODE

function MoonLayout.hudScale(h: number, D: Display): number
	return SettingsRules.scale(h, D)
end

function MoonLayout.besideDisc(W: number, s: number, V: Panel): number
	return W - V.DiscColumn * s
end

function MoonLayout.panelScale(W: number, h: number, D: Display, V: Panel): (number, number)
	local s = MoonLayout.hudScale(h, D)
	return math.min(s, MoonLayout.besideDisc(W, s, V) / V.PanelWidthMin), s
end

function MoonLayout.mode(W: number, h: number, D: Display, V: Panel, override: Mode?): Mode
	if override ~= nil then
		return override
	end
	local p = MoonLayout.panelScale(W, h, D, V)
	return if p >= 1 then MODE.Wide else MODE.Compact
end

function MoonLayout.panelWidth(W: number, h: number, D: Display, V: Panel): number
	local p, s = MoonLayout.panelScale(W, h, D, V)
	return math.min(V.PanelWidthMax, MoonLayout.besideDisc(W, s, V) / p)
end

function MoonLayout.fullHeight(h: number, topInset: number, p: number, D: Display, V: Panel): number
	return math.min(V.PanelHeightFull, (h - topInset) / p - 2 * D.ScreenMargin)
end

-- the panel's fixed parts across: its padding on both sides, the index and pane lanes and the two gaps between lanes
local function fixedAcross(V: Panel): number
	return 2 * V.PanelPadding + V.IndexWidth + V.PaneWidth + 2 * V.ColumnGap
end

function MoonLayout.columns(panelW: number, V: Panel): Columns
	return {
		index = V.IndexWidth,
		grid = math.clamp(panelW - fixedAcross(V), V.GridMin, V.GridMax),
		pane = V.PaneWidth,
	}
end

function MoonLayout.compact(W: number, h: number, insets: Insets, s: number, D: Display, V: Panel): Rect
	local margin = D.ScreenMargin * s
	return {
		x = margin,
		y = margin,
		width = W - insets.left - insets.right - V.DiscColumn * s,
		height = h - insets.top - insets.bottom - 2 * margin,
	}
end

return table.freeze(MoonLayout)
