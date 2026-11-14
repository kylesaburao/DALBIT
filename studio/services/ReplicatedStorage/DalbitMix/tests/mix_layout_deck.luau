--!strict
-- Offline test of a deck's face and TOOLS page (DalbitMix/MixLayoutDeck.luau through MixPanelLayout; brief 61 items 213 to 216
-- and 222 to 226) on Kit's own Kit.Display: every state the boards draw (the face, each deck's page, both pages open, a
-- touch, mouse and gamepad panel) across the size matrix, proving 44 px targets, 8 px spacing, no overlap, every label whole
-- with its padding, and a screen, jog and tempo fader that do not move when the page opens. Each test names the failure it
-- catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_layout_deck.luau kit studio/npc/tests/kit.luau
local Kit = require("../../../../player/tests/kit_arg").load(...)
local MixConfig = require("../MixConfig")
local MixLayoutDeck = require("../MixLayoutDeck")
local MixNames = require("../MixNames")
local MixPanelLayout = require("../MixPanelLayout")
local MixPanelNames = require("../MixPanelNames")
local MixPanelText = require("../../../../player/client/MixPanelText")

local DeckPart, Tab, Mode, InputKind, Kind =
	MixPanelNames.DeckPart, MixPanelNames.Tab, MixPanelNames.Mode, MixPanelNames.InputKind, MixPanelNames.Kind
local Deck = MixNames.Deck
local DISPLAY = Kit.Display
local EPS = 1e-6
local TARGET = MixConfig.Input.TouchTarget

type Result = MixPanelLayout.Result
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

-- the size matrix of brief 61's DJ panel: the lowest tabs, the full sizes, the tablet, the phone and the compact phone
local CASES: { Case } = {
	{ name = "1280x600", w = 1280, h = 600, kind = InputKind.Mouse },
	{ name = "1366x768", w = 1366, h = 768, kind = InputKind.Mouse },
	{ name = "1920x1080", w = 1920, h = 1080, kind = InputKind.Mouse },
	{ name = "1920x1080 pad", w = 1920, h = 1080, kind = InputKind.Gamepad },
	{ name = "1024x768", w = 1024, h = 768, kind = InputKind.Touch },
	{ name = "844x390", w = 844, h = 390, kind = InputKind.Touch },
	{ name = "667x375", w = 667, h = 375, kind = InputKind.Touch },
}
local TABS = { Tab.DeckA, Tab.Mixer, Tab.DeckB }

local function layout(case: Case, tab: string, tools: { [string]: boolean }): Result
	return MixPanelLayout.compute({
		viewport = { w = case.w, h = case.h },
		kind = case.kind,
		display = DISPLAY,
		open = true,
		tab = tab,
		moreOpen = false,
		tools = tools,
		measure = MixPanelText.rowWidth,
	})
end

local PAGES: { { name: string, tools: { [string]: boolean } } } = {
	{ name = "face", tools = {} },
	{ name = "page A", tools = { [Deck.A] = true } },
	{ name = "page B", tools = { [Deck.B] = true } },
	{ name = "both pages", tools = { [Deck.A] = true, [Deck.B] = true } },
}

local function eachState(fn: (string, Result, { [string]: boolean }) -> ())
	for _, case in CASES do
		for _, page in PAGES do
			local probe = layout(case, Tab.DeckA, page.tools)
			local tabs: { string } = if probe.mode == Mode.Tabs then TABS else { Tab.DeckA }
			for _, tab in tabs do
				fn(`{case.name} {page.name} {tab}`, layout(case, tab, page.tools), page.tools)
			end
		end
	end
end

local function part(result: Result, id: string, name: string): MixPanelLayout.Entry?
	return result.elements[MixPanelNames.deck(id, name)]
end

