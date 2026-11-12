--!strict
-- Offline identity test of the hall player DJ panel's layout facade (DalbitMix/MixPanelLayout.luau over the MixLayout*
-- siblings) against its one-file reference (tests/fixtures/mix_panel_layout_presplit.luau), on Kit's own Kit.Display. It
-- lays the panel out with both over the screen-size matrix (docs/ops/ui-loop.md metric 1), the layout tests' sizes and
-- the mode and phone boundaries, with a mouse, touch and a gamepad, every tab, the MORE menu, the guest picker and each
-- LOAD list, with and without the rail and the safe insets, and compares every output exactly: each entry's every field,
-- the order, the colours, the mode, scale and tab, and the panel being its element's own rect. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_split.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau in studio/player/tests). It prints one
-- line per test and the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixPanelConfig = require("../MixPanelConfig")
local MixPanelFit = require("../MixPanelFit")
local MixPanelLayout = require("../MixPanelLayout")
local MixPanelNames = require("../MixPanelNames")
local Reference = require("./fixtures/mix_panel_layout_presplit")

local Element, Tab, InputKind = MixPanelNames.Element, MixPanelNames.Tab, MixPanelNames.InputKind
local Deck = MixNames.Deck
local DISPLAY = Kit.Display
local MODULE_PREFIX = "MixPanelLayout:" -- where both modules' error messages start, past the position prefix

type Result = MixPanelLayout.Result
type Entry = MixPanelLayout.Entry
type Input = MixPanelLayout.Input
type Rect = MixPanelLayout.Rect
type Rgb = MixPanelLayout.Rgb
type Size = { w: number, h: number }
type Options = { moreOpen: boolean, pickerOpen: boolean, listDeck: string? }
type Fit = { rail: number?, safe: MixPanelFit.Safe? }

local passed, failed = 0, {}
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

-- The sizes: the ui-loop matrix, the layout tests' and dj_panel_clear's sizes, and both sides of each boundary the
-- layout decides by (the full mode's width and height, the phone rule's width) and the extremes.
local function sizes(): { Size }
	local fullW = Reference.fullMinWidth(DISPLAY, nil)
	local phoneW = MixPanelConfig.Tabs.Width + DISPLAY.ScreenMargin + MixPanelFit.clear(DISPLAY, nil)
	local tabsH = MixConfig.Input.TabsBelowHeight
	local list: { Size } = {
		{ w = 1920, h = 1080 },
		{ w = 1366, h = 768 },
		{ w = 1280, h = 720 },
		{ w = 1280, h = 640 },
		{ w = 1280, h = 600 },
		{ w = 1199, h = 900 },
		{ w = 1024, h = 768 },
		{ w = 844, h = 390 },
		{ w = 667, h = 375 },
		{ w = 1366, h = 1024 },
		{ w = 1510, h = 855 },
		{ w = 1000, h = 585 },
		{ w = fullW, h = tabsH },
		{ w = fullW - 1, h = tabsH },
		{ w = fullW, h = tabsH - 1 },
		{ w = phoneW, h = 600 },
		{ w = phoneW - 1, h = 600 },
		{ w = 320, h = 240 },
		{ w = 3840, h = 2160 },
	}
	return list
end

local KINDS = { InputKind.Mouse, InputKind.Touch, InputKind.Gamepad }
local TABS = { Tab.DeckA, Tab.Mixer, Tab.DeckB }

local function optionsList(): { Options }
	local list: { Options } = {}
	for _, more in { false, true } do
		for _, picker in { false, true } do
			for _, deck in { "", Deck.A, Deck.B } do
				table.insert(
					list,
					{ moreOpen = more, pickerOpen = picker, listDeck = if deck == "" then nil else deck }
				)
			end
		end
	end
	return list
end

-- No rail and no insets; a rail one disc wide and one two discs wide; insets wider than the margin and narrower.
local function fits(): { Fit }
	local margin, disc, gap = DISPLAY.ScreenMargin, DISPLAY.ButtonSize, DISPLAY.ButtonGap
	local wide: MixPanelFit.Safe = { left = 3 * margin, right = 3 * margin, bottom = 2 * margin }
	local narrow: MixPanelFit.Safe = { left = 0, right = 2 * margin, bottom = 0 }
	return {
		{ rail = nil, safe = nil },
		{ rail = margin + disc, safe = nil },
		{ rail = margin + 2 * disc + gap, safe = nil },
		{ rail = nil, safe = wide },
		{ rail = 2 * margin + disc, safe = wide },
		{ rail = margin + 2 * disc + gap, safe = narrow },
	}
end

local function same<T>(what: string, a: T, b: T)
	if a ~= b then
		error(`{what}: facade {tostring(a)}, reference {tostring(b)}`, 0)
	end
end

local function sameRect(what: string, a: Rect, b: Rect)
	same(what .. ".x", a.x, b.x)
	same(what .. ".y", a.y, b.y)
	same(what .. ".w", a.w, b.w)
	same(what .. ".h", a.h, b.h)
end

local function sameRgb(what: string, a: Rgb, b: Rgb)
	same(what .. ".r", a.r, b.r)
	same(what .. ".g", a.g, b.g)
	same(what .. ".b", a.b, b.b)
