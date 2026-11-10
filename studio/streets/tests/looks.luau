-- Offline tests for the street's looks (phases 5o, 5q and brief 34): StreetLookData's 32 pedestrians, 7 shopkeepers and 2 performers, checked
-- against what NpcLooks can wear, the house's looks (HouseLookData), ECLIPSE's looks (ClubLookData and the
-- experienced clubbers' ClubberLookData) and the dark techno event's (RaveLookData's crowd and DJs). Run from the repo
-- root:
--     luau studio/streets/tests/looks.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. NpcLooks touches
-- Roblox at load, so what this checks against it is typed here as the tests' own, by hand from those files: the kinds
-- NpcLooks.describe takes per slot, Garments' kinds and DistrictPlan's shop kinds. HouseLookData is pure data and is
-- loaded when the module exists (it reaches this checkout through main); without it the checks against the house's
-- looks are skipped with a printed note. The logo list is the looks tests' shared one (studio/npc/tests/lookrules.luau);
-- the rules themselves are the looks tests' shared checker's (studio/club/tests/LookChecks.luau).
local StreetLookData = require("../StreetLookData")
local ClubLookData = require("../../club/ClubLookData")
local ClubberLookData = require("../../club/ClubberLookData")
local RaveLookData = require("../../club/RaveLookData")
local LookRules = require("../../npc/tests/lookrules")
local LookChecks = require("../../club/tests/LookChecks")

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
-- Garments.KINDS (the house's Part garments), typed here because Garments is not in this checkout
local GARMENT_KINDS = { Apron = true, Chain = true, ChefFront = true, Harness = true, Waistcoat = true }

-- DistrictPlan.SHOPS' kinds: the enterable shops of the ground district, one shopkeeper each
local SHOP_KINDS =
	{ "flower shop", "phone repair", "convenience store", "noodle bar", "bookshop", "tea shop", "boutique" }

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
-- experienced clubbers) and the dark techno event's (RaveLookData: the crowd and the DJs), each with where it is
local CLUB = {}
for _, pool in { ClubLookData.LOOKS, ClubLookData.B2B_LOOKS, ClubLookData.EVENT_LOOKS, ClubberLookData.LOOKS } do
	LookChecks.entries(pool, "club", CLUB)
end
for _, pool in { RaveLookData.CROWD_LOOKS, RaveLookData.DJ_LOOKS } do
	LookChecks.entries(pool, "rave", CLUB)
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

local skinKey = LookChecks.skinKey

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

-- a rule's failures, as one error
local function none(failures: { string })
	check(#failures == 0, table.concat(failures, "; "))
end

-- ---------------------------------------------------------------- tests
test("there are 32 pedestrians: 12 women, 12 men, then the night out's 4 women and 4 men", function()
	local order = {}
	for _, run in
		{
			{ CITY_WOMEN, "Woman Torso" },
			{ CITY_MEN, "Man Torso" },
			{ NIGHT_WOMEN, "Woman Torso" },
			{ NIGHT_MEN, "Man Torso" },
		}
	do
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
	local night = {}
	for i = CITY_WOMEN + CITY_MEN + 1, #PEDESTRIANS do
		table.insert(night, { look = PEDESTRIANS[i], where = `{i} {PEDESTRIANS[i].name}` })
	end
	none(LookChecks.deny(night, { LookRules.DAYTIME }))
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
	none(LookChecks.shape(streetLooks()))
	none(LookChecks.shod(streetLooks()))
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
	none(LookChecks.items(streetLooks()))
end)

test("an id has one name and one kind everywhere, the house's included", function()
	local every = streetLooks()
	for _, e in houseLooks() do
		table.insert(every, e)
	end
	none(LookChecks.oneNamePerId(every))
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
	none(LookChecks.deny(streetLooks(), { LOGO_ITEMS }))
end)

test("every name is unique, the club's and the house's included", function()
	local others = table.clone(CLUB)
	for _, e in houseLooks() do
		table.insert(others, e)
	end
	none(LookChecks.uniqueNames(streetLooks(), others))
end)

test("no twins among the street's looks: no two share face, hair and skin", function()
	none(LookChecks.twins(streetLooks()))
end)

test("no street look twins a club look (face, hair and skin)", function()
	none(LookChecks.twins(streetLooks(), { others = CLUB, within = false }))
end)

test("no street look twins a house look (face, hair and skin)", function()
	if not HouseLookData then
		print("      skipped: HouseLookData is not in this checkout")
		return
	end
	none(LookChecks.twins(streetLooks(), { others = houseLooks(), within = false }))
end)

test(
	"no street look twins another look by face picture, hair and skin (the club's and the house's included)",
	function()
		local others = table.clone(CLUB)
		for _, e in houseLooks() do
			table.insert(others, e)
		end
		none(LookChecks.twins(streetLooks(), { others = others, sameFace = SAME_FACE_ART }))
	end
)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
