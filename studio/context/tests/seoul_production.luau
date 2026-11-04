--!strict
-- Offline test of the Seoul 2100 production section's constructor (brief 42, s3): SeoulProduction on seoul_mock with
-- the real Kit, the real VenueNames (studio/club/client/VenueNames.luau, injected through the kit record as
-- SeoulBuild.deps() does) and a recording stand-in Walls, building a hand-made encoded Production table
-- (docs/detail-notes/seoul/rows.md "Encoding"): a rig model holding one fixture model with a part, a gate's leaf model
-- with its part and carrier, and Show = { Venue, Rig, Runs } (SeoulNames.Production.Show), with a recording stand-in
-- SeoulProductionSound (its own suite, seoul_production_sound, tests it). It checks that the tree is built (the gate
-- through Walls); that the sound is built once after the rows, in the section, from the plan and the kit record; that the rig carries VenueNames.Tag.Rig and VenueNames.Attr.Venue and the run's
-- model VenueNames.Tag.Fixture, VenueNames.Attr.Run and VenueNames.Attr.Venue; that SeoulPlan's table is left as
-- generated; that an absent Runs marks the rig alone, silently; and that each missing input (no Production, no Show,
-- no venue id, a Rig index naming no model, a kit without VenueNames, bad runs) warns once naming SeoulProduction,
-- doesn't error and builds what it can.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_production.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
local kitSrc, partsSrc, readSrc, rowsSrc, showSrc, prodSrc = ...
assert(
	kitSrc and partsSrc and readSrc and rowsSrc and showSrc and prodSrc,
	"pass Kit, SeoulParts, SeoulRowsRead, SeoulRows, SeoulShow and SeoulProduction (see the header)"
)
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")
local VenueNames = require("../../club/client/VenueNames")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local SeoulRowsRead =
	Mock.load(readSrc, "SeoulRowsRead", { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulPlan = SeoulPlan })
local SeoulRows = Mock.load(rowsSrc, "SeoulRows", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRowsRead = SeoulRowsRead,
	SeoulPlan = SeoulPlan,
})
local SeoulShow =
	Mock.load(showSrc, "SeoulShow", { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulRowsRead = SeoulRowsRead })
