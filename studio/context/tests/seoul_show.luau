--!strict
-- Offline test of the Seoul 2100 show's marks (brief 42): SeoulShow on seoul_mock with the real Kit and the real
-- VenueNames (studio/club/client/VenueNames.luau, required by its path), injected through the kit record as
-- SeoulBuild.deps() injects it. It checks that a fixture run that is a part and one that is a model get
-- VenueNames.Tag.Fixture, VenueNames.Attr.Run and VenueNames.Attr.Venue; that a rig model gets VenueNames.Tag.Rig and
-- VenueNames.Attr.Venue and no run or fixture mark; and that a kit without VenueNames, or an empty run or venue id,
-- errors naming SeoulShow and marks nothing. The row form: on an encoded set (rows.md "Encoding") a part run, a model
-- run and a rig, built by SeoulRows.build, carry the same tags and attributes as the instance form gives; each string
-- goes into Strings once (one already there, or appended after rows(), is reused); absent tag and attribute lists are
-- made; a part or model index outside the set, or an empty id, errors naming SeoulShow and appends nothing. rows()
-- takes a plain table literal as is (it narrows the set itself), and a set that isn't a table, or a frozen one, errors
-- naming SeoulShow. markRuns (a section's Show, SeoulNames.Production.Show's keys): a set without a Show comes back as
-- it is, warning nothing; a frozen set with a Show comes back as a copy whose run models SeoulRows builds marked as
-- the row form marks them, the frozen set and its lists untouched; a Show with no venue id, or a kit without
-- VenueNames, warns once naming SeoulShow and the section and returns the set as it is; a run naming no Models row or
-- with an empty id is left unmarked and the others marked, with one warning.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_show.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau
-- Prints PASS or FAIL per check, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, partsSrc, readSrc, rowsSrc, showSrc = ...
assert(
	kitSrc and partsSrc and readSrc and rowsSrc and showSrc,
	"pass Kit, SeoulParts, SeoulRowsRead, SeoulRows and SeoulShow (see the header)"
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
local kit = Mock.seoulKit(kitSrc)
kit.VenueNames = VenueNames
local show = SeoulShow.of(kit)

local A, T = VenueNames.Attr, VenueNames.Tag
local RUN_PART, RUN_MODEL, VENUE = "probe-run-part", "probe-run-model", "probe-venue"

local function isUnmarked(inst: any): boolean
	return not inst:HasTag(T.Fixture)
		and not inst:HasTag(T.Rig)
		and inst:GetAttribute(A.Run) == nil
		and inst:GetAttribute(A.Venue) == nil
end

-- a run that is a part
local part = Mock.new("Part")
show.run(part, RUN_PART, VENUE)
check(part:HasTag(T.Fixture), "a part run carries VenueNames.Tag.Fixture")
check(not part:HasTag(T.Rig), "a part run doesn't carry VenueNames.Tag.Rig")
check(part:GetAttribute(A.Run) == RUN_PART, "a part run's VenueNames.Attr.Run is its run id")
check(part:GetAttribute(A.Venue) == VENUE, "a part run's VenueNames.Attr.Venue is the venue id")

-- a run that is a model of parts: the model is marked, its parts aren't
local model = Mock.new("Model")
local inner = Mock.new("Part")
inner.Parent = model
show.run(model, RUN_MODEL, VENUE)
check(model:HasTag(T.Fixture), "a model run carries VenueNames.Tag.Fixture")
check(model:GetAttribute(A.Run) == RUN_MODEL, "a model run's VenueNames.Attr.Run is its run id")
check(model:GetAttribute(A.Venue) == VENUE, "a model run's VenueNames.Attr.Venue is the venue id")
check(isUnmarked(inner), "a model run's own parts stay unmarked")

-- the rig
local rig = Mock.new("Model")
show.rig(rig, VENUE)
check(rig:HasTag(T.Rig), "the rig carries VenueNames.Tag.Rig")
check(rig:GetAttribute(A.Venue) == VENUE, "the rig's VenueNames.Attr.Venue is the venue id")
check(not rig:HasTag(T.Fixture) and rig:GetAttribute(A.Run) == nil, "the rig carries no fixture tag or run id")

-- errors, marking nothing
local function errsNaming(f: () -> ()): boolean
	local ok, err = pcall(f)
	return not ok and string.find(tostring(err), "SeoulShow", 1, true) ~= nil
end
local bare = Mock.seoulKit(kitSrc)
check(
	errsNaming(function()
		SeoulShow.of(bare)
	end),
	"a kit without VenueNames errors naming SeoulShow"
)
local noRun = Mock.new("Part")
check(errsNaming(function()
	show.run(noRun, "", VENUE)
end) and isUnmarked(noRun), "an empty run id errors naming SeoulShow and marks nothing")
local noVenue = Mock.new("Part")
check(errsNaming(function()
	show.run(noVenue, RUN_PART, "")
end) and isUnmarked(noVenue), "an empty venue id on a run errors naming SeoulShow and marks nothing")
local noVenueRig = Mock.new("Model")
check(errsNaming(function()
	show.rig(noVenueRig, "")
end) and isUnmarked(noVenueRig), "an empty venue id on a rig errors naming SeoulShow and marks nothing")

-- ---------------------------------------------------------------- the row form
local R = SeoulNames.Rows
local K, C = R.Key, R.Columns
local PART_NAME, RUN_MODEL_NAME, RIG_NAME = "ProbeRunPart", "ProbeRunModel", "ProbeRig"
local FINISH = R.Finish.Palette .. "Stone"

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

-- a set of two top models (a run, a rig) and a part outside them, with no tag or attribute lists yet
local function set(): ({ [string]: any }, { string })
	local strings = { RUN_MODEL_NAME, RIG_NAME, R.Stream.Atomic, R.Shape.Box, FINISH, PART_NAME, VENUE }
	local t: { [string]: any } = {
		[K.Strings] = strings,
		[K.Models] = {
			row(K.Models, { name = 1, stream = 3 }),
			row(K.Models, { name = 2, stream = 3 }),
		},
		[K.Parts] = { row(K.Parts, { shape = 4, sx = 1, sy = 1, sz = 1, finish = 5 }) },
		[K.PartNames] = { row(K.PartNames, { part = 1, name = 6 }) },
	}
	return t, strings
end

local function count(list: { string }, text: string): number
	local n = 0
	for _, v in list do
		if v == text then
			n += 1
		end
	end
	return n
end

local tables, strings = set()
local marks = show.rows(tables)
marks.partRun(1, RUN_PART, VENUE)
table.insert(strings, RUN_MODEL)
local appended = #strings
marks.modelRun(1, RUN_MODEL, VENUE)
marks.modelRig(2, VENUE)
check(tables[K.Strings] == strings, "the row form appends to the set's own Strings")
check(count(strings, VENUE) == 1, "the venue id, already in Strings, is reused, not appended")
check(count(strings, RUN_MODEL) == 1 and #strings > appended, "a string appended after rows() is reused")
check(count(strings, A.Venue) == 1 and count(strings, T.Fixture) == 1, "each name goes into Strings once")
check(
	#tables[K.PartTags] == 1 and #tables[K.PartAttrs] == 2 and #tables[K.ModelTags] == 2 and #tables[K.ModelAttrs] == 3,
	"the absent tag and attribute lists are made, a row per mark"
)

local section = Mock.new("Model")
SeoulRows.build(section, tables, SeoulPlan, kit)
local builtPart = section:FindFirstChild(PART_NAME)
local builtRun = section:FindFirstChild(RUN_MODEL_NAME)
local builtRig = section:FindFirstChild(RIG_NAME)
check(builtPart ~= nil and builtRun ~= nil and builtRig ~= nil, "SeoulRows builds the marked set")

-- the same marks by the instance form, to compare
local refPart, refRun, refRig = Mock.new("Part"), Mock.new("Model"), Mock.new("Model")
show.run(refPart, RUN_PART, VENUE)
show.run(refRun, RUN_MODEL, VENUE)
show.rig(refRig, VENUE)
local function same(built: any, ref: any): boolean
	if built == nil then
		return false
	end
	for _, tag in { T.Fixture, T.Rig } do
		if built:HasTag(tag) ~= ref:HasTag(tag) then
			return false
		end
	end
	for _, attr in { A.Run, A.Venue } do
		if built:GetAttribute(attr) ~= ref:GetAttribute(attr) then
			return false
		end
	end
	return true
end
check(same(builtPart, refPart), "a part run by rows carries the instance form's tags and attributes")
check(same(builtRun, refRun), "a model run by rows carries the instance form's tags and attributes")
check(same(builtRig, refRig), "a rig by rows carries the instance form's tags and attributes")

-- bad marks error, appending nothing
local function rowsCount(t: { [string]: any }): number
	local n = 0
	for _, key in { K.PartTags, K.PartAttrs, K.ModelTags, K.ModelAttrs, K.Strings } do
		n += if t[key] ~= nil then #t[key] else 0
	end
	return n
end
local bad = set()
local badMarks = show.rows(bad)
local before = rowsCount(bad)
for _, case in
	{
		{
			"a part index past the set",
			function()
				badMarks.partRun(2, RUN_PART, VENUE)
			end,
		},
		{
			"part index 0",
			function()
				badMarks.partRun(0, RUN_PART, VENUE)
			end,
		},
		{
			"a model index past the set",
			function()
				badMarks.modelRun(3, RUN_MODEL, VENUE)
			end,
		},
		{
			"a rig index past the set",
			function()
				badMarks.modelRig(3, VENUE)
			end,
		},
		{
			"an empty run id on a part row",
			function()
				badMarks.partRun(1, "", VENUE)
			end,
		},
		{
			"an empty venue id on a rig row",
			function()
				badMarks.modelRig(2, "")
			end,
		},
	}
do
	check(errsNaming(case[2]) and rowsCount(bad) == before, `{case[1]} errors naming SeoulShow, appending nothing`)
end

-- rows() takes a plain table literal as is, and narrows it itself (one part row; the marks read no cell of it)
local literal = { [K.Parts] = { row(K.Parts, {}) } }
show.rows(literal).partRun(1, RUN_PART, VENUE)
check(
	literal[K.Strings] ~= nil and #literal[K.PartTags] == 1 and #literal[K.PartAttrs] == 2,
	"a plain table literal passed to rows() is marked"
)
check(
	errsNaming(function()
		show.rows(RUN_PART)
	end),
	"a set that isn't a table errors naming SeoulShow"
)
local frozen = table.freeze({ [K.Strings] = {} })
check(
	errsNaming(function()
		show.rows(frozen)
	end),
	"a frozen set errors naming SeoulShow"
)

-- ---------------------------------------------------------------- markRuns
local SHOW = SeoulNames.Production.Show
local WHERE = "ProbeSection"
local RUN_A, RUN_B = "probe-run-a", "probe-run-b"
-- a frozen set of two models (Strings, Models and Parts frozen too) with a Show over runs
local function shown(runs: { any }, venue: string?): { [string]: any }
	local t, shownStrings = set()
	t[K.Strings] = table.freeze(shownStrings)
	t[K.Models] = table.freeze(t[K.Models])
	local showTable: { [string]: any } = {}
	showTable[SHOW.Venue] = venue
	showTable[SHOW.Runs] = runs
	t[SHOW.Key] = showTable
	return table.freeze(t)
end
local function runRow(at: number, id: string): { [string]: any }
	local out: { [string]: any } = {}
	out[SHOW.RunModel] = at
	out[SHOW.RunId] = id
	return out
end

local plain = set()
Mock.clearWarnings()
check(SeoulShow.markRuns(plain, kit, WHERE) == plain and #Mock.warnings == 0, "a set without a Show comes back as is")

local frozenShow = shown({ runRow(1, RUN_A) }, VENUE)
Mock.clearWarnings()
local marked: any = SeoulShow.markRuns(frozenShow, kit, WHERE)
check(marked ~= frozenShow and #Mock.warnings == 0, "a set with a Show comes back as a copy, warning nothing")
check(
	frozenShow[K.ModelTags] == nil and #frozenShow[K.Strings] == 7 and marked[K.Strings] ~= frozenShow[K.Strings],
	"the frozen set and its Strings are left untouched"
)
local markedModel = Mock.new("Model")
SeoulRows.build(markedModel, marked, SeoulPlan, kit)
local refMarked = Mock.new("Model")
show.run(refMarked, RUN_A, VENUE)
check(
	same(markedModel:FindFirstChild(RUN_MODEL_NAME), refMarked),
	"markRuns' run model builds as the row form marks it"
)
check(isUnmarked(markedModel:FindFirstChild(RIG_NAME)), "a model no run names stays unmarked")

type QuietCase = { label: string, set: { [string]: any }, kit: any }
local quiet: { QuietCase } = {
	{ label = "a Show with no venue id", set = shown({ runRow(1, RUN_A) }, nil), kit = kit },
	{ label = "a kit without VenueNames", set = shown({ runRow(1, RUN_A) }, VENUE), kit = Mock.seoulKit(kitSrc) },
}
for _, case in quiet do
	Mock.clearWarnings()
	local back = SeoulShow.markRuns(case.set, case.kit, WHERE)
	local said = Mock.warnings[1]
	check(
		back == case.set
			and #Mock.warnings == 1
			and string.find(said, "SeoulShow", 1, true) ~= nil
			and string.find(said, WHERE, 1, true) ~= nil,
		`{case.label} warns once naming SeoulShow and the section, the set as it is`
	)
end

Mock.clearWarnings()
local partly: any = SeoulShow.markRuns(shown({ runRow(3, RUN_A), runRow(2, ""), runRow(1, RUN_B) }, VENUE), kit, WHERE)
local partlyModel = Mock.new("Model")
SeoulRows.build(partlyModel, partly, SeoulPlan, kit)
local refPartly = Mock.new("Model")
show.run(refPartly, RUN_B, VENUE)
check(
	#Mock.warnings == 1
		and same(partlyModel:FindFirstChild(RUN_MODEL_NAME), refPartly)
		and isUnmarked(partlyModel:FindFirstChild(RIG_NAME)),
	"runs naming no Models row or no id are left unmarked with one warning, the others marked"
)

if failures > 0 then
	error(`seoul_show: {failures} check(s) failed`)
end
print("ALL PASS")
