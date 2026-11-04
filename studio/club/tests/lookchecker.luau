--!strict
-- Offline tests of the looks tests' shared checker (studio/club/tests/LookChecks.luau, brief 42 answers 41 and 42): a
-- synthetic stand-in pool (the tests' own looks, in SeoulLookData's shape: DJs in headphones and a crowd at two women
-- to each man) passes every rule, and one fault at a time fails the rule it breaks: a look twinning another by face,
-- hair and skin (in its pool and against another module's), the wrong share of women, a DJ without headphones and a
-- crowd look in them; then ECLIPSE's DJs (ClubLookData) wear headphones and its pit dancers don't. Run from the repo
-- root:
--     luau studio/club/tests/lookchecker.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LookChecks = require("./LookChecks")
local ClubLookData = require("../ClubLookData")
local Garments = require("../../npc/Garments")

type Look = LookChecks.Look
type Item = LookChecks.Item
type Pool = LookChecks.Pool
type Result = LookChecks.Result

local KIND = ClubLookData.KIND
local NAME = LookChecks.NAME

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

-- ---------------------------------------------------------------- the stand-in
-- the stand-in's roles, its sizes and the share it keeps
local DJ, CROWD = "StandInDj", "StandInCrowd"
local DJS, CROWD_WOMEN, CROWD_MEN = 3, 4, 2
local RATIO = { women = 2, men = 1 }
-- the stand-in's own catalogue ids (never Roblox's): a block per slot, a look's own face and hair at its number
local ID = { BODY = 1000, FACE = 2000, HAIR = 3000, CLOTH = 4000, PHONES = 5000 }

local function item(id: number, name: string, kind: string): Item
	return { id = id, name = name, kind = kind }
end

local WOMAN_HEAD = item(ID.BODY + 1, NAME.WOMAN_HEAD, KIND.CLASSIC_HEAD)
local MAN_HEAD = item(ID.BODY + 2, NAME.MAN_HEAD, KIND.CLASSIC_HEAD)
local function body(woman: boolean): ClubLookData.Body
	local base = ID.BODY + if woman then 10 else 20
	return {
		Torso = item(base + 1, if woman then NAME.WOMAN_TORSO else NAME.MAN_TORSO, KIND.TORSO),
		LeftArm = item(base + 2, "Stand-in Left Arm " .. base, KIND.LEFT_ARM),
		RightArm = item(base + 3, "Stand-in Right Arm " .. base, KIND.RIGHT_ARM),
		LeftLeg = item(base + 4, "Stand-in Left Leg " .. base, KIND.LEFT_LEG),
		RightLeg = item(base + 5, "Stand-in Right Leg " .. base, KIND.RIGHT_LEG),
	}
end
local WOMAN_BODY, MAN_BODY = body(true), body(false)
local TEE = item(ID.CLOTH + 1, "Stand-in Tee", KIND.T_SHIRT)
local TROUSERS = item(ID.CLOTH + 2, "Stand-in Trousers", KIND.PANTS)
local SHOES = {
	left = item(ID.CLOTH + 3, "Stand-in Left Shoe", KIND.LEFT_SHOE),
	right = item(ID.CLOTH + 4, "Stand-in Right Shoe", KIND.RIGHT_SHOE),
}
local PHONES = item(ID.PHONES, "Stand-in " .. LookChecks.HEADPHONES, KIND.HAT)

-- the n-th stand-in look: its own face, hair and skin
local function look(n: number, woman: boolean, role: string, phones: boolean): Look
	return {
		name = "StandIn" .. n,
		role = role,
		skin = { R = n / 255, G = n / 255, B = n / 255 },
		scales = { height = 1, width = 1, depth = 1, head = 1, proportion = 1, bodyType = 1 },
		head = if woman then WOMAN_HEAD else MAN_HEAD,
		body = if woman then WOMAN_BODY else MAN_BODY,
		face = item(ID.FACE + n, "Stand-in Face " .. n, KIND.CLASSIC_FACE),
		layered = { TROUSERS, TEE },
		hair = item(ID.HAIR + n, "Stand-in Hair " .. n, KIND.HAIR),
		accessories = if phones then { PHONES } else {},
		shoes = SHOES,
		garments = {},
		intent = "A stand-in look",
	}
