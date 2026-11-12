--!strict
-- The MOON item pane's screen space (brief 61 items 170, 175 to 177 and 179; the item states of the approved boards
-- docs/detail-notes/61/moon-ui Shop, PhoneItem, PhoneShort and Tablet; docs/ui-spec/moonlight-hud/components.md
-- section 5 "Pane"): what the engine's layout objects can't decide for the pane's Fusion tree, and the blocks its offline
-- test (studio/player/tests/moon_item_pane.luau) proves apart and inside the pane at every size. Pure Luau on plain
-- values, no Roblox API. Sizes are px at ReferenceHeight (the panel lays out at max(PanelMinScale, s), so never under
-- these); `D` is Kit.Display and `V` Kit.MoonPanel, each as far as Sizes and Lane read them; `px` the TITLE, VALUE and
-- META tiers' text sizes (TierPx).
--   MoonItemPaneRules.profile(mode) -> HudNames.PaneLayout   the breakpoint: the wide MOON panel (MoonLayout.mode) takes
--       the Tall pane, the compact panel (phones, a small tablet) the Compact one
--   MoonItemPaneRules.lineBox(px, D) -> px   a text line's box on the grid: its size times LineHeight, up to whole Units
--   MoonItemPaneRules.priceHeight(px, D) -> px   the PriceBlock: the VALUE line's box, TightGap, the META line's box
--   MoonItemPaneRules.stackHeight(slots, D) -> px   an ActionStack of `slots` ButtonHeight rows RowGap apart
--   MoonItemPaneRules.parts(profile, px, D, V) -> HudTypes.PaneParts   the pane's groups' heights, one set for every
--       state: the PaneHeader (ButtonHeight), the preview (Tall ItemPreviewHeight; Compact the column's height beside
--       it), the PriceBlock, the stack (ItemStackSlots)
--   MoonItemPaneRules.gaps(profile, D) -> HudTypes.PaneGaps   SectionGap, BlockGap and the padding: Tall PanelPadding,
--       Compact none (the panel's body)
--   MoonItemPaneRules.plan(profile, px, D, V) -> HudTypes.PanePlan   HudPaneRules.plan of those parts and gaps: the
--       pane's one height in every state (item 177.2) and its groups' tops
--   MoonItemPaneRules.height(profile, px, D, V) -> px   that plan's height
--   MoonItemPaneRules.width(profile, bodyW, D) -> px   the pane's width: Tall PaneWidth (the stack's width inside
--       PanelPadding), Compact the panel body's width
--   MoonItemPaneRules.region(profile, box, px, D, V) -> Rect   where the pane stands: Tall on the right edge of SHOP's pane
--       lane (`box`, the lane: Kit.MoonPanel.PaneWidth wide, the rest of it widening the gap to the grid), Compact
--       the compact panel's body (`box`) from its top
--   MoonItemPaneRules.blocks(profile, w, px, D, V) -> Blocks   every block's rect in the pane w wide, from its top-left:
--       header, body (the preview, or the list or queue in its place), price with its value and meta lines, stack,
--       and each stack slot (`slots`) with its halves (`halves`, left and right). Tall: one column inside PanelPadding,
--       the preview the stack's width. Compact: the header across, under it the preview taking the width the
--       StackWidth column leaves, BlockGap between them
--   MoonItemPaneRules.titleRoom(headerW, backW, tagW, D) -> px   the title's one line in the PaneHeader: what BACK
--       (backW, 0 without) and the tag (tagW, 0 without) leave, RowGap after BACK and before the tag (the header's
--       parts' gap); a title wider steps down a tier, then cuts (HudType's fit, item 186.3)
--   MoonItemPaneRules.views(bodyW, bodyH, texts, D, P) -> Views   the preview's views' track (ON TABLE, ON SHOW: the words'
--       widths `texts` at HEADING, px) at the preview's foot, TrackPadding in: across at P.TabPaddingX where it fits the
--       preview's width inside TrackPadding, else at P.CompactTabPaddingXMin, else stacked (one option under another, as
--       wide as the widest, never wider than the preview); its box from the preview's top left (item 188.2: it fits its
--       column or stacks, never cut at the preview's edge), and `clear`, the band at the preview's foot the item's scene
--       keeps out of (the track's box and TrackPadding above it), so the item is framed clear of its own toggle
--   MoonItemPaneRules.Backing   the preview's backing plate role (HudText.PlateRole's Solid): the item stands on the
--       pane's opaque surface, never on the world through the glass (item 188.3)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonItemPaneRules. Mirror of studio/player/client/MoonItemPaneRules.luau
-- in the project folder.
local HudNames = require("./HudNames")
local HudPaneRules = require("./HudPaneRules")
local HudTypes = require("./HudTypes")
local MoonLayout = require("./MoonLayout")

