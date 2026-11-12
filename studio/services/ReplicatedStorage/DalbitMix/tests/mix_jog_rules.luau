--!strict
-- Offline test of the DJ panel jog's marks (DalbitMix/MixJogRules.luau) on Kit's own Kit.Display: the ticked band, the
-- centre lines, the - and + labels, the centre display, the cue and position notches, the held side, the empty and
-- unavailable looks and the pad's half focus stops (brief 61 item 156; the Main and States boards in
-- docs/detail-notes/61/dj-ui/). Each test names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_jog_rules.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau in studio/player/tests). It prints one
-- line per test and the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local MixJogRules = require("../MixJogRules")
local MixNames = require("../MixNames")
local MixPanelConfig = require("../MixPanelConfig")
local MixPanelNames = require("../MixPanelNames")

local D = Kit.Display
local LOOK: MixJogRules.Look = D
local Side = MixJogRules.Side
local Deck = MixNames.Deck
local MIDDLE_DOT = "\u{00B7}"
-- the jog sizes MixPanelLayout gives at scale 1: the full panel's (the Main board's), the Tablet's and PhoneCompact's
local SIZES = { D.JogSize, MixPanelConfig.Tabs.Tablet.Jog, MixPanelConfig.Tabs.Compact.Jog }

local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

-- the Main board's deck A (2:14 long, at 1:58, its cue at 0:16), with a test's own values over it
type Over = { position: number?, cue: number?, nudge: number?, loaded: boolean?, owned: boolean? }
local function input(over: Over?): MixJogRules.Input
	local o: Over = over or {}
	return {
		deck = Deck.A,
		owned = if o.owned ~= nil then o.owned else true,
		loaded = if o.loaded ~= nil then o.loaded else true,
		position = o.position or 118,
		duration = 134,
		cue = o.cue or 16,
		nudge = o.nudge or 0,
	}
end

local function inside(m: MixJogRules.Mark, size: number, what: string)
	expect(m.w > 0 and m.h > 0, `{what} has no size at {size}`)
	expect(m.x >= 0 and m.x <= size and m.y >= 0 and m.y <= size, `{what} sits outside the {size} px jog`)
end

