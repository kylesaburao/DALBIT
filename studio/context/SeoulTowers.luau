--!strict
-- Seoul 2100's three towers (brief 42, s4): the Towers section's constructor. It reads SeoulPlan.Towers (written by
-- studio/context/seoul_towers.py and its modules), derives every tower's facade from the compact Facade table
-- (SeoulTowersFacade, the pure rule), tags the Tower white show lines, and hands the whole row set to s1's shared row
-- builder in one call.
--   SeoulTowers.build(parent, plan, kit): SeoulBuild's constructor (SeoulParts.Constructor): buildWith with deps().
--   SeoulTowers.buildWith(parent, plan, kit, deps): read(plan.Towers), SeoulTowersFacade.facadeRows(facade),
--     merge(...), then deps.rows(parent, tables, plan, kit) (SeoulRows.build) once with the merged set.
--   SeoulTowers.deps() -> Deps: the runtime's row builder (the sibling SeoulRows module's build; an error when it is
--     missing, since nothing of the towers exists without it) and the show venues' names (ReplicatedStorage
--     .DalbitClub.VenueNames; a warning when it is missing, and the lines then build untagged).
--   SeoulTowers.read(section) -> Section: the section table checked and typed: its encoded row lists and Strings
--     (docs/detail-notes/seoul/rows.md "Encoding"; each row list a list of number lists), the Facade with each
--     tower's Meta group (its Models row's SemanticGroup attribute, from ModelAttrs), and the frame's show lines
--     (ShowLines, {part, run, sample} records) and venue id (ShowVenue). It errors, naming SeoulTowers and the field,
--     on a value of the wrong type.
--   SeoulTowers.merge(section, rows, show) -> Tables: the section's encoded set with the facade rows appended (their
--     model, meta and part indices offset past the section's own, their strings added to Strings: chunk models stream
--     Persistent, as the tower's model) and, for each show line, the part's VenueNames.Tag.Fixture tag and
--     its VenueNames.Attr.Run (the run id), VenueNames.Attr.Venue (ShowVenue), SeoulNames.Attr.ShowDomain (the run
--     id) and SeoulNames.Attr.ShowSample attributes as PartTags and PartAttrs rows, which the row builder sets as it
--     builds the parts. With show lines but no names or no venue it warns and the lines build untagged.
--   SeoulTowers.facadeRows: SeoulTowersFacade.facadeRows. SeoulTowers.Names: the section keys and the modules it finds.
-- Types: Row, Tables, ShowLine, Section, RowBuilder, ShowNames, Deps.
-- Test: python3 studio/context/tests/seoul_towers_build.py (seoul_towers_build.luau on seoul_mock).
-- ModuleScript at ServerStorage.DalbitContext.SeoulTowers. Mirror of studio/context/SeoulTowers.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SeoulNames = require("./SeoulNames")
local SeoulParts = require("./SeoulParts")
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
-- the show venues' names, from their fixed path (a type only, never run here)
type VenueNames = typeof(require(ReplicatedStorage.DalbitClub.VenueNames))

local R = SeoulNames.Rows
local KEY = R.Key
local COL = R.Columns

local NAMES = table.freeze({
	-- the section's keys besides the row keys (seoul_towers.py's Facade, the frame module's ShowLines and ShowVenue)
	Facade = "Facade",
	ShowLines = "ShowLines",
	ShowVenue = "ShowVenue",
	-- s1's shared row builder, a sibling ModuleScript; the folder and module of the show venues' names
	RowsModule = "SeoulRows",
	ClubFolder = "DalbitClub",
	VenueModule = "VenueNames",
})

export type ShowLine = { part: number, run: string, sample: number }
export type Row = { number }
export type Tables = { [string]: { Row } | { string } }
export type Section = {
	facade: Facade,
	lists: { [string]: { Row } },
	strings: { string },
	showLines: { ShowLine }?,
	venue: string?,
}
export type RowBuilder = (sectionModel: Model, tables: Tables, plan: SeoulPlan, kit: SeoulKit) -> ...unknown
export type ShowNames = VenueNames
export type Deps = { rows: RowBuilder, show: ShowNames? }
type RowsModule = { build: RowBuilder }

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

-- a model's string attribute from ModelAttrs, or nil
local function modelAttr(lists: { [string]: { Row } }, strings: { string }, model: number, name: string): string?
	local attrs = lists[KEY.ModelAttrs]
	if attrs == nil then
		return nil
	end
	local C = COL.ModelAttrs
	for _, r in attrs do
		if r[C.model] == model and strings[r[C.name]] == name and r[C.kind] == R.AttrKind.String then
			return strings[r[C.value]]
		end
	end
	return nil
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

