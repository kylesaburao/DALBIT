--!strict
-- MixPanelLayout: where every element of the hall player DJ panel sits, as pure numbers (brief 61 items 89 to 93 and 114
-- to 129; the final boards in docs/detail-notes/61/dj-ui/: Main, Tablet, PhoneCompact and Metrics). No Roblox API;
-- composes MixPanelCtx, MixPanelOverlays, MixPanelParts, MixPanelFull, MixPanelTabs and MixPanelPlace (the build and
-- placing modules). A thin client script reads the result and places the GUI.
--   MixPanelLayout.compute(input): Result
--     input    viewport (px), kind (InputKind: mouse, touch, gamepad), display (the Kit.Display values it reads), open,
--              tab (Tab: which tab shows in the tabs mode), moreOpen (the MORE menu is open), listDeck (the deck whose LOAD list is
--              open: DeckN.TrackList over the deck's column and waveform lane, or its tab's body), pickerOpen (the INVITE B2B
--              guest picker beside the MORE menu); both optional
--     result   mode (Mode: full, tabs), scale, panel (the panel's rect in viewport px), elements (name to Entry: rect in
--              viewport px, kind, role, interactive, parent, text and textSize in px, cells for a meter), order (names,
--              parents first), colors (the DJ waveforms'), tab (tabs mode only); a closed panel has no elements
--   Modes:    full when the screen is fullMinWidth (the panel, the margins and the DECKS disc column) by MixConfig.Input.TabsBelowHeight or more (item 129): the Main board at
--             clamp(height / ReferenceHeight, 1, MaxScale) and never wider than the room left of the disc column, anchored bottom left, with the hall chat window and the key hint
--             row placed clear above it. Under either size the DECK A, MIXER and DECK B tabs: the Tablet board's 750 px
--             wide panel at max(1, min((width - 2 margins) / 750, (height - chat top and gap) / 325, MaxScale)), centred at
--             the bottom, or the PhoneCompact board's (MixPanelConfig.Tabs.Compact) when the room is under 750. Both PLAY
--             buttons and the crossfader are pinned along the bottom of every tab. The panel never scales below 1, so text
--             stays Kit.Display.LabelTextSize or more and every target MixConfig.Input.TouchTarget or more.
--   Units:    the layout is drawn at scale 1 and scaled once at the end; the chat window and key row are in screen px.
--   Names:    MixPanelNames (elements, parts, words, roles, focus graph). Hot cue pads: MixConfig.HotCue.Count.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelLayout. Tested by tests/mix_panel_layout.luau.
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelNames = require("./MixPanelNames")
local MixPanelCtx = require("./MixPanelCtx")
local MixPanelFull = require("./MixPanelFull")
local MixPanelPlace = require("./MixPanelPlace")
local MixPanelTabs = require("./MixPanelTabs")

local Mode, InputKind = MixPanelNames.Mode, MixPanelNames.InputKind
local newCtx, validate, finish, closed =
	MixPanelCtx.newCtx, MixPanelPlace.validate, MixPanelPlace.finish, MixPanelPlace.closed
local fullMinWidth, isFull, addClearance = MixPanelPlace.fullMinWidth, MixPanelPlace.isFull, MixPanelPlace.addClearance
local buildFull, buildTabs = MixPanelFull.buildFull, MixPanelTabs.buildTabs
local addMoreMenu = require("./MixPanelOverlays").addMoreMenu

export type Rect = MixPanelCtx.Rect
export type Rgb = MixPanelCtx.Rgb
export type Display = MixPanelCtx.Display
export type Input = MixPanelCtx.Input
export type Entry = MixPanelCtx.Entry
export type Colors = MixPanelCtx.Colors
export type Result = MixPanelCtx.Result

local function computeFull(input: Input): Result
	local d, view = input.display, input.viewport
	local ctx = newCtx(d, input.kind == InputKind.Touch, input.listDeck)
	ctx.pickerOpen = input.pickerOpen == true
	local height = buildFull(ctx)
	local scale = math.clamp(view.h / d.ReferenceHeight, 1, d.MaxScale)
	scale = math.min(scale, (view.w - fullMinWidth(d) + MixPanelConfig.Full.Width) / MixPanelConfig.Full.Width)
	if input.moreOpen then
		addMoreMenu(ctx)
	end
	local origin = {
		x = d.ScreenMargin,
		y = view.h - d.ScreenMargin - height * scale,
	}
	local result = finish(ctx, input, Mode.Full, scale, origin)
	addClearance(result, input)
	return result
end

local function computeTabs(input: Input): Result
	local d, view, tabs = input.display, input.viewport, MixPanelConfig.Tabs
	local ctx = newCtx(d, input.kind == InputKind.Touch, input.listDeck)
	ctx.pickerOpen = input.pickerOpen == true
	local room = view.w - 2 * d.ScreenMargin
	local panelW = math.min(tabs.Width, room)
	local height = buildTabs(ctx, input.tab, panelW)
	local fitHeight = (view.h - MixPanelConfig.Chat.Top - d.RowGap) / height
	local scale = math.max(1, math.min(room / tabs.Width, fitHeight, d.MaxScale))
	if input.moreOpen then
		addMoreMenu(ctx)
	end
	local origin = { x = (view.w - panelW * scale) / 2, y = view.h - d.ScreenMargin - height * scale }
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
