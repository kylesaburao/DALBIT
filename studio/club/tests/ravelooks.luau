--!strict
-- Offline tests for the dark techno looks (brief 58): RaveLookData's CROWD_LOOKS (8 trial looks, two women to each man,
-- none in headphones) and DJ_LOOKS (the stadium's 7 DJs, every one in headphones), through the looks tests'
-- shared checker (studio/club/tests/LookChecks.luau): every slot NpcLooks needs and a one-line intent, Roblox catalogue
-- items of the kinds their slots take, every look in a layered shoe pair and no classic pants, the Woman or the Man body
-- with its presentation's one classic head, no item with a logo, nothing the user keeps out (lookrules' EXPOSED: the
-- sleeveless tops and the harness, answer 2), Garments' kinds with no jacket over a harness or a chain; and against
-- every other look data module (ClubLookData's pit, B2B and event looks, ClubberLookData, HouseLookData,
-- StreetLookData and CelebLookData) and each other: no name taken, one name and kind per catalogue id, and no two looks
-- sharing face picture, hair and skin.
--
-- Run from the repo root:
--     luau studio/club/tests/ravelooks.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LookChecks = require("./LookChecks")
local LookRules = require("../../npc/tests/lookrules")
local Garments = require("../../npc/Garments")
local ClubLookData = require("../ClubLookData")
local ClubberLookData = require("../ClubberLookData")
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
local CROWD_LABEL, DJ_LABEL = "rave crowd", "rave dj"

local crowdLooks: { Look } = RaveLookData.CROWD_LOOKS
local djLooks: { Look } = RaveLookData.DJ_LOOKS

-- every other look data module's looks, with where each is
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

-- ---------------------------------------------------------------- tests
local others = otherLooks()
-- the crowd against every other module and the DJs; the DJs against every other module and the crowd
local crowdOthers = LookChecks.entries(djLooks, DJ_LABEL, table.clone(others))
local djOthers = LookChecks.entries(crowdLooks, CROWD_LABEL, table.clone(others))
run(pool(CROWD_LABEL, crowdLooks, false), crowdOthers, "CROWD_LOOKS")
run(pool(DJ_LABEL, djLooks, true), djOthers, "DJ_LOOKS")

test("an id has one name and one kind across every module", function()
	local every = LookChecks.entries(crowdLooks, CROWD_LABEL, table.clone(crowdOthers))
	none(LookChecks.oneNamePerId(every))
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
