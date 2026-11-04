--!strict
-- The Seoul 2100 show's marks (brief 42, d2's ruling): the one place a section constructor gives a show rig or a
-- fixture run its VenueNames tag and attributes, so no section writes it and no plan carries the names. The plan
-- carries only data (each run's id and the venue id); the names are VenueNames' (ReplicatedStorage.DalbitClub,
-- b1's), handed in through the SeoulKit record's VenueNames field (SeoulBuild.deps() resolves it; an offline test
-- injects the module itself). Two forms, the same marks:
--   SeoulShow.of(kit) -> Show: the marks over kit.VenueNames; errors naming SeoulShow when the kit has none.
-- The instance form, on built instances:
--   Show.run(target, runId, venueId): a fixture run that stands outside its rig model (a part, or a model of parts):
--     tags target VenueNames.Tag.Fixture and sets VenueNames.Attr.Run = runId and VenueNames.Attr.Venue = venueId.
--   Show.rig(model, venueId): a show rig model: tags it VenueNames.Tag.Rig and sets VenueNames.Attr.Venue = venueId.
-- The row form, on an encoded table set (SeoulRowsRead.Tables, docs/detail-notes/seoul/rows.md "Encoding") before
-- SeoulRows.build, for a section that builds its parts through SeoulRows:
--   Show.rows(tables: unknown) -> RowShow: the row marks over that set, which must be writable (a set the constructor
--     made in memory, or a clone of plan.<Section>, passed as is). It narrows tables itself: anything that isn't a
--     table, or a frozen table, errors naming SeoulShow, marking nothing. It appends to the set's own lists, making
--     PartTags, PartAttrs, ModelTags, ModelAttrs and Strings when absent; each string goes into Strings once (an index
--     of the list, which also takes in strings appended after rows() by anyone else), so marking tens of thousands of
--     parts stays linear.
--   RowShow.partRun(part, runId, venueId): Parts row `part` gets a PartTags row (Tag.Fixture) and PartAttrs rows
--     (Attr.Run = runId, Attr.Venue = venueId, string kind).
--   RowShow.modelRun(model, runId, venueId): Models row `model` likewise, through ModelTags and ModelAttrs.
--   RowShow.modelRig(model, venueId): Models row `model` gets a ModelTags row (Tag.Rig) and a ModelAttrs row
--     (Attr.Venue = venueId).
-- Column positions are SeoulNames.Rows.Columns' and the kind code SeoulNames.Rows.AttrKind.String. An empty run or
-- venue id, or a part or model index that names no row of the set, errors naming SeoulShow, marking nothing. No
-- service is used; the requires are SeoulNames (the row names), SeoulParts and SeoulRowsRead (their types).
-- Test: studio/context/tests/seoul_show.luau.
-- ModuleScript at ServerStorage.DalbitContext.SeoulShow. Mirror of studio/context/SeoulShow.luau in the project
-- folder.
local SeoulNames = require("./SeoulNames")
local SeoulParts = require("./SeoulParts")
local SeoulRowsRead = require("./SeoulRowsRead")

type SeoulKit = SeoulParts.SeoulKit
type VenueNamesApi = SeoulParts.VenueNamesApi
type Tables = SeoulRowsRead.Tables
type Row = SeoulRowsRead.Row
type Strings = SeoulRowsRead.Strings

export type RowShow = {
	partRun: (part: number, runId: string, venueId: string) -> (),
	modelRun: (model: number, runId: string, venueId: string) -> (),
	modelRig: (model: number, venueId: string) -> (),
}

export type Show = {
	run: (target: Instance, runId: string, venueId: string) -> (),
	rig: (model: Model, venueId: string) -> (),
	rows: (tables: unknown) -> RowShow,
}

local R = SeoulNames.Rows
local K, C = R.Key, R.Columns
local STRING_KIND = R.AttrKind.String
-- error levels: the caller of the function that calls the check
local CALLER = 3

local SeoulShow = {}

local function needId(id: string, what: string, where: string)
	if id == "" then
		error(`SeoulShow: {where} has an empty {what}, so it isn't marked`, CALLER)
	end
end

local function marks(
	names: VenueNamesApi
): ((target: Instance, runId: string, venueId: string) -> (), (model: Model, venueId: string) -> ())
	local function run(target: Instance, runId: string, venueId: string)
		needId(runId, "run id", target.Name)
		needId(venueId, "venue id", target.Name)
		target:AddTag(names.Tag.Fixture)
		target:SetAttribute(names.Attr.Run, runId)
		target:SetAttribute(names.Attr.Venue, venueId)
	end

	local function rig(model: Model, venueId: string)
		needId(venueId, "venue id", model.Name)
		model:AddTag(names.Tag.Rig)
		model:SetAttribute(names.Attr.Venue, venueId)
	end

	return run, rig
end

-- ---------------------------------------------------------------- the row form
-- the set's list under key, made (empty) when absent
local function listOf(tables: Tables, key: string): { Row }
	local found = tables[key]
	if found ~= nil then
		return found :: { Row }
	end
	local made: { Row } = {}
	tables[key] = made
	return made
end

-- intern(text) -> its 1-based index in the set's Strings, appending it once
local function interner(tables: Tables): (text: string) -> number
	local found = tables[K.Strings]
	local strings: Strings = if found ~= nil then found :: Strings else {}
	tables[K.Strings] = strings
	local index: { [string]: number } = {}
	local indexed = 0
	return function(text: string): number
		for i = indexed + 1, #strings do
			if index[strings[i]] == nil then
				index[strings[i]] = i
			end
		end
		local at = index[text]
		if at == nil then
			table.insert(strings, text)
			at = #strings
			index[text] = at
		end
		indexed = #strings
		return at
	end
end

-- a row from its cells by column position; positions are a key's whole column set
local function append(tables: Tables, key: string, cells: { [number]: number })
	local width = 0
	for pos in cells do
		width = math.max(width, pos)
	end
	local row: Row = table.create(width, 0)
	for pos, v in cells do
		row[pos] = v
	end
	table.insert(listOf(tables, key), row)
end

-- the set rows() takes, narrowed: a table that isn't frozen, read as a table set
local function writableSet(tables: unknown): Tables
	if type(tables) ~= "table" then
		error(`SeoulShow: rows() takes a writable table set, got a {typeof(tables)}, so nothing is marked`, CALLER)
	end
	local set = tables :: Tables
	if table.isfrozen(set) then
		error("SeoulShow: rows() takes a writable table set, got a frozen table, so nothing is marked", CALLER)
	end
	return set
end

local function needRow(tables: Tables, key: string, at: number)
	local found = tables[key]
	local count = if found ~= nil then #found else 0
	if at ~= math.floor(at) or at < 1 or at > count then
		error(`SeoulShow: {key} row {at} isn't in the set ({count} rows), so it isn't marked`, CALLER)
	end
end

local function rowMarks(names: VenueNamesApi, tables: Tables): RowShow
	local intern = interner(tables)
	local PT, PA, MT, MA = C.PartTags, C.PartAttrs, C.ModelTags, C.ModelAttrs

	local function partAttr(part: number, name: string, value: string)
		append(
			tables,
			K.PartAttrs,
			{ [PA.part] = part, [PA.name] = intern(name), [PA.kind] = STRING_KIND, [PA.value] = intern(value) }
		)
	end
	local function modelAttr(model: number, name: string, value: string)
		append(
			tables,
			K.ModelAttrs,
			{ [MA.model] = model, [MA.name] = intern(name), [MA.kind] = STRING_KIND, [MA.value] = intern(value) }
		)
	end

	local function partRun(part: number, runId: string, venueId: string)
		needRow(tables, K.Parts, part)
		needId(runId, "run id", `{K.Parts} row {part}`)
		needId(venueId, "venue id", `{K.Parts} row {part}`)
		append(tables, K.PartTags, { [PT.part] = part, [PT.tag] = intern(names.Tag.Fixture) })
		partAttr(part, names.Attr.Run, runId)
		partAttr(part, names.Attr.Venue, venueId)
	end

	local function modelRun(model: number, runId: string, venueId: string)
		needRow(tables, K.Models, model)
		needId(runId, "run id", `{K.Models} row {model}`)
		needId(venueId, "venue id", `{K.Models} row {model}`)
		append(tables, K.ModelTags, { [MT.model] = model, [MT.tag] = intern(names.Tag.Fixture) })
		modelAttr(model, names.Attr.Run, runId)
		modelAttr(model, names.Attr.Venue, venueId)
	end

	local function modelRig(model: number, venueId: string)
		needRow(tables, K.Models, model)
		needId(venueId, "venue id", `{K.Models} row {model}`)
		append(tables, K.ModelTags, { [MT.model] = model, [MT.tag] = intern(names.Tag.Rig) })
		modelAttr(model, names.Attr.Venue, venueId)
	end

	return table.freeze({ partRun = partRun, modelRun = modelRun, modelRig = modelRig })
end

function SeoulShow.of(kit: SeoulKit): Show
	local found = kit.VenueNames
	if found == nil then
		error("SeoulShow: the kit has no VenueNames (SeoulBuild.deps() resolves it), so nothing can be marked", 2)
	end
	local names: VenueNamesApi = found
	local run, rig = marks(names)
	return table.freeze({
		run = run,
		rig = rig,
		rows = function(tables: unknown): RowShow
			return rowMarks(names, writableSet(tables))
		end,
	})
end

return table.freeze(SeoulShow)
