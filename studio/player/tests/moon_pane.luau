--!strict
-- Offline tests for the MOON panel's item pane's machine (brief 61 S4, items 109, 123 and 170):
-- studio/player/client/MoonPaneRules on Kit's timing and the profile server's Result names (ProfileResult), with the
-- view each state reaches read through MoonItemPaneView (its board checks are studio/player/tests/moon_item_pane.luau's).
-- Every state is reached by its presses, answers and clock: CONFIRM's guard and BUYING's delay on a passed-in clock, the
-- answer timeout, GET MOON's and VIEW PASS's targets, the GIFT TO list (asked, answered, fallen back, a row picked, SEND),
-- a recipient leaving, a Robux gift through Roblox's prompt, every failure reason's place, B's step back, a Studio
-- fixture's forced state and the steps per task (note n1 "Steps"). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/moon_pane.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local KitArg = require("./kit_arg")
local MoonPaneRules = require("../client/MoonPaneRules")
local MoonItemPaneView = require("../client/MoonItemPaneView")
local ProfileResult = require("../../services/ReplicatedStorage/DalbitProfile/ProfileResult")

local Kit = KitArg.load(...)
local T = Kit.MoonPanel
local ACT, PHASE = MoonPaneRules.Act, MoonPaneRules.Phase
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

local function view(m: MoonPaneRules.Machine, item: MoonPaneRules.PaneItem, c: MoonPaneRules.Ctx)
	return MoonItemPaneView.view(m, item, c, T)
end

-- the acts of the view's stack buttons, top to bottom and left to right, each with its state when not at rest
local function acts(v: MoonItemPaneView.View): string
	local out: { string } = {}
	for _, b in MoonItemPaneView.buttons(v) do
		table.insert(out, if b.state == "Rest" then b.act else b.act .. " " .. b.state)
	end
	return table.concat(out, ", ")
end

local function focusAct(v: MoonItemPaneView.View): string?
	local f = v.focus
	return if f ~= nil then f.act else nil
end

test("browse: BUY then GIFT, the focus on BUY", function()
	local item = gat()
	local v = view(machine(item), item, ctx(0))
	eq(acts(v), "Buy, Gift", "the stack")
	eq(focusAct(v), ACT.Buy, "focus")
end)

test("A: BUY goes to CONFIRM; the guard holds ConfirmGuardSeconds; CONFIRM sends the Buy", function()
	local item = gat()
	local m = machine(item)
	eq(MoonPaneRules.press(m, ACT.Buy, item, ctx(10)), nil, "BUY sends nothing")
	eq(m.phase, PHASE.Confirm, "Confirm")
	local v = view(m, item, ctx(10))
	eq(acts(v), "Cancel, Confirm", "CANCEL | CONFIRM")
	eq(focusAct(v), ACT.Confirm, "focus lands on CONFIRM")
	local guard = T.ConfirmGuardSeconds
	eq(MoonPaneRules.press(m, ACT.Confirm, item, ctx(10 + guard / 2)), nil, "a double click inside the guard")
	eq(m.phase, PHASE.Confirm, "still Confirm")
	local e = assert(MoonPaneRules.press(m, ACT.Confirm, item, ctx(10 + guard)), "CONFIRM after the guard")
	eq(e.action, A.Buy, "the Buy request")
	eq(e.a, item.key, "its item")
	eq(m.phase, PHASE.Pending, "Pending")
end)

test("A: CANCEL returns to the item with the focus on BUY", function()
	local item = gat()
	local m = machine(item)
	MoonPaneRules.press(m, ACT.Buy, item, ctx(0))
	MoonPaneRules.press(m, ACT.Cancel, item, ctx(1))
	eq(m.phase, PHASE.Browse, "Browse")
	eq(focusAct(view(m, item, ctx(1))), ACT.Buy, "focus on BUY")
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

test("P: CONFIRM pends and CANCEL takes no press; the timer wakes for BUYING's delay, then the timeout", function()
	local m, item, at = pending()
	eq(acts(view(m, item, ctx(at))), "Cancel Unavailable, Confirm Pending", "the pair")
	eq(MoonPaneRules.wake(m, at), at + T.PendingDelaySeconds, "wake for BUYING")
	eq(MoonPaneRules.wake(m, at + T.PendingDelaySeconds), at + T.BuyAnswerSeconds, "wake for the timeout")
	eq(MoonPaneRules.back(m, at + 1), false, "in flight: no step back")
end)

test("D: bought: BOUGHT, then EQUIP; EQUIP sends the equip", function()
	local m, item, at = pending()
	item.equippable = true
	truthy(
		MoonPaneRules.answer(m, { action = A.Buy, status = STATUS.Ok, item = item.key }, item, ctx(at + 1)),
		"applies"
	)
	eq(m.phase, PHASE.Bought, "Bought")
	local v = view(m, item, ctx(at + 1))
	eq(assert(v.stack[1].notice, "a Notice").text, T.Bought, "BOUGHT")
	eq(acts(v), "Equip", "EQUIP")
	local e = assert(MoonPaneRules.press(m, ACT.Equip, item, ctx(at + 2)), "EQUIP asks")
	eq(e.action, A.Equip, "Equip")
	eq(e.a, "HEAD", "its slot")
	eq(e.b, item.key, "its item")
end)

test("Q: failed: DIDN'T GO THROUGH, then TRY AGAIN, which goes back to A", function()
	local m, item, at = pending()
	MoonPaneRules.answer(
		m,
		{ action = A.Buy, status = STATUS.Failed, item = item.key, reason = REASON.NotSaving },
		item,
		ctx(at + 1)
	)
	eq(m.phase, PHASE.Failed, "Failed")
	local v = view(m, item, ctx(at + 1))
	eq(assert(v.stack[1].notice, "a Notice").text, T.DidntGoThrough, "DIDN'T GO THROUGH")
	eq(focusAct(v), ACT.TryAgain, "focus on TRY AGAIN")
	MoonPaneRules.press(m, ACT.TryAgain, item, ctx(at + 2))
	eq(m.phase, PHASE.Confirm, "back to A")
end)

test("no answer: past BuyAnswerSeconds it failed; owned by then, it's bought", function()
	local m, item, at = pending()
	eq(MoonPaneRules.tick(m, item, ctx(at + T.BuyAnswerSeconds / 2)), false, "inside the wait")
	truthy(MoonPaneRules.tick(m, item, ctx(at + T.BuyAnswerSeconds)), "the timeout")
	eq(m.phase, PHASE.Failed, "Failed")
	eq(m.reason, MoonPaneRules.NoAnswer, "the server didn't answer")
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

test("C: a Robux BUY opens Roblox's prompt: BUY pends; Pending stops the clock; Cancelled goes back", function()
	local item = robux("head_moon_halo", 199, true, true, false)
	local m = machine(item)
	local e = assert(MoonPaneRules.press(m, ACT.Buy, item, ctx(0)), "BUY asks at once")
	eq(e.action, A.BuyRobux, "BuyRobux")
	eq(e.a, Kit.Store.Kinds.Item, "an item")
	eq(e.b, item.key, "its key")
	eq(m.phase, PHASE.Waiting, "Waiting")
	eq(acts(view(m, item, ctx(0))), "Buy Pending, Gift Unavailable", "BUY pends")
	MoonPaneRules.answer(m, { action = A.BuyRobux, status = STATUS.Pending, item = item.key }, item, ctx(1))
	eq(MoonPaneRules.tick(m, item, ctx(1 + 10 * T.BuyAnswerSeconds)), false, "no clock while the prompt is open")
	MoonPaneRules.answer(
		m,
		{ action = A.BuyRobux, status = STATUS.Failed, item = item.key, reason = REASON.Cancelled },
		item,
		ctx(2)
	)
	eq(m.phase, PHASE.Browse, "the prompt closed: back to the item")
end)

test("B: short of MOON: GET MOON opens STORE at MOON PACKS; no BUY", function()
	local item = gat()
	local m = machine(item)
	eq(acts(view(m, item, ctx(0, 240))), "GetMoon, Gift Unavailable", "GET MOON, GIFT unavailable")
	local e = assert(MoonPaneRules.press(m, ACT.GetMoon, item, ctx(0, 240)), "GET MOON hands off")
	eq(e.kind, MoonPaneRules.EffectKind.Store, "a STORE hand-off")
	eq(e.target, MoonPaneRules.Store.Packs, "at MOON PACKS")
	eq(MoonPaneRules.press(m, ACT.Buy, item, ctx(0, 240)), nil, "no BUY while short")
end)

test("H1: a premium gift without the GIFT PASS: VIEW PASS opens STORE at the GIFT PASS", function()
	local item = robux("face_aurora_scarf", 99, true, false, true)
	local m = machine(item)
	eq(acts(view(m, item, ctx(0))), "Buy, ViewPass", "BUY R$ 99, VIEW PASS")
	local e = assert(MoonPaneRules.press(m, ACT.ViewPass, item, ctx(0)), "VIEW PASS hands off")
	eq(e.target, MoonPaneRules.Store.GiftPass, "at GIFT PASS")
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

test("loss of MOON gifts clears target requests, fallback, selections and confirmation", function()
	local m, item = giftList(nil)
	item.giftable = false
	MoonPaneRules.reconcile(m, item)
	eq(m.phase, PHASE.Browse, "closed")
	eq(m.asking, false, "no request")
	eq(
		MoonPaneRules.answer(
			m,
			{ action = ProfileResult.Names.GiftTargets, status = STATUS.Ok, item = item.key, targets = { MINJI.id } },
			item,
			ctx(0)
		),
		false,
		"late answer"
	)
	MoonPaneRules.tick(m, item, ctx(T.BuyAnswerSeconds))
	eq(m.targets, nil, "no fallback")
	eq(MoonPaneRules.press(m, ACT.Gift, item, ctx(0)), nil, "no request")
	eq(string.find(acts(view(m, item, ctx(0))), ACT.Gift), nil, "no button")
	local list, shown = giftList(nil)
	MoonPaneRules.tick(list, shown, ctx(T.BuyAnswerSeconds))
	MoonPaneRules.choose(list, MINJI.id)
	shown.giftable = false
	MoonPaneRules.press(list, ACT.Send, shown, ctx(T.BuyAnswerSeconds))
	eq(list.fallback, false, "fallback cleared")
	eq(list.chosen, nil, "selection cleared")
	eq(list.phase, PHASE.Browse, "send blocked")
	local review, current = giftList({ MINJI.id })
	MoonPaneRules.press(review, ACT.Send, current, ctx(0), MINJI.id)
	current.giftable = false
	eq(MoonPaneRules.press(review, ACT.Confirm, current, ctx(T.ConfirmGuardSeconds)), nil, "confirm blocked")
	eq(review.recipient, nil, "recipient cleared")
end)

test("loss of MOON gifts keeps a submitted gift until its result", function()
	local m, item = giftList({ MINJI.id })
	MoonPaneRules.press(m, ACT.Send, item, ctx(0), MINJI.id)
	MoonPaneRules.press(m, ACT.Confirm, item, ctx(T.ConfirmGuardSeconds))
	item.giftable = false
	MoonPaneRules.reconcile(m, item)
	eq(m.action, A.Gift, "pending")
	eq(assert(m.recipient).id, MINJI.id, "recipient retained")
	truthy(
		MoonPaneRules.answer(m, { action = A.Gift, status = STATUS.Left, item = item.key }, item, ctx(1)),
		"terminal"
	)
	eq(m.phase, PHASE.Left, "left")
	eq(MoonPaneRules.press(m, ACT.PickAgain, item, ctx(1)), nil, "cannot reopen")
	eq(#MoonItemPaneView.buttons(view(m, item, ctx(1))), 0, "no retry button")
end)

test("H: GIFT TO: the server's list (owners left out), a row picked, SEND confirms it; GIFT again closes it", function()
	local asking, item0 = giftList(nil)
	eq(view(asking, item0, ctx(0)).body.rows, nil, "no rows while the list is asked for")
	local m, item = giftList({ MINJI.id, LONG.id })
	local v = view(m, item, ctx(0))
	eq(#assert(v.body.rows, "rows"), 2, "the server's list")
	eq(acts(v), "Cancel, Send Unavailable", "SEND waits for a row")
	eq(assert(v.focus, "focus").row, 1, "focus on the first row")
	truthy(MoonPaneRules.choose(m, LONG.id), "a row picked")
	eq(acts(view(m, item, ctx(0))), "Cancel, Send", "SEND takes a press")
	MoonPaneRules.press(m, ACT.Send, item, ctx(0))
	eq(m.phase, PHASE.GiftConfirm, "the confirm")
	eq(assert(m.recipient, "a recipient").id, LONG.id, "to the row picked")
	local again = giftList({ MINJI.id })
	MoonPaneRules.press(again, ACT.Gift, item, ctx(1))
	eq(again.phase, PHASE.Browse, "GIFT again closes the list")
end)

test("H2: nobody here without it: the Notice in the list's place", function()
	local m, item = giftList({})
	eq(assert(view(m, item, ctx(0)).body.empty, "the Notice").text, T.NoOneHere, "NO ONE HERE")
end)

test("GiftTargets unanswered: the list falls back to everyone here (the caller warns)", function()
	local m, item = giftList(nil)
	truthy(MoonPaneRules.tick(m, item, ctx(T.BuyAnswerSeconds)), "the timeout")
	eq(m.fallback, true, "fallback")
	eq(#assert(view(m, item, ctx(T.BuyAnswerSeconds)).body.rows, "rows"), 3, "every other player")
end)

test("J: the gift's confirm: CANCEL back to the list; CONFIRM gifts after the guard", function()
	local m, item = giftList({ MINJI.id, MINJI2.id })
	MoonPaneRules.press(m, ACT.Send, item, ctx(0), MINJI.id)
	eq(m.phase, PHASE.GiftConfirm, "GiftConfirm")
	eq(view(m, item, ctx(0)).header.title, string.format(T.QuestionGiftFormat, MINJI.name), "the question")
	MoonPaneRules.press(m, ACT.Cancel, item, ctx(1))
	eq(m.phase, PHASE.GiftList, "back to the list")
	MoonPaneRules.press(m, ACT.Send, item, ctx(2), MINJI.id)
	eq(MoonPaneRules.press(m, ACT.Confirm, item, ctx(2)), nil, "the guard")
	local e = assert(MoonPaneRules.press(m, ACT.Confirm, item, ctx(2 + T.ConfirmGuardSeconds)), "CONFIRM gifts")
	eq(e.action, A.Gift, "Gift")
	eq(e.a, item.key, "its item")
	eq(e.b, MINJI.id, "to MINJI")
	eq(m.phase, PHASE.Pending, "Pending")
	eq(MoonPaneRules.press(m, ACT.Send, item, ctx(3), 99), nil, "a SEND to nobody listed does nothing")
end)

test("R: sent: SENT TO MINJI, then GIFT for another; it stays", function()
	local m, item = giftList({ MINJI.id })
	MoonPaneRules.press(m, ACT.Send, item, ctx(0), MINJI.id)
	MoonPaneRules.press(m, ACT.Confirm, item, ctx(T.ConfirmGuardSeconds))
	MoonPaneRules.answer(
		m,
		{ action = A.Gift, status = STATUS.Sent, item = item.key, recipient = MINJI.id },
		item,
		ctx(1)
	)
	eq(m.phase, PHASE.Sent, "Sent")
	local v = view(m, item, ctx(1, 790))
	eq(assert(v.stack[1].notice, "a Notice").text, string.format(T.SentToFormat, MINJI.name), "SENT TO MINJI")
	eq(acts(v), "Gift", "GIFT")
	eq(MoonPaneRules.tick(m, item, ctx(1000, 790)), false, "it stays until the item or tab changes")
end)

test(
	"back (B in the pane): A to the item, J to the list, GIFT TO closed; nothing to step back from elsewhere",
	function()
		local item = gat()
		local m = machine(item)
		eq(MoonPaneRules.back(m, 0), false, "browsing: no step back, B closes the panel")
		MoonPaneRules.press(m, ACT.Buy, item, ctx(0))
		eq(MoonPaneRules.back(m, 1), true, "A steps back")
		eq(m.phase, PHASE.Browse, "to the item")
		local g, gItem = giftList({ MINJI.id })
		MoonPaneRules.press(g, ACT.Send, gItem, ctx(0), MINJI.id)
		eq(MoonPaneRules.back(g, 1), true, "J steps back")
		eq(g.phase, PHASE.GiftList, "to the list")
		eq(MoonPaneRules.back(g, 2), true, "GIFT TO closes")
		eq(g.phase, PHASE.Browse, "to the item")
	end
)

test("S: the recipient left: from J, and from the server's answer; PICK AGAIN reopens GIFT TO", function()
	local m, item = giftList({ MINJI.id, MINJI2.id })
	MoonPaneRules.press(m, ACT.Send, item, ctx(0), MINJI.id)
	truthy(MoonPaneRules.left(m, MINJI.id), "MINJI leaves during J")
	eq(m.phase, PHASE.Left, "Left")
	eq(focusAct(view(m, item, ctx(1))), ACT.PickAgain, "focus on PICK AGAIN")
	local e = assert(MoonPaneRules.press(m, ACT.PickAgain, item, ctx(2)), "PICK AGAIN asks again")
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
	MoonPaneRules.choose(m3, MINJI2.id)
	truthy(MoonPaneRules.left(m3, MINJI2.id), "a listed player leaves the list")
	eq(m3.chosen, nil, "their pick goes with them")
	eq(#assert(view(m3, item3, ctx(0)).body.rows, "rows"), 1, "one left")
end)

test("a Robux gift: CONFIRM, then Roblox's prompt to that recipient", function()
	local item = robux("head_moon_halo", 199, true, true, false)
	local m = machine(item)
	local e = assert(MoonPaneRules.press(m, ACT.Gift, item, ctx(0)), "GIFT asks")
	eq(e.b, Kit.Store.Kinds.Item, "a Robux item's GiftTargets names its kind")
	MoonPaneRules.answer(
		m,
		{ action = ProfileResult.Names.GiftTargets, status = STATUS.Ok, item = item.key, targets = { MINJI.id } },
		item,
		ctx(0)
	)
	MoonPaneRules.press(m, ACT.Send, item, ctx(0), MINJI.id)
	local yes = assert(MoonPaneRules.press(m, ACT.Confirm, item, ctx(T.ConfirmGuardSeconds)), "CONFIRM asks")
	eq(yes.action, A.BuyRobux, "Roblox's prompt")
	eq(yes.c, MINJI.id, "for MINJI")
	eq(m.phase, PHASE.Waiting, "Roblox's prompt")
	eq(acts(view(m, item, ctx(1))), "Cancel Unavailable, Confirm Pending", "the confirm pends")
	MoonPaneRules.answer(m, { action = A.BuyRobux, status = STATUS.Sent, item = item.key }, item, ctx(5))
	eq(m.phase, PHASE.Sent, "Sent")
end)

-- item 188.5: ownership alone decides the main action, so a staff account's unowned item reads as anyone's
test(
	"E: staff: an item not owned leads with BUY (GET MOON while short), never EQUIP; an EQUIP press still asks",
	function()
		local item = gat()
		item.equippable = true
		local m = machine(item)
		eq(acts(view(m, item, ctx(0, 1240, true))), "Buy, Gift", "BUY, then GIFT")
		eq(acts(view(m, item, ctx(0, 35, true))), "GetMoon, Gift Unavailable", "short: GET MOON, GIFT resting")
		local e = assert(MoonPaneRules.press(m, ACT.Equip, item, ctx(1, 1240, true)), "EQUIP asks")
		eq(e.action, A.Equip, "Equip")
	end
)

test("every failure reason goes where the boards put it", function()
	local back = { [REASON.Short] = true, [REASON.Owned] = true, [REASON.NoGiftPass] = true, [REASON.Cancelled] = true }
	for _, name in REASON do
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

test("steps per task (note n1): buy 5, gift 7 taps from a closed panel", function()
	-- disc, slot, card are the tab's; the rest are the pane's presses that reach the request
	local OPEN_TO_CARD = 3
	local item = gat()
	local m = machine(item)
	local presses = 0
	local function press(act: MoonPaneRules.Act, now: number): MoonPaneRules.Effect?
		presses += 1
		return MoonPaneRules.press(m, act, item, ctx(now))
	end
	press(ACT.Buy, 0)
	eq(assert(press(ACT.Confirm, T.ConfirmGuardSeconds), "bought").action, A.Buy, "bought")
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
	presses += 1 -- the row
	MoonPaneRules.choose(m, MINJI.id)
	press(ACT.Send, 0)
	eq(assert(press(ACT.Confirm, T.ConfirmGuardSeconds), "gifted").action, A.Gift, "gifted")
	eq(OPEN_TO_CARD + presses, 7, "gift (components.md section 9.6)")
end)

test("a Studio fixture's forced state, and BuyAnswerSeconds past the request gap", function()
	local item = gat()
	local m = machine(item)
	MoonPaneRules.force(m, PHASE.Left, ctx(0), MINJI, nil)
	eq(m.phase, PHASE.Left, "forced S")
	MoonPaneRules.force(m, PHASE.Failed, ctx(0), nil, REASON.Short)
	eq(m.reason, REASON.Short, "forced Q with its reason")
	truthy(T.BuyAnswerSeconds > T.RequestGap, "past the request gap")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("moon_pane: " .. table.concat(failed, "; "))
end
