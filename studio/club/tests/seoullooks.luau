--!strict
-- Offline tests for the stadium's looks (brief 42 answers 41 and 42): SeoulLookData's DJ_LOOKS (7: the headliner
-- first, in white leather, then six hype DJs, every one in headphones) and CROWD_LOOKS (24, two women to each man, none
-- in headphones), through the looks tests' shared checker (studio/club/tests/LookChecks.luau): every slot NpcLooks
-- needs and a one-line intent, Roblox catalogue items of the kinds their slots take, the Woman or the Man body with its
-- presentation's one classic head, no classic pants under layered shoes, no item with a logo, Garments' kinds with no
-- jacket over a harness or a chain; and against every other look data module (ClubLookData's pit, B2B and event
-- looks, ClubberLookData, HouseLookData, StreetLookData, CelebLookData and RaveLookData): no name taken, one name and
-- kind per catalogue id, and no two looks sharing face picture, hair and skin. The one exemption: each stadium DJ and
-- the rave DJ that restyles it (the same index in both DJ_LOOKS, brief 58) are the same person, so that pair alone may
-- share name, face and skin.
--
-- Run from the repo root:
--     luau studio/club/tests/seoullooks.luau
-- Without the module it prints a FAIL line saying so and exits with an error. It prints one line per test and ends with
-- the totals; it exits with an error when a test fails.
local LookChecks = require("./LookChecks")
local LookRules = require("../../npc/tests/lookrules")
local Garments = require("../../npc/Garments")
local ClubLookData = require("../ClubLookData")
local ClubberLookData = require("../ClubberLookData")
local HouseLookData = require("../../npc/HouseLookData")
local StreetLookData = require("../../streets/StreetLookData")
local CelebLookData = require("../../services/ServerScriptService/DalbitCeleb/CelebLookData")
local RaveLookData = require("../RaveLookData")

type Look = LookChecks.Look
type Entry = LookChecks.Entry
type Pool = LookChecks.Pool

local present, SeoulLookData = pcall(function(): any
	return require("../SeoulLookData") :: any
end)
if not present then
	print("FAIL  SeoulLookData.luau not present yet: " .. tostring(SeoulLookData))
	error("SeoulLookData.luau not present yet")
end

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
-- answer 41: one headliner and six hype DJs; answer 42: 24 crowd looks, two women to each man
local DJS, CROWD = 7, 24
local RATIO = { women = 2, men = 1 }
-- the headliner's white leather: a layered jacket whose catalogue name holds both words
local WHITE, LEATHER = "White", "Leather"
-- the Part garments no jacket may cover
local UNDER_NO_JACKET = { Harness = true, Chain = true }
-- the rave DJs' label in messages; each restyles the stadium DJ at its index
local RAVE_DJ_LABEL = "rave dj"
local raveDjs: { Look } = RaveLookData.DJ_LOOKS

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
	LookChecks.entries(RaveLookData.CROWD_LOOKS, "rave crowd", out)
	return out
end

-- the rave DJs but the i-th, the one that restyles the i-th stadium DJ
local function raveDjsBut(i: number): { Entry }
	local out: { Entry } = {}
	for j, l in raveDjs do
		if j ~= i then
			table.insert(out, { look = l, where = `{RAVE_DJ_LABEL} {j} {l.name}` })
		end
	end
	return out
end

local function pool(name: string, looks: { Look }, phones: boolean): Pool
	return {
		name = name,
		looks = looks,
		count = if phones then DJS else CROWD,
		ratio = if phones then nil else RATIO,
		wear = { LookChecks.headphones(function(): boolean?
			return phones
		end) },
		deny = { LookRules.LOGO },
		garmentKinds = Garments.KINDS,
		underNoJacket = UNDER_NO_JACKET,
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

-- ---------------------------------------------------------------- tests
local djLooks: { Look } = SeoulLookData.DJ_LOOKS
local crowdLooks: { Look } = SeoulLookData.CROWD_LOOKS

test("SeoulLookData exports DJ_LOOKS and CROWD_LOOKS", function()
	check(type(djLooks) == "table", "no DJ_LOOKS")
	check(type(crowdLooks) == "table", "no CROWD_LOOKS")
end)

if type(djLooks) == "table" and type(crowdLooks) == "table" then
	local others = otherLooks()
	-- the DJs against every other module and the stadium's crowd, then each against the rave DJs but its own; the
	-- crowd against every other module, the rave DJs included
	local withCrowd = LookChecks.entries(crowdLooks, "seoul crowd", table.clone(others))
	local withRaveDjs = LookChecks.entries(raveDjs, RAVE_DJ_LABEL, table.clone(others))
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
	run(pool("seoul dj", djLooks, true), withCrowd, "DJ_LOOKS")
	run(pool("seoul crowd", crowdLooks, false), withRaveDjs, "CROWD_LOOKS")

	test("each DJ against the rave DJs but the one that restyles it: no name taken, no twins", function()
		local out: { string } = {}
		for i, l in djLooks do
			local entry = { { look = l, where = `seoul dj {i} {l.name}` } }
			local rivals = raveDjsBut(i)
			local names = LookChecks.uniqueNames(entry, rivals)
			table.move(names, 1, #names, #out + 1, out)
			local twins = LookChecks.twins(entry, { others = rivals, sameFace = LookRules.SAME_FACE, within = false })
			table.move(twins, 1, #twins, #out + 1, out)
		end
		none(out)
	end)

	test("the headliner, the first DJ, wears white leather", function()
		local headliner = djLooks[1]
		check(headliner ~= nil, "no headliner")
		local worn = false
		for _, it in headliner.layered do
			local named = string.find(it.name, WHITE, 1, true) ~= nil and string.find(it.name, LEATHER, 1, true) ~= nil
			worn = worn or (it.kind == ClubLookData.KIND.JACKET and named)
		end
		check(worn, `{headliner.name} wears no white leather jacket`)
	end)
end

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
