--!strict
-- Offline tests for the dark techno looks (brief 58): RaveLookData's CROWD_LOOKS (8 trial looks, two women to each man,
-- none in headphones) and DJ_LOOKS (the stadium's 7 DJs restyled, every one in headphones), through the looks tests'
-- shared checker (studio/club/tests/LookChecks.luau): every slot NpcLooks needs and a one-line intent, Roblox catalogue
-- items of the kinds their slots take, every look in a layered shoe pair and no classic pants, the Woman or the Man body
-- with its presentation's one classic head, no item with a logo, nothing the user keeps out (lookrules' EXPOSED: the
-- sleeveless tops and the harness, answer 2), Garments' kinds with no jacket over a harness or a chain; and against
-- every other look data module (ClubLookData's pit, B2B and event looks, ClubberLookData, HouseLookData,
-- StreetLookData, CelebLookData and the stadium's current looks): no name taken, one name and kind per catalogue id,
-- and no two looks sharing face picture, hair and skin. The one exemption: each rave DJ and the stadium DJ it restyles
-- (the same index in both DJ_LOOKS) are the same person, so that pair alone may share name, face and skin.
--
-- Run from the repo root:
--     luau studio/club/tests/ravelooks.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LookChecks = require("./LookChecks")
local LookRules = require("../../npc/tests/lookrules")
local Garments = require("../../npc/Garments")
local ClubLookData = require("../ClubLookData")
local ClubberLookData = require("../ClubberLookData")
local SeoulLookData = require("../SeoulLookData")
local RaveLookData = require("../RaveLookData")
local HouseLookData = require("../../npc/HouseLookData")
local StreetLookData = require("../../streets/StreetLookData")
local CelebLookData = require("../../services/ServerScriptService/DalbitCeleb/CelebLookData")

type Look = LookChecks.Look
type Entry = LookChecks.Entry
type Pool = LookChecks.Pool
type Wear = LookChecks.Wear

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function none(failures: { string })
	check(#failures == 0, table.concat(failures, "; "))
end

-- ---------------------------------------------------------------- what the looks are checked against
-- the trial crowd: one look per archetype built (5 women, 3 men); the stadium's seven DJs
local CROWD, DJS = 8, 7
local RATIO = { women = 2, men = 1 }
-- the Part garments no jacket may cover
local UNDER_NO_JACKET = { Harness = true, Chain = true }
-- the labels in messages
local CROWD_LABEL, DJ_LABEL, STADIUM_DJ_LABEL = "rave crowd", "rave dj", "seoul dj"

local crowdLooks: { Look } = RaveLookData.CROWD_LOOKS
local djLooks: { Look } = RaveLookData.DJ_LOOKS
local stadiumDjs: { Look } = SeoulLookData.DJ_LOOKS

-- every other look data module's looks, with where each is: all but the stadium's DJs, which the rave DJs restyle
local function otherLooks(): { Entry }
	local out = LookChecks.entries(ClubLookData.LOOKS, "club")
	LookChecks.entries(ClubLookData.B2B_LOOKS, "b2b", out)
	LookChecks.entries(ClubLookData.EVENT_LOOKS, "event", out)
	LookChecks.entries(ClubberLookData.LOOKS, "clubber", out)
	LookChecks.entries(HouseLookData.CUSTOMERS, "customer", out)
	for key, pool in HouseLookData.STAFF do
		LookChecks.entries(pool, "staff " .. key, out)
	end
	LookChecks.entries(StreetLookData.PEDESTRIANS, "pedestrian", out)
	LookChecks.entries(StreetLookData.SHOPKEEPERS, "shopkeeper", out)
	LookChecks.entries(StreetLookData.PERFORMERS, "performer", out)
	LookChecks.entries(CelebLookData.STARS, "star", out)
	for role, pool in CelebLookData.ENTOURAGE do
		LookChecks.entries(pool, "entourage " .. role, out)
	end
	LookChecks.entries(SeoulLookData.CROWD_LOOKS, "seoul crowd", out)
	return out
end

-- the rules nothing here may wear: no headphones on the crowd and every DJ in them, and no excluded Part garment
local function wearRules(phones: boolean): { Wear }
	local rules: { Wear } = { LookChecks.headphones(function(): boolean?
		return phones
	end) }
	for kind, note in LookRules.EXPOSED_GARMENTS do
		table.insert(rules, {
			label = note,
			garment = kind,
			wearer = function(): boolean?
				return false
			end,
		})
	end
	return rules
end

local function pool(name: string, looks: { Look }, phones: boolean): Pool
	return {
		name = name,
		looks = looks,
		count = if phones then DJS else CROWD,
		ratio = RATIO,
		roles = { [if phones then RaveLookData.DJ else RaveLookData.EVENT] = true },
		wear = wearRules(phones),
		deny = { LookRules.LOGO, LookRules.EXPOSED },
		garmentKinds = Garments.KINDS,
		underNoJacket = UNDER_NO_JACKET,
		shoes = true,
		sameFace = LookRules.SAME_FACE,
	}
end

-- each failing rule as its own test line
local function report(results: { LookChecks.Result }, label: string)
	for _, r in results do
		test(`{label}: {r.rule}`, function()
			none(r.failures)
		end)
	end
end

-- a look missing a classic slot or its torso can make a rule past shape raise: that pool's check fails as a whole
local function run(p: Pool, against: { Entry }, label: string)
	local ok, results = pcall(LookChecks.checkPool, p, against)
	if ok then
		report(results, label)
	else
		test(label .. ": the checker ran", function()
			error(tostring(results))
		end)
	end
end

-- the stadium's DJs but the i-th, the one the i-th rave DJ restyles
local function stadiumDjsBut(i: number): { Entry }
	local out: { Entry } = {}
	for j, l in stadiumDjs do
		if j ~= i then
			table.insert(out, { look = l, where = `{STADIUM_DJ_LABEL} {j} {l.name}` })
		end
	end
	return out
end

-- ---------------------------------------------------------------- tests
local others = otherLooks()
-- the crowd against every other module, the stadium's DJs included; the DJs against every other module and the crowd,
-- then each against the stadium's DJs but its own
local crowdOthers = LookChecks.entries(stadiumDjs, STADIUM_DJ_LABEL, table.clone(others))
local djOthers = LookChecks.entries(crowdLooks, CROWD_LABEL, table.clone(others))
run(pool(CROWD_LABEL, crowdLooks, false), crowdOthers, "CROWD_LOOKS")
run(pool(DJ_LABEL, djLooks, true), djOthers, "DJ_LOOKS")

test("each rave DJ against the stadium's DJs but its own: no name taken, no twins", function()
	local out: { string } = {}
	for i, l in djLooks do
		local entry = { { look = l, where = `{DJ_LABEL} {i} {l.name}` } }
		local rivals = stadiumDjsBut(i)
		local names = LookChecks.uniqueNames(entry, rivals)
		table.move(names, 1, #names, #out + 1, out)
		local twins = LookChecks.twins(entry, { others = rivals, sameFace = LookRules.SAME_FACE, within = false })
		table.move(twins, 1, #twins, #out + 1, out)
	end
	none(out)
end)

test("an id has one name and one kind across every module, the stadium's DJs included", function()
	local every = LookChecks.entries(djLooks, DJ_LABEL, table.clone(crowdOthers))
	LookChecks.entries(crowdLooks, CROWD_LABEL, every)
	none(LookChecks.oneNamePerId(every))
end)

test("each rave DJ is the stadium DJ it restyles: name, order, face, skin and build", function()
	check(#djLooks == #stadiumDjs, `{#djLooks} rave DJs for {#stadiumDjs} stadium DJs`)
	for i, l in djLooks do
		local was = stadiumDjs[i]
		local w = `{DJ_LABEL} {i} {l.name}`
		check(was ~= nil, `{w}: no stadium DJ`)
		check(l.name == was.name, `{w}: the stadium's DJ {i} is {was.name}`)
		check(l.face.id == was.face.id, `{w}: not {was.name}'s face`)
		check(LookChecks.skinKey(l.skin) == LookChecks.skinKey(was.skin), `{w}: not {was.name}'s skin`)
		check(l.head.id == was.head.id, `{w}: not {was.name}'s head`)
		local s, t = l.scales, was.scales
		local sameBuild = s.height == t.height and s.width == t.width and s.depth == t.depth and s.head == t.head
		check(sameBuild and s.proportion == t.proportion and s.bodyType == t.bodyType, `{w}: not {was.name}'s scales`)
	end
end)

-- ---------------------------------------------------------------- the light lines and the headliner (answers 8 and 9)
-- the user's numbers: about one crowd look in three wears one light line; every DJ two or three, more than anyone in
-- the crowd; the headliner (the first DJ) alone in the white statement jacket
local CROWD_SHARE, DJ_LINES = 1 / 3, { least = 2, most = 3 }
local WHITE_JACKET = ClubLookData.ITEMS.WHITE_COLLARED_LEATHER_JACKET

local function lightLines(l: Look): number
	local n = 0
	for _, g in l.garments do
		n += if RaveLookData.LIGHT_LINES[g] then 1 else 0
	end
	return n
end

test("the light lines: about one crowd look in three wears one, every DJ two or three, more", function()
	for kind in RaveLookData.LIGHT_LINES do
		check(Garments.KINDS[kind] == true, `{kind}: not a Garments kind`)
	end
	local wearers, most = 0, 0
	for _, l in crowdLooks do
		local n = lightLines(l)
		check(n <= 1, `{CROWD_LABEL} {l.name}: {n} light lines, at most one`)
		wearers += n
		most = math.max(most, n)
	end
	local want = math.round(#crowdLooks * CROWD_SHARE)
	check(wearers == want, `{wearers} crowd looks wear a light line, about one in three is {want}`)
	for _, l in djLooks do
		local n = lightLines(l)
		check(n >= DJ_LINES.least and n <= DJ_LINES.most, `{DJ_LABEL} {l.name}: {n} light lines, not two or three`)
		check(n > most, `{DJ_LABEL} {l.name}: {n} light lines, no more than a crowd look's {most}`)
	end
end)

test("the headliner alone wears the white statement jacket", function()
	for i, l in djLooks do
		local wears = table.find(l.layered, WHITE_JACKET) ~= nil
		check(wears == (i == 1), `{DJ_LABEL} {l.name}: {if wears then "wears" else "lacks"} {WHITE_JACKET.name}`)
	end
	for _, l in crowdLooks do
		check(table.find(l.layered, WHITE_JACKET) == nil, `{CROWD_LABEL} {l.name}: wears {WHITE_JACKET.name}`)
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
