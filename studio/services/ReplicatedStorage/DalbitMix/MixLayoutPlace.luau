--!strict
-- MixLayoutPlace: how the hall player DJ panel's layout is checked, chosen and placed on the screen (MixPanelLayout's
-- facade composes it): the input's check, the full mode's test and its narrowest screen (MixPanelFit's), moving a context's
-- entries from the panel's origin to the screen (scaled once, then offset), the result and the closed result, and the
-- hall chat window and key hint row kept clear above the full panel (Kind.Region rects, never drawn). Pure numbers, no
-- Roblox API; requires MixConfig, MixLayoutCtx, MixPanelConfig, MixPanelFit and MixPanelNames.
--   validate(input)                                 errors (as MixPanelLayout, at the facade's caller) on an unknown
--                                                   input kind or tab, or a viewport that isn't positive
--   isFull(input) -> boolean                        the screen is fullMinWidth by MixConfig.Input.TabsBelowHeight or more
--   fullMinWidth(display, rail) -> number           MixPanelFit.fullMinWidth
--   finish(ctx, input, mode, scale, origin) -> Result    closed(input) -> Result
--   addClearance(result, input)                     the key row Kit.Display.RowGap over the panel on a keyboard (and a
--                                                   gamepad with input.padHints), the chat
--                                                   window top left under the topbar down to RowGap over whichever is
--                                                   lowest above
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLayoutPlace. Tested through tests/mix_panel_layout.luau.
local MixConfig = require("./MixConfig")
local MixLayoutCtx = require("./MixLayoutCtx")
local MixPanelConfig = require("./MixPanelConfig")
local MixPanelFit = require("./MixPanelFit")
local MixPanelNames = require("./MixPanelNames")

local Element, Tab, Mode, InputKind =
	MixPanelNames.Element, MixPanelNames.Tab, MixPanelNames.Mode, MixPanelNames.InputKind
local Kind, Role = MixPanelNames.Kind, MixPanelNames.Role
local MODULE = "MixPanelLayout" -- the errors name the facade, the module callers require

type Ctx = MixLayoutCtx.Ctx
type Display = MixLayoutCtx.Display
type Input = MixLayoutCtx.Input
type Entry = MixLayoutCtx.Entry
type Colors = MixLayoutCtx.Colors
type Result = MixLayoutCtx.Result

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
			hint = entry.hint,
			textSize = if entry.textSize ~= nil then entry.textSize * scale else nil,
			cells = entry.cells,
			tone = entry.tone,
			align = entry.align,
			covered = entry.covered,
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

-- The narrowest screen that shows the full panel at scale 1 (MixPanelFit: the panel, the screen margin and the rail kept
-- clear at the right). Under it, or under TabsBelowHeight, the tabs show.
local function fullMinWidth(display: Display, rail: number?, hud: number?): number
	return MixPanelFit.fullMinWidth(display, rail, hud)
end

local function isFull(input: Input): boolean
	local view = input.viewport
	return view.w >= fullMinWidth(input.display, input.rail, input.hud) and view.h >= MixConfig.Input.TabsBelowHeight
end

-- The hall chat window and the key hint row, in screen px, clear above the panel (the Main board): the key row RowGap over
-- the panel on a keyboard, the chat window top left under the topbar down to RowGap over whichever is lowest above. Both
-- are Kind.Region: rects kept clear for what fills them (the chat window), never drawn by the panel.
local function addClearance(result: Result, input: Input)
	local d, m = input.display, MixPanelConfig
	local panel = result.panel
	local ceiling = panel.y
	-- the key hint row: a keyboard's always, a gamepad's when the client draws one (input.padHints)
	if input.kind == InputKind.Mouse or (input.kind == InputKind.Gamepad and input.padHints == true) then
		local keyH = m.Units.KeyRow * d.Unit
		ceiling = panel.y - d.RowGap - keyH
		result.elements[Element.KeyRow] = {
			rect = { x = panel.x, y = ceiling, w = panel.w, h = keyH },
			kind = Kind.Region,
			role = Role.Plain,
			interactive = false,
		}
		table.insert(result.order, Element.KeyRow)
	end
	local chatH = ceiling - d.RowGap - m.Chat.Top
	if chatH > 0 then
		result.elements[Element.Chat] = {
			rect = { x = d.ScreenMargin, y = m.Chat.Top, w = m.Chat.Width, h = chatH },
			kind = Kind.Region,
			role = Role.Plain,
			interactive = false,
		}
		table.insert(result.order, Element.Chat)
	end
end

return table.freeze({
	validate = validate,
	isFull = isFull,
	fullMinWidth = fullMinWidth,
	finish = finish,
	closed = closed,
	addClearance = addClearance,
})
