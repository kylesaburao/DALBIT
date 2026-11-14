--!strict
-- MixPanelLayout: where every element of the hall player DJ panel sits, as pure numbers (brief 61 items 89 to 93 and 114
-- to 129; the final boards in docs/detail-notes/61/dj-ui/: Main, Tablet, PhoneCompact and Metrics). No Roblox API. The
-- facade over its build: MixLayoutCtx (types, context, primitives), MixLayoutParts (the pieces both modes draw),
-- MixLayoutOverlays (lists and the MORE menu), MixLayoutDeck (a deck's face and TOOLS page), MixLayoutFull and MixLayoutTabs (each mode at scale 1) and MixLayoutPlace
-- (check, mode test, placing, clearance); it also requires MixPanelConfig, MixPanelFit and MixPanelNames. A thin client
-- script reads the result and places the GUI.
--   MixPanelLayout.compute(input): Result
--     input    viewport (px), kind (InputKind: mouse, touch, gamepad), display (the Kit.Display values it reads), open,
--              tab (Tab: which tab shows in the tabs mode), moreOpen (the MORE menu is open), listDeck (the deck whose LOAD list is
--              open: DeckN.TrackList under the wave strip over the deck's column, or its tab's body), pickerOpen (the INVITE B2B
--              guest picker beside the MORE menu); both optional; tools (each deck whose TOOLS page is open, MixLayoutDeck: the page
--              replaces the deck's hot cue row and the grid's right column), optional; rail and safe (MixPanelFit's: the right-edge rail's width
--              and the device's safe insets), optional; topbar (the device's topbar band in px, HudViewport.topbar: the
--              tabs panel starts under the larger of it and MixPanelConfig.Tabs.Top), optional; hud (the HUD scale,
--              SettingsRules.scale: MixPanelFit's gap to the rail scales by it, brief 61 item 183.1), optional; padHints (a gamepad's key hint row is kept clear as a keyboard's), optional;
--              title (the header's title as shown, the bound venue's panel title, with its measured width: the full
--              header's title row grows to it, MixLayoutFull), optional: the hall's Text[Element.Title] without it;
--              measure (Measure: every word's width at scale 1 that shows it whole at the panel's scale, MixPanelText.rowWidth
--              as MixPanel.client passes it), optional: TextAdvanceEstimate's without it
--     result   mode (Mode: full, tabs), scale, panel (the panel's rect in viewport px), elements (name to Entry: rect in
--              viewport px, kind, role (MixPanelNames.Role), interactive, parent, text and textSize in px, tone (Value or
--              Label: its size and role) and align, cells for a meter), order (names, parents first), colors (the DJ
--              waveforms'), tab (tabs mode only); a closed panel has no elements
--   Fit:      the rail kept clear, the phone rule and the room are MixPanelFit's (items 155 and 158): on a phone the tabs
--             panel takes the width inside the safe insets (the rail then shows only the panel's own DECKS disc) and stands
--             over the bottom safe inset.
--   Modes:    full when the screen is fullMinWidth (MixPanelFit: the panel, the margin and the rail kept clear) by
--             MixConfig.Input.TabsBelowHeight or more (item 129): the Main board at clamp(height / ReferenceHeight, 1,
--             MaxScale) and never wider, with its left, than the room left of the rail, anchored bottom left
--             MixPanelConfig.Full.Left in at its scale, with the hall chat window
--             and the key hint row kept clear above it (Kind.Region rects, not drawn). Under either size the DECK A, MIXER
--             and DECK B tabs: the Tablet board's 750 px wide panel at max(1, min(room / 750, (height - chat top and gap) /
--             325, MaxScale)), centred at the bottom in MixPanelFit.tabsRoom's room (left of the rail, or on a phone the
--             width inside the safe insets), or the PhoneCompact board's (MixPanelConfig.Tabs.Compact) when the room is
--             under 750; MixPanelFit.tabsHeight tall (the PhoneCompact board's 315 under the topbar on a short phone). Both PLAY buttons and the crossfader are pinned along the bottom of every tab. The panel never
--             scales below 1, so text stays Kit.Display.LabelTextSize or more and every target MixConfig.Input.TouchTarget
--             or more.
--   Units:    the layout is drawn at scale 1 and scaled once at the end; the chat window and key row are in screen px.
--   Names:    MixPanelNames (elements, parts, words, roles, focus graph). Hot cue pads: MixConfig.HotCue.Count.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelLayout. Tested by tests/mix_panel_layout.luau, tests/mix_panel_fit.luau
-- and studio/player/tests/dj_panel_clear.luau.
local MixLayoutCtx = require("./MixLayoutCtx")
local MixLayoutFull = require("./MixLayoutFull")
local MixLayoutOverlays = require("./MixLayoutOverlays")
local MixLayoutPlace = require("./MixLayoutPlace")
local MixLayoutTabs = require("./MixLayoutTabs")
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelFit = require("./MixPanelFit")
local MixPanelNames = require("./MixPanelNames")

local Mode, InputKind = MixPanelNames.Mode, MixPanelNames.InputKind
local newCtx, addMoreMenu = MixLayoutCtx.newCtx, MixLayoutOverlays.addMoreMenu
local buildFull, buildTabs = MixLayoutFull.buildFull, MixLayoutTabs.buildTabs
local validate, isFull, fullMinWidth = MixLayoutPlace.validate, MixLayoutPlace.isFull, MixLayoutPlace.fullMinWidth
local finish, closed, addClearance = MixLayoutPlace.finish, MixLayoutPlace.closed, MixLayoutPlace.addClearance

export type Rect = MixLayoutCtx.Rect
export type Rgb = MixLayoutCtx.Rgb
export type Display = MixLayoutCtx.Display
export type Input = MixLayoutCtx.Input
export type Title = MixLayoutCtx.Title
export type Measure = MixLayoutCtx.Measure
export type Entry = MixLayoutCtx.Entry
export type Colors = MixLayoutCtx.Colors
export type Result = MixLayoutCtx.Result

local function computeFull(input: Input): Result
	local d, view = input.display, input.viewport
	local ctx = newCtx(d, input.kind == InputKind.Touch, input.listDeck, input.measure)
	ctx.pickerOpen = input.pickerOpen == true
	ctx.tools = input.tools or {}
	ctx.title = input.title
	local height = buildFull(ctx)
	local full = MixPanelConfig.Full
	local scale = math.clamp(view.h / d.ReferenceHeight, 1, d.MaxScale)
	-- the panel and its left scale together and stay clear of the rail (the Metrics board's (W - 48) / 1152 cap)
	scale = math.min(scale, (view.w - MixPanelFit.clear(d, input.rail, input.hud)) / (full.Left + full.Width))
	if input.moreOpen then
		addMoreMenu(ctx)
	end
	local origin = {
		x = full.Left * scale,
		y = view.h - MixPanelFit.bottom(d, input.safe) - height * scale,
	}
	local result = finish(ctx, input, Mode.Full, scale, origin)
	addClearance(result, input)
	return result
end

local function computeTabs(input: Input): Result
	local d, view, tabs = input.display, input.viewport, MixPanelConfig.Tabs
	local ctx = newCtx(d, input.kind == InputKind.Touch, input.listDeck, input.measure)
	ctx.pickerOpen = input.pickerOpen == true
	ctx.tools = input.tools or {}
	local left, room = MixPanelFit.tabsRoom(view.w, d, input.rail, input.safe, input.hud)
	local panelW = math.min(tabs.Width, room)
	local height = buildTabs(ctx, input.tab, panelW, (MixPanelFit.tabsHeight(view.h, d, input.safe, input.topbar)))
	local fitHeight = (view.h - MixPanelConfig.Chat.Top - d.RowGap) / height
	local scale = math.max(1, math.min(room / tabs.Width, fitHeight, d.MaxScale))
	if input.moreOpen then
		addMoreMenu(ctx)
	end
	local origin = {
		x = left + (room - panelW * scale) / 2,
		y = view.h - MixPanelFit.bottom(d, input.safe) - height * scale,
	}
	return finish(ctx, input, Mode.Tabs, scale, origin)
end

local function compute(input: Input): Result
	validate(input)
	if not input.open then
		return closed(input)
	end
	if isFull(input) then
		return computeFull(input)
	end
	return computeTabs(input)
end

return table.freeze({
	compute = compute,
	fullMinWidth = fullMinWidth,
})
