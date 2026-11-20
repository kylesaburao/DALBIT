-- Offline tests for the player profile (phase 6c1): the pure module
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau, the catalogue studio/build/Catalogue.luau and
-- Kit.Profile as published. Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as
-- studio/player/tests/events.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rules' tests run
-- on their own copy of the design's values (K: decisions 17 and 18), the real catalogue (its prices are the user's)
-- and a stand-in star roster with builder4's ids; every expected number is worked by hand from those. Kit.Profile is
-- checked against the design at the end.
local ProfileRules = require("../ProfileRules")
local ProfileShift = require("../ProfileShift")
local Catalogue = require("../../../../build/Catalogue")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- a refusal and its reason
local function refused(reason: string, what: string, ok, why)
	if ok then
		error(what .. ": granted, expected refused (" .. reason .. ")", 2)
	end
	if why ~= reason then
		error(string.format("%s: expected reason %s, got %s", what, reason, tostring(why)), 2)
	end
end

-- the tests' own copy of the design's values (6c-design 17, 18, 21), in Kit.Profile's shape
local K = {
	Version = 2,
	DaySeconds = 86400,
	GrantMemory = 1000,
	Earn = { Welcome = 100, Meal = 20, Toast = 5, Job = 5, Shift = 50, Visit = 25, Daily = 10, Celeb = 15, Umbra = 100,
		Chef = 10 },
	Spend = { Spill = 5 },
	Chef = { MinPieces = 3 },
	Spill = { Free = 2 },
	Meal = { MinBites = 3, AwaySeconds = 120 },
	Shift = { MinMinutes = 15, MinJobs = 3 },
	FirstShift = { MinMinutes = 5, MinJobs = 3 },
	VisitAreas = { "HwaMain", "HwaLower", "Umbra", "Eclipse", "Terrace", "SkyGarden", "Stadium", "Street" },
	Stats = {
		Table = { "meals", "perfectPieces", "burntPieces", "toasts", "refills" },
		Work = { "shifts", "traysCarried", "drinksMixed", "guestsSeated", "tracksPlayed" },
		Night = { "venues", "celebsMet", "photocards", "umbraFound", "nightsOut" },
	},
	StatGroups = { "Table", "Work", "Night" },
	Counters = { "meals", "perfectPieces", "burntPieces", "toasts", "refills", "traysCarried", "drinksMixed",
		"guestsSeated", "tracksPlayed", "nightsOut", "skyGardenNights" },
	Best = { "toastTable" },
}
-- builder4's star ids (Kit.Celeb.Stars on 23-builder4), the five UNBROKEN members in their group
local STARS = {
	han_seoah = {}, oda_ryu = {}, glitch_moon = {}, lena_kwon = {}, hexa = {}, mara_jung = {},
	unbroken_gaeul = { group = "UNBROKEN" }, unbroken_ira = { group = "UNBROKEN" },
	unbroken_haneul = { group = "UNBROKEN" }, unbroken_kaede = { group = "UNBROKEN" },
	unbroken_suzu = { group = "UNBROKEN" },
}
local UNBROKEN = { "unbroken_gaeul", "unbroken_ira", "unbroken_haneul", "unbroken_kaede", "unbroken_suzu" }
-- the shop's tests buy two plain table pieces at round prices: CHEAP (100 MOON) and DEAR (300 MOON), fixtures beside
-- the real catalogue's items (no real item costs 100), in the CHOPSTICKS slot
local CHEAP, DEAR = "fixture_chopsticks_100", "fixture_chopsticks_300"
local SHOP_ITEMS = table.clone(Catalogue.Items)
SHOP_ITEMS[CHEAP] = { id = CHEAP, name = "CHEAP PAIR", slot = "CHOPSTICKS", price = 100 }
SHOP_ITEMS[DEAR] = { id = DEAR, name = "DEAR PAIR", slot = "CHOPSTICKS", price = 300 }
local SHOP = setmetatable({ Items = SHOP_ITEMS }, { __index = Catalogue })
local R = ProfileRules.new(K, SHOP, STARS)

local DAY = 86400
local T0 = 20000 * DAY -- 00:00 UTC of day 20000

-- a stored profile: a fresh one with `fields` over it
local function stored(fields)
	local p = ProfileRules.fresh()
	for k, v in fields or {} do
		p[k] = v
	end
	return p
end
-- a session that loaded `s` (nil: nothing stored)
local function loaded(s, id)
	return ProfileRules.session(id or "jobA:1:0", s, true)
end
local function view(session)
	return ProfileRules.view(session, R)
end
local function meal(session, mealId, seat, bites, start, now)
	return ProfileRules.meal(session, { id = mealId, seat = seat, bites = bites, start = start }, now, R)
end

