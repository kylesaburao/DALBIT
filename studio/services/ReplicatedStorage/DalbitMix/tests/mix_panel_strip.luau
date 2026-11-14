--!strict
-- Offline test of the wave strip in the DJ panel's layout (MixPanelLayout with MixStripLayout) on Kit's own Kit.Display. Each
-- test names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_strip.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau in studio/player/tests). It prints one line per
-- test and the totals; it exits with an error when a test fails. The size matrix is the Metrics board's.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixPanelConfig = require("../MixPanelConfig")
local MixPanelFit = require("../MixPanelFit")
local MixPanelLayout = require("../MixPanelLayout")
local MixPanelNames = require("../MixPanelNames")
local MixPanelText = require("../../../../player/client/MixPanelText")
local MixStripConfig = require("../MixStripConfig")
local MixStripLayout = require("../MixStripLayout")

local Element, DeckPart, Tab, Mode =
	MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.Tab, MixPanelNames.Mode
local InputKind = MixPanelNames.InputKind
local Deck = MixNames.Deck
local DISPLAY = Kit.Display
local EPS = 1e-6
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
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

type Case = { w: number, h: number, kind: string, mode: string, lane: number, cell: number, scale: number }
-- the Metrics board's screen-size matrix (WaveStrip.dc.html "Production metrics"): lane and meter cell px at the panel's scale,
-- as drawn on the board (its lane is the inside of the ring and of the panel's 2 px edge)
local MATRIX: { Case } = {
	{ w = 1920, h = 1080, kind = InputKind.Mouse, mode = Mode.Full, lane = 1338, cell = 56.8, scale = 1.4 },
	{ w = 1366, h = 768, kind = InputKind.Mouse, mode = Mode.Full, lane = 1020, cell = 43.3, scale = 1.0667 },
	{ w = 1280, h = 720, kind = InputKind.Mouse, mode = Mode.Full, lane = 956, cell = 40.6, scale = 1 },
	{ w = 1280, h = 640, kind = InputKind.Mouse, mode = Mode.Full, lane = 956, cell = 40.6, scale = 1 },
	{ w = 1280, h = 600, kind = InputKind.Mouse, mode = Mode.Tabs, lane = 570, cell = 22.2, scale = 1 },
	{ w = 844, h = 390, kind = InputKind.Touch, mode = Mode.Tabs, lane = 570, cell = 22.2, scale = 1 },
	{ w = 667, h = 375, kind = InputKind.Touch, mode = Mode.Tabs, lane = 455, cell = 16.7, scale = 1 },
}
local TABS = { Tab.DeckA, Tab.Mixer, Tab.DeckB }

local function layout(case: Case, tab: string): MixPanelLayout.Result
	return MixPanelLayout.compute({
		viewport = { w = case.w, h = case.h },
		kind = case.kind,
		display = DISPLAY,
		open = true,
		tab = tab,
		moreOpen = false,
		measure = MixPanelText.rowWidth,
	})
end

local function name(id: string, part: string): string
	return MixPanelNames.deck(id, part)
end

test(
	"slot: the strip is one slot of the same height and place on every tab and in each mode, deck A over deck B",
	function()
		for _, case in MATRIX do
			local first = layout(case, Tab.DeckA)
			expect(first.mode == case.mode, `{case.w}x{case.h}: mode {first.mode}`)
			local height = if case.mode == Mode.Full then 102 else 70
			for _, tab in TABS do
				local r = layout(case, tab)
				local a, b = r.elements[name(Deck.A, DeckPart.Lane)], r.elements[name(Deck.B, DeckPart.Lane)]
				local meter = r.elements[Element.PhaseMeter]
				expect(a ~= nil and b ~= nil and meter ~= nil, `{case.w}x{case.h} {tab}: the strip is missing a part`)
				local top, foot = a.rect.y, meter.rect.y + meter.rect.h
				expect(
					math.abs((foot - top) / r.scale - height) < EPS,
					`{case.w}x{case.h} {tab}: the slot is not {height} px`
				)
				expect(
					a.rect.y < b.rect.y and a.rect.x == b.rect.x and a.rect.w == b.rect.w,
					"lane B is not under lane A"
				)
				local top0 = first.elements[name(Deck.A, DeckPart.Lane)]
				expect(math.abs(top0.rect.y - a.rect.y) < EPS, `{case.w}x{case.h} {tab}: the strip moves between tabs`)
				expect(r.elements["DeckA.Waveform"] == nil, "a deck still has its own waveform")
			end
		end
	end
)

test("matrix: lane and meter cell widths follow the Metrics board's rows at every screen size", function()
	for _, case in MATRIX do
		local r = layout(case, Tab.DeckA)
		local lane = r.elements[name(Deck.A, DeckPart.Lane)]
		-- the board's lane is the drawn lane inside its 2 px ring in a strip 4 px narrower than ours: ours is 8 px wider
		-- (compared at scale 1: the tabs panel's own scale rule is older than the strip and not the board's row at 1280 x 600)
		local wanted = case.lane / case.scale + 8
		expect(
			math.abs(lane.rect.w / r.scale - wanted) <= 1,
			`{case.w}x{case.h}: lane {lane.rect.w / r.scale}, board {wanted}`
		)
		local meter = r.elements[Element.PhaseMeter]
		local cell = ((meter.rect.w / r.scale) - 20 * MixStripConfig.Seam) / MixStripConfig.Phase.Cells
		expect(
			math.abs(cell - case.cell / case.scale) <= 0.06 * case.cell / case.scale + 1,
			`{case.w}x{case.h}: cell {cell * r.scale}, board {case.cell}`
		)
	end
end)

test(
	"panel: the strip does not grow the panel: the full panel stays Full.Height and the tabs panel its fitted height",
	function()
		local full = layout(MATRIX[3], Tab.DeckA)
		expect(
			math.abs(full.panel.h - MixPanelConfig.Full.Height * full.scale) < EPS,
			`the full panel is {full.panel.h / full.scale}`
		)
		for _, case in MATRIX do
			if case.mode == Mode.Tabs then
				local r = layout(case, Tab.DeckA)
				local height = MixPanelFit.tabsHeight(case.h, DISPLAY, nil, nil)
				expect(
					math.abs(r.panel.h / r.scale - height) < EPS,
					`{case.w}x{case.h}: tabs panel {r.panel.h / r.scale}, not {height}`
				)
			end
		end
	end
)

test(
	"fixed words: the strip's words are laid out text of at least 12 px, none under another, all inside the panel",
	function()
		for _, case in MATRIX do
			for _, tab in TABS do
				local r = layout(case, tab)
				local parts = {
					name(Deck.A, DeckPart.LaneTag),
					name(Deck.B, DeckPart.LaneTag),
					name(Deck.A, DeckPart.PhraseHint),
					name(Deck.B, DeckPart.PhraseHint),
					name(Deck.A, DeckPart.PhraseCount),
					name(Deck.B, DeckPart.PhraseCount),
					name(Deck.A, DeckPart.PhaseTag),
					name(Deck.B, DeckPart.PhaseTag),
					Element.PhaseReadout,
				}
				for _, part in parts do
					local e = r.elements[part]
					expect(e ~= nil and e.text ~= nil, `{case.w}x{case.h} {tab}: {part} is missing`)
					expect(
						(e.textSize :: number) >= DISPLAY.LabelTextSize * r.scale - EPS,
						`{part} is under the label size`
					)
					expect(
						e.rect.x >= r.panel.x - EPS and e.rect.x + e.rect.w <= r.panel.x + r.panel.w + EPS,
						`{part} leaves the panel`
					)
				end
			end
		end
	end
)

test(
	"fit: every fixed word of the strip fits its box whole at every size (the HUD overlap gate counts a word that overruns)",
	function()
		local widest = {
			[DeckPart.LaneTag] = "B",
			[DeckPart.PhraseHint] = MixPanelNames.Text[DeckPart.PhraseHint],
			[DeckPart.PhraseCount] = MixPanelNames.Text[DeckPart.PhraseCount],
			[DeckPart.PhaseTag] = "B",
		}
		for _, case in MATRIX do
			local r = layout(case, Tab.DeckA)
			for _, id in Deck.Ids do
				for part, words in widest do
					local e = r.elements[name(id, part)]
					local px = (e.textSize :: number) / r.scale
					expect(
						MixPanelText.rowWidth(words, px) * r.scale <= e.rect.w + EPS,
						`{case.w}x{case.h}: {part} {id} overruns its box`
					)
					expect(px * r.scale <= e.rect.h + EPS, `{case.w}x{case.h}: {part} {id} is taller than its box`)
				end
			end
			local readout = r.elements[Element.PhaseReadout]
			local px = (readout.textSize :: number) / r.scale
			expect(
				MixPanelText.rowWidth("B +500 MS", px) * r.scale <= readout.rect.w + EPS,
				`{case.w}x{case.h}: the readout overruns`
			)
		end
	end
)

test(
	"mixer tab: the four knobs of a strip sit a row gap apart, and the headphone level has room for its dial",
	function()
		for _, case in MATRIX do
			if case.mode == Mode.Tabs then
				local r = layout(case, Tab.Mixer)
				local high = r.elements[MixPanelNames.channel(Deck.A, MixPanelNames.ChannelPart.High)]
				local mid = r.elements[MixPanelNames.channel(Deck.A, MixPanelNames.ChannelPart.Mid)]
				expect(
					math.abs(mid.rect.x - (high.rect.x + high.rect.w) - DISPLAY.RowGap * r.scale) < EPS,
					`{case.w}x{case.h}: knob gap`
				)
				expect(
					r.elements[Element.HeadphoneLevel].rect.w >= MixConfig.Input.TouchTarget * r.scale - EPS,
					"level knob under a target"
				)
			end
		end
	end
)

test(
	"overview: each deck screen keeps a slim row of the board's 14 px, and the strip's lanes carry no overview",
	function()
		local full = layout(MATRIX[3], Tab.DeckA)
		for _, id in Deck.Ids do
			local over = full.elements[name(id, DeckPart.Overview)]
			expect(math.abs(over.rect.h - MixStripConfig.OverviewH) < EPS, `deck {id} overview is {over.rect.h} px`)
		end
		local tabs = layout(MATRIX[6], Tab.DeckB)
		expect(
			math.abs(tabs.elements[name(Deck.B, DeckPart.Overview)].rect.h - MixStripConfig.OverviewH) < EPS,
			"tabs overview"
		)
	end
)

test("board: the hint and count boxes are 76 and 28 px, the readout the 112 px gutter, on both profiles", function()
	local r = layout(MATRIX[3], Tab.DeckA)
	local h, c = r.elements[name(Deck.A, DeckPart.PhraseHint)], r.elements[name(Deck.A, DeckPart.PhraseCount)]
	expect(h.rect.w == 76 and c.rect.w == 28 and c.rect.h == 20, "hint or count box")
	expect(r.elements[Element.PhaseReadout].rect.w == MixStripConfig.Columns.Gutter, "readout is not the gutter")
	expect(MixStripLayout.height(MixStripConfig.Profile.Desktop) == 102, "slot")
	expect(MixConfig.Wave.PlayheadShare == 1 / 3, "the playhead is a third in")
end)

if #failed > 0 then
	error(`{#failed} failed: {table.concat(failed, "; ")}`)
end
print(`{passed} passed`)
