--!strict
-- Offline tests for the MOON panel's item pane, the pure part (brief 61 S4): studio/player/client/MoonPaneRules (the
-- machine) and MoonPaneView (what each state shows) on Kit's words and the profile server's Result names
-- (ProfileResult). Every States board state A to S is reached by its presses and answers and checked for its words,
-- button roles and focus target, written by hand from the boards
-- (docs/detail-notes/61/moon-ui/States.dc.html and the Phone* item boards) with item 109's correction (the price on
-- CONFIRM, the question line "BUY <NAME>?"): never two filled buttons in any state, CONFIRM's guard and BUYING's delay
-- on a passed-in clock, the answer timeout, GET MOON's and VIEW PASS's targets, STAFF and the gifting rules, a recipient
-- leaving, every failure reason's words, and the steps per task (note n1 "Steps"). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_pane.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local AmountRules = require("../client/AmountRules")
local ButtonRoles = require("../client/ButtonRoles")
local HudNames = require("../client/HudNames")
local KitArg = require("./kit_arg")
local MoonPaneRules = require("../client/MoonPaneRules")
local MoonPaneView = require("../client/MoonPaneView")
local ProfileResult = require("../../services/ReplicatedStorage/DalbitProfile/ProfileResult")

local Kit = KitArg.load(...)
local D, T = Kit.Display, Kit.MoonPanel
local ACT, PHASE, ROLE = MoonPaneRules.Act, MoonPaneRules.Phase, HudNames.ButtonRole
local STATUS, REASON = ProfileResult.Status, ProfileResult.Reason
local A = Kit.Profile.Actions

local NAMES: MoonPaneRules.Names = {
	actions = A,
	giftTargets = ProfileResult.Names.GiftTargets,
	kinds = Kit.Store.Kinds,
	status = STATUS,
	reason = REASON,
}

-- the boards' players: MINJI (@minji_k), Minji (@minjiseoul), a 20-letter name (@kfr_2100)
local MINJI: MoonPaneRules.Recipient = { id = 2, name = "MINJI", user = "minji_k" }
local MINJI2: MoonPaneRules.Recipient = { id = 3, name = "Minji", user = "minjiseoul" }
local LONG: MoonPaneRules.Recipient = { id = 4, name = "Kimchi_Fried_Rice_20", user = "kfr_2100" }

-- the boards' items: GAT 2100 at MOON 450, MOON HALO at R$ 199, STARLIGHT SHADES (no product yet), AURORA SCARF at R$ 99
local function gat(): MoonPaneRules.PaneItem
	return {
		key = "head_gat_2100",
		kind = MoonPaneRules.Kind.Item,
		name = "GAT 2100",
		slot = "HEAD",
		slotWord = "HEAD",
		line = "BLACK BRIMMED HAT, BRASS BAND",
		price = 450,
		currency = MoonPaneRules.Currency.Moon,
		owned = false,
		worn = false,
		saleable = true,
		giftable = true,
		equippable = false,
		equipWord = T.OnMe,
	}
end

local function robux(key: string, price: number, saleable: boolean, giftable: boolean, needsPass: boolean)
	local item = gat()
	item.key, item.price, item.currency = key, price, MoonPaneRules.Currency.Robux
	item.saleable, item.giftable, item.needsPass = saleable, giftable, needsPass
	return item
end

local function ctx(now: number, balance: number?, staff: boolean?): MoonPaneRules.Ctx
	return {
		now = now,
		balance = if balance ~= nil then balance else 1240,
		staff = staff == true,
		others = { MINJI, MINJI2, LONG },
	}
end

local function machine(item: MoonPaneRules.PaneItem): MoonPaneRules.Machine
	local m = MoonPaneRules.new(NAMES, T)
	MoonPaneRules.reset(m, item.key)
	return m
end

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

-- words compare as the screen reads them while there is no coin: each MOON amount its words (AmountRules.plain)
local function eq(actual: any, expected: any, what: string)
	if type(actual) == "string" then
		actual = AmountRules.plain(actual)
	end
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(value: any, what: string)
	if not value then
		error(what, 2)
	end
end

-- a button's role's tokens from Kit.Display (ButtonRoles.attr), as HudLook reads them
local function tokensOf(role: HudNames.ButtonRole): ButtonRoles.Tokens
	local T_ = ButtonRoles.Token
	local function at(token: string): any
		return D[ButtonRoles.attr(role, token)]
	end
	return {
		fill = at(T_.Fill),
		fillTransparency = at(T_.FillTransparency),
		textRest = at(T_.TextRest),
		textLit = at(T_.TextLit),
		ring = at(T_.Ring),
		ringTransparency = at(T_.RingTransparency),
		ringLitTransparency = at(T_.RingLitTransparency),
		focus = at(T_.Focus),
		height = at(T_.Height),
	}
end

-- every view checked holds at most one filled button (note n1)
local viewsChecked = 0
local function view(m: MoonPaneRules.Machine, item: MoonPaneRules.PaneItem, c: MoonPaneRules.Ctx, compact: boolean?)
	local v = MoonPaneView.view(m, item, c, T, compact == true)
	local roles: { HudNames.ButtonRole } = {}
	for _, r in v.rows do
		for _, b in r.buttons do
			table.insert(roles, b.role)
		end
	end
	if v.list ~= nil then
		for _, r in v.list.rows do
			for _, b in r.buttons do
				table.insert(roles, b.role)
			end
		end
	end
	truthy(ButtonRoles.oneFilled(roles, tokensOf), "two filled buttons in " .. v.phase)
	viewsChecked += 1
	return v
end