-- SeoulProductionSound's stand-in: records each build's parent, plan and kit, and how many children the section held
type SoundCall = { parent: any, plan: any, kit: any, children: number }
local soundCalls: { SoundCall } = {}
local SoundStub = {
	build = function(parent: any, plan: any, soundKit: any)
		table.insert(soundCalls, { parent = parent, plan = plan, kit = soundKit, children = #parent:GetChildren() })
		return nil
	end,
}
local SeoulProduction = Mock.load(prodSrc, SeoulNames.Modules.Production, {
	SeoulNames = SeoulNames,
	SeoulProductionSound = SoundStub,
	SeoulParts = SeoulParts,
	SeoulRowsRead = SeoulRowsRead,
	SeoulRows = SeoulRows,
	SeoulShow = SeoulShow,
	SeoulPlan = SeoulPlan,
})

local kit = Mock.seoulKit(kitSrc)
kit.VenueNames = VenueNames
local Kit = kit.Kit

-- Walls' stand-in: counts its calls
local wallCalls = 0
kit.Walls = {
	park = function()
		wallCalls += 1
	end,
	swing = function()
		wallCalls += 1
	end,
}

local MODULE = SeoulNames.Modules.Production
local A, T = VenueNames.Attr, VenueNames.Tag
local R = SeoulNames.Rows
local K, C = R.Key, R.Columns
local SHOW = SeoulNames.Production.Show
local RIG_NAME, FIXTURE_NAME, LEAF_NAME = "ProbeRig", "ProbeFixture", "ProbeGateLeaf"
local LENS_NAME, CARRIER_NAME, PANEL_NAME = "ProbeLens", "ProbeCarrier", "ProbePanel"
local VENUE, RUN = "probe-venue", "probe-run"
local FINISH = R.Finish.Palette .. "Stone"
local DOOR_SOUND = next(Kit.Sound.Doors)
assert(type(DOOR_SOUND) == "string", "Kit.Sound.Doors has no kind for the gate")
local RIG_AT, FIXTURE_AT, MISSING_AT = 1, 2, 99
local GATE_YAW = 90

-- a row of key from its cells by column name; a column left out is 0
local function row(key: string, fields: { [string]: number }): { number }
	local cols = C[key]
	local width = 0
	for _, pos in cols do
		width = math.max(width, pos)
	end
	local out = table.create(width, 0)
	for name, v in fields do
		out[cols[name]] = v
	end
	return out
end

-- a fresh Production table: the encoded rows and the Show data given
local function production(show: { [string]: any }?): { [string]: any }
	local strings: { string } = {}
	local function s(text: string): number
		for i, v in strings do
			if v == text then
				return i
			end
		end
		table.insert(strings, text)
		return #strings
	end
	local atomic, box = s(R.Stream.Atomic), s(R.Shape.Box)
	local t: { [string]: any } = {
		[K.Models] = {
			row(K.Models, { name = s(RIG_NAME), stream = atomic }),
			row(K.Models, { name = s(FIXTURE_NAME), parent = RIG_AT, stream = atomic }),
			row(K.Models, { name = s(LEAF_NAME), stream = atomic }),
		},
		[K.Parts] = {
			row(K.Parts, { shape = box, sx = 1, sy = 1, sz = 1, finish = s(FINISH), model = FIXTURE_AT }),
			row(K.Parts, { shape = box, cx = 2, sx = 1, sy = 1, sz = 1, finish = s(FINISH) }),
			row(K.Parts, { shape = box, cx = 4, sx = 4, sy = 1, sz = 6, finish = s(FINISH), model = 3 }),
		},
		[K.PartNames] = {
			row(K.PartNames, { part = 1, name = s(LENS_NAME) }),
			row(K.PartNames, { part = 2, name = s(CARRIER_NAME) }),
			row(K.PartNames, { part = 3, name = s(PANEL_NAME) }),
		},
		[K.Gates] = {
			row(K.Gates, { model = 3, width = 4, cx = 4, openYaw = GATE_YAW, carrier = 2, sound = s(DOOR_SOUND) }),
		},
		[K.Strings] = strings,
	}
	if show ~= nil then
		t[SHOW.Key] = show
	end
	return t
end

-- a Show.Runs entry
local function runEntry(model: number, id: string): { [string]: any }
	return { [SHOW.RunModel] = model, [SHOW.RunId] = id }
end

local function fullShow(): { [string]: any }
	return {
		[SHOW.Venue] = VENUE,
		[SHOW.Rig] = RIG_AT,
		[SHOW.Runs] = { runEntry(FIXTURE_AT, RUN) },
	}
end

local lastPlan: any = nil

-- builds the table as SeoulPlan.Production under a fresh section model; returns whether it ran, the section, the
-- warnings
local function build(prod: { [string]: any }?, withKit: any): (boolean, any, { string })
	local plan: any = table.clone(SeoulPlan)
	plan.Production = prod
	local section = Mock.new("Model")
	Mock.clearWarnings()
	table.clear(soundCalls)
	local ok, err = pcall(SeoulProduction.build, section, plan, withKit)
	if not ok then
		print(`     error: {tostring(err)}`)
	end
	lastPlan = plan
	return ok, section, table.clone(Mock.warnings)
end

local function rigOf(section: any): (any, any)
	local rig = section:FindFirstChild(RIG_NAME)
	return rig, if rig ~= nil then rig:FindFirstChild(FIXTURE_NAME) else nil
end

local function isRig(m: any): boolean
	return m ~= nil and m:HasTag(T.Rig) and m:GetAttribute(A.Venue) == VENUE and not m:HasTag(T.Fixture)
end

local function isRun(m: any): boolean
	return m ~= nil and m:HasTag(T.Fixture) and m:GetAttribute(A.Run) == RUN and m:GetAttribute(A.Venue) == VENUE
end

local function isUnmarked(m: any): boolean
	return m ~= nil
		and not m:HasTag(T.Fixture)
		and not m:HasTag(T.Rig)
		and m:GetAttribute(A.Run) == nil
		and m:GetAttribute(A.Venue) == nil
end

local function warnsOnce(warnings: { string }): boolean
	return #warnings == 1 and string.find(warnings[1], MODULE, 1, true) ~= nil
end

-- ---------------------------------------------------------------- the whole set
local whole = production(fullShow())
local stringsBefore = #whole[K.Strings]
local ok, section, warnings = build(whole, kit)
local rig, fixture = rigOf(section)
check(ok and #warnings == 0, "the whole set builds with no warning")
check(rig ~= nil and fixture ~= nil, "the rig model holds the fixture model")
check(fixture ~= nil and fixture:FindFirstChild(LENS_NAME) ~= nil, "the fixture model holds its part")
local leaf = section:FindFirstChild(LEAF_NAME)
check(
	leaf ~= nil and leaf:FindFirstChild(PANEL_NAME) ~= nil and section:FindFirstChild(CARRIER_NAME) ~= nil,
	"the gate's leaf and carrier are built"
)
check(wallCalls == 2, "the gate is parked and swung through Walls")
check(isRig(rig), "the rig carries VenueNames.Tag.Rig and VenueNames.Attr.Venue = the venue id")
check(isRun(fixture), "the run carries VenueNames.Tag.Fixture, VenueNames.Attr.Run and VenueNames.Attr.Venue")
local sound = soundCalls[1]
check(
	#soundCalls == 1
		and sound.parent == section
		and sound.plan == lastPlan
		and sound.kit == kit
		and sound.children == #section:GetChildren(),
	"the sound is built once after the rows, in the section, from the plan and the kit record"
)
check(
	#whole[K.Strings] == stringsBefore and whole[K.ModelTags] == nil and whole[K.ModelAttrs] == nil,
	"SeoulPlan's Production table is left as generated"
)

-- Runs absent: the rig alone, silently
local noRuns = fullShow()
noRuns[SHOW.Runs] = nil
ok, section, warnings = build(production(noRuns), kit)
rig, fixture = rigOf(section)
check(ok and #warnings == 0 and isRig(rig) and isUnmarked(fixture), "an absent Runs marks the rig alone, silently")

-- ---------------------------------------------------------------- missing inputs: one warning each, no error
ok, section, warnings = build(nil, kit)
check(
	ok and warnsOnce(warnings) and #section:GetChildren() == 0 and #soundCalls == 0,
	"no Production warns once and builds nothing"
)

ok, section, warnings = build(production(nil), kit)
rig, fixture = rigOf(section)
check(ok and warnsOnce(warnings) and isUnmarked(rig) and isUnmarked(fixture), "no Show warns once, builds unmarked")

local noVenue = fullShow()
noVenue[SHOW.Venue] = nil
ok, section, warnings = build(production(noVenue), kit)
rig, fixture = rigOf(section)
check(ok and warnsOnce(warnings) and isUnmarked(rig) and isUnmarked(fixture), "no venue id warns once, builds unmarked")

local badRig = fullShow()
badRig[SHOW.Rig] = MISSING_AT
ok, section, warnings = build(production(badRig), kit)
rig, fixture = rigOf(section)
check(
	ok and warnsOnce(warnings) and isUnmarked(rig) and isRun(fixture),
	"a Rig index naming no model warns once, leaves the rig unmarked and marks the run"
)

local bare = Mock.seoulKit(kitSrc)
bare.Walls = kit.Walls
ok, section, warnings = build(production(fullShow()), bare)
rig, fixture = rigOf(section)
check(
	ok and warnsOnce(warnings) and isUnmarked(rig) and isUnmarked(fixture),
	"a kit without VenueNames warns once, builds unmarked"
)

local badRuns = fullShow()
table.insert(badRuns[SHOW.Runs], runEntry(MISSING_AT, RUN))
table.insert(badRuns[SHOW.Runs], runEntry(FIXTURE_AT, ""))
ok, section, warnings = build(production(badRuns), kit)
rig, fixture = rigOf(section)
check(
	ok and warnsOnce(warnings) and isRig(rig) and isRun(fixture),
	"bad runs warn once together and the good marks stand"
)

if failures > 0 then
	error(`seoul_production: {failures} check(s) failed`)
end
print("DONE ALL PASS")
