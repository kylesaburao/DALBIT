--!strict
-- MixPanelOverlays: the DJ panel's header chips (HYPE, MORE) and its overlays: the scrolling track and guest lists and
-- the MORE menu. Pure numbers; requires MixPanelCtx, MixPanelConfig and MixPanelNames.
--   addHype / addMore(ctx, x, y, band): number   a chip right-aligned at x, centred in the band; returns its width
--   addList(ctx, name, area, maxH)                a header row and Rows rows in a plate, no taller than maxH
--   addMoreMenu(ctx)                              the MORE menu below its button, with the guest picker when open
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelOverlays. Tested through tests/mix_panel_layout.luau.

local MixPanelConfig = require("./MixPanelConfig")
local MixPanelNames = require("./MixPanelNames")
local MixPanelCtx = require("./MixPanelCtx")

local Element = MixPanelNames.Element
local Kind = MixPanelNames.Kind
local Role = MixPanelNames.Role
local Text = MixPanelNames.Text
type Rect = MixPanelCtx.Rect
type Ctx = MixPanelCtx.Ctx
local put, chipWidth = MixPanelCtx.put, MixPanelCtx.chipWidth

local function addHype(ctx: Ctx, x: number, y: number, band: number): number
	local w = chipWidth(ctx.m, Text[Element.Hype])
	put(
		ctx,
		Element.Hype,
		Kind.Button,
		x - w,
		y + (band - ctx.m.rowH) / 2,
		w,
		ctx.m.rowH,
		{ text = Text[Element.Hype] }
	)
	return w
end

local function addMore(ctx: Ctx, x: number, y: number, band: number): number
	local w = chipWidth(ctx.m, Text[Element.More])
	put(
		ctx,
		Element.More,
		Kind.Button,
		x - w,
		y + (band - ctx.m.rowH) / 2,
		w,
		ctx.m.rowH,
		{ text = Text[Element.More] }
	)
	return w
end

-- A scrolling list (the LOAD list or the guest picker): a header row, then Rows rows, in a plate padded by the row gap; no taller
-- than maxH, then fewer rows show. Overlay, so it may cover what is under it.
local function addList(ctx: Ctx, name: string, area: Rect, maxH: number)
	local m, list = ctx.m, MixPanelConfig.List
	local h = math.min(2 * m.gap + m.rowH + list.Rows * (m.rowH + m.gap), maxH)
	put(ctx, name, Kind.Overlay, area.x, area.y, math.min(list.Width, area.w), h)
end

-- The MORE menu opens below the MORE button, right-aligned with it, over whatever is under it.
local function addMoreMenu(ctx: Ctx)
	local more = ctx.entries[Element.More]
	if more == nil then
		return
	end
	local m = ctx.m
	local itemW = math.max(chipWidth(m, Text[Element.MoreInvite]), chipWidth(m, Text[Element.MoreLeave]))
	local w, h = itemW + 2 * m.gap, 2 * m.rowH + 3 * m.gap
	local x, y = more.rect.x + more.rect.w - w, more.rect.y + more.rect.h + m.unit
	put(ctx, Element.MoreMenu, Kind.Overlay, x, y, w, h)
	put(ctx, Element.MoreInvite, Kind.Button, x + m.gap, y + m.gap, itemW, m.rowH, {
		parent = Element.MoreMenu,
		text = Text[Element.MoreInvite],
	})
	if ctx.pickerOpen then
		local width = math.min(MixPanelConfig.List.Width, x - m.gap)
		local panel = ctx.entries[Element.Panel].rect
		addList(
			ctx,
			Element.GuestPicker,
			{ x = x - m.gap - width, y = y, w = width, h = 0 },
			panel.y + panel.h - y - m.gap
		)
	end
	put(ctx, Element.MoreLeave, Kind.Button, x + m.gap, y + 2 * m.gap + m.rowH, itemW, m.rowH, {
		parent = Element.MoreMenu,
		text = Text[Element.MoreLeave],
		role = Role.Danger,
	})
end

return table.freeze({
	addHype = addHype,
	addMore = addMore,
	addList = addList,
	addMoreMenu = addMoreMenu,
})
