--!strict
-- Offline tests for the MOON item pane (brief 61 items 170, 175 to 177 and 179): the pure modules
-- studio/player/client/MoonItemPaneView.luau (what each state shows, as the house components' specs) and
-- studio/player/client/MoonItemPaneRules.luau (the pane's region, fixed height, breakpoint and blocks), and the GIFT TO
-- pick in MoonPaneRules, on Kit's values. They fail when a state stops matching its board (the item states of
-- docs/detail-notes/61/moon-ui Shop, PhoneItem and PhoneShort: the stack's roles, halves and Notices, the PriceBlock's
-- META line, the header's question), when a state shows two filled buttons or more rows than its slots, when a CONFIRM
-- carries its amount, when any two shown elements overlap or one leaves the pane, when a button's, Notice's, price's or
-- META line's words outgrow their box, when the pane leaves its panel's body or the screen, or when a state's blocks
-- leave the pane's one height, for every state at every size of the matrix below, and when a catalogue item's name
-- (studio/build/Catalogue.luau) doesn't fit the header's one line at TITLE or one tier down (HudTypeRules.fit, item
-- 186.3) beside its slot word at every size. Every width is the HUD face's measured one (HudFontMetrics), read through
-- `estimate`, one helper. The compact panel stands beside the boards' one disc column (on a phone an open panel hides
-- the rail's other discs, brief 61 item 186); a GIFT TO row's words are the ListRow's own to fit. Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_item_pane.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test (and the matrix's sizes) and ends with the totals; it exits with an error when a test fails.
local AmountRules = require("../client/AmountRules")
local Catalogue = require("../../build/Catalogue")
local ButtonRoles = require("../client/ButtonRoles")
local EdgeSlot = require("../client/EdgeSlot")
local HudAmountRules = require("../client/HudAmountRules")
local HudFontMetrics = require("../client/HudFontMetrics")
local HudNames = require("../client/HudNames")
local HudTypeRules = require("../client/HudTypeRules")
local HudTypes = require("../client/HudTypes")
local KitArg = require("./kit_arg")
local MoonItemPaneRules = require("../client/MoonItemPaneRules")
local MoonItemPaneView = require("../client/MoonItemPaneView")
local MoonLayout = require("../client/MoonLayout")
local MoonPaneRules = require("../client/MoonPaneRules")
local MoonPreviewRules = require("../client/MoonPreviewRules")
local MoonStoreRules = require("../client/MoonStoreRules")
local ProfileResult = require("../../services/ReplicatedStorage/DalbitProfile/ProfileResult")
local ScreenMatrix = require("./screen_matrix")

local Kit = KitArg.load(...)
local D, T = Kit.Display, Kit.MoonPanel
local PHASE, KIND, ACT = MoonPaneRules.Phase, MoonPaneRules.Kind, MoonPaneRules.Act
local Role, BState, NoticeKind, Layout = HudNames.Role, HudNames.ButtonState, HudNames.NoticeKind, HudNames.PaneLayout
local RowKind, BodyKind = MoonItemPaneView.RowKind, MoonItemPaneView.BodyKind

local NAMES: MoonPaneRules.Names = {
	actions = Kit.Profile.Actions,
	giftTargets = ProfileResult.Names.GiftTargets,
	kinds = Kit.Store.Kinds,
	status = ProfileResult.Status,
	reason = ProfileResult.Reason,
}
-- the tiers' px, Kit.Display's Tier<Name>Size by name
local function tierPx(tier: string): number
	return D[D["Tier" .. tier .. "Size"] .. "TextSize"]
end
local PX: MoonItemPaneRules.TierPx = { title = tierPx("Title"), value = tierPx("Value"), meta = tierPx("Meta") }
local ACTION_PX, HEADING_PX = tierPx("Action"), tierPx("Heading")

-- the brief's sizes (item 170), by their ScreenMatrix names
local SIZES = {
	"1920x1080",
	"1510x855 capture",
	"1366x768",
	"1280x720",
	"1366x1024 touch",
	"1024x768 touch",
	"844x390 phone",
	"667x375 phone",
}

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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

-- ---------------------------------------------------------------- the fixtures (the boards' items)

local MINJI: MoonPaneRules.Recipient = { id = 2, name = "MINJI", user = "minji_k" }
local OTHERS: { MoonPaneRules.Recipient } = {
	MINJI,
	{ id = 3, name = "Minji", user = "minjiseoul" },
	{ id = 4, name = "Kimchi_Fried_Rice_20", user = "kfr_2100" },
}

local function item(over: { [string]: any }?): MoonPaneRules.PaneItem
	local it: MoonPaneRules.PaneItem = {
		key = "head_gat_2100",
		kind = KIND.Item,
		name = "GAT 2100",
		slot = "HEAD",
		slotWord = "HEAD",
		price = 450,
		currency = MoonPaneRules.Currency.Moon,
		owned = false,
		worn = false,
		saleable = true,
		giftable = true,
		equippable = true,
		equipWord = T.OnMe,
	}
	for k, v in (if over ~= nil then over else {}) :: { [string]: any } do
		(it :: any)[k] = v
	end
	return it
end

local function ctx(balance: number?, staff: boolean?): MoonPaneRules.Ctx
	return { now = 10, balance = if balance ~= nil then balance else 1240, staff = staff == true, others = OTHERS }
end

type Case = {
	name: string,
	item: MoonPaneRules.PaneItem,
	ctx: MoonPaneRules.Ctx,
	phase: MoonPaneRules.Phase?,
	to: MoonPaneRules.Recipient?,
	list: { MoonPaneRules.Recipient }?,
	chosen: number?,
}

local function machine(c: Case): MoonPaneRules.Machine
	local m = MoonPaneRules.new(NAMES, T)
	MoonPaneRules.reset(m, c.item.key)
	if c.phase ~= nil then
		local others = c.ctx
		if c.list ~= nil then
			others = table.clone(c.ctx)
			others.others = c.list
		end
		MoonPaneRules.force(m, c.phase, others, c.to, nil)
	end
	if c.chosen ~= nil then
		MoonPaneRules.choose(m, c.chosen)
	end
	return m
end

local function viewOf(c: Case): MoonItemPaneView.View
	return MoonItemPaneView.view(machine(c), c.item, c.ctx, T)
end

local moment = item({
	key = "drone_show",
	kind = KIND.Moment,
	name = "DRONE SHOW",
	slotWord = T.StoreMoment,
	price = 99,
	currency = MoonPaneRules.Currency.Robux,
	saleable = false,
	giftable = false,
	equippable = false,
	extras = {
		moments = {
			{
				key = "drone_show",
				name = "DRONE SHOW",
				price = "R$ 99",
				robux = 99,
				status = T.StoreFull,
				sale = false,
			},
		},
	} :: MoonStoreRules.Extras,
})

-- every state the boards draw (their letters), and the worst case's longest words
local CASES: { Case } = {
	{ name = "A can buy", item = item(), ctx = ctx() },
	{ name = "B short", item = item(), ctx = ctx(240) },
	{ name = "C owned", item = item({ owned = true }), ctx = ctx() },
	{ name = "C2 owned gift", item = item({ owned = true, from = "GIFT FROM MINJI", price = 300 }), ctx = ctx() },
	{ name = "D worn", item = item({ owned = true, worn = true }), ctx = ctx() },
	{ name = "E staff", item = item(), ctx = ctx(1240, true) },
	{ name = "E staff short", item = item({ name = "BANGJJA BRASS SET", price = 200 }), ctx = ctx(35, true) },
	{
		name = "F robux",
		item = item({ name = "MOON HALO", price = 199, currency = MoonPaneRules.Currency.Robux }),
		ctx = ctx(),
	},
	{
		name = "F2 no gift pass",
		item = item({
			name = "AURORA SCARF",
			price = 99,
			currency = MoonPaneRules.Currency.Robux,
			giftable = false,
			needsPass = true,
		}),
		ctx = ctx(),
	},
	{
		name = "G off sale",
		item = item({
			name = "STARLIGHT SHADES",
			price = 79,
			currency = MoonPaneRules.Currency.Robux,
			saleable = false,
		}),
		ctx = ctx(),
	},
	{ name = "H gift to", item = item(), ctx = ctx(), phase = PHASE.GiftList, chosen = MINJI.id },
	{ name = "H gift to, none picked", item = item(), ctx = ctx(), phase = PHASE.GiftList },
	{ name = "H2 no one here", item = item(), ctx = ctx(), phase = PHASE.GiftList, list = {} },
	{ name = "I buy confirm", item = item(), ctx = ctx(), phase = PHASE.Confirm },
	{ name = "J gift confirm", item = item(), ctx = ctx(), phase = PHASE.GiftConfirm, to = MINJI },
	{ name = "P buying", item = item(), ctx = ctx(), phase = PHASE.Pending },
	{ name = "P gifting", item = item(), ctx = ctx(), phase = PHASE.Pending, to = MINJI },
	{
		name = "C Roblox's prompt",
		item = item({ name = "MOON HALO", price = 199, currency = MoonPaneRules.Currency.Robux }),
		ctx = ctx(),
		phase = PHASE.Waiting,
	},
	{ name = "D bought", item = item(), ctx = ctx(), phase = PHASE.Bought },
	{ name = "Q failed", item = item(), ctx = ctx(), phase = PHASE.Failed },
	{ name = "R sent", item = item(), ctx = ctx(790), phase = PHASE.Sent, to = MINJI },
	{ name = "S left", item = item(), ctx = ctx(), phase = PHASE.Left, to = MINJI },
	{
		name = "O pack",
		item = item({
			key = "Moon1650",
			kind = KIND.Pack,
			name = "1,650 MOON",
			slotWord = T.StorePack,
			price = 249,
			currency = MoonPaneRules.Currency.Robux,
			equippable = false,
			adds = 1650,
		}),
		ctx = ctx(),
	},
	{ name = "L moment full", item = moment, ctx = ctx() },
	{
		name = "WORST confirm",
		item = item({ name = "CELADON MAKGEOLLI BOWL", slotWord = "CUP", price = T.MoonWidestPrice }),
		ctx = ctx(9999999),
		phase = PHASE.Confirm,
	},
	{
		name = "WORST gift confirm",
		item = item({ name = "CELADON MAKGEOLLI BOWL", slotWord = "CUP", price = T.MoonWidestPrice }),
		ctx = ctx(9999999),
		phase = PHASE.GiftConfirm,
		to = { id = 4, name = "Kimchi_Fried_Rice_20", user = "kfr_2100" },
	},
	{
		name = "WORST robux",
		item = item({
			name = "CELADON MAKGEOLLI BOWL",
			slotWord = "CUP",
			price = 10000,
			currency = MoonPaneRules.Currency.Robux,
		}),
		ctx = ctx(),
	},
}

local function case(name: string): Case
	for _, c in CASES do
		if c.name == name then
			return c
		end
	end
	error("no case " .. name)
end

-- ---------------------------------------------------------------- reading a view

local function words(b: MoonItemPaneView.Button): string
	local price = b.price
	if price == nil then
		return b.text
	end
	return string.format(T.RobuxActionFormat, b.text, AmountRules.plain(HudAmountRules.words(price, T)))
end

-- a row's buttons as "WORDS role[ main][ state]" strings, left to right
local function said(r: MoonItemPaneView.Row): string
	local parts: { string } = {}
	for _, b in { r.button, r.keep, r.commit } :: { MoonItemPaneView.Button? } do
		if b ~= nil then
			local s = words(b) .. " " .. b.role .. (if b.main then " main" else "")
			table.insert(parts, if b.state == BState.Rest then s else s .. " " .. b.state)
		end
	end
	local n = r.notice
	if n ~= nil then
		table.insert(parts, n.kind .. " " .. n.text)
	end
	return table.concat(parts, " | ")
end

local function stackSaid(v: MoonItemPaneView.View): string
	local rows: { string } = {}
	for _, r in v.stack do
		table.insert(rows, said(r))
	end
	return table.concat(rows, " / ")
end

local function metaSaid(v: MoonItemPaneView.View): string?
	local price = v.price
	local m = if price ~= nil then price.meta else nil
	if m == nil then
		return nil
	end
	local a = m.amount
	return if a ~= nil then m.word .. " " .. AmountRules.plain(HudAmountRules.words(a, T)) else m.word
end

local function moon(n: number): string
	return AmountRules.plain(
		HudAmountRules.words({ currency = HudNames.Currency.Moon, value = n, tier = HudNames.Tier.Meta }, T)
	)
end

-- ---------------------------------------------------------------- the states (the boards' letters)

local function expect(name: string, stack: string, meta: string?)
	local v = viewOf(case(name))
	eq(stackSaid(v), stack, name .. " stack")
	eq(metaSaid(v), meta, name .. " META line")
end

test("each state's stack and META line are its board's", function()
	local G, B, GM, EQ =
		T.Gift .. " Secondary", T.Buy .. " Spend main", T.GetMoon .. " Spend main", T.Equip .. " Primary"
	expect("A can buy", B .. " / " .. G, nil)
	expect("B short", GM .. " / " .. G .. " Unavailable", T.Need .. " " .. moon(210))
	expect("C owned", EQ .. " / " .. G, T.Owned)
	expect("C2 owned gift", EQ .. " / " .. G, T.Owned)
	expect("D worn", T.Worn .. " Secondary Lit / " .. G, T.Worn)
	-- a staff account's unowned item is any player's: BUY (or GET MOON while short) leads, never EQUIP (item 188.5)
	expect("E staff", B .. " / " .. G, nil)
	expect("E staff short", GM .. " / " .. G .. " Unavailable", T.Need .. " " .. moon(165))
	expect("F robux", T.Buy .. " R$ 199 Robux main / " .. T.Gift .. " R$ 199 Secondary", nil)
	expect("F2 no gift pass", T.Buy .. " R$ 99 Robux main / " .. T.ViewPass .. " Secondary", nil)
	expect("G off sale", NoticeKind.Info .. " " .. T.NotOnSale, nil)
	expect("H gift to", T.Cancel .. " Secondary | " .. T.Send .. " Spend main", nil)
	expect("H gift to, none picked", T.Cancel .. " Secondary | " .. T.Send .. " Spend main Unavailable", nil)
	expect("H2 no one here", T.Cancel .. " Secondary | " .. T.Send .. " Spend main Unavailable", nil)
	local pairSaid = T.Cancel .. " Secondary | " .. T.Confirm .. " Spend main"
	expect("I buy confirm", pairSaid, T.BalanceLeft .. " " .. moon(790))
	expect("J gift confirm", pairSaid, T.BalanceLeft .. " " .. moon(790))
	expect(
		"P buying",
		T.Cancel .. " Secondary Unavailable | " .. T.Confirm .. " Spend main Pending",
		T.BalanceLeft .. " " .. moon(790)
	)
	expect(
		"C Roblox's prompt",
		T.Buy .. " R$ 199 Robux main Pending / " .. T.Gift .. " R$ 199 Secondary Unavailable",
		nil
	)
	expect("D bought", NoticeKind.Done .. " " .. T.Bought .. " / " .. EQ, T.Owned)
	expect(
		"Q failed",
		NoticeKind.Failed .. " " .. T.DidntGoThrough .. " / " .. T.TryAgain .. " Spend main",
		T.YouHave .. " " .. moon(1240)
	)
	expect(
		"R sent",
		NoticeKind.Done .. " " .. string.format(T.SentToFormat, "MINJI") .. " / " .. G,
		T.YouHave .. " " .. moon(790)
	)
	expect(
		"S left",
		NoticeKind.Info .. " " .. string.format(T.LeftFormat, "MINJI") .. " / " .. T.PickAgain .. " Secondary",
		T.YouHave .. " " .. moon(1240)
	)
	expect("O pack", T.Buy .. " R$ 249 Robux main / " .. T.Gift .. " R$ 249 Secondary", T.Becomes .. " " .. moon(2890))
	expect("L moment full", T.Buy .. " R$ 99 Robux main Unavailable", T.StoreFull)
end)

-- item 188.5: ownership alone decides the main action, staff or not, at every balance
test("an item not owned never shows EQUIP, for any account at any balance", function()
	for _, c in CASES do
		if c.item.owned or c.phase == PHASE.Bought then
			continue
		end
		for _, staff in { false, true } do
			local cx = table.clone(c.ctx)
			cx.staff = staff
			local v = MoonItemPaneView.view(machine(c), c.item, cx, T)
			for _, b in MoonItemPaneView.buttons(v) do
				check(
					b.act ~= ACT.Equip,
					string.format("%s (staff %s): EQUIP on an item not owned", c.name, tostring(staff))
				)
			end
		end
	end
end)

test("the header asks while a spend is asked or sent; the body is the preview, the list or the queue", function()
	local i = viewOf(case("I buy confirm"))
	eq(i.header.title, string.format(T.QuestionBuyFormat, "GAT 2100"), "I title")
	eq(i.header.tag, "HEAD", "I tag")
	local j = viewOf(case("J gift confirm"))
	eq(j.header.title, string.format(T.QuestionGiftFormat, "MINJI"), "J title")
	eq(j.header.tag, string.format(T.UsernameFormat, "minji_k"), "J tag")
	eq(j.header.tagTyped, true, "J tag kept in its case")
	eq(viewOf(case("P buying")).header.title, i.header.title, "P keeps the question")
	eq(viewOf(case("A can buy")).header.title, "GAT 2100", "A title")
	eq(viewOf(case("C2 owned gift")).body.tag, "GIFT FROM MINJI", "C2's tag on the preview")
	local h = viewOf(case("H gift to"))
	eq(h.body.kind, BodyKind.List, "H's list")
	eq(h.body.heading, T.GiftHeading, "H's heading")
	local rows = assert(h.body.rows, "H's rows")
	eq(#rows, #OTHERS, "H's rows")
	eq(rows[1].state, HudNames.PickState.Selected, "MINJI picked")
	eq(rows[2].state, HudNames.PickState.Rest, "Minji not")
	eq(rows[1].detail, string.format(T.UsernameFormat, "minji_k"), "the @username")
	eq(assert(viewOf(case("H2 no one here")).body.empty, "H2's notice").text, T.NoOneHere, "H2's notice")
	eq(viewOf(case("L moment full")).body.kind, BodyKind.Queue, "L's queue")
	local gPrice = assert(assert(viewOf(case("G off sale")).price, "G's PriceBlock").price, "G's price")
	eq(gPrice.strength, HudNames.Strength.Dim, "G dim")
	eq(assert(viewOf(case("I buy confirm")).focus, "I focus").act, ACT.Confirm, "I focus on CONFIRM")
	eq(assert(viewOf(case("H gift to")).focus, "H focus").row, 1, "H focus on the first row")
	eq(viewOf(case("P buying")).focus, nil, "P: nothing to press")
end)

-- a role's tokens (Kit.Display's Button<Role><Token>), for ButtonRoles.oneFilled
local function tokens(look: HudNames.ButtonRole): ButtonRoles.Tokens
	local function at(token: string): any
		return D[ButtonRoles.attr(look, token)]
	end
	local Token = ButtonRoles.Token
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

test(
	"every state: one filled button at most, its slots at most, a pair's keep on the left, CONFIRM without its amount",
	function()
		for _, c in CASES do
			local v = viewOf(c)
			check(#v.stack <= T.ItemStackSlots, c.name .. ": more rows than slots")
			local choices: { ButtonRoles.Choice } = {}
			for _, b in MoonItemPaneView.buttons(v) do
				table.insert(choices, { role = b.role, main = b.main })
				if b.act == ACT.Confirm then
					eq(b.text, T.Confirm, c.name .. ": CONFIRM's words")
					eq(b.price, nil, c.name .. ": CONFIRM's amount")
				end
			end
			check(ButtonRoles.oneFilled(ButtonRoles.looks(choices), tokens), c.name .. ": two filled buttons")
			for _, r in v.stack do
				local keep = r.keep
				if r.kind == RowKind.Pair and keep ~= nil and keep.act == ACT.Cancel then
					eq(keep.role, Role.Secondary, c.name .. ": CANCEL's role")
				end
			end
		end
	end
)

test("GIFT TO: a row picked, then SEND confirms it; CANCEL closes the list", function()
	local it, cx = item(), ctx()
	local m = MoonPaneRules.new(NAMES, T)
	MoonPaneRules.reset(m, it.key)
	MoonPaneRules.force(m, PHASE.GiftList, cx, nil, nil)
	eq(MoonPaneRules.press(m, ACT.Send, it, cx), nil, "SEND with no row")
	eq(m.phase, PHASE.GiftList, "nothing picked: still the list")
	eq(MoonPaneRules.choose(m, 99), false, "a player not on the list")
	eq(MoonPaneRules.choose(m, MINJI.id), true, "MINJI picked")
	MoonPaneRules.press(m, ACT.Send, it, cx)
	eq(m.phase, PHASE.GiftConfirm, "SEND: the confirm")
	eq(assert(m.recipient, "a recipient").id, MINJI.id, "to MINJI")
	MoonPaneRules.reset(m, it.key)
	MoonPaneRules.force(m, PHASE.GiftList, cx, nil, nil)
	MoonPaneRules.press(m, ACT.Cancel, it, cx)
	eq(m.phase, PHASE.Browse, "CANCEL closes the list")
	eq(MoonPaneRules.choose(m, MINJI.id), false, "no pick outside the list")
end)

-- ---------------------------------------------------------------- the screen space

test("the pane's height is the boards' from Kit's tokens, one in every state", function()
	-- the wide pane: the header 44, 16, the preview 200, 32, the PriceBlock 40, 16, the stack 96, inside PanelPadding
	eq(MoonItemPaneRules.height(Layout.Tall, PX, D, T), 2 * 20 + 44 + 16 + 200 + 32 + 40 + 16 + 96, "Tall")
	eq(MoonItemPaneRules.height(Layout.Compact, PX, D, T), 212, "Compact (PhoneItem)")
	eq(MoonItemPaneRules.width(Layout.Tall, 0, D), 320, "Tall width")
	-- PhoneItem: 844 x 390's body 670 leaves the preview 358; 667 x 375's 555 leaves 243
	eq(MoonItemPaneRules.blocks(Layout.Compact, 670, PX, D, T).body.width, 358, "844 x 390 preview")
	eq(MoonItemPaneRules.blocks(Layout.Compact, 555, PX, D, T).body.width, 243, "667 x 375 preview")
end)

type Box = { name: string, x: number, y: number, width: number, height: number }

local function box(name: string, x: number, y: number, width: number, height: number): Box
	return { name = name, x = x, y = y, width = width, height = height }
end

-- a one-row text's width as shown (the HUD face's measured advances): every width the tests read
local function estimate(text: string, px: number): number
	return HudFontMetrics.width(text, px)
end

local function amountWidth(a: HudTypes.AmountSpec, px: number): number
	return estimate(AmountRules.plain(HudAmountRules.words(a, T)), px)
end

-- a button's words in its width: the words and ChipPaddingX each side
local function fitsButton(b: MoonItemPaneView.Button, width: number, what: string)
	local need = estimate(words(b), ACTION_PX) + 2 * D.ChipPaddingX
	check(need <= width, string.format("%s: %s needs %.0f px of %.0f", what, words(b), need, width))
end

-- the views' words' widths at HEADING (the track's Label-size words)
local VIEW_TEXTS = { estimate(T.OnTable, HEADING_PX), estimate(T.OnShow, HEADING_PX) }

-- the views' track as MoonPaneChrome stands it (MoonItemPaneRules.views): inside the preview, TrackPadding in, its
-- options' words fitting their pills, the item's scene framed above it
local function viewsFit(body: MoonItemPaneRules.Rect, what: string): MoonItemPaneRules.Views
	local f = MoonItemPaneRules.views(body.width, body.height, VIEW_TEXTS, D, T)
	local x = f.box
	check(
		x.x >= D.TrackPadding - 1e-6
			and x.y >= D.TrackPadding - 1e-6
			and x.x + x.width <= body.width - D.TrackPadding + 1e-6
			and x.y + x.height <= body.height - D.TrackPadding + 1e-6,
		string.format(
			"%s: the views' track (%d x %d) leaves a %d x %d preview",
			what,
			x.width,
			x.height,
			body.width,
			body.height
		)
	)
	for _, t in VIEW_TEXTS do
		check(t + 2 * f.padX <= x.width + 1e-6, what .. ": a view's words outgrow the track")
	end
	-- the item's scene ends TrackPadding above the track's top and keeps some of the preview (item 188.2)
	local scene = body.height - f.clear
	check(math.abs(scene + D.TrackPadding - x.y) < 1e-6, what .. ": the scene's foot isn't TrackPadding over the track")
	check(scene > 0, what .. ": the views' track leaves the item no room")
	return f
end

-- every shown element's box in a state, from the pane's blocks
local function boxes(v: MoonItemPaneView.View, b: MoonItemPaneRules.Blocks, compact: boolean, what: string): { Box }
	local out: { Box } = {}
	local h = b.header
	-- the header: BACK (compact), the title, the tag at the right edge
	local backW = if compact then math.max(D.ButtonHeight, estimate(T.Back, ACTION_PX) + 2 * D.ChipPaddingX) else 0
	local tag = v.header.tag
	local tagW = if tag ~= nil then estimate(tag, PX.meta) else 0
	local room = MoonItemPaneRules.titleRoom(h.width, backW, tagW, D)
	-- the title fills `room` on one line (a catalogue name fits at TITLE or one tier down: the test below; a longer one,
	-- a player's name or a question, is cut at its end by the PaneHeader)
	local x = h.x
	if backW > 0 then
		table.insert(out, box("BACK", x, h.y, backW, h.height))
		x += backW + D.RowGap
	end
	table.insert(out, box("title", x, h.y, room, h.height))
	if tag ~= nil then
		table.insert(out, box("tag", h.x + h.width - tagW, h.y, tagW, h.height))
	end
	-- the body: the preview's track inside it (TrackPadding in), or the list in its place
	table.insert(out, box("body", b.body.x, b.body.y, b.body.width, b.body.height))
	local inside = b.body.width - 2 * D.TrackPadding
	if v.body.kind == BodyKind.Preview then
		viewsFit(b.body, what)
		local bodyTag = v.body.tag
		check(bodyTag == nil or estimate(bodyTag, PX.meta) <= inside, what .. ": the preview's tag")
	end
	-- a list row's words are the ListRow's own to fit (a player's name, any length, is the component's to cut);
	-- the list itself is the body's box
	-- the PriceBlock's two lines
	local price = v.price
	local shown = if price ~= nil then price.price else nil
	if shown ~= nil then
		local w = amountWidth(shown, PX.value)
		check(w <= b.value.width, what .. ": the price")
		table.insert(out, box("price", b.value.x, b.value.y, w, b.value.height))
	end
	if price ~= nil then
		local m = price.meta
		if m ~= nil then
			local a = m.amount
			local mw = estimate(m.word, PX.meta) + (if a ~= nil then D.RowGap + amountWidth(a, PX.meta) else 0)
			check(mw <= b.meta.width, what .. ": the META line")
			table.insert(out, box("meta", b.meta.x, b.meta.y, mw, b.meta.height))
		end
	end
	-- the stack's rows in their slots
	for i, r in v.stack do
		local slot, halves = b.slots[i], b.halves[i]
		if r.kind == RowKind.One and r.button ~= nil then
			fitsButton(r.button, slot.width, what)
			table.insert(out, box("row " .. i, slot.x, slot.y, slot.width, slot.height))
		elseif r.kind == RowKind.Pair and r.keep ~= nil and r.commit ~= nil then
			fitsButton(r.keep, halves.left.width, what)
			fitsButton(r.commit, halves.right.width, what)
			table.insert(out, box("row " .. i .. " left", halves.left.x, halves.left.y, halves.left.width, slot.height))
			table.insert(
				out,
				box("row " .. i .. " right", halves.right.x, halves.right.y, halves.right.width, slot.height)
			)
		elseif r.notice ~= nil then
			local need = D.IconSmall + D.RowGap + estimate(r.notice.text, HEADING_PX)
			check(need <= slot.width, what .. ": the Notice " .. r.notice.text)
			table.insert(out, box("row " .. i, slot.x, slot.y, slot.width, slot.height))
		end
	end
	return out
end

local function overlap(a: Box, b: Box): boolean
	return a.x < b.x + b.width and b.x < a.x + a.width and a.y < b.y + b.height and b.y < a.y + a.height
end

-- the pane's place on a screen: its profile, its region (reference px in the panel), the panel's body and the
-- region in device px
type Placed = {
	profile: HudNames.PaneLayout,
	region: MoonItemPaneRules.Rect,
	body: MoonItemPaneRules.Rect,
	device: MoonItemPaneRules.Rect,
}

-- the disc column the compact boards draw beside the panel (PhoneItem, Tablet), as EdgeSlot stands it: the open
-- panel's own disc in one column at EdgeSlot.margin of the right inset and ScreenMargin x s, the panel the column's gap
-- short of it (TargetSpacing on a phone; MoonLayout.discColumn), in the viewport's device px
local function boardDiscs(sc: ScreenMatrix.Screen, insets: MoonLayout.Insets): MoonLayout.DiscColumn
	local s = MoonLayout.hudScale(sc.h, D)
	local guiW, guiH = sc.w - insets.left - insets.right, sc.h - insets.top - insets.bottom
	local phone = EdgeSlot.phone(sc.w, sc.h, D.PhoneShortSide)
	local column = MoonLayout.discColumn(guiW, guiH, s, 1, D, nil, insets.right, phone)
	return { left = column.left + insets.left, gap = column.gap }
end

local function place(sc: ScreenMatrix.Screen): Placed
	local insets = ScreenMatrix.insets(sc, D, T.TopbarReference)
	local mode: MoonLayout.Mode = MoonLayout.mode(sc.w, sc.h, D, T)
	local profile: HudNames.PaneLayout = MoonItemPaneRules.profile(mode)
	if profile == Layout.Tall then
		local p, s = MoonLayout.panelScale(sc.w, sc.h, D, T)
		local panelW = MoonLayout.panelWidth(sc.w, sc.h, D, T)
		local fullH = MoonLayout.fullHeight(sc.h, insets.top, p, D, T)
		local top = T.PanelChrome - D.PanelPadding
		local lane = MoonLayout.columns(panelW, T).pane
		local body = { x = panelW - D.PanelPadding - lane, y = top, width = lane, height = fullH - T.PanelChrome }
		local region = MoonItemPaneRules.region(profile, body, PX, D, T)
		local x0, y0 = MoonLayout.wideOrigin(insets, s, D)
		local device = {
			x = x0 + region.x * p,
			y = y0 + region.y * p,
			width = region.width * p,
			height = region.height * p,
		}
		return { profile = profile, region = region, body = body, device = device }
	end
	local rect = MoonLayout.compact(sc.h, insets, boardDiscs(sc, insets), D)
	local inset = T.CompactPadding + D.RingWidth
	local top = T.CompactChrome - T.CompactPadding - D.RingWidth
	local body =
		{ x = rect.x + inset, y = rect.y + top, width = rect.width - 2 * inset, height = rect.height - T.CompactChrome }
	local region = MoonItemPaneRules.region(profile, body, PX, D, T)
	return { profile = profile, region = region, body = body, device = region }
end

local function screen(name: string): ScreenMatrix.Screen
	for _, sc in ScreenMatrix.Screens do
		if sc.name == name then
			return sc
		end
	end
	error("no screen " .. name)
end

-- the phone boards' compact panel widths (PhoneItem's 698 at 844 x 390; ui-loop metric 1's 583 at 667 x 375) and their
-- disc, 44 px for ButtonSize x s; the boards hold to the whole px, so within half of one
local BOARD_WIDTHS: { [string]: number } = { ["844x390 phone"] = 698, ["667x375 phone"] = 583 }
local BOARD_DISC, BOARD_TOL = 44, 0.5

test(
	"phones: the compact panel the pane stands in reaches the boards' widths beside its lone disc (item 186)",
	function()
		for name, board in BOARD_WIDTHS do
			local sc = screen(name)
			local insets = ScreenMatrix.insets(sc, D, T.TopbarReference)
			local rect = MoonLayout.compact(sc.h, insets, boardDiscs(sc, insets), D)
			local rounding = D.ButtonSize * MoonLayout.hudScale(sc.h, D) - BOARD_DISC
			assert(
				rect.width + rounding >= board - BOARD_TOL,
				string.format("%s: the panel %.1f px wide, short of the board's %d", name, rect.width, board)
			)
			print(string.format("      %s: the panel %.1f px wide, the board %d", name, rect.width, board))
		end
	end
)

-- the header's width at each size of the matrix (the pane's blocks), and whether it holds BACK
local function headers(): { { name: string, width: number, back: boolean } }
	local out = {}
	for _, name in SIZES do
		local at = place(screen(name))
		local b = MoonItemPaneRules.blocks(at.profile, at.region.width, PX, D, T)
		table.insert(out, { name = name, width = b.header.width, back = at.profile == Layout.Compact })
	end
	return out
end

test(
	"every catalogue name fits the header's one line at TITLE or one tier down beside its slot word at every size",
	function()
		local down = assert(HudTypeRules.stepDown(HudNames.Tier.Title), "TITLE's step down")
		local downPx = D[D["Tier" .. down .. "Size"] .. "TextSize"]
		for _, h in headers() do
			local backW = if h.back
				then math.max(D.ButtonHeight, estimate(T.Back, ACTION_PX) + 2 * D.ChipPaddingX)
				else 0
			for _, it in Catalogue.List do
				local room = MoonItemPaneRules.titleRoom(h.width, backW, estimate(it.slot, PX.meta), D)
				local tier = HudTypeRules.fit(
					HudNames.Tier.Title,
					it.name,
					room,
					estimate,
					function(t: HudNames.Tier): number
						return D[D["Tier" .. t .. "Size"] .. "TextSize"]
					end
				)
				local px = if tier == HudNames.Tier.Title then PX.title else downPx
				local w = estimate(it.name, px)
				check(w <= room, string.format("%s: %s is %.0f px at %s in %.0f px", h.name, it.name, w, tier, room))
			end
		end
	end
)

-- item 188.2: the views' track fits its column or stacks, at any preview width, and stands over the item; the item's
-- scene is framed above it (the band `clear` at the preview's foot)
test("the views' track fits any preview: across, then tighter, then stacked; on the preview's Overlay layer", function()
	local seen: { [string]: boolean } = {}
	local height = MoonItemPaneRules.blocks(Layout.Compact, 555, PX, D, T).body.height
	-- down to the narrowest preview a stacked track fits: its widest words at the least padding, TrackPadding each side
	local least = math.ceil(math.max(VIEW_TEXTS[1], VIEW_TEXTS[2]) + 2 * (T.CompactTabPaddingXMin + D.TrackPadding))
	for w = 400, least, -1 do
		local f = viewsFit({ x = 0, y = 0, width = w, height = height }, string.format("a %d px preview", w))
		seen[if f.vertical then "stacked" elseif f.padX == T.TabPaddingX then "across" else "tighter"] = true
	end
	check(seen.across and seen.tighter and seen.stacked, "every layout of the views' track is reached")
	local L = MoonPreviewRules.Layer
	check(L.Overlay > L.View and L.Overlay > L.Title and L.Overlay > L.Glow, "the overlay stands over the item")
end)

-- item 188.3: the item stands on the pane's opaque backing, never on the world through the glass
test("the preview's backing is the Solid plate", function()
	eq(MoonItemPaneRules.Backing, "Solid", "the backing's plate role")
	check(D.PlateSolidTransparency < D.PlatePanelTransparency, "the Solid plate is the more opaque")
end)

test(
	"every state at every size: nothing overlaps, everything inside the pane, the pane inside its panel and screen",
	function()
		for _, name in SIZES do
			local sc = screen(name)
			local at = place(sc)
			local r, body = at.region, at.body
			print(
				string.format(
					"      %-18s %-7s pane %d x %d at (%d, %d)",
					name,
					at.profile,
					r.width,
					r.height,
					r.x,
					r.y
				)
			)
			check(
				r.x >= body.x and r.x + r.width <= body.x + body.width + 1e-6,
				name .. ": the pane's width in its body"
			)
			check(
				r.height <= body.height,
				string.format("%s: the pane %d tall in a body %d", name, r.height, body.height)
			)
			local d = at.device
			check(
				d.x >= 0 and d.y >= 0 and d.x + d.width <= sc.w and d.y + d.height <= sc.h,
				name .. ": off the screen"
			)
			local blocks = MoonItemPaneRules.blocks(at.profile, r.width, PX, D, T)
			local compact = at.profile == Layout.Compact
			local inner = if compact then 0 else D.PanelPadding
			for _, c in CASES do
				local what = name .. " " .. c.name
				local shown = boxes(viewOf(c), blocks, compact, what)
				for i, a in shown do
					check(
						a.x >= inner - 1e-6
							and a.y >= inner - 1e-6
							and a.x + a.width <= r.width - inner + 1e-6
							and a.y + a.height <= r.height - inner + 1e-6,
						what .. ": " .. a.name .. " leaves the pane"
					)
					for j = i + 1, #shown do
						check(not overlap(a, shown[j]), what .. ": " .. a.name .. " overlaps " .. shown[j].name)
					end
				end
				eq(MoonItemPaneRules.height(at.profile, PX, D, T), r.height, what .. ": the pane's height")
			end
		end
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_item_pane: " .. table.concat(failed, "; "))
end
