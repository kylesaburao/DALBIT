-- Offline tests for the street's looks (phases 5o, 5q and brief 34): StreetLookData's 32 pedestrians, 7 shopkeepers and 2 performers, checked
-- against what NpcLooks can wear, the house's looks (HouseLookData), ECLIPSE's looks (ClubLookData and the
-- experienced clubbers' ClubberLookData) and the stadium's (SeoulLookData). Run from the repo root:
--     luau studio/streets/tests/looks.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. NpcLooks touches
-- Roblox at load, so what this checks against it is typed here as the tests' own, by hand from those files: the kinds
-- NpcLooks.describe takes per slot, Garments' kinds and DistrictPlan's shop kinds. HouseLookData is pure data and is
-- loaded when the module exists (it reaches this checkout through main); without it the checks against the house's
-- looks are skipped with a printed note. The logo list is the looks tests' shared one (studio/npc/tests/lookrules.luau).
local StreetLookData = require("../StreetLookData")
local ClubLookData = require("../../club/ClubLookData")
local ClubberLookData = require("../../club/ClubberLookData")
local SeoulLookData = require("../../club/SeoulLookData")
local LookRules = require("../../npc/tests/lookrules")

local okHouse, HouseLookData = pcall(function()
	return require("../../npc/HouseLookData")
end)
if not okHouse then
	HouseLookData = nil
	print("note  HouseLookData is not in this checkout: the checks against the house's looks are skipped")
end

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

-- Garments.KINDS (the house's Part garments), typed here because Garments is not in this checkout
local GARMENT_KINDS = { Apron = true, Chain = true, ChefFront = true, Harness = true, Waistcoat = true }

-- DistrictPlan.SHOPS' kinds: the enterable shops of the ground district, one shopkeeper each
local SHOP_KINDS = { "flower shop", "phone repair", "convenience store", "noodle bar", "bookshop", "tea shop", "boutique" }


-- the 12 skin tones the club and the house use, as 0..255 channels
local SKIN_TONES = {
	["245,228,214"] = true,
	["240,219,200"] = true,
	["242,214,186"] = true,
	["236,210,182"] = true,
	["233,205,178"] = true,
	["230,200,168"] = true,
	["214,172,128"] = true,
	["196,150,108"] = true,
	["176,128,90"] = true,
	["140,96,68"] = true,
	["108,72,52"] = true,
	["78,52,40"] = true,
}

-- Items with a visible logo or patch; no street look wears them.
local LOGO_ITEMS = LookRules.LOGO

-- the pedestrians: 5o's city mix (12 women, then 12 men), then 5q's night-out looks (4 women, then 4 men)
local CITY_WOMEN, CITY_MEN, NIGHT_WOMEN, NIGHT_MEN = 12, 12, 4, 4

-- Faces whose catalogue ids carry the same picture: a look with either wears the same face. Found by comparing the
-- catalogue thumbnails of each pair, which are byte-identical.
local SAME_FACE_ART = LookRules.SAME_FACE

-- ECLIPSE's looks (ClubLookData: the pit dancers, Hina, the B2B DJs and the event's looks; ClubberLookData: the
-- experienced clubbers) and the stadium's (SeoulLookData: its DJs and crowd): name, face id, hair id, skin
local CLUB = {}
local CLUB_POOLS = {
	ClubLookData.LOOKS,
	ClubLookData.B2B_LOOKS,
	ClubLookData.EVENT_LOOKS,
	ClubberLookData.LOOKS,
	SeoulLookData.DJ_LOOKS,
	SeoulLookData.CROWD_LOOKS,
}
for _, pool in CLUB_POOLS do
	for _, l in pool do
		local c = l.skin
		table.insert(CLUB, {
			l.name,
			l.face.id,
			l.hair.id,
			string.format("%d,%d,%d", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)),
		})
	end
end

-- ---------------------------------------------------------------- helpers
local PEDESTRIANS = StreetLookData.PEDESTRIANS
local SHOPKEEPERS = StreetLookData.SHOPKEEPERS

-- every street look with where it is: { look, where }; the pedestrians in order, then the shopkeepers by kind
local function streetLooks()
	local out = {}
	for i, l in PEDESTRIANS do
		table.insert(out, { look = l, where = `pedestrian {i} {tostring(l.name)}` })
	end
	for _, kind in SHOP_KINDS do
		local l = SHOPKEEPERS[kind]
		table.insert(out, { look = l, where = `shopkeeper {kind} {tostring(l and l.name)}` })
	end
	for _, role in { "busker", "vendor" } do
		local l = (StreetLookData.PERFORMERS :: any)[role]
		table.insert(out, { look = l, where = `performer {role} {tostring(l and l.name)}` })
	end
	return out
