--!strict
-- Offline tests for the house SlotPill's one row (brief 61 items 173, 178 and 179.1; components.md section 5
-- "SlotPill"; the boards EmergencyAction and ShiftPill): the pure module studio/player/client/HudSlotPillRules.luau,
-- which HudSlotPill lays out by, on Kit.Display's sizes, with the words' widths from the HUD face's measured advances
-- (studio/player/tests/text_width.luau) and the actions' from ButtonRoles.width. It fails when a slot's height or its
-- actions' count, width or compactness drift, when a compact action's face stops being ButtonCompactHeight inside the
-- row's full ButtonHeight hit box, when the face stops sitting concentric in the round end, when a gap of the row
-- (SectionGap at the ends and between groups, RowGap between a label and its value and between two actions) changes,
-- when the Status box's reserved Tag row comes and goes with its tag, when a spec with too many actions, a tag off
-- Status or a confirm pair off Status or beside an action passes, when the confirm's halves stop being equal compact
-- Row Buttons keep first, or when the shape key changes on a ticking clock (the row would be built anew each tick, its
-- Button losing focus and a press) or holds on a new part kind, action count, icon, confirm pair or tag. Run from the
-- repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_slot_pill.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local ButtonRoles = require("../client/ButtonRoles")
local HudNames = require("../client/HudNames")
local HudSlotPillRules = require("../client/HudSlotPillRules")
local HudTypes = require("../client/HudTypes")
local KitArg = require("./kit_arg")
local TextWidth = require("./text_width")

local Kit = KitArg.load(...)
local D = Kit.Display
local Slot = HudNames.Slot
local Width = HudNames.Width
local Tier = HudNames.Tier
local Role = HudNames.Role
local SLOTS: { HudNames.Slot } = { Slot.Emergency, Slot.Status, Slot.Toast, Slot.Bar }
local COMPACT_SLOTS: { HudNames.Slot } = { Slot.Emergency, Slot.Status }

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

local SIZES: HudTypes.SlotSizes = {
	buttonHeight = D.ButtonHeight,
	compactHeight = D.ButtonCompactHeight,
	toastHeight = D.PillToastHeight,
	barHeight = D.SlotBarHeight,
	tagHeight = D.TagHeight,
	sectionGap = D.SectionGap,
	rowGap = D.RowGap,
}
local BUTTON: ButtonRoles.Sizes = {
	buttonHeight = D.ButtonHeight,
	compactHeight = D.ButtonCompactHeight,
	stackWidth = D.StackWidth,
	rowGap = D.RowGap,
	rowActionWidth = D.RowActionWidth,
	chipPaddingX = D.ChipPaddingX,
	panelWidth = ButtonRoles.panelContent(Kit.Lifts.Hud.Width, D.RingWidth, D.PanelPadding),
}

-- a tier's text size, px: Kit.Display's Tier<Name>Size names a <Size>TextSize
local function px(tier: HudNames.Tier): number
	return D[D["Tier" .. tier .. "Size"] .. "TextSize"]
end

-- words on a tier, their measured width
local function words(text: string, tier: HudNames.Tier): number
	return TextWidth.width(text, px(tier))
end

-- an action's hit box width: a Fit of its words at the Action tier, or the slot's fixed width
local function action(slot: HudNames.Slot, text: string): number
	return ButtonRoles.width(HudSlotPillRules.width(slot, false), BUTTON, words(text, Tier.Action))
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %.4f, got %.4f", what, expected, actual), 2)
	end
end

test("each slot's height, most actions, their width and compactness", function()
	eq(HudSlotPillRules.height(Slot.Emergency, SIZES), D.ButtonHeight, "Emergency")
	eq(HudSlotPillRules.height(Slot.Status, SIZES), D.ButtonHeight, "Status")
	eq(HudSlotPillRules.height(Slot.Toast, SIZES), D.PillToastHeight, "Toast")
	eq(HudSlotPillRules.height(Slot.Bar, SIZES), D.SlotBarHeight, "Bar")
	local most: { [HudNames.Slot]: number } =
		{ [Slot.Emergency] = 1, [Slot.Status] = 1, [Slot.Toast] = 0, [Slot.Bar] = 2 }
	for _, slot: HudNames.Slot in SLOTS do
		eq(HudSlotPillRules.most(slot), most[slot], slot .. " most actions")
		eq(HudSlotPillRules.compact(slot), slot == Slot.Emergency or slot == Slot.Status, slot .. " compact")
		eq(HudSlotPillRules.width(slot, false), if slot == Slot.Bar then Width.Row else Width.Fit, slot .. " width")
		eq(HudSlotPillRules.width(slot, true), Width.Row, slot .. " a confirm pair's halves")
	end
end)