-- ---------------------------------------------------------------- the catalogue
test("catalogue: 90 items by slot, in the panel's order", function()
	eq(#Catalogue.List, 90, "items (decision 25, the VIP set, the premium line, the role titles, the first NEW IN SHOP batch, HEADLINER and SSAM MASTER)")
	local per = {}
	for _, item in Catalogue.List do
		per[item.slot] = (per[item.slot] or 0) + 1
	end
	local expect = { CHOPSTICKS = 12, CUP = 7, PLATE = 4, PIN = 5, NECK = 9, HEAD = 7, FACE = 4, POCKET = 2,
		HAND = 7, MOVE = 6, EMOTE = 4, TITLE = 23 }
	for slot, n in expect do
		eq(per[slot], n, "items in " .. slot)
	end
	eq(table.concat(Catalogue.Slots, ","), "CHOPSTICKS,CUP,PLATE,PIN,NECK,HEAD,FACE,POCKET,HAND,MOVE,EMOTE,TITLE",
		"slot order")
	-- the owner-only items (the old tongs, now CHOPSTICKS) are listed after the sold items
	local last = 0
	for _, item in Catalogue.List do
		if item.ownerOnly ~= true then
			local at = table.find(Catalogue.Slots, item.slot)
			truthy(at >= last, item.id .. " is out of slot order")
			last = at
		end
	end
end)

test("catalogue: the VIP set and the premium line carry a sale kind and no MOON price", function()
	local vip = { "gold_moon_chopsticks", "gold_moon_cup", "vip_crescent_pin", "midnight_velvet_scarf" }
	local robux = { "gold_leaf_plate", "obsidian_chopsticks", "moon_halo", "starlight_shades",
		"aurora_scarf", "neon_fan", "holo_lightstick", "lantern_umbrella" }
	for kind, ids in { [Catalogue.Sale.Vip] = vip, [Catalogue.Sale.Robux] = robux } do
		for _, id in ids do
			local item = Catalogue.Items[id]
			truthy(item ~= nil, id .. ": in the catalogue")
			eq(item.sale, kind, id .. ": sale kind")
			eq(item.price, nil, id .. ": no MOON price")
			eq(item.earn, nil, id .. ": not earned")
		end
	end
end)

test("catalogue: names, ids, prices and earn rules", function()
	local middleDot = "\u{B7}"
	for id, item in Catalogue.Items do
		truthy(not string.find(item.name, middleDot, 1, true), id .. ": a middle dot in its name")
		truthy(not string.find(item.look or "", middleDot, 1, true), id .. ": a middle dot in its look")
		eq(item.id, id, "keyed by its id")
	end
	eq(Catalogue.Items.title_maitre_d.name, "MAITRE D'", "MAITRE D' with an apostrophe")
	eq(Catalogue.Items.title_vip.price, nil, "VIP has no MOON price")
	eq(Catalogue.Items.title_vip.sale, Catalogue.Sale.Vip, "VIP is held by the pass, never sold")
	eq(Catalogue.Items.face_hexa_mask.price, 600, "HEXA MASK")
	eq(Catalogue.Items.chopsticks_copper.ownerOnly, true, "COPPER CHOPSTICKS: kept by its owners, not sold")
	eq(Catalogue.Items.chopsticks_copper.price, nil, "COPPER CHOPSTICKS: no price")
	eq(Catalogue.Items.hand_unbroken_lightstick.price, 500, "UNBROKEN LIGHTSTICK")
	eq(Catalogue.Items.neck_scarf_royal_blue.price, 300, "a silk scarf")
	eq(Catalogue.Items.move_steel_stomp.price, 300, "a move")
	eq(Catalogue.Items.head_gat_2100.price, 450, "GAT 2100")
	eq(Catalogue.Items.chopsticks_najeon.price, 300, "NAJEON CHOPSTICKS")
	eq(Catalogue.Items.pocket_norigae_charm.price, 250, "NORIGAE CHARM")
	eq(Catalogue.Items.hand_mugunghwa_bouquet.price, 350, "MUGUNGHWA BOUQUET")
	eq(Catalogue.Items.title_local.earn.at, 30, "LOCAL at 30 nights out")
	eq(Catalogue.Items.title_ssam_master.name, "SSAM MASTER", "SSAM MASTER")
	eq(Catalogue.Items.title_ssam_master.earn.stat, "wrapsFound", "SSAM MASTER counts the wraps found")
	eq(Catalogue.Items.title_ssam_master.earn.at, 20, "SSAM MASTER at 20 wraps")
	for _, id in { "head_gat_2100", "chopsticks_najeon", "pocket_norigae_charm", "hand_mugunghwa_bouquet" } do
		truthy(Catalogue.isNew(Catalogue.Items[id], "2026-11"), id .. ": new in 2026-11")
		truthy(not Catalogue.isNew(Catalogue.Items[id], "2026-12"), id .. ": not new in 2026-12")
	end
	truthy(not Catalogue.isNew(Catalogue.Items.head_black_cap, "2026-11"), "an item without `new`")
	local earned, bought = 0, 0
	for _, item in Catalogue.List do
		if item.slot == "TITLE" then
			if item.earn then
				earned += 1
				eq(item.price, nil, item.id .. ": earned, not sold")
			elseif item.sale == nil then
				bought += 1
			end
		end
	end
	eq(earned, 18, "earned titles")
	eq(bought, 4, "bought titles")
	truthy(Catalogue.Played.MOVE and Catalogue.Played.EMOTE and not Catalogue.Played.HAND, "played slots")
	-- the part specs are checked against the items by tests/parts.luau
	truthy(next(Catalogue.Parts), "Parts holds the wearables' and the flair's specs")
	-- every MOVE and EMOTE item names its animation, and nothing else does (hand-listed: the ten shop items)
	local played = { "move_tutting", "move_waacking", "move_shuffle_kick", "move_heel_turn", "move_steel_stomp",
		"move_hardstyle_kick", "emote_finger_heart", "emote_cap_flick", "emote_deep_bow", "emote_cheers_to_all" }
	local n = 0
	for _ in Catalogue.Anims do
		n += 1
	end
	eq(n, #played, "ten animated items")
	for _, id in played do
		truthy(type(Catalogue.Anims[id]) == "string", id .. " names its animation")
	end
end)

-- ---------------------------------------------------------------- decode and encode
test("decode: nothing, junk, wrong types, unknown fields", function()
	eq(ProfileRules.decode(nil, R), nil, "nothing stored")
	local junk = ProfileRules.decode("junk", R)
	truthy(junk and junk.balance == 0 and next(junk.owned) == nil, "a string: a fresh profile")
	local p = ProfileRules.decode({
		v = 1, balance = "lots", earned = -5, owned = { cup_brass_soju = true, [DEAR] = "yes", [3] = true },
		gifts = { cup_brass_soju = "MINA", x = 4 }, stats = { meals = 7, toasts = 0 / 0, refills = math.huge },
		visits = { HwaMain = true }, album = { hexa = 123, oda_ryu = "now" }, umbra = "found", lastDaily = 19999,
		grants = { "a", 5, "b" }, future = { nested = { 1, 2 } }, moonDust = 9,
	}, R)
	eq(p.balance, 0, "a string balance")
	eq(p.earned, 0, "a negative earned")
	truthy(p.owned.cup_brass_soju and p.owned[DEAR] == nil and p.owned[3] == nil, "owned: true by id only")
	eq(p.gifts.cup_brass_soju, "MINA", "a gift's name")
	eq(p.gifts.x, nil, "a gift's name not a string")
	eq(p.stats.meals, 7, "a counter")
	truthy(p.stats.toasts == nil and p.stats.refills == nil, "NaN and infinity dropped")
	eq(p.album.hexa, 123, "a card's time")
	eq(p.album.oda_ryu, nil, "a card's time not a number")
	eq(p.umbra, nil, "umbra not a time")
	eq(p.lastDaily, 19999, "lastDaily")
	eq(table.concat(p.grants, ","), "a,b", "grant ids: strings in order")
	local back = ProfileRules.encode(p, R)
	eq(back.v, K.Version, "encode's v: the current format")
	eq(back.moonDust, 9, "an unknown field written back")
	eq(back.future.nested[2], 2, "an unknown table written back")
	eq(back.extra, nil, "no extra field of its own")
	local again = ProfileRules.decode(back, R)
	eq(again.stats.meals, 7, "round trip")
	eq(again.extra.moonDust, 9, "round trip of an unknown field")
end)

test("decode: an older format runs the upgrade steps", function()
	local R2 = ProfileRules.new(table.clone(K), SHOP, STARS)
	R2.version = 3
	local steps = {}
	local real1, real2 = ProfileRules.Upgrades[1], ProfileRules.Upgrades[2]
	ProfileRules.Upgrades[1] = function(raw)
		table.insert(steps, 1)
		raw.balance = raw.points -- format 1 kept the balance as `points`
		return raw
	end
	ProfileRules.Upgrades[2] = function(raw)
		table.insert(steps, 2)
		return raw
	end
	local p = ProfileRules.decode({ v = 1, points = 70 }, R2)
	local fromTwo = ProfileRules.decode({ v = 2, balance = 40 }, R2)
	ProfileRules.Upgrades[1], ProfileRules.Upgrades[2] = real1, real2
	eq(table.concat(steps, ","), "1,2,2", "steps 1 and 2, then 2 alone")
	eq(p.balance, 70, "upgraded")
	eq(fromTwo.balance, 40, "one step")
	eq(ProfileRules.encode(p, R2).v, 3, "written in the current format")
end)

-- brief 74 item 36: the TONGS cosmetics became CHOPSTICKS, kept by their owners (Catalogue.Retired, format 2)
test("decode: format 1's tongs ids and TONGS slot move to the chopsticks", function()
	eq(Kit.Profile.Version, 2, "Kit.Profile.Version is format 2")
	eq(K.Version, Kit.Profile.Version, "the tests' copy at Kit's format")
	for old, new in Catalogue.Retired.items do
		eq(Catalogue.Items[old], nil, old .. ": gone from the catalogue")
		local item = Catalogue.Items[new]
		truthy(item ~= nil and item.slot == "CHOPSTICKS" and item.ownerOnly == true, new .. ": owner-only chopsticks")
	end
	local p = ProfileRules.decode({
		v = 1,
		owned = { tongs_gilt = true, jade_tongs = true, cup_brass_soju = true },
		gifts = { tongs_gilt = "MINA" },
		equipped = { TONGS = "tongs_gilt", CUP = "cup_brass_soju" },
		giving = { paidA = { amount = 300, item = "jade_tongs", session = "jobA:1:0" } },
		owedOut = { paidB = { giver = 7, amount = 300, item = "tongs_gilt" } },
		owedMoon = { paidC = { amount = 100, item = "tongs_copper" } },
	}, R)
	truthy(p.owned.chopsticks_gilt and p.owned.jade_chopsticks and p.owned.cup_brass_soju, "every item still owned")
	eq(p.owned.tongs_gilt, nil, "no old id left")
	eq(p.gifts.chopsticks_gilt, "MINA", "the ribbon moves with it")
	eq(p.equipped.CHOPSTICKS, "chopsticks_gilt", "the tongs worn become the chopsticks worn")
	eq(p.equipped.TONGS, nil, "no TONGS slot")
	eq(p.equipped.CUP, "cup_brass_soju", "other slots untouched")
	eq(p.giving.paidA.item, "jade_chopsticks", "a gift in flight")
	eq(p.owedOut.paidB.item, "chopsticks_gilt", "an owed record")
	eq(p.owedMoon.paidC.item, "chopsticks_copper", "a giver's owed record")
	-- chopsticks already worn stay worn; the tongs' equip goes
	local worn = ProfileRules.decode({
		v = 1,
		owned = { tongs_copper = true, chopsticks_lacquer = true },
		equipped = { TONGS = "tongs_copper", CHOPSTICKS = "chopsticks_lacquer" },
	}, R)
	eq(worn.equipped.CHOPSTICKS, "chopsticks_lacquer", "the chopsticks worn kept")
	eq(worn.equipped.TONGS, nil, "the TONGS equip gone")
	truthy(worn.owned.chopsticks_copper, "the tongs still owned, as chopsticks")
	-- idempotent: a format 2 value written back as format 1 by an older server comes out the same
	local again = ProfileRules.decode(ProfileRules.encode(p, R), R)
	local back = ProfileRules.encode(p, R)
	back.v = 1
	local twice = ProfileRules.decode(back, R)
	for _, q in { again, twice } do
		truthy(q.owned.chopsticks_gilt and q.owned.jade_chopsticks, "still owned")
		eq(q.equipped.CHOPSTICKS, "chopsticks_gilt", "still worn")
	end
end)

-- ---------------------------------------------------------------- the merge
test("merge: the welcome whenever the store holds nothing; a failed load's view waits for the store", function()
	local s = loaded(nil)
	local v, welcomed = view(s)
	eq(v.balance, 100, "a first-ever profile")
	eq(v.earned, 100, "the welcome is earned")
	truthy(welcomed, "the view shows the welcome")
	local failed = ProfileRules.session("jobA:1:0", nil, false)
	local fv, fw = view(failed)
	eq(fv.balance, 0, "a failed load's view: the store unknown, no welcome yet")
	truthy(not fw, "no welcome in that view")
	local onNothing, w2 = ProfileRules.merge(nil, failed.ledger, R)
	eq(onNothing.balance, 100, "its save onto a store holding nothing: the welcome")
	truthy(w2, "that merge granted it")
	local onStored, w3 = ProfileRules.merge(stored({ balance = 40, earned = 40 }), s.ledger, R)
	eq(onStored.balance, 40, "a stored profile: none")
	truthy(not w3, "none granted")
	eq(ProfileRules.merge(ProfileRules.fresh(), s.ledger, R).balance, 0, "a stored empty profile: none")
	local first = ProfileRules.merge(nil, s.ledger, R)
	eq(ProfileRules.merge(first, s.ledger, R).balance, 100, "merged again: once")
	-- the failed load's session saved onto nothing: its view shows the welcome from the saved value on
	ProfileRules.saved(failed, onNothing, 0)
	eq(view(failed).balance, 100, "the saved welcome in the view")
end)

test("merge: counters add, sets union, earned only grows", function()
	local s = loaded(stored({ balance = 300, earned = 900, stats = { meals = 4 }, visits = { HwaMain = true },
		album = { hexa = 11 }, met = { hexa = true } }))
	meal(s, "t1:1:0", "t1", 3, T0, T0 + 600)
	ProfileRules.visit(s, "Eclipse", T0, R)
	ProfileRules.card(s, "oda_ryu", T0 + 5, R)
	ProfileRules.celeb(s, "oda_ryu", "jobA", 1, T0, R)
	ProfileRules.buy(s, CHEAP, T0, R)
	local v = view(s)
	eq(v.stats.meals, 5, "meals 4 + 1")
	truthy(v.visits.HwaMain and v.visits.Eclipse, "visits unioned")
	eq(v.album.hexa, 11, "an old card keeps its time")
	eq(v.album.oda_ryu, T0 + 5, "a new card with its time")
	truthy(v.met.hexa and v.met.oda_ryu, "stars met unioned")
	eq(v.balance, 300 + 20 + 25 + 15 - 100, "balance + earned - spent")
	eq(v.earned, 900 + 20 + 25 + 15, "earned grows by earnings, never down by a spend")
	truthy(v.owned[CHEAP], "bought")
end)

test("merge: idempotent per grant id", function()
	local base = stored({ balance = 50, earned = 50 })
	local s = loaded(base)
	meal(s, "t1:1:0", "t1", 4, T0, T0 + 600)
	ProfileRules.toast(s, { meal = "t1:1:0", atTable = 2 }, T0, R)
	local once = ProfileRules.merge(base, s.ledger, R)
	local twice = ProfileRules.merge(once, s.ledger, R)
	eq(once.balance, 75, "50 + 20 + 5")
	eq(twice.balance, 75, "the same ledger merged again")
	eq(twice.stats.meals, 1, "meals once")
	eq(twice.stats.toasts, 1, "toasts once")
	eq(#twice.grants, 2, "two grant ids")
	-- a grant id the store already holds (an earlier save landed though its reply was lost)
	local s2 = loaded(stored({ balance = 10, grants = { "meal:t9:1:0" } }))
	refused("granted", "the meal id is stored", meal(s2, "t9:1:0", "t9", 5, T0, T0 + 900))
	local s3 = loaded(stored({ balance = 10 }))
	meal(s3, "t9:1:0", "t9", 5, T0, T0 + 900)
	eq(ProfileRules.merge(stored({ balance = 10, grants = { "meal:t9:1:0" } }), s3.ledger, R).balance, 10,
		"merged onto a value holding its id: not again")
end)

test("merge: onto a newer stored value saved by another server", function()
	local atLoad = stored({ balance = 50, earned = 50, owned = { cup_brass_soju = true } })
	local s = loaded(atLoad)
	meal(s, "t1:1:0", "t1", 3, T0, T0 + 600) -- 50 + 20
	truthy(ProfileRules.visit(s, "HwaMain", T0, R), "a visit") -- + 25: 95
	refused("balance", "95 is short of 100", ProfileRules.buy(s, CHEAP, T0, R))
	ProfileRules.equip(s, "CUP", "cup_brass_soju", T0, R)
	-- meanwhile another server: earned 200 (250 in all), bought DEAR for 300 (balance 0), visited HwaMain,
	-- equipped DEAR
	local newer = stored({ balance = 0, earned = 250, owned = { cup_brass_soju = true, [DEAR] = true },
		visits = { HwaMain = true }, equipped = { CHOPSTICKS = DEAR, CUP = "cup_brass_soju" }, stats = { meals = 2 } })
	local out = ProfileRules.merge(newer, s.ledger, R)
	eq(out.balance, 20, "0 + the meal's 20; the visit was already stored")
	eq(out.earned, 270, "250 + 20")
	eq(out.stats.meals, 3, "2 + 1")
	truthy(out.owned[DEAR] and out.owned.cup_brass_soju, "the other server's items kept")
	eq(out.equipped.CHOPSTICKS, DEAR, "a slot this session left alone")
	eq(out.equipped.CUP, "cup_brass_soju", "this session's equip")
	-- a purchase both servers made: charged once
	local s2 = loaded(stored({ balance = 500 }))
	ProfileRules.buy(s2, "head_black_cap", T0, R)
	local both = ProfileRules.merge(stored({ balance = 250, owned = { head_black_cap = true } }), s2.ledger, R)
	eq(both.balance, 250, "already owned in the newer value: no second charge")
end)

test("merge: a failed-load session merged later floors at 0 and keeps its items", function()
	local s = ProfileRules.session("jobA:1:0", nil, false)
	for _, area in { "HwaMain", "HwaLower", "Umbra", "Eclipse" } do
		truthy(ProfileRules.visit(s, area, T0, R), "visit " .. area)
	end
	eq(view(s).balance, 100, "four visits, no welcome")
	truthy(ProfileRules.buy(s, CHEAP, T0, R), "bought with the session's points")
	eq(view(s).balance, 0, "spent")
	-- the store returns: it already held three of the visits and 30 MOON
	local real = stored({ balance = 30, earned = 400, visits = { HwaMain = true, HwaLower = true, Umbra = true } })
	local out = ProfileRules.merge(real, s.ledger, R)
	eq(out.balance, 0, "30 + 25 (Eclipse) - 100, floored at 0")
	eq(out.earned, 425, "only the new visit earned")
	truthy(out.owned[CHEAP], "the item kept")
	truthy(out.visits.Eclipse, "the new visit")
	-- nothing stored at all though the load had failed: the welcome, then the four visits, less CHEAP
	eq(ProfileRules.merge(nil, s.ledger, R).balance, 100, "100 + 100 - 100")
	-- the background load succeeds: the view is the stored value plus the ledger
	ProfileRules.loaded(s, real)
	eq(view(s).balance, 0, "after the late load")
	truthy(s.ledger.loaded, "the ledger knows the load succeeded")
end)

-- F3-03 (the user's answer to review question 2): a purchase is checked inside the save's transform against the
-- balance the store holds, so a stale load (another server spent the MOON meanwhile) can't spend it twice
test("merge: a purchase the stored balance can't cover is refused there", function()
	local s = loaded(stored({ balance = 300, earned = 300 }))
	truthy(ProfileRules.buy(s, DEAR, T0, R), "300 of 300 in this session's view")
	truthy(ProfileRules.equip(s, "CHOPSTICKS", DEAR, T0, R), "equipped")
	-- meanwhile another server spent the 300 on a scarf and saved
	local newer = stored({ balance = 0, earned = 300, owned = { neck_scarf_teal = true } })
	local out, _, refused = ProfileRules.merge(newer, s.ledger, R)
	truthy(not out.owned[DEAR], "not given")
	eq(out.balance, 0, "not charged")
	eq(#refused, 1, "one purchase refused")
	eq(refused[1].item, DEAR, "the refused purchase")
	truthy(table.find(out.grants, refused[1].id) ~= nil, "its id remembered")
	eq(out.equipped.CHOPSTICKS, nil, "the refused item's equip not stored")
	local again = ProfileRules.merge(out, s.ledger, R)
	truthy(not again.owned[DEAR] and again.balance == 0, "merged again: still neither given nor charged")
	-- earlier earnings in the ledger count toward a purchase, in order
	local s2 = loaded(stored({ balance = 290 }))
	meal(s2, "t1:1:0", "t1", 3, T0, T0 + 600) -- + 20: 310
	truthy(ProfileRules.buy(s2, DEAR, T0 + 700, R), "310 covers 300")
	local covered = ProfileRules.merge(stored({ balance = 280 }), s2.ledger, R)
	truthy(covered.owned[DEAR], "280 + 20 covers it")
	eq(covered.balance, 0, "300 - 300")
	local short = ProfileRules.merge(stored({ balance = 279 }), s2.ledger, R)
	truthy(not short.owned[DEAR], "279 + 20 doesn't")
	eq(short.balance, 299, "the meal's 20 still earned")
	-- a GIFT's payment the same way: the sender isn't charged (the recipient's ledger is their own)
	local a = loaded(stored({ balance = 300 }), "jobA:1:0")
	local b = loaded(stored(), "jobA:2:0")
	truthy(ProfileRules.gift(a, b, DEAR, "JUN", T0, R), "given in this server's view")
	local sender, _, gaveRefused = ProfileRules.merge(stored({ balance = 100 }), a.ledger, R)
	eq(#gaveRefused, 1, "the payment refused where the store holds 100")
	eq(sender.balance, 100, "the sender keeps 100")
end)

-- a save as the server runs it: merge onto what the store holds, then saved over the ledger it covered
local function save(session, holds)
	local covered = #session.ledger.entries
	local out, _, refused = ProfileRules.merge(holds, session.ledger, R)
	return ProfileRules.saved(session, out, covered, refused), out
end

-- F3-03 (the user's answers): a refused purchase shows NOT ENOUGH MOON; a refused gift is cancelled
test("saved: a refused purchase asks for the NOT ENOUGH MOON toast", function()
	local s = loaded(stored({ balance = 300 }))
	ProfileRules.buy(s, DEAR, T0, R)
	local outcome = save(s, stored({ balance = 0 }))
	truthy(outcome.notEnough, "the toast asked for")
	truthy(not view(s).owned[DEAR], "gone from the view")
	local s2 = loaded(stored({ balance = 300 }))
	ProfileRules.buy(s2, DEAR, T0, R)
	truthy(not save(s2, stored({ balance = 300 })).notEnough, "covered: no toast")
end)

test("gift: held until its payment lands; a refused payment gives the recipient nothing", function()
	local a = loaded(stored({ balance = 300 }), "jobA:1:0")
	local b = loaded(stored(), "jobA:2:0")
	local ok, _, _, held = ProfileRules.gift(a, b, DEAR, "JUN", T0, R, true)
	truthy(ok and held, "given, held for the payment")
	truthy(not view(b).owned[DEAR], "the recipient has nothing yet")
	eq(#b.ledger.entries, 0, "nothing in the recipient's ledger")
	local outcome, out = save(a, stored({ balance = 100 })) -- another server spent 200 meanwhile
	truthy(outcome.notEnough, "the giver's toast asked for")
	eq(#outcome.cancelled, 1, "the gift cancelled")
	eq(#outcome.deliver, 0, "nothing to deliver")
	eq(out.balance, 100, "no payment")
	truthy(not view(b).owned[DEAR], "the recipient never gets it")
	-- the payment lands: delivered then
	local c = loaded(stored({ balance = 300 }), "jobA:3:0")
	local d = loaded(stored(), "jobA:4:0")
	ProfileRules.gift(c, d, DEAR, "MINA", T0, R, true)
	local landed = save(c, stored({ balance = 300 }))
	truthy(not landed.notEnough, "no toast")
	eq(#landed.deliver, 1, "one to deliver")
	ProfileRules.deliver(c, landed.deliver[1], R)
	truthy(view(d).owned[DEAR], "the recipient owns it")
	eq(view(d).gifts[DEAR], "MINA", "with the ribbon")
	-- no store, or a giver whose load failed (merge never refuses that payment): at once, as before
	local e = ProfileRules.session("jobA:5:0", nil, false)
	ProfileRules.visit(e, "HwaMain", T0, R)
	ProfileRules.visit(e, "Street", T0, R)
	ProfileRules.visit(e, "Terrace", T0, R)
	ProfileRules.visit(e, "Umbra", T0, R)
	local f = loaded(stored(), "jobA:6:0")
	local _, _, _, blindHeld = ProfileRules.gift(e, f, CHEAP, "SORA", T0, R, true)
	truthy(not blindHeld and view(f).owned[CHEAP], "a failed-load giver's gift lands at once")
end)

-- a committed UpdateAsync whose reply failed runs the transform again (a retry, or the next save of the entries still in
-- the ledger) on the value it committed: the decision stored there holds, so a refused gift is never delivered and a
-- paid one still is
test("gift: a payment merged again onto the value its first merge committed keeps that merge's decision", function()
	local function again(holds)
		local a = loaded(stored({ balance = 300 }), "jobA:1:0")
		local b = loaded(stored(), "jobA:2:0")
		ProfileRules.gift(a, b, DEAR, "JUN", T0, R, true)
		local committed = ProfileRules.merge(stored(holds), a.ledger, R)
		return save(a, ProfileRules.decode(ProfileRules.encode(committed, R), R))
	end
	local refused, out = again({ balance = 100 })
	eq(#refused.cancelled, 1, "refused at the commit: cancelled again")
	eq(#refused.deliver, 0, "refused at the commit: nothing to deliver")
	truthy(refused.notEnough, "refused at the commit: the toast the lost reply never gave")
	eq(out.balance, 100, "refused at the commit: never charged")
	local paid, paidOut = again({ balance = 300 })
	eq(#paid.deliver, 1, "paid at the commit: delivered")
	eq(#paid.cancelled, 0, "paid at the commit: not cancelled")
	eq(paidOut.balance, 0, "paid at the commit: charged once")
end)

-- the user: a gift whose recipient left before its payment landed is cancelled, the giver refunded
test("gift: the recipient gone when the payment lands: cancelled, the giver refunded", function()
	local a = loaded(stored({ balance = 300, earned = 400 }), "jobA:1:0")
	local b = loaded(stored(), "jobA:2:0")
	ProfileRules.gift(a, b, DEAR, "JUN", T0, R, true)
	local outcome, out = save(a, stored({ balance = 300, earned = 400 }))
	eq(out.balance, 0, "the payment landed")
	eq(#outcome.deliver, 1, "a gift to deliver")
	-- the recipient has left: the server refunds instead of delivering
	truthy(ProfileRules.refund(a, outcome.deliver[1]), "refunded")
	eq(view(a).balance, 300, "the 300 back in the view")
	local after = ProfileRules.merge(out, a.ledger, R)
	eq(after.balance, 300, "the 300 back in the store")
	eq(after.earned, 400, "a refund isn't earned")
	eq(ProfileRules.merge(after, a.ledger, R).balance, 300, "refunded once")
	truthy(not after.owned[DEAR] and #b.ledger.entries == 0, "nobody got the item")
end)

-- MOON-R1-1: a gift held for its payment's save counts as owned, so one item is never paid for twice. Each case ends
-- with the payments saved: one item owned, 300 spent once, nobody else charged.
local function heldOnce(giver, recipient)
	local ok, _, _, held = ProfileRules.gift(giver, recipient, DEAR, "JUN", T0, R, true)
	truthy(ok and held, "the first gift held")
	return function(others)
		local outcome, out = save(giver, stored({ balance = 700 }))
		eq(#outcome.deliver, 1, "one gift to deliver")
		eq(out.balance, 400, "one payment of 300")
		truthy(ProfileRules.deliver(giver, outcome.deliver[1], R), "delivered")
		truthy(view(recipient).owned[DEAR], "the recipient owns it")
		eq(ProfileRules.merge(out, giver.ledger, R).balance, 400, "and no refund to the giver")
		for _, other in others do
			local spent = ProfileRules.merge(stored({ balance = 700 }), other.ledger, R)
			eq(spent.balance, 700, "nobody else spent anything")
		end
	end
end

test("gift: a held gift refuses the same giver's second gift", function()
	local a = loaded(stored({ balance = 700 }), "jobA:1:0")
	local b = loaded(stored(), "jobA:2:0")
	local landed = heldOnce(a, b)
	local twice, twiceWhy = ProfileRules.gift(a, b, DEAR, "JUN", T0, R, true)
	refused("owned", "given twice while held", twice, twiceWhy)
	landed({})
end)

test("gift: a held gift refuses a second giver's gift", function()
	local a = loaded(stored({ balance = 700 }), "jobA:1:0")
	local b = loaded(stored(), "jobA:2:0")
	local c = loaded(stored({ balance = 700 }), "jobA:3:0")
	local landed = heldOnce(a, b)
	local second, secondWhy = ProfileRules.gift(c, b, DEAR, "MINA", T0, R, true)
	refused("owned", "a second giver while held", second, secondWhy)
	landed({ c })
end)

test("gift: a held gift refuses the recipient's own BUY", function()
	local a = loaded(stored({ balance = 700 }), "jobA:1:0")
	local b = loaded(stored({ balance = 700 }), "jobA:2:0")
	local landed = heldOnce(a, b)
	refused("owned", "bought while held", ProfileRules.buy(b, DEAR, T0, R))
	landed({ b })
end)

test("gift: a held gift counts as owned for GiftTargets (ProfileRules.owns)", function()
	local a = loaded(stored({ balance = 700 }), "jobA:1:0")
	local b = loaded(stored(), "jobA:2:0")
	truthy(not ProfileRules.owns(b, DEAR, R), "not owned before")
	heldOnce(a, b)
	truthy(ProfileRules.owns(b, DEAR, R), "owned while held")
end)

test("gift: a held gift's hold ends when it is cancelled or its giver's state goes", function()
	local a = loaded(stored({ balance = 300 }), "jobA:1:0")
	local b = loaded(stored({ balance = 300 }), "jobA:2:0")
	ProfileRules.gift(a, b, DEAR, "JUN", T0, R, true)
	local outcome = save(a, stored({ balance = 100 })) -- refused at the store: cancelled
	eq(#outcome.cancelled, 1, "cancelled")
	truthy(not ProfileRules.owns(b, DEAR, R), "no longer held")
	truthy(ProfileRules.buy(b, DEAR, T0, R), "the recipient may buy it again")
	-- a giver whose state goes with the gift still held (a leave that couldn't save)
	local c = loaded(stored({ balance = 300 }), "jobA:3:0")
	local d = loaded(stored({ balance = 300 }), "jobA:4:0")
	ProfileRules.gift(c, d, DEAR, "MINA", T0, R, true)
	truthy(ProfileRules.owns(d, DEAR, R), "held")
	ProfileRules.release(c)
	truthy(not ProfileRules.owns(d, DEAR, R), "released with its giver")
	eq(next(c.memory.gifts), nil, "the giver holds nothing")
end)

-- a held gift whose recipient came to own the item another way (a Robux gift, another server): the giver refunded
test("gift: delivered onto an item the recipient owns: the giver refunded, no duplicate", function()
	local a = loaded(stored({ balance = 300, earned = 400 }), "jobA:1:0")
	local b = loaded(stored(), "jobA:2:0")
	ProfileRules.gift(a, b, DEAR, "JUN", T0, R, true)
	b.stored = stored({ owned = { [DEAR] = true } }) -- the recipient's store gained it meanwhile
	local outcome, out = save(a, stored({ balance = 300, earned = 400 }))
	eq(out.balance, 0, "the payment landed")
	refused("owned", "not delivered", ProfileRules.deliver(a, outcome.deliver[1], R))
	eq(#b.ledger.entries, 0, "no duplicate entry")
	eq(view(a).balance, 300, "the 300 back in the view")
	local after = ProfileRules.merge(out, a.ledger, R)
	eq(after.balance, 300, "the 300 back in the store")
	eq(after.earned, 400, "a refund isn't earned")
end)

test("merge: a purchase made while the load had failed is kept, floored at 0 (b25-15)", function()
	local s = ProfileRules.session("jobA:1:0", nil, false)
	for _, area in { "HwaMain", "HwaLower", "Umbra", "Eclipse" } do
		ProfileRules.visit(s, area, T0, R)
	end
	truthy(ProfileRules.buy(s, CHEAP, T0, R), "bought with the session's points")
	ProfileRules.loaded(s, stored({ balance = 0, visits = { HwaMain = true, HwaLower = true, Umbra = true } }))
	local out, _, refused = ProfileRules.merge(s.stored, s.ledger, R)
	truthy(out.owned[CHEAP], "kept though the store couldn't cover it")
	eq(out.balance, 0, "0 + 25 - 100, floored")
	eq(#refused, 0, "nothing refused")
end)

test("merge: a save drops the entries it covered", function()
	local s = loaded(stored({ balance = 10 }))
	meal(s, "t1:1:0", "t1", 3, T0, T0 + 600)
	ProfileRules.visit(s, "Street", T0, R)
	local covered = #s.ledger.entries
	local out = ProfileRules.merge(s.stored, s.ledger, R)
	ProfileRules.toast(s, { meal = "t2:1:0", atTable = 2 }, T0, R) -- lands while the save is in flight
	ProfileRules.saved(s, out, covered)
	eq(#s.ledger.entries, 1, "the toast stays")
	eq(view(s).balance, 10 + 20 + 25 + 5, "nothing counted twice")
	local next = ProfileRules.merge(out, s.ledger, R)
	eq(next.balance, 60, "the next save adds the toast alone")
end)

test("merge: the grant-id memory keeps the newest", function()
	local small = table.clone(K)
	small.GrantMemory = 3
	local R3 = ProfileRules.new(small, SHOP, STARS)
	local s = loaded(stored({ grants = { "old1", "old2" } }))
	for i = 1, 2 do
		ProfileRules.count(s, "refills", 1, T0, R3)
	end
	local out = ProfileRules.merge(s.stored, s.ledger, R3)
	eq(#out.grants, 3, "bounded")
	eq(out.grants[1], "old2", "the oldest dropped")
	eq(out.grants[3], "jobA:1:0:count:2", "the newest kept")
	eq(out.stats.refills, 2, "both counted")
end)

-- ---------------------------------------------------------------- the grants
test("meal: bites and the seating", function()
	local s = loaded(stored())
	refused("bites", "2 bites", meal(s, "a:1:0", "a", 2, T0, T0 + 600))
	local s2 = loaded(stored())
	local ok, e = meal(s2, "a:1:0", "a", 3, T0, T0 + 600)
	truthy(ok and e.points == 20 and e.kind == "Meal", "3 bites: a MEAL of 20")
	refused("granted", "the same meal id again", meal(s2, "a:1:0", "a", 3, T0, T0 + 600))
	refused("seating", "back 119 s after leaving", meal(s2, "a:1:719", "a", 5, T0 + 719, T0 + 900))
	truthy(meal(s2, "a:1:1020", "a", 5, T0 + 1020, T0 + 1500), "120 s after the last sitting ended: a new seating")
	truthy(meal(s2, "b:1:1500", "b", 5, T0 + 1500, T0 + 1800), "another seat at once")
	local s3 = loaded(stored())
	meal(s3, "a:1:0", "a", 3, T0, T0 + 600)
	truthy(meal(s3, "a:1:720", "a", 3, T0 + 720, T0 + 900), "exactly 120 s away")
	-- a sitting with too few bites doesn't use the seating up: back within the 2 minutes, a meal still counts
	local s4 = loaded(stored())
	refused("bites", "a sip", meal(s4, "a:1:0", "a", 1, T0, T0 + 300))
	truthy(meal(s4, "a:1:330", "a", 4, T0 + 330, T0 + 900), "the same seating's first meal")
	eq(view(s4).stats.meals, 1, "one meal")
	refused("event", "no seat", ProfileRules.meal(s4, { id = "x" }, T0, R))
end)

test("meal: the sitting ends when the player left (ev.left), else now", function()
	-- a kept meal (carried tools, brief 37 answer 80): left the seat at T0 + 600, its MealComplete late, at T0 + 720 as
	-- they sit at the seat again; the next sitting there is a new seating 120 s after the real leave
	local s = loaded(stored())
	local ev = { id = "a:1:0", seat = "a", bites = 3, start = T0, left = T0 + 600 }
	truthy(ProfileRules.meal(s, ev, T0 + 720, R), "the kept meal's MEAL")
	truthy(meal(s, "a:1:720", "a", 4, T0 + 720, T0 + 1200), "120 s after the real leave: a second MEAL")
	-- back 119 s after the real leave: the same seating
	local s2 = loaded(stored())
	ev = { id = "a:1:0", seat = "a", bites = 3, start = T0, left = T0 + 600 }
	ProfileRules.meal(s2, ev, T0 + 719, R)
	refused("seating", "back 119 s after the real leave", meal(s2, "a:1:719", "a", 4, T0 + 719, T0 + 1200))
	-- no left: the sitting ends at the event (now), so the same late meal leaves no time away
	local s3 = loaded(stored())
	ProfileRules.meal(s3, { id = "a:1:0", seat = "a", bites = 3, start = T0 }, T0 + 720, R)
	refused("seating", "no left: ended at the event", meal(s3, "a:1:720", "a", 4, T0 + 720, T0 + 1200))
	-- a left after now, or not a number, is not trusted: now
	local s4 = loaded(stored())
	ProfileRules.meal(s4, { id = "a:1:0", seat = "a", bites = 3, start = T0, left = T0 + 9999 }, T0 + 720, R)
	refused("seating", "a left in the future", meal(s4, "a:1:720", "a", 4, T0 + 720, T0 + 1200))
	local s5 = loaded(stored())
	ProfileRules.meal(s5, { id = "a:1:0", seat = "a", bites = 3, start = T0, left = "x" }, T0 + 720, R)
	refused("seating", "a left that is not a number", meal(s5, "a:1:720", "a", 4, T0 + 720, T0 + 1200))
end)

local function chef(session, mealId, checked, grilled, burnt)
	return ProfileRules.chef(session, { id = mealId, checked = checked, grilled = grilled, burnt = burnt }, T0, R)
end
local function spill(session, mealId, n)
	return ProfileRules.spill(session, { id = mealId, count = n }, T0, R)
end

test("chef: checked, 3 grilled at least, none burnt, once per meal", function()
	local s = loaded(stored({ balance = 50 }))
	refused("checked", "no CHECK", chef(s, "a:1:0", false, 5, 0))
	refused("pieces", "2 grilled", chef(s, "a:1:0", true, 2, 0))
	refused("burnt", "one burnt", chef(s, "a:1:0", true, 6, 1))
	local ok, e = chef(s, "a:1:0", true, 3, 0)
	truthy(ok and e.points == 10 and e.kind == ProfileRules.KIND.Chef, "3 grilled, none burnt: CHEF 10")
	refused("granted", "the same meal again", chef(s, "a:1:0", true, 4, 0))
	truthy(chef(s, "a:1:900", true, 3, 0), "the next meal earns again")
	eq(view(s).balance, 70, "50 and two CHEFs")
	refused("event", "no meal id", ProfileRules.chef(s, { checked = true, grilled = 3, burnt = 0 }, T0, R))
	refused("event", "no counts", ProfileRules.chef(s, { id = "b:1:0", checked = true }, T0, R))
end)

test("spill: the 3rd in a meal takes 5, once, never below 0", function()
	local s = loaded(stored({ balance = 50 }))
	refused("free", "the first spill", spill(s, "a:1:0", 1))
	refused("free", "the second", spill(s, "a:1:0", 2))
	local ok, e = spill(s, "a:1:0", 3)
	truthy(ok and e.price == 5 and e.kind == ProfileRules.KIND.Spill, "the third: 5 taken")
	refused("granted", "the fourth", spill(s, "a:1:0", 4))
	refused("granted", "the third reported again", spill(s, "a:1:0", 3))
	eq(view(s).balance, 45, "50 less 5")
	truthy(spill(s, "a:1:900", 3), "the next meal's third")
	eq(view(s).balance, 40, "less 5 again")
	local poor = loaded(stored({ balance = 2 }))
	local _, e2 = spill(poor, "a:1:0", 3)
	eq(e2.price, 2, "only the 2 there are")
	eq(view(poor).balance, 0, "down to 0, not below")
	local _, gain = chef(poor, "b:1:0", true, 3, 0)
	truthy(gain, "a CHEF after")
	eq(view(poor).balance, 10, "the CHEF whole: the spill took only what there was")
	local broke = loaded(stored({ balance = 0 }))
	refused("balance", "nothing to take", spill(broke, "a:1:0", 3))
	eq(view(broke).balance, 0, "still 0")
	refused("event", "no count", ProfileRules.spill(s, { id = "c:1:0" }, T0, R))
end)

test("toast: the first of each meal earns, every one counts", function()
	local s = loaded(stored())
	local _, e1 = ProfileRules.toast(s, { meal = "a:1:0", atTable = 2 }, T0, R)
	local _, e2 = ProfileRules.toast(s, { meal = "a:1:0", atTable = 3 }, T0, R)
	local _, e3 = ProfileRules.toast(s, { atTable = 4 }, T0, R)
	local _, e4 = ProfileRules.toast(s, { meal = "b:1:0", atTable = 5 }, T0, R)
	eq(e1.points, 5, "during the meal")
	eq(e2.points, 0, "the same meal again")
	eq(e3.points, 0, "not during a meal")
	eq(e4.points, 5, "the next meal")
	local v = view(s)
	eq(v.balance, 10, "5 + 5")
	eq(v.stats.toasts, 4, "every toast counted")
	eq(v.best.toastTable, 5, "the most at one table")
	truthy(not v.owned.title_full_table, "5 at the table: no FULL TABLE")
	ProfileRules.toast(s, { atTable = 6 }, T0, R)
	truthy(view(s).owned.title_full_table, "6 at one table: FULL TABLE")
	local kept = ProfileRules.merge(stored({ best = { toastTable = 8 } }), s.ledger, R)
	eq(kept.best.toastTable, 8, "a best keeps the higher")
end)

-- F3-04 (the user's answer to review question 9): a toast's MOON only during a meal. A seated toast with no served
-- meal (the food side sends no meal id) counts but earns nothing, at any number of tables and after a rejoin.
test("toast: no meal, no MOON, table after table", function()
	local s = loaded(stored())
	for _, key in { "t1", "t2", "t3" } do
		local ok, e = ProfileRules.toast(s, { sitting = key, atTable = 1 }, T0, R)
		truthy(ok, "counted at " .. key)
		eq(e.points, 0, "no meal at " .. key)
	end
	local again = loaded(stored(), "jobB:1:0") -- a rejoin: a new session's memory
	local _, e = ProfileRules.toast(again, { sitting = "t1", atTable = 1 }, T0 + 60, R)
	eq(e.points, 0, "no meal after a rejoin either")
	eq(view(s).balance, 0, "nothing earned")
	eq(view(s).stats.toasts, 3, "every toast counted")
end)

test("toast: a meal earns once, until its MealComplete; the next meal earns again", function()
	local s = loaded(stored())
	local _, e1 = ProfileRules.toast(s, { meal = "t4:1:0", atTable = 2 }, T0, R)
	local _, e2 = ProfileRules.toast(s, { meal = "t4:1:0", atTable = 2 }, T0 + 60, R)
	eq(e1.points, 5, "the first toast of the meal")
	eq(e2.points, 0, "the same meal")
	meal(s, "t4:1:0", "t4", 3, T0, T0 + 600) -- the meal completes: its memory goes
	local _, e3 = ProfileRules.toast(s, { meal = "t4:1:900000", atTable = 2 }, T0 + 900, R)
	eq(e3.points, 5, "the next meal at t4")
	meal(s, "t4:1:900000", "t4", 1, T0 + 900, T0 + 1200) -- too few bites: no MEAL
	local _, e4 = ProfileRules.toast(s, { meal = "t4:1:1500000", atTable = 2 }, T0 + 1500, R)
	eq(e4.points, 5, "a meal after a meal without MEAL")
	eq(view(s).balance, 5 + 20 + 5 + 5, "three toasts' 5 and one MEAL")
	truthy(s.memory.toasted["t4:1:0"] == nil and s.memory.toasted["t4:1:900000"] == nil, "ended meals forgotten")
end)

test("job and shift: on shift, minutes and jobs", function()
	local s = loaded(stored())
	refused("shift", "a job off shift", ProfileRules.job(s, {}, T0, R))
	refused("shift", "clock out off shift", ProfileRules.clockOut(s, T0, R))
	truthy(ProfileRules.clockIn(s, "Cook", T0), "clock in")
	refused("shift", "clock in twice", ProfileRules.clockIn(s, "Pass", T0))
	for _ = 1, 3 do
		truthy(ProfileRules.job(s, {}, T0, R), "a job")
	end
	refused("short", "4 min 59 s of the first shift", ProfileRules.clockOut(s, T0 + 299, R))
	eq(view(s).balance, 15, "the jobs still count")
	ProfileRules.clockIn(s, "Cook", T0 + 1000)
	ProfileRules.job(s, {}, T0, R)
	ProfileRules.job(s, {}, T0, R)
	refused("jobs", "5 min with 2 jobs", ProfileRules.clockOut(s, T0 + 1300, R))
	ProfileRules.clockIn(s, "Bartender", T0 + 2000)
	refused("stat", "an unknown stat", ProfileRules.job(s, { stat = "cocktails" }, T0, R))
	for _ = 1, 3 do
		ProfileRules.job(s, { stat = "drinksMixed" }, T0, R)
	end
	local ok, e = ProfileRules.clockOut(s, T0 + 2900, R)
	truthy(ok and e.points == 50, "15 min with 3 jobs: a SHIFT of 50")
	local v = view(s)
	eq(v.shifts.Bartender, 1, "counted for the role")
	eq(v.shifts.Cook, nil, "the short shifts aren't")
	eq(v.stats.drinksMixed, 3, "drinks mixed")
	eq(v.balance, 15 + 10 + 15 + 50, "8 jobs and a shift")
	-- the first shift saved, the 15 minutes apply: a later shift of 14 min 59 s is short, one of 15 min pays
	ProfileRules.clockIn(s, "Cook", T0 + 3000)
	for _ = 1, 3 do
		ProfileRules.job(s, {}, T0, R)
	end
	refused("short", "14 min 59 s after the first shift", ProfileRules.clockOut(s, T0 + 3899, R))
	ProfileRules.clockIn(s, "Cook", T0 + 4000)
	for _ = 1, 3 do
		ProfileRules.job(s, {}, T0, R)
	end
	truthy(ProfileRules.clockOut(s, T0 + 4900, R), "15 min pays")
end)

test("the first shift ever pays after 5 minutes with 3 jobs, kept once saved: a fresh profile's 5 min counts", function()
	local s = loaded(stored())
	ProfileRules.clockIn(s, "Host", T0)
	for _ = 1, 3 do
		ProfileRules.job(s, {}, T0, R)
	end
	local ok, e = ProfileRules.clockOut(s, T0 + 300, R)
	truthy(ok and e.points == 50, "5 min with 3 jobs is a SHIFT")
	eq(view(s).shifts.Host, 1, "saved for the role")
end)

test("a session whose load failed is held to the normal bar, never the first shift's (a veteran is not paid at 5 min)", function()
	local s = ProfileRules.session("sid", nil, false) -- load failed: the session views a blank profile (shifts == 0)
	ProfileRules.clockIn(s, "Host", T0)
	for _ = 1, 3 do
		ProfileRules.job(s, {}, T0, R)
	end
	refused("short", "5 min on a blind session", ProfileRules.clockOut(s, T0 + 300, R))
	ProfileRules.clockIn(s, "Host", T0 + 1000)
	for _ = 1, 3 do
		ProfileRules.job(s, {}, T0, R)
	end
	local ok, e = ProfileRules.clockOut(s, T0 + 1900, R)
	truthy(ok and e.points == 50, "15 min pays SHIFT even blind")
end)

test("a DJ turn: Completed pays SHIFT whatever its length and jobs, Forfeit pays none and ends the shift", function()
	-- catches a completed turn held to the bar (item 78), a forfeited one paid, or a forfeit that leaves the shift open
	local s = loaded(stored({ shifts = { Dj = 1 } }))
	ProfileRules.clockIn(s, "Dj", T0)
	local ok, e = ProfileRules.clockOut(s, T0 + 60, R, ProfileShift.How.Completed)
	truthy(ok and e.points == 50, "a minute with no jobs, completed: a SHIFT of 50")
	eq(view(s).shifts.Dj, 2, "saved as a Dj shift")
	ProfileRules.clockIn(s, "Dj", T0 + 100)
	for _ = 1, 3 do
		ProfileRules.job(s, {}, T0, R)
	end
	refused(
		"forfeit",
		"a forfeit after 15 min with 3 jobs",
		ProfileRules.clockOut(s, T0 + 1100, R, ProfileShift.How.Forfeit)
	)
	eq(view(s).shifts.Dj, 2, "not saved")
	eq(view(s).balance, 50 + 15, "the SHIFT and the jobs only")
	refused("shift", "the forfeit ended the shift", ProfileRules.clockOut(s, T0 + 1200, R))
	ProfileRules.clockIn(s, "Dj", T0 + 2000)
	refused("short", "no reason: the bar as ever", ProfileRules.clockOut(s, T0 + 2060, R))
end)

test("visit: each area once ever", function()
	local s = loaded(stored({ visits = { Umbra = true } }))
	refused("area", "not an area", ProfileRules.visit(s, "Kitchen", T0, R))
	refused("once", "stored already", ProfileRules.visit(s, "Umbra", T0, R))
	local ok, e = ProfileRules.visit(s, "Terrace", T0, R)
	truthy(ok and e.points == 25, "first time: 25")
	refused("once", "the second time", ProfileRules.visit(s, "Terrace", T0 + 60, R))
	eq(ProfileRules.stat(view(s), "venues"), 2, "venues")
end)

test("daily: the first join each UTC day, at 00:00 UTC", function()
	local before = T0 - 1 -- 23:59:59 of day 19999
	local s = loaded(stored({ lastDaily = 19998 }))
	local ok, e = ProfileRules.daily(s, before, R)
	truthy(ok and e.points == 10 and e.day == 19999, "day 19999's first join")
	refused("day", "again that day", ProfileRules.daily(s, before, R))
	truthy(ProfileRules.daily(s, T0, R), "00:00 UTC: day 20000")
	refused("day", "later on day 20000", ProfileRules.daily(s, T0 + DAY - 1, R))
	eq(view(s).stats.nightsOut, 2, "two nights out")
	eq(ProfileRules.day(T0 + DAY - 1, R), 20000, "23:59:59 is still day 20000")
	refused("day", "stored on this day", ProfileRules.daily(loaded(stored({ lastDaily = 20000 })), T0 + 5, R))
	-- a failed-load session grants it locally; the stored day decides at the merge
	local f = ProfileRules.session("jobB:1:0", nil, false)
	truthy(ProfileRules.daily(f, T0 + 5, R), "unknown store: granted for the session")
	local out = ProfileRules.merge(stored({ balance = 7, lastDaily = 20000 }), f.ledger, R)
	eq(out.balance, 7, "the store had today's: not again")
	eq(out.stats.nightsOut, nil, "nor its night out")
end)

test("celeb: once per star per server night", function()
	local s = loaded(stored())
	refused("star", "not a star", ProfileRules.celeb(s, "someone", "jobA", 3, T0, R))
	local ok, e = ProfileRules.celeb(s, "han_seoah", "jobA", 3, T0, R)
	truthy(ok and e.points == 15, "met: 15")
	refused("night", "again that night", ProfileRules.celeb(s, "han_seoah", "jobA", 3, T0, R))
	truthy(ProfileRules.celeb(s, "hexa", "jobA", 3, T0, R), "another star that night")
	truthy(ProfileRules.celeb(s, "han_seoah", "jobA", 4, T0, R), "the next night")
	truthy(ProfileRules.celeb(s, "han_seoah", "jobB", 3, T0, R), "another server's night 3")
	-- a rejoin on the same server and night, after a save
	local saved = ProfileRules.merge(s.stored, s.ledger, R)
	refused("night", "a rejoin the same night", ProfileRules.celeb(loaded(saved, "jobA:1:9"), "han_seoah", "jobA", 3,
		T0, R))
	eq(ProfileRules.stat(saved, "celebsMet"), 2, "two stars met")
	eq(saved.balance, 60, "four meetings")
end)

test("umbra: once ever, with its title", function()
	local s = loaded(stored())
	local ok, e = ProfileRules.umbra(s, T0, R)
	truthy(ok and e.points == 100, "found: 100")
	refused("once", "found again", ProfileRules.umbra(s, T0 + 9, R))
	local v = view(s)
	truthy(v.owned.title_umbra_initiate, "UMBRA INITIATE")
	eq(v.umbra, T0, "when")
	eq(ProfileRules.stat(v, "umbraFound"), 1, "the stat")
	refused("once", "stored", ProfileRules.umbra(loaded(stored({ umbra = 5 })), T0, R))
	local f = ProfileRules.session("jobB:1:0", nil, false)
	ProfileRules.umbra(f, T0, R)
	eq(ProfileRules.merge(stored({ umbra = 5, balance = 1 }), f.ledger, R).balance, 1,
		"a failed-load session's find, stored already: no second 100")
end)

test("cards: once per star; STEEL and STARSTRUCK", function()
	local s = loaded(stored())
	refused("star", "not a star", ProfileRules.card(s, "nobody", T0, R))
	for i = 1, 4 do
		truthy(ProfileRules.card(s, UNBROKEN[i], T0 + i, R), "card " .. UNBROKEN[i])
	end
	refused("once", "a card again", ProfileRules.card(s, UNBROKEN[1], T0, R))
	truthy(not view(s).owned.title_steel, "four of five: no STEEL")
	ProfileRules.card(s, UNBROKEN[5], T0, R)
	truthy(view(s).owned.title_steel, "all five: STEEL")
	eq(view(s).balance, 0, "cards earn no MOON")
	eq(ProfileRules.stat(view(s), "photocards"), 5, "photocards")
	local ids = {}
	for id in STARS do
		table.insert(ids, id)
	end
	local m = loaded(stored())
	for i = 1, 10 do
		ProfileRules.celeb(m, ids[i], "jobA", 1, T0, R)
	end
	truthy(not view(m).owned.title_starstruck, "ten of eleven: no STARSTRUCK")
	ProfileRules.celeb(m, ids[11], "jobA", 1, T0, R)
	truthy(view(m).owned.title_starstruck, "every star: STARSTRUCK")
	-- no roster yet: no star rule holds
	local none = ProfileRules.new(K, Catalogue, nil)
	local all = stored({ album = { unbroken_gaeul = 1 }, met = { hexa = true } })
	truthy(not ProfileRules.holds(all, Catalogue.Items.title_steel.earn, none), "STEEL with no roster")
	truthy(not ProfileRules.holds(all, Catalogue.Items.title_starstruck.earn, none), "STARSTRUCK with no roster")
end)

test("titles from stats, unlocked in the merge", function()
	local s = loaded(stored({ stats = { perfectPieces = 95 }, shifts = { Cook = 24 } }))
	ProfileRules.count(s, "perfectPieces", 4, T0, R)
	truthy(not view(s).owned.title_grill_master, "99 pieces")
	ProfileRules.count(s, "perfectPieces", 1, T0, R)
	truthy(view(s).owned.title_grill_master, "100 pieces: GRILL MASTER")
	-- a failed-load session sees 5 pieces; the stored 95 makes 100 at the merge
	local f = ProfileRules.session("jobB:1:0", nil, false)
	ProfileRules.count(f, "perfectPieces", 5, T0, R)
	truthy(not view(f).owned.title_grill_master, "the session alone: 5")
	truthy(ProfileRules.merge(stored({ stats = { perfectPieces = 95 } }), f.ledger, R).owned.title_grill_master,
		"stored 95 + 5 at the merge")
	ProfileRules.clockIn(s, "Cook", T0)
	for _ = 1, 3 do
		ProfileRules.job(s, {}, T0, R)
	end
	ProfileRules.clockOut(s, T0 + 900, R)
	truthy(view(s).owned.title_head_chef, "the 25th cook shift: HEAD CHEF")
	refused("stat", "not a counter", ProfileRules.count(s, "balance", 1, T0, R))
	refused("stat", "nothing to count", ProfileRules.count(s, "refills", 0, T0, R))
	local d = loaded(stored({ shifts = { Dj = 9 }, stats = { drinksMixed = 49, guestsSeated = 100 } }))
	truthy(view(d).owned.title_maitre_d, "100 guests seated: MAITRE D'")
	truthy(not view(d).owned.title_barkeep and not view(d).owned.title_selecta, "49 drinks, 9 DJ shifts")
end)

test("HEAD CHEF: 25 Cook shifts or 40 perfect dishes, neither one short", function()
	local function chef(fields)
		return view(loaded(stored(fields))).owned.title_head_chef
	end
	truthy(chef({ shifts = { Cook = 25 } }), "25 Cook shifts must unlock it (the shifts arm is dead if not)")
	truthy(not chef({ shifts = { Cook = 24 } }), "24 Cook shifts must not (off by one in the shifts arm)")
	truthy(chef({ stats = { perfectDishes = 40 } }), "40 perfect dishes must unlock it (the stat arm is dead if not)")
	truthy(not chef({ stats = { perfectDishes = 39 } }), "39 perfect dishes must not (off by one in the stat arm)")
	truthy(not chef({ shifts = { Cook = 24 }, stats = { perfectDishes = 39 } }), "two near misses must not add up")
end)

test("sky garden nights: once per server night, CLOUD WATCHER at 10", function()
	local s = loaded(stored())
	for night = 1, 9 do
		truthy(ProfileRules.skyGarden(s, "jobA", night, T0, R), "night " .. night)
	end
	refused("night", "the same night", ProfileRules.skyGarden(s, "jobA", 9, T0, R))
	truthy(not view(s).owned.title_cloud_watcher, "9 nights")
	ProfileRules.skyGarden(s, "jobA", 10, T0, R)
	truthy(view(s).owned.title_cloud_watcher, "10 nights: CLOUD WATCHER")
end)

test("nights out: LOCAL at 30", function()
	local s = loaded(stored({ stats = { nightsOut = 28 }, lastDaily = 19998 }))
	truthy(ProfileRules.daily(s, T0, R), "the 29th night out")
	eq(view(s).stats.nightsOut, 29, "29 nights out")
	truthy(not view(s).owned.title_local, "29 nights")
	truthy(ProfileRules.daily(s, T0 + DAY, R), "the 30th night out")
	truthy(view(s).owned.title_local, "30 nights: LOCAL")
end)

-- ---------------------------------------------------------------- the shop
test("buy: refusals and the balance", function()
	local s = loaded(stored({ balance = 250, owned = { cup_brass_soju = true } }))
	refused("item", "unknown", ProfileRules.buy(s, "cup_gold", T0, R))
	refused("earned", "an earned title", ProfileRules.buy(s, "title_grill_master", T0, R))
	refused("owned", "owned", ProfileRules.buy(s, "cup_brass_soju", T0, R))
	refused("balance", "300 > 250", ProfileRules.buy(s, DEAR, T0, R))
	local ok, e = ProfileRules.buy(s, "cup_crystal_tumbler", T0, R)
	truthy(ok and e.price == 250, "exactly the balance")
	eq(view(s).balance, 0, "spent")
	refused("owned", "bought now", ProfileRules.buy(s, "cup_crystal_tumbler", T0, R))
end)

test("gift: the sender pays, the recipient gets it with a ribbon", function()
	local a = loaded(stored({ balance = 400 }), "jobA:1:0")
	local b = loaded(stored({ balance = 0, owned = { pin_hexa = true } }), "jobA:2:0")
	refused("self", "to oneself", ProfileRules.gift(a, a, "pin_brass_moon", "JUN", T0, R))
	refused("owned", "the recipient owns it", ProfileRules.gift(a, b, "pin_hexa", "JUN", T0, R))
	refused("earned", "an earned title", ProfileRules.gift(a, b, "title_steel", "JUN", T0, R))
	refused("balance", "600 > 400", ProfileRules.gift(a, b, "face_hexa_mask", "JUN", T0, R))
	local ok, paid, got = ProfileRules.gift(a, b, "neck_pearl_strand", "JUN", T0, R)
	truthy(ok and paid.price == 400 and got.from == "JUN", "given")
	local va, vb = view(a), view(b)
	eq(va.balance, 0, "the sender paid 400")
	truthy(not va.owned.neck_pearl_strand, "the sender doesn't get it")
	truthy(vb.owned.neck_pearl_strand, "the recipient owns it")
	eq(vb.gifts.neck_pearl_strand, "JUN", "the ribbon")
	eq(vb.balance, 0, "the recipient paid nothing")
	refused("owned", "given twice", ProfileRules.gift(loaded(stored({ balance = 999 }), "jobA:3:0"), b,
		"neck_pearl_strand", "MINA", T0, R))
end)

test("equip: owned, one per slot, titles too", function()
	local s = loaded(stored({ owned = { head_black_cap = true, head_dj_headset = true, move_tutting = true,
		title_regular = true } }))
	refused("slot", "not a slot", ProfileRules.equip(s, "FEET", "head_black_cap", T0, R))
	refused("slot", "a move is played, not worn", ProfileRules.equip(s, "MOVE", "move_tutting", T0, R))
	refused("item", "the wrong slot", ProfileRules.equip(s, "FACE", "head_black_cap", T0, R))
	refused("owned", "not owned", ProfileRules.equip(s, "HEAD", "head_club_visor", T0, R))
	truthy(ProfileRules.equip(s, "HEAD", "head_black_cap", T0, R), "the cap")
	truthy(ProfileRules.equip(s, "HEAD", "head_dj_headset", T0, R), "then the headset")
	truthy(ProfileRules.equip(s, "TITLE", "title_regular", T0, R), "a title")
	local v = view(s)
	eq(v.equipped.HEAD, "head_dj_headset", "one per slot: the latest")
	eq(v.equipped.TITLE, "title_regular", "the title")
	refused("owned", "an earned title not unlocked", ProfileRules.equip(s, "TITLE", "title_umbra_initiate", T0, R))
	ProfileRules.umbra(s, T0, R)
	truthy(ProfileRules.equip(s, "TITLE", "title_umbra_initiate", T0, R), "unlocked, then worn")
	truthy(ProfileRules.equip(s, "HEAD", nil, T0, R), "taken off")
	local out = ProfileRules.merge(stored({ owned = { head_black_cap = true, head_dj_headset = true, title_regular = true },
		equipped = { HEAD = "head_black_cap", PIN = "pin_hexa" } }), s.ledger, R)
	eq(out.equipped.HEAD, nil, "the session's latest: off")
	eq(out.equipped.TITLE, "title_umbra_initiate", "the unlocked title worn")
	eq(out.equipped.PIN, "pin_hexa", "a slot the session didn't touch")
end)

-- STAFF (brief 25 answer 3): every sold item usable, nothing owned or spent; earned things stay the profile's own
test("staff: equips an unowned item; nothing stored as owned, the balance unchanged", function()
	local s = loaded(stored({ balance = 50, earned = 50, owned = { head_black_cap = true },
		equipped = { HEAD = "head_black_cap" } }))
	refused("owned", "not staff", ProfileRules.equip(s, "HEAD", "head_club_visor", T0, R))
	truthy(ProfileRules.equip(s, "HEAD", "head_club_visor", T0, R, true), "staff: the visor (400, not owned)")
	truthy(ProfileRules.equip(s, "TITLE", "title_vip", T0, R, true), "staff: a bought title")
	refused("owned", "an earned title is never sold", ProfileRules.equip(s, "TITLE", "title_steel", T0, R, true))
	refused("slot", "a move is played, not worn", ProfileRules.equip(s, "MOVE", "move_tutting", T0, R, true))
	local plain = view(s)
	truthy(ProfileRules.usable(plain, "move_tutting", true, R), "staff: a move to play")
	truthy(not ProfileRules.usable(plain, "move_tutting", false, R), "not staff: not owned")
	truthy(not ProfileRules.usable(plain, "title_steel", true, R), "staff: an earned title not earned")
	local v = ProfileRules.view(s, R, true)
	eq(v.equipped.HEAD, "head_club_visor", "staff's view: the visor worn")
	eq(v.equipped.TITLE, "title_vip", "staff's view: VIP worn")
	truthy(not v.owned.head_club_visor and not v.owned.title_vip, "neither owned")
	eq(v.balance, 50, "nothing spent")
	-- the save (merged without staff): the unowned equips are never stored
	local out = ProfileRules.merge(s.stored, s.ledger, R)
	eq(out.equipped.HEAD, "head_black_cap", "the stored cap stays the stored equip")
	eq(out.equipped.TITLE, nil, "no title stored")
	truthy(not out.owned.head_club_visor and not out.owned.title_vip, "nothing stored as owned")
	eq(out.balance, 50, "the stored balance unchanged")
end)

test("staff revoked: the unowned equips dropped, an earned title kept", function()
	local s = loaded(stored({ owned = { head_black_cap = true }, equipped = { HEAD = "head_black_cap" } }))
	truthy(ProfileRules.umbra(s, T0, R), "UMBRA found: 100 and UMBRA INITIATE")
	truthy(ProfileRules.equip(s, "HEAD", "head_club_visor", T0, R, true), "staff: the visor")
	truthy(ProfileRules.equip(s, "PIN", "pin_hexa", T0, R, true), "staff: the HEXA pin")
	truthy(ProfileRules.equip(s, "TITLE", "title_umbra_initiate", T0, R, true), "the earned title")
	truthy(ProfileRules.revoke(s, R), "two equips dropped")
	local v = ProfileRules.view(s, R, false)
	eq(v.equipped.HEAD, "head_black_cap", "the visor off: the stored cap again")
	eq(v.equipped.PIN, nil, "the pin off")
	eq(v.equipped.TITLE, "title_umbra_initiate", "the earned title kept on")
	truthy(v.owned.title_umbra_initiate and v.umbra, "earned stays earned")
	eq(v.balance, 100, "UMBRA's 100, nothing spent")
	refused("owned", "the visor no longer usable", ProfileRules.equip(s, "HEAD", "head_club_visor", T0, R, false))
	eq(ProfileRules.revoke(s, R), false, "nothing more to drop")
end)

test("staff and gifts: a staff sender pays; a staff recipient gets the item owned", function()
	local a = loaded(stored({ balance = 300 }), "jobA:1:0")
	local b = loaded(stored({ balance = 0 }), "jobA:2:0")
	truthy(ProfileRules.equip(b, "HEAD", "head_black_cap", T0, R, true), "staff b wears the cap unowned")
	truthy(ProfileRules.gift(a, b, "head_black_cap", "JUN", T0, R), "staff a gives b the cap")
	eq(view(a).balance, 50, "the staff sender paid 250")
	local vb = view(b)
	truthy(vb.owned.head_black_cap, "the staff recipient owns it now")
	eq(vb.gifts.head_black_cap, "JUN", "with the ribbon")
	eq(ProfileRules.revoke(b, R), false, "owned: nothing to drop on revoke")
	eq(ProfileRules.merge(b.stored, b.ledger, R).equipped.HEAD, "head_black_cap", "the equip stored, owned now")
end)

test("stats: the three groups' rows", function()
	local p = stored({ stats = { meals = 3, nightsOut = 2 }, shifts = { Cook = 2, Dj = 1 }, visits = { Umbra = true },
		album = { hexa = 1, oda_ryu = 2 }, met = { hexa = true } })
	local rows = ProfileRules.statRows(p, R)
	eq(#rows, 15, "five rows in each group")
	eq(rows[1].name, "meals", "first")
	eq(rows[1].value, 3, "meals")
	eq(rows[6].name, "shifts", "the work group's first")
	eq(rows[6].value, 3, "shifts summed over roles")
	eq(rows[11].group, "Night", "the night group")
	eq(rows[11].value, 1, "venues")
	eq(rows[12].value, 1, "celebrities met")
	eq(rows[13].value, 2, "photocards")
	eq(rows[14].value, 0, "UMBRA not found")
	eq(rows[15].value, 2, "nights out")
end)

-- ---------------------------------------------------------------- Kit, as published
test("Kit.Profile.SkyCounters: each sky car goal stat is a Counter once, under the goals' keys", function()
	local GoalsNames = require("../../DalbitGoals/GoalsNames")
	local P = Kit.Profile
	local goalKeys = 0
	for key in GoalsNames.Flight do
		goalKeys += 1
		local stat = P.SkyCounters[key]
		truthy(stat ~= nil, key .. " has a stat")
		local n = 0
		for _, c in P.Counters do
			if c == stat then
				n += 1
			end
		end
		eq(n, 1, key .. "'s stat is in Counters once")
	end
	local keys = 0
	for _ in P.SkyCounters do
		keys += 1
	end
	eq(keys, goalKeys, "the same keys")
end)
test("Kit.Profile: the design's values", function()
	local P = Kit.Profile
	eq(P.Store, "DalbitProfile", "the store")
	eq(P.KeyPrefix, Kit.Settings.KeyPrefix, "the settings' key")
	eq(P.Version, 2, "the format")
	truthy(P.SaveDelay >= 6, "clear of the 6 s write limit")
	eq(P.DaySeconds, 86400, "a UTC day")
	local E = P.Earn
	eq(table.concat({ E.Welcome, E.Meal, E.Toast, E.Job, E.Shift, E.Visit, E.Daily, E.Celeb, E.Umbra }, ","),
		"100,20,5,5,50,25,10,15,100", "the earnings (decision 17)")
	eq(E.Chef, 10, "CHEF (item 43)")
	eq(P.Spend.Spill, 5, "SPILL (item 43)")
	eq(P.Chef.MinPieces, 3, "CHEF pieces")
	eq(P.Spill.Free, 2, "SPILL: the 3rd costs")
	eq(P.ToastWords[ProfileRules.KIND.Chef], "CHEF", "CHEF's toast word")
	eq(P.ToastWords[ProfileRules.KIND.Spill], "SPILL", "SPILL's toast word")
	eq(string.format(P.DebitToast, P.Spend.Spill, P.ToastWords.Spill), "-5 MOON SPILL", "SPILL's toast (C7)")
	eq(P.Meal.MinBites, 3, "MEAL bites")
	eq(P.Meal.AwaySeconds, 120, "MEAL away")
	eq(P.Shift.MinMinutes, 15, "SHIFT minutes")
	eq(P.Shift.MinJobs, 3, "SHIFT jobs")
	eq(P.FirstShift.MinMinutes, 5, "FIRST SHIFT minutes (item 44)")
	eq(P.FirstShift.MinJobs, 3, "FIRST SHIFT jobs")
	local steps = {}
	for _, step in P.Ranks.Steps do
		table.insert(steps, step.Name .. step.At)
	end
	eq(table.concat(steps, ","), "NEW0,CREW5,SENIOR15,LEAD30", "the ranks (items 34 and 49: the first is CREW)")
	eq(P.Ranks.UpMoon, 25, "a rank-up's MOON")
	eq(table.concat(P.Ranks.Roles, ","), "Host,Server,Cook,Pass,Bartender,Dj,CoatCheck,Security,VipHost", "the nine ladders")
	eq(P.Ranks.Piping.SENIOR .. P.Ranks.Piping.LEAD, "BrassGold", "the piping")
	truthy(P.Finish.Brass ~= nil and P.Finish.Gold ~= nil, "the piping's finishes are Kit.Profile.Finish's")
	eq(P.Team.Moon, 5, "TEAM MOON")
	eq(P.Team.Gap, 60, "TEAM at most one a minute")
	eq(P.RoleLocks.Bartender.Moon .. "," .. P.RoleLocks.Chef.Moon .. "," .. P.RoleLocks.Dj.Moon, "1000,1500,2500", "the role locks")
	eq(table.concat(P.RoleLocks.Chef.Roles, ","), "Cook,Pass", "Chef opens Cook and Pass")
	for key in P.RoleLocks do
		truthy(Kit.Store.Passes[key] ~= nil, key .. ": the lock's key is a Kit.Store pass")
	end
	eq(P.Actions.UnlockRole, "UnlockRole", "the UnlockRole action")
	eq(table.concat(P.VisitAreas, ","), "HwaMain,HwaLower,Umbra,Eclipse,Terrace,SkyGarden,Stadium,Street", "the areas")
	local rowsIn = { Table = 5, Work = 6, Night = 5 } -- Work adds MIX's greatSets to the five
	for _, group in P.StatGroups do
		eq(#P.Stats[group], rowsIn[group], "stats in " .. group)
	end
	local KR = ProfileRules.new(P, Catalogue, STARS) -- asserts the names the rules write are Kit's
	for _, item in Catalogue.List do
		local rule = item.earn
		for _, r in (if rule and rule.any then rule.any else { rule }) do
			if r.stat then
				truthy(KR.counters[r.stat], item.id .. ": its stat is a Kit.Profile counter")
			end
		end
		if rule and rule.best then
			truthy(KR.best[rule.best], item.id .. ": its best is Kit.Profile's")
		end
	end
	local roles = {}
	for _, staff in Kit.Npc.Staff do
		roles[staff.role] = true
	end
	truthy(roles[Catalogue.Items.title_head_chef.earn.any[1].shifts], "HEAD CHEF's role is Kit.Npc.Staff's")
	truthy(roles[Catalogue.Items.title_selecta.earn.shifts], "SELECTA's role is Kit.Npc.Staff's")
	for _, id in { "title_floor_captain", "title_pass_master", "title_door_captain", "title_coat_keeper", "title_vip_concierge" } do
		local rule = Catalogue.Items[id].earn
		truthy(roles[rule.shifts], id .. ": its role is Kit.Npc.Staff's")
		eq(rule.at, 30, id .. ": earned at LEAD")
	end
	for _, role in P.Ranks.Roles do
		truthy(roles[role], role .. ": a ladder's role is Kit.Npc.Staff's")
	end
	for key, lock in P.RoleLocks do
		for _, role in lock.Roles do
			truthy(roles[role], key .. ": " .. role .. " is Kit.Npc.Staff's")
		end
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