end

-- the stand-in's DJs and crowd, numbered from start
local function djs(start: number): { Look }
	local out = {}
	for i = 1, DJS do
		table.insert(out, look(start + i, i % 2 == 1, DJ, true))
	end
	return out
end
local function crowd(start: number, women: number, men: number): { Look }
	local out = {}
	for i = 1, women + men do
		table.insert(out, look(start + i, i <= women, CROWD, false))
	end
	return out
end

local function isDj(l: Look): boolean?
	return l.role == DJ
end

local function pool(name: string, looks: { Look }, ratio: LookChecks.Ratio?): Pool
	return {
		name = name,
		looks = looks,
		ratio = ratio,
		roles = { [DJ] = true, [CROWD] = true },
		wear = { LookChecks.headphones(isDj) },
		garmentKinds = Garments.KINDS,
		shoes = true,
	}
end

-- the rules a pool's results fail, sorted and joined
local function failing(results: { Result }): string
	local out = {}
	for _, r in results do
		if #r.failures > 0 then
			table.insert(out, r.rule)
		end
	end
	table.sort(out)
	return table.concat(out, ",")
end

local function expect(results: { Result }, rules: string)
	local got = failing(results)
	check(
		got == rules,
		`failing rules: expected "{rules}", got "{got}" ({table.concat(LookChecks.failures(results), "; ")})`
	)
end

-- ---------------------------------------------------------------- tests
test("the headphones rule's garment is one of Garments' kinds", function()
	check(Garments.KINDS[LookChecks.HEADPHONES] == true, "no Garments kind " .. LookChecks.HEADPHONES)
end)

test("a valid stand-in pool passes every rule, its own and against another module's looks", function()
	local others = LookChecks.entries(crowd(100, CROWD_WOMEN, CROWD_MEN), "other")
	expect(LookChecks.checkPool(pool("djs", djs(0), nil), others), "")
	expect(LookChecks.checkPool(pool("crowd", crowd(10, CROWD_WOMEN, CROWD_MEN), RATIO), others), "")
end)

test("a duplicate face, hair and skin fails no twins, in its pool and against another module's", function()
	local looks = crowd(10, CROWD_WOMEN, CROWD_MEN)
	local twin = table.clone(looks[2])
	twin.name = "StandInTwin"
	looks[3] = twin
	expect(LookChecks.checkPool(pool("crowd", looks, RATIO), {}), "no twins")
	local others = LookChecks.entries({ table.clone(looks[1]) }, "other")
	others[1].look.name = "StandInOther"
	local clean = crowd(10, CROWD_WOMEN, CROWD_MEN)
	expect(LookChecks.checkPool(pool("crowd", clean, RATIO), others), "no twins")
end)

test("the wrong share of women fails the ratio", function()
	expect(LookChecks.checkPool(pool("crowd", crowd(10, CROWD_WOMEN - 1, CROWD_MEN + 1), RATIO), {}), "ratio")
end)

test("a DJ without headphones, or a crowd look in them, fails the headphones rule", function()
	local looks = djs(0)
	looks[2] = look(2, false, DJ, false)
	expect(LookChecks.checkPool(pool("djs", looks, nil), {}), "wear headphones")
	local dancers = crowd(10, CROWD_WOMEN, CROWD_MEN)
	dancers[1] = look(11, true, CROWD, true)
	expect(LookChecks.checkPool(pool("crowd", dancers, RATIO), {}), "wear headphones")
end)

test("ECLIPSE's DJs wear headphones and its pit dancers don't", function()
	local entries = LookChecks.entries(ClubLookData.LOOKS, "club")
	LookChecks.entries(ClubLookData.B2B_LOOKS, "b2b", entries)
	local rule = LookChecks.headphones(function(l: Look): boolean?
		return l.role == ClubLookData.DJ
	end)
	local fails = LookChecks.wearing(entries, rule)
	check(#fails == 0, table.concat(fails, "; "))
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