test(
	"a compact action is a ButtonCompactHeight face in the row's full ButtonHeight hit box, nested concentric",
	function()
		for _, slot: HudNames.Slot in COMPACT_SLOTS do
			local r = HudSlotPillRules.row(slot, { words("GO", Tier.Heading) }, { action(slot, "GO") }, SIZES)
			eq(r.face, D.ButtonCompactHeight, slot .. " face")
			eq(r.face, ButtonRoles.faceHeight(BUTTON, true), slot .. " HudButton's compact face")
			eq(r.height, D.ButtonHeight, slot .. " the hit box is the row's full height")
			eq(r.nest, (D.ButtonHeight - D.ButtonCompactHeight) / 2, slot .. " nest")
			eq(r.padRight, r.nest, slot .. " the face's clear room in the round end")
		end
		local bar = HudSlotPillRules.row(Slot.Bar, {}, { action(Slot.Bar, "NO") }, SIZES)
		eq(bar.face, D.ButtonHeight, "a Bar's Row Buttons are full height")
		eq(bar.nest, D.TrackPadding, "the Bar's nest is SlotBarHeight's TrackPadding")
	end
)

test("Emergency: SectionGap, the word, RowGap, the clock, SectionGap, the compact action, its nest", function()
	local word, clock = words("YOU'RE UP", Tier.Heading), words("0:41", Tier.Value)
	local take = action(Slot.Emergency, "TAKE THE DECKS")
	local r = HudSlotPillRules.row(Slot.Emergency, { word, clock }, { take }, SIZES)
	local nest = (D.ButtonHeight - D.ButtonCompactHeight) / 2
	near(r.width, D.SectionGap + word + D.RowGap + clock + D.SectionGap + take + nest, "width")
	eq(r.padLeft, D.SectionGap, "before the words")
	eq(r.wordGap, D.RowGap, "a label to its value")
	eq(r.groupGap, D.SectionGap, "the words to the action")
	eq(r.box, D.ButtonHeight, "no Tag row off Status")
end)

test("Status: ON SHIFT (Meta), the role, CLOCK OUT; its Tag row reserved whether or not a goal shows", function()
	local label, role = words("ON SHIFT", Tier.Meta), words("PASS", Tier.Heading)
	local out = action(Slot.Status, "CLOCK OUT")
	local r = HudSlotPillRules.row(Slot.Status, { label, role }, { out }, SIZES)
	local nest = (D.ButtonHeight - D.ButtonCompactHeight) / 2
	near(r.width, D.SectionGap + label + D.RowGap + role + D.SectionGap + out + nest, "width")
	eq(r.height, D.ButtonHeight, "the pill")
	eq(r.box, D.ButtonHeight + D.RowGap + D.TagHeight, "the pill and its reserved Tag row")
	local bare = HudSlotPillRules.row(Slot.Status, { label, role }, {}, SIZES)
	eq(bare.box, r.box, "the box is one height with or without a tag or action")
	local ok = HudSlotPillRules.check(Slot.Status, { words = {}, tag = "CALL 8 PLATES" })
	eq(ok, true, "a tag on Status")
end)

test("an action alone sits in its nest at both ends; words alone end SectionGap after them", function()
	local rejoin = action(Slot.Emergency, "REJOIN DJ LINE")
	local alone = HudSlotPillRules.row(Slot.Emergency, {}, { rejoin }, SIZES)
	local nest = (D.ButtonHeight - D.ButtonCompactHeight) / 2
	near(alone.width, nest + rejoin + nest, "action only")
	local word = words("SKIPPED", Tier.Heading)
	local quiet = HudSlotPillRules.row(Slot.Emergency, { word }, {}, SIZES)
	near(quiet.width, D.SectionGap + word + D.SectionGap, "words only")
end)

test("Toast: PillToastHeight, no action, its words SectionGap from each end", function()
	local glyph, word = D.IconSmall, words("BOUGHT", Tier.Heading)
	local r = HudSlotPillRules.row(Slot.Toast, { glyph, word }, {}, SIZES)
	eq(r.height, D.PillToastHeight, "height")
	near(r.width, D.SectionGap + glyph + D.RowGap + word + D.SectionGap, "width")
end)

test("Bar: the words, SectionGap, two Row Buttons RowGap apart (keep first), its nest", function()
	local ask = words("SKIP DJ?", Tier.Heading)
	local no, yes = action(Slot.Bar, "NO"), action(Slot.Bar, "YES")
	eq(no, D.RowActionWidth, "a Row Button")
	local r = HudSlotPillRules.row(Slot.Bar, { ask }, { no, yes }, SIZES)
	near(r.width, D.SectionGap + ask + D.SectionGap + no + D.RowGap + yes + D.TrackPadding, "width")
	eq(r.height, D.SlotBarHeight, "height")
end)

test("a spec with more actions than its slot holds, or a tag off Status, is refused", function()
	local function button(): HudTypes.ButtonSpec
		return { role = Role.Secondary, text = "GO", onActivated = function() end }
	end
	for _, slot: HudNames.Slot in SLOTS do
		local most = HudSlotPillRules.most(slot)
		local fits: { HudTypes.ButtonSpec } = {}
		for _ = 1, most do
			table.insert(fits, button())
		end
		eq((HudSlotPillRules.check(slot, { words = {}, actions = fits })), true, slot .. " at its most")
		table.insert(fits, button())
		local ok, reason = HudSlotPillRules.check(slot, { words = {}, actions = fits })
		eq(ok, false, slot .. " one over")
		assert(reason ~= nil, slot .. " names its reason")
		if slot ~= Slot.Status then
			eq((HudSlotPillRules.check(slot, { words = {}, tag = "GOAL" })), false, slot .. " a tag")
		end
	end
end)

