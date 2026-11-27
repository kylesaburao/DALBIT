--!strict
-- Offline test of the hall player DJ panel's layout (DalbitMix/MixPanelLayout.luau, MixPanelNames.luau,
-- MixPanelConfig.luau, MixPanelPieces.luau) on Kit's own Kit.Display. Each test names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_layout.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau in studio/player/tests). It prints one
-- line per test and the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixPanelClientConfig = require("../MixPanelClientConfig")
local MixPanelConfig = require("../MixPanelConfig")
local MixPanelFit = require("../MixPanelFit")
local MixPanelHeader = require("../MixPanelHeader")
local MixPanelLayout = require("../MixPanelLayout")
local MixPanelNames = require("../MixPanelNames")
local MixPanelPieces = require("../MixPanelPieces")
local MixPanelText = require("../../../../player/client/MixPanelText")
local MixVenueNames = require("../MixVenueNames")

local Element, DeckPart, ChannelPart = MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.ChannelPart
local Tab, Mode, InputKind, Kind = MixPanelNames.Tab, MixPanelNames.Mode, MixPanelNames.InputKind, MixPanelNames.Kind
local Deck = MixNames.Deck
local DISPLAY = Kit.Display
local EPS = 1e-6
local MIDDLE_DOT = "\u{00B7}"
local HOUSE_MIN_TEXT = 12 -- the brief's smallest text on screen, px
-- the Phone board's notch insets (Kit.Display's NotchSide and NotchBottom)
local NOTCH: MixPanelFit.Safe = { left = DISPLAY.NotchSide, right = DISPLAY.NotchSide, bottom = DISPLAY.NotchBottom }

type Result = MixPanelLayout.Result
type Entry = MixPanelLayout.Entry
type Case = { name: string, w: number, h: number, kind: string, safe: MixPanelFit.Safe? }

local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local CASES: { Case } = {
	{ name = "1920x1080", w = 1920, h = 1080, kind = InputKind.Mouse },
	{ name = "1366x768", w = 1366, h = 768, kind = InputKind.Mouse },
	{ name = "1280x720", w = 1280, h = 720, kind = InputKind.Mouse },
	{ name = "1280x640 lowest full", w = 1280, h = 640, kind = InputKind.Mouse },
	{ name = "1280x600 tabs", w = 1280, h = 600, kind = InputKind.Mouse },
	{ name = "1199x900 tabs", w = 1199, h = 900, kind = InputKind.Mouse },
	{ name = "1024x768 Tablet", w = 1024, h = 768, kind = InputKind.Mouse },
	{ name = "844x390 Phone", w = 844, h = 390, kind = InputKind.Touch },
	{ name = "667x375 PhoneCompact", w = 667, h = 375, kind = InputKind.Touch },
	{ name = "667x375 PhoneCompact mouse", w = 667, h = 375, kind = InputKind.Mouse },
	{ name = "844x390 Phone notch", w = 844, h = 390, kind = InputKind.Touch, safe = NOTCH },
	{ name = "1024x768 Tablet touch", w = 1024, h = 768, kind = InputKind.Touch },
	{ name = "1366x1024 touch full", w = 1366, h = 1024, kind = InputKind.Touch },
	{ name = "1920x1080 pad", w = 1920, h = 1080, kind = InputKind.Gamepad },
	-- the user's capture (brief 61 item 141): a MacBook Pro 14 inch window of about 1000 x 585 points, whose GUI viewport
	-- measured from the capture is about 1510 x 855 (the full panel, as the capture shows); and 1000 x 585 itself
	{ name = "1510x855 capture", w = 1510, h = 855, kind = InputKind.Mouse },
	{ name = "1000x585 tabs", w = 1000, h = 585, kind = InputKind.Mouse },
	-- capture run 4's Studio viewport (docs/reviews/61-board-check.md): the tabs at about 1.34
	{ name = "1115x658 capture 4", w = 1115, h = 658, kind = InputKind.Mouse },
}
local TABS = { Tab.DeckA, Tab.Mixer, Tab.DeckB }
local PAGES_OPEN: { [string]: boolean } = { [Deck.A] = true, [Deck.B] = true }

local function layout(
	w: number,
	h: number,
	kind: string,
	tab: string?,
	more: boolean?,
	safe: MixPanelFit.Safe?,
	tools: { [string]: boolean }?
): Result
	return MixPanelLayout.compute({
		safe = safe,
		tools = tools,
		viewport = { w = w, h = h },
		kind = kind,
		display = DISPLAY,
		open = true,
		tab = tab or Tab.DeckA,
		moreOpen = more == true,
		measure = MixPanelText.rowWidth, -- every word's width, as MixPanel.client passes it
	})
end

-- Every state a case shows: the full modes once, the tabs mode once per tab; with pages, each of them with both decks' TOOLS
-- pages open too (brief 61 item 225).
local function states(case: Case, more: boolean?, pages: boolean?): { Result }
	local out: { Result } = {}
	local first = layout(case.w, case.h, case.kind, Tab.DeckA, more, case.safe)
	local tabs: { string } = if first.mode == Mode.Tabs then TABS else { Tab.DeckA }
	for _, tab in tabs do
		table.insert(out, layout(case.w, case.h, case.kind, tab, more, case.safe))
		if pages == true then
			table.insert(out, layout(case.w, case.h, case.kind, tab, more, case.safe, PAGES_OPEN))
		end
	end
	return out
end

local function eachState(more: boolean?, fn: (Case, Result) -> ())
	for _, case in CASES do
		for _, result in states(case, more, true) do
			fn(case, result)
		end
	end
end

local function label(case: Case, result: Result): string
	local tab = ""
	if result.tab ~= nil then
		tab = " " .. result.tab
	end
	return `{case.name} {result.mode}{tab}`
end

-- The line notice's tag takes the place of what it lies over: the view hides exactly MixPanelHeader.covered while the tag shows, so
-- an overlap with the tag is allowed only for those, and only for the elements the design means it to replace (TAG_REPLACES).
local TAG_REPLACES: { [string]: boolean } = {
	[Element.Song] = true,
	[Element.SongLabel] = true,
	[MixPanelNames.deck(Deck.A, DeckPart.TrackRow)] = true,
	[MixPanelNames.deck(Deck.B, DeckPart.TrackRow)] = true,
}
local coveredCache: { [Result]: { [string]: boolean } } = {}
local function tagCovers(result: Result): { [string]: boolean }
	local cached = coveredCache[result]
	if cached == nil then
		cached = {}
		for _, name in MixPanelHeader.covered(Element.LineNotice, result.elements) do
			(cached :: { [string]: boolean })[name] = true
		end
		coveredCache[result] = cached
	end
	return cached :: { [string]: boolean }
end
local function tagReplaces(result: Result, a: string, b: string): boolean
	local covered = tagCovers(result)
	return (a == Element.LineNotice and covered[b] == true) or (b == Element.LineNotice and covered[a] == true)
end

local function isAncestor(result: Result, ancestor: string, name: string): boolean
	local at: string? = result.elements[name].parent
	while at ~= nil do
		if at == ancestor then
			return true
		end
		at = result.elements[at].parent
	end
	return false
end

local function overlaps(a: MixPanelLayout.Rect, b: MixPanelLayout.Rect): boolean
	return a.x < b.x + b.w - EPS and b.x < a.x + a.w - EPS and a.y < b.y + b.h - EPS and b.y < a.y + a.h - EPS
end

test("mode: tabs exactly under the derived width and the height floor, whatever the kind", function()
	local width = MixPanelLayout.fullMinWidth(DISPLAY)
	local height = MixConfig.Input.TabsBelowHeight
	expect(
		width
			== MixPanelConfig.Full.Width
				+ MixPanelConfig.Full.Left
				+ DISPLAY.ScreenMargin
				+ DISPLAY.ButtonSize
				+ DISPLAY.ButtonGap,
		"the width is the panel, its left, the disc's margin, the disc and its gap"
	)
	for _, kind in { InputKind.Mouse, InputKind.Touch, InputKind.Gamepad } do
		expect(layout(width - 1, 900, kind).mode == Mode.Tabs, "one px under the derived width is not tabs")
		expect(layout(width, 900, kind).mode == Mode.Full, "at the derived width it is the full panel")
		expect(layout(1400, height - 1, kind).mode == Mode.Tabs, "one px under the height floor is not tabs")
		expect(layout(1400, height, kind).mode == Mode.Full, "at the height floor it is the full panel")
	end
end)

test("disc column: just above and just below the derived width nothing overlaps the DECKS disc column", function()
	local width = MixPanelLayout.fullMinWidth(DISPLAY)
	for _, w in { width - 1, width, width + 1 } do
		local result = layout(w, 800, InputKind.Mouse)
		local discX = w - DISPLAY.ScreenMargin - DISPLAY.ButtonSize
		local right = result.panel.x + result.panel.w
		for name, entry in result.elements do
			expect(entry.rect.x + entry.rect.w <= discX + EPS, `{w}: {name} reaches into the disc column at x {discX}`)
		end
		if result.mode == Mode.Full then
			expect(right + DISPLAY.ButtonGap <= discX + EPS, `{w}: the full panel is not a gap clear of the discs`)
		end
	end
	expect(layout(width, 800, InputKind.Mouse).mode == Mode.Full, "the derived width is full")
	expect(layout(width - 1, 800, InputKind.Mouse).mode == Mode.Tabs, "one under it is tabs")
end)

