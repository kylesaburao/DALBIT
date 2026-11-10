-- Offline tests for the house's and ECLIPSE's looks (phases 6a and 5q): HouseLookData's customers and staff,
-- ClubLookData's pit dancers, DJ and event looks, ClubberLookData's experienced clubbers, SeoulLookData's stadium DJs
-- and crowd (brief 42) and RaveLookData's dark techno crowd and DJs (brief 58; each rave DJ restyles the stadium DJ at
-- its index, the same person, so that pair alone may share name, face and skin), checked against what NpcLooks can
-- wear, the Kit.Npc.Staff roster,
-- Garments' kinds and the deny-lists in lookrules.luau (ECLIPSE and the house never wear daytime pieces). Run from the
-- repo root:
--     luau studio/npc/tests/looks.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. NpcLooks and Kit
-- touch Roblox at load, so what this checks against them is typed here as the tests' own, by hand from those files:
-- the kinds NpcLooks.describe takes per slot and the roster's count per uniform.
local HouseLookData = require("../HouseLookData")
local Garments = require("../Garments")
local ClubLookData = require("../../club/ClubLookData")
local ClubberLookData = require("../../club/ClubberLookData")
local SeoulLookData = require("../../club/SeoulLookData")
local RaveLookData = require("../../club/RaveLookData")
local StreetLookData = require("../../streets/StreetLookData")
local LookRules = require("./lookrules")

-- ---------------------------------------------------------------- harness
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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function check(cond: any, what: string)
	if not cond then
		error(what, 2)
	end
end

-- ---------------------------------------------------------------- what the looks are checked against
-- the kinds NpcLooks.describe takes in each slot (its CONSTANTS and the body's properties)
local SLOT_KINDS = {
	head = { ClassicHead = true },
	face = { ClassicFace = true },
	pants = { ClassicPants = true },
	hair = { Hair = true },
	accessories = { Hat = true, Face = true, Back = true },
	layered = {
		TShirt = true,
		Shirt = true,
		Sweater = true,
		Jacket = true,
		Pants = true,
		Shorts = true,
		DressSkirt = true,
	},
}
local BODY_PARTS = { "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" } -- each body slot takes its own name's kind
local SCALES = { "height", "width", "depth", "head", "proportion", "bodyType" }

-- Kit.Npc.Staff's roster, counted by uniform (its look key)
local ROSTER = {
	HwaHost = 1,
	HwaFront = 11, -- the nine servers and the glass bar's two bartenders
	Kitchen = 3, -- two line cooks and the pass
	UmbraBar = 1,
	EclipseStaff = 4, -- the service bar's two bartenders, the coat check, the VIP host
	EclipseSecurity = 1,
	HallDj = 1,
	CartBar = 1, -- the terrace drinks cart's bartender (brief 23 item 2)
}

-- the uniforms whose looks vary their clothes: ECLIPSE's staff, all in black, in a black tee, knit or shirt
local VARIED = { EclipseStaff = true }

-- each uniform's Part garments (the user's round 2 and round 4, Q14)
local UNIFORM_GARMENTS =
	{ HwaFront = "Apron", Kitchen = "ChefFront", UmbraBar = "Waistcoat", CartBar = "ShortApron,Towel,Headband" }

-- the pools' sizes and their women (two women to each man in ECLIPSE's pools, the 2:1 of 6e's crowd)
local CUSTOMERS, CUSTOMER_WOMEN = 56, 30
local PIT, B2B, EVENT = 16, 2, 12
-- the stadium's pools (brief 42, answers 41 and 42): seven DJs, the headliner first, and 24 crowd looks
local SEOUL_DJS, SEOUL_CROWD = 7, 24
-- the DJs' headphones and the headliner's white leather jacket, by catalogue id
local BLACK_HEADPHONES, WHITE_LEATHER_JACKET = 10467314620, 7192546798

