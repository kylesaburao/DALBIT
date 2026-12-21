-- Offline tests for the front roles' jobs (FrontRules and FrontConfig) (brief 61 item 44). Run from
-- the repo root:
--     luau studio/services/ReplicatedStorage/DalbitWork/tests/front.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Each test says the
-- failure it catches.
local Plan = require("../../../../build/Plan")
local FrontConfig = require("../FrontConfig")
local FrontRules = require("../FrontRules")
local WorkNames = require("../WorkNames")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local Offer = WorkNames.Offer

test("a job of a kind waits its gap: two inside it would pay twice a minute", function()
	eq(FrontRules.allow(nil, 5, 60), true, "the first")
	eq(FrontRules.allow(100, 159, 60), false, "inside the gap")
	eq(FrontRules.allow(100, 160, 60), true, "at the gap")
	eq(FrontRules.allow(100, 50, 60), false, "a clock gone back allows nothing")
end)

test("one in n is a keyed unit under 1/n: every arrival would stop otherwise", function()
	eq(FrontRules.oneIn(0.04, 20), true)
	eq(FrontRules.oneIn(0.05, 20), false)
	eq(FrontRules.oneIn(0.99, 1), true, "n of 1 is every one")
end)

test(
	"the keyed unit stays in [0, 1) and one in n of the first draws pass: a unit outside would never or always stop",
	function()
		local hits = 0
		for n = 1, 100 do
			local u = FrontRules.unit(n)
			eq(u >= 0 and u < 1, true)
			if FrontRules.oneIn(u, 5) then
				hits += 1
			end
		end
		eq(hits >= 15 and hits <= 25, true, "about one in five of a hundred")
	end
)

test("successive orders take successive drinks: one drink always would be no list", function()
	local list = { "A", "B", "C" }
	eq(FrontRules.pick(list, 1), "A")
	eq(FrontRules.pick(list, 2), "B")
	eq(FrontRules.pick(list, 4), "A")
	eq(FrontRules.pick({}, 1), nil, "no list, no drink")
end)

test("the bar's list is the drinks served at the place, minus the skipped: the tower is a booth's order", function()
	local items = {
		{ key = "Eclipse", class = "Drink", places = { "Grill", "Eclipse" } },
		{ key = "ChampagneTower", class = "Drink", places = { "Eclipse" } },
		{ key = "Soju", class = "Drink", places = { "Grill" } },
		{ key = "Banchan", class = "Banchan", places = { "Eclipse" } },
		{ key = "Beer", class = "Drink", places = { "Eclipse" } },
	}
	local list = FrontRules.drinks(items, "Eclipse", "Drink", { "ChampagneTower" })
	eq(table.concat(list, ","), "Beer,Eclipse")
end)

test("a plan rect is read by name and a missing or malformed one is nil: a typo must not become a zero rect", function()
	local plan: { [string]: unknown } = { ROOM = { 1, 2, 3, 4 }, BAD = { 1, 2, 3 }, SIDE = 158 }
	local rect = FrontRules.rectOf(plan, "ROOM")
	eq(rect and rect[3], 3)
	eq(FrontRules.rectOf(plan, "BAD"), nil)
	eq(FrontRules.rectOf(plan, "NONE"), nil)
	eq(FrontRules.rectOf(plan, "SIDE"), nil)
	eq(FrontRules.numberOf(plan, "SIDE"), 158)
	eq(FrontRules.numberOf(plan, "ROOM"), nil)
end)

test("a point is on the ledge inside its rect, edges included: a guest a stud off must not be welcomed", function()
	local rect, lawn = Plan.VIP_LEDGE, Plan.LAWN_RECT
	local function present(x: number, y: number, z: number): boolean
		return FrontRules.onLedge(rect, x, y, z, Plan.Z_LOWER, Plan.Z_LOWER_CEIL)
	end
	local x, y = (lawn[1] + lawn[3]) / 2, (lawn[2] + lawn[4]) / 2
	local root = Plan.AVATAR_H / 2
	eq(present(x, y, Plan.Z_MAIN + root), false, "upstairs over the ledge")
	eq(present(x, y, Plan.Z_LOWER + root), true, "same guest downstairs")
	eq(present(x, y, Plan.Z_LOWER - root), false)
	eq(present(x, y, Plan.Z_LOWER_CEIL), false)
	eq(present(rect[1], rect[4], Plan.Z_LOWER), true)
	eq(present(rect[1] - 1, y, Plan.Z_LOWER), false)
	eq(present(x, rect[4] + 1, Plan.Z_LOWER), false)
end)

