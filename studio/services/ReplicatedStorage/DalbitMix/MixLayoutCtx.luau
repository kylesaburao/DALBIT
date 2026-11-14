--!strict
-- MixLayoutCtx: the ground the hall player DJ panel's layout modules share (MixPanelLayout's facade over MixLayoutParts,
-- MixLayoutOverlays, MixLayoutFull, MixLayoutTabs and MixLayoutPlace): the layout's public types, the build context (the
-- metrics at scale 1 and the entries in order) and the primitives that add one entry or one word. Pure numbers, no Roblox
-- API; requires MixConfig, MixPanelFit (its Safe type) and MixPanelNames.
--   newCtx(display, fine, listDeck, measure?): Ctx   a context at scale 1 for one layout (fine: the touch fine tempo
--                                               buttons; measure: the input's, every word's width)
--   put(ctx, name, kind, x, y, w, h, extra?)    adds an entry; its parent is the panel unless extra says otherwise; a
--                                               text's size follows extra.tone
--   putWord(ctx, name, x, y, band, w, extra?)   a text row of one word, vertically centred in a band of height band from y
--   textWidth(m, text, size?), chipWidth(m, text)   a text's width at scale 1 (at size px, default LabelTextSize): the
--                                               measure's where the input gives one, so the words show whole at the
--                                               panel's scale, else characters times size times TextAdvanceEstimate; a
--                                               header button's (its word, the chip's side padding, never under a target)
--   toneSize(m, tone)                           a text's px for its MixPanelNames.Tone (a Value ChipTextSize)
--   deckName(id, part), channelName(id, part)   MixPanelNames' element names
-- put's extra.hint is a two-line button's small word over its text (Entry.hint).
-- Types: Rect, Rgb, Display, Input, Measure, Title, Entry, Colors, Result (MixPanelLayout's public ones), Metrics, Ctx,
-- Extra, Profile.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLayoutCtx. Tested through tests/mix_panel_layout.luau.
local MixConfig = require("./MixConfig")
local MixPanelFit = require("./MixPanelFit")
local MixPanelNames = require("./MixPanelNames")

local Element, Kind, Role, Text = MixPanelNames.Element, MixPanelNames.Kind, MixPanelNames.Role, MixPanelNames.Text
local Tone = MixPanelNames.Tone

export type Rect = { x: number, y: number, w: number, h: number }
export type Rgb = { r: number, g: number, b: number }
export type Display = {
	Unit: number,
	ScreenMargin: number,
	ButtonSize: number,
	ButtonGap: number,
	SectionGap: number,
	RowGap: number,
	ChipPaddingX: number,
	TrackPadding: number,
	LabelTextSize: number,
	ChipTextSize: number,
	TargetSpacing: number,
	Hairline: number,
	TextAdvanceEstimate: number,
	ReferenceHeight: number,
	MaxScale: number,
	Led: Color3,
}
export type Input = {
	viewport: { w: number, h: number },
	kind: string,
	display: Display,
	open: boolean,
	tab: string,
	moreOpen: boolean,
	listDeck: string?, -- the deck whose LOAD list is open, nil for none
	pickerOpen: boolean?, -- the INVITE B2B guest picker is open
	tools: { [string]: boolean }?, -- each deck whose TOOLS page is open (MixPanelDeckView), nil for none
	rail: number?, -- MixPanelFit's rail: px from the screen's right edge to the rail's left edge
	safe: MixPanelFit.Safe?, -- the device's safe insets
	topbar: number?, -- the device's topbar band, px from the screen's top (HudViewport.topbar)
	hud: number?, -- the HUD scale (SettingsRules.scale): MixPanelFit's Kit sizes scale by it, nil for 1
	padHints: boolean?, -- a gamepad's key hint row is kept clear over the full panel, as a keyboard's is (BC-DJ-19)
	title: Title?, -- the header's title as shown (the bound venue's panel title); nil: the hall's Text[Element.Title]
	measure: Measure?, -- every word's width; nil: TextAdvanceEstimate's
}
-- a word's width: the px at scale 1 a row needs for `words` (as shown) at text size `px` to show whole at every panel
-- scale of 1 or more, measured by the caller (MixPanelText.rowWidth over HudFontMetrics, the HUD face's measured advances)
export type Measure = (words: string, px: number) -> number
-- the header's title: its words and their width at ChipTextSize, px at scale 1, measured by the caller (HudTypeRules.box
-- over HudFontMetrics, the HUD face's measured advances); the full header's title row grows to it (MixLayoutFull)
export type Title = { words: string, width: number }
export type Entry = {
	rect: Rect,
	kind: string,
	role: string,
	interactive: boolean,
	parent: string?,
	text: string?,
	hint: string?, -- a two-line button's small word over its text (SIZE over its number)
	textSize: number?,
	cells: number?,
	tone: string?, -- MixPanelNames.Tone: Value (ChipTextSize, Primary), Label (Secondary); nil plain
	align: string?, -- MixPanelNames.Align; nil left
	covered: boolean?, -- a LOAD list is open over it (MixLayoutOverlays.coverUnder): the view hides it while the list shows
}
export type Colors = { Low: Rgb, Mid: Rgb, High: Color3 }
export type Result = {
	open: boolean,
	mode: string,
	scale: number,
	tab: string?,
	panel: Rect,
	elements: { [string]: Entry },
	order: { string },
	colors: Colors,
}

export type Metrics = {
	unit: number,
	rowH: number,
	textRowH: number,
	knob: number,
	gap: number,
	section: number,
	chipPad: number,
	trackPad: number,
	textSize: number,
	valueSize: number,
	targetSpacing: number,
	hairline: number,
	advance: number,
	fine: boolean,
	measure: Measure?,
}
export type Ctx = {
	m: Metrics,
	entries: { [string]: Entry },
	order: { string },
	listDeck: string?,
	pickerOpen: boolean,
	tools: { [string]: boolean }, -- the decks whose TOOLS page is open
	title: Title?, -- the input's title, for the full header
}
export type Extra = {
	parent: string?,
	text: string?,
	hint: string?,
	cells: number?,
	role: string?,
	root: boolean?,
	tone: string?,
	align: string?,
}
export type Profile = { Cell: number, Hot: number, Jog: number, Fine: number, Gap: number }

local INTERACTIVE = table.freeze({
	[Kind.Button] = true,
	[Kind.Knob] = true,
	[Kind.Fader] = true,
	[Kind.Jog] = true,
})

local function textWidth(m: Metrics, text: string, size: number?): number
	local px = if size ~= nil then size else m.textSize
	local measure = m.measure
	if measure ~= nil then
		return math.ceil(measure(text, px))
	end
	return math.ceil(#text * px * m.advance)
end

-- A text's size in px at scale 1 for its tone (MixPanelNames.Tone): a Value's ChipTextSize, else LabelTextSize.
local function toneSize(m: Metrics, tone: string?): number
	return if tone == Tone.Value then m.valueSize else m.textSize
end

local function newCtx(display: Display, fine: boolean, listDeck: string?, measure: Measure?): Ctx
	local touch = MixConfig.Input.TouchTarget
	return {
		m = {
			unit = display.Unit,
			rowH = touch,
			textRowH = display.LabelTextSize + 2 * display.Unit,
			knob = touch,
			gap = display.RowGap,
			section = display.SectionGap,
			chipPad = display.ChipPaddingX,
			trackPad = display.TrackPadding,
			textSize = display.LabelTextSize,
			valueSize = display.ChipTextSize,
			targetSpacing = display.TargetSpacing,
			hairline = display.Hairline,
			advance = display.TextAdvanceEstimate,
			fine = fine,
			measure = measure,
		},
		entries = {},
		order = {},
		listDeck = listDeck,
		pickerOpen = false,
		tools = {},
	}
end

local function put(ctx: Ctx, name: string, kind: string, x: number, y: number, w: number, h: number, extra: Extra?)
	local parent: string? = Element.Panel
	local text: string? = nil
	local cells: number? = nil
	local role = Role.Plain
	local tone: string?, align: string? = nil, nil
	local hint: string? = nil
	if extra ~= nil then
		if extra.parent ~= nil then
			parent = extra.parent
		end
		if extra.root == true then
			parent = nil
		end
		text = extra.text
		hint = extra.hint
		cells = extra.cells
		if extra.role ~= nil then
			role = extra.role
		end
		tone, align = extra.tone, extra.align
	end
	if name == Element.Panel then
		parent = nil
	end
	ctx.entries[name] = {
		rect = { x = x, y = y, w = w, h = h },
		kind = kind,
		role = role,
		interactive = INTERACTIVE[kind] == true,
		parent = parent,
		text = text,
		hint = hint,
		textSize = if text ~= nil then toneSize(ctx.m, tone) else nil,
		cells = cells,
		tone = tone,
		align = align,
	}
	table.insert(ctx.order, name)
end

-- A header button's width: its word with the chip's own side padding, never under a target.
local function chipWidth(m: Metrics, text: string): number
	return math.max(textWidth(m, text) + 2 * m.chipPad, m.knob)
end

local function deckName(id: string, part: string): string
	return MixPanelNames.deck(id, part)
end

local function channelName(id: string, part: string): string
	return MixPanelNames.channel(id, part)
end

-- A text row of one word, vertically centred in a band of height band from y.
local function putWord(ctx: Ctx, name: string, x: number, y: number, band: number, w: number, extra: Extra?)
	local text = Text[string.match(name, "[^%.]+$") or name]
	local settings: Extra = { parent = Element.Panel, text = text }
	if extra ~= nil then
		settings = extra
	end
	put(ctx, name, Kind.Text, x, y + (band - ctx.m.textRowH) / 2, w, ctx.m.textRowH, settings)
end

return table.freeze({
	newCtx = newCtx,
	put = put,
	putWord = putWord,
	textWidth = textWidth,
	toneSize = toneSize,
	chipWidth = chipWidth,
	deckName = deckName,
	channelName = channelName,
})