end

local function skinKey(c): string
	return string.format("%d,%d,%d", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end

local function faceArt(id: number): number
	return SAME_FACE_ART[id] or id
end

-- every house look with where it is: { look, where }; empty when HouseLookData is not here
local function houseLooks()
	local out = {}
	if not HouseLookData then
		return out
	end
	for i, l in HouseLookData.CUSTOMERS do
		table.insert(out, { look = l, where = "house customer " .. i .. " " .. tostring(l.name) })
	end
	for key, pool in HouseLookData.STAFF do
		for i, l in pool do
			table.insert(out, { look = l, where = "house " .. key .. " " .. i .. " " .. tostring(l.name) })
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
test("there are 32 pedestrians: 12 women, 12 men, then the night out's 4 women and 4 men", function()
	local order = {}
	for _, run in { { CITY_WOMEN, "Woman Torso" }, { CITY_MEN, "Man Torso" }, { NIGHT_WOMEN, "Woman Torso" },
		{ NIGHT_MEN, "Man Torso" } } do
		for _ = 1, run[1] do
			table.insert(order, run[2])
		end
	end
	eq(#PEDESTRIANS, #order, "pedestrians")
	for i, l in PEDESTRIANS do
		local torso = l.body and l.body.Torso.name
		eq(torso, order[i], `{i} {l.name}'s body`)
	end
end)

test("the night-out looks wear nothing daytime", function()
	for i = CITY_WOMEN + CITY_MEN + 1, #PEDESTRIANS do
		local l = PEDESTRIANS[i]
		for _, x in wornItems(l) do
			check(not LookRules.DAYTIME[x.item.id], `{i} {l.name} wears {LookRules.DAYTIME[x.item.id]}`)
		end
	end
end)

test("there are seven shopkeepers, one per shop kind, the kinds exactly DistrictPlan's seven", function()
	local n = 0
	for kind, l in SHOPKEEPERS do
		n += 1
		check(table.find(SHOP_KINDS, kind), `a shopkeeper for {kind}, which is not a shop kind`)
		eq(l.role, kind, `{l.name}'s role`)
	end
	eq(n, #SHOP_KINDS, "shopkeepers")
	for _, kind in SHOP_KINDS do
		check(SHOPKEEPERS[kind], "no shopkeeper for " .. kind)
	end
end)

test("the street life has a busker (a man) and a vendor (a woman in the apron)", function()
	local P = StreetLookData.PERFORMERS
	eq(P.busker.body.Torso.name, "Man Torso", "the busker's body")
	eq(P.vendor.body.Torso.name, "Woman Torso", "the vendor's body")
	check(table.find(P.vendor.garments, "Apron"), "the vendor wears the apron")
end)

test("the shopkeepers are four women and three men", function()
	local women = 0
	for _, kind in SHOP_KINDS do
		local torso = SHOPKEEPERS[kind].body.Torso.name
		check(torso == "Woman Torso" or torso == "Man Torso", kind .. ": the Woman or the Man body")
		if torso == "Woman Torso" then
			women += 1
		end
	end
	eq(women, 4, "women")
end)

test("every look has every slot NpcLooks needs, shoes and an intent", function()
	for _, e in streetLooks() do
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
		check(l.shoes and l.shoes.left and l.shoes.right, w .. ": no shoes")
		check(l.shoes.left.id ~= l.shoes.right.id, w .. ": one shoe twice")
		check(type(l.intent) == "string" and #l.intent > 0, w .. ": no intent")
		check(not string.find(l.intent, "\n"), w .. ": the intent is more than one line")
		check(not string.find(l.intent, "\u{00B7}"), w .. ": a middle dot in the intent")
	end
end)

test("the pedestrians have no role and no garments; a shopkeeper's garments are Garments' kinds", function()
	for i, l in PEDESTRIANS do
		check(l.role == nil, `{i} {l.name}: a role`)
		eq(#l.garments, 0, `{i} {l.name}'s garments`)
	end
	for kind, l in SHOPKEEPERS do
		for _, g in l.garments do
			check(GARMENT_KINDS[g], `{kind} {l.name}: no garment {g}`)
		end
	end
end)

test("every item id is a positive integer of a kind its slot takes", function()
	for _, e in streetLooks() do
		for _, x in wornItems(e.look) do
			local it = x.item
			local w = e.where
			check(it, `{w}: {x.slot} is empty`)
			local whole = type(it.id) == "number" and it.id == math.floor(it.id)
			check(whole and it.id > 0, `{w}: {x.slot} id {it.id}`)
			check(x.kinds[it.kind], `{w}: {x.slot} {it.name} is {it.kind}`)
			check(type(it.name) == "string" and #it.name > 0, `{w}: {x.slot} {it.id} has no name`)
		end
	end
end)

test("an id has one name and one kind everywhere, the house's included", function()
	local seen = {}
	local function visit(l)
		for _, x in wornItems(l) do
			local it = x.item
			local was = seen[it.id]
			if was then
				eq(it.name, was.name, `{it.id}'s name`)
				eq(it.kind, was.kind, `{it.id}'s kind`)
			end
			seen[it.id] = it
		end
	end
	for _, e in streetLooks() do
		visit(e.look)
	end
	for _, e in houseLooks() do
		visit(e.look)
	end
end)

test("no look wears classic pants (they paint shoes and cloth under the layered ones), as the house's looks", function()
	for _, e in streetLooks() do
		eq(e.look.pants, nil, `{e.where}'s classic pants`)
	end
end)

test("skin is one of the twelve tones, and the pedestrians use a spread of them", function()
	local used, tones = {}, 0
	for _, e in streetLooks() do
		check(SKIN_TONES[skinKey(e.look.skin)], `{e.where}: skin {skinKey(e.look.skin)} is not one of the twelve tones`)
	end
	for _, l in PEDESTRIANS do
		local k = skinKey(l.skin)
		if not used[k] then
			used[k] = true
			tones += 1
		end
	end
	check(tones >= 10, `only {tones} skin tones`)
end)

test("no look wears an item with a logo or patch", function()
	for _, e in streetLooks() do
		for _, x in wornItems(e.look) do
			check(not LOGO_ITEMS[x.item.id], `{e.where} wears {LOGO_ITEMS[x.item.id]}`)
		end
	end
end)

test("every name is unique, the club's and the house's included", function()
	local names = {}
	for _, c in CLUB do
		names[c[1]] = "club"
	end
	for _, e in houseLooks() do
		names[e.look.name] = e.where
	end
	for _, e in streetLooks() do
		check(not names[e.look.name], `{e.where} is taken ({names[e.look.name]})`)
		names[e.look.name] = e.where
	end
end)

test("no twins among the street's looks: no two share face, hair and skin", function()
	local seen = {}
	for _, e in streetLooks() do
		local l = e.look
		local k = `{l.face.id}|{l.hair.id}|{skinKey(l.skin)}`
		check(not seen[k], `{e.where} twins {seen[k]}`)
		seen[k] = e.where
	end
end)

test("no street look twins a club look (face, hair and skin)", function()
	local club = {}
	for _, c in CLUB do
		club[`{c[2]}|{c[3]}|{c[4]}`] = c[1]
	end
	for _, e in streetLooks() do
		local l = e.look
		local k = `{l.face.id}|{l.hair.id}|{skinKey(l.skin)}`
		check(not club[k], `{e.where} twins club {club[k]}`)
	end
end)

test("no street look twins a house look (face, hair and skin)", function()
	if not HouseLookData then
		print("      skipped: HouseLookData is not in this checkout")
		return
	end
	local house = {}
	for _, e in houseLooks() do
		local l = e.look
		house[`{l.face.id}|{l.hair.id}|{skinKey(l.skin)}`] = e.where
	end
	for _, e in streetLooks() do
		local l = e.look
		local k = `{l.face.id}|{l.hair.id}|{skinKey(l.skin)}`
		check(not house[k], `{e.where} twins {house[k]}`)
	end
end)

test("no street look twins another look by face picture, hair and skin (the club's and the house's included)", function()
	local seen = {}
	for _, c in CLUB do
		seen[`{faceArt(c[2])}|{c[3]}|{c[4]}`] = "club " .. c[1]
	end
	for _, e in houseLooks() do
		local l = e.look
		seen[`{faceArt(l.face.id)}|{l.hair.id}|{skinKey(l.skin)}`] = e.where
	end
	for _, e in streetLooks() do
		local l = e.look
		local k = `{faceArt(l.face.id)}|{l.hair.id}|{skinKey(l.skin)}`
		check(not seen[k], `{e.where} twins {seen[k]} (the same face picture)`)
		seen[k] = e.where
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