export type Rect = { x: number, y: number, width: number, height: number }
-- Kit.Display's tokens the pane's space reads
export type Sizes = {
	Unit: number,
	LineHeight: number,
	ButtonHeight: number,
	StackWidth: number,
	PaneWidth: number,
	PanelPadding: number,
	TightGap: number,
	RowGap: number,
	SectionGap: number,
	BlockGap: number,
	TrackPadding: number,
	RingWidth: number,
}
-- the tiers' text sizes, px (Kit.Display's Tier<Name>Size read through HudLook.tier): TITLE, VALUE and META
export type TierPx = { title: number, value: number, meta: number }
-- Kit.MoonPanel's: the wide preview's height and the stack's slots
export type Lane = { ItemPreviewHeight: number, ItemStackSlots: number }
-- a stack slot's halves (a Pair row's keep and commit)
export type Halves = { left: Rect, right: Rect }
-- Kit.MoonPanel's tab paddings the views' track takes (its full one and the least)
export type ViewPads = { TabPaddingX: number, CompactTabPaddingXMin: number }
-- the views' track: its options' padding, whether it stacks, its box in the preview, and the band at the preview's foot
-- (px) the item's scene keeps clear of
export type Views = { padX: number, vertical: boolean, box: Rect, clear: number }
export type Blocks = {
	header: Rect,
	body: Rect,
	price: Rect,
	value: Rect,
	meta: Rect,
	stack: Rect,
	slots: { Rect },
	halves: { Halves },
}

local Layout = HudNames.PaneLayout

local MoonItemPaneRules = {}
MoonItemPaneRules.Backing = "Solid" :: HudTypes.Plate

function MoonItemPaneRules.profile(mode: MoonLayout.Mode): HudNames.PaneLayout
	return if mode == MoonLayout.Mode.Wide then Layout.Tall else Layout.Compact
end

function MoonItemPaneRules.lineBox(px: number, D: Sizes): number
	return math.ceil(px * D.LineHeight / D.Unit) * D.Unit
end

function MoonItemPaneRules.priceHeight(px: TierPx, D: Sizes): number
	return MoonItemPaneRules.lineBox(px.value, D) + D.TightGap + MoonItemPaneRules.lineBox(px.meta, D)
end

function MoonItemPaneRules.stackHeight(slots: number, D: Sizes): number
	return slots * D.ButtonHeight + math.max(0, slots - 1) * D.RowGap
end

-- the column the PriceBlock and stack stand in: the PriceBlock, SectionGap, the stack
local function columnHeight(px: TierPx, D: Sizes, V: Lane): number
	return MoonItemPaneRules.priceHeight(px, D) + D.SectionGap + MoonItemPaneRules.stackHeight(V.ItemStackSlots, D)
end

-- the pane's groups' heights, the same in every state (the stack keeps its slots, the PriceBlock its META line), and
-- its gaps: Tall a plate with PanelPadding, Compact the panel's body (nested, no padding of its own)
function MoonItemPaneRules.parts(profile: HudNames.PaneLayout, px: TierPx, D: Sizes, V: Lane): HudTypes.PaneParts
	return {
		header = D.ButtonHeight,
		preview = if profile == Layout.Tall then V.ItemPreviewHeight else 0,
		price = MoonItemPaneRules.priceHeight(px, D),
		stack = MoonItemPaneRules.stackHeight(V.ItemStackSlots, D),
	}
end

function MoonItemPaneRules.gaps(profile: HudNames.PaneLayout, D: Sizes): HudTypes.PaneGaps
	return {
		sectionGap = D.SectionGap,
		blockGap = D.BlockGap,
		padding = if profile == Layout.Tall then D.PanelPadding else 0,
	}
end

function MoonItemPaneRules.plan(profile: HudNames.PaneLayout, px: TierPx, D: Sizes, V: Lane): HudTypes.PanePlan
	local parts = MoonItemPaneRules.parts(profile, px, D, V)
	return HudPaneRules.plan(profile, { parts }, MoonItemPaneRules.gaps(profile, D))
end

function MoonItemPaneRules.height(profile: HudNames.PaneLayout, px: TierPx, D: Sizes, V: Lane): number
	return MoonItemPaneRules.plan(profile, px, D, V).height
end

function MoonItemPaneRules.width(profile: HudNames.PaneLayout, bodyW: number, D: Sizes): number
	return if profile == Layout.Tall then D.PaneWidth else bodyW
end

