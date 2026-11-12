--!strict
-- The house Pane's maths (brief 61 items 177.2 and 179; docs/ui-spec/moonlight-hud/components.md section 5 "Pane" and
-- 1.5 "Scale"): what the engine's layout objects can't decide for HudPane. Pure Luau on plain numbers, no Roblox API:
-- the caller passes Kit.Display's spacing (read by name) and its groups' heights. Offline tests:
-- studio/player/tests/hud_pane.luau.
-- A Pane keeps one height in all its states, its tallest, with the spare room at the bottom (item 177.2). Its content
-- flows from the top:
--   Tall     PaneHeader, SectionGap, preview, BlockGap, PriceBlock, SectionGap, ActionStack: one column
--   Compact  PaneHeader, SectionGap, then two columns BlockGap apart: the preview (the rest of the width) and a
--            StackWidth column of the PriceBlock, SectionGap, the ActionStack
-- with `padding` on every side (PanelPadding; 0 for a Pane nested in an EdgePanel, whose own padding applies).
-- API (HudTypes.PaneRulesApi):
--   HudPaneRules.height(layout, parts, gaps) -> px     one state's height: its groups' heights in that layout
--   HudPaneRules.fixed(layout, states, gaps) -> px     the Pane's one height: the tallest of its states' heights
--   HudPaneRules.offsets(layout, parts, gaps) -> HudTypes.PaneOffsets   one state's blocks' tops, px down from the
--                                                      Pane's top (the padding included): Tall one under another,
--                                                      Compact the preview and the price side by side under the header
--   HudPaneRules.plan(layout, states, gaps) -> HudTypes.PanePlan   the Pane's one height (fixed) and each state's
--                                                      offsets, in the states' order: a screen lists its states'
--                                                      blocks and lays out by this
--   HudPaneRules.width(layout, gaps, stackWidth) -> px?   a Tall Pane's width (the stack's width and the padding each
--                                                      side: PaneWidth when padded); nil for Compact, which takes its
--                                                      parent's width
--   HudPaneRules.scale(s, panelMinScale) -> number     the scale a panel lays out at: max(PanelMinScale, s), so its text
--                                                      never drops under its reference size on any input
-- Kit values (read by name by the caller, px at ReferenceHeight): SectionGap, BlockGap, PanelPadding, StackWidth,
-- PanelMinScale.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudPaneRules. Mirror of studio/player/client/HudPaneRules.luau in the
-- project folder.
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

type Parts = HudTypes.PaneParts
type Gaps = HudTypes.PaneGaps

local function height(layout: HudNames.PaneLayout, parts: Parts, gaps: Gaps): number
	local column = parts.price + gaps.sectionGap + parts.stack
	local body = if layout == HudNames.PaneLayout.Compact
		then math.max(parts.preview, column)
		else parts.preview + gaps.blockGap + column
	return 2 * gaps.padding + parts.header + gaps.sectionGap + body
end

local function fixed(layout: HudNames.PaneLayout, states: { Parts }, gaps: Gaps): number
	local tallest = 0
	for _, parts: Parts in states do
		tallest = math.max(tallest, height(layout, parts, gaps))
	end
	return tallest
end

local function offsets(layout: HudNames.PaneLayout, parts: Parts, gaps: Gaps): HudTypes.PaneOffsets
	local header = gaps.padding
	local preview = header + parts.header + gaps.sectionGap
	local price = if layout == HudNames.PaneLayout.Compact then preview else preview + parts.preview + gaps.blockGap
	return { header = header, preview = preview, price = price, stack = price + parts.price + gaps.sectionGap }
end

local function plan(layout: HudNames.PaneLayout, states: { Parts }, gaps: Gaps): HudTypes.PanePlan
	local tops: { HudTypes.PaneOffsets } = {}
	for _, parts: Parts in states do
		table.insert(tops, offsets(layout, parts, gaps))
	end
	return { height = fixed(layout, states, gaps), offsets = tops }
end

local function width(layout: HudNames.PaneLayout, gaps: Gaps, stackWidth: number): number?
	if layout == HudNames.PaneLayout.Compact then
		return nil
	end
	return stackWidth + 2 * gaps.padding
end

local function scale(s: number, panelMinScale: number): number
	return math.max(panelMinScale, s)
end

local HudPaneRules: HudTypes.PaneRulesApi = table.freeze({
	height = height,
	fixed = fixed,
	offsets = offsets,
	plan = plan,
	width = width,
	scale = scale,
})

return HudPaneRules