test(
	"scale: never under 1; full is clamp(height / 720, 1, MaxScale); tabs follow the Metrics board's formula",
	function()
		for _, case in CASES do
			for _, result in states(case) do
				expect(result.scale >= 1 - EPS, `{label(case, result)}: scale {result.scale} is under 1`)
				expect(result.scale <= DISPLAY.MaxScale + EPS, `{label(case, result)}: scale passes MaxScale`)
			end
		end
		expect(
			math.abs(layout(1920, 1080, InputKind.Mouse).scale - DISPLAY.MaxScale) < EPS,
			"1920x1080 is MaxScale (1.4)"
		)
		expect(layout(1280, 720, InputKind.Mouse).scale == 1, "1280x720 is 1")
		expect(layout(1280, 640, InputKind.Mouse).scale == 1, "1280x640 is 1, not under it")
		local tablet = layout(1024, 768, InputKind.Mouse)
		local want = (1024 - 2 * DISPLAY.ScreenMargin - DISPLAY.ButtonSize - DISPLAY.ButtonGap)
			/ MixPanelConfig.Tabs.Width
		expect(math.abs(tablet.scale - want) < EPS, `1024x768 tablet scale should be {want}, got {tablet.scale}`)
		expect(layout(667, 375, InputKind.Touch).scale == 1, "PhoneCompact 667x375 is 1: the height would shrink it")
	end
)

test("mode: the tablet panel is 750 wide at scale 1, the compact one fills the room under 750", function()
	local tablet = layout(1024, 768, InputKind.Mouse)
	expect(
		math.abs(tablet.panel.w / tablet.scale - MixPanelConfig.Tabs.Width) < EPS,
		"tablet panel is not 750 at scale 1"
	)
	local compact = layout(667, 375, InputKind.Touch)
	expect(math.abs(compact.panel.w - (667 - 2 * DISPLAY.ScreenMargin)) < EPS, "compact panel does not fill the room")
	expect(
		math.abs(compact.panel.y + compact.panel.h - (375 - DISPLAY.ScreenMargin)) < EPS,
		"the panel is not 16 px from the bottom"
	)
end)

test(
	"phone: under the topbar the compact panel is the PhoneCompact board's 635 x 315 from y 44, 16 above the bottom",
	function()
		for _, tab in TABS do
			local r = layout(667, 375, InputKind.Touch, tab, false, nil)
			local p = r.panel
			expect(r.scale == 1, `{tab}: scale {r.scale}`)
			expect(
				math.abs(p.w - 635) < EPS and math.abs(p.h - MixPanelConfig.Tabs.MinHeight) < EPS,
				`{tab}: {p.w} x {p.h}`
			)
			expect(
				math.abs(p.y - MixPanelConfig.Tabs.Top) < EPS,
				`{tab}: the panel's top is {p.y}, inside the topbar band`
			)
			expect(math.abs(375 - p.y - p.h - DISPLAY.ScreenMargin) < EPS, `{tab}: not ScreenMargin above the bottom`)
			local notch = layout(844, 390, InputKind.Touch, tab, false, NOTCH).panel
			expect(
				math.abs(notch.h - MixPanelConfig.Tabs.Height) < EPS and notch.y >= MixPanelConfig.Tabs.Top - EPS,
				`{tab}: notch phone`
			)
		end
	end
)

-- BC-DJ-9, 4 and 8: the boards' two text tiers, values at ChipTextSize in Primary and their labels at LabelTextSize in
-- Secondary, each reading a label and a value of its own
local Tone, Align = MixPanelNames.Tone, MixPanelNames.Align

local function expectTone(result: Result, name: string, tone: string?, where: string)
	local entry = result.elements[name]
	expect(entry ~= nil, `{where}: no {name}`)
	expect(entry.tone == tone, `{where}: {name} is {tostring(entry.tone)}, not {tostring(tone)}`)
	if entry.text == nil then
		return -- a row whose words come at run time (a track title): its tone is its size
	end
	local size = if tone == Tone.Value then DISPLAY.ChipTextSize else DISPLAY.LabelTextSize
	expect(math.abs((entry.textSize or 0) - size * result.scale) < EPS, `{where}: {name} is not {size} px at scale 1`)
end

test("tiers: values at ChipTextSize, their labels Secondary, as the Main board draws them", function()
	local full = layout(1280, 720, InputKind.Mouse)
	for _, id in Deck.Ids do
		for _, part in { DeckPart.Name, DeckPart.Bpm, DeckPart.Tempo, DeckPart.Time } do
			expectTone(full, MixPanelNames.deck(id, part), Tone.Value, "full")
		end
		for _, part in { DeckPart.BpmLabel, DeckPart.TempoLabel } do
			expectTone(full, MixPanelNames.deck(id, part), Tone.Label, "full")
		end
		expectTone(full, MixPanelNames.deck(id, DeckPart.TrackRow), nil, "full")
		expect(
			full.elements[MixPanelNames.deck(id, DeckPart.Time)].align == Align.Right,
			"full: the time is not right-aligned"
		)
	end
	for _, name in { Element.Title, Element.Song, Element.Cap } do
		expectTone(full, name, Tone.Value, "full header")
	end
	for _, name in { Element.SongLabel, Element.CapLabel } do
		expectTone(full, name, Tone.Label, "full header")
	end
	local mixer = layout(1024, 768, InputKind.Mouse, Tab.Mixer)
	expectTone(mixer, Element.Song, Tone.Value, "mixer tab")
	expectTone(mixer, Element.SongLabel, Tone.Label, "mixer tab")
	expect(mixer.elements[Element.Title] == nil, "mixer tab: the Phone board shows SONG 2 OF 3, not the panel's title")
	local tablet = layout(1024, 768, InputKind.Mouse, Tab.DeckA)
	expectTone(tablet, MixPanelNames.deck(Deck.A, DeckPart.TrackRow), Tone.Value, "tablet")
	expectTone(tablet, MixPanelNames.deck(Deck.A, DeckPart.Bpm), Tone.Value, "tablet")
end)

test("air: the air tag's words are centred in its pill, in every mode", function()
	for _, r in
		{ layout(1280, 720, InputKind.Mouse), layout(1024, 768, InputKind.Mouse), layout(667, 375, InputKind.Touch) }
	do
		local air = r.elements[MixPanelNames.deck(Deck.A, DeckPart.Air)]
		expect(air ~= nil and air.align == Align.Center, `{r.mode}: the air tag is not centred`)
	end
end)

test("compact: BPM and TEMPO move to the time row (PhoneCompact board), between the time and the overview", function()
	local r = layout(667, 375, InputKind.Touch, Tab.DeckB)
	local time = r.elements[MixPanelNames.deck(Deck.B, DeckPart.Time)]
	local over = r.elements[MixPanelNames.deck(Deck.B, DeckPart.Overview)]
	for _, part in { DeckPart.BpmLabel, DeckPart.Bpm, DeckPart.TempoLabel, DeckPart.Tempo } do
		local e = r.elements[MixPanelNames.deck(Deck.B, part)]
		expect(e ~= nil, `compact: no {part}`)
		expect(math.abs(e.rect.y - time.rect.y) < EPS, `compact: {part} is not on the time row`)
		expect(e.rect.x >= time.rect.x + time.rect.w - EPS, `compact: {part} is not after the time`)
		expect(e.rect.x + e.rect.w <= over.rect.x + EPS, `compact: {part} runs into the overview`)
	end
end)

-- BC-DJ-1 and 11: the roles that pick each button's look (MixPanelInk)
test(
	"roles: the shown tab TabSelected, the others Tab; MORE Tertiary; HYPE and the disc Strong; hot cue pads Pad",
	function()
		local Role = MixPanelNames.Role
		for _, tab in TABS do
			local r = layout(1024, 768, InputKind.Mouse, tab)
			local shown = ({
				[Tab.DeckA] = Element.TabDeckA,
				[Tab.Mixer] = Element.TabMixer,
				[Tab.DeckB] = Element.TabDeckB,
			})[tab]
			for _, name in { Element.TabDeckA, Element.TabMixer, Element.TabDeckB } do
				local want = if name == shown then Role.TabSelected else Role.Tab
				expect(r.elements[name].role == want, `{tab}: {name} is {r.elements[name].role}`)
			end
			expect(r.elements[Element.DecksDisc].role == Role.Strong, `{tab}: the DECKS disc is not Strong`)
		end
		local full = layout(1280, 720, InputKind.Mouse)
		expect(full.elements[Element.More].role == Role.Tertiary, "MORE is not Tertiary")
		expect(full.elements[Element.Hype].role == Role.Strong, "HYPE is not Strong")
		for _, id in Deck.Ids do
			for _, part in MixPanelNames.PadParts do
				expect(full.elements[MixPanelNames.deck(id, part)].role == Role.Pad, `{id} {part} is not a Pad`)
			end
		end
	end
)

-- BC-DJ-14: the tempo fader's end words, -8 over its rail and +8 under it (Labels), where no fine buttons stack in its column
test("tempo: the range's words at the tempo fader's ends, inside its column, top -range and foot +range", function()
	local range = math.round(MixConfig.Tempo.Range * 100)
	for _, r in
		{ layout(1280, 720, InputKind.Mouse), layout(1024, 768, InputKind.Touch), layout(667, 375, InputKind.Touch) }
	do
		local id = Deck.A
		local fader = r.elements[MixPanelNames.deck(id, DeckPart.TempoFader)].rect
		local top = r.elements[MixPanelNames.deck(id, DeckPart.TempoTop)]
		local foot = r.elements[MixPanelNames.deck(id, DeckPart.TempoFoot)]
		expect(top ~= nil and foot ~= nil, `{r.mode}: no tempo range words`)
		expect(top.text == `-{range}` and foot.text == `+{range}`, `{r.mode}: the words are {top.text} and {foot.text}`)
		expect(top.tone == Tone.Label and foot.tone == Tone.Label, `{r.mode}: the range words are not Labels`)
		expect(top.rect.y + top.rect.h <= fader.y + EPS, `{r.mode}: -{range} is not over the rail`)
		expect(foot.rect.y >= fader.y + fader.h - EPS, `{r.mode}: +{range} is not under the rail`)
	end
end)

