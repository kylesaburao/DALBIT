--!strict
-- Offline test of the hall player DJ panel's layout (DalbitMix/MixPanelLayout.luau, MixPanelNames.luau,
-- MixPanelConfig.luau) on Kit's own Kit.Display. Each test names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_layout.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau in studio/player/tests). It prints one
-- line per test and the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixPanelConfig = require("../MixPanelConfig")
local MixPanelLayout = require("../MixPanelLayout")
local MixPanelNames = require("../MixPanelNames")

local Element, DeckPart, ChannelPart = MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.ChannelPart
local Tab, Mode, InputKind, Kind = MixPanelNames.Tab, MixPanelNames.Mode, MixPanelNames.InputKind, MixPanelNames.Kind
local Deck = MixNames.Deck
local DISPLAY = Kit.Display
local EPS = 1e-6
local MIDDLE_DOT = "\u{00B7}"
local HOUSE_MIN_TEXT = 12 -- the brief's smallest text on screen, px

type Result = MixPanelLayout.Result
type Entry = MixPanelLayout.Entry
type Case = { name: string, w: number, h: number, kind: string }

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
	{ name = "1280x720", w = 1280, h = 720, kind = InputKind.Mouse },
	{ name = "1024x768", w = 1024, h = 768, kind = InputKind.Mouse },
	{ name = "700x500", w = 700, h = 500, kind = InputKind.Mouse },
	{ name = "667x375 touch", w = 667, h = 375, kind = InputKind.Touch },
	{ name = "390x844 touch", w = 390, h = 844, kind = InputKind.Touch },
	{ name = "1280x720 touch", w = 1280, h = 720, kind = InputKind.Touch },
	{ name = "1024x768 touch", w = 1024, h = 768, kind = InputKind.Touch },
	{ name = "1920x1080 pad", w = 1920, h = 1080, kind = InputKind.Gamepad },
}
local TABS = { Tab.DeckA, Tab.Mixer, Tab.DeckB }

local function layout(w: number, h: number, kind: string, tab: string?, more: boolean?): Result
	return MixPanelLayout.compute({
		viewport = { w = w, h = h },
		kind = kind,
		display = DISPLAY,
		open = true,
		tab = tab or Tab.DeckA,
		moreOpen = more == true,
	})
end

-- Every state a case shows: the full modes once, the tabs mode once per tab.
local function states(case: Case, more: boolean?): { Result }
	local first = layout(case.w, case.h, case.kind, Tab.DeckA, more)
	if first.mode ~= Mode.Tabs then
		return { first }
	end
	local out: { Result } = {}
	for _, tab in TABS do
		table.insert(out, layout(case.w, case.h, case.kind, tab, more))
	end
	return out
end

local function eachState(more: boolean?, fn: (Case, Result) -> ())
	for _, case in CASES do
		for _, result in states(case, more) do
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

test("mode: tabs exactly under the width and height thresholds, in px and kind", function()
	local width, height = MixConfig.Input.TabsBelowWidth, MixPanelConfig.Design.TabsBelowHeight
	expect(layout(width - 1, 900, InputKind.Mouse).mode == Mode.Tabs, "one px under the width threshold is not tabs")
	expect(layout(width, 900, InputKind.Mouse).mode ~= Mode.Tabs, "at the width threshold it is still the full panel")
	expect(layout(1200, height - 1, InputKind.Mouse).mode == Mode.Tabs, "one px under the height threshold is not tabs")
	expect(
		layout(1200, height, InputKind.Mouse).mode ~= Mode.Tabs,
		"at the height threshold it is still the full panel"
	)
	expect(
		layout(width, height, InputKind.Gamepad).mode ~= Mode.Tabs,
		"a gamepad at the thresholds gets the full panel"
	)
end)

test("mode: full at a scale of 1 or more, scaled under it, touch falls to tabs rather than shrink a target", function()
	expect(layout(1920, 1080, InputKind.Mouse).mode == Mode.Full, "1920x1080 should be the full panel")
	expect(layout(1280, 720, InputKind.Mouse).mode == Mode.Full, "1280x720 should be the full panel")
	expect(layout(1024, 768, InputKind.Mouse).mode == Mode.Scaled, "1024x768 should be the scaled panel")
	expect(layout(700, 500, InputKind.Mouse).mode == Mode.Scaled, "700x500 should be the scaled panel")
	expect(layout(1024, 768, InputKind.Touch).mode == Mode.Tabs, "1024x768 on touch would shrink a target: tabs")
	expect(layout(667, 375, InputKind.Touch).mode == Mode.Tabs, "667x375 phone landscape should be tabs")
	expect(layout(390, 844, InputKind.Touch).mode == Mode.Tabs, "390x844 phone portrait should be tabs")
	local huge = layout(1920, 1080, InputKind.Mouse)
	expect(huge.scale <= DISPLAY.MaxScale + EPS, "the scale passed Kit.Display.MaxScale")
	expect(layout(667, 375, InputKind.Touch).scale == 1, "tabs lay out in real px at scale 1")
end)