local function readFacade(raw: { [unknown]: unknown }, lists: { [string]: { Row } }, strings: { string }): Facade
	local f = asTable(raw[NAMES.Facade], NAMES.Facade)
	asTable(f.detail, NAMES.Facade .. ".detail")
	local towers: { FacadeTower } = {}
	for i, t in asTable(f.towers, NAMES.Facade .. ".towers") do
		local tower = asTable(t, `{NAMES.Facade}.towers[{i}]`) :: RawTower
		checkTower(tower, `{NAMES.Facade}.towers[{i}]`)
		local group = modelAttr(lists, strings, tower.model, SeoulNames.Attr.SemanticGroup)
		if group == nil then
			fail(`{NAMES.Facade}.towers[{i}]`, `names model {tower.model}, which has no SemanticGroup attribute`)
		else
			local full = table.clone(tower) :: FacadeTower
			full.group = group
			table.insert(towers, full)
		end
	end
	return { detail = f.detail :: Detail, towers = towers }
end

function SeoulTowers.read(section: unknown): Section
	local raw = asTable(section, "")
	local lists, strings = readRows(raw)
	local lines = raw[NAMES.ShowLines]
	local venue = raw[NAMES.ShowVenue]
	if venue ~= nil and type(venue) ~= "string" then
		fail(NAMES.ShowVenue, "is not a string")
	end
	return {
		facade = readFacade(raw, lists, strings),
		lists = lists,
		strings = strings,
		showLines = if lines ~= nil then asTable(lines, NAMES.ShowLines) :: { ShowLine } else nil,
		venue = venue :: string?,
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

-- each show line's part: the Fixture tag, Run and ShowDomain (its run id), Venue and ShowSample
local function appendShow(e: Enc, lines: { ShowLine }, venue: string, show: ShowNames)
	local C, S, A = COL.PartTags, R.AttrKind.String, SeoulNames.Attr
	for _, l in lines do
		local tag = blank(C)
		tag[C.part], tag[C.tag] = l.part, intern(e, show.Tag.Fixture)
		append(e, KEY.PartTags, tag)
		local run = intern(e, l.run)
		partAttr(e, l.part, show.Attr.Run, S, run)
		partAttr(e, l.part, show.Attr.Venue, S, intern(e, venue))
		partAttr(e, l.part, A.ShowDomain, S, run)
		partAttr(e, l.part, A.ShowSample, R.AttrKind.Number, l.sample)
	end
end

function SeoulTowers.merge(section: Section, rows: FacadeRows, show: ShowNames?): Tables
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
	local lines, venue = section.showLines, section.venue
	if lines ~= nil and #lines > 0 then
		if show == nil or venue == nil then
			warn(`SeoulTowers: {#lines} show lines build untagged: no VenueNames or no {NAMES.ShowVenue}`)
		else
			appendShow(e, lines, venue, show)
		end
	end
	local out: Tables = table.clone(e.lists)
	out[KEY.Strings] = e.strings
	return out
end

-- ---------------------------------------------------------------------------------------------------- building
function SeoulTowers.deps(): Deps
	local here = script.Parent
	assert(here ~= nil, "SeoulTowers: the module has no parent folder")
	local rows = here:FindFirstChild(NAMES.RowsModule)
	if rows == nil or not rows:IsA("ModuleScript") then
		error(`SeoulTowers: no {NAMES.RowsModule} ModuleScript beside it, so the towers can't build`)
	end
	local club = ReplicatedStorage:FindFirstChild(NAMES.ClubFolder)
	local venue = if club ~= nil then club:FindFirstChild(NAMES.VenueModule) else nil
	local show: ShowNames? = nil
	if venue ~= nil and venue:IsA("ModuleScript") then
		show = require(venue) :: ShowNames
	else
		warn(`SeoulTowers: no {NAMES.ClubFolder}.{NAMES.VenueModule}, so the towers' show lines build untagged`)
	end
	return { rows = (require(rows) :: RowsModule).build, show = show }
end

function SeoulTowers.buildWith(parent: Model, plan: SeoulPlan, kit: SeoulKit, deps: Deps)
	local raw: unknown = plan.Towers
	local section = SeoulTowers.read(raw)
	local rows = SeoulTowersFacade.facadeRows(section.facade)
	deps.rows(parent, SeoulTowers.merge(section, rows, deps.show), plan, kit)
end

function SeoulTowers.build(parent: Model, plan: SeoulPlan, kit: SeoulKit)
	SeoulTowers.buildWith(parent, plan, kit, SeoulTowers.deps())
end

SeoulTowers.facadeRows = SeoulTowersFacade.facadeRows
SeoulTowers.Names = NAMES

return table.freeze(SeoulTowers)
