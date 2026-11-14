--!strict
-- Offline tests for the house Pane's maths (brief 61 items 177.2 and 179; components.md section 5 "Pane" and 1.5
-- "Scale"): the pure module studio/player/client/HudPaneRules.luau, which HudPane lays out by, on Kit.Display's spacing.
-- It fails when a Pane's height changes between its states (it must be the tallest state's, the spare room at the
-- bottom), when a gap of the Tall, Compact or Slot flow is dropped or doubled, when a nested Pane keeps padding of its own,
-- when the Compact profile stops matching components.md's 212 for a header, a PriceBlock and a two-slot stack, when a
-- Tall Pane isn't PaneWidth (StackWidth nested), when a panel lays out under PanelMinScale, or when a faded Pane's two
-- text layers stop cross-fading on a new state only (a tick or a result changes the front layer in place), clip a
-- focused button's outline (ButtonFocusGap and RingWidth past it, inside PanelPadding) or fade under the player's
-- reduce motion instead of cutting. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_pane.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local HudNames = require("../client/HudNames")
local HudPaneRules = require("../client/HudPaneRules")
local HudTypes = require("../client/HudTypes")
local KitArg = require("./kit_arg")

local Kit = KitArg.load(...)
local D = Kit.Display
local Layout = HudNames.PaneLayout

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local PADDED: HudTypes.PaneGaps = { sectionGap = D.SectionGap, blockGap = D.BlockGap, padding = D.PanelPadding }
local NESTED: HudTypes.PaneGaps = { sectionGap = D.SectionGap, blockGap = D.BlockGap, padding = 0 }

-- a text line's box on the grid (components.md "PriceBlock"): ceil(size x LineHeight / Unit) x Unit
local function lineBox(size: number): number
	return math.ceil(size * D.LineHeight / D.Unit) * D.Unit
end

-- the groups' heights from Kit: a PaneHeader is one ButtonHeight row, a PriceBlock its VALUE line, TightGap and its
-- META line, an ActionStack `slots` ButtonHeight rows RowGap apart
local HEADER = D.ButtonHeight
local PRICE = lineBox(D.ChipTextSize) + D.TightGap + lineBox(D.LabelTextSize)
local function stack(slots: number): number
	return slots * D.ButtonHeight + (slots - 1) * D.RowGap
end

-- the MOON item pane's states: rest, confirm, short, owned and worn share their parts; a result Notice and a gift list
-- change the preview's and the stack's room
local PREVIEW = 3 * D.StackWidth / 4
local STATES: { HudTypes.PaneParts } = {
	{ header = HEADER, preview = PREVIEW, price = PRICE, stack = stack(2) }, -- rest
	{ header = HEADER, preview = PREVIEW, price = PRICE, stack = stack(1) }, -- confirm: one pair row
	{ header = HEADER, preview = PREVIEW + D.BlockGap, price = PRICE, stack = stack(2) }, -- gift to: the list
	{ header = HEADER, preview = PREVIEW, price = 0, stack = stack(2) }, -- owned: no price
}

test("a Tall Pane is one height in every state, its tallest, so a state change never resizes it", function()
	local fixed = HudPaneRules.fixed(Layout.Tall, STATES, PADDED)
	local tallest = 0
	for i, parts in STATES do
		local h = HudPaneRules.height(Layout.Tall, parts, PADDED)
		assert(h <= fixed, "state " .. i .. " is taller than the Pane's one height")
		tallest = math.max(tallest, h)
	end
	eq(fixed, tallest, "the Pane's one height is its tallest state's")
	eq(
		HudPaneRules.fixed(Layout.Tall, { STATES[2], STATES[1] }, PADDED),
		HudPaneRules.fixed(Layout.Tall, { STATES[1], STATES[2] }, PADDED),
		"state order"
	)
end)

