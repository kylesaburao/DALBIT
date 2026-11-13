--!strict
-- Offline test of the hall player DJ panel's channel knobs against the accepted boards (docs/detail-notes/61/dj-ui/
-- Main.dc.html and Phone.dc.html): the pointer inside its dial (MixPanelPieces.knobMark) and the dial's room from its channel
-- fader (MixLayoutParts' strip), on Kit's own Kit.Display. Each test names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_knob.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau in studio/player/tests). It prints one
-- line per test and the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixPanelClientConfig = require("../MixPanelClientConfig")
local MixPanelLayout = require("../MixPanelLayout")
local MixPanelNames = require("../MixPanelNames")
local MixPanelPieces = require("../MixPanelPieces")
local MixPanelText = require("../../../../player/client/MixPanelText")

local Tab, Mode, InputKind = MixPanelNames.Tab, MixPanelNames.Mode, MixPanelNames.InputKind
local ChannelPart = MixPanelNames.ChannelPart
local Deck = MixNames.Deck
local DISPLAY = Kit.Display
local EPS = 1e-6
-- The boards' knob, px at scale 1, read off Main.dc.html and Phone.dc.html as an independent check of the config: a 44 px
-- dial with a 2 px border inside it; a 2 x 14 px pointer turning about the dial's centre, from 2 px out to its tip at 16;
-- the dial 4 px inside its 52 px grid cell, the strip's 4 px gap, so 8 px from the dial to its channel fader
local BOARD =
	table.freeze({ Dial = 44, Ring = 2, PointerWidth = 2, PointerStart = 2, PointerTip = 16, DialToFader = 8 })
local PHONE = "844x390 Phone" -- the Phone board's viewport, where the panel's scale is 1

type Case = { name: string, w: number, h: number, kind: string }
type Result = MixPanelLayout.Result

-- the boards' viewports and the desktop sizes the layout test's matrix covers, full and tabs
local CASES: { Case } = {
	{ name = "1920x1080", w = 1920, h = 1080, kind = InputKind.Mouse },
	{ name = "1366x768", w = 1366, h = 768, kind = InputKind.Mouse },
	{ name = "1280x640 lowest full", w = 1280, h = 640, kind = InputKind.Mouse },
	{ name = "1024x768 Tablet", w = 1024, h = 768, kind = InputKind.Mouse },
	{ name = PHONE, w = 844, h = 390, kind = InputKind.Touch },
	{ name = "667x375 PhoneCompact", w = 667, h = 375, kind = InputKind.Touch },
}

local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-4 then
		error(`{what}: {a}, not {b}`, 2)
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

-- the panel on its mixer: the tabs mode's Mixer tab, or the full mode
local function mixer(case: Case): Result
	return MixPanelLayout.compute({
		viewport = { w = case.w, h = case.h },
		kind = case.kind,
		display = DISPLAY,
		open = true,
		tab = Tab.Mixer,
		moreOpen = false,
		measure = MixPanelText.rowWidth,
	})
end

-- a knob entry's dial in panel px, as MixPanelView draws it
local function dialOf(result: Result, name: string): MixPanelLayout.Rect
	local r = result.elements[name].rect
	local s = result.scale
	local parts = MixPanelPieces.knob({ w = r.w, h = r.h }, {
		dial = MixConfig.Input.TouchTarget * s,
		labelRow = (DISPLAY.LabelTextSize + 2 * DISPLAY.Unit) * s,
		gap = DISPLAY.RowGap * s,
	})
	return { x = r.x + parts.dial.x, y = r.y + parts.dial.y, w = parts.dial.w, h = parts.dial.h }
end