test("the band has a tick every Kit.Display.JogTickDegrees, all round once", function()
	local angles = MixJogRules.tickAngles(LOOK)
	expect(#angles == math.round(360 / D.JogTickDegrees), `{#angles} ticks, not one per {D.JogTickDegrees} degrees`)
	for i, a in angles do
		expect(near(a, (i - 1) * D.JogTickDegrees), `tick {i} is at {a} degrees`)
	end
	-- failure caught: a plain empty circle, or ticks at another spacing than the board's
end)

test("the position notch turns once per Kit.Display.JogTurnSeconds of play time", function()
	local turn = D.JogTurnSeconds
	expect(near(MixJogRules.turnAngle(0, LOOK), 0), "play time 0 is not at the top")
	expect(near(MixJogRules.turnAngle(turn / 4, LOOK), 90), "a quarter turn's time is not 90 degrees")
	expect(near(MixJogRules.turnAngle(turn * 2.5, LOOK), 180), "two and a half turns do not land at 180")
	local a = MixJogRules.face(input({ position = 40 }), LOOK)
	local b = MixJogRules.face(input({ position = 40 + turn / 2 }), LOOK)
	expect(a.positionAngle ~= nil and b.positionAngle ~= nil, "a loaded deck has no position notch")
	local step = ((b.positionAngle :: number) - (a.positionAngle :: number)) % 360
	expect(near(step, 180), `half a turn's play time moves the notch {step} degrees`)
	-- failure caught: a notch that stands still, follows the beat or the wall clock, or turns at another rate
end)

test("the cue notch sits at the cue point's angle, where the position notch passes at the cue", function()
	local face = MixJogRules.face(input({ position = 16, cue = 16 }), LOOK)
	expect(face.cueAngle ~= nil, "a loaded deck has no cue notch")
	expect(near(face.cueAngle :: number, MixJogRules.turnAngle(16, LOOK)), "the cue notch is not at the cue's angle")
	expect(near(face.cueAngle :: number, face.positionAngle :: number), "the notches part at the cue point")
	-- failure caught: a cue notch fixed at the top, or on another scale than the position notch
end)

test("the held nudge lights its own side and fills the band; at rest neither", function()
	local rest = MixJogRules.face(input(), LOOK)
	expect(not rest.minusLit and not rest.plusLit, "a side is lit with no nudge held")
	expect(rest.fill == D.JogFillTransparency, "the resting fill is not Kit.Display.JogFillTransparency")
	local down = MixJogRules.face(input({ nudge = -1 }), LOOK)
	expect(down.minusLit and not down.plusLit, "NUDGE - does not light - alone")
	expect(down.fill == D.JogHeldFillTransparency, "the held fill is not Kit.Display.JogHeldFillTransparency")
	local up = MixJogRules.face(input({ nudge = 1 }), LOOK)
	expect(up.plusLit and not up.minusLit, "NUDGE + does not light + alone")
	-- failure caught: the lit side swapped, or no sign of a held nudge on the jog
end)

test("the centre shows the deck letter and the time left; an empty deck the crescent", function()
	local face = MixJogRules.face(input(), LOOK)
	expect(face.letter == Deck.A, "the centre does not name the deck")
	expect(face.time == "-0:16", `the time left reads {tostring(face.time)}, not the board's -0:16`)
	expect(not face.crescent, "a loaded deck shows the crescent")
	local over = MixJogRules.face(input({ position = 200 }), LOOK)
	expect(over.time == "-0:00", "the time left goes below zero")
	local noAnalysis = input()
	noAnalysis.duration = nil
	local unknown = MixJogRules.face(noAnalysis, LOOK)
	expect(unknown.time == MixPanelNames.Text.EmptyReadout, "a track with no analysis shows a made-up time")
	local empty = MixJogRules.face(input({ loaded = false }), LOOK)
	expect(empty.crescent, "an empty deck does not show the house crescent")
	expect(empty.time == nil and empty.letter == nil, "an empty deck shows words")
	expect(empty.cueAngle == nil and empty.positionAngle == nil, "an empty deck shows notches")
	expect(empty.marks, "an empty deck loses its lines and labels (the States board keeps them)")
	for _, f in { face, over, unknown } do
		expect(string.find(f.time or "", MIDDLE_DOT, 1, true) == nil, "a middle dot in the centre")
	end
	-- failure caught: the review's G3 (no crescent on an empty deck), or a time that is not the time left
end)

test("a deck the player does not hold (a B2B partner's) is unavailable: no marks, no words, a clear fill", function()
	local face = MixJogRules.face(input({ owned = false, nudge = 1 }), LOOK)
	expect(face.unavailable, "a partner's deck is not unavailable")
	expect(not face.marks and face.time == nil and face.letter == nil and not face.crescent, "it shows marks or words")
	expect(face.cueAngle == nil and face.positionAngle == nil, "it shows notches")
	expect(not face.plusLit and not face.minusLit, "it lights a side")
	expect(face.fill == 1, "its band is filled")
	expect(face.ticks == D.JogTickDisabledTransparency, "its ticks are not at Kit.Display.JogTickDisabledTransparency")
	expect(
		MixJogRules.face(input(), LOOK).ticks == D.JogTickTransparency,
		"a held deck's ticks are not JogTickTransparency"
	)
	-- failure caught: a partner's jog that reads as the player's own
end)

test("every mark exists inside the jog at each layout size and scale", function()
	for _, size in SIZES do
		for _, scale in { 1, D.MaxScale } do
			local px = size * scale
			local g = MixJogRules.geometry(px, scale, LOOK, D.LineHeight)
			expect(#g.ticks == #MixJogRules.tickAngles(LOOK), `{size}: {#g.ticks} ticks drawn`)
			for i, t in g.ticks do
				inside(t, px, `tick {i}`)
			end
			expect(#g.lines == 2, `{size}: {#g.lines} centre lines, not top and bottom`)
			for _, m in { g.lines[1], g.lines[2], g.minus, g.plus, g.centre, g.time, g.cueNotch, g.positionNotch } do
				inside(m, px, `a mark at {size}`)
			end
			expect(g.lines[1].y < g.centre.y and g.lines[2].y > g.centre.y, `{size}: the lines are not above and below`)
			expect(g.minus.x < px / 2 and g.plus.x > px / 2, `{size}: - is not left and + right`)
			expect(g.minus.y > px / 2 and g.plus.y > px / 2, `{size}: the labels are not below the middle`)
			expect(g.crescent > 0 and g.crescent < g.centre.w, `{size}: the crescent does not fit the centre`)
			local showLetter = size >= D.JogLetterMinSize
			expect((g.letter ~= nil) == showLetter, `{size}: the letter shows {g.letter ~= nil}, not {showLetter}`)
		end
	end
	-- failure caught: a mark missing or drawn off the jog at a phone or tablet size
end)

test("at the Main board's size the marks are the board's", function()
	local g = MixJogRules.geometry(D.JogSize, 1, LOOK, D.LineHeight)
	local c = D.JogSize / 2
	expect(near(g.centre.w, D.JogCentreSize), "the centre is not Kit.Display.JogCentreSize")
	local outer = c - D.JogBandInset
	expect(near(g.bandOuter, outer) and near(g.bandInner, outer - D.JogBandWidth), "the band is not the board's")
	local tick = g.ticks[1]
	expect(near(tick.x, c) and near(tick.y, c - (g.bandInner + g.bandOuter) / 2), "the first tick is not at the top")
	expect(near(tick.w, D.Hairline) and near(tick.h, D.JogBandWidth), "a tick is not a hairline across the band")
	local rim = c - D.JogCentreSize / 2
	expect(near(g.lines[1].y + g.lines[1].h / 2, rim), "the top line does not reach the centre's rim")
	local cue = g.cueNotch
	expect(near(cue.y - cue.h / 2, rim - D.JogCueNotchOut), "the cue notch does not stand out of the rim")
	expect(near(g.positionNotch.y - g.positionNotch.h / 2, rim), "the position notch does not start at the rim")
	local r = math.sqrt((g.plus.x - c) ^ 2 + (g.plus.y - c) ^ 2)
	expect(near(r, (g.bandInner + D.JogCentreSize / 2) / 2), "the labels are not midway between the rim and the band")
	expect(near(math.deg(math.atan2(g.plus.y - c, g.plus.x - c)), D.JogLabelAngle), "+ is not at JogLabelAngle")
	-- failure caught: a jog drawn from other numbers than the approved board's
end)

test("turned moves a mark round the jog's centre, clockwise", function()
	local g = MixJogRules.geometry(D.JogSize, 1, LOOK, D.LineHeight)
	local quarter = MixJogRules.turned(g.positionNotch, D.JogSize, 90)
	local c = D.JogSize / 2
	expect(quarter.x > c and near(quarter.y, c), "a quarter turn does not move the top notch to the right")
	expect(near(quarter.rotation, g.positionNotch.rotation + 90), "the mark does not turn with its place")
	-- failure caught: notches turning the wrong way round the platter
end)

test("on a pad each half of the jog is its own focus stop", function()
	expect(MixJogRules.entrySide(1) == Side.Minus, "moving right onto the jog does not land on its left half")
	expect(MixJogRules.entrySide(-1) == Side.Plus, "moving left onto the jog does not land on its right half")
	expect(MixJogRules.step(Side.Minus, 1) == Side.Plus, "right from - does not reach +")
	expect(MixJogRules.step(Side.Plus, -1) == Side.Minus, "left from + does not reach -")
	expect(MixJogRules.step(Side.Plus, 1) == nil, "right from + does not leave the jog")
	expect(MixJogRules.step(Side.Minus, -1) == nil, "left from - does not leave the jog")
	expect(MixJogRules.step(Side.Minus, 0) == nil, "up or down does not leave the jog")
	expect(MixJogRules.nudge(Side.Minus) == -1 and MixJogRules.nudge(Side.Plus) == 1, "a half holds the wrong nudge")
	-- failure caught: the States board's PAD FOCUS, RIGHT HALF unreachable, or A holding the other side
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(table.concat(failed, "\n"))
end
