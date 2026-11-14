--!strict
-- Offline tests for the HUD button roles (brief 61 item 112): the pure module studio/player/client/ButtonRoles.luau
-- (each token's Kit.Display attribute, a role's paint in each chip state) against Kit.Display's button roles: every
-- HudNames.ButtonRole has every token, its colours are Kit.Palette entries', its text tokens are text roles, its
-- every role is ButtonHeight tall (item 177.1), the default role (Secondary) is today's chip look in every state, and
-- each role reads as the brief asks (Primary a solid Led face with dark ink, Tertiary no face or ring, Spend brass,
-- Robux the Robux green, Danger the danger red; SpendMain and RobuxMain filled in brass and the Robux green with dark
-- ink), a view holds at most one filled button, and only a role with no face takes the focus tint (note n1: TERTIARY's
-- focus is the Led ring plus the 14% tint).
-- The house Button (item 179, components.md section 3) and its tokens: the six roles and the look each draws (Spend
-- and Robux filled with `main`, else their full ring and coloured words), so a mapping that sends a role to the wrong
-- look or loses `main` fails; the four widths and the compact face; the new Kit.Display tokens derived as section 8
-- says (one height, the stack and pane widths, the Bar, the spacing ladder doubling, MOON's timings reading the house
-- ones); and the text tiers as data (each a text size name and a text role, ranked name over price over actions).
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