test("the rail hangs coats on the first free hook with rising tickets and refuses a second for one owner", function()
	local rail = FrontRules.newRail(3)
	local a = FrontRules.hang(rail, "a", 99)
	local b = FrontRules.hang(rail, "b", 99)
	eq(a and a.slot, 1)
	eq(b and b.slot, 2)
	eq(b and b.ticket, 2)
	eq(FrontRules.hang(rail, "a", 99), nil, "owner a hangs one coat")
	eq(FrontRules.coatOf(rail, "b") ~= nil, true)
end)

test("a lifted coat frees its hook for the next, whose ticket does not repeat", function()
	local rail = FrontRules.newRail(2)
	FrontRules.hang(rail, "a", 99)
	FrontRules.hang(rail, "b", 99)
	eq(FrontRules.full(rail), true)
	eq(FrontRules.hang(rail, "c", 99), nil, "a full rail takes no coat")
	local lifted = FrontRules.lift(rail, 1)
	eq(lifted and lifted.owner, "a")
	local c = FrontRules.hang(rail, "c", 99)
	eq(c and c.slot, 1, "the freed hook")
	eq(c and c.ticket, 3, "a new ticket")
	eq(FrontRules.lift(rail, 42), nil, "no such ticket")
end)

test("ticket numbers wrap so the tag stays short", function()
	local rail = FrontRules.newRail(1)
	local last = 0
	for i = 1, 4 do
		local coat = FrontRules.hang(rail, i, 3)
		last = coat and coat.ticket or 0
		FrontRules.lift(rail, last)
	end
	eq(last, 1, "the fourth is ticket 1 again")
end)

test("a drink is served once, before the claim deadline and only while the guest waits", function()
	local q = FrontRules.newQueue()
	FrontRules.join(q, "guest", 0)
	eq(FrontRules.serve(q, "guest", 1, 2), true)
	eq(FrontRules.serve(q, "guest", 1, 2), false)
	FrontRules.join(q, "guest", 0)
	eq(FrontRules.serve(q, "guest", 2, 2), false)
	eq(FrontRules.first(q), nil)
end)

