--!strict
-- MixPanelPlace: the last steps of a DJ panel layout, as pure numbers: checking the input, placing the panel's entries
-- from its own origin onto the screen (scaled, then offset), the closed result, the mode threshold and the hall chat window
-- and key hint row clear above the panel (the Main board). Requires MixConfig, MixPanelConfig, MixPanelNames and MixPanelCtx.
--   validate(input), place(ctx, scale, ox, oy), finish(ctx, input, mode, scale, origin): Result, closed(input): Result,
--   fullMinWidth(display): number, isFull(input): boolean, addClearance(result, input)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelPlace. Tested through tests/mix_panel_layout.luau.
local MixConfig = require("./MixConfig")
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelNames = require("./MixPanelNames")
local MixPanelCtx = require("./MixPanelCtx")

local Element = MixPanelNames.Element
local Tab, Mode, InputKind, Kind = MixPanelNames.Tab, MixPanelNames.Mode, MixPanelNames.InputKind, MixPanelNames.Kind
local Role = MixPanelNames.Role
local MODULE = "MixPanelLayout"

type Ctx = MixPanelCtx.Ctx
type Display = MixPanelCtx.Display
type Input = MixPanelCtx.Input
type Entry = MixPanelCtx.Entry
type Colors = MixPanelCtx.Colors
type Result = MixPanelCtx.Result

local function validate(input: Input)
	if input.kind ~= InputKind.Mouse and input.kind ~= InputKind.Touch and input.kind ~= InputKind.Gamepad then
		error(`{MODULE}: unknown input kind {input.kind}`, 3)
	end
	if input.tab ~= Tab.DeckA and input.tab ~= Tab.Mixer and input.tab ~= Tab.DeckB then
		error(`{MODULE}: unknown tab {input.tab}`, 3)
	end
	if input.viewport.w <= 0 or input.viewport.h <= 0 then
		error(`{MODULE}: viewport must be positive`, 3)
	end
end

local function colors(display: Display): Colors
	return { Low = MixConfig.Wave.Colors.Low, Mid = MixConfig.Wave.Colors.Mid, High = display.Led }
end

-- Moves every entry from the panel's own origin to the screen: scaled, then offset.
local function place(ctx: Ctx, scale: number, ox: number, oy: number): { [string]: Entry }
	local out: { [string]: Entry } = {}
	for name, entry in ctx.entries do
		local r = entry.rect
		out[name] = {
			rect = { x = ox + r.x * scale, y = oy + r.y * scale, w = r.w * scale, h = r.h * scale },
			kind = entry.kind,
			role = entry.role,
			interactive = entry.interactive,
			parent = entry.parent,
			text = entry.text,
			textSize = if entry.textSize ~= nil then entry.textSize * scale else nil,
			cells = entry.cells,
		}
	end
	return out
end

local function finish(ctx: Ctx, input: Input, mode: string, scale: number, origin: { x: number, y: number }): Result
	local elements = place(ctx, scale, origin.x, origin.y)
	return {
		open = true,
		mode = mode,
		scale = scale,
		tab = if mode == Mode.Tabs then input.tab else nil,
		panel = elements[Element.Panel].rect,
		elements = elements,
		order = ctx.order,
		colors = colors(input.display),
	}
end

local function closed(input: Input): Result
	return {
		open = false,
		mode = Mode.Tabs,
		scale = 1,
		tab = nil,
		panel = { x = 0, y = 0, w = 0, h = 0 },
		elements = {},
		order = {},
		colors = colors(input.display),
	}
end

-- The narrowest screen that shows the full panel at scale 1: its width, the screen margin each side, and the DECKS disc
-- column (an edge disc and the gap to the panel) at the right. Under it, or under TabsBelowHeight, the tabs show.
local function fullMinWidth(display: Display): number
	return MixPanelConfig.Full.Width + 2 * display.ScreenMargin + display.ButtonSize + display.ButtonGap
end

local function isFull(input: Input): boolean
	local view = input.viewport
	return view.w >= fullMinWidth(input.display) and view.h >= MixConfig.Input.TabsBelowHeight
end

-- The hall chat window and the key hint row, in screen px, clear above the panel (the Main board): the key row 8 px over
-- the panel on a keyboard, the chat window top left under the topbar down to 8 px over whichever is lowest above.
local function addClearance(result: Result, input: Input)
	local d, m = input.display, MixPanelConfig
	local panel = result.panel
	local ceiling = panel.y
	if input.kind == InputKind.Mouse then
		local keyH = m.Units.KeyRow * d.Unit
		ceiling = panel.y - d.RowGap - keyH
		result.elements[Element.KeyRow] = {
			rect = { x = panel.x, y = ceiling, w = panel.w, h = keyH },
			kind = Kind.Graphic,
			role = Role.Plain,
			interactive = false,
		}
		table.insert(result.order, Element.KeyRow)
	end
	local chatH = ceiling - d.RowGap - m.Chat.Top
	if chatH > 0 then
		result.elements[Element.Chat] = {
			rect = { x = d.ScreenMargin, y = m.Chat.Top, w = m.Chat.Width, h = chatH },
			kind = Kind.Graphic,
			role = Role.Plain,
			interactive = false,
		}
		table.insert(result.order, Element.Chat)
	end
end

return table.freeze({
	validate = validate,
	place = place,
	finish = finish,
	closed = closed,
	fullMinWidth = fullMinWidth,
	isFull = isFull,
	addClearance = addClearance,
})