test("a Tall Pane flows header, SectionGap, preview, BlockGap, price, SectionGap, stack inside PanelPadding", function()
	local parts = STATES[1]
	local flow = parts.header + D.SectionGap + parts.preview + D.BlockGap + parts.price + D.SectionGap + parts.stack
	eq(HudPaneRules.height(Layout.Tall, parts, PADDED), flow + 2 * D.PanelPadding, "padded")
	eq(HudPaneRules.height(Layout.Tall, parts, NESTED), flow, "nested: no padding of its own")
end)

test("a Compact Pane is the header, SectionGap, then the taller of the preview and the stack column", function()
	local parts = STATES[1]
	local column = PRICE + D.SectionGap + stack(2)
	-- components.md: ButtonHeight + SectionGap plus the column (PriceBlock, SectionGap, a two-slot stack) is 212
	eq(HudPaneRules.height(Layout.Compact, parts, NESTED), HEADER + D.SectionGap + math.max(PREVIEW, column), "nested")
	local short = { header = HEADER, preview = 0, price = PRICE, stack = stack(2) }
	eq(HudPaneRules.height(Layout.Compact, short, NESTED), 212, "components.md's compact profile")
	local tallPreview = { header = HEADER, preview = column + D.Unit, price = PRICE, stack = stack(2) }
	eq(HudPaneRules.height(Layout.Compact, tallPreview, NESTED), HEADER + D.SectionGap + column + D.Unit, "preview")
	local fixed = HudPaneRules.fixed(Layout.Compact, STATES, PADDED)
	for i, s in STATES do
		assert(HudPaneRules.height(Layout.Compact, s, PADDED) <= fixed, "compact state " .. i .. " over its one height")
	end
end)

test("a Tall Pane's blocks stand top down, each its gap under the one above, inside the padding", function()
	local parts = STATES[1]
	local o = HudPaneRules.offsets(Layout.Tall, parts, PADDED)
	eq(o.header, D.PanelPadding, "header at the padding")
	eq(o.preview, o.header + parts.header + D.SectionGap, "preview SectionGap under the header")
	eq(o.price, o.preview + parts.preview + D.BlockGap, "price BlockGap under the preview")
	eq(o.stack, o.price + parts.price + D.SectionGap, "stack SectionGap under the price")
	local bottom = o.stack + parts.stack + D.PanelPadding
	eq(bottom, HudPaneRules.height(Layout.Tall, parts, PADDED), "the last block ends at the state's height")
end)

test("a Compact Pane's price stands beside the preview, the stack SectionGap under the price", function()
	local parts = STATES[1]
	local o = HudPaneRules.offsets(Layout.Compact, parts, NESTED)
	eq(o.header, 0, "nested: no padding")
	eq(o.preview, parts.header + D.SectionGap, "preview under the header")
	eq(o.price, o.preview, "price beside the preview")
	eq(o.stack, o.price + parts.price + D.SectionGap, "stack under the price")
end)