-- the experienced clubbers (brief 18 item 25): the pool's size and the accents' shares the user settled (the chain on
-- about a third of the looks, the black cap on about a quarter, very long hair on about a third of the women), each
-- count within one look of its share
local CLUBBERS = 15
local CHAIN_SHARE, CAP_SHARE, LONG_HAIR_SHARE = 1 / 3, 1 / 4, 1 / 3
-- the cap, by catalogue id: Buddy's Black Cap
local BLACK_CAP = 3210191970
-- the Part garments no jacket may cover
local UNDER_NO_JACKET = { Harness = true, Chain = true }

-- ---------------------------------------------------------------- helpers
local function skinKey(c): string
	return string.format("%d,%d,%d", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end

local function idList(items): string
	local ids = {}
	for _, it in items do
		table.insert(ids, tostring(it.id))
	end
	return table.concat(ids, ",")
end

-- every house look with where it is: { look, where }
local function allLooks()
	local out = {}
	for i, l in HouseLookData.CUSTOMERS do
		table.insert(out, { look = l, where = "customer " .. i .. " " .. tostring(l.name) })
	end
	for key, pool in HouseLookData.STAFF do
		for i, l in pool do
			table.insert(out, { look = l, where = key .. " " .. i .. " " .. tostring(l.name) })
		end
	end
	return out
end

-- every ECLIPSE look with where it is: { look, where }; the pit dancers and Hina, the B2B DJs, the event's looks, the
-- clubbers, then the stadium's DJs and crowd
local function clubLooks()
	local out = {}
	for i, l in ClubLookData.LOOKS do
		table.insert(out, { look = l, where = "club " .. i .. " " .. tostring(l.name) })
	end
	for i, l in ClubLookData.B2B_LOOKS do
		table.insert(out, { look = l, where = "b2b " .. i .. " " .. tostring(l.name) })
	end
	for i, l in ClubLookData.EVENT_LOOKS do
		table.insert(out, { look = l, where = "event " .. i .. " " .. tostring(l.name) })
	end
	for i, l in ClubberLookData.LOOKS do
		table.insert(out, { look = l, where = "clubber " .. i .. " " .. tostring(l.name) })
	end
	for i, l in SeoulLookData.DJ_LOOKS do
		table.insert(out, { look = l, where = "seoul dj " .. i .. " " .. tostring(l.name) })
	end
	for i, l in SeoulLookData.CROWD_LOOKS do
		table.insert(out, { look = l, where = "seoul crowd " .. i .. " " .. tostring(l.name) })
	end
	for i, l in RaveLookData.DJ_LOOKS do
		table.insert(out, { look = l, where = "rave dj " .. i .. " " .. tostring(l.name) })
	end
	for i, l in RaveLookData.CROWD_LOOKS do
		table.insert(out, { look = l, where = "rave crowd " .. i .. " " .. tostring(l.name) })
	end
	return out
end

-- each stadium DJ and the rave DJ that restyles it (the same index in both DJ_LOOKS), both ways: the same person
local SAME_DJ = {}
for i, l in RaveLookData.DJ_LOOKS do
	local was = SeoulLookData.DJ_LOOKS[i]
	if was ~= nil then
		SAME_DJ[l], SAME_DJ[was] = was, l
	end
end

-- whether two looks are one stadium DJ and its rave restyle
local function sameDj(a, b): boolean
	return SAME_DJ[a] ~= nil and SAME_DJ[a] == b
end

-- the pit dancers (the club's looks but the DJ)
local function pitDancers()
	local out = {}
	for _, l in ClubLookData.LOOKS do
		if l.role == ClubLookData.DANCER then
			table.insert(out, l)
		end
	end
	return out
end

-- every item a look wears, with its slot's allowed kinds: { item, kinds, slot }
local function wornItems(l)
	local out = {}
	local function add(it, kinds, slot)
		table.insert(out, { item = it, kinds = kinds, slot = slot })
	end
	add(l.head, SLOT_KINDS.head, "head")
	add(l.face, SLOT_KINDS.face, "face")
	if l.pants then
		add(l.pants, SLOT_KINDS.pants, "pants")
	end
	add(l.hair, SLOT_KINDS.hair, "hair")
	for _, it in l.layered do
		add(it, SLOT_KINDS.layered, "layered")
	end
	for _, it in l.accessories do
		add(it, SLOT_KINDS.accessories, "accessories")
	end
	if l.body then
		for _, part in BODY_PARTS do
			add(l.body[part], { [part] = true }, "body." .. part)
		end
	end
	if l.shoes then
		add(l.shoes.left, { LeftShoe = true }, "shoes.left")
		add(l.shoes.right, { RightShoe = true }, "shoes.right")
	end
	return out
end

-- ---------------------------------------------------------------- tests
-- every house and club look
local function everyLook()
	local out = allLooks()
	for _, e in clubLooks() do
		table.insert(out, e)
	end
	return out
end

test("every look has every slot NpcLooks needs, and an intent", function()
	for _, e in everyLook() do
		local l, w = e.look, e.where
		check(type(l.name) == "string" and #l.name > 0, w .. ": no name")
		check(l.skin and type(l.skin.R) == "number", w .. ": no skin")
		for _, s in SCALES do
			check(type(l.scales[s]) == "number" and l.scales[s] > 0, w .. ": no scale " .. s)
		end
		check(l.head and l.face and l.hair, w .. ": a classic slot is empty")
		check(#l.layered > 0, w .. ": no layered clothes")
		check(type(l.accessories) == "table", w .. ": no accessories list")
		check(type(l.garments) == "table", w .. ": no garments list")
		check(type(l.intent) == "string" and #l.intent > 0, w .. ": no intent")
		check(not string.find(l.intent, "\n"), w .. ": the intent is more than one line")
		check(not string.find(l.intent, "\u{00B7}"), w .. ": a middle dot in the intent")
		check(not (l.pants and l.shoes), w .. ": classic pants paint their own shoes under the layered ones")
	end
end)

test("every item id is a positive integer of a kind its slot takes", function()
	for _, e in everyLook() do
		for _, x in wornItems(e.look) do
			local it = x.item
			check(it, `{e.where}: {x.slot} is empty`)
			local whole = type(it.id) == "number" and it.id == math.floor(it.id)
			check(whole and it.id > 0, `{e.where}: {x.slot} id {it.id}`)
			check(x.kinds[it.kind], `{e.where}: {x.slot} {it.name} is {it.kind}`)
			check(type(it.name) == "string" and #it.name > 0, `{e.where}: {x.slot} {it.id} has no name`)
		end
	end
end)

test("an id has one name and one kind everywhere", function()
	local seen = {}
	for _, e in everyLook() do
		for _, x in wornItems(e.look) do
			local it = x.item
			local was = seen[it.id]
			if was then
				eq(it.name, was.name, `{it.id}'s name`)
				eq(it.kind, was.kind, `{it.id}'s kind`)
			end
			seen[it.id] = it
		end
	end
end)

test("the customers: catalog.md's 40 and 5q's 16, 30 women and 26 men, 12 skin tones, no classic pants", function()
	local customers = HouseLookData.CUSTOMERS
	eq(#customers, CUSTOMERS, "customers")
	local women, skins, tones = 0, {}, 0
	for _, l in customers do
		if l.body.Torso.name == "Woman Torso" then
			women += 1
		else
			eq(l.body.Torso.name, "Man Torso", l.name .. "'s torso: the Woman or the Man body")
		end
		local k = skinKey(l.skin)
		if not skins[k] then
			skins[k] = true
			tones += 1
		end
		eq(l.pants, nil, l.name .. "'s classic pants (they paint shoes and cloth under the layered ones)")
		eq(l.role, nil, l.name .. "'s role")
		eq(#l.garments, 0, l.name .. "'s garments")
	end
	eq(women, CUSTOMER_WOMEN, "women")
	eq(tones, 12, "skin tones")
	eq(customers[1].name, "Eunji", "the first")
	eq(customers[#customers].name, "Sungho", "the last")
end)

test("every customer wears shoes, a left and a right of one pair", function()
	local shod = 0
	for _, l in HouseLookData.CUSTOMERS do
		if l.shoes then
			shod += 1
			check(l.shoes.left.id ~= l.shoes.right.id, l.name .. ": one shoe twice")
		end
	end
	eq(shod, #HouseLookData.CUSTOMERS, "customers with shoes")
end)

test("every name is unique, the club's and the event's included (but a stadium DJ's rave restyle)", function()
	local names = {}
	for _, e in everyLook() do
		local taken = names[e.look.name]
		check(taken == nil or sameDj(e.look, taken.look), `{e.where}: {e.look.name} is taken ({taken and taken.where})`)
		names[e.look.name] = e
	end
end)

test("no twins: no two looks of any pool, the rave's included, share face picture, hair and skin", function()
	local seen = {}
	for _, e in everyLook() do
		local l = e.look
		local k = `{LookRules.SAME_FACE[l.face.id] or l.face.id}|{l.hair.id}|{skinKey(l.skin)}`
		check(seen[k] == nil or sameDj(l, seen[k].look), `{e.where} twins {seen[k] and seen[k].where}`)
		seen[k] = e
	end
end)

test("no customer, event or clubber look repeats a pit dancer's look (its hair and its whole outfit)", function()
	local club = {}
	for _, l in ClubLookData.LOOKS do
		club[`{l.hair.id}|{idList(l.layered)}`] = l.name
	end
	for i, l in HouseLookData.CUSTOMERS do
		local k = `{l.hair.id}|{idList(l.layered)}`
		check(not club[k], `customer {i} {l.name} repeats club {club[k]}`)
	end
	for i, l in ClubLookData.EVENT_LOOKS do
		local k = `{l.hair.id}|{idList(l.layered)}`
		check(not club[k], `event {i} {l.name} repeats club {club[k]}`)
	end
	for i, l in ClubberLookData.LOOKS do
		local k = `{l.hair.id}|{idList(l.layered)}`
		check(not club[k], `clubber {i} {l.name} repeats club {club[k]}`)
	end
end)

-- a pool's presentations: its women, its men and its distinct heads (HouseRules.roster splits a pool by head)
local function split(pool)
	local women, heads, nheads = 0, {}, 0
	for _, l in pool do
		local torso = l.body and l.body.Torso.name
		check(torso == "Woman Torso" or torso == "Man Torso", l.name .. ": the Woman or the Man body")
		if torso == "Woman Torso" then
			women += 1
			eq(l.head.name, "Woman Head", l.name .. "'s head")
		else
			eq(l.head.name, "Man Head", l.name .. "'s head")
		end
		if not heads[l.head.id] then
			heads[l.head.id] = true
			nheads += 1
		end
	end
	return women, #pool - women, nheads
end

test("ECLIPSE's counts: 16 pit dancers, Hina the solo DJ, 2 B2B DJs, 12 event looks", function()
	eq(#pitDancers(), PIT, "pit dancers")
	local djs = {}
	for _, l in ClubLookData.LOOKS do
		check(l.role == ClubLookData.DANCER or l.role == ClubLookData.DJ, l.name .. ": role " .. tostring(l.role))
		if l.role == ClubLookData.DJ then
			table.insert(djs, l.name)
		end
	end
	eq(table.concat(djs, ","), "Hina", "the DJ")
	eq(#ClubLookData.B2B_LOOKS, B2B, "B2B DJs")
	for _, l in ClubLookData.B2B_LOOKS do
		eq(l.role, ClubLookData.DJ, l.name .. "'s role")
	end
	eq(#ClubLookData.EVENT_LOOKS, EVENT, "event looks")
	for _, l in ClubLookData.EVENT_LOOKS do
		eq(l.role, ClubLookData.EVENT, l.name .. "'s role")
	end
end)

test("ECLIPSE's, the stadium's and the rave's pools keep two women to each man, one head per presentation", function()
	local pools = {
		pit = pitDancers(),
		event = ClubLookData.EVENT_LOOKS,
		clubbers = ClubberLookData.LOOKS,
		seoulDjs = SeoulLookData.DJ_LOOKS,
		seoulCrowd = SeoulLookData.CROWD_LOOKS,
		raveDjs = RaveLookData.DJ_LOOKS,
		raveCrowd = RaveLookData.CROWD_LOOKS,
	}
	for name, pool in pools do
		local women, men, heads = split(pool)
		eq(heads, 2, name .. ": heads (the roster's kinds)")
		eq(women, math.round(2 * #pool / 3), name .. ": women of " .. #pool)
		eq(men, #pool - math.round(2 * #pool / 3), name .. ": men of " .. #pool)
	end
end)

-- the items of a look on a deny-list: "slot name (list's note)"
local function denied(l, lists: { { [number]: string } }): { string }
	local out = {}
	for _, x in wornItems(l) do
		for _, list in lists do
			if list[x.item.id] then
				table.insert(out, `{x.slot} {list[x.item.id]}`)
			end
		end
	end
	return out
end

test("ECLIPSE's pit, B2B DJ, event and clubber looks wear nothing daytime, off-colour or with a logo", function()
	local pools = { pitDancers(), ClubLookData.B2B_LOOKS, ClubLookData.EVENT_LOOKS, ClubberLookData.LOOKS }
	for _, pool in pools do
		for _, l in pool do
			local hits = denied(l, { LookRules.DAYTIME, LookRules.CLUB_ONLY, LookRules.LOGO })
			check(#hits == 0, `{l.name} wears {table.concat(hits, ", ")}`)
		end
	end
end)

test("the customers (who go on to ECLIPSE too) wear nothing daytime or with a logo", function()
	for i, l in HouseLookData.CUSTOMERS do
		local hits = denied(l, { LookRules.DAYTIME, LookRules.LOGO })
		check(#hits == 0, `customer {i} {l.name} wears {table.concat(hits, ", ")}`)
	end
end)

test("ECLIPSE's garments are Garments' kinds; a harness or a chain is worn with no jacket over it", function()
	for _, e in clubLooks() do
		for _, g in e.look.garments do
			check(Garments.KINDS[g], `{e.where}: no garment {g}`)
			if UNDER_NO_JACKET[g] then
				for _, it in e.look.layered do
					check(it.kind ~= "Jacket", `{e.where}: {it.name} covers the {g}`)
				end
			end
		end
	end
end)

-- whether a list of items holds the catalogue id
local function wears(items, id: number): boolean
	for _, it in items do
		if it.id == id then
			return true
		end
	end
	return false
end

test("the stadium: 7 DJs (the headliner in white leather first), 24 crowd looks, shod, no classic pants", function()
	eq(#SeoulLookData.DJ_LOOKS, SEOUL_DJS, "stadium DJs")
	eq(#SeoulLookData.CROWD_LOOKS, SEOUL_CROWD, "stadium crowd")
	for i, l in SeoulLookData.DJ_LOOKS do
		eq(l.role, SeoulLookData.DJ, `seoul dj {i} {l.name}'s role`)
		check(wears(l.accessories, BLACK_HEADPHONES), `seoul dj {i} {l.name}: no headphones`)
	end
	local headliner = SeoulLookData.DJ_LOOKS[1]
	check(wears(headliner.layered, WHITE_LEATHER_JACKET), headliner.name .. ": the headliner wears no white leather")
	for i, l in SeoulLookData.CROWD_LOOKS do
		eq(l.role, SeoulLookData.EVENT, `seoul crowd {i} {l.name}'s role`)
	end
	for _, pool in { SeoulLookData.DJ_LOOKS, SeoulLookData.CROWD_LOOKS } do
		for _, l in pool do
			check(l.shoes, l.name .. ": no shoes")
			eq(l.pants, nil, l.name .. "'s classic pants")
		end
	end
end)

test("no stadium look is in a pool ECLIPSE's, the house's or the streets' draws take from", function()
	local stadium = {}
	for _, pool in { SeoulLookData.DJ_LOOKS, SeoulLookData.CROWD_LOOKS } do
		for _, l in pool do
			stadium[l] = l.name
		end
	end
	local drawn = { ClubLookData.LOOKS, ClubLookData.B2B_LOOKS, ClubLookData.EVENT_LOOKS, ClubberLookData.LOOKS }
	table.insert(drawn, HouseLookData.CUSTOMERS)
	for _, pool in HouseLookData.STAFF do
		table.insert(drawn, pool)
	end
	for _, pool in { StreetLookData.PEDESTRIANS, StreetLookData.SHOPKEEPERS, StreetLookData.PERFORMERS } do
		table.insert(drawn, pool)
	end
	for _, pool in drawn do
		check(stadium[pool] == nil, "a stadium look stands in for a pool")
		for _, l in pool do
			check(stadium[l] == nil, `{stadium[l]}, a stadium look, is in a drawn pool`)
		end
	end
end)

test("the stadium's DJs wear nothing daytime, off-colour or with a logo; its crowd nothing with a logo", function()
	for _, l in SeoulLookData.DJ_LOOKS do
		local hits = denied(l, { LookRules.DAYTIME, LookRules.CLUB_ONLY, LookRules.LOGO })
		check(#hits == 0, `{l.name} wears {table.concat(hits, ", ")}`)
	end
	for _, l in SeoulLookData.CROWD_LOOKS do
		local hits = denied(l, { LookRules.LOGO })
		check(#hits == 0, `{l.name} wears {table.concat(hits, ", ")}`)
	end
end)

-- `count` is within one look of `share` of `n`
local function near(count: number, share: number, n: number, what: string)
	check(math.abs(count - share * n) <= 1, `{what}: {count} of {n}, for a share of {share}`)
end

test("the clubbers: 15 looks, role Clubber, gender from the body, every look shod, no classic pants", function()
	eq(#ClubberLookData.LOOKS, CLUBBERS, "clubbers")
	for i, l in ClubberLookData.LOOKS do
		local w = `clubber {i} {l.name}`
		eq(l.role, ClubberLookData.CLUBBER, w .. "'s role")
		local female = l.body.Torso.name == "Woman Torso"
		eq(l.gender, if female then ClubberLookData.FEMALE else ClubberLookData.MALE, w .. "'s gender")
		check(l.shoes, w .. ": no shoes")
		eq(l.pants, nil, w .. "'s classic pants")
	end
end)

test("the clubbers' accent flags match what each wears", function()
	for i, l in ClubberLookData.LOOKS do
		local w = `clubber {i} {l.name}`
		eq(l.chain, table.find(l.garments, "Chain") ~= nil, w .. "'s chain flag")
		local capped = false
		for _, it in l.accessories do
			capped = capped or it.id == BLACK_CAP
		end
		eq(l.cap, capped, w .. "'s cap flag")
		eq(l.longHair, ClubberLookData.LONG_HAIR[l.hair.id] == true, w .. "'s long hair flag")
		check(not l.longHair or l.gender == ClubberLookData.FEMALE, w .. ": very long hair is the women's")
	end
end)

test("the clubbers' hair is dark: none in lookrules' NOT_DARK_HAIR (brown, brunette, auburn, blonde, red)", function()
	for i, l in ClubberLookData.LOOKS do
		local hit = LookRules.NOT_DARK_HAIR[l.hair.id]
		check(hit == nil, `clubber {i} {l.name} wears {hit}`)
	end
end)

test("the clubbers' accents at their shares: chain a third, cap a quarter, very long hair a third of the women", function()
	local looks = ClubberLookData.LOOKS
	local chains, caps, women, long = 0, 0, 0, 0
	for _, l in looks do
		chains += if l.chain then 1 else 0
		caps += if l.cap then 1 else 0
		if l.gender == ClubberLookData.FEMALE then
			women += 1
			long += if l.longHair then 1 else 0
		end
	end
	near(chains, CHAIN_SHARE, #looks, "chains")
	near(caps, CAP_SHARE, #looks, "caps")
	near(long, LONG_HAIR_SHARE, women, "very long hair")
	check(chains > 0 and caps > 0 and long > 0, "an accent no look wears")
	check(chains < #looks and caps < #looks and long < women, "an accent every look wears: occasional, not a uniform")
end)

-- each uniform's looks: the roster's staff in it wear them in order, and again past the last (HouseRules.staffLooks)
local POOL = { HwaHost = 1, HwaFront = 7, Kitchen = 3, UmbraBar = 1, EclipseStaff = 3, EclipseSecurity = 1, HallDj = 1,
	CartBar = 1 }

test("every roster uniform has its looks, at most one per staff in it, and no uniform is extra", function()
	for key, n in ROSTER do
		local pool = HouseLookData.STAFF[key]
		check(pool, "no looks for " .. key)
		eq(#pool, POOL[key], key .. "'s looks")
		check(#pool <= n, `{key}: {#pool} looks for {n} staff, one never worn`)
	end
	for key in HouseLookData.STAFF do
		check(ROSTER[key], "a uniform no one wears: " .. key)
	end
end)

test("a uniform's looks share its clothes and shoes (but ECLIPSE's) and differ in face, hair and skin", function()
	for key, pool in HouseLookData.STAFF do
		local first = pool[1]
		local faces, hairs, skins = {}, {}, {}
		for i, l in pool do
			local w = `{key} {i} {l.name}`
			eq(l.role, key, w .. "'s role")
			if not VARIED[key] then
				eq(idList(l.layered), idList(first.layered), w .. "'s clothes")
				eq(idList({ l.shoes.left, l.shoes.right }), idList({ first.shoes.left, first.shoes.right }),
					w .. "'s shoes")
			end
			eq(table.concat(l.garments, ","), table.concat(first.garments, ","), w .. "'s garments")
			check(not faces[l.face.id], w .. ": a face its uniform already wears")
			check(not hairs[l.hair.id], w .. ": a hair its uniform already wears")
			check(not skins[skinKey(l.skin)], w .. ": a skin its uniform already wears")
			faces[l.face.id], hairs[l.hair.id], skins[skinKey(l.skin)] = true, true, true
		end
	end
end)

test("the uniforms' garments: the apron, the chef front, the waistcoat, the cart's three, and none elsewhere", function()
	for key, pool in HouseLookData.STAFF do
		for i, l in pool do
			eq(table.concat(l.garments, ","), UNIFORM_GARMENTS[key] or "", `{key} {i} {l.name}'s garments`)
		end
	end
end)

test("every garment a look names is one of Garments' kinds", function()
	local kinds = {}
	for kind in Garments.KINDS do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	eq(table.concat(kinds, ","), "Apron,Camera,Chain,ChefFront,Earpiece,GarmentBag,Harness,Headband,Headphones,HexMask,"
		.. "Hood,LightLineCap,LightLineCuff,LightLineSeam,LightLineShoulder,Lightstick,ShortApron,Tablet,TeamJacket,Towel,"
		.. "Waistcoat", "Garments.KINDS")
	for _, e in allLooks() do
		for _, g in e.look.garments do
			check(Garments.KINDS[g], `{e.where}: no garment {g}`)
		end
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