local function button(text: string, role: HudNames.Role): HudTypes.ButtonSpec
	return { role = role, text = text, onActivated = function() end }
end

-- the call-up pill at a clock reading
local function callUp(clock: string, state: HudNames.ButtonState?): HudTypes.SlotPillSpec
	local take = button("TAKE THE DECKS", Role.Primary)
	take.state = state
	return {
		words = { { kind = "Heading", text = "YOU'RE UP" }, { kind = "Value", text = clock } },
		actions = { take },
		seconds = 45,
	}
end

test("a ticking clock, new words or a button's state keep the row's shape, so its Button stays the same", function()
	local first = HudSlotPillRules.shape(Slot.Emergency, callUp("0:41"))
	assert(first ~= nil, "a spec has a shape")
	eq(HudSlotPillRules.shape(Slot.Emergency, callUp("0:40")), first, "the clock ticks")
	eq(HudSlotPillRules.shape(Slot.Emergency, callUp("0:39", HudNames.ButtonState.Pending)), first, "a press pends")
	local reworded = callUp("0:38")
	reworded.words[1] = { kind = "Heading", text = "LAST CALL" }
	eq(HudSlotPillRules.shape(Slot.Emergency, reworded), first, "new words of the same kind")
	eq(HudSlotPillRules.shape(Slot.Emergency, nil), nil, "no spec, no row")
end)

test("a new part kind, action count, icon, confirm pair or tag is a new shape, so the row is built anew", function()
	local base = callUp("0:41")
	local first = HudSlotPillRules.shape(Slot.Status, base)
	local amount = callUp("0:41")
	amount.words[2] = { kind = "Amount", amount = { currency = HudNames.Currency.Moon, value = 12, tier = Tier.Value } }
	local bare = callUp("0:41")
	bare.actions = {}
	local glyph = callUp("0:41")
	glyph.icon = "Check"
	local tagged = callUp("0:41")
	tagged.tag = "CALL 8 PLATES"
	local pair = callUp("0:41")
	pair.actions = nil
	pair.confirm = { keep = button("STAY", Role.Secondary), commit = button("CLOCK OUT", Role.Danger) }
	local changed: { [string]: HudTypes.SlotPillSpec } =
		{ amount = amount, bare = bare, glyph = glyph, tagged = tagged, pair = pair }
	for what: string, spec: HudTypes.SlotPillSpec in changed do
		assert(HudSlotPillRules.shape(Slot.Status, spec) ~= first, what .. " keeps the old shape")
	end
end)

test("Status takes one confirm pair in its action's place: two compact Row halves, keep first, RowGap apart", function()
	local stay, out = button("STAY", Role.Secondary), button("CLOCK OUT", Role.Danger)
	local spec: HudTypes.SlotPillSpec = {
		words = { { kind = "Heading", text = "CLOCK OUT?" } },
		confirm = { keep = stay, commit = out },
	}
	eq((HudSlotPillRules.check(Slot.Status, spec)), true, "a confirm on Status")
	local drawn = HudSlotPillRules.actions(spec)
	eq(#drawn, 2, "two halves")
	eq(drawn[1], stay, "the keep first")
	eq(drawn[2], out, "the commit second")
	local half = ButtonRoles.width(HudSlotPillRules.width(Slot.Status, true), BUTTON, words("CLOCK OUT", Tier.Action))
	eq(half, D.RowActionWidth, "equal halves")
	local ask = words("CLOCK OUT?", Tier.Heading)
	local r = HudSlotPillRules.row(Slot.Status, { ask }, { half, half }, SIZES)
	near(r.width, D.SectionGap + ask + D.SectionGap + half + D.RowGap + half + r.nest, "width")
	eq(r.face, D.ButtonCompactHeight, "compact halves")
	local beside = table.clone(spec)
	beside.actions = { button("GO", Role.Primary) }
	eq((HudSlotPillRules.check(Slot.Status, beside)), false, "a confirm never stands beside an action")
	for _, slot: HudNames.Slot in { Slot.Emergency, Slot.Toast, Slot.Bar } do
		eq((HudSlotPillRules.check(slot, spec)), false, slot .. " takes no confirm pair")
	end
end)

test("screen actions fill their end from top to bottom", function()
	local screen = table.clone(SIZES)
	screen.buttonHeight, screen.compactHeight, screen.barHeight = D.ScreenTarget, D.ScreenTarget, D.ScreenTarget
	for _, slot: HudNames.Slot in { Slot.Status, Slot.Emergency, Slot.Bar } do
		local row = HudSlotPillRules.row(slot, { D.ScreenName }, { D.ScreenTarget }, screen)
		eq(row.padRight, 0, slot .. " flush edge")
		eq(row.face, row.height, slot .. " full height")
		local empty = HudSlotPillRules.row(slot, {}, {}, screen)
		eq(row.box, empty.box, slot .. " stable box")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_slot_pill: " .. table.concat(failed, "; "))
end