-- BC-DJ-16: the full panel's crossfader reads A at its left and B at its right (the Main board); the tabs' PLAY A and PLAY B
-- flank it instead
test("crossfader: A and B at the full crossfader's ends, outside its rail; none on the tabs", function()
	local r = layout(1280, 720, InputKind.Mouse)
	local cross = r.elements[Element.Crossfader].rect
	local a, b =
		r.elements[MixPanelNames.deck(Deck.A, DeckPart.CrossTag)],
		r.elements[MixPanelNames.deck(Deck.B, DeckPart.CrossTag)]
	expect(a ~= nil and b ~= nil and a.text == Deck.A and b.text == Deck.B, "the crossfader's ends are untagged")
	expect(a.rect.x + a.rect.w <= cross.x + EPS and b.rect.x >= cross.x + cross.w - EPS, "a tag is on the rail")
	local tabs = layout(1024, 768, InputKind.Mouse, Tab.Mixer)
	expect(tabs.elements[MixPanelNames.deck(Deck.A, DeckPart.CrossTag)] == nil, "the tabs tag the crossfader")
end)

-- BC-DJ-17: the channel's letter under its fader, the meter ending level with the fader's track, and the full panel's
-- mixer column between two hairlines (the Main board)
test(
	"strips: each fader's deck letter under it, its meter level with its track; the mixer between two hairlines",
	function()
		for _, r in { layout(1280, 720, InputKind.Mouse), layout(1024, 768, InputKind.Mouse, Tab.Mixer) } do
			for _, id in Deck.Ids do
				local fader = r.elements[MixPanelNames.channel(id, ChannelPart.Fader)].rect
				local meter = r.elements[MixPanelNames.channel(id, ChannelPart.Meter)].rect
				local tag = r.elements[MixPanelNames.channel(id, ChannelPart.Tag)]
				expect(tag ~= nil and tag.text == id, `{r.mode}: channel {id} has no letter`)
				expect(
					tag.rect.y >= fader.y + fader.h - EPS and math.abs(tag.rect.x - fader.x) < EPS,
					`{r.mode}: {id} tag`
				)
				expect(
					math.abs(meter.y + meter.h - (fader.y + fader.h)) < EPS,
					`{r.mode}: meter {id} ends off the track`
				)
			end
		end
		local full = layout(1280, 720, InputKind.Mouse)
		local left, right = full.elements[Element.MixerRuleLeft], full.elements[Element.MixerRuleRight]
		expect(left ~= nil and right ~= nil, "the mixer column has no hairlines")
		expect(math.abs(left.rect.w - DISPLAY.Hairline) < EPS, "a hairline is not Kit.Display.Hairline wide")
		expect(MixPanelPieces.surface(Element.MixerRuleLeft, left.kind) == MixPanelPieces.Surface.Rule, "not a rule")
		local strip = full.elements[MixPanelNames.channel(Deck.A, ChannelPart.High)].rect
		expect(
			left.rect.x < strip.x
				and right.rect.x > full.elements[MixPanelNames.channel(Deck.B, ChannelPart.High)].rect.x,
			"rules"
		)
		expect(
			layout(1024, 768, InputKind.Mouse, Tab.Mixer).elements[Element.MixerRuleLeft] == nil,
			"the tabs have rules"
		)
	end
)

-- BC-DJ-22: the Main board's panel at 1280 x 720 is 1152 x 484 from x 24; the tabs' CUE spans two pads under LOAD and
-- BRAKE, SYNC under LOOP (the PhoneDeck and PhoneCompact boards)
test("geometry: the Main board's 24 px left and 484 px height; the tabs' CUE two pads wide, SYNC under LOOP", function()
	local full = layout(1280, 720, InputKind.Mouse)
	expect(full.scale == 1, "1280 x 720 is not scale 1")
	expect(math.abs(full.panel.x - MixPanelConfig.Full.Left) < EPS, `the panel's left is {full.panel.x}`)
	expect(math.abs(full.panel.h - MixPanelConfig.Full.Height) < EPS, `the panel is {full.panel.h} tall`)
	for _, r in { layout(1024, 768, InputKind.Mouse), layout(667, 375, InputKind.Touch) } do
		local function at(part: string): MixPanelLayout.Rect
			return r.elements[MixPanelNames.deck(Deck.A, part)].rect
		end
		local load, brake, loop, cue, sync =
			at(DeckPart.Load), at(DeckPart.Brake), at(DeckPart.Loop), at(DeckPart.Cue), at(DeckPart.Sync)
		expect(
			math.abs(cue.x - load.x) < EPS and math.abs(cue.x + cue.w - (brake.x + brake.w)) < EPS,
			`{r.mode}: CUE's span`
		)
		expect(math.abs(sync.x - loop.x) < EPS and math.abs(sync.w - loop.w) < EPS, `{r.mode}: SYNC is not under LOOP`)
	end
end)