function MoonItemPaneRules.region(profile: HudNames.PaneLayout, box: Rect, px: TierPx, D: Sizes, V: Lane): Rect
	local w = MoonItemPaneRules.width(profile, box.width, D)
	return { x = box.x + box.width - w, y = box.y, width = w, height = MoonItemPaneRules.height(profile, px, D, V) }
end

local function rect(x: number, y: number, width: number, height: number): Rect
	return { x = x, y = y, width = width, height = height }
end

-- the PriceBlock at (x, y), the stack SectionGap under it, and the stack's slots and halves
local function column(b: Blocks, x: number, y: number, px: TierPx, D: Sizes, V: Lane)
	local valueH = MoonItemPaneRules.lineBox(px.value, D)
	b.price = rect(x, y, D.StackWidth, MoonItemPaneRules.priceHeight(px, D))
	b.value = rect(x, y, D.StackWidth, valueH)
	b.meta = rect(x, y + valueH + D.TightGap, D.StackWidth, MoonItemPaneRules.lineBox(px.meta, D))
	local top = y + b.price.height + D.SectionGap
	b.stack = rect(x, top, D.StackWidth, MoonItemPaneRules.stackHeight(V.ItemStackSlots, D))
	local half = (D.StackWidth - D.RowGap) / 2
	for i = 1, V.ItemStackSlots do
		local rowY = top + (i - 1) * (D.ButtonHeight + D.RowGap)
		table.insert(b.slots, rect(x, rowY, D.StackWidth, D.ButtonHeight))
		table.insert(b.halves, {
			left = rect(x, rowY, half, D.ButtonHeight),
			right = rect(x + half + D.RowGap, rowY, half, D.ButtonHeight),
		})
	end
end

function MoonItemPaneRules.blocks(profile: HudNames.PaneLayout, w: number, px: TierPx, D: Sizes, V: Lane): Blocks
	local empty = rect(0, 0, 0, 0)
	local b: Blocks = {
		header = empty,
		body = empty,
		price = empty,
		value = empty,
		meta = empty,
		stack = empty,
		slots = {},
		halves = {},
	}
	local tall = profile == Layout.Tall
	local inset = if tall then D.PanelPadding else 0
	local inner = w - 2 * inset
	local at = MoonItemPaneRules.plan(profile, px, D, V).offsets[1]
	b.header = rect(inset, at.header, inner, D.ButtonHeight)
	if tall then
		b.body = rect(inset, at.preview, inner, V.ItemPreviewHeight)
		column(b, inset, at.price, px, D, V)
	else
		b.body = rect(0, at.preview, inner - D.BlockGap - D.StackWidth, columnHeight(px, D, V))
		column(b, inner - D.StackWidth, at.price, px, D, V)
	end
	return b
end

function MoonItemPaneRules.titleRoom(headerW: number, backW: number, tagW: number, D: Sizes): number
	local room = headerW
	if backW > 0 then
		room -= backW + D.RowGap
	end
	if tagW > 0 then
		room -= tagW + D.RowGap
	end
	return room
end

-- the views' track across at padX: its options (each its words and padX either side, never under ButtonHeight), the
-- house track's TrackPadding inside and between them and its RingWidth line (MoonLayout.trackWidth)
local function across(texts: { number }, padX: number, D: Sizes): number
	local spacing = { padding = D.TrackPadding, gap = D.TrackPadding, line = D.RingWidth, padX = padX }
	return MoonLayout.trackWidth(texts, D.ButtonHeight, spacing, padX)
end

function MoonItemPaneRules.views(bodyW: number, bodyH: number, texts: { number }, D: Sizes, P: ViewPads): Views
	local inside = bodyW - 2 * D.TrackPadding
	local least = math.min(P.TabPaddingX, P.CompactTabPaddingXMin)
	local function at(w: number, h: number): Rect
		return rect(D.TrackPadding, bodyH - D.TrackPadding - h, w, h)
	end
	-- the band under the scene: the track's box and TrackPadding either side of it
	local function band(h: number): number
		return h + 2 * D.TrackPadding
	end
	for _, padX in { P.TabPaddingX, least } do
		local w = across(texts, padX, D)
		if w <= inside then
			local h = D.ButtonHeight + 2 * (D.TrackPadding + D.RingWidth)
			return { padX = padX, vertical = false, box = at(w, h), clear = band(h) }
		end
	end
	local widest = 0
	for _, t in texts do
		widest = math.max(widest, math.max(D.ButtonHeight, t + 2 * least))
	end
	local h = #texts * D.ButtonHeight + math.max(0, #texts - 1) * D.TrackPadding
	return { padX = least, vertical = true, box = at(math.min(widest, inside), h), clear = band(h) }
end

return table.freeze(MoonItemPaneRules)