test("overlap: no two elements overlap, containers aside, at every size and tab", function()
	eachState(false, function(case, result)
		local names = result.order
		for i = 1, #names do
			for j = i + 1, #names do
				local a, b = names[i], names[j]
				local ea, eb = result.elements[a], result.elements[b]
				if ea.kind ~= Kind.Overlay and eb.kind ~= Kind.Overlay and overlaps(ea.rect, eb.rect) then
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

test("margin: the panel keeps to its share of the screen's bottom and its own padding holds", function()
	eachState(false, function(case, result)
		local top = result.panel.y
		local share = MixPanelConfig.Design.MaxHeightShare
		expect(
			top >= case.h * (1 - share) - 1 or result.mode == Mode.Tabs,
			`{label(case, result)}: the panel passes its height share`
		)
		local pad = DISPLAY.PanelPadding * result.scale
		for name, entry in result.elements do
			if entry.parent == Element.Panel then
				local r = entry.rect
				expect(
					r.x >= result.panel.x + pad - EPS and r.x + r.w <= result.panel.x + result.panel.w - pad + EPS,
					`{label(case, result)}: {name} crowds the panel's side padding`
				)
			end
		end
	end)
end)

test("touch: every interactive element is at least the touch target on both sides in touch mode", function()
	local target = MixConfig.Input.TouchTarget
	for _, case in CASES do
		if case.kind == InputKind.Touch then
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
end)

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
					local needed = #text * size * DISPLAY.TextAdvanceEstimate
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

test("text: where the panel is not scaled down the text is at least 12 px on screen", function()
	for _, case in CASES do
		for _, result in states(case) do
			if result.scale >= 1 then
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
		for _, name in { Element.TabDeckA, Element.TabMixer, Element.TabDeckB, Element.More } do
			expect(result.elements[name] ~= nil, `{tab}: {name} missing`)
		end
		local deckA = result.elements[MixPanelNames.deck(Deck.A, DeckPart.Screen)] ~= nil
		local deckB = result.elements[MixPanelNames.deck(Deck.B, DeckPart.Screen)] ~= nil
		local mixer = result.elements[Element.PhaseMeter] ~= nil
		expect(
			deckA == (tab == Tab.DeckA) and deckB == (tab == Tab.DeckB) and mixer == (tab == Tab.Mixer),
			`{tab}: wrong content`
		)
	end
	expect(layout(1280, 720, InputKind.Mouse).elements[Element.Tabs] == nil, "the full panel has no tabs")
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
			expect(pads == MixPanelConfig.Count.HotCuePads and pads == 4, `{case.name}: deck {id} has {pads} pads`)
			local meter = all[MixPanelNames.channel(id, ChannelPart.Meter)]
			expect(meter ~= nil and meter.cells == 15, `{case.name}: channel {id} meter is not 15 cells`)
			for _, part in { DeckPart.Jog, DeckPart.Waveform, DeckPart.Overview, DeckPart.TempoFader, DeckPart.Sync } do
				expect(all[MixPanelNames.deck(id, part)] ~= nil, `{case.name}: deck {id} lacks {part}`)
			end
			local fine = all[MixPanelNames.deck(id, DeckPart.TempoFineDown)] ~= nil
			expect(fine == (case.kind == InputKind.Touch), `{case.name}: fine tempo buttons present is {fine}`)
		end
		for _, name in { Element.HeadphoneLevel, Element.Hype, Element.More, Element.PhaseMeter, Element.Title } do
			expect(all[name] ~= nil, `{case.name}: {name} missing`)
		end
	end
end)

test("MORE menu: opens over the panel with both items inside it, and only when asked", function()
	for _, case in CASES do
		for _, result in states(case, true) do
			local menu = result.elements[Element.MoreMenu]
			expect(menu ~= nil and menu.kind == Kind.Overlay, `{label(case, result)}: no overlay menu`)
			for _, name in { Element.MoreInvite, Element.MoreLeave } do
				expect(result.elements[name].parent == Element.MoreMenu, `{name} is not in the menu`)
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
	local lastPad = MixPanelNames.PadParts[#MixPanelNames.PadParts]
	local padRight = graph[MixPanelNames.deck(Deck.A, lastPad)].Right
	expect(
		padRight == MixPanelNames.channel(Deck.A, ChannelPart.Low),
		`deck A's pads continue into channel A's second row, got {padRight}`
	)
	local filterRight = graph[MixPanelNames.channel(Deck.A, ChannelPart.Filter)].Right
	expect(filterRight == Element.HeadphoneLevel, `channel A continues into the middle column, got {filterRight}`)
	expect(graph[Element.Crossfader].Up == Element.HeadphoneLevel, "the crossfader sits under the headphone level")
	expect(
		graph[Element.Hype].Right == MixPanelNames.channel(Deck.B, ChannelPart.Low),
		"the middle column continues into channel B"
	)
	local jogA = MixPanelNames.deck(Deck.A, DeckPart.Jog)
	expect(graph[jogA].Left == nil, "nothing is left of deck A's first row")
	expect(graph[jogA].Down ~= nil, "deck A goes top to bottom")
end)

print(`{passed} passed, {#failed} failed`)
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