-- BC-DJ-22: the left scales with the panel (the Metrics board's 1920 x 1080 row: left 34 at 1.4), and a scaled panel keeps
-- clear of the rail
test("geometry: the full panel's left is Full.Left at its scale, and it stays left of the rail", function()
	for _, case in CASES do
		local r = layout(case.w, case.h, case.kind)
		if r.mode == Mode.Full then
			local full = MixPanelConfig.Full
			expect(math.abs(r.panel.x - full.Left * r.scale) < EPS, `{case.name}: left {r.panel.x} at scale {r.scale}`)
			expect(
				r.panel.x + r.panel.w <= case.w - MixPanelFit.clear(DISPLAY, nil) + EPS,
				`{case.name}: into the rail`
			)
		end
	end
end)

test("overlap: no two elements overlap, containers aside, at every size and tab", function()
	eachState(false, function(case, result)
		local names = result.order
		for i = 1, #names do
			for j = i + 1, #names do
				local a, b = names[i], names[j]
				local ea, eb = result.elements[a], result.elements[b]
				if
					ea.kind ~= Kind.Overlay
					and eb.kind ~= Kind.Overlay
					and overlaps(ea.rect, eb.rect)
					and not tagReplaces(result, a, b)
				then
					expect(
						isAncestor(result, a, b) or isAncestor(result, b, a),
						`{label(case, result)}: {a} and {b} overlap`
					)
				end
			end
		end
	end)
end)

test("overlap: a child lies inside its container, so a container never hides a stray element", function()
	eachState(true, function(case, result)
		for name, entry in result.elements do
			local parent = entry.parent
			if parent ~= nil then
				local p, r = result.elements[parent].rect, entry.rect
				expect(
					r.x >= p.x - EPS
						and r.y >= p.y - EPS
						and r.x + r.w <= p.x + p.w + EPS
						and r.y + r.h <= p.y + p.h + EPS,
					`{label(case, result)}: {name} leaves its parent {parent}`
				)
			end
		end
	end)
end)

test("margin: every rect, the MORE menu included, sits inside the viewport by Kit.Display.ScreenMargin", function()
	for _, more in { false, true } do
		eachState(more, function(case, result)
			local margin = DISPLAY.ScreenMargin
			for name, entry in result.elements do
				local r = entry.rect
				expect(
					r.x >= margin - EPS and r.y >= margin - EPS,
					`{label(case, result)}: {name} is under the margin at the top or left ({r.x}, {r.y})`
				)
				expect(
					r.x + r.w <= case.w - margin + EPS and r.y + r.h <= case.h - margin + EPS,
					`{label(case, result)}: {name} passes the margin at the bottom or right`
				)
			end
		end)
	end
end)

test("margin: the panel's own padding holds on every side of its children", function()
	eachState(false, function(case, result)
		local pad = (if result.mode == Mode.Full then MixPanelConfig.Full.Pad else MixPanelConfig.Tabs.Pad)
			* result.scale
		for name, entry in result.elements do
			if entry.parent == Element.Panel and entry.kind ~= Kind.Overlay then
				local r = entry.rect
				expect(
					r.x >= result.panel.x + pad - EPS and r.x + r.w <= result.panel.x + result.panel.w - pad + EPS,
					`{label(case, result)}: {name} crowds the panel's side padding`
				)
				expect(
					r.y >= result.panel.y + pad - EPS and r.y + r.h <= result.panel.y + result.panel.h - pad + EPS,
					`{label(case, result)}: {name} crowds the panel's top or bottom padding`
				)
			end
		end
	end)
end)

test("chat: the chat window and the key row are placed clear above the full panel, 8 px apart", function()
	local full = layout(1280, 720, InputKind.Mouse)
	local chat, keys = full.elements[Element.Chat], full.elements[Element.KeyRow]
	expect(chat ~= nil and keys ~= nil, "a keyboard sees the chat window and the key row")
	expect(
		math.abs(chat.rect.y + chat.rect.h + DISPLAY.RowGap - keys.rect.y) < EPS,
		"the chat window ends 8 px over the key row"
	)
	expect(
		math.abs(keys.rect.y + keys.rect.h + DISPLAY.RowGap - full.panel.y) < EPS,
		"the key row is 8 px over the panel"
	)
	expect(
		chat.rect.x == DISPLAY.ScreenMargin and chat.rect.y == MixPanelConfig.Chat.Top,
		"the chat window is top left under the topbar"
	)
	local touch = layout(1366, 1024, InputKind.Touch)
	expect(touch.elements[Element.KeyRow] == nil, "no key row without a keyboard")
	expect(touch.elements[Element.Chat] ~= nil, "touch still keeps the chat window clear")
	local low = layout(1280, 640, InputKind.Mouse)
	expect(
		low.elements[Element.KeyRow].rect.y >= MixPanelConfig.Chat.Top - EPS,
		"at 1280x640 the key row stays under the topbar"
	)
	expect(layout(1024, 768, InputKind.Mouse).elements[Element.Chat] == nil, "the tabs have no chat window placed")
end)

test(
	"pad hints: with padHints a gamepad's key row is kept clear as a keyboard's; without it nothing changes (BC-DJ-19)",
	function()
		-- catches the gamepad hint row drawn over the chat window, or the row moving the layout for a client that draws none
		local function pad(hints: boolean?): Result
			return MixPanelLayout.compute({
				viewport = { w = 1280, h = 720 },
				kind = InputKind.Gamepad,
				display = DISPLAY,
				open = true,
				tab = Tab.DeckA,
				moreOpen = false,
				padHints = hints,
			})
		end
		local keys, mouse =
			pad(true).elements[Element.KeyRow], layout(1280, 720, InputKind.Mouse).elements[Element.KeyRow]
		expect(keys ~= nil, "a gamepad with hints has the key row")
		expect(
			keys.rect.x == mouse.rect.x and keys.rect.y == mouse.rect.y and keys.rect.h == mouse.rect.h,
			"in the keyboard's place"
		)
		expect(pad(nil).elements[Element.KeyRow] == nil, "no row without padHints")
		local chat = pad(true).elements[Element.Chat]
		expect(chat.rect.y + chat.rect.h + DISPLAY.RowGap <= keys.rect.y + EPS, "the chat window ends over the row")
	end
)

test(
	"touch: every interactive element is at least the touch target on both sides, at every viewport and kind",
	function()
		local target = MixConfig.Input.TouchTarget
		for _, case in CASES do
			for _, result in states(case) do
				for name, entry in result.elements do
					if entry.interactive then
						expect(
							entry.rect.w >= target - EPS and entry.rect.h >= target - EPS,
							`{label(case, result)}: {name} is {entry.rect.w} x {entry.rect.h}, under {target}`
						)
					end
				end
			end
		end
	end
)

test(
	"text: a text row is as tall as its text, the text is the house size at scale 1, and its words fit the row",
	function()
		eachState(false, function(case, result)
			for name, entry in result.elements do
				local text, size = entry.text, entry.textSize
				if text ~= nil and size ~= nil then
					expect(
						size / result.scale >= DISPLAY.LabelTextSize - EPS,
						`{label(case, result)}: {name} text is under the house size`
					)
					expect(entry.rect.h >= size - EPS, `{label(case, result)}: {name} row is shorter than its text`)
					local needed = MixPanelText.rowWidth(text, size / result.scale) * result.scale
					expect(
						needed <= entry.rect.w + EPS,
						`{label(case, result)}: {name} "{text}" needs {needed}, has {entry.rect.w}`
					)
				end
			end
		end)
	end
)

test("text: every word is upper case, with no middle dot", function()
	for part, word in MixPanelNames.Text do
		expect(word == string.upper(word), `{part} is not upper case: {word}`)
		expect(string.find(word, MIDDLE_DOT, 1, true) == nil, `{part} has a middle dot`)
	end
end)

test("text: on every viewport the text is at least 12 px on screen", function()
	for _, case in CASES do
		for _, result in states(case) do
			for name, entry in result.elements do
				if entry.textSize ~= nil then
					expect(
						entry.textSize >= HOUSE_MIN_TEXT - EPS,
						`{label(case, result)}: {name} text is {entry.textSize} px on screen`
					)
				end
			end
		end
	end
end)

test("pinned: both PLAY buttons and the crossfader are on every tab, at the same place", function()
	local names = {
		MixPanelNames.deck(Deck.A, DeckPart.Play),
		MixPanelNames.deck(Deck.B, DeckPart.Play),
		Element.Crossfader,
	}
	for _, case in CASES do
		local sets = states(case)
		for _, result in sets do
			for _, name in names do
				expect(result.elements[name] ~= nil, `{label(case, result)}: {name} is missing`)
			end
		end
		if sets[1].mode == Mode.Tabs then
			expect(#sets == #TABS, `{case.name}: a state per tab`)
			for _, name in names do
				local first = sets[1].elements[name].rect
				for _, result in sets do
					local r = result.elements[name].rect
					expect(
						math.abs(r.x - first.x) < EPS
							and math.abs(r.y - first.y) < EPS
							and math.abs(r.w - first.w) < EPS,
						`{label(case, result)}: {name} moves between tabs`
					)
				end
			end
		end
	end
end)

test("tabs: the tab buttons exist and each tab shows only its own deck or the mixer", function()
	for _, tab in TABS do
		local result = layout(667, 375, InputKind.Touch, tab)
		for _, name in { Element.TabDeckA, Element.TabMixer, Element.TabDeckB, Element.DecksDisc } do
			expect(result.elements[name] ~= nil, `{tab}: {name} missing`)
		end
		local deckA = result.elements[MixPanelNames.deck(Deck.A, DeckPart.Overview)] ~= nil
		local deckB = result.elements[MixPanelNames.deck(Deck.B, DeckPart.Overview)] ~= nil
		local mixer = result.elements[Element.HeadphoneLevel] ~= nil
		expect(
			deckA == (tab == Tab.DeckA) and deckB == (tab == Tab.DeckB) and mixer == (tab == Tab.Mixer),
			`{tab}: wrong content`
		)
	end
	expect(layout(1280, 720, InputKind.Mouse).elements[Element.Tabs] == nil, "the full panel has no tabs")
	expect(layout(1024, 768, InputKind.Mouse).elements[Element.DecksDisc] ~= nil, "the tabs carry the DECKS disc")
end)

test("content: 4 hot cue pads and a 15-cell meter per channel, fine tempo buttons only on touch", function()
	for _, case in CASES do
		local all: { [string]: Entry } = {}
		for _, result in states(case) do
			for name, entry in result.elements do
				all[name] = entry
			end
		end
		for _, id in Deck.Ids do
			local pads = 0
			for _, part in MixPanelNames.PadParts do
				if all[MixPanelNames.deck(id, part)] ~= nil then
					pads += 1
				end
			end
			expect(pads == MixConfig.HotCue.Count and pads == 4, `{case.name}: deck {id} has {pads} pads`)
			local meter = all[MixPanelNames.channel(id, ChannelPart.Meter)]
			expect(meter ~= nil and meter.cells == 15, `{case.name}: channel {id} meter is not 15 cells`)
			for _, part in { DeckPart.Jog, DeckPart.Lane, DeckPart.Overview, DeckPart.TempoFader, DeckPart.Sync } do
				expect(all[MixPanelNames.deck(id, part)] ~= nil, `{case.name}: deck {id} lacks {part}`)
			end
			local fine = all[MixPanelNames.deck(id, DeckPart.TempoFineDown)] ~= nil
			expect(fine == (case.kind == InputKind.Touch), `{case.name}: fine tempo buttons present is {fine}`)
		end
		for _, name in { Element.HeadphoneLevel, Element.Hype, Element.More, Element.PhaseMeter, Element.Song } do
			expect(all[name] ~= nil, `{case.name}: {name} missing`)
		end
	end
end)

test("MORE menu: opens over the panel with both items inside it, and only when asked", function()
	for _, case in CASES do
		for _, result in states(case, true) do
			local menu = result.elements[Element.MoreMenu]
			if result.elements[Element.More] ~= nil then
				expect(menu ~= nil and menu.kind == Kind.Overlay, `{label(case, result)}: no overlay menu`)
				for _, name in { Element.MoreInvite, Element.MoreLeave } do
					expect(result.elements[name].parent == Element.MoreMenu, `{name} is not in the menu`)
				end
			else
				expect(menu == nil, `{label(case, result)}: a menu without a MORE button`)
			end
		end
		for _, result in states(case, false) do
			expect(result.elements[Element.MoreMenu] == nil, `{label(case, result)}: the menu shows while closed`)
		end
	end
end)

test("closed: a closed panel has no elements", function()
	local result = MixPanelLayout.compute({
		viewport = { w = 1280, h = 720 },
		kind = InputKind.Mouse,
		display = DISPLAY,
		open = false,
		tab = Tab.DeckA,
		moreOpen = false,
	})
	expect(
		result.open == false and next(result.elements) == nil and #result.order == 0,
		"a closed panel placed elements"
	)
end)

test("input: an unknown kind or tab is an error, not a silent default", function()
	expect(not pcall(layout, 1280, 720, "stylus"), "an unknown input kind was accepted")
	expect(not pcall(layout, 1280, 720, InputKind.Mouse, "Third"), "an unknown tab was accepted")
end)

test("waveform: LOW #3D7BFF, MID #F2A43A and HIGH the house Led", function()
	local colors = layout(1280, 720, InputKind.Mouse).colors
	expect(colors.Low.r == 0x3D and colors.Low.g == 0x7B and colors.Low.b == 0xFF, "LOW is not #3D7BFF")
	expect(colors.Mid.r == 0xF2 and colors.Mid.g == 0xA4 and colors.Mid.b == 0x3A, "MID is not #F2A43A")
	expect(colors.High == DISPLAY.Led, "HIGH is not Kit.Display.Led")
end)

local function interactiveNames(result: Result): { [string]: boolean }
	local here: { [string]: boolean } = {}
	for name, entry in result.elements do
		if entry.interactive then
			here[name] = true
		end
	end
	return here
end

local function reachable(graph: MixPanelNames.Graph, start: string): { [string]: boolean }
	local seen: { [string]: boolean } = { [start] = true }
	local queue = { start }
	local head = 1
	while head <= #queue do
		local links = graph[queue[head]]
		head += 1
		for _, following in { links.Up, links.Down, links.Left, links.Right } do
			if following ~= nil and not seen[following] then
				seen[following] = true
				table.insert(queue, following)
			end
		end
	end
	return seen
end

test("focus: the D-pad reaches every interactive element, from any start, with the MORE menu open or shut", function()
	for _, more in { false, true } do
		eachState(more, function(case, result)
			local here = interactiveNames(result)
			local graph = MixPanelNames.focusGraph(here)
			for name in here do
				expect(graph[name] ~= nil, `{label(case, result)}: {name} has no focus links`)
				local seen = reachable(graph, name)
				for other in here do
					expect(seen[other] == true, `{label(case, result)}: {other} unreachable from {name}`)
				end
			end
			for name, links in graph do
				for _, to in { links.Up, links.Down, links.Left, links.Right } do
					expect(to == nil or here[to] == true, `{name} links to an element that is not on screen`)
				end
			end
		end)
	end
end)

test("focus: the columns run deck A, channel A, the crossfader, channel B, deck B, left to right", function()
	local graph = MixPanelNames.focusGraph(interactiveNames(layout(1920, 1080, InputKind.Mouse)))
	local padRight = graph[MixPanelNames.deck(Deck.A, DeckPart.Tools)].Right
	expect(
		padRight == MixPanelNames.channel(Deck.A, ChannelPart.High),
		`deck A's pads continue into channel A, got {padRight}`
	)
	local filterRight = graph[MixPanelNames.channel(Deck.A, ChannelPart.Filter)].Right
	expect(filterRight == Element.HeadphoneLevel, `channel A continues into the middle column, got {filterRight}`)
	expect(graph[Element.Crossfader].Up == Element.HeadphoneLevel, "the crossfader sits under the headphone level")
	local moreRight = graph[Element.More].Right
	expect(
		moreRight == MixPanelNames.channel(Deck.B, ChannelPart.High),
		`the middle column continues into channel B, got {moreRight}`
	)
	local firstPad = graph[MixPanelNames.deck(Deck.A, MixPanelNames.PadParts[1])]
	expect(firstPad.Left == nil, "nothing is left of deck A's first row")
	expect(firstPad.Down == MixPanelNames.deck(Deck.A, DeckPart.Load), "deck A goes top to bottom, pads first")
end)

test("roles: only LEAVE DECKS is a danger button, and no colour is named here", function()
	for _, case in CASES do
		for _, result in states(case, true) do
			for name, entry in result.elements do
				local danger = entry.role == MixPanelNames.Role.Danger
				expect(danger == (name == Element.MoreLeave), `{label(case, result)}: {name} has role {entry.role}`)
			end
		end
	end
end)

local function withList(case: Case, tab: string, deck: string?, picker: boolean?): Result
	return MixPanelLayout.compute({
		viewport = { w = case.w, h = case.h },
		kind = case.kind,
		display = DISPLAY,
		open = true,
		tab = tab,
		moreOpen = picker == true,
		listDeck = deck,
		pickerOpen = picker,
		measure = MixPanelText.rowWidth,
	})
end

local function inside(inner: MixPanelLayout.Rect, outer: MixPanelLayout.Rect): boolean
	return inner.x >= outer.x - EPS
		and inner.y >= outer.y - EPS
		and inner.x + inner.w <= outer.x + outer.w + EPS
		and inner.y + inner.h <= outer.y + outer.h + EPS
end

test(
	"track list: only the open deck's list exists, inside the panel, over its own deck column in full and its tab in tabs",
	function()
		for _, case in CASES do
			for _, id in { Deck.A, Deck.B } do
				local tab = if id == Deck.A then Tab.DeckA else Tab.DeckB
				local result = withList(case, tab, id)
				local name = MixPanelNames.deck(id, DeckPart.TrackList)
				local other = MixPanelNames.deck(if id == Deck.A then Deck.B else Deck.A, DeckPart.TrackList)
				local entry = result.elements[name]
				expect(entry ~= nil, case.name .. ": no list for deck " .. id)
				expect(result.elements[other] == nil, case.name .. ": a list for the other deck")
				expect(entry.kind == Kind.Overlay, case.name .. ": the list is not an overlay")
				expect(inside(entry.rect, result.panel), case.name .. ": the list leaves the panel")
				if result.mode == Mode.Full then
					local screen = result.elements[MixPanelNames.deck(id, DeckPart.Screen)].rect
					expect(
						math.abs(entry.rect.w - screen.w) < EPS,
						case.name .. ": the list is not its deck column's width"
					)
					expect(
						math.abs(entry.rect.x - screen.x) < EPS,
						case.name .. ": the list is not over its deck's column"
					)
				end
			end
		end
		local none = withList(CASES[1], Tab.DeckA, nil)
		expect(none.elements[MixPanelNames.deck(Deck.A, DeckPart.TrackList)] == nil, "a list with none asked")
		local wrongTab = withList(CASES[5], Tab.DeckB, Deck.A)
		expect(
			wrongTab.elements[MixPanelNames.deck(Deck.A, DeckPart.TrackList)] == nil,
			"deck A's list on deck B's tab"
		)
		-- failure caught: the list off the panel, over the wrong column, or both decks' lists at once
	end
)

test("track list: it shows the board's four rows when the room allows and fewer when it does not", function()
	local full = withList(CASES[1], Tab.DeckA, Deck.A)
	local entry = full.elements[MixPanelNames.deck(Deck.A, DeckPart.TrackList)]
	local rowH = MixConfig.Input.TouchTarget * full.scale
	expect(entry.rect.h >= (MixPanelConfig.List.Rows + 1) * rowH - EPS, "the full list shows under four rows")
	local tabs = withList(CASES[9], Tab.DeckA, Deck.A)
	expect(tabs.elements[MixPanelNames.deck(Deck.A, DeckPart.TrackList)].rect.h > 0, "the tabs list has no height")
end)

test(
	"headphone level: the compact mixer tab says HEADPHONE LEVEL when it fits the column with RowGap each side",
	function()
		local r = layout(667, 375, InputKind.Touch, Tab.Mixer)
		local entry = r.elements[Element.HeadphoneLevel]
		local full = MixPanelNames.Text[Element.HeadphoneLevel]
		local need = MixPanelText.rowWidth(full, DISPLAY.LabelTextSize) + 2 * DISPLAY.RowGap
		local room = entry.rect.w / r.scale
		expect(
			(entry.text == full) == (need <= room + EPS),
			`the word {entry.text} against {need} px needed in {room} px`
		)
	end
)

test("headphone level: at every size and tab its words (12 px) fit the column with RowGap each side", function()
	local checked = 0
	eachState(false, function(case, result)
		local entry = result.elements[Element.HeadphoneLevel]
		if entry == nil or entry.text == nil then
			return
		end
		checked += 1
		local need = MixPanelText.rowWidth(entry.text, DISPLAY.LabelTextSize) + 2 * DISPLAY.RowGap
		expect(
			need <= entry.rect.w / result.scale + EPS,
			`{label(case, result)}: {entry.text} needs {need} px in {entry.rect.w / result.scale}`
		)
	end)
	expect(checked > 0, "no size shows the headphone level")
end)

test(
	"track list: the controls and words it covers are marked covered, the strip and the tabs' pinned row are not",
	function()
		for _, case in CASES do
			for _, id in Deck.Ids do
				local tab = if id == Deck.A then Tab.DeckA else Tab.DeckB
				for _, result in { withList(case, tab, id), withList(case, tab, id, true) } do
					local name = MixPanelNames.deck(id, DeckPart.TrackList)
					local list = result.elements[name].rect
					local marked = 0
					for other, entry in result.elements do
						local leaf = entry.kind ~= Kind.Container
							and entry.kind ~= Kind.Overlay
							and entry.kind ~= Kind.Region
						if leaf and other ~= name and overlaps(entry.rect, list) then
							expect(entry.covered == true, `{case.name} deck {id}: {other} is under the list and shows`)
							marked += 1
						elseif entry.covered == true then
							expect(false, `{case.name} deck {id}: {other} is marked covered but is clear of the list`)
						end
					end
					expect(marked > 0, `{case.name} deck {id}: the list covers nothing`)
					expect(result.elements[Element.PhaseMeter].covered ~= true, `{case.name}: the strip is covered`)
					if result.mode == Mode.Tabs then
						local play = result.elements[MixPanelNames.deck(Deck.A, DeckPart.Play)]
						expect(play.covered ~= true, `{case.name}: PLAY A is covered`)
					end
				end
			end
		end
		local closed = withList(CASES[1], Tab.DeckA, nil)
		for other, entry in closed.elements do
			expect(entry.covered ~= true, `closed list: {other} is covered`)
		end
	end
)

test("track list: with it open, no two visible elements overlap, containers and the list's own plate aside", function()
	for _, case in CASES do
		for _, id in Deck.Ids do
			local tab = if id == Deck.A then Tab.DeckA else Tab.DeckB
			local result = withList(case, tab, id)
			local names = result.order
			for i = 1, #names do
				for j = i + 1, #names do
					local a, b = result.elements[names[i]], result.elements[names[j]]
					local solid = a.kind ~= Kind.Overlay and b.kind ~= Kind.Overlay
					if
						solid
						and a.covered ~= true
						and b.covered ~= true
						and overlaps(a.rect, b.rect)
						and not tagReplaces(result, names[i], names[j])
					then
						expect(
							isAncestor(result, names[i], names[j]) or isAncestor(result, names[j], names[i]),
							`{case.name} deck {id}: {names[i]} and {names[j]} overlap`
						)
					end
				end
			end
		end
	end
end)

test(
	"tabs: BPM and TEMPO sit in the time row with the time, under the header, at every tabs size (the WaveStrip board)",
	function()
		local checked = 0
		eachState(false, function(case, result)
			if result.mode ~= Mode.Tabs or result.tab == Tab.Mixer then
				return
			end
			local id = if result.tab == Tab.DeckA then Deck.A else Deck.B
			local time = result.elements[MixPanelNames.deck(id, DeckPart.Time)]
			local bpm = result.elements[MixPanelNames.deck(id, DeckPart.Bpm)]
			local tempo = result.elements[MixPanelNames.deck(id, DeckPart.Tempo)]
			local tools = result.elements[MixPanelNames.deck(id, DeckPart.Tools)]
			checked += 1
			expect(
				bpm.rect.y >= time.rect.y - EPS and bpm.rect.y <= time.rect.y + time.rect.h,
				`{label(case, result)}: BPM is off the time row`
			)
			expect(tempo.rect.y == bpm.rect.y, `{label(case, result)}: TEMPO is off BPM's row`)
			expect(bpm.rect.y > tools.rect.y + tools.rect.h, `{label(case, result)}: BPM is in the header`)
		end)
		expect(checked > 0, "no tabs size")
	end
)

test(
	"tools page: the two jump pads are equal and narrower than SIZE, HALVE and DOUBLE, at every size (the WaveStrip board)",
	function()
		local checked = 0
		eachState(false, function(case, result)
			for _, id in Deck.Ids do
				local back = result.elements[MixPanelNames.deck(id, DeckPart.JumpBack)]
				local fwd = result.elements[MixPanelNames.deck(id, DeckPart.JumpFwd)]
				if back == nil or fwd == nil then
					continue
				end
				checked += 1
				expect(math.abs(back.rect.w - fwd.rect.w) < EPS, `{label(case, result)}: the jump pads differ in width`)
				if result.mode == Mode.Full then
					for _, part in { DeckPart.Size, DeckPart.Halve, DeckPart.Double } do
						local other = result.elements[MixPanelNames.deck(id, part)]
						expect(
							back.rect.w < other.rect.w,
							`{label(case, result)}: the jump pads {back.rect.w / result.scale} are not narrower than {part} {other.rect.w / result.scale}`
						)
					end
				end
				expect(
					back.rect.w >= MixConfig.Input.TouchTarget * result.scale - EPS,
					`{label(case, result)}: under a target`
				)
			end
		end)
		expect(checked > 0, "no size shows a TOOLS page")
	end
)

test("track list: it starts under the strip, which stays whole (brief 61 item 231)", function()
	for _, case in CASES do
		for _, id in Deck.Ids do
			local tab = if id == Deck.A then Tab.DeckA else Tab.DeckB
			local result = withList(case, tab, id)
			local list = result.elements[MixPanelNames.deck(id, DeckPart.TrackList)].rect
			local meter = result.elements[Element.PhaseMeter].rect -- the strip's last row
			expect(list.y >= meter.y + meter.h - EPS, `{case.name} deck {id}: list top {list.y} is over the strip`)
		end
	end
end)

test(
	"track list: it covers each control under it whole or none of it, and ends TargetSpacing over the pinned row",
	function()
		for _, case in CASES do
			for _, id in Deck.Ids do
				local tab = if id == Deck.A then Tab.DeckA else Tab.DeckB
				local result = withList(case, tab, id)
				local list = result.elements[MixPanelNames.deck(id, DeckPart.TrackList)]
				expect(list ~= nil, `{case.name}: no list for deck {id}`)
				local r = list.rect
				for name, entry in result.elements do
					local e = entry.rect
					if entry.interactive and overlaps(r, e) then
						local inside = e.x >= r.x - EPS
							and e.y >= r.y - EPS
							and e.x + e.w <= r.x + r.w + EPS
							and e.y + e.h <= r.y + r.h + EPS
						expect(inside, `{case.name} deck {id}: {name} is partly under the list`)
					end
				end
				if result.mode == Mode.Tabs then
					local play = result.elements[MixPanelNames.deck(Deck.A, DeckPart.Play)].rect
					local gap = (play.y - (r.y + r.h)) / result.scale
					expect(
						gap >= DISPLAY.TargetSpacing - EPS,
						`{case.name} deck {id}: the list ends {gap} px over PLAY`
					)
				end
			end
		end
		-- failure caught: a pad's end peeking out beside or under the list, or the list crowding PLAY A
	end
)

test(
	"cluster: on a deck tab the transport grid starts on the content edge and the tempo fader ends on the right",
	function()
		eachState(false, function(case: Case, result: Result)
			if result.mode ~= Mode.Tabs or result.tab == Tab.Mixer then
				return
			end
			local id = if result.tab == Tab.DeckA then Deck.A else Deck.B
			local panel, pad = result.panel, MixPanelConfig.Tabs.Pad * result.scale
			-- LOAD on the face, JUMP BACK where the TOOLS page starts the same grid
			local first = result.elements[MixPanelNames.deck(id, DeckPart.Load)]
				or result.elements[MixPanelNames.deck(id, DeckPart.JumpBack)]
			local load = first.rect
			local fader = result.elements[MixPanelNames.deck(id, DeckPart.TempoFader)].rect
			expect(math.abs(load.x - (panel.x + pad)) < 1e-3, `{label(case, result)}: LOAD at {load.x - panel.x}`)
			local right = panel.x + panel.w - pad
			expect(
				math.abs(fader.x + fader.w - right) < 1e-3,
				`{label(case, result)}: the fader ends short of the edge`
			)
		end)
		-- failure caught: the cluster centred, leaving an empty run each side where the touch fine buttons are absent
	end
)

test("mixer: the knobs' centre-click marks keep TargetSpacing from the header on a full-height tabs panel", function()
	eachState(false, function(case: Case, result: Result)
		if result.tab ~= Tab.Mixer then
			return
		end
		local s = result.scale
		local header = result.elements[Element.Tabs].rect
		local knob = result.elements[MixPanelNames.channel(Deck.A, ChannelPart.High)].rect
		local tick = knob.y - MixPanelClientConfig.Look.KnobClickRise * s
		local gap = (tick - (header.y + header.h)) / s
		-- the Tablet board's full height has the room; the shortest phone panel (Tabs.MinHeight) keeps what it can
		if result.panel.h / s >= MixPanelConfig.Tabs.Height - 1e-3 then
			expect(gap >= DISPLAY.TargetSpacing - 1e-3, `{label(case, result)}: the tick is {gap} px under the track`)
		else
			expect(gap >= -1e-3, `{label(case, result)}: the tick reaches into the track by {-gap} px`)
		end
	end)
	-- failure caught: the mixer body starting one Unit under the tab track, its knobs' ticks touching it
end)

test("guest picker: beside the MORE menu inside the viewport, only when asked and the menu is open", function()
	for _, case in CASES do
		local result = withList(case, Tab.Mixer, nil, true) -- MORE is on the Mixer tab in the tabs mode
		local picker = result.elements[Element.GuestPicker]
		expect(picker ~= nil, case.name .. ": no picker")
		local menu = result.elements[Element.MoreMenu].rect
		expect(picker.rect.x + picker.rect.w <= menu.x + EPS, case.name .. ": the picker overlaps the MORE menu")
		expect(inside(picker.rect, result.panel), case.name .. ": the picker leaves the panel")
		expect(
			withList(case, Tab.DeckA, nil, false).elements[Element.GuestPicker] == nil,
			case.name .. ": a picker unasked"
		)
	end
end)

test("disc column: in every mode the panel's right edge stays left of the edge disc column by its gap", function()
	eachState(true, function(case, result)
		local columnX = case.w - DISPLAY.ScreenMargin - DISPLAY.ButtonSize
		if result.mode == Mode.Tabs and MixPanelFit.phone(case.w, DISPLAY, nil) then
			return -- a phone: the panel takes the width and the rail shows only its DECKS disc (MixPanelFit, item 158)
		end
		for name, entry in result.elements do
			expect(
				entry.rect.x + entry.rect.w <= columnX - DISPLAY.ButtonGap + EPS,
				`{label(case, result)}: {name} runs under the disc column at x {columnX}`
			)
		end
	end)
end)

-- ===== Drawing (MixPanelPieces), brief 61 item 141 =====

local function scaledKnob(result: Result): MixPanelPieces.KnobMetrics
	return {
		dial = MixConfig.Input.TouchTarget * result.scale,
		labelRow = (DISPLAY.LabelTextSize + 2 * DISPLAY.Unit) * result.scale,
		gap = DISPLAY.RowGap * result.scale,
	}
end

test("panel corner: the panel takes Kit.Display.CornerRadius at its scale, never a pill; keys stay round", function()
	eachState(true, function(case, result)
		local radius = MixPanelPieces.corner(Element.Panel, Kind.Container, DISPLAY, result.scale)
		expect(radius ~= nil, `{label(case, result)}: the panel is fully round, one huge pill`)
		expect(
			math.abs((radius :: number) - DISPLAY.CornerRadius * result.scale) < EPS,
			`{label(case, result)}: the panel's corner is not CornerRadius`
		)
		expect((radius :: number) * 2 < result.panel.h, `{label(case, result)}: the corners meet`)
		for name, entry in result.elements do
			local pad = MixPanelPieces.corner(name, entry.kind, DISPLAY, 1) == MixPanelClientConfig.Look.PadRadius
			if (entry.kind == Kind.Button or entry.kind == Kind.Jog) and not pad then
				expect(
					MixPanelPieces.corner(name, entry.kind, DISPLAY, result.scale) == nil,
					`{label(case, result)}: {name} is not round`
				)
			end
		end
		local menu = result.elements[Element.MoreMenu]
		if menu ~= nil then
			local r = MixPanelPieces.corner(Element.MoreMenu, menu.kind, DISPLAY, result.scale)
			expect(r ~= nil and r * 2 < menu.rect.h, `{label(case, result)}: the MORE menu is a pill`)
		end
	end)
end)

test("nothing empty is drawn: the chat window and key row are regions with no surface; lanes are wells", function()
	local full = layout(1510, 855, InputKind.Mouse)
	for _, name in { Element.Chat, Element.KeyRow } do
		local entry = full.elements[name]
		expect(entry ~= nil and entry.kind == Kind.Region, `{name} is not a region`)
		expect(MixPanelPieces.surface(name, entry.kind) == MixPanelPieces.Surface.None, `{name} is drawn`)
	end
	expect(MixPanelPieces.surface(Element.Panel, Kind.Container) == MixPanelPieces.Surface.Panel, "the panel")
	for _, id in Deck.Ids do
		-- the LOAD list is the board's glass (fill 0.15, edge 0.7), not the opaque plate's near-white edge
		local list = MixPanelNames.deck(id, DeckPart.TrackList)
		expect(MixPanelPieces.surface(list, Kind.Overlay) == MixPanelPieces.Surface.Panel, `{list} is not glass`)
		local lane = MixPanelNames.deck(id, DeckPart.Lane)
		expect(MixPanelPieces.surface(lane, Kind.Graphic) == MixPanelPieces.Surface.Well, `{lane} is not a well`)
		local over = MixPanelNames.deck(id, DeckPart.Overview)
		expect(MixPanelPieces.surface(over, Kind.Graphic) == MixPanelPieces.Surface.Clear, `{over} has a plate`)
	end
	-- BC-DJ-7: the phase meter is its two rows of cells, with no well behind them (the Main board)
	expect(
		MixPanelPieces.surface(Element.PhaseMeter, Kind.Graphic) == MixPanelPieces.Surface.Clear,
		"the phase meter sits in a well"
	)
	-- BC-DJ-1: the tab track is HudTracks' track (the Tablet board's 6% fill and 10% line), not a solid plate
	expect(
		MixPanelPieces.surface(Element.Tabs, Kind.Container) == MixPanelPieces.Surface.Well,
		"the tab track is no well"
	)
end)

test(
	"pad corners: hot cue pads, TOOLS and LOOP take the boards' pad radius at the scale; the rest stay round",
	function()
		local radii = {
			CornerRadius = DISPLAY.CornerRadius,
			TrackRadius = DISPLAY.TrackRadius,
			ListRadius = DISPLAY.ListRadius,
			Unit = DISPLAY.Unit,
		}
		local padR = MixPanelClientConfig.Look.PadRadius
		for _, id in Deck.Ids do
			for _, part in { MixPanelNames.PadParts[1], DeckPart.Tools, DeckPart.Loop } do
				expect(
					MixPanelPieces.corner(MixPanelNames.deck(id, part), Kind.Button, radii, 2) == 2 * padR,
					`{part} is not a pad`
				)
			end
			expect(
				MixPanelPieces.corner(MixPanelNames.deck(id, DeckPart.Load), Kind.Button, radii, 1) == nil,
				"LOAD is a pad"
			)
		end
	end
)

test("inside: every element of the panel, nested ones included, sits inside it by its padding", function()
	eachState(true, function(case, result)
		local pad = (if result.mode == Mode.Full then MixPanelConfig.Full.Pad else MixPanelConfig.Tabs.Pad)
			* result.scale
		local p = result.panel
		for name, entry in result.elements do
			if name ~= Element.Panel and isAncestor(result, Element.Panel, name) then
				local r = entry.rect
				expect(
					r.x >= p.x + pad - EPS
						and r.y >= p.y + pad - EPS
						and r.x + r.w <= p.x + p.w - pad + EPS
						and r.y + r.h <= p.y + p.h - pad + EPS,
					`{label(case, result)}: {name} runs past the panel's padding`
				)
			end
		end
	end)
end)

test("interactive: no two interactive rects overlap, at every size and tab", function()
	eachState(false, function(case, result)
		local names = result.order
		for i = 1, #names do
			for j = i + 1, #names do
				local ea, eb = result.elements[names[i]], result.elements[names[j]]
				if ea.interactive and eb.interactive then
					expect(not overlaps(ea.rect, eb.rect), `{label(case, result)}: {names[i]} and {names[j]} overlap`)
				end
			end
		end
	end)
end)

test("fields: a deck's track title ends a row gap before the next field and starts after the deck name", function()
	eachState(false, function(case, result)
		for _, id in Deck.Ids do
			local track = result.elements[MixPanelNames.deck(id, DeckPart.TrackRow)]
			local air = result.elements[MixPanelNames.deck(id, DeckPart.Air)]
			if track ~= nil and air ~= nil then
				expect(
					track.rect.x + track.rect.w + DISPLAY.RowGap * result.scale <= air.rect.x + EPS,
					`{label(case, result)}: deck {id}'s title runs into its air tag`
				)
				local name = result.elements[MixPanelNames.deck(id, DeckPart.Name)]
				if name ~= nil then
					expect(
						name.rect.x + name.rect.w <= track.rect.x + EPS,
						`{label(case, result)}: deck {id}'s name runs into its title`
					)
				end
			end
		end
	end)
end)

test("knob: the label is never under the dial; HEADPHONE LEVEL's sits beside it, with room for its words", function()
	eachState(false, function(case, result)
		for name, entry in result.elements do
			if entry.kind == Kind.Knob then
				local parts = MixPanelPieces.knob({ w = entry.rect.w, h = entry.rect.h }, scaledKnob(result))
				expect(not overlaps(parts.dial, parts.label), `{label(case, result)}: {name}'s label sits on its dial`)
				for _, r in { parts.dial, parts.label } do
					expect(
						r.x >= -EPS
							and r.y >= -EPS
							and r.x + r.w <= entry.rect.w + EPS
							and r.y + r.h <= entry.rect.h + EPS,
						`{label(case, result)}: {name}'s part leaves its rect`
					)
				end
				local size = entry.textSize :: number
				expect(
					MixPanelText.rowWidth(entry.text :: string, size / result.scale) * result.scale
							<= parts.label.w + EPS
						and parts.label.h >= size - EPS,
					`{label(case, result)}: {name}'s label has no room for its words`
				)
				if name == Element.HeadphoneLevel and result.mode == Mode.Full then
					expect(parts.beside, `{label(case, result)}: HEADPHONE LEVEL's label is not beside its dial`)
				end
			end
		end
	end)
end)

-- BC-DJ-14 and 16: each fader's handle and centre mark by mode (the Main, Tablet and Phone boards)
test(
	"handles: 16 px caps on the full panel, 20 on the tabs; the crossfader 22 wide, a 44 px square on the tabs",
	function()
		local look, unit = MixPanelClientConfig.Look, DISPLAY.Unit
		local tempo, channel =
			MixPanelNames.deck(Deck.A, DeckPart.TempoFader), MixPanelNames.channel(Deck.B, ChannelPart.Fader)
		for _, name in { tempo, channel } do
			local fullAlong, fullR = MixPanelPieces.handleLook(name, Mode.Full, unit)
			local tabsAlong = MixPanelPieces.handleLook(name, Mode.Tabs, unit)
			expect(
				fullAlong == look.HandleUnits * unit and fullR == look.HandleRadiusUnits * unit,
				`{name}: full handle`
			)
			expect(
				tabsAlong == look.HandleTabsUnits * unit and tabsAlong > fullAlong,
				`{name}: the tabs' handle is not taller`
			)
		end
		local crossFull, crossR = MixPanelPieces.handleLook(Element.Crossfader, Mode.Full, unit)
		expect(
			crossFull == look.CrossHandleFull and crossR == look.HandleRadiusUnits * unit,
			"the full crossfader handle"
		)
		local crossTabs, tabsR = MixPanelPieces.handleLook(Element.Crossfader, Mode.Tabs, unit)
		expect(
			crossTabs == MixConfig.Input.TouchTarget and tabsR == look.CrossHandleTabsRadius,
			"the tabs' square handle"
		)
		expect(MixPanelPieces.centreMark(tempo, Mode.Tabs) == look.TempoMarkLength, "a tempo fader has no centre mark")
		expect(MixPanelPieces.centreMark(Element.Crossfader, Mode.Full) == look.CrossMarkLength, "no crossfader mark")
		expect(MixPanelPieces.centreMark(Element.Crossfader, Mode.Tabs) == nil, "the tabs' crossfader has a mark")
		expect(MixPanelPieces.centreMark(channel, Mode.Full) == nil, "a channel fader has a centre mark")
	end
)

test(
	"fader: the handle is centred at 0.5, at the ends at 0 and 1, from its computed size; defaults are the config's",
	function()
		eachState(false, function(case, result)
			local thickness = MixPanelClientConfig.Look.HandleUnits * DISPLAY.Unit * result.scale
			for name, entry in result.elements do
				if entry.kind == Kind.Fader then
					local size = { w = entry.rect.w, h = entry.rect.h }
					local mid = MixPanelPieces.handle(size, 0.5, thickness)
					expect(
						math.abs(mid.x + mid.w / 2 - size.w / 2) < EPS
							and math.abs(mid.y + mid.h / 2 - size.h / 2) < EPS,
						`{label(case, result)}: {name}'s handle is not centred at 0.5`
					)
					local low, high =
						MixPanelPieces.handle(size, 0, thickness), MixPanelPieces.handle(size, 1, thickness)
					local horizontal = size.w > size.h
					expect(
						if horizontal
							then low.x == 0 and high.x + high.w <= size.w + EPS
							else low.y + low.h <= size.h + EPS and high.y == 0,
						`{label(case, result)}: {name}'s ends are wrong`
					)
					local rail = MixPanelPieces.rail(size, DISPLAY.RailHeight * result.scale)
					expect(overlaps(rail, mid), `{label(case, result)}: {name}'s handle is off its rail`)
				end
			end
		end)
		expect(MixPanelPieces.defaultValue(Element.Crossfader) == MixConfig.Defaults.Crossfader, "crossfader default")
		expect(
			MixPanelPieces.defaultValue(MixPanelNames.channel(Deck.A, ChannelPart.Fader)) == MixConfig.Defaults.Fader,
			"channel fader default"
		)
		expect(
			MixPanelPieces.defaultValue(MixPanelNames.channel(Deck.A, ChannelPart.High)) == MixConfig.Defaults.Knob,
			"knob default"
		)
	end
)

test("title: the library credit in the last brackets goes, a mix's name stays", function()
	local cases = {
		{ "Terrace After Dark (Soulful Mix) (DistroKid, Deep Vocallo)", "Terrace After Dark (Soulful Mix)" },
		{ "Piano Bar Jazz (b) (APM, KPM Main Series)", "Piano Bar Jazz (b)" },
		{ "Mellowment (APM)", "Mellowment" },
		{ "Plain Title", "Plain Title" },
		{ "(APM)", "(APM)" },
	}
	for _, c in cases do
		local got = MixPanelNames.displayTitle(c[1])
		expect(got == c[2], `{c[1]} reads "{got}"`)
	end
	expect(MixPanelNames.Text.EmptyReadout ~= "", "an empty deck's readout has no value word")
end)

test("jog: the full panel's jog is Kit.Display.JogSize at scale 1, as on the Main board", function()
	for _, case in CASES do
		local result = layout(case.w, case.h, case.kind)
		if result.mode == Mode.Full then
			for _, id in Deck.Ids do
				local jog = result.elements[MixPanelNames.deck(id, DeckPart.Jog)]
				expect(jog ~= nil, `{case.name}: deck {id} has no jog`)
				local size = jog.rect.w / result.scale
				expect(
					math.abs(size - DISPLAY.JogSize) < EPS,
					`{case.name}: jog {id} is {size} px, not {DISPLAY.JogSize}`
				)
				expect(math.abs(jog.rect.w - jog.rect.h) < EPS, `{case.name}: jog {id} is not round`)
			end
		end
	end
	-- failure caught: the full panel's jog drawn smaller than the board's (item 156's board check: 136 for 142)
end)

-- the header's title input as MixPanel.client passes it: its words and MixPanelText's width on the Title row's tone
local ROW_TEXT = MixPanelText.new(MixPanelNames.Tone)
local function titleOf(words: string): MixPanelLayout.Title
	return {
		words = words,
		width = ROW_TEXT.width(MixPanelNames.Tone.Value, words, function(tier: string): number
			return DISPLAY[DISPLAY["Tier" .. tier .. "Size"] .. "TextSize"]
		end),
	}
end

local function withTitle(case: Case, title: MixPanelLayout.Title?): Result
	return MixPanelLayout.compute({
		safe = case.safe,
		viewport = { w = case.w, h = case.h },
		kind = case.kind,
		display = DISPLAY,
		open = true,
		tab = Tab.DeckA,
		moreOpen = false,
		title = title,
	})
end

test(
	"header title: the hall's layout is the same with its title as without; HANMADANG DECKS grows its row, clear of SONG and HYPE",
	function()
		local hall, venue = titleOf(MixNames.Words.PanelTitle), titleOf(MixVenueNames.PanelTitle.Hanmadang)
		for _, case in CASES do
			local bare, withHall, withVenue = withTitle(case, nil), withTitle(case, hall), withTitle(case, venue)
			for name, entry in bare.elements do
				local other = withHall.elements[name]
				expect(other ~= nil, `{case.name}: {name} is gone with the hall's title`)
				local a, b = entry.rect, other.rect
				expect(
					math.abs(a.x - b.x) < EPS
						and math.abs(a.y - b.y) < EPS
						and math.abs(a.w - b.w) < EPS
						and math.abs(a.h - b.h) < EPS,
					`{case.name}: {name} moves with the hall's title`
				)
			end
			local row = withVenue.elements[Element.Title]
			if withVenue.mode == Mode.Full then
				local s = withVenue.scale
				expect(
					row ~= nil and row.text == venue.words,
					`{case.name}: the title row doesn't carry the venue's title`
				)
				expect(
					row.rect.w + EPS >= venue.width * s,
					`{case.name}: the title row is {row.rect.w / s} px for {venue.width}`
				)
				local song, hype = withVenue.elements[Element.SongLabel], withVenue.elements[Element.Hype]
				local cap = withVenue.elements[Element.Cap]
				expect(row.rect.x + row.rect.w < song.rect.x, `{case.name}: the title row runs into SONG`)
				expect(cap.rect.x + cap.rect.w < hype.rect.x, `{case.name}: TURN CAP runs into HYPE`)
			else
				expect(row == nil, `{case.name}: the tabs mode has a title row`)
			end
		end
		-- failure caught: HANMADANG DECKS laid out in the hall's slot, which cut it to HANMADANG... (brief 61 g2 djplay2)
	end
)

-- brief 86 item 7.7: a deck holder's line notice takes the header's tag spot in every mode; the longest of the notices a holder
-- reads (MixLineApply's NOTICE table)
local NOTICE_WORDS = { MixNames.Words.LeaveDecksFirst, MixNames.Words.CantPair, MixNames.Words.RemovedByVote }
test(
	"line notice: every notice word fits the header's tag whole, in every mode, and the tag overlaps only what it replaces",
	function()
		-- catches: a tag too narrow for a notice word at the narrowest phone, one that overlaps the title, TURN CAP, the tabs, HYPE
		-- or MORE, or one that is not right-aligned as the DJ LINE panel's tag is
		for _, case in CASES do
			for _, result in states(case) do
				local tag = result.elements[Element.LineNotice]
				expect(tag ~= nil, `{label(case, result)}: no tag in the header`)
				local entry = tag :: Entry
				expect(entry.align == Align.Right, `{label(case, result)}: the tag is not right-aligned`)
				for _, words in NOTICE_WORDS do
					local needed = MixPanelText.rowWidth(words, (entry.textSize :: number) / result.scale)
						* result.scale
					expect(
						needed <= entry.rect.w + EPS,
						`{label(case, result)}: "{words}" needs {needed}, has {entry.rect.w}`
					)
				end
				for name, other in result.elements do
					if
						name ~= Element.LineNotice
						and not tagReplaces(result, name, Element.LineNotice)
						and other.kind ~= Kind.Container
						and other.kind ~= Kind.Overlay
					then
						expect(not overlaps(entry.rect, other.rect), `{label(case, result)}: the tag overlaps {name}`)
					end
				end
			end
		end
	end
)

test("line notice: the view hides every element the tag lies over, and only the design's replaced ones", function()
	-- catches: the tag drawn over an element the view leaves visible (the mixer tab's SONG under the tag, as TAG_REPLACES once
	-- exempted it from the overlap check without the view hiding it), or a layout that slides the tag over a control
	for _, case in CASES do
		for _, result in states(case, nil, true) do
			local covered = tagCovers(result)
			for name in covered do
				expect(
					TAG_REPLACES[name] == true,
					`{label(case, result)}: the tag lies over {name}, which it may not replace`
				)
			end
			local tag = result.elements[Element.LineNotice]
			for name, other in result.elements do
				if
					name ~= Element.LineNotice
					and other.kind ~= Kind.Container
					and other.kind ~= Kind.Overlay
					and other.kind ~= Kind.Region
					and overlaps(tag.rect, other.rect)
					and not isAncestor(result, name, Element.LineNotice)
					and not isAncestor(result, Element.LineNotice, name)
				then
					expect(
						covered[name] == true,
						`{label(case, result)}: {name} overlaps the tag and the view would leave it showing`
					)
				end
			end
			if result.mode == Mode.Tabs and result.tab == Tab.Mixer and result.elements[Element.Song] ~= nil then
				expect(
					covered[Element.Song] == true and covered[Element.SongLabel] == true,
					`{label(case, result)}: the mixer tab's SONG is under the tag and not hidden by it`
				)
			end
		end
	end
end)

test("line notice: the tag is a DJ LINE tag's tier, Heading, and is not a Value or a Label", function()
	-- catches: a tag drawn at the Value tier or as a never-cut Label, which would not match the DJ LINE panel's tag
	local entry = layout(1280, 720, InputKind.Mouse).elements[Element.LineNotice]
	expect(entry.tone == nil, "the tag's tone is none, the Heading tier")
end)

print(`{passed} passed, {#failed} failed`)
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
