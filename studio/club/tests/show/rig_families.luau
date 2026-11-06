--!strict
-- Offline tests for the venues' family coverage (studio/club/client/RigFamilies.luau) on the real Kit: ECLIPSE misses
-- nothing and the stadium exactly Strobes, DjLight and StickWash; a switch off or nil is covered, an absent family is
-- covered, a lit family that is on is covered, a Families key nobody listed is reported, Heads is on by being set, and
-- check warns one line naming the venue and every missing family, and nothing with none missing; present turns the
-- absent families off in a new table, the others as given. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/rig_families.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local RigFamilies = require("../../client/RigFamilies")

local kitSrc: string, stubsHostSrc: string = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

local passed, failed = 0, 0
local function check(ok: boolean, name: string)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function joined(list: { string }): string
	return table.concat(list, ",")
end

-- the real venues
local eclipse = Kit.ShowVenues.eclipse.Show
local hanmadang = Kit.ShowVenues.hanmadang.Show
local eclipseMissing = joined(RigFamilies.missing(eclipse, RigFamilies.Club))
check(eclipseMissing == "", `ECLIPSE misses nothing ({eclipseMissing})`)
local stadiumMissing = joined(RigFamilies.missing(hanmadang, RigFamilies.Stadium))
check(stadiumMissing == "Strobes,DjLight,StickWash", `the stadium misses its three, in order ({stadiumMissing})`)

-- the names
check(#RigFamilies.ORDER == 14, `ORDER lists every family ({#RigFamilies.ORDER})`)
for _, family in RigFamilies.ORDER do
	check((RigFamilies.Name :: { [string]: string })[family] == family, `Name.{family} is its own name`)
end

-- a coverage with only Lasers lit and Loop absent, and the no-switch outputs listed so they don't show
local NONE = "x"
local coverage: RigFamilies.Coverage = {
	lit = { Lasers = NONE, DjLight = NONE, Swell = NONE, StickWash = NONE },
	absent = { Loop = NONE },
}
check(
	joined(RigFamilies.missing({ Families = {} }, coverage)) == "",
	"no switch on: nothing missing, Heads unset is off"
)
check(
	joined(RigFamilies.missing({ Families = { Lasers = true } }, coverage)) == "",
	"a lit family with its switch on is covered"
)
check(joined(RigFamilies.missing({ Families = { Loop = true } }, coverage)) == "", "an absent family is covered")
check(
	joined(RigFamilies.missing({ Families = { Haze = false } }, coverage)) == "",
	"a family in neither with its switch off is covered"
)
check(
	joined(RigFamilies.missing({ Families = { Haze = true } }, coverage)) == "Haze",
	"a family in neither with its switch on is missing"
)
check(
	joined(RigFamilies.missing({ Heads = {}, Families = {} }, coverage)) == "Heads",
	"Heads set counts as on, and isn't covered here"
)
check(
	joined(RigFamilies.missing({ Heads = {}, Families = {} }, RigFamilies.Club)) == "",
	"Heads set is covered where it's lit"
)
check(
	joined(RigFamilies.missing({ Families = {} }, { lit = {}, absent = {} })) == "DjLight,Swell,StickWash",
	"a no-switch output in neither is missing with no switch at all"
)

-- a Families key nobody listed, on or off, sorted after the named ones
check(
	joined(RigFamilies.missing({ Families = { Zeta = true, Alpha = false, Haze = true } }, coverage))
		== "Haze,Alpha,Zeta",
	"unknown Families keys are reported after the named ones, sorted"
)

-- check
local lines: { string } = {}
local function record(message: string)
	table.insert(lines, message)
end
RigFamilies.check("eclipse", eclipse, RigFamilies.Club, record)
check(#lines == 0, `check warns nothing with none missing ({#lines})`)
RigFamilies.check("hanmadang", hanmadang, RigFamilies.Stadium, record)
check(#lines == 1, `check warns one line ({#lines})`)
local line = lines[1]
check(string.find(line, "hanmadang", 1, true) ~= nil, `the line names the venue ({line})`)
check(string.find(line, "Strobes, DjLight, StickWash", 1, true) ~= nil, "the line names every missing family")
check(string.find(line, "\u{B7}", 1, true) == nil, "the line has no middle dot")

-- present: the stadium's four absent families off and its other six as they are, on Kit's frozen table
local function holds(got: { [string]: boolean }, want: { [string]: boolean }): boolean
	for family, on in want do
		if got[family] ~= on then
			return false
		end
	end
	for family in got do
		if want[family] == nil then
			return false
		end
	end
	return true
end
local stadiumPresent = RigFamilies.present(hanmadang.Families, RigFamilies.Stadium)
check(
	holds(stadiumPresent, {
		Lasers = true,
		Haze = true,
		Blasts = true,
		Strobes = true,
		Wash = true,
		LedWalls = true,
		Loop = false,
		Glass = false,
		Leak = false,
		Vip = false,
	}),
	"present turns the stadium's Loop, Glass, Leak and Vip off and keeps the other six"
)
check(stadiumPresent ~= hanmadang.Families, "present gives a new table")
check(hanmadang.Families.Glass == true, "present leaves the venue's own Families on")
local clubPresent = RigFamilies.present(eclipse.Families, RigFamilies.Club)
check(holds(clubPresent, eclipse.Families), "with nothing absent present is the same switches")
check(clubPresent ~= eclipse.Families, "with nothing absent present still gives a new table")
local given = { Glass = true, Haze = false, Lasers = true }
local presented = RigFamilies.present(given, { lit = {}, absent = { Glass = NONE, Leak = NONE } })
check(presented.Glass == false, "an absent family that is on goes off")
check(presented.Leak ~= true, "an absent family the venue doesn't list stays off")
check(presented.Haze == false and presented.Lasers == true, "a family not absent keeps its switch")
check(given.Glass == true and given.Leak == nil, "the table given is unchanged")

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error("rig_families: " .. failed .. " failed")
end
