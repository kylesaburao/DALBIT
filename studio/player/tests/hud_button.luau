--!strict
-- Offline tests for the house Button's maths (brief 61 items 177 and 179; components.md section 3 "Button"): the pure
-- module studio/player/client/ButtonRoles.luau, which HudButton draws from, on Kit.Display's tokens. It fails when a
-- role or width leaves the one ButtonHeight, when a width stops being StackWidth, its Half, RowActionWidth or a Fit of its
-- content (never under ButtonHeight), when the compact face isn't ButtonCompactHeight (its hit box still ButtonHeight),
-- when the ring leaves the face's edge (a drawn face over ButtonHeight, stacked faces under TargetSpacing apart), when a
-- state presses, paints or pulses wrongly, when pending shows on the wrong line or colour, when hover and press
-- tint the wrong face or lift the wrong ring, when `main` fills a role it shouldn't, when a one-key cap's box
-- (HousePromptRules.keyCap on the HUD face's advances, which HudChips.key draws and HudButton keeps) leaves the
-- KeyCapSize square, or when a key cap on the Led Primary face keeps the Led words that vanish on it. Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_button.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local ButtonRoles = require("../client/ButtonRoles")
local HousePromptRules = require("../client/HousePromptRules")
local HudActionStackRules = require("../client/HudActionStackRules")
local HudFontMetrics = require("../client/HudFontMetrics")
local HudTypeRules = require("../client/HudTypeRules")
local HudNames = require("../client/HudNames")
local KitArg = require("./kit_arg")

local Kit = KitArg.load(...)
local D = Kit.Display
local Role, Width, BState, State = HudNames.Role, HudNames.Width, HudNames.ButtonState, HudNames.State
local Interaction, Token = ButtonRoles.Interaction, ButtonRoles.Token
local CLEAR = 1 -- a fully clear line or face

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

local SIZES: ButtonRoles.Sizes = {
	buttonHeight = D.ButtonHeight,
	compactHeight = D.ButtonCompactHeight,
	stackWidth = D.StackWidth,
	rowGap = D.RowGap,
	rowActionWidth = D.RowActionWidth,
	chipPaddingX = D.ChipPaddingX,
	panelWidth = ButtonRoles.panelContent(Kit.Lifts.Hud.Width, D.RingWidth, D.PanelPadding),
}
local TINTS: ButtonRoles.Tints = {
	hover = D.HighlightTransparency,
	press = D.SelectedFillTransparency,
	hoverRing = D.HoverRingTransparency,
}

-- a look's tokens from Kit.Display, as HudLook.role reads them
local function tokens(look: HudNames.ButtonRole): ButtonRoles.Tokens
	local function at(token: string): any
		return D[ButtonRoles.attr(look, token)]
	end
	return {
		fill = at(Token.Fill),
		fillTransparency = at(Token.FillTransparency),
		textRest = at(Token.TextRest),
		textLit = at(Token.TextLit),
		ring = at(Token.Ring),
		ringTransparency = at(Token.RingTransparency),
		ringLitTransparency = at(Token.RingLitTransparency),
		focus = at(Token.Focus),
		height = at(Token.Height),
	}
end

test("every role, filled or not, is ButtonHeight tall; compact is a ButtonCompactHeight face only", function()
	for _, role: HudNames.Role in ButtonRoles.Roles do
		for _, main in { false, true } do
			eq(tokens(ButtonRoles.look(role, main)).height, D.ButtonHeight, role .. (if main then " main" else ""))
		end
	end
	eq(ButtonRoles.faceHeight(SIZES), D.ButtonHeight, "a face")
	eq(ButtonRoles.faceHeight(SIZES, true), D.ButtonCompactHeight, "a compact face (item 179.1)")
	eq(D.ButtonCompactHeight < D.ButtonHeight, true, "the compact face sits inside the hit box")
end)

test("the ring inside the edge: every face draws ButtonHeight, stacked faces TargetSpacing apart", function()
	eq(ButtonRoles.RingInside, true, "the ring inside the face's edge (components.md section 3)")
	local drawn = ButtonRoles.drawnHeight(SIZES, D.RingWidth)
	eq(drawn, D.ButtonHeight, "a drawn face, ring included")
	eq(ButtonRoles.drawnHeight(SIZES, D.RingWidth, true), D.ButtonCompactHeight, "a drawn compact face")
	local slots = 2
	local stack = HudActionStackRules.height(slots, D.ButtonHeight, D.RowGap)
	local pitch = (stack - D.ButtonHeight) / (slots - 1)
	eq(pitch - drawn, D.TargetSpacing, "the gap between two stacked faces")
	eq(D.ButtonHeight, D.TargetHeight, "a face is the house target")
end)

test("the widths: Stack, Half, Row fixed; Fit its content plus padding, at least ButtonHeight", function()
	eq(ButtonRoles.width(Width.Stack, SIZES, 0), D.StackWidth, "Stack")
	eq(ButtonRoles.width(Width.Half, SIZES, 0), (D.StackWidth - D.RowGap) / 2, "Half")
	eq(2 * ButtonRoles.width(Width.Half, SIZES, 0) + D.RowGap, D.StackWidth, "a pair fills the stack")
	eq(ButtonRoles.width(Width.Row, SIZES, 0), D.RowActionWidth, "Row")
	eq(ButtonRoles.width(Width.Fit, SIZES, D.IconSmall), D.ButtonHeight, "an icon alone: a ButtonHeight square")
	local wide = 3 * D.ButtonHeight
	eq(ButtonRoles.width(Width.Fit, SIZES, wide), wide + 2 * D.ChipPaddingX, "Fit")
end)

test("the Panel width: the lift-slot Pane's content, or its words and padding where they are wider", function()
	local content = Kit.Lifts.Hud.Width - 2 * (D.RingWidth + D.PanelPadding)
	eq(ButtonRoles.panelContent(Kit.Lifts.Hud.Width, D.RingWidth, D.PanelPadding), content, "the slot's content")
	eq(SIZES.panelWidth, content, "the Sizes' panelWidth")
	eq(ButtonRoles.width(Width.Panel, SIZES, 0), content, "short words: the content width")
	eq(ButtonRoles.width(Width.Panel, SIZES, content), content + 2 * D.ChipPaddingX, "wide words: their Fit")
end)

test("screen Fit keeps the rounded header word and both insets", function()
	for _, px in { D.ScreenMeta, D.ScreenCompactMeta } do
		local box = HudTypeRules.boxOf(HudFontMetrics.width("CLOSE", px))
		local sizes = table.clone(SIZES)
		sizes.buttonHeight = D.ScreenTarget
		assert(ButtonRoles.width(Width.Fit, sizes, box) >= box + 2 * D.ChipPaddingX, "CLOSE clipped")
	end
end)

test("a Fit's content: its parts RowGap apart", function()
	eq(ButtonRoles.contentWidth({}, D.RowGap), 0, "nothing")
	eq(ButtonRoles.contentWidth({ D.IconSmall }, D.RowGap), D.IconSmall, "one part, no gap")
	local words = 5 * D.Unit
	eq(
		ButtonRoles.contentWidth({ D.IconSmall, words, D.KeyCapSize }, D.RowGap),
		D.IconSmall + words + D.KeyCapSize + 2 * D.RowGap,
		"icon, words and key"
	)
end)

test("main fills Spend and Robux only", function()
	for _, role: HudNames.Role in ButtonRoles.Roles do
		local takes = ButtonRoles.takesMain(role)
		eq(takes, role == Role.Spend or role == Role.Robux, role)
		eq(ButtonRoles.look(role, true) ~= ButtonRoles.look(role, false), takes, role .. "'s main look")
	end
end)

test("each state's paint, press and pulse", function()
	local want: { [HudNames.ButtonState]: ButtonRoles.StateLook } = {
		[BState.Rest] = { paint = State.Rest, presses = true, pending = false, clock = false },
		[BState.Lit] = { paint = State.Lit, presses = true, pending = false, clock = false },
		[BState.Unavailable] = { paint = State.Unavailable, presses = false, pending = false, clock = true },
		[BState.Pending] = { paint = State.Rest, presses = false, pending = true, clock = false },
	}
	for state: HudNames.ButtonState, w: ButtonRoles.StateLook in want do
		local s = ButtonRoles.state(state)
		eq(s.paint, w.paint, state .. " paint")
		eq(s.presses, w.presses, state .. " presses")
		eq(s.pending, w.pending, state .. " pulses")
		eq(s.clock, w.clock, state .. " clock")
	end
	local nothing: any = "Hidden" -- no state of HudNames'
	eq(pcall(ButtonRoles.state, nothing), false, "an unknown state raises")
end)

test("pending: a ring role's outline in its ring colour at the edge, ink inside the ring on a filled face", function()
	local ink = D.InvertInk
	for _, role: HudNames.Role in ButtonRoles.Roles do
		for _, main in { false, true } do
			local t = tokens(ButtonRoles.look(role, main))
			local p = ButtonRoles.pending(t, ink, D.RingWidth)
			local filled = ButtonRoles.filled(t)
			eq(p.outline, role ~= Role.Tertiary, role .. " outline")
			eq(p.colour, if filled then ink else t.ring, role .. " outline colour")
			eq(
				p.inset,
				if filled then D.RingWidth else 0,
				role .. " outline inset (item 74: inside a filled face's ring)"
			)
		end
	end
end)

test("hover and press: the tints, ink over a filled face, a weak ring lifted on hover; none without a press", function()
	local secondary = tokens(ButtonRoles.look(Role.Secondary))
	local ring = secondary.ringTransparency
	local idle = ButtonRoles.interact(secondary, ring, Interaction.Idle, true, TINTS)
	eq(idle.tint, CLEAR, "idle: no tint")
	eq(idle.ring, ring, "idle: its own ring")
	local hover = ButtonRoles.interact(secondary, ring, Interaction.Hover, true, TINTS)
	eq(hover.tint, D.HighlightTransparency, "hover tint")
	eq(hover.ring, D.HoverRingTransparency, "Secondary's ring to 75% on hover")
	eq(hover.ink, false, "Led over the glass")
	local press = ButtonRoles.interact(secondary, ring, Interaction.Press, true, TINTS)
	eq(press.tint, D.SelectedFillTransparency, "press tint")
	local primary = tokens(ButtonRoles.look(Role.Primary))
	local filled = ButtonRoles.interact(primary, primary.ringTransparency, Interaction.Hover, true, TINTS)
	eq(filled.ink, true, "ink over a filled face")
	eq(filled.ring, primary.ringTransparency, "a full ring stays")
	local tertiary = tokens(ButtonRoles.look(Role.Tertiary))
	eq(
		ButtonRoles.interact(tertiary, CLEAR, Interaction.Hover, true, TINTS).ring,
		CLEAR,
		"a role with no ring gets none"
	)
	local off = ButtonRoles.interact(secondary, ring, Interaction.Press, false, TINTS)
	eq(off.tint, CLEAR, "no tint on a button that takes no press")
	eq(off.ring, ring, "nor a lifted ring")
end)

test("a one-key cap is the KeyCapSize square its button keeps for it, never its padding past it", function()
	for code = string.byte("A"), string.byte("Z") do
		local key = string.char(code)
		local w, h =
			HousePromptRules.keyCap(math.ceil(HudFontMetrics.width(key, D.LabelTextSize)), D.KeyCapSize, D.KeyPaddingX)
		eq(w, D.KeyCapSize, key .. "'s cap width")
		eq(h, D.KeyCapSize, key .. "'s cap height")
	end
end)

test("a key cap on the Led Primary face takes the face's ink role; on glass it stays Primary", function()
	local own = "Primary" -- the cap's own text role, HudText.Role.Primary (HudText needs Roblox's services)
	local off: ButtonRoles.Off = {
		face = D.Button,
		faceTransparency = D.ButtonTransparency,
		ring = D.RingDisabled,
		ringTransparency = D.RingDisabledTransparency,
		text = "Disabled",
	}
	local primary = tokens(ButtonRoles.look(Role.Primary))
	local shown: { HudNames.State } = { State.Rest, State.Lit }
	for _, state: HudNames.State in shown do
		local paint = ButtonRoles.paint(primary, state, off)
		local role = ButtonRoles.keyRole(paint, own)
		eq(role, paint.text, "Primary " .. state .. ": the face's text role")
		eq(D["Text" .. role] ~= paint.fill, true, "Primary " .. state .. ": the cap's words show on the face")
	end
	eq(D["Text" .. own] == primary.fill, true, "a Primary cap on the Led face: the invisible cap this rule replaces")
	local unavailable = ButtonRoles.paint(primary, State.Unavailable, off)
	eq(ButtonRoles.keyRole(unavailable, own), own, "Primary Unavailable: the glass, so the cap keeps its own")
	local secondary = tokens(ButtonRoles.look(Role.Secondary))
	local every: { HudNames.State } = { State.Rest, State.Lit, State.Unavailable }
	for _, state: HudNames.State in every do
		eq(ButtonRoles.keyRole(ButtonRoles.paint(secondary, state, off), own), own, "Secondary " .. state)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_button: " .. table.concat(failed, "; "))
end