test("strip: each channel knob's dial keeps the boards' 8 px from its fader, exactly 8 at 844x390", function()
	for _, case in CASES do
		local result = mixer(case)
		local s = result.scale
		for _, id in Deck.Ids do
			local fader = result.elements[MixPanelNames.channel(id, ChannelPart.Fader)]
			expect(fader ~= nil, `{case.name}: no channel fader {id}`)
			local closest = math.huge
			for _, part in MixPanelNames.KnobOrder do
				local dial = dialOf(result, MixPanelNames.channel(id, part))
				local gap = if dial.x < fader.rect.x
					then fader.rect.x - (dial.x + dial.w)
					else dial.x - (fader.rect.x + fader.rect.w)
				closest = math.min(closest, gap / s)
			end
			expect(closest >= BOARD.DialToFader - EPS, `{case.name} {id}: a dial is {closest} board px from its fader`)
			if case.name == PHONE then
				near(s, 1, `{case.name}: the scale`)
				near(closest, BOARD.DialToFader, `{case.name} {id}: the inner dial's room from the fader`)
			end
		end
		expect(result.mode == Mode.Full or result.tab == Tab.Mixer, `{case.name}: not on the mixer`)
	end
	-- failure caught: the knob grid one Unit from the fader column, so at 844x390 the inner dials (A MID, B HIGH) touched
	-- their fader caps
end)

test(
	"pointer: 2 board px wide, on a line through the dial's centre at every value, from 2 px out to the ring less a unit",
	function()
		local sweep = MixPanelClientConfig.Look.KnobSweepDegrees
		for _, case in CASES do
			local s = mixer(case).scale
			local dial = MixConfig.Input.TouchTarget * s
			local ring, unit = DISPLAY.RingWidth, DISPLAY.Unit * s
			local parts = MixPanelPieces.knobMark(dial, { ring = ring, unit = unit, scale = s })
			local mark, c = parts.mark, dial / 2
			near(mark.w, BOARD.PointerWidth * s, `{case.name}: the pointer's width`)
			near(mark.x + mark.w / 2, c, `{case.name}: the pointer's axis off the dial's centre`)
			local reach, start = c - mark.y, c - (mark.y + mark.h)
			near(reach, c - (ring + unit), `{case.name}: the tip (radius - ring - unit)`)
			expect(reach < c - ring, `{case.name}: the pointer reaches the ring`)
			near(start, BOARD.PointerStart * s, `{case.name}: the pointer's inner end`)
			if case.name == PHONE then
				near(dial, BOARD.Dial, `{case.name}: the dial`)
				near(ring, BOARD.Ring, `{case.name}: the ring`)
				near(reach, BOARD.PointerTip, `{case.name}: the tip`)
				near(mark.h, BOARD.PointerTip - BOARD.PointerStart, `{case.name}: the pointer's length`)
			end
			-- the swing turns the pointer's ends about the dial's centre: they stay on one line through it, start and reach out
			for step = 0, 10 do
				local turn = math.rad((step / 10 - 0.5) * sweep)
				local dx, dy = math.sin(turn), -math.cos(turn)
				local inner = { x = c + start * dx, y = c + start * dy }
				local tip = { x = c + reach * dx, y = c + reach * dy }
				local cross = (inner.x - c) * (tip.y - c) - (inner.y - c) * (tip.x - c)
				near(cross, 0, `{case.name}: the pointer's line misses the centre at value {step / 10}`)
				near(math.sqrt((inner.x - c) ^ 2 + (inner.y - c) ^ 2), start, `{case.name}: the inner end's distance`)
			end
		end
		-- failure caught: a one Unit wide pointer (5 px at desktop scale), its tip on the ring, its inner end on the centre
	end
)

test("centre-click mark: KnobClickRise board px over the ring's inner edge, centred on the dial", function()
	for _, case in CASES do
		local s = mixer(case).scale
		local dial = MixConfig.Input.TouchTarget * s
		local look = MixPanelClientConfig.Look
		local click =
			MixPanelPieces.knobMark(dial, { ring = DISPLAY.RingWidth, unit = DISPLAY.Unit * s, scale = s }).click
		near(
			DISPLAY.RingWidth - click.y,
			look.KnobClickRise * s,
			`{case.name}: the mark's rise over the ring's inner edge`
		)
		near(click.x + click.w / 2, dial / 2, `{case.name}: the mark off the dial's centre`)
		expect(click.y + click.h < 0, `{case.name}: the mark sits on the dial`)
	end
	-- failure caught: the mark placed from the dial's outer edge once the ring sits inside it, 2 px higher than the boards
end)

print(`{passed} passed, {#failed} failed`)
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
