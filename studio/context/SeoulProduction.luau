--!strict
-- The Seoul 2100 production section's constructor (brief 42, s3): SeoulBuild's module for the Production section
-- (SeoulNames.Modules.Production). Every part of the compounds, the rig and the fixtures is a row of
-- SeoulPlan.Production (written by studio/context/seoul_production.py), built by s1's shared row builder; this module
-- adds the show's marks, whose names are VenueNames' alone (d2's ruling), so the plan carries only data:
--   Production.Show = { Venue = <venue id>, Rig = <Models index of the show rig>,
--     Runs = { { Model = <Models index of a fixture run>, Run = <run id> }, ... } } (SeoulNames.Production.Show's
--     keys; Runs absent or empty means none; a run is always a model).
--   SeoulProduction.build(parent, plan, kit): SeoulBuild's constructor (SeoulParts.Constructor). It clones
--     plan.Production with the lists SeoulShow appends to (Strings, ModelTags, ModelAttrs), so SeoulPlan is never
--     written; marks the clone through SeoulShow.of(kit).rows: modelRig(Show.Rig, Show.Venue) and, for each run,
--     modelRun(Model, Run, Show.Venue); then SeoulRows.build(parent, clone, plan, kit), which checks every row first and
--     errors whole on a bad one. So the built rig model carries VenueNames.Tag.Rig and VenueNames.Attr.Venue, and each
--     run's model VenueNames.Tag.Fixture, VenueNames.Attr.Run and VenueNames.Attr.Venue. Then
--     SeoulProductionSound.build(parent, plan, kit.Kit) builds the stadium's music zone from Production.SoundPoints
--     (it warns and builds no music when one of its inputs is missing).
-- A missing input warns once, naming SeoulProduction and the reason, and the rest is built: no Production table builds
-- nothing; no Show, no venue id or a kit without VenueNames builds the rows with no marks; a Rig index that names no
-- Models row leaves the rig unmarked; a run whose Model names no Models row or whose Run is empty is left unmarked (one
-- warning listing them). Reads no Kit value itself; the requires are SeoulNames, SeoulParts (types), SeoulRowsRead
-- (types), SeoulRows, SeoulShow and SeoulProductionSound.
-- Test: python3 studio/gates/luau_bundle.py studio/context/tests/seoul_production.luau kit
--     studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau
--     studio/context/SeoulShow.luau studio/context/SeoulProduction.luau
-- ModuleScript at ServerStorage.DalbitContext.SeoulProduction. Mirror of studio/context/SeoulProduction.luau in the
-- project folder.
local SeoulNames = require("./SeoulNames")
local SeoulParts = require("./SeoulParts")
local SeoulProductionSound = require("./SeoulProductionSound")
local SeoulRows = require("./SeoulRows")
local SeoulRowsRead = require("./SeoulRowsRead")
local SeoulShow = require("./SeoulShow")

type SeoulPlan = SeoulParts.SeoulPlan
type SeoulKit = SeoulParts.SeoulKit
type Tables = SeoulRowsRead.Tables
type SoundPlan = SeoulProductionSound.PlanInput
type SoundKit = SeoulProductionSound.KitInput

-- a fixture run to mark: its Models index and run id
export type RunMark = { model: number, run: string }
-- the show's marks, checked against the set: the venue id, the rig's Models index (nil: unmarked) and the runs
export type ShowMarks = { venue: string, rig: number?, runs: { RunMark } }

type Dict = { [string]: unknown }

local K = SeoulNames.Rows.Key
local SHOW = SeoulNames.Production.Show
local SECTION = SeoulNames.Plan.Production
-- the lists SeoulShow's model marks append to, cloned so the plan's own stay as generated
local WRITTEN = table.freeze({ K.Strings, K.ModelTags, K.ModelAttrs })

local function dictOf(v: unknown): Dict?
	return if type(v) == "table" then v :: Dict else nil
end

local function listOf(v: unknown): { unknown }?
	return if type(v) == "table" then v :: { unknown } else nil
end

-- whether at is a 1-based index of a list count long
local function isIndex(at: unknown, count: number): boolean
	return type(at) == "number" and at == math.floor(at) and at >= 1 and at <= count
end

local function isId(v: unknown): boolean
	return type(v) == "string" and v ~= ""
end

local function readRuns(show: Dict, count: number): ({ RunMark }, { string })
	local runs: { RunMark } = {}
	local bad: { string } = {}
	local list = listOf(show[SHOW.Runs])
	if list == nil then
		if show[SHOW.Runs] ~= nil then
			table.insert(bad, `{SHOW.Runs} isn't a list`)
		end
		return runs, bad
	end
	for i, entry in ipairs(list) do
		local e = dictOf(entry)
		local model = if e ~= nil then e[SHOW.RunModel] else nil
		local run = if e ~= nil then e[SHOW.RunId] else nil
		if isIndex(model, count) and isId(run) then
			table.insert(runs, { model = model :: number, run = run :: string })
		else
			table.insert(bad, `{SHOW.Runs}[{i}] ({SHOW.RunModel} {tostring(model)}, {SHOW.RunId} {tostring(run)})`)
		end
	end
	return runs, bad
end

-- The show's marks from the Production table, each checked against its Models count; nil when nothing can be marked.
-- Warns once per missing input.
local function readShow(production: Dict): ShowMarks?
	local show = dictOf(production[SHOW.Key])
	if show == nil then
		warn(`SeoulProduction: {SECTION} has no {SHOW.Key} table, so the rig and its runs aren't marked`)
		return nil
	end
	local venue = show[SHOW.Venue]
	if not isId(venue) then
		warn(`SeoulProduction: {SHOW.Key} has no {SHOW.Venue} id, so the rig and its runs aren't marked`)
		return nil
	end
	local models = listOf(production[K.Models])
	local count = if models ~= nil then #models else 0
	local rigAt = show[SHOW.Rig]
	local rig: number? = nil
	if isIndex(rigAt, count) then
		rig = rigAt :: number
	else
		warn(
			`SeoulProduction: {SHOW.Key}.{SHOW.Rig} {tostring(rigAt)} names no {K.Models} row ({count} rows), so the rig isn't marked`
		)
	end
	local runs, bad = readRuns(show, count)
	if #bad > 0 then
		warn(
			`SeoulProduction: {#bad} run(s) left unmarked, naming no {K.Models} row or no id: {table.concat(bad, "; ")}`
		)
	end
	return { venue = venue :: string, rig = rig, runs = runs }
end

-- the Production table with the lists SeoulShow appends to cloned, so marking it writes nothing in SeoulPlan
local function writable(production: Dict): Dict
	local out = table.clone(production)
	for _, key in WRITTEN do
		local list = listOf(out[key])
		if list ~= nil then
			out[key] = table.clone(list)
		end
	end
	return out
end

local function mark(tables: Dict, marks: ShowMarks, kit: SeoulKit)
	local rows = SeoulShow.of(kit).rows((tables :: unknown) :: Tables)
	if marks.rig ~= nil then
		rows.modelRig(marks.rig, marks.venue)
	end
	for _, r in marks.runs do
		rows.modelRun(r.model, r.run, marks.venue)
	end
end

local function build(parent: Model, plan: SeoulPlan, kit: SeoulKit)
	local production = dictOf(plan.Production :: unknown)
	if production == nil then
		warn(`SeoulProduction: SeoulPlan has no {SECTION} table, so nothing is built`)
		return
	end
	local tables: Dict = production
	local marks = readShow(production)
	if marks ~= nil and kit.VenueNames == nil then
		warn("SeoulProduction: the kit has no VenueNames, so the rig and its runs aren't marked")
	elseif marks ~= nil then
		tables = writable(production)
		mark(tables, marks, kit)
	end
	SeoulRows.build(parent, tables, plan, kit)
	-- SeoulProductionSound reads narrow views (PlanInput, KitInput) of the generated plan and the untyped Kit, which the
	-- checker can't relate to their whole types; it checks that each field it reads is there before building
	SeoulProductionSound.build(parent, (plan :: unknown) :: SoundPlan, (kit.Kit :: unknown) :: SoundKit)
end

local SeoulProduction: SeoulParts.SectionModule = table.freeze({ build = build })

return SeoulProduction