end

local function sameEntry(what: string, a: Entry, b: Entry)
	sameRect(what .. ".rect", a.rect, b.rect)
	same(what .. ".kind", a.kind, b.kind)
	same(what .. ".role", a.role, b.role)
	same(what .. ".interactive", a.interactive, b.interactive)
	same(what .. ".parent", a.parent, b.parent)
	same(what .. ".text", a.text, b.text)
	same(what .. ".textSize", a.textSize, b.textSize)
	same(what .. ".cells", a.cells, b.cells)
end

local function sameResult(label: string, a: Result, b: Result)
	same(label .. " open", a.open, b.open)
	same(label .. " mode", a.mode, b.mode)
	same(label .. " scale", a.scale, b.scale)
	same(label .. " tab", a.tab, b.tab)
	sameRect(label .. " panel", a.panel, b.panel)
	same(label .. " order length", #a.order, #b.order)
	for i, name in b.order do
		same(`{label} order[{i}]`, a.order[i], name)
	end
	for name, entry in b.elements do
		local mine = a.elements[name]
		if mine == nil then
			error(`{label}: the facade has no {name}`, 0)
		end
		sameEntry(`{label} {name}`, mine, entry)
	end
	for name in a.elements do
		if b.elements[name] == nil then
			error(`{label}: the facade adds {name}`, 0)
		end
	end
	sameRgb(label .. " colors.Low", a.colors.Low, b.colors.Low)
	sameRgb(label .. " colors.Mid", a.colors.Mid, b.colors.Mid)
	same(label .. " colors.High", a.colors.High, b.colors.High)
	local panel = a.elements[Element.Panel]
	same(label .. " panel is its element's rect", panel ~= nil and a.panel == panel.rect, b.open)
end

local function input(size: Size, kind: string, tab: string, o: Options, fit: Fit, open: boolean): Input
	return {
		viewport = { w = size.w, h = size.h },
		kind = kind,
		display = DISPLAY,
		open = open,
		tab = tab,
		moreOpen = o.moreOpen,
		listDeck = o.listDeck,
		pickerOpen = o.pickerOpen,
		rail = fit.rail,
		safe = fit.safe,
	}
end

local function label(size: Size, kind: string, tab: string, o: Options, fit: Fit): string
	return string.format(
		"%dx%d %s %s more=%s picker=%s list=%s rail=%s safe=%s",
		size.w,
		size.h,
		kind,
		tab,
		tostring(o.moreOpen),
		tostring(o.pickerOpen),
		tostring(o.listDeck),
		tostring(fit.rail),
		if fit.safe ~= nil then `{fit.safe.left},{fit.safe.right},{fit.safe.bottom}` else "nil"
	)
end

test("identity: every open layout matches the one-file reference exactly", function()
	local count = 0
	for _, size in sizes() do
		for _, kind in KINDS do
			for _, tab in TABS do
				for _, o in optionsList() do
					for _, fit in fits() do
						local given = input(size, kind, tab, o, fit, true)
						sameResult(
							label(size, kind, tab, o, fit),
							MixPanelLayout.compute(given),
							Reference.compute(given)
						)
						count += 1
					end
				end
			end
		end
	end
	print(`      {count} open layouts compared`)
end)

test("identity: a closed panel matches the reference", function()
	local o: Options = { moreOpen = false, pickerOpen = false, listDeck = nil }
	for _, size in sizes() do
		for _, fit in fits() do
			local given = input(size, InputKind.Mouse, Tab.DeckA, o, fit, false)
			sameResult(
				label(size, InputKind.Mouse, Tab.DeckA, o, fit),
				MixPanelLayout.compute(given),
				Reference.compute(given)
			)
		end
	end
end)

test("identity: fullMinWidth matches the reference with and without a rail", function()
	for _, fit in fits() do
		same(
			`fullMinWidth rail={fit.rail}`,
			MixPanelLayout.fullMinWidth(DISPLAY, fit.rail),
			Reference.fullMinWidth(DISPLAY, fit.rail)
		)
	end
end)

-- The message past the position prefix, which names the caller's own line.
local function message(fn: () -> ()): string
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		error("no error raised", 0)
	end
	local text = tostring(err)
	local at = string.find(text, MODULE_PREFIX, 1, true)
	return if at ~= nil then string.sub(text, at) else text
end

test("identity: each invalid input raises the reference's error", function()
	local o: Options = { moreOpen = false, pickerOpen = false, listDeck = nil }
	local fit: Fit = { rail = nil, safe = nil }
	local bad: { Input } = {
		input({ w = 1920, h = 1080 }, "Keyboard", Tab.DeckA, o, fit, true),
		input({ w = 1920, h = 1080 }, InputKind.Mouse, "Booth", o, fit, true),
		input({ w = 0, h = 1080 }, InputKind.Mouse, Tab.DeckA, o, fit, true),
	}
	for _, given in bad do
		same(
			"error",
			message(function()
				MixPanelLayout.compute(given)
			end),
			message(function()
				Reference.compute(given)
			end)
		)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_panel_split: " .. table.concat(failed, "; "))
end