test("the queue keeps arrival order and gives up the ones that waited long enough", function()
	local q = FrontRules.newQueue()
	FrontRules.join(q, "x", 0)
	FrontRules.join(q, "y", 5)
	FrontRules.join(q, "x", 9)
	eq(FrontRules.first(q), "x")
	local late = FrontRules.expired(q, 20, 20)
	eq(#late, 1, "only x waited 20 s")
	eq(late[1], "x")
	eq(FrontRules.leave(q, "x"), true)
	eq(FrontRules.leave(q, "x"), false)
	eq(FrontRules.first(q), "y")
end)

test("a guest is a newcomer once on the ledge and again after leaving it", function()
	local known: { [any]: boolean } = {}
	eq(#FrontRules.newcomers(known, { "p", "q" }), 2)
	eq(#FrontRules.newcomers(known, { "p", "q" }), 0, "still there")
	eq(#FrontRules.newcomers(known, { "q" }), 0, "p left")
	local back = FrontRules.newcomers(known, { "p", "q" })
	eq(#back, 1, "p came back")
	eq(back[1], "p")
end)

test("front offers need the chip's verb, a guest waiting and a place", function()
	local s = {
		verbs = { [Offer.TakeCoat] = true, [Offer.WaveIn] = true },
		ready = { [Offer.TakeCoat] = true, [Offer.ReturnCoat] = true, [Offer.WaveIn] = false },
		at = { [Offer.TakeCoat] = "desk", [Offer.ReturnCoat] = "desk", [Offer.WaveIn] = "podium" },
	}
	local out = FrontRules.offers(s)
	eq(#out, 1, "ReturnCoat is not the chip's, WaveIn waits for nobody")
	eq(out[1].id, Offer.TakeCoat)
	s.at[Offer.TakeCoat] = nil
	eq(#FrontRules.offers(s), 0, "no place, no prompt")
end)

test(
	"only a chip with a front prompt needs a post stand: a DJ chip's DECKS warned of a missing stand it never uses",
	function()
		local Verb = WorkNames.Verb
		eq(FrontRules.fronts({ [Verb.Decks] = true }), false, "the DJ's DECKS is no front prompt")
		eq(FrontRules.fronts({}), false, "no verbs, no stand")
		for _, offer in
			{
				Offer.TakeCoat,
				Offer.ReturnCoat,
				Offer.WaveIn,
				Offer.HoldBack,
				Offer.Welcome,
				Offer.SeatVip,
				Offer.PourTower,
			}
		do
			eq(FrontRules.fronts({ [offer] = true, [Verb.Decks] = true }), true, offer .. " is a front prompt")
		end
		eq(FrontRules.fronts({ [Offer.PourTower] = false }), false, "a verb set false is not the chip's")
	end
)

test("the front config names every front verb with a word and keeps the gaps the brief states", function()
	local kit = { Palette = { Brass = 1, Hood = 3 } }
	local f = FrontConfig.build(kit, { AVATAR_H = 5.5 })
	eq(f.Gap[FrontConfig.Gate.Coat], 60)
	eq(f.Gap[FrontConfig.Gate.Wave], 60)
	eq(f.AutoSeconds, 20)
	eq(f.BarOneIn, 20)
	for _, name in { Offer.TakeCoat, Offer.ReturnCoat, Offer.WaveIn, Offer.Welcome } do
		eq(type(f.Words[name]), "string", name)
	end
	eq(f.Words[WorkNames.Verb.GiveCoat], "GIVE COAT")
end)

test(
	"a VIP booth takes a party only with room and nobody moved: an occupied or foreign-held seat refuses it",
	function()
		local free = { occupied = false, disabled = false, claimed = false, held = false }
		local held = { occupied = false, disabled = false, claimed = true, held = true }
		local foreign = { occupied = false, disabled = false, claimed = true, held = false }
		eq(FrontRules.boothFits({ free, held }, 2), true, "free and booth-held seats")
		eq(FrontRules.boothFits({ free, held }, 3), false, "too few seats")
		eq(FrontRules.boothFits({ free, foreign }, 2), false, "an NPC party or a booking holds one: not given away")
		eq(
			FrontRules.boothFits({ free, { occupied = true, disabled = false, claimed = false, held = false } }, 2),
			false,
			"someone sits"
		)
		eq(
			FrontRules.boothFits({ free, { occupied = false, disabled = true, claimed = false, held = false } }, 2),
			false,
			"a disabled seat"
		)
		eq(FrontRules.boothFits({ free }, 0), false, "an empty party has no booth")
		eq(
			FrontRules.boothPick(
				{ { key = "VipBooth_2", seats = { free, free } }, { key = "VipBooth_1", seats = { free, foreign } } },
				2
			),
			"VipBooth_2",
			"the one that fits"
		)
		eq(FrontRules.boothPick({ { key = "VipBooth_1", seats = { foreign } } }, 1), nil, "none fits")
		eq(
			FrontRules.boothPick({ { key = "B", seats = { free } }, { key = "A", seats = { free } } }, 1),
			"A",
			"the first by key"
		)
	end
)

test("the new front verbs have words, offers in the panel's order and a gap each", function()
	local f = FrontConfig.build({ Palette = { Brass = 1, Hood = 3 } }, { AVATAR_H = 5.5 })
	local V = WorkNames.Verb
	eq(f.Words[V.HoldBack], "HOLD BACK")
	eq(f.Words[V.SeatVip], "SEAT VIP")
	eq(f.Words[V.PourTower], "POUR TOWER")
	for _, gate in { FrontConfig.Gate.Hold, FrontConfig.Gate.Seat, FrontConfig.Gate.Pour } do
		eq(f.Gap[gate], 60, gate)
	end
	eq(f.HoldBack.Back > 0 and f.HoldBack.Hold > 0, true, "a step back that moves and holds")
	local all = {}
	for _, o in { Offer.HoldBack, Offer.SeatVip, Offer.PourTower } do
		all[o] = true
	end
	local out = FrontRules.offers({
		verbs = all,
		ready = all,
		at = { [Offer.PourTower] = "b", [Offer.HoldBack] = "a", [Offer.SeatVip] = "c" },
	})
	eq(out[1].id .. out[2].id .. out[3].id, Offer.HoldBack .. Offer.SeatVip .. Offer.PourTower, "in the panel's order")
end)

test(
	"the guest floor sends a guest to a worked post only after the window with no guest: none early, none unworked",
	function()
		local f = FrontRules.newFloor()
		FrontRules.floorSync(f, { Bar = true, Coat = false }, 100)
		eq(#FrontRules.floorDue(f, 219, 120), 0, "a guest every two minutes, not sooner")
		local due = FrontRules.floorDue(f, 220, 120)
		eq(#due, 1, "the window ends")
		eq(due[1], "Bar", "only the worked post")
		FrontRules.floorJob(f, "Coat", 200)
		eq(#FrontRules.floorDue(f, 221, 120), 1, "a job at an unworked post opens nothing")
	end
)

test(
	"a natural guest restarts the window and a post left forgets it: a floor guest on top would double the crowd",
	function()
		local f = FrontRules.newFloor()
		FrontRules.floorSync(f, { Wave = true }, 0)
		FrontRules.floorJob(f, "Wave", 100)
		eq(#FrontRules.floorDue(f, 219, 120), 0, "the job at 100 holds it off until 220")
		eq(#FrontRules.floorDue(f, 220, 120), 1)
		FrontRules.floorSync(f, {}, 230)
		eq(#FrontRules.floorDue(f, 999, 120), 0, "no player on the post: no change")
		FrontRules.floorSync(f, { Wave = true }, 1000)
		eq(#FrontRules.floorDue(f, 1119, 120), 0, "a post worked again starts a fresh window")
		FrontRules.floorSync(f, { Wave = true }, 1050)
		eq(#FrontRules.floorDue(f, 1119, 120), 0, "a sync of a worked post keeps its window")
		eq(#FrontRules.floorDue(f, 900, 120), 0, "a clock gone back makes none due")
	end
)

test("the guest floor is the user's two minutes and names three posts", function()
	local f = FrontConfig.build({ Palette = { Brass = 1, Hood = 3 } }, { AVATAR_H = 5.5 })
	eq(f.GuestFloorSeconds, 120, "two minutes")
	eq(
		f.Posts.Coat ~= f.Posts.Wave and f.Posts.Wave ~= f.Posts.Bar and f.Posts.Coat ~= f.Posts.Bar,
		true,
		"distinct posts"
	)
end)

test(
	"a full rail's floor guest collects the oldest NPC coat: wrong pick or a changed ticket leaves the coat post idle or the coat lost",
	function()
		local rail = FrontRules.newRail(3)
		local player = { isPlayer = true }
		FrontRules.hang(rail, "a", 5)
		FrontRules.hang(rail, player, 5)
		FrontRules.hang(rail, "b", 5)
		FrontRules.lift(rail, 1)
		FrontRules.hang(rail, "c", 5) -- fills the freed first hook, newest
		local function npc(owner: any): boolean
			return owner ~= player
		end
		local oldest = FrontRules.oldestCoat(rail, npc)
		assert(oldest ~= nil, "an NPC coat hangs")
		eq(oldest.owner, "b", "the oldest NPC coat, not the first hook and not the player's")
		local ticket, slot = oldest.ticket, oldest.slot
		eq(FrontRules.rekey(rail, ticket, "guest") ~= nil, true, "re-keyed")
		local kept = FrontRules.coatOf(rail, "guest")
		assert(kept ~= nil, "the guest holds a coat")
		eq(kept.ticket, ticket, "ticket stays")
		eq(kept.slot, slot, "hook stays")
		eq(FrontRules.coatOf(rail, "b"), nil, "the old owner has none")
		eq(FrontRules.full(rail), true, "still full")
		eq(FrontRules.rekey(rail, ticket, player), nil, "an owner with a coat takes no second")
		eq(
			FrontRules.oldestCoat(rail, function()
				return false
			end),
			nil,
			"no acceptable coat: no guest"
		)
	end
)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("front tests failed: " .. table.concat(failed, "; "))
end