test("a plan is the one height and every state's tops in order; a state's spare room is at the bottom", function()
	local p = HudPaneRules.plan(Layout.Tall, STATES, PADDED)
	eq(p.height, HudPaneRules.fixed(Layout.Tall, STATES, PADDED), "the one height")
	eq(#p.offsets, #STATES, "a top set per state")
	for i, parts in STATES do
		local o = p.offsets[i]
		eq(o.stack, HudPaneRules.offsets(Layout.Tall, parts, PADDED).stack, "state " .. i .. " tops")
		assert(o.stack + parts.stack + D.PanelPadding <= p.height, "state " .. i .. " ends inside the one height")
		eq(o.header, D.PanelPadding, "state " .. i .. " flows from the top")
	end
end)

test("a Tall Pane is PaneWidth padded and StackWidth nested; a Compact one takes its parent's width", function()
	eq(HudPaneRules.width(Layout.Tall, PADDED, D.StackWidth), D.PaneWidth, "padded")
	eq(HudPaneRules.width(Layout.Tall, NESTED, D.StackWidth), D.StackWidth, "nested")
	eq(HudPaneRules.width(Layout.Compact, PADDED, D.StackWidth), nil, "compact")
end)

test(
	"a Slot Pane (the lift slot): header, SectionGap, preview, SectionGap, stack; no price; its screen's width",
	function()
		local rule, button = D.Hairline, D.ButtonHeight
		local parts = { header = HEADER, preview = rule, price = PRICE, stack = button }
		local h = HudPaneRules.height(Layout.Slot, parts, PADDED)
		eq(
			h,
			2 * D.PanelPadding + HEADER + D.SectionGap + rule + D.SectionGap + button,
			"its height: the price not counted"
		)
		local o = HudPaneRules.offsets(Layout.Slot, parts, PADDED)
		eq(o.header, D.PanelPadding, "header at the padding")
		eq(o.preview, o.header + HEADER + D.SectionGap, "preview SectionGap under the header")
		eq(o.stack, o.preview + rule + D.SectionGap, "stack SectionGap under the preview")
		eq(o.price, o.stack, "no price block: its top is the stack's")
		eq(o.stack + button + D.PanelPadding, h, "the stack ends at the height")
		eq(HudPaneRules.width(Layout.Slot, PADDED, D.StackWidth), nil, "its width is its screen's")
	end
)

test("a panel lays out at max(PanelMinScale, s): never under its reference size, larger with the HUD", function()
	eq(HudPaneRules.scale(D.MinScale, D.PanelMinScale), D.PanelMinScale, "a phone's small HUD scale")
	eq(HudPaneRules.scale(D.MaxScale, D.PanelMinScale), D.MaxScale, "a large screen")
end)

test(
	"a faded Pane's two layers: a new state cross-fades to the other layer; the same state changes in place",
	function()
		local time = D.InvertFade
		eq(HudPaneRules.layers, 2, "two text layers")
		local shown: HudTypes.PaneFade = { front = 1, key = nil }
		local s, seconds = HudPaneRules.fade(shown, "Boarding", false, time)
		eq(s.front, 1, "the words come: they stand in the front layer")
		eq(seconds, nil, "the words come: a cut (the panel's own fade shows them)")
		local tick, tickSeconds = HudPaneRules.fade(s, "Boarding", false, time)
		eq(tick.front, 1, "a tick or a result: the same layer")
		eq(tickSeconds, nil, "a tick or a result: a cut in place")
		local holding, crossSeconds = HudPaneRules.fade(s, "Holding", false, time)
		eq(holding.front, 2, "a new state: the other layer")
		eq(crossSeconds, time, "a new state: the cross-fade's time")
		eq(HudPaneRules.goal(2, holding.front), 0, "the new words' layer fades in")
		eq(HudPaneRules.goal(1, holding.front), 1, "the old words' layer fades out")
		local flying = HudPaneRules.fade(holding, "Flying", false, time)
		eq(flying.front, 1, "the next state: back to the first layer")
		local gone, goneSeconds = HudPaneRules.fade(flying, nil, false, time)
		eq(gone.front, flying.front, "the words go: the same layer")
		eq(goneSeconds, nil, "the words go: a cut")
	end
)

test("a faded Pane's layer holds a focused button's outline: the padding covers its gap and line", function()
	local reach = HudPaneRules.focusReach(D.ButtonFocusGap, D.RingWidth)
	eq(reach, D.ButtonFocusGap + D.RingWidth, "the outline reaches its gap and its line past the button")
	assert(HudPaneRules.clearsFocus(D.PanelPadding, D.ButtonFocusGap, D.RingWidth), "PanelPadding cuts a focus outline")
	assert(not HudPaneRules.clearsFocus(reach - 1, D.ButtonFocusGap, D.RingWidth), "a padding under the reach must cut")
	assert(not HudPaneRules.clearsFocus(0, D.ButtonFocusGap, D.RingWidth), "a layer as tight as its slots cuts it")
end)

test("a faded Pane under the player's reduce motion: a new state is a cut, not a fade", function()
	local s = { front = 1, key = "Flying" }
	local landed, seconds = HudPaneRules.fade(s, "Landed", true, D.InvertFade)
	eq(landed.front, 2, "the new words still take the other layer")
	eq(seconds, 0, "no fade")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_pane: " .. table.concat(failed, "; "))
end
