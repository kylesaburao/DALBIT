--!strict
-- Seoul 2100's three towers (brief 42, s4): the Towers section's constructor. It reads SeoulPlan.Towers (written by
-- studio/context/seoul_towers.py and its modules), derives every tower's facade from the compact Facade table
-- (SeoulTowersFacade, the pure rule), marks the Tower white show lines and runs, and hands the whole row set to s1's
-- shared row builder in one call.
--   SeoulTowers.build(parent, plan, kit): SeoulBuild's constructor (SeoulParts.Constructor): SeoulRows.build(parent,
--     tables(plan, kit), plan, kit), once with the whole set.
--   SeoulTowers.tables(plan, kit) -> Tables: read(plan.Towers), SeoulTowersFacade.facadeRows(facade), merge, then the
--     show marked through SeoulShow's row form with kit.VenueNames' names: each archive frame's show line's part a
--     fixture run (partRun: the line's run id, the section's ShowVenue), and each run model in Show.Runs (the design
--     towers' lines, seoul_towers_lines', and the stadium wall's base ring lines, seoul_stadium_wall_line_runs') a
--     fixture run (modelRun: its Run, Show.Venue). Without kit.VenueNames it warns
--     once and nothing is marked; show lines without a ShowVenue warn once and build unmarked (their show data and the
--     runs' PartAttrs still set).
--   SeoulTowers.read(section) -> Section: the section table checked and typed: its encoded row lists and Strings
--     (docs/detail-notes/seoul/rows.md "Encoding"; each row list a list of number lists), the Facade (its detail's
--     group, limits and counts checked), the frame's show lines (ShowLines, {part, run, sample} records) and venue id
--     (ShowVenue), and the lines' Show = {Venue, Runs = {{Model, Run}}} (each Model a Models index of the section,
--     each Run a non-empty run id; NAMES' keys). It errors, naming SeoulTowers and the field, on a value of the wrong
--     type or a run model that names no Models row.
--   SeoulTowers.merge(section, rows) -> Tables: a new encoded set (the plan's tables are never written): the
--     section's rows with the facade rows appended (their model, meta and part indices offset past the section's own,
--     their strings added to Strings; chunk models stream Persistent, as the tower's model) and each show line's
--     part's show data (SeoulNames.Attr.ShowDomain, the run id, and ShowSample) as PartAttrs rows.
--   SeoulTowers.facadeRows: SeoulTowersFacade.facadeRows. SeoulTowers.Names: the section's keys this module reads.
-- Types: Row, Tables, ShowLine, RunMark, ShowRuns, Section.
-- Test: python3 studio/context/tests/seoul_towers_build.py (seoul_towers_build.luau on seoul_mock).
-- ModuleScript at ServerStorage.DalbitContext.SeoulTowers. Mirror of studio/context/SeoulTowers.luau in the project
-- folder.
local SeoulNames = require("./SeoulNames")
local SeoulParts = require("./SeoulParts")
local SeoulRows = require("./SeoulRows")
local SeoulShow = require("./SeoulShow")
local SeoulTowersFacade = require("./SeoulTowersFacade")

type SeoulPlan = SeoulParts.SeoulPlan
type SeoulKit = SeoulParts.SeoulKit
type Facade = SeoulTowersFacade.Facade
type Detail = SeoulTowersFacade.Detail
type Ring = SeoulTowersFacade.Ring
type RawTower = SeoulTowersFacade.RawTower
type FacadeTower = SeoulTowersFacade.FacadeTower
type FacadeRows = SeoulTowersFacade.FacadeRows
type MetaRec = SeoulTowersFacade.MetaRec
type ModelRec = SeoulTowersFacade.ModelRec
type PartRec = SeoulTowersFacade.PartRec
type NameRec = SeoulTowersFacade.NameRec

local R = SeoulNames.Rows
local KEY = R.Key
local COL = R.Columns

local NAMES = table.freeze({
	-- the section's keys besides the row keys (seoul_towers.py's Facade, the frame module's ShowLines and ShowVenue,
	-- the lines module's Show and its fields)
	Facade = "Facade",
	ShowLines = "ShowLines",
	ShowVenue = "ShowVenue",
	Show = "Show",
	Venue = "Venue",
	Runs = "Runs",
	RunModel = "Model",
	RunId = "Run",
})

export type ShowLine = { part: number, run: string, sample: number }
-- a lit run's model (its Models index in the section) and run id
export type RunMark = { model: number, run: string }
export type ShowRuns = { venue: string, runs: { RunMark } }
export type Row = { number }
export type Tables = { [string]: { Row } | { string } }
export type Section = {
	facade: Facade,
	lists: { [string]: { Row } },
	strings: { string },
	showLines: { ShowLine }?,
	venue: string?,
	show: ShowRuns?,
}

local SeoulTowers = {}

-- ---------------------------------------------------------------------------------------------------- reading
local function fail(what: string, why: string): never
	error(`SeoulTowers: SeoulPlan.Towers {what} {why}`)
end

local function asTable(v: unknown, what: string): { [unknown]: unknown }
	if type(v) ~= "table" then
		fail(what, "is not a table")
	end
	return v :: { [unknown]: unknown }
end

local function isNumber(v: unknown): boolean
	return type(v) == "number" and v == v
end

-- the encoded row lists (each a list of number lists) and Strings; the other keys are this module's own
local function readRows(raw: { [unknown]: unknown }): ({ [string]: { Row } }, { string })
	local lists: { [string]: { Row } } = {}
	for _, name in KEY do
		local key = tostring(name)
		local v = raw[key]
		if v ~= nil and key ~= KEY.Strings then
			for i, row in asTable(v, key) do
				for _, cell in asTable(row, `{key}[{i}]`) do
					if not isNumber(cell) then
						fail(`{key}[{i}]`, "holds a cell that isn't a number")
					end
				end
			end
			lists[key] = table.clone(v :: { Row })
		end
	end
	local strings = raw[KEY.Strings]
	for i, s in asTable(strings, KEY.Strings) do
		if type(s) ~= "string" then
			fail(`{KEY.Strings}[{i}]`, "is not a string")
		end
	end
	return lists, table.clone(strings :: { string })
end

local function checkTower(t: RawTower, what: string)
	for _, v in { t.sides, t.floorStep, t.lobbyTop, t.top, t.seed, t.model } do
		if not isNumber(v) then
			fail(what, "has a measure that isn't a number")
		end
	end
	asTable(t.clearBands, what .. ".clearBands")
	local last = -math.huge
	for i, ring in asTable(t.rings, what .. ".rings") do
		local r = ring :: Ring
		if not isNumber(r.z) or r.z <= last or #asTable(r.v, `{what}.rings[{i}].v`) ~= 2 * t.sides then
			fail(`{what}.rings[{i}]`, `isn't a level ring of {t.sides} vertices above the last`)
		end
		last = r.z
	end
end

-- the detail's values the code reads besides the finishes and sizes: the Meta group and the geometry's limits
local function checkDetail(d: Detail)
	if type(d.group) ~= "string" then
		fail(NAMES.Facade .. ".detail.group", "is not a string")
	end
	for _, v in { d.minLeg, d.unitEps, d.bayTie, d.chunkCap, d.people } do
		if not isNumber(v) then
			fail(NAMES.Facade .. ".detail", "has a limit or count that isn't a number")
		end
	end
	if d.minLeg <= 0 or d.unitEps <= 0 or d.bayTie <= 0 then
		warn(
			`SeoulTowers: SeoulPlan.Towers {NAMES.Facade}.detail has a limit at 0 (minLeg {d.minLeg}, unitEps `
				.. `{d.unitEps}, bayTie {d.bayTie}): degenerate parts and the people's bays may differ from the rule's`
		)
	end
end

local function readFacade(raw: { [unknown]: unknown }): Facade
	local f = asTable(raw[NAMES.Facade], NAMES.Facade)
	local detail = asTable(f.detail, NAMES.Facade .. ".detail") :: Detail
	checkDetail(detail)
	local towers: { FacadeTower } = {}
	for i, t in asTable(f.towers, NAMES.Facade .. ".towers") do
		local tower = asTable(t, `{NAMES.Facade}.towers[{i}]`) :: RawTower
		checkTower(tower, `{NAMES.Facade}.towers[{i}]`)
		table.insert(towers, tower)
	end
	return { detail = detail, towers = towers }
end

local function isId(v: unknown): boolean
	return type(v) == "string" and v ~= ""
end

-- the lines' Show: its venue and each run's model (a Models index of the section's own rows) and run id
local function readShow(raw: { [unknown]: unknown }, models: number): ShowRuns?
	local found = raw[NAMES.Show]
	if found == nil then
		return nil
	end
	local show = asTable(found, NAMES.Show)
	local venue = show[NAMES.Venue]
	if not isId(venue) then
		fail(`{NAMES.Show}.{NAMES.Venue}`, "is not a venue id")
	end
	local runs: { RunMark } = {}
	for i, r in asTable(show[NAMES.Runs], `{NAMES.Show}.{NAMES.Runs}`) do
		local what = `{NAMES.Show}.{NAMES.Runs}[{i}]`
		local row = asTable(r, what)
		local model, run = row[NAMES.RunModel], row[NAMES.RunId]
		if type(model) ~= "number" or model ~= math.floor(model) or model < 1 or model > models then
			fail(what, `has a {NAMES.RunModel} that names no Models row (of {models})`)
		end
		if not isId(run) then
			fail(what, `has a {NAMES.RunId} that isn't a run id`)
		end
		table.insert(runs, { model = model :: number, run = run :: string })
	end
	return { venue = venue :: string, runs = runs }
end

function SeoulTowers.read(section: unknown): Section
	local raw = asTable(section, "")
	local lists, strings = readRows(raw)
	local models = lists[KEY.Models]
	local lines = raw[NAMES.ShowLines]
	local venue = raw[NAMES.ShowVenue]
	if venue ~= nil and type(venue) ~= "string" then
		fail(NAMES.ShowVenue, "is not a string")
	end
	return {
		facade = readFacade(raw),
		lists = lists,
		strings = strings,
		showLines = if lines ~= nil then asTable(lines, NAMES.ShowLines) :: { ShowLine } else nil,
		venue = venue :: string?,
		show = readShow(raw, if models ~= nil then #models else 0),
	}
end

-- ---------------------------------------------------------------------------------------------------- encoding
type Enc = { lists: { [string]: { Row } }, strings: { string }, index: { [string]: number } }

local function intern(e: Enc, s: string): number
	local i = e.index[s]
	if i == nil then
		table.insert(e.strings, s)
		i = #e.strings
		e.index[s] = i
	end
	return i
end

-- a zeroed row of a key's width (its Columns' largest position)
local function blank(cols: { [string]: number }): Row
	local n = 0
	for _, i in cols do
		n = math.max(n, i)
	end
	return table.create(n, 0)
end

local function append(e: Enc, key: string, row: Row): number
	local list = e.lists[key]
	if list == nil then
		list = {}
		e.lists[key] = list
	end
	table.insert(list, row)
	return #list
end

local function count(e: Enc, key: string): number
	local list = e.lists[key]
	return if list ~= nil then #list else 0
end

local function appendMetas(e: Enc, metas: { MetaRec })
	local C = COL.Meta
	for _, m in metas do
		local row = blank(C)
		row[C.sourceId], row[C.group] = intern(e, m.sourceId), intern(e, m.group)
		row[C.component], row[C.placement] = intern(e, m.component), intern(e, m.placement)
		append(e, KEY.Meta, row)
	end
end

local function appendModels(e: Enc, models: { ModelRec })
	local C = COL.Models
	for _, m in models do
		local row = blank(C)
		row[C.name], row[C.parent] = intern(e, m.name), m.parent
		row[C.stream], row[C.pivotAttr] = intern(e, R.Stream.Persistent), R.NoString
		append(e, KEY.Models, row)
	end
end

local function appendParts(e: Enc, parts: { PartRec }, metaBase: number, modelBase: number)
	local C = COL.Parts
	for _, p in parts do
		local g, row = p.geo, blank(C)
		row[C.shape], row[C.finish] = intern(e, p.shape), intern(e, p.finish)
		row[C.cx], row[C.cy], row[C.cz] = g.cx, g.cy, g.cz
		row[C.sx], row[C.sy], row[C.sz] = g.sx, g.sy, g.sz
		row[C.yaw], row[C.pitch], row[C.roll] = g.yaw, g.pitch, g.roll
		row[C.meta], row[C.model] = metaBase + p.meta, modelBase + p.model
		row[C.flags] = if p.flags ~= "" then intern(e, p.flags) else R.NoString
		append(e, KEY.Parts, row)
	end
end

local function appendNames(e: Enc, names: { NameRec }, partBase: number)
	local C = COL.PartNames
	for _, n in names do
		local row = blank(C)
		row[C.part], row[C.name] = partBase + n.part, intern(e, n.name)
		append(e, KEY.PartNames, row)
	end
end

local function partAttr(e: Enc, part: number, name: string, kind: number, value: number)
	local C = COL.PartAttrs
	local row = blank(C)
	row[C.part], row[C.name], row[C.kind], row[C.value] = part, intern(e, name), kind, value
	append(e, KEY.PartAttrs, row)
end

-- each show line's part: its show data, SeoulNames.Attr.ShowDomain (the run id) and ShowSample
local function appendShowData(e: Enc, lines: { ShowLine })
	local A = SeoulNames.Attr
	for _, l in lines do
		partAttr(e, l.part, A.ShowDomain, R.AttrKind.String, intern(e, l.run))
		partAttr(e, l.part, A.ShowSample, R.AttrKind.Number, l.sample)
	end
end

function SeoulTowers.merge(section: Section, rows: FacadeRows): Tables
	local e: Enc = { lists = {}, strings = table.clone(section.strings), index = {} }
	for key, list in section.lists do
		e.lists[key] = table.clone(list)
	end
	for i, s in e.strings do
		if e.index[s] == nil then
			e.index[s] = i
		end
	end
	local metaBase, modelBase, partBase = count(e, KEY.Meta), count(e, KEY.Models), count(e, KEY.Parts)
	appendMetas(e, rows.metas)
	appendModels(e, rows.models)
	appendParts(e, rows.parts, metaBase, modelBase)
	appendNames(e, rows.names, partBase)
	local lines = section.showLines
	if lines ~= nil then
		appendShowData(e, lines)
	end
	local out: Tables = table.clone(e.lists)
	out[KEY.Strings] = e.strings
	return out
end

-- each show line's part and each run's model marked a fixture run of its venue (SeoulShow's row form, on the merged
-- set)
local function markShow(tables: Tables, section: Section, kit: SeoulKit)
	local lines, venue, show = section.showLines, section.venue, section.show
	local lineCount = if lines ~= nil then #lines else 0
	local runCount = if show ~= nil then #show.runs else 0
	if lineCount + runCount == 0 then
		return
	end
	if kit.VenueNames == nil then
		warn(`SeoulTowers: {lineCount} show lines and {runCount} runs build unmarked: no kit.VenueNames`)
		return
	end
	local marks = SeoulShow.of(kit).rows(tables)
	if lines ~= nil and lineCount > 0 then
		if venue == nil then
			warn(`SeoulTowers: {lineCount} show lines build unmarked: no {NAMES.ShowVenue}`)
		else
			for _, l in lines do
				marks.partRun(l.part, l.run, venue)
			end
		end
	end
	if show ~= nil then
		for _, r in show.runs do
			marks.modelRun(r.model, r.run, show.venue)
		end
	end
end

-- ---------------------------------------------------------------------------------------------------- building
function SeoulTowers.tables(plan: SeoulPlan, kit: SeoulKit): Tables
	local raw: unknown = plan.Towers
	local section = SeoulTowers.read(raw)
	local tables = SeoulTowers.merge(section, SeoulTowersFacade.facadeRows(section.facade))
	markShow(tables, section, kit)
	return tables
end

function SeoulTowers.build(parent: Model, plan: SeoulPlan, kit: SeoulKit)
	SeoulRows.build(parent, SeoulTowers.tables(plan, kit), plan, kit)
end

SeoulTowers.facadeRows = SeoulTowersFacade.facadeRows
SeoulTowers.Names = NAMES

return table.freeze(SeoulTowers)