-- a row's one button (asserting it is the only one)
local function only(r: MoonPaneRules.Row): MoonPaneRules.Button
	eq(#r.buttons, 1, "buttons on " .. tostring(r.label))
	return r.buttons[1]
end

local function hasAct(v: MoonPaneRules.View, act: MoonPaneRules.Act): boolean
	for _, r in v.rows do
		for _, b in r.buttons do
			if b.act == act then
				return true
			end
		end
	end
	return false
end

test("browse (the Shop board): price, YOU HAVE, BUY the filled spend, GIFT a ring, focus on BUY", function()
	local item = gat()
	local m = machine(item)
	local v = view(m, item, ctx(0))
	local price = assert(v.price, "a price row")
	eq(price.words, "MOON 450", "price")
	eq(price.right, "YOU HAVE 1,240", "balance")
	eq(#v.rows, 2, "rows")
	eq(v.rows[1].label, "FOR YOU", "FOR YOU")
	eq(only(v.rows[1]).words, "BUY", "BUY")
	eq(only(v.rows[1]).role, ROLE.SpendMain, "BUY's role")
	eq(v.rows[2].label, "FOR SOMEONE HERE", "the gift row")
	eq(only(v.rows[2]).role, ROLE.Secondary, "GIFT's role")
	eq(only(v.rows[2]).lit, false, "GIFT at rest")
	eq((assert(v.focus, "v.focus is missing")).act, ACT.Buy, "focus")
	eq(MoonPaneView.letter(m, item, ctx(0)), "Browse", "letter")
end)

test("A: BUY becomes CONFIRM with its price, the question on its own row, CANCEL; the guard holds 0.4 s", function()
	local item = gat()
	local m = machine(item)
	eq(MoonPaneRules.press(m, ACT.Buy, item, ctx(10)), nil, "BUY sends nothing")
	eq(m.phase, PHASE.Confirm, "Confirm")
	local v = view(m, item, ctx(10))
	eq(v.price, nil, "the price is on CONFIRM, not a row")
	eq(v.rows[1].label, "BUY GAT 2100?", "the question (item 109, Q4)")
	eq(#v.rows[1].buttons, 0, "the question's row holds no button")
	eq(v.rows[2].label, "1,240 MOON LEAVES 790", "the LEAVES line on its own row")
	eq(#v.rows[2].buttons, 0, "no button beside it")
	eq(#v.rows[3].buttons, 2, "CANCEL and CONFIRM")
	local no, yes = v.rows[3].buttons[1], v.rows[3].buttons[2]
	eq(yes.words, "CONFIRM MOON 450", "CONFIRM reads the price, at the right end")
	eq(yes.role, ROLE.SpendMain, "CONFIRM's role")
	eq(yes.confirm, true, "CONFIRM's width is ConfirmWidth")
	eq(no.words, "CANCEL", "CANCEL")
	eq(no.role, ROLE.Tertiary, "CANCEL's role")
	eq((assert(v.focus, "v.focus is missing")).act, ACT.Confirm, "focus lands on CONFIRM")
	eq(MoonPaneView.letter(m, item, ctx(10)), "A", "letter")
	local guard = T.ConfirmGuardSeconds
	eq(MoonPaneRules.press(m, ACT.Confirm, item, ctx(10 + guard / 2)), nil, "a double click inside the guard")
	eq(m.phase, PHASE.Confirm, "still Confirm")
	local e = assert(MoonPaneRules.press(m, ACT.Confirm, item, ctx(10 + guard)), "CONFIRM after the guard")
	eq(e.action, A.Buy, "the Buy request")
	eq(e.a, item.key, "its item")
	eq(m.phase, PHASE.Pending, "Pending")
end)

test("A: CANCEL (B on a gamepad) returns to BUY with the focus on it", function()
	local item = gat()
	local m = machine(item)
	MoonPaneRules.press(m, ACT.Buy, item, ctx(0))
	MoonPaneRules.press(m, ACT.Cancel, item, ctx(1))
	eq(m.phase, PHASE.Browse, "Browse")
	eq((assert(view(m, item, ctx(1)).focus, "view(m, item, ctx(1)).focus is missing")).act, ACT.Buy, "focus on BUY")
end)

-- GAT 2100 confirmed at time 0 (Pending since the guard's end)
local function pending(): (MoonPaneRules.Machine, MoonPaneRules.PaneItem, number)
	local item = gat()
	local m = machine(item)
	MoonPaneRules.press(m, ACT.Buy, item, ctx(0))
	local at = T.ConfirmGuardSeconds
	MoonPaneRules.press(m, ACT.Confirm, item, ctx(at))
	return m, item, at
end

test("P: BUYING only after the pending delay, with its line; GIFT hidden; the timer's wakes", function()
	local m, item, at = pending()
	local early = view(m, item, ctx(at + T.PendingDelaySeconds / 2))
	eq(early.rows[1].label, "FOR YOU", "FOR YOU")
	eq(early.rows[1].status, nil, "no BUYING before the delay")
	truthy(not hasAct(early, ACT.Gift), "GIFT hides")
	eq(MoonPaneRules.wake(m, at), at + T.PendingDelaySeconds, "wake for BUYING")
	local later = view(m, item, ctx(at + T.PendingDelaySeconds))
	eq(later.rows[1].status, "BUYING", "BUYING")
	eq(later.rows[2].label, "WAITING FOR THE SERVER; NOTHING IS SPENT YET", "the pending line")
	truthy(not hasAct(later, ACT.Gift), "GIFT hides")
	eq(MoonPaneRules.wake(m, at + T.PendingDelaySeconds), at + T.BuyAnswerSeconds, "wake for the timeout")
	eq(MoonPaneView.letter(m, item, ctx(at)), "P", "letter")
end)

test("D: bought: OWNED and ALSO IN OWNED, EQUIP the one PRIMARY, GIFT; EQUIP sends the equip", function()
	local m, item, at = pending()
	item.equippable = true
	local ok = MoonPaneRules.answer(m, { action = A.Buy, status = STATUS.Ok, item = item.key }, item, ctx(at + 1))
	truthy(ok, "the answer applies")
	eq(m.phase, PHASE.Bought, "Bought")
	local v = view(m, item, ctx(at + 1))
	local price = assert(v.price, "v.price is missing")
	eq(price.words, "OWNED", "OWNED")
	eq(price.right, "ALSO IN OWNED", "ALSO IN OWNED")
	eq(v.rows[1].label, "ON ME", "ON ME")
	eq(only(v.rows[1]).words, "EQUIP", "EQUIP")
	eq(only(v.rows[1]).role, ROLE.Primary, "EQUIP's role")
	truthy(not hasAct(v, ACT.Buy), "BUY is gone")
	eq(only(v.rows[2]).act, ACT.Gift, "GIFT")
	eq((assert(v.focus, "v.focus is missing")).act, ACT.Equip, "focus on EQUIP")
	local e = assert(
		MoonPaneRules.press(m, ACT.Equip, item, ctx(at + 2)),
		"MoonPaneRules.press(m, ACT.Equip, item, ctx(at + 2)) is missing"
	)
	eq(e.action, A.Equip, "Equip")
	eq(e.a, "HEAD", "its slot")
	eq(e.b, item.key, "its item")
	eq(MoonPaneView.letter(m, item, ctx(at + 1)), "D", "letter")
end)

test("Q: failed: DIDN'T GO THROUGH, TRY AGAIN the filled spend, the reason's line; TRY AGAIN goes back to A", function()
	local m, item, at = pending()
	MoonPaneRules.answer(
		m,
		{ action = A.Buy, status = STATUS.Failed, item = item.key, reason = REASON.NotSaving },
		item,
		ctx(at + 1)
	)
	eq(m.phase, PHASE.Failed, "Failed")
	local v = view(m, item, ctx(at + 1))
	eq(v.rows[1].label, "DIDN'T GO THROUGH", "DIDN'T GO THROUGH")
	eq(only(v.rows[1]).words, "TRY AGAIN", "TRY AGAIN")
	eq(only(v.rows[1]).role, ROLE.SpendMain, "TRY AGAIN's role")
	eq(v.rows[2].label, T.Reason_NotSaving, "the reason")
	eq((assert(v.focus, "v.focus is missing")).act, ACT.TryAgain, "focus on TRY AGAIN")
	MoonPaneRules.press(m, ACT.TryAgain, item, ctx(at + 2))
	eq(m.phase, PHASE.Confirm, "back to A")
	eq(MoonPaneView.letter(m, item, ctx(at + 2)), "A", "letter")
end)

test("no answer: past BuyAnswerSeconds the server DIDN'T ANSWER; owned by then, it's D", function()
	local m, item, at = pending()
	eq(MoonPaneRules.tick(m, item, ctx(at + T.BuyAnswerSeconds / 2)), false, "inside the wait")
	truthy(MoonPaneRules.tick(m, item, ctx(at + T.BuyAnswerSeconds)), "the timeout")
	eq(m.phase, PHASE.Failed, "Failed")
	eq(
		view(m, item, ctx(at + T.BuyAnswerSeconds)).rows[2].label,
		"THE SERVER DIDN'T ANSWER; NO MOON WAS SPENT",
		"Q's line"
	)
	local m2, item2, at2 = pending()
	item2.owned = true
	MoonPaneRules.tick(m2, item2, ctx(at2 + T.BuyAnswerSeconds))
	eq(m2.phase, PHASE.Bought, "State shows it owned: bought")
end)

test("answers for another item or action are not this pane's", function()
	local m, item, at = pending()
	eq(MoonPaneRules.answer(m, { action = A.Buy, status = STATUS.Ok, item = "other" }, item, ctx(at)), false, "item")
	eq(
		MoonPaneRules.answer(m, { action = A.Gift, status = STATUS.Ok, item = item.key }, item, ctx(at)),
		false,
		"action"
	)
	eq(m.phase, PHASE.Pending, "still Pending")
end)

test(
	"C: a Robux BUY opens Roblox's prompt: WAITING, ROBLOX CONFIRMS THE PRICE, GIFT hidden; Pending stops the clock",
	function()
		local item = robux("head_moon_halo", 199, true, true, false)
		local m = machine(item)
		local browse = view(m, item, ctx(0))
		eq(only(browse.rows[1]).words, "BUY R$ 199", "BUY carries the R$ price")
		eq(only(browse.rows[1]).role, ROLE.RobuxMain, "the Robux main role")
		eq((assert(browse.price, "browse.price is missing")).right, nil, "no YOU HAVE on a Robux price")
		local e = assert(MoonPaneRules.press(m, ACT.Buy, item, ctx(0)), "BUY asks at once")
		eq(e.action, A.BuyRobux, "BuyRobux")
		eq(e.a, Kit.Store.Kinds.Item, "an item")
		eq(e.b, item.key, "its key")
		eq(m.phase, PHASE.Waiting, "Waiting")
		local v = view(m, item, ctx(0))
		eq((assert(v.price, "v.price is missing")).words, "R$ 199", "the price")
		eq((assert(v.price, "v.price is missing")).right, "ROBLOX CONFIRMS THE PRICE", "Roblox confirms")
		eq(v.rows[1].status, "WAITING", "WAITING")
		truthy(not hasAct(v, ACT.Gift), "GIFT hides")
		MoonPaneRules.answer(m, { action = A.BuyRobux, status = STATUS.Pending, item = item.key }, item, ctx(1))
		eq(MoonPaneRules.tick(m, item, ctx(1 + 10 * T.BuyAnswerSeconds)), false, "no clock while the prompt is open")
		eq(m.phase, PHASE.Waiting, "still Waiting")
		MoonPaneRules.answer(
			m,
			{ action = A.BuyRobux, status = STATUS.Failed, item = item.key, reason = REASON.Cancelled },
			item,
			ctx(2)
		)
		eq(m.phase, PHASE.Browse, "the prompt closed: back to the item")
		eq(MoonPaneView.letter(m, item, ctx(2)), "Browse", "letter")
	end
)

test("B: short of MOON: SHORT 210 MOON with GET MOON (to MOON PACKS), NEEDS MOON on the gift row", function()
	local item = gat()
	local m = machine(item)
	local v = view(m, item, ctx(0, 240))
	eq((assert(v.price, "v.price is missing")).right, "YOU HAVE 240", "balance")
	eq(v.rows[1].label, "SHORT 210 MOON", "the reason: SHORT and the shortfall, a MOON amount")
	eq(only(v.rows[1]).words, "GET MOON", "GET MOON")
	eq(only(v.rows[1]).role, ROLE.SpendMain, "GET MOON's role")
	eq(v.rows[2].label, "FOR SOMEONE HERE", "the gift row")
	eq(v.rows[2].status, "NEEDS MOON", "NEEDS MOON")
	eq(MoonPaneView.letter(m, item, ctx(0, 240)), "B", "letter")
	local e = assert(
		MoonPaneRules.press(m, ACT.GetMoon, item, ctx(0, 240)),
		"MoonPaneRules.press(m, ACT.GetMoon, item, ctx(0, 240)) is missing"
	)
	eq(e.kind, MoonPaneRules.EffectKind.Store, "a STORE hand-off")
	eq(e.target, MoonPaneRules.Store.Packs, "at MOON PACKS")
	eq(MoonPaneRules.press(m, ACT.Buy, item, ctx(0, 240)), nil, "no BUY while short")
	local phone = view(m, item, ctx(0, 240), true)
	local parts = assert(phone.rows[1].parts, "PhoneShort: one action row of parts")
	eq(parts[1].label, "SHORT 210 MOON", "PhoneShort: the MOON still needed beside GET MOON")
	eq(parts[2].status, "GIFT NEEDS MOON", "PhoneShort's gift cell: its words alone")
	eq(parts[2].label, nil, "no FOR SOMEONE HERE")
end)

test("E: not on sale: the price dimmed, NOT ON SALE YET at the right", function()
	local item = robux("face_starlight_shades", 79, false, false, false)
	local m = machine(item)
	local v = view(m, item, ctx(0))
	eq((assert(v.price, "v.price is missing")).dim, true, "the price dimmed")
	eq(v.rows[1].label, "FOR YOU", "FOR YOU")
	eq(v.rows[1].status, "NOT ON SALE YET", "the status")
	eq(#v.rows, 1, "no gift row")
	eq(MoonPaneView.letter(m, item, ctx(0)), "E", "letter")
end)

test("H1: a premium gift without the GIFT PASS: VIEW PASS (to GIFT PASS)", function()
	local item = robux("neck_aurora_scarf", 99, true, false, true)
	local m = machine(item)
	local v = view(m, item, ctx(0))
	eq(only(v.rows[1]).words, "BUY R$ 99", "BUY")
	eq(v.rows[2].label, "GIFT NEEDS GIFT PASS", "the reason")
	eq(only(v.rows[2]).words, "VIEW PASS", "VIEW PASS")
	eq(only(v.rows[2]).role, ROLE.Secondary, "VIEW PASS's role")
	eq(MoonPaneView.letter(m, item, ctx(0)), "H1", "letter")
	local e = assert(
		MoonPaneRules.press(m, ACT.ViewPass, item, ctx(0)),
		"MoonPaneRules.press(m, ACT.ViewPass, item, ctx(0)) is missing"
	)
	eq(e.target, MoonPaneRules.Store.GiftPass, "at GIFT PASS")
	local noPolicy = robux("neck_aurora_scarf", 99, true, false, false)
	eq(#view(machine(noPolicy), noPolicy, ctx(0)).rows, 1, "gifting off by policy: no gift row at all")
end)

-- GAT 2100 with GIFT TO open at time 0 and its list answered with `ids`
local function giftList(ids: { number }?): (MoonPaneRules.Machine, MoonPaneRules.PaneItem)
	local item = gat()
	local m = machine(item)
	local e = assert(MoonPaneRules.press(m, ACT.Gift, item, ctx(0)), "GIFT asks for the list")
	eq(e.action, ProfileResult.Names.GiftTargets, "GiftTargets")
	eq(e.a, item.key, "its item")
	eq(e.b, nil, "a MOON item has no kind")
	if ids ~= nil then
		MoonPaneRules.answer(
			m,
			{ action = ProfileResult.Names.GiftTargets, status = STATUS.Ok, item = item.key, targets = ids },
			item,
			ctx(0)
		)
	end
	return m, item
end

test(
	"F: GIFT TO: GIFT lit, BUY steps back to a Spend ring, names over @usernames with SEND; owners left out",
	function()
		local asking, item0 = giftList(nil)
		local wait = view(asking, item0, ctx(0))
		eq((assert(wait.list, "wait.list is missing")).empty, "WAITING", "WAITING while the list is asked for")
		local m, item = giftList({ MINJI.id, MINJI2.id, LONG.id })
		local v = view(m, item, ctx(0))
		eq(only(v.rows[1]).role, ROLE.SpendRing, "BUY steps back (SPEND RING)")
		eq(only(v.rows[2]).lit, true, "GIFT lit")
		local list = assert(v.list, "v.list is missing")
		eq(list.heading, "GIFT TO", "heading")
		eq(#list.rows, 3, "three players")
		eq(list.rows[1].label, "MINJI", "a name")
		eq(list.rows[1].user, "@minji_k", "its @username")
		eq(only(list.rows[1]).words, "SEND", "SEND")
		eq(only(list.rows[1]).role, ROLE.Secondary, "SEND's role")
		eq(list.rows[3].label, "Kimchi_Fried_Rice_20", "the 20-letter name as typed")
		local focus = assert(v.focus, "v.focus is missing")
		eq(focus.act, ACT.Send, "focus on the first SEND")
		eq(focus.target, MINJI.id, "MINJI's")
		eq(MoonPaneView.letter(m, item, ctx(0)), "F", "letter")
		local owners = giftList({ MINJI2.id })
		eq(
			#(assert(view(owners, item, ctx(0)).list, "view(owners, item, ctx(0)).list is missing")).rows,
			1,
			"the server's list: owners left out (item 123)"
		)
		MoonPaneRules.press(m, ACT.Gift, item, ctx(1))
		eq(m.phase, PHASE.Browse, "GIFT again closes the list")
	end
)

test("H2: nobody here without it: NO ONE HERE WITHOUT IT on its own row, the ITEM tier at 55% (BC-MOON-20)", function()
	local m, item = giftList({})
	local list = assert(view(m, item, ctx(0)).list, "the list")
	eq(list.empty, nil, "not at the heading's right")
	eq(#list.rows, 1, "a row of its own")
	eq(list.rows[1].label, "NO ONE HERE WITHOUT IT", "H2's words")
	eq(list.rows[1].tier, "Item", "the ITEM tier")
	eq(list.rows[1].strength, "Rest", "at 55%")
	eq(#list.rows[1].buttons, 0, "no button")
	eq(MoonPaneView.letter(m, item, ctx(0)), "H2", "letter")
end)

test("GiftTargets unanswered: the list falls back to everyone here (the caller warns)", function()
	local m, item = giftList(nil)
	truthy(MoonPaneRules.tick(m, item, ctx(T.BuyAnswerSeconds)), "the timeout")
	eq(m.fallback, true, "fallback")
	eq(
		#(assert(
				view(m, item, ctx(T.BuyAnswerSeconds)).list,
				"view(m, item, ctx(T.BuyAnswerSeconds)).list is missing"
			)).rows,
		3,
		"every other player"
	)
end)

test("G: SEND confirms the recipient by name and @username; CANCEL goes back to the list; CONFIRM gifts", function()
	local m, item = giftList({ MINJI.id, MINJI2.id })
	MoonPaneRules.press(m, ACT.Send, item, ctx(0), MINJI.id)
	eq(m.phase, PHASE.GiftConfirm, "GiftConfirm")
	local v = view(m, item, ctx(0))
	eq(v.rows[1].label, "GIFT TO MINJI?", "the question")
	eq(v.rows[1].user, "@minji_k", "the @username")
	eq(v.rows[2].label, "MOON 450 FROM YOUR 1,240", "the gift's line (BC-MOON-19, States G)")
	eq(v.rows[3].buttons[2].words, "CONFIRM MOON 450", "CONFIRM with the price")
	eq(v.rows[3].buttons[2].role, ROLE.SpendMain, "CONFIRM's role")
	eq((assert(v.focus, "v.focus is missing")).act, ACT.Confirm, "focus on CONFIRM")
	eq(MoonPaneView.letter(m, item, ctx(0)), "G", "letter")
	MoonPaneRules.press(m, ACT.Cancel, item, ctx(1))
	eq(m.phase, PHASE.GiftList, "back to the list")
	MoonPaneRules.press(m, ACT.Send, item, ctx(2), MINJI.id)
	eq(MoonPaneRules.press(m, ACT.Confirm, item, ctx(2)), nil, "the guard")
	local e = assert(
		MoonPaneRules.press(m, ACT.Confirm, item, ctx(2 + T.ConfirmGuardSeconds)),
		"MoonPaneRules.press(m, ACT.Confirm, item, ctx(2 + T.ConfirmGuardSeconds)) is missing"
	)
	eq(e.action, A.Gift, "Gift")
	eq(e.a, item.key, "its item")
	eq(e.b, MINJI.id, "to MINJI")
	eq(m.phase, PHASE.Pending, "Pending")
	eq(MoonPaneRules.press(m, ACT.Send, item, ctx(3), 99), nil, "a SEND to nobody listed does nothing")
end)

test("R: sent: SENT TO MINJI, DONE, the LEAVES line, FOR SOMEONE ELSE with GIFT; it stays", function()
	local m, item = giftList({ MINJI.id })
	MoonPaneRules.press(m, ACT.Send, item, ctx(0), MINJI.id)
	MoonPaneRules.press(m, ACT.Confirm, item, ctx(T.ConfirmGuardSeconds))
	MoonPaneRules.answer(
		m,
		{ action = A.Gift, status = STATUS.Sent, item = item.key, recipient = MINJI.id },
		item,
		ctx(1, 790)
	)
	eq(m.phase, PHASE.Sent, "Sent")
	local v = view(m, item, ctx(1, 790))
	eq(v.rows[1].label, "SENT TO MINJI", "SENT TO")
	eq(v.rows[1].user, "@minji_k", "@username")
	eq(v.rows[1].status, "DONE", "DONE")
	eq(v.rows[2].label, "1,240 MOON LEAVES 790", "LEAVES from the balance at CONFIRM")
	eq(v.rows[3].label, "FOR SOMEONE ELSE", "FOR SOMEONE ELSE")
	eq(only(v.rows[3]).act, ACT.Gift, "GIFT")
	eq(MoonPaneRules.tick(m, item, ctx(1000, 790)), false, "it stays until the item or tab changes")
	eq(MoonPaneView.letter(m, item, ctx(1, 790)), "R", "letter")
end)

test("back (B in the pane): A to BUY, G to the list, GIFT TO closed; nothing to step back from elsewhere", function()
	local item = gat()
	local m = machine(item)
	eq(MoonPaneRules.back(m, 0), false, "Browse: no step back, B closes the panel")
	MoonPaneRules.press(m, ACT.Buy, item, ctx(0))
	eq(MoonPaneRules.back(m, 1), true, "A steps back")
	eq(m.phase, PHASE.Browse, "to Browse")
	eq((assert(view(m, item, ctx(1)).focus, "the focus is missing")).act, ACT.Buy, "focus on BUY")
	local g, gItem = giftList({ MINJI.id, MINJI2.id })
	MoonPaneRules.press(g, ACT.Send, gItem, ctx(0), MINJI.id)
	eq(MoonPaneRules.back(g, 1), true, "G steps back")
	eq(g.phase, PHASE.GiftList, "to the list")
	eq(g.recipient, nil, "the recipient dropped")
	eq(MoonPaneRules.back(g, 2), true, "GIFT TO closes")
	eq(g.phase, PHASE.Browse, "to Browse")
	eq(g.targets, nil, "the list dropped")
	local p = pending()
	eq(MoonPaneRules.back(p, T.ConfirmGuardSeconds + 1), false, "P: in flight, no step back")
	eq(p.phase, PHASE.Pending, "still Pending")
end)

test("S: the recipient left: from G, and from the server's answer; PICK AGAIN reopens GIFT TO", function()
	local m, item = giftList({ MINJI.id, MINJI2.id })
	MoonPaneRules.press(m, ACT.Send, item, ctx(0), MINJI.id)
	truthy(MoonPaneRules.left(m, MINJI.id), "MINJI leaves during G")
	eq(m.phase, PHASE.Left, "Left")
	local v = view(m, item, ctx(1))
	eq(v.rows[1].label, "MINJI LEFT", "LEFT")
	eq(v.rows[1].user, "@minji_k", "@username")
	eq(only(v.rows[1]).words, "PICK AGAIN", "PICK AGAIN")
	eq(only(v.rows[1]).role, ROLE.Secondary, "PICK AGAIN's role")
	eq(v.rows[2].label, "NOTHING WAS SPENT", "nothing spent")
	eq((assert(v.focus, "v.focus is missing")).act, ACT.PickAgain, "focus")
	eq(MoonPaneView.letter(m, item, ctx(1)), "S", "letter")
	local e = assert(
		MoonPaneRules.press(m, ACT.PickAgain, item, ctx(2)),
		"MoonPaneRules.press(m, ACT.PickAgain, item, ctx(2)) is missing"
	)
	eq(e.action, ProfileResult.Names.GiftTargets, "the list asked for again")
	eq(m.phase, PHASE.GiftList, "GIFT TO")
	local m2, item2 = giftList({ MINJI.id })
	MoonPaneRules.press(m2, ACT.Send, item2, ctx(0), MINJI.id)
	MoonPaneRules.press(m2, ACT.Confirm, item2, ctx(T.ConfirmGuardSeconds))
	MoonPaneRules.answer(
		m2,
		{ action = A.Gift, status = STATUS.Left, item = item2.key, recipient = MINJI.id },
		item2,
		ctx(1)
	)
	eq(m2.phase, PHASE.Left, "the server's Left")
	local m3, item3 = giftList({ MINJI.id, MINJI2.id })
	truthy(MoonPaneRules.left(m3, MINJI2.id), "a listed player leaves F")
	eq(
		#(assert(view(m3, item3, ctx(0)).list, "view(m3, item3, ctx(0)).list is missing")).rows,
		1,
		"dropped from the list"
	)
end)

test("a Robux gift: CONFIRM R$ 199 in the Robux main role, then Roblox's prompt to that recipient", function()
	local item = robux("head_moon_halo", 199, true, true, false)
	local m = machine(item)
	local e = assert(
		MoonPaneRules.press(m, ACT.Gift, item, ctx(0)),
		"MoonPaneRules.press(m, ACT.Gift, item, ctx(0)) is missing"
	)
	eq(e.b, Kit.Store.Kinds.Item, "a Robux item's GiftTargets names its kind")
	MoonPaneRules.answer(
		m,
		{ action = ProfileResult.Names.GiftTargets, status = STATUS.Ok, item = item.key, targets = { MINJI.id } },
		item,
		ctx(0)
	)
	MoonPaneRules.press(m, ACT.Send, item, ctx(0), MINJI.id)
	local v = view(m, item, ctx(0))
	eq(#v.rows, 2, "no LEAVES line for Robux")
	eq(v.rows[2].buttons[2].words, "CONFIRM R$ 199", "CONFIRM R$")
	eq(v.rows[2].buttons[2].role, ROLE.RobuxMain, "the Robux main role")
	local sent = assert(
		MoonPaneRules.press(m, ACT.Confirm, item, ctx(T.ConfirmGuardSeconds)),
		"MoonPaneRules.press(m, ACT.Confirm, item, ctx(T.ConfirmGuardSeconds)) is missing"
	)
	eq(sent.action, A.BuyRobux, "BuyRobux")
	eq(sent.c, MINJI.id, "to MINJI")
	eq(m.phase, PHASE.Waiting, "Roblox's prompt")
	MoonPaneRules.answer(m, { action = A.BuyRobux, status = STATUS.Sent, item = item.key }, item, ctx(5))
	eq(m.phase, PHASE.Sent, "Sent")
end)

test("I: STAFF: EQUIP the PRIMARY, BUY a Spend ring, GIFT", function()
	local item = gat()
	item.equippable = true
	local m = machine(item)
	local v = view(m, item, ctx(0, 1240, true))
	eq(v.rows[1].label, "FOR STAFF", "FOR STAFF")
	eq(only(v.rows[1]).role, ROLE.Primary, "EQUIP")
	eq(only(v.rows[2]).role, ROLE.SpendRing, "BUY steps back (SPEND RING)")
	eq(only(v.rows[3]).act, ACT.Gift, "GIFT")
	eq((assert(v.focus, "v.focus is missing")).act, ACT.Equip, "focus on EQUIP")
	eq(MoonPaneView.letter(m, item, ctx(0, 1240, true)), "I", "letter")
	item.worn = true
	local worn = view(m, item, ctx(0, 1240, true))
	eq(only(worn.rows[1]).words, "WORN", "WORN")
	eq(only(worn.rows[1]).lit, true, "a lit SECONDARY")
	eq(only(worn.rows[1]).role, ROLE.Secondary, "WORN's role")
	eq(
		(assert(
			MoonPaneRules.press(m, ACT.Equip, item, ctx(1, 1240, true)),
			"MoonPaneRules.press(m, ACT.Equip, item, ctx(1, 1240, true)) is missing"
		)).b,
		nil,
		"WORN takes it off"
	)
end)

test("OWNED's pane (the Owned board): no price row, AT YOUR TABLE with EQUIP, no gift row", function()
	local item = gat()
	item.price, item.owned, item.giftable, item.equippable, item.equipWord = nil, true, false, true, T.AtYourTable
	local m = machine(item)
	local v = view(m, item, ctx(0))
	eq(v.price, nil, "no price row")
	eq(#v.rows, 1, "one row")
	eq(v.rows[1].label, "AT YOUR TABLE", "AT YOUR TABLE")
	eq(only(v.rows[1]).words, "EQUIP", "EQUIP")
	item.equippable = false
	eq(#view(m, item, ctx(0)).rows, 0, "a played item has no action")
end)

test("compact (PhoneItem): BUY and GIFT share one row with no labels", function()
	local item = gat()
	local v = view(machine(item), item, ctx(0), true)
	eq(#v.rows, 1, "one row")
	eq(v.rows[1].label, nil, "no label")
	eq(#v.rows[1].buttons, 2, "two buttons")
	eq(v.rows[1].buttons[1].act, ACT.Buy, "BUY first")
	eq(v.rows[1].buttons[2].act, ACT.Gift, "then GIFT")
end)

test("every failure reason has its words, and goes where the boards put it", function()
	for name in REASON do
		eq(type(T["Reason_" .. name]), "string", "Kit.MoonPanel.Reason_" .. name)
	end
	eq(type(T["Reason_" .. MoonPaneRules.NoAnswer]), "string", "Reason_NoAnswer")
	local back = { [REASON.Short] = true, [REASON.Owned] = true, [REASON.NoGiftPass] = true, [REASON.Cancelled] = true }
	for name in REASON do
		local m, item, at = pending()
		MoonPaneRules.answer(
			m,
			{ action = A.Buy, status = STATUS.Failed, item = item.key, reason = name },
			item,
			ctx(at)
		)
		eq(m.phase, if back[name] then PHASE.Browse else PHASE.Failed, name)
	end
	local m, item = giftList({ MINJI.id })
	MoonPaneRules.press(m, ACT.Send, item, ctx(0), MINJI.id)
	MoonPaneRules.press(m, ACT.Confirm, item, ctx(T.ConfirmGuardSeconds))
	MoonPaneRules.answer(
		m,
		{ action = A.Gift, status = STATUS.Failed, item = item.key, reason = REASON.RecipientOwns },
		item,
		ctx(1)
	)
	eq(m.phase, PHASE.Failed, "a refused gift")
	MoonPaneRules.press(m, ACT.TryAgain, item, ctx(2))
	eq(m.phase, PHASE.GiftList, "TRY AGAIN on a gift reopens GIFT TO")
end)

test("steps per task (note n1): buy 5, gift 6 taps from a closed panel", function()
	-- disc, slot, card are the tab's; the rest are the pane's presses that reach the request
	local OPEN_TO_CARD = 3
	local item = gat()
	local m = machine(item)
	local presses = 0
	local function press(act: MoonPaneRules.Act, now: number, target: number?): MoonPaneRules.Effect?
		presses += 1
		return MoonPaneRules.press(m, act, item, ctx(now), target)
	end
	press(ACT.Buy, 0)
	eq(
		(assert(press(ACT.Confirm, T.ConfirmGuardSeconds), "press(ACT.Confirm, T.ConfirmGuardSeconds) is missing")).action,
		A.Buy,
		"bought"
	)
	eq(OPEN_TO_CARD + presses, 5, "buy")
	MoonPaneRules.reset(m, item.key)
	presses = 0
	press(ACT.Gift, 0)
	MoonPaneRules.answer(
		m,
		{ action = ProfileResult.Names.GiftTargets, status = STATUS.Ok, item = item.key, targets = { MINJI.id } },
		item,
		ctx(0)
	)
	press(ACT.Send, 0, MINJI.id)
	eq(
		(assert(press(ACT.Confirm, T.ConfirmGuardSeconds), "press(ACT.Confirm, T.ConfirmGuardSeconds) is missing")).action,
		A.Gift,
		"gifted"
	)
	eq(OPEN_TO_CARD + presses, 6, "gift")
end)

-- R2-2 (board-check round 2a; Bangjja Brass in Studio, where the player is STAFF): STAFF short of MOON keep EQUIP the
-- one PRIMARY; GET MOON steps back to a SPEND RING as BUY does in state I, never a second filled button
test("I short of MOON: EQUIP the PRIMARY, GET MOON a SPEND RING (never two filled buttons)", function()
	local item = gat()
	item.equippable = true
	local v = view(machine(item), item, ctx(0, 35, true))
	eq(v.rows[1].label, "FOR STAFF", "FOR STAFF first")
	eq(only(v.rows[1]).role, ROLE.Primary, "EQUIP")
	eq(only(v.rows[2]).act, ACT.GetMoon, "GET MOON")
	eq(only(v.rows[2]).role, ROLE.SpendRing, "GET MOON steps back")
end)

-- BC-MOON-11 (States A, F, G, H2, R, S; PhoneConfirm, PhoneGiftConfirm): wide, the price row is gone in the confirms,
-- while GIFT TO is open, after SENT and after LEFT; compact keeps it above the confirm
test("the price row: wide, none in A, F, G, R, S; compact, kept above the confirm", function()
	local item = gat()
	local shown: { [string]: { wide: boolean, compact: boolean } } = {
		[PHASE.Browse] = { wide = true, compact = true },
		[PHASE.Confirm] = { wide = false, compact = true },
		[PHASE.GiftConfirm] = { wide = false, compact = true },
		[PHASE.GiftList] = { wide = false, compact = false },
		[PHASE.Sent] = { wide = false, compact = false },
		[PHASE.Left] = { wide = false, compact = false },
	}
	for phase, want in shown do
		local m = machine(item)
		MoonPaneRules.force(m, phase :: MoonPaneRules.Phase, ctx(0), MINJI)
		eq(view(m, item, ctx(0), false).price ~= nil, want.wide, phase .. " wide")
		eq(view(m, item, ctx(0), true).price ~= nil, want.compact, phase .. " compact")
	end
end)

-- BC-MOON-12 (States C, H1, H2, M, O, Store; PhoneShort): a Robux spend and GET MOON are 160 px; CONFIRM its own
-- width; every other button MainButtonWidth or its words' room
local BOARD_SPEND_W = 160
test("button widths: BUY R$ n and GET MOON 160, CONFIRM ConfirmWidth, GIFT MainButtonWidth", function()
	local halo = robux("halo", 199, true, true, false)
	local v = view(machine(halo), halo, ctx(0))
	eq(MoonPaneView.buttonWidth(only(v.rows[1]), T, D), BOARD_SPEND_W, "BUY R$ 199")
	eq(MoonPaneView.buttonWidth(only(v.rows[2]), T, D), T.MainButtonWidth, "GIFT")
	local short = view(machine(gat()), gat(), ctx(0, 240))
	eq(MoonPaneView.buttonWidth(only(short.rows[1]), T, D), BOARD_SPEND_W, "GET MOON")
	local m = machine(gat())
	MoonPaneRules.press(m, ACT.Buy, gat(), ctx(0))
	local a = view(m, gat(), ctx(0))
	eq(MoonPaneView.buttonWidth(a.rows[#a.rows].buttons[2], T, D), T.ConfirmWidth, "CONFIRM")
	eq(MoonPaneView.buttonWidth(a.rows[#a.rows].buttons[1], T, D), T.MainButtonWidth, "CANCEL")
end)

-- BC-MOON-2 (States A, F, G, H2, R, S; PhoneConfirm, PhoneGiftConfirm): the confirm, SENT and LEFT stand in the
-- highlight box (the GIFT TO list always does); the browse rows never
test("the highlight box: A, G, R and S hold their rows in it; browse, P and Q don't", function()
	local item = gat()
	local boxed: { [string]: boolean } = {
		[PHASE.Confirm] = true,
		[PHASE.GiftConfirm] = true,
		[PHASE.Sent] = true,
		[PHASE.Left] = true,
		[PHASE.Browse] = false,
		[PHASE.Pending] = false,
		[PHASE.Failed] = false,
		[PHASE.GiftList] = false,
	}
	for phase, want in boxed do
		local m = machine(item)
		MoonPaneRules.force(m, phase :: MoonPaneRules.Phase, ctx(0), MINJI)
		for _, compact in { false, true } do
			eq(view(m, item, ctx(0), compact).boxed, want, phase .. (if compact then " compact" else " wide"))
		end
	end
end)

-- BC-MOON-16 (the Inputs board, note n1 "Inputs"): while the last input is a gamepad the preview's hint is RS TURN and,
-- with two views, Y ON ME OR ON SHOW, in place of DRAG TO TURN; the tab track's caps are LB and RB
test("the turn hint: DRAG TO TURN, or RS TURN and Y ON ME OR ON SHOW on a gamepad", function()
	local mouse = MoonPaneView.hint(false, { T.OnMe, T.OnShow }, T)
	eq(#mouse, 1, "mouse: one part")
	eq(mouse[1].cap, nil, "mouse: no cap")
	eq(mouse[1].words, "DRAG TO TURN", "mouse: DRAG TO TURN")
	local pad = MoonPaneView.hint(true, { T.OnMe, T.OnShow }, T)
	eq(#pad, 2, "pad: two parts")
	eq(pad[1].cap, "RS", "pad: RS")
	eq(pad[1].words, "TURN", "pad: TURN")
	eq(pad[2].cap, "Y", "pad: Y")
	eq(pad[2].words, "ON ME OR ON SHOW", "pad: ON ME OR ON SHOW")
	eq(MoonPaneView.hint(true, { T.OnTable, T.OnShow }, T)[2].words, "ON TABLE OR ON SHOW", "a table item")
	eq(#MoonPaneView.hint(true, { T.OnShow }, T), 1, "one view: RS TURN alone")
	eq(T.TabBackCap, "LB", "LB")
	eq(T.TabNextCap, "RB", "RB")
	eq(T.ViewKey, "ButtonY", "Y toggles the views")
end)

test("a Studio fixture's forced state, and BuyAnswerSeconds past the request gap", function()
	local item = gat()
	local m = machine(item)
	MoonPaneRules.force(m, PHASE.Left, ctx(0), MINJI, nil)
	eq(MoonPaneView.letter(m, item, ctx(0)), "S", "forced S")
	MoonPaneRules.force(m, PHASE.Failed, ctx(0), nil, REASON.Short)
	eq(view(m, item, ctx(0)).rows[2].label, T.Reason_Short, "forced Q with its reason")
	truthy(T.BuyAnswerSeconds > T.RequestGap, "past the request gap")
	truthy(viewsChecked > 20, "the views were checked for two filled buttons")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_pane: " .. table.concat(failed, "; "))
end