local function deckControls(result: Result): { string }
	local out: { string } = {}
	for _, id in Deck.Ids do
		for _, name in result.order do
			local entry = result.elements[name]
			if entry.interactive and string.sub(name, 1, #MixPanelNames.deck(id, "")) == MixPanelNames.deck(id, "") then
				table.insert(out, name)
			end
		end
	end
	return out
end

test("fit: widths keep their least, share the room equally, and shrink toward the floor when over-full", function()
	local roomy = MixLayoutDeck.fit({ 44, 60, 44 }, 200, 8, 44)
	expect(math.abs(roomy[1] + roomy[2] + roomy[3] + 16 - 200) < EPS, "the room is not filled")
	expect(math.abs((roomy[2] - roomy[1]) - 16) < EPS, "the room was not shared equally")
	local tight = MixLayoutDeck.fit({ 44, 80 }, 100, 8, 44)
	expect(
		math.abs(tight[1] + tight[2] + 8 - 100) < EPS and tight[1] >= 44 - EPS,
		"an over-full row did not shrink to fit"
	)
	expect(tight[1] == 44, "a width at the floor shrank")
end)

test("page: the page's controls replace the face's, and each deck flips alone", function()
	eachState(function(label, result, tools)
		for _, id in Deck.Ids do
			if part(result, id, DeckPart.Jog) == nil then
				continue
			end
			local open = tools[id] == true
			local compact = result.mode == Mode.Tabs
			for _, name in
				{
					DeckPart.JumpBack,
					DeckPart.Size,
					DeckPart.JumpFwd,
					DeckPart.Halve,
					DeckPart.Double,
					DeckPart.BrakeLength,
					DeckPart.Key,
					DeckPart.Quantize,
				}
			do
				expect(
					(part(result, id, name) ~= nil) == open,
					`{label}: {id} {name} {if open then "is missing" else "shows on the face"}`
				)
			end
			expect((part(result, id, DeckPart.Loop) ~= nil) == not open, `{label}: {id} LOOP is not on the face alone`)
			for _, pad in MixPanelNames.PadParts do
				expect((part(result, id, pad) ~= nil) == not open, `{label}: {id} {pad} is not on the face alone`)
			end
			expect(
				(part(result, id, DeckPart.Tools) ~= nil) == (compact or not open),
				`{label}: {id} TOOLS is not in the hot cue row or the header alone`
			)
			expect(
				(part(result, id, DeckPart.Back) ~= nil) == (open and not compact),
				`{label}: {id} BACK is not where LOAD was on the full panel alone`
			)
			expect((part(result, id, DeckPart.Load) ~= nil) == not open, `{label}: {id} LOAD is not on the face alone`)
		end
	end)
end)

test(
	"toggle: the tabs header's TOOLS reads BACK while the page is open, in a ringed target as wide either way",
	function()
		for _, case in CASES do
			local face = layout(case, Tab.DeckA, {})
			if face.mode ~= Mode.Tabs then
				continue
			end
			local page = layout(case, Tab.DeckA, { [Deck.A] = true })
			local closed, open = part(face, Deck.A, DeckPart.Tools), part(page, Deck.A, DeckPart.Tools)
			expect(closed ~= nil and open ~= nil, `{case.name}: no TOOLS toggle`)
			local a, b = closed :: MixPanelLayout.Entry, open :: MixPanelLayout.Entry
			expect(
				a.text == MixPanelNames.Text[DeckPart.Tools] and b.text == MixPanelNames.Text[DeckPart.Back],
				`{case.name}: its words`
			)
			expect(
				math.abs(a.rect.w - b.rect.w) < EPS and a.rect.h >= TARGET - EPS,
				`{case.name}: its size changed or is under a target`
			)
		end
	end
)

test(
	"targets: every deck control is at least 44 px each way, 8 px from its neighbour and overlaps none, in every state",
	function()
		eachState(function(label, result)
			local names = deckControls(result)
			local scale = result.scale
			for index, first in names do
				local a = result.elements[first].rect
				expect(
					a.w >= TARGET - EPS and a.h >= TARGET - EPS
						or result.elements[first].kind == Kind.Fader
						or result.elements[first].kind == Kind.Jog,
					`{label}: {first} is under a target`
				)
				for other = index + 1, #names do
					local b = result.elements[names[other]].rect
					local gapX = math.max(b.x - (a.x + a.w), a.x - (b.x + b.w))
					local gapY = math.max(b.y - (a.y + a.h), a.y - (b.y + b.h))
					expect(
						math.max(gapX, gapY) >= DISPLAY.TargetSpacing * scale - 1e-3,
						`{label}: {first} is under TargetSpacing from {names[other]}`
					)
				end
			end
		end)
	end
)

test("labels: every word shows whole with a RowGap of padding either side, a hint over a value too", function()
	eachState(function(label, result)
		local scale = result.scale
		for _, name in deckControls(result) do
			local entry = result.elements[name]
			if entry.kind ~= Kind.Button or entry.text == nil or entry.role == MixPanelNames.Role.Pad then
				continue
			end
			local tone = if entry.hint ~= nil then DISPLAY.ChipTextSize else DISPLAY.LabelTextSize
			local need = MixPanelText.rowWidth(entry.text, tone)
			if entry.hint ~= nil then
				need = math.max(need, MixPanelText.rowWidth(entry.hint, DISPLAY.LabelTextSize))
			end
			expect(
				entry.rect.w / scale + 1e-3 >= need + 2 * DISPLAY.RowGap
					or entry.rect.w / scale + 1e-3 >= TARGET and need + 2 * DISPLAY.RowGap <= TARGET,
				`{label}: {name} cuts its words ({entry.text})`
			)
		end
	end)
end)

test(
	"still: the screen, jog and tempo fader do not move when the page opens, and the jog stays JogSize on the full panel",
	function()
		for _, case in CASES do
			for _, tab in TABS do
				local face, page = layout(case, tab, {}), layout(case, tab, { [Deck.A] = true, [Deck.B] = true })
				for _, id in Deck.Ids do
					for _, name in
						{ DeckPart.Screen, DeckPart.Jog, DeckPart.TempoFader, DeckPart.TempoFineDown, DeckPart.Overview }
					do
						local a, b = part(face, id, name), part(page, id, name)
						expect((a == nil) == (b == nil), `{case.name} {tab}: {id} {name} came or went`)
						if a ~= nil and b ~= nil then
							expect(
								math.abs(a.rect.x - b.rect.x) < EPS
									and math.abs(a.rect.y - b.rect.y) < EPS
									and math.abs(a.rect.w - b.rect.w) < EPS
									and math.abs(a.rect.h - b.rect.h) < EPS,
								`{case.name} {tab}: {id} {name} moved`
							)
						end
					end
					local jog = part(page, id, DeckPart.Jog)
					if jog ~= nil and page.mode == Mode.Full then
						expect(
							math.abs(jog.rect.w / page.scale - DISPLAY.JogSize) < 1e-3,
							`{case.name}: the jog is not JogSize`
						)
					end
					local cue, cuePage = part(face, id, DeckPart.Cue), part(page, id, DeckPart.Cue)
					if cue ~= nil and cuePage ~= nil and face.mode == Mode.Full then
						expect(
							math.abs(cue.rect.y - cuePage.rect.y) < EPS and math.abs(cue.rect.x - cuePage.rect.x) < EPS,
							`{case.name}: CUE moved`
						)
					end
				end
			end
		end
	end
)

test("page row: the full panel's five slots fill the deck column edge to edge, 8 px apart", function()
	local case = CASES[2]
	local page = layout(case, Tab.DeckA, { [Deck.A] = true })
	local screen = part(page, Deck.A, DeckPart.Screen)
	expect(screen ~= nil, "no screen")
	local first, last = part(page, Deck.A, DeckPart.JumpBack), part(page, Deck.A, DeckPart.Double)
	local s = screen :: MixPanelLayout.Entry
	expect(
		first ~= nil
			and last ~= nil
			and math.abs(first.rect.x - s.rect.x) < EPS
			and math.abs(last.rect.x + last.rect.w - (s.rect.x + s.rect.w)) < 1e-3,
		"the row does not fill the column"
	)
end)

print(`{passed} passed, {#failed} failed`)
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, ", "))
end
