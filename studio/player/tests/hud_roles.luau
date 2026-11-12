--!strict
-- Offline tests for the HUD button roles (brief 61 item 112): the pure module studio/player/client/ButtonRoles.luau
-- (each token's Kit.Display attribute, a role's paint in each chip state) against Kit.Display's button roles: every
-- HudNames.ButtonRole has every token, its colours are Kit.Palette entries', its text tokens are text roles, its
-- heights are on the grid, the default role (Secondary) is today's chip look in every state, and each role reads as
-- the brief asks (Primary a solid Led face with dark ink and taller than the base target, Tertiary no face or ring at
-- the full touch target, Spend brass, Robux the Robux green, Danger the danger red; SpendMain and RobuxMain filled in
-- brass and the Robux green with dark ink at the boards' 52 px main height), a view holds at most one filled button,
-- and only a role with no face takes the focus tint (note n1: TERTIARY's focus is the Led ring plus the 14% tint).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_roles.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local ButtonRoles = require("../client/ButtonRoles")
local HudNames = require("../client/HudNames")
local KitArg = require("./kit_arg")

local Kit = KitArg.load(...)
local D, Palette = Kit.Display, Kit.Palette
local Role, State, Token = HudNames.ButtonRole, HudNames.State, ButtonRoles.Token

-- the spec's touch target (brief 61 item 112: "TERTIARY ... still a 44 px target"), px at ReferenceHeight
local TOUCH_TARGET = 44
-- the boards' main action's height (note n1: "SPEND Brass: filled and 52 px when it is the view's main action")
local MAIN_HEIGHT = 52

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

local function truthy(value: any, what: string)
	if not value then
		error(what, 2)
	end
end

-- a colour as the stubs make it (a table of R, G, B), compared by value
local function sameColour(a: any, b: any): boolean
	return type(a) == "table" and type(b) == "table" and a.R == b.R and a.G == b.G and a.B == b.B
end

local function isColour(v: any): boolean
	return type(v) == "table" and type(v.R) == "number" and type(v.G) == "number" and type(v.B) == "number"
end

-- the Kit.Palette entry whose colour is `c`, or nil
local function paletteOf(c: any): string?
	for name, swatch in Palette do
		if type(swatch) == "table" and sameColour(swatch[2], c) then
			return name
		end
	end
	return nil
end

-- a role's tokens from Kit.Display, as HudLook.role reads them
local function tokensOf(role: HudNames.ButtonRole): ButtonRoles.Tokens
	local function at(token: string): any
		return D[ButtonRoles.attr(role, token)]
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

-- the unavailable look HudChips passes in
local OFF: ButtonRoles.Off = {
	face = D.Button,
	faceTransparency = D.ButtonTransparency,
	ring = D.RingDisabled,
	ringTransparency = D.RingDisabledTransparency,
	text = "Disabled",
}

local COLOUR_TOKENS = { Token.Fill, Token.Ring, Token.Focus }
local NUMBER_TOKENS = { Token.FillTransparency, Token.RingTransparency, Token.RingLitTransparency, Token.Height }
local TEXT_TOKENS = { Token.TextRest, Token.TextLit }

test("the roles: HudNames, ButtonRoles.List and Kit.Display.ButtonRoles name the same roles, in order", function()
	local kitList = string.split(D.ButtonRoles, ",")
	eq(#kitList, #ButtonRoles.List, "count")
	for i, role in ButtonRoles.List do
		eq(kitList[i], role, "role " .. i)
		eq(Role[role], role, "HudNames.ButtonRole." .. role)
	end
	local named = 0
	for _ in Role do
		named += 1
	end
	eq(named, #ButtonRoles.List, "HudNames.ButtonRole's count")
end)

test("attr: Button<Role><Token>", function()
	eq(ButtonRoles.attr(Role.Spend, Token.Ring), "ButtonSpendRing", "Spend's ring")
	eq(ButtonRoles.attr(Role.Primary, Token.Height), "ButtonPrimaryHeight", "Primary's height")
end)

test("every role has every token, of its type; its colours are Kit.Palette entries', its words text roles", function()
	local textRoles = {}
	for _, r in string.split(D.TextRoles, ",") do
		textRoles[r] = true
	end
	local count = 0
	for _ in Token do
		count += 1
	end
	eq(count, #COLOUR_TOKENS + #NUMBER_TOKENS + #TEXT_TOKENS, "every token is checked")
	for _, role: HudNames.ButtonRole in ButtonRoles.List do
		for _, token in COLOUR_TOKENS do
			local v = D[ButtonRoles.attr(role, token)]
			truthy(isColour(v), role .. " " .. token .. " is not a colour")
			truthy(paletteOf(v) ~= nil, role .. " " .. token .. " is no Kit.Palette entry's colour")
		end
		for _, token in NUMBER_TOKENS do
			eq(type(D[ButtonRoles.attr(role, token)]), "number", role .. " " .. token)
		end
		for _, token in TEXT_TOKENS do
			local v = D[ButtonRoles.attr(role, token)]
			truthy(textRoles[v] == true, role .. " " .. token .. " " .. tostring(v) .. " is not a text role")
		end
		for _, token in { Token.FillTransparency, Token.RingTransparency, Token.RingLitTransparency } do
			local v = D[ButtonRoles.attr(role, token)]
			truthy(v >= 0 and v <= 1, role .. " " .. token .. " is no transparency")
		end
	end
end)

test("heights: whole Units; Primary taller than the base target; Tertiary the full touch target", function()
	for _, role: HudNames.ButtonRole in ButtonRoles.List do
		local h = tokensOf(role).height
		eq(h % D.Unit, 0, role .. "'s height on the grid")
		truthy(h >= D.ChipHeight, role .. " shorter than a chip")
	end
	truthy(tokensOf(Role.Primary).height > D.ChipHeight, "Primary is no taller than the base chip")
	truthy(tokensOf(Role.Primary).height > tokensOf(Role.Tertiary).height, "Primary is no taller than Tertiary")
	eq(tokensOf(Role.Tertiary).height, TOUCH_TARGET, "Tertiary's touch target")
end)

test("the default role, Secondary, is today's chip: its tokens and its paint in every state", function()
	local t = tokensOf(Role.Secondary)
	truthy(sameColour(t.fill, D.Button), "fill is Button")
	eq(t.fillTransparency, D.ButtonTransparency, "fill transparency")
	eq(t.textRest, "Secondary", "rest text")
	eq(t.textLit, "Primary", "lit text")
	truthy(sameColour(t.ring, D.RingRest) and sameColour(t.ring, D.RingLit), "ring is the Rest and Lit ring")
	eq(t.ringTransparency, D.RingRestTransparency, "rest ring")
	eq(t.ringLitTransparency, D.RingLitTransparency, "lit ring")
	eq(t.height, D.ChipHeight, "height")
	local rest = ButtonRoles.paint(t, State.Rest, OFF)
	eq(rest.text, "Secondary", "rest text")
	eq(rest.ringTransparency, D.RingRestTransparency, "rest ring")
	eq(rest.fillTransparency, D.ButtonTransparency, "rest face")
	local lit = ButtonRoles.paint(t, State.Lit, OFF)
	eq(lit.text, "Primary", "lit text")
	truthy(sameColour(lit.ring, D.RingLit), "lit ring colour")
	eq(lit.ringTransparency, D.RingLitTransparency, "lit ring")
	local off = ButtonRoles.paint(t, State.Unavailable, OFF)
	eq(off.text, "Disabled", "unavailable text")
	truthy(sameColour(off.ring, D.RingDisabled), "unavailable ring colour")
	eq(off.ringTransparency, D.RingDisabledTransparency, "unavailable ring")
	truthy(sameColour(off.fill, D.Button), "unavailable face")
	eq(off.fillTransparency, D.ButtonTransparency, "unavailable face transparency")
end)

test("Primary: a solid Led face with the inverted ink, at rest and lit; unavailable it drops to the glass", function()
	local t = tokensOf(Role.Primary)
	truthy(sameColour(t.fill, D.Led), "fill is Led")
	eq(t.fillTransparency, 0, "solid")
	eq(t.textRest, "Inverted", "rest ink")
	eq(t.textLit, "Inverted", "lit ink")
	local off = ButtonRoles.paint(t, State.Unavailable, OFF)
	eq(off.fillTransparency, D.ButtonTransparency, "unavailable face")
	eq(off.text, "Disabled", "unavailable text")
end)

test("Tertiary: words only, no face or ring in any state", function()
	local t = tokensOf(Role.Tertiary)
	local states: { HudNames.State } = { State.Rest, State.Lit, State.Unavailable }
	for _, state: HudNames.State in states do
		local p = ButtonRoles.paint(t, state, OFF)
		eq(p.fillTransparency, 1, state .. " face")
		eq(p.ringTransparency, 1, state .. " ring")
	end
	eq(ButtonRoles.paint(t, State.Lit, OFF).text, "Primary", "lit text")
	-- brief 61 item 160 (BC-MOON-9b): CANCEL's and BACK's words are full Led at rest, the States board's roles row
	eq(ButtonRoles.paint(t, State.Rest, OFF).text, "Primary", "rest text")
end)

test("Spend is brass, Robux the Robux green and Danger the danger red: rings and focus; Danger's words Led", function()
	local spend, danger = tokensOf(Role.Spend), tokensOf(Role.Danger)
	eq(paletteOf(spend.ring), "Brass", "Spend's ring")
	eq(paletteOf(spend.focus), "Brass", "Spend's focus ring")
	eq(paletteOf(danger.ring), "DangerRed", "Danger's ring")
	eq(paletteOf(danger.focus), "DangerRed", "Danger's focus ring")
	local secondary = tokensOf(Role.Secondary)
	eq(danger.textRest, secondary.textRest, "Danger's words at rest as Secondary's")
	eq(danger.textLit, secondary.textLit, "Danger's words lit as Secondary's")
	truthy(spend.ringTransparency < 1 and danger.ringTransparency < 1, "a ring shows at rest")
	eq(ButtonRoles.paint(spend, State.Lit, OFF).ringTransparency, D.RingLitTransparency, "Spend lit")
	eq(ButtonRoles.paint(danger, State.Unavailable, OFF).text, "Disabled", "Danger unavailable")
	local robux = tokensOf(Role.Robux)
	eq(paletteOf(robux.ring), "RobuxGreen", "Robux's ring")
	eq(paletteOf(robux.focus), "RobuxGreen", "Robux's focus ring")
	eq(robux.ringTransparency, spend.ringTransparency, "Robux rings as Spend does")
	eq(robux.height, spend.height, "Robux as tall as Spend")
end)

-- BC-MOON-9a (the States board's roles row): SPEND RING and ROBUX RING, the MOON panel's ring spends, draw a full ring
-- in brass or the Robux green with words in the same colour (the Brass and Robux text roles)
test("SpendRing and RobuxRing: a full ring and words in brass and the Robux green", function()
	for _, pair in { { Role.SpendRing, "Brass", "Brass" }, { Role.RobuxRing, "RobuxGreen", "Robux" } } do
		local t, colour, words = tokensOf(pair[1]), pair[2], pair[3]
		eq(paletteOf(t.ring), colour, pair[1] .. "'s ring")
		eq(t.ringTransparency, 0, pair[1] .. "'s ring at full")
		eq(t.textRest, words, pair[1] .. "'s words at rest")
		eq(paletteOf(D["Text" .. words]), colour, "the " .. words .. " text role's colour")
		eq(D["Text" .. words .. "Transparency"], 0, "at full")
		truthy(not ButtonRoles.filled(t), pair[1] .. " is a ring, not filled")
		eq(paletteOf(t.focus), colour, pair[1] .. "'s focus ring")
	end
end)

test("the focus ring sits outside the button's own ring, a clear line between", function()
	truthy(D.ButtonFocusGap > D.RingWidth, "ButtonFocusGap leaves no clear between the rings")
end)

test("SpendMain and RobuxMain: filled brass and Robux green, dark ink, 52 px, focus rings in their colour", function()
	for _, pair in { { Role.SpendMain, Role.Spend, "Brass" }, { Role.RobuxMain, Role.Robux, "RobuxGreen" } } do
		local main, ring, colour = tokensOf(pair[1]), tokensOf(pair[2]), pair[3]
		local name = pair[1]
		eq(paletteOf(main.fill), colour, name .. "'s face")
		eq(main.fillTransparency, 0, name .. " solid")
		truthy(ButtonRoles.filled(main), name .. " is not filled")
		truthy(not ButtonRoles.filled(ring), pair[2] .. " (its ring look) is filled")
		eq(main.textRest, "Inverted", name .. "'s ink at rest")
		eq(main.textLit, "Inverted", name .. "'s ink lit")
		eq(paletteOf(main.focus), colour, name .. "'s focus ring")
		truthy(sameColour(main.focus, ring.focus), name .. " focuses as " .. pair[2])
		eq(main.height, MAIN_HEIGHT, name .. "'s height")
		eq(D.MainButtonHeight, MAIN_HEIGHT, "MainButtonHeight")
		eq(D.TargetHeight, TOUCH_TARGET, "TargetHeight")
		local lit = ButtonRoles.paint(main, State.Lit, OFF)
		eq(lit.fillTransparency, 0, name .. " lit stays filled")
		eq(lit.text, "Inverted", name .. " lit ink")
		local off = ButtonRoles.paint(main, State.Unavailable, OFF)
		eq(off.fillTransparency, D.ButtonTransparency, name .. " unavailable drops to the glass")
		eq(off.text, "Disabled", name .. " unavailable text")
	end
end)

test("oneFilled: a view never holds two filled buttons", function()
	truthy(ButtonRoles.oneFilled({ Role.SpendMain, Role.Secondary, Role.Tertiary }, tokensOf), "BUY, GIFT, CANCEL")
	truthy(ButtonRoles.oneFilled({ Role.Spend, Role.Secondary }, tokensOf), "BUY stepping back beside GIFT open")
	truthy(ButtonRoles.oneFilled({}, tokensOf), "no buttons")
	truthy(not ButtonRoles.oneFilled({ Role.Primary, Role.SpendMain }, tokensOf), "EQUIP beside a filled BUY")
	truthy(not ButtonRoles.oneFilled({ Role.RobuxMain, Role.SpendMain }, tokensOf), "two filled spends")
end)

test("focusFill: only a role with no face (Tertiary) takes the focus tint", function()
	for _, role: HudNames.ButtonRole in ButtonRoles.List do
		local fill = ButtonRoles.focusFill(tokensOf(role), D.SelectedFillTransparency)
		local expected = if role == Role.Tertiary then D.SelectedFillTransparency else 1
		eq(fill, expected, role .. "'s focus fill")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_roles: " .. table.concat(failed, "; "))
end