test("states: only Unavailable carries a clock, and only Rest and Lit take a press", function()
	-- catches: a clock drawn on a live button (a countdown on SUMMON when it can be pressed), or a clock lost on the
	-- Unavailable one (brief 69 Parts section 8's Button addition)
	for state, clock in { Rest = false, Lit = false, Unavailable = true, Pending = false } do
		eq(ButtonRoles.state(state :: HudNames.ButtonState).clock, clock, state .. " clock")
	end
end)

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

test("heights: every role is ButtonHeight, the house touch target, on the grid (item 177.1)", function()
	eq(D.ButtonHeight, D.TargetHeight, "ButtonHeight is the touch target")
	eq(D.ButtonHeight % D.Unit, 0, "ButtonHeight on the grid")
	for _, role: HudNames.ButtonRole in ButtonRoles.List do
		eq(tokensOf(role).height, D.ButtonHeight, role .. "'s height")
	end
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
	eq(t.height, D.ButtonHeight, "height")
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
	local cases: { { role: HudNames.ButtonRole, colour: string, words: string } } = {
		{ role = Role.SpendRing, colour = "Brass", words = "Brass" },
		{ role = Role.RobuxRing, colour = "RobuxGreen", words = "Robux" },
	}
	for _, case in cases do
		local t, colour, words = tokensOf(case.role), case.colour, case.words
		eq(paletteOf(t.ring), colour, case.role .. "'s ring")
		eq(t.ringTransparency, 0, case.role .. "'s ring at full")
		eq(t.textRest, words, case.role .. "'s words at rest")
		eq(paletteOf(D["Text" .. words]), colour, "the " .. words .. " text role's colour")
		eq(D["Text" .. words .. "Transparency"], 0, "at full")
		truthy(not ButtonRoles.filled(t), case.role .. " is a ring, not filled")
		eq(paletteOf(t.focus), colour, case.role .. "'s focus ring")
	end
end)

test("the focus ring sits outside the button's own ring, a clear line between", function()
	truthy(D.ButtonFocusGap > D.RingWidth, "ButtonFocusGap leaves no clear between the rings")
end)

test("SpendMain and RobuxMain: filled brass and Robux green, dark ink, focus rings in their colour", function()
	local cases: { { main: HudNames.ButtonRole, ring: HudNames.ButtonRole, colour: string } } = {
		{ main = Role.SpendMain, ring = Role.Spend, colour = "Brass" },
		{ main = Role.RobuxMain, ring = Role.Robux, colour = "RobuxGreen" },
	}
	for _, case in cases do
		local main, ring, colour = tokensOf(case.main), tokensOf(case.ring), case.colour
		local name = case.main
		eq(paletteOf(main.fill), colour, name .. "'s face")
		eq(main.fillTransparency, 0, name .. " solid")
		truthy(ButtonRoles.filled(main), name .. " is not filled")
		truthy(not ButtonRoles.filled(ring), case.ring .. " (its ring look) is filled")
		eq(main.textRest, "Inverted", name .. "'s ink at rest")
		eq(main.textLit, "Inverted", name .. "'s ink lit")
		eq(paletteOf(main.focus), colour, name .. "'s focus ring")
		truthy(sameColour(main.focus, ring.focus), name .. " focuses as " .. case.ring)
		eq(main.height, ring.height, name .. " as tall as " .. case.ring)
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

-- ---------------------------------------------------------------- the house Button (item 179)
local House, Width = HudNames.Role, HudNames.Width

local SIZES: ButtonRoles.Sizes = {
	buttonHeight = D.ButtonHeight,
	compactHeight = D.ButtonCompactHeight,
	stackWidth = D.StackWidth,
	rowGap = D.RowGap,
	rowActionWidth = D.RowActionWidth,
	chipPaddingX = D.ChipPaddingX,
	panelWidth = ButtonRoles.panelContent(Kit.Lifts.Hud.Width, D.RingWidth, D.PanelPadding),
}

test("Roles: six, each a HudNames.Role and a Kit.Display button role", function()
	local kit = {}
	for _, r in string.split(D.ButtonRoles, ",") do
		kit[r] = true
	end
	local named = 0
	for _ in House do
		named += 1
	end
	eq(named, #ButtonRoles.Roles, "HudNames.Role's count")
	eq(#ButtonRoles.Roles, 6, "the six roles of components.md section 3")
	for _, role in ButtonRoles.Roles do
		eq(House[role], role, "HudNames.Role." .. role)
		truthy(kit[role] == true, role .. " is no Kit.Display button role")
	end
end)

test("look: Spend and Robux with main are filled, without it their full ring; every other role is its own", function()
	eq(ButtonRoles.look(House.Spend, true), Role.SpendMain, "Spend main")
	eq(ButtonRoles.look(House.Robux, true), Role.RobuxMain, "Robux main")
	eq(ButtonRoles.look(House.Spend), Role.SpendRing, "Spend")
	eq(ButtonRoles.look(House.Robux, false), Role.RobuxRing, "Robux")
	local own: { HudNames.Role } = { House.Primary, House.Secondary, House.Tertiary, House.Danger }
	for _, role: HudNames.Role in own do
		eq(ButtonRoles.look(role), role, role)
		eq(ButtonRoles.look(role, true), role, role .. " with main")
	end
	-- item 179.3: the SPEND ring is a full Brass ring with Brass words
	local spend = tokensOf(ButtonRoles.look(House.Spend))
	eq(spend.ringTransparency, 0, "Spend's ring at full")
	eq(spend.textRest, "Brass", "Spend's words in brass")
	for _, role: HudNames.Role in ButtonRoles.Roles do
		local filled = ButtonRoles.filled(tokensOf(ButtonRoles.look(role, true)))
		eq(filled, role == House.Primary or role == House.Spend or role == House.Robux, role .. " filled with main")
		eq(ButtonRoles.filled(tokensOf(ButtonRoles.look(role))), role == House.Primary, role .. " filled without main")
	end
end)

test("oneFilled over looks: one filled button per view, Primary or a main spend", function()
	local function one(buttons: { ButtonRoles.Choice }): boolean
		return ButtonRoles.oneFilled(ButtonRoles.looks(buttons), tokensOf)
	end
	truthy(one({ { role = House.Spend, main = true }, { role = House.Secondary } }), "BUY beside GIFT")
	truthy(one({ { role = House.Secondary }, { role = House.Spend } }), "CANCEL | CONFIRM ring")
	truthy(not one({ { role = House.Primary }, { role = House.Spend, main = true } }), "EQUIP beside a filled BUY")
	truthy(not one({ { role = House.Robux, main = true }, { role = House.Spend, main = true } }), "two filled spends")
end)

test(
	"width: Stack, Half (a pair's two halves and RowGap fill the stack), Row, Fit (never under ButtonHeight)",
	function()
		eq(ButtonRoles.width(Width.Stack, SIZES, 0), D.StackWidth, "Stack")
		local half = ButtonRoles.width(Width.Half, SIZES, 0)
		eq(2 * half + D.RowGap, D.StackWidth, "two halves and the gap")
		eq(half % 1, 0, "a whole px half")
		eq(ButtonRoles.width(Width.Row, SIZES, 0), D.RowActionWidth, "Row")
		eq(ButtonRoles.width(Width.Fit, SIZES, 0), D.ButtonHeight, "an empty Fit is square")
		local words = D.ButtonHeight
		eq(ButtonRoles.width(Width.Fit, SIZES, words), words + 2 * D.ChipPaddingX, "Fit pads its words")
	end
)

test("faceHeight: ButtonHeight, the compact face PillSmallHeight and inside it (item 179.1)", function()
	eq(ButtonRoles.faceHeight(SIZES), D.ButtonHeight, "a Button")
	eq(ButtonRoles.faceHeight(SIZES, true), D.ButtonCompactHeight, "compact")
	eq(D.ButtonCompactHeight, D.PillSmallHeight, "the compact face is a small pill's")
	truthy(D.ButtonCompactHeight < D.ButtonHeight, "the compact face sits inside the hit box")
end)

test("Kit.Display's component tokens: derived as components.md section 8 says", function()
	eq(D.StackWidth % D.Unit, 0, "StackWidth on the grid")
	eq(D.PaneWidth, D.StackWidth + 2 * D.PanelPadding, "PaneWidth")
	eq(D.SlotBarHeight, D.ButtonHeight + 2 * D.TrackPadding, "SlotBarHeight")
	eq(D.TightGap, D.Unit, "TightGap")
	-- the ladder doubles at each step (components.md 1.3)
	eq(2 * D.TightGap, D.RowGap, "Tight to Inner")
	eq(2 * D.RowGap, D.SectionGap, "Inner to Group")
	eq(2 * D.SectionGap, D.BlockGap, "Group to Block")
	eq(D.PanelMinScale, 1, "a panel never lays out under its reference size")
	truthy(D.PanelMinScale >= D.MinScale and D.PanelMinScale <= D.MaxScale, "PanelMinScale inside the UIScale clamp")
	eq(Kit.MoonPanel.PendingDelaySeconds, D.PendingDelay, "MOON's pending delay is the house's")
	eq(Kit.MoonPanel.ConfirmGuardSeconds, D.ConfirmGuard, "MOON's confirm guard is the house's")
	truthy(D.PendingDelay > 0 and D.ConfirmGuard > 0, "timings are seconds")
end)

test(
	"text tiers: TextTiers names HudNames.Tier; each a text size and a text role; name over price over actions",
	function()
		local tiers = string.split(D.TextTiers, ",")
		local named = 0
		for _ in HudNames.Tier do
			named += 1
		end
		eq(#tiers, named, "HudNames.Tier's count")
		local roles = {}
		for _, r in string.split(D.TextRoles, ",") do
			roles[r] = true
		end
		-- whether a HudNames table names `v`
		local function names(t: any, v: string): boolean
			for _, name in t do
				if name == v then
					return true
				end
			end
			return false
		end
		local function px(tier: string): number
			return D[D["Tier" .. tier .. "Size"] .. "TextSize"]
		end
		for _, tier in tiers do
			truthy(names(HudNames.Tier, tier), "HudNames.Tier has no " .. tier)
			local size = D["Tier" .. tier .. "Size"]
			truthy(names(HudNames.TextSizeName, size), tier .. "'s size " .. tostring(size) .. " is no text size name")
			eq(type(px(tier)), "number", tier .. "'s px")
			truthy(roles[D["Tier" .. tier .. "Role"]] == true, tier .. "'s role")
		end
		local T = HudNames.Tier
		truthy(px(T.Title) > px(T.Value), "the name outranks the price")
		truthy(px(T.Value) > px(T.Action), "the price outranks a button's words (item 177.4)")
		eq(px(T.Meta), px(T.Action), "meta is the actions' size")
		truthy(D["Tier" .. T.Meta .. "Role"] ~= D["Tier" .. T.Heading .. "Role"], "meta is dimmer than a heading")
		truthy(px(T.Figure) > px(T.Title), "the figure is the largest")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_roles: " .. table.concat(failed, "; "))
end
