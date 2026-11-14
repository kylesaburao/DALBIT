--!strict
-- MixLayoutOverlays: the hall player DJ panel's overlays, which may cover what is under them: a scrolling list (a deck's
-- LOAD list or the INVITE B2B guest picker) and the MORE menu below the MORE button with the picker beside it. Pure
-- numbers, no Roblox API; requires MixLayoutCtx, MixPanelConfig and MixPanelNames.
--   addList(ctx, name, area, maxH)   a header row, then MixPanelConfig.List.Rows rows in a plate padded by the row gap, no
--                                    taller than maxH (then fewer rows show), area.w wide (the caller's: List.Width, or
--                                    out to the edge of the controls it covers); its foot then moves down, within maxH,
--                                    past any control it would cut, so it covers each control under it whole
--   coverUnder(ctx, listName)        marks covered each control and word the list's rect overlaps (Entry.covered), so the view
--                                    hides them while the list is open
--   addMoreMenu(ctx)                 the menu right-aligned under MORE (nothing without MORE); the guest picker at its left
--                                    while ctx.pickerOpen
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLayoutOverlays. Tested through tests/mix_panel_layout.luau.
local MixLayoutCtx = require("./MixLayoutCtx")
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelNames = require("./MixPanelNames")

local Element, Kind, Role, Text = MixPanelNames.Element, MixPanelNames.Kind, MixPanelNames.Role, MixPanelNames.Text
local put, chipWidth = MixLayoutCtx.put, MixLayoutCtx.chipWidth

type Ctx = MixLayoutCtx.Ctx
type Rect = MixLayoutCtx.Rect

-- the foot of the first interactive entry that `x, y, w, h` cuts across its foot, below that foot and within `limit`; nil
-- for none
local function cutFoot(ctx: Ctx, x: number, y: number, w: number, h: number, limit: number): number?
	for _, entry in ctx.entries do
		local r = entry.rect
		local across = r.x < x + w and x < r.x + r.w and r.y < y + h
		local foot = r.y + r.h
		if entry.interactive and across and foot > y + h and foot <= limit then
			return foot
		end
	end
	return nil
end

-- A scrolling list (the LOAD list or the guest picker): a header row, then Rows rows, in a plate padded by the row gap; no taller
-- than maxH, then fewer rows show, and taller where a control under it would otherwise peek out below. Overlay, so it may
-- cover what is under it.
local function addList(ctx: Ctx, name: string, area: Rect, maxH: number)
	local m, list = ctx.m, MixPanelConfig.List
	local h = math.min(2 * m.gap + m.rowH + list.Rows * (m.rowH + m.gap), maxH)
	local foot = cutFoot(ctx, area.x, area.y, area.w, h, area.y + maxH)
	while foot ~= nil do
		h = foot - area.y
		foot = cutFoot(ctx, area.x, area.y, area.w, h, area.y + maxH)
	end
	put(ctx, name, Kind.Overlay, area.x, area.y, area.w, h)
end

-- The controls and words a LOAD list covers are marked covered, for the view to hide while the list is open: the list is a
-- modal pane over the deck's face, so no two visible elements overlap. A container holding the list, another overlay and a
-- kept-clear region are left as they are.
local function coverUnder(ctx: Ctx, listName: string)
	local list = ctx.entries[listName].rect
	for name, entry in ctx.entries do
		local r = entry.rect
		local leaf = entry.kind ~= Kind.Container and entry.kind ~= Kind.Overlay and entry.kind ~= Kind.Region
		local across = r.x < list.x + list.w and list.x < r.x + r.w and r.y < list.y + list.h and list.y < r.y + r.h
		if leaf and across and name ~= listName then
			entry.covered = true
		end
	end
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
	addList = addList,
	coverUnder = coverUnder,
	addMoreMenu = addMoreMenu,
})
