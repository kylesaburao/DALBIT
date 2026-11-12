--!strict
-- Offline test of how the hall DJ panel's controls are inked (DalbitMix/MixPanelInk.luau; brief 61 BC-DJ-1, 10, 11 and 12,
-- the Main, Tablet and States boards). Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_panel_ink.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixPanelInk = require("../MixPanelInk")
local MixPanelNames = require("../MixPanelNames")

local Role = MixPanelNames.Role
local ButtonRole, State, TextRole = MixPanelInk.ButtonRole, MixPanelInk.State, MixPanelInk.TextRole
local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name)
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local REST: MixPanelInk.Flags = { lit = false, unavailable = false, held = false }
local LIT: MixPanelInk.Flags = { lit = true, unavailable = false, held = false }

test("tabs: no ring; the selected tab the Led tint with Primary words, the others clear with Secondary", function()
	local on, off = MixPanelInk.button(Role.TabSelected, REST), MixPanelInk.button(Role.Tab, REST)
	expect(on.buttonRole == nil and off.buttonRole == nil, "a tab is no ring button")
	expect(not on.ring and not off.ring, "a tab has a ring")
	expect(on.tint and on.text == TextRole.Primary, "the selected tab is not tinted with Primary words")
	expect(not off.tint and off.text == TextRole.Secondary, "an unselected tab is tinted or Primary")
end)

test("buttons: Secondary's rest and lit (55% words, then 100%); HYPE and the DECKS disc lit; MORE Tertiary", function()
	local rest, lit = MixPanelInk.button(Role.Plain, REST), MixPanelInk.button(Role.Plain, LIT)
	expect(rest.buttonRole == ButtonRole.Secondary and rest.state == State.Rest and rest.ring, "a resting key")
	expect(lit.state == State.Lit and not lit.tint, "a lit key")
	local hype = MixPanelInk.button(Role.Strong, REST)
	expect(hype.buttonRole == ButtonRole.Secondary and hype.state == State.Lit, "HYPE is not the full Led ring")
	local more = MixPanelInk.button(Role.Tertiary, REST)
	expect(more.buttonRole == ButtonRole.Tertiary and more.state == State.Rest, "MORE is not Tertiary")
	expect(MixPanelInk.button(Role.Danger, REST).buttonRole == ButtonRole.Danger, "LEAVE DECKS is not Danger")
end)

test("states: unavailable wins over lit; a recalled pad and HYPE held are tinted, an empty pad never", function()
	local off = MixPanelInk.button(Role.Plain, { lit = true, unavailable = true, held = false })
	expect(off.state == State.Unavailable and not off.tint, "an unavailable control looks available")
	expect(
		MixPanelInk.button(Role.Pad, { lit = true, unavailable = false, held = true }).tint,
		"a held recall is not tinted"
	)
	expect(
		not MixPanelInk.button(Role.Pad, { lit = false, unavailable = false, held = true }).tint,
		"an empty pad tints"
	)
	expect(
		MixPanelInk.button(Role.Strong, { lit = false, unavailable = false, held = true }).tint,
		"HYPE pressed shows no press on the DJ's client"
	)
	expect(
		not MixPanelInk.button(Role.Strong, { lit = false, unavailable = true, held = true }).tint,
		"an unavailable HYPE tints"
	)
	expect(
		not MixPanelInk.button(Role.Plain, { lit = true, unavailable = false, held = true }).tint,
		"a plain key tints"
	)
end)

test("focus: the outline sits ButtonFocusGap outside the control, its corner grown by the gap", function()
	local r, radius = MixPanelInk.focusRect({ w = 80, h = 44 }, 4, 10)
	expect(r.x == -4 and r.y == -4 and r.w == 88 and r.h == 52, "the outline is not 4 px outside")
	expect(radius == 14, "a 10 px corner's outline is not 14")
	local _, round = MixPanelInk.focusRect({ w = 44, h = 44 }, 4, nil)
	expect(round == nil, "a round control's outline is not round")
end)

-- BC-DJ-10: a pad's number and, set in the full panel, its time; the clear line on a touch long press that would clear
test(
	"pads: the number always, the time when set in the full panel; the clear line only where a long press clears",
	function()
		local set = MixPanelInk.pad(2, 64.7, { full = true, playing = false, held = false, longPress = false })
		expect(set.number == "2" and set.time == "1:04", `a set pad reads {set.number} {tostring(set.time)}`)
		expect(
			MixPanelInk.pad(2, 64.7, { full = false, playing = false, held = false, longPress = false }).time == nil,
			"tabs"
		)
		expect(
			MixPanelInk.pad(4, nil, { full = true, playing = false, held = false, longPress = false }).time == nil,
			"empty"
		)
		local hold = { full = true, playing = false, held = true, longPress = true }
		expect(MixPanelInk.pad(1, 16, hold).progress, "a touch long press on a paused set pad shows no clear line")
		expect(not MixPanelInk.pad(1, nil, hold).progress, "an empty pad never clears")
		hold.playing = true
		expect(not MixPanelInk.pad(1, 16, hold).progress, "a playing deck's pad recalls, it never clears")
	end
)

-- BC-DJ-13: the air tag is a ringed pill: ON AIR the Led ring and words, any other word the resting ring and 55% words
test("air: ON AIR lit, IN MIX and the rest at rest, nothing without a word", function()
	local on = MixPanelInk.air("ON AIR", true)
	expect(on.ring == State.Lit and on.text == TextRole.Primary, "ON AIR is not lit")
	local mix = MixPanelInk.air("IN MIX", false)
	expect(mix.ring == State.Rest and mix.text == TextRole.Secondary, "IN MIX is not at rest")
	expect(MixPanelInk.air("", false).ring == nil, "an empty tag draws a ring")
end)

test("tempo mark: the centre mark is lit while the readout reads 0.0%, not past it", function()
	expect(MixPanelInk.tempoCentred(0) and MixPanelInk.tempoCentred(0.0004), "0.0% does not light the mark")
	expect(not MixPanelInk.tempoCentred(0.0005) and not MixPanelInk.tempoCentred(-0.016), "+0.1% lights the mark")
end)

-- BC-DJ-15: an EQ or filter knob's ring lights while it is off centre and its centre-click mark while it is centred (the
-- Main board's HIGH -40 and LOW -135 lit); HEADPHONE LEVEL has no centre click and its ring stays at rest
test("knobs: off centre lights the ring, centred lights the click mark; HEADPHONE LEVEL neither", function()
	local MixConfig = require("../MixConfig")
	local MixNames = require("../MixNames")
	local centre = MixConfig.Eq.CentreKnob
	local high = MixPanelNames.channel(MixNames.Deck.B, MixPanelNames.ChannelPart.High)
	local at = MixPanelInk.knob(high, centre)
	expect(at.ring == State.Rest and at.click == true, "a centred knob")
	local off = MixPanelInk.knob(high, 0.2)
	expect(off.ring == State.Lit and off.click == false, "an off-centre knob")
	local level = MixPanelInk.knob(MixPanelNames.Element.HeadphoneLevel, 0.9)
	expect(level.ring == State.Rest and level.click == nil, "HEADPHONE LEVEL has a centre click or a lit ring")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_panel_ink: " .. table.concat(failed, "; "))
end
