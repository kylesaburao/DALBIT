--!strict
-- The Seoul 2100 part rows' reader (brief 42): SeoulRows' first pass, which reads a section's table set
-- (docs/detail-notes/seoul/rows.md) into typed records and checks every row before anything is built, so a bad set
-- errors whole and never half-builds. The names are SeoulNames.Rows. No instance is made here.
--   SeoulRowsRead.read(tables, kit) -> Set: every row key of tables (a { [key]: { row } } table, each row a flat list
--     in its key's column order; other keys are left alone) read into the Set's lists, with the swatches its finish
--     keys name and the Enum.NormalId of each face it names. It errors, naming SeoulRows, the key and the row, on: a
--     cell of the wrong type; a non-finite number; a size or width that isn't positive; an index that names no row
--     (1-based; 0 for none only in Parts' meta and model and Models' parent, which must name an earlier row); an
--     unknown shape, stream, flag (or a repeated one), emitter kind or sign style; a finish key that names no swatch
--     (P:<Kit.Palette entry>, F:<Context.Finish entry>, K:<Kit table>.<entry>, Kit[table].Finish[entry]); a light
--     class that isn't spot, surface, point or kit:<Kit.Light kind>, or a point light with a face; a face that isn't
--     an Enum.NormalId name; a wedge flagged a Seat; a beam whose att0 or att1 isn't on its part0 or part1; a sign
--     font that is neither a Kit.Display font family (LabelFont) nor an Enum.Font, or a face too short for its
--     style's margins; an interior entry that isn't Kit.Atmosphere.Interiors'; a tablet seat that isn't flagged a
--     Seat; a gate whose sound isn't a Kit.Sound.Doors kind, or any gate when the kit has no Walls.
--   SeoulRowsRead.sizeOf(part) -> Vector3: a Parts row's Size: (sx, sz, sy), a cyl's (sx, d, d) with d = min(sy, sz),
--     a ball's (sx, sx, sx).
--   SeoulRowsRead.faceSize(size, face) -> (width, height): a face's size in studs.
--   SeoulRowsRead.signLine(kit, style, height) -> number: a sign's line height on a face `height` high: "plate", the
--     house sign's, (height - 2 SIGN_MARGIN) / SIGN_LEADING; "exit", Circulation's exit sign's, EXIT_SIGN_TEXT /
--     EXIT_SIGN_H of the height.
--   SeoulRowsRead.hasFlag(flags, flag) -> boolean; SeoulRowsRead.fail(where, why) errors as the reader does.
-- Types: Tables, AttrValue, Set and one record per row kind (ModelRow, PartRow, MetaRow, NameRow, TagRow, AttrRow,
-- LightRow, AttachmentRow, BeamRow, GateRow, EmitterRow, SignRow, InteriorRow, TabletPlaceRow, TabletSeatRow).
-- ModuleScript at ServerStorage.DalbitContext.SeoulRowsRead. Mirror of studio/context/SeoulRowsRead.luau in the
-- project folder.
local SeoulNames = require("./SeoulNames")
local SeoulParts = require("./SeoulParts")

type SeoulKit = SeoulParts.SeoulKit
type Swatch = SeoulParts.Swatch

-- a table set: each row key a list of rows, each row a flat list in that key's column order (SeoulNames.Rows.Columns)
export type Tables = { [string]: { { unknown } } }
export type AttrValue = string | number | boolean

export type ModelRow = {
	name: string,
	parent: number,
	stream: string,
	attrs: { [string]: AttrValue },
	tags: { string },
	pivotAttr: string,
	pivot: { number },
}
export type PartRow = {
	shape: string,
	cx: number,
	cy: number,
	cz: number,
	sx: number,
	sy: number,
	sz: number,
	yaw: number,
	pitch: number,
	roll: number,
	finish: string,
	meta: number,
	flags: string,
	model: number,
}
export type MetaRow = { sourceId: string, group: string, component: string, placement: string }
export type NameRow = { part: number, name: string }
export type TagRow = { part: number, tag: string }
export type AttrRow = { part: number, name: string, value: AttrValue }
export type LightRow = {
	part: number,
	class: string,
	face: string,
	range: number,
	angle: number,
	brightness: number,
	colour: string,
	shadows: boolean,
	enabled: boolean,
}
export type AttachmentRow = { part: number, name: string, ox: number, oy: number, oz: number }
export type BeamRow = {
	part0: number,
	att0: number,
	part1: number,
	att1: number,
	width0: number,
	width1: number,
	emission: number,
	segments: number,
	faceCamera: boolean,
	enabled: boolean,
	colour: string,
}
export type GateRow = {
	model: number,
	hx: number,
	hy: number,
	hz: number,
	width: number,
	cx: number,
	cy: number,
	openYaw: number,
	carrier: number,
	sound: string,
}
export type EmitterRow = { part: number, kind: string, enabled: boolean }
export type SignRow = { part: number, face: string, text: string, font: string, colour: string, style: string }
export type InteriorRow = { part: number, entry: string }
export type TabletPlaceRow = { part: number, place: string, key: string, name: string, tablet: boolean }
export type TabletSeatRow = { list: number, seat: number, name: string }

-- every row of a table set, read and checked, with the swatches and faces it names
export type Set = {
	models: { ModelRow },
	parts: { PartRow },
	meta: { MetaRow },
	names: { NameRow },
	tags: { TagRow },
	attrs: { AttrRow },
	lights: { LightRow },
	attachments: { AttachmentRow },
	beams: { BeamRow },
	gates: { GateRow },
	emitters: { EmitterRow },
	signs: { SignRow },
	interiors: { InteriorRow },
	tabletPlaces: { TabletPlaceRow },
	tabletSeats: { TabletSeatRow },
	swatches: { [string]: Swatch },
	faces: { [string]: Enum.NormalId },
}

-- one row being read: its cells, its key and where it is (for the errors)
type Cell = { row: { unknown }, key: string, where: string }

-- the module the errors name: the builder, whose first pass this is
local MODULE = "SeoulRows"
local R = SeoulNames.Rows
local K, C, S, F, L = R.Key, R.Columns, R.Shape, R.Flag, R.Light

local SeoulRowsRead = {}

function SeoulRowsRead.fail(where: string, why: string): never
	error(`{MODULE}: {where}: {why}`, 0)
end
local fail = SeoulRowsRead.fail

function SeoulRowsRead.hasFlag(flags: string, flag: string): boolean
	return string.find(flags, flag, 1, true) ~= nil
end
local hasFlag = SeoulRowsRead.hasFlag

-- ---------------------------------------------------------------- cells
-- the name of key's column at pos, for an error
local function columnName(key: string, pos: number): string
	local cols = (C :: unknown) :: { [string]: { [string]: number } }
	for name, p in cols[key] do
		if p == pos then
			return name
		end
	end
	return `column {pos}`
end

local function finite(v: unknown): boolean
	return type(v) == "number" and v == v and math.abs(v) ~= math.huge
end

local function num(c: Cell, pos: number): number
	local v = c.row[pos]
	if type(v) == "number" and finite(v) then
		return v
	end
	return fail(c.where, `{columnName(c.key, pos)} must be a finite number, got {tostring(v)}`)
end

local function positive(c: Cell, pos: number): number
	local v = num(c, pos)
	if v > 0 then
		return v
	end
	return fail(c.where, `{columnName(c.key, pos)} must be positive, got {v}`)
end

local function str(c: Cell, pos: number, allowEmpty: boolean): string
	local v = c.row[pos]
	if type(v) == "string" and (allowEmpty or v ~= "") then
		return v
	end
	return fail(c.where, `{columnName(c.key, pos)} must be a{if allowEmpty then "" else " non-empty"} string`)
end

local function bool(c: Cell, pos: number): boolean
	local v = c.row[pos]
	if type(v) == "boolean" then
		return v
	end
	return fail(c.where, `{columnName(c.key, pos)} must be a boolean, got {tostring(v)}`)
end

-- an index into a list of `count` rows: 1..count, or 0..count when `none` allows 0
local function index(c: Cell, pos: number, count: number, none: boolean): number
	local v = num(c, pos)
	local lo = if none then 0 else 1
	if v == math.floor(v) and v >= lo and v <= count then
		return v
	end
	return fail(c.where, `{columnName(c.key, pos)} {v} isn't an index ({lo}..{count})`)
end

local function listAt(c: Cell, pos: number): { unknown }
	local v = c.row[pos]
	if type(v) == "table" then
		return v :: { unknown }
	end
	return fail(c.where, `{columnName(c.key, pos)} must be a list`)
end

local function mapAt(c: Cell, pos: number): { [unknown]: unknown }
	local v = c.row[pos]
	if type(v) == "table" then
		return v :: { [unknown]: unknown }
	end
	return fail(c.where, `{columnName(c.key, pos)} must be a map`)
end

local function attrValue(c: Cell, v: unknown, what: string): AttrValue
	if type(v) == "string" or type(v) == "boolean" then
		return v
	elseif type(v) == "number" and finite(v) then
		return v
	end
	return fail(c.where, `{what} must be a string, finite number or boolean, got {tostring(v)}`)
end

local function oneOf(c: Cell, pos: number, choices: { [string]: string }): string
	local v = str(c, pos, false)
	for _, choice in choices do
		if v == choice then
			return v
		end
	end
	return fail(c.where, `{columnName(c.key, pos)} {v} isn't one of the row's choices`)
end

local function flagsOf(c: Cell, pos: number): string
	local flags = str(c, pos, true)
	for i = 1, #flags do
		local letter = string.sub(flags, i, i)
		local known = false
		for _, f in F do
			known = known or f == letter
		end
		if not known or string.find(flags, letter, i + 1, true) ~= nil then
			fail(c.where, `flags {flags}: {letter} is unknown or repeated`)
		end
	end
	return flags
end

-- the rows under key (none when the key is absent), each a list
local function rowsOf(tables: { [string]: unknown }, key: string): { Cell }
	local list = tables[key]
	if list == nil then
		return {}
	end
	if type(list) ~= "table" then
		return fail(key, "must be a list of rows")
	end
	local out: { Cell } = {}
	for i, row in ipairs(list :: { unknown }) do
		local where = `{key} row {i}`
		if type(row) ~= "table" then
			return fail(where, "must be a list")
		end
		out[i] = { row = row :: { unknown }, key = key, where = where }
	end
	return out
end

-- ---------------------------------------------------------------- lookups in the kit
local function lookup(t: unknown, k: string): unknown
	if type(t) == "table" then
		return (t :: { [string]: unknown })[k]
	end
	return nil
end

local function startsWith(s: string, prefix: string): boolean
	return string.sub(s, 1, #prefix) == prefix
end

-- a finish key's swatch: P:<Kit.Palette entry>, F:<Context.Finish entry>, K:<Kit table>.<entry> (its Finish entry)
local function finishOf(kit: SeoulKit, key: string): unknown
	local FP = R.Finish
	if startsWith(key, FP.Palette) then
		return lookup(kit.Kit.Palette, string.sub(key, #FP.Palette + 1))
	elseif startsWith(key, FP.Context) then
		return lookup(kit.Finish, string.sub(key, #FP.Context + 1))
	elseif startsWith(key, FP.Kit) then
		local rest = string.sub(key, #FP.Kit + 1)
		local cut = string.find(rest, FP.KitSeparator, 1, true)
		if cut == nil then
			return nil
		end
		local block = lookup(kit.Kit, string.sub(rest, 1, cut - 1))
		return lookup(lookup(block, R.FinishTable), string.sub(rest, cut + 1))
	end
	return nil
end

local function swatch(set: Set, kit: SeoulKit, c: Cell, pos: number): string
	local key = str(c, pos, false)
	if set.swatches[key] == nil then
		local v = finishOf(kit, key)
		if type(v) ~= "table" or (v :: { unknown })[1] == nil or (v :: { unknown })[2] == nil then
			return fail(c.where, `{columnName(c.key, pos)} {key} isn't a finish key (P:, F: or K:<table>.<entry>)`)
		end
		set.swatches[key] = v :: Swatch
	end
	return key
end

local function face(set: Set, c: Cell, pos: number, allowEmpty: boolean): string
	local name = str(c, pos, allowEmpty)
	if name ~= "" and set.faces[name] == nil then
		local item = Enum.NormalId:FromName(name)
		if item == nil then
			return fail(c.where, `{columnName(c.key, pos)} {name} isn't an Enum.NormalId name`)
		end
		set.faces[name] = item
	end
	return name
end

-- ---------------------------------------------------------------- geometry the checks need
function SeoulRowsRead.sizeOf(p: PartRow): Vector3
	if p.shape == S.Cyl then
		local d = math.min(p.sy, p.sz)
		return Vector3.new(p.sx, d, d)
	elseif p.shape == S.Ball then
		return Vector3.new(p.sx, p.sx, p.sx)
	end
	return Vector3.new(p.sx, p.sz, p.sy)
end

function SeoulRowsRead.faceSize(size: Vector3, f: Enum.NormalId): (number, number)
	if f == Enum.NormalId.Left or f == Enum.NormalId.Right then
		return size.Z, size.Y
	elseif f == Enum.NormalId.Top or f == Enum.NormalId.Bottom then
		return size.X, size.Z
	end
	return size.X, size.Y
end

function SeoulRowsRead.signLine(kit: SeoulKit, style: string, height: number): number
	local D = kit.Kit.Detail
	if style == R.Sign.Exit then
		return height * D.EXIT_SIGN_TEXT / D.EXIT_SIGN_H
	end
	return (height - 2 * D.SIGN_MARGIN) / D.SIGN_LEADING
end

-- ---------------------------------------------------------------- the rows
local function readModels(set: Set, tables: { [string]: unknown })
	local P = C.Models
	for i, c in rowsOf(tables, K.Models) do
		local attrs: { [string]: AttrValue } = {}
		for k, v in mapAt(c, P.attrs) do
			if type(k) ~= "string" then
				fail(c.where, "an attribute's name must be a string")
			end
			attrs[tostring(k)] = attrValue(c, v, `attribute {k}`)
		end
		local tags: { string } = {}
		for _, t in ipairs(listAt(c, P.tags)) do
			if type(t) ~= "string" or t == "" then
				fail(c.where, "a tag must be a non-empty string")
			end
			table.insert(tags, tostring(t))
		end
		local pc: Cell = { row = listAt(c, P.pivot), key = K.Models, where = `{c.where} pivot` }
		local pivot: { number } = {}
		for j = 1, #pc.row do
			pivot[j] = num(pc, j)
		end
		local pivotAttr = str(c, P.pivotAttr, true)
		if #pivot ~= (if pivotAttr == "" then 0 else R.PivotLength) then
			fail(c.where, `pivotAttr and a pivot of {R.PivotLength} numbers come together`)
		end
		set.models[i] = {
			name = str(c, P.name, false),
			parent = index(c, P.parent, i - 1, true),
			stream = oneOf(c, P.stream, R.Stream),
			attrs = attrs,
			tags = tags,
			pivotAttr = pivotAttr,
			pivot = pivot,
		}
	end
end

local function readParts(set: Set, tables: { [string]: unknown }, kit: SeoulKit)
	local M, P = C.Meta, C.Parts
	for _, c in rowsOf(tables, K.Meta) do
		table.insert(set.meta, {
			sourceId = str(c, M.sourceId, false),
			group = str(c, M.group, false),
			component = str(c, M.component, false),
			placement = str(c, M.placement, false),
		})
	end
	for i, c in rowsOf(tables, K.Parts) do
		local row: PartRow = {
			shape = oneOf(c, P.shape, S),
			cx = num(c, P.cx),
			cy = num(c, P.cy),
			cz = num(c, P.cz),
			sx = positive(c, P.sx),
			sy = positive(c, P.sy),
			sz = positive(c, P.sz),
			yaw = num(c, P.yaw),
			pitch = num(c, P.pitch),
			roll = num(c, P.roll),
			finish = swatch(set, kit, c, P.finish),
			meta = index(c, P.meta, #set.meta, true),
			flags = flagsOf(c, P.flags),
			model = index(c, P.model, #set.models, true),
		}
		if row.shape == S.Wedge and hasFlag(row.flags, F.Seat) then
			fail(c.where, `a {S.Wedge} can't be a Seat ({F.Seat})`)
		end
		set.parts[i] = row
	end
end

local function readPartRows(set: Set, tables: { [string]: unknown })
	local n = #set.parts
	local PN, PT, PA, A = C.PartNames, C.PartTags, C.PartAttrs, C.Attachments
	for _, c in rowsOf(tables, K.PartNames) do
		table.insert(set.names, { part = index(c, PN.part, n, false), name = str(c, PN.name, false) })
	end
	for _, c in rowsOf(tables, K.PartTags) do
		table.insert(set.tags, { part = index(c, PT.part, n, false), tag = str(c, PT.tag, false) })
	end
	for _, c in rowsOf(tables, K.PartAttrs) do
		local name = str(c, PA.name, false)
		local value = attrValue(c, c.row[PA.value], `attribute {name}`)
		table.insert(set.attrs, { part = index(c, PA.part, n, false), name = name, value = value })
	end
	for _, c in rowsOf(tables, K.Attachments) do
		table.insert(set.attachments, {
			part = index(c, A.part, n, false),
			name = str(c, A.name, false),
			ox = num(c, A.ox),
			oy = num(c, A.oy),
			oz = num(c, A.oz),
		})
	end
end

local function readLights(set: Set, tables: { [string]: unknown }, kit: SeoulKit)
	local P = C.Lights
	for _, c in rowsOf(tables, K.Lights) do
		local class = str(c, P.class, false)
		local isKit = startsWith(class, L.Kit)
		if isKit and lookup(kit.Kit.Light, string.sub(class, #L.Kit + 1)) == nil then
			fail(c.where, `{class} names no Kit.Light kind`)
		elseif not isKit and class ~= L.Spot and class ~= L.Surface and class ~= L.Point then
			fail(c.where, `class {class} isn't {L.Spot}, {L.Surface}, {L.Point} or {L.Kit}<Kit.Light kind>`)
		end
		local faceName: string = face(set, c, P.face, true)
		if class == L.Point and faceName ~= "" then
			fail(c.where, `a {L.Point} light has no face`)
		end
		table.insert(set.lights, {
			part = index(c, P.part, #set.parts, false),
			class = class,
			face = faceName,
			range = num(c, P.range),
			angle = num(c, P.angle),
			brightness = num(c, P.brightness),
			-- a kit light's colour is Kit.light's (the row's is ignored, "" allowed)
			colour = if isKit then str(c, P.colour, true) else swatch(set, kit, c, P.colour),
			shadows = bool(c, P.shadows),
			enabled = bool(c, P.enabled),
		})
	end
end

local function readBeams(set: Set, tables: { [string]: unknown }, kit: SeoulKit)
	local P = C.Beams
	for _, c in rowsOf(tables, K.Beams) do
		local row: BeamRow = {
			part0 = index(c, P.part0, #set.parts, false),
			att0 = index(c, P.att0, #set.attachments, false),
			part1 = index(c, P.part1, #set.parts, false),
			att1 = index(c, P.att1, #set.attachments, false),
			width0 = num(c, P.width0),
			width1 = num(c, P.width1),
			emission = num(c, P.emission),
			segments = index(c, P.segments, math.huge, false),
			faceCamera = bool(c, P.faceCamera),
			enabled = bool(c, P.enabled),
			colour = swatch(set, kit, c, P.colour),
		}
		if set.attachments[row.att0].part ~= row.part0 or set.attachments[row.att1].part ~= row.part1 then
			fail(c.where, "att0 and att1 must be attachments on part0 and part1")
		end
		table.insert(set.beams, row)
	end
end

local function readSigns(set: Set, tables: { [string]: unknown }, kit: SeoulKit)
	local P = C.Signs
	for _, c in rowsOf(tables, K.Signs) do
		local row: SignRow = {
			part = index(c, P.part, #set.parts, false),
			face = face(set, c, P.face, false),
			text = str(c, P.text, false),
			font = str(c, P.font, false),
			colour = swatch(set, kit, c, P.colour),
			style = oneOf(c, P.style, R.Sign),
		}
		if type(lookup(kit.Kit.Display, row.font)) ~= "string" and Enum.Font:FromName(row.font) == nil then
			fail(c.where, `font {row.font} is neither a Kit.Display font family nor an Enum.Font`)
		end
		local _, h = SeoulRowsRead.faceSize(SeoulRowsRead.sizeOf(set.parts[row.part]), set.faces[row.face])
		if SeoulRowsRead.signLine(kit, row.style, h) <= 0 then
			fail(c.where, `the {row.face} face is too short for a {row.style} sign's margins`)
		end
		table.insert(set.signs, row)
	end
end

local function readFixtures(set: Set, tables: { [string]: unknown }, kit: SeoulKit)
	local n = #set.parts
	local E, I, TP, TS = C.Emitters, C.Interiors, C.TabletPlaces, C.TabletSeats
	for _, c in rowsOf(tables, K.Emitters) do
		local kind = oneOf(c, E.kind, R.Emitter)
		table.insert(set.emitters, { part = index(c, E.part, n, false), kind = kind, enabled = bool(c, E.enabled) })
	end
	for _, c in rowsOf(tables, K.Interiors) do
		local entry = str(c, I.entry, false)
		if lookup(kit.Kit.Atmosphere.Interiors.Entries, entry) == nil then
			fail(c.where, `{entry} isn't a Kit.Atmosphere.Interiors entry`)
		end
		table.insert(set.interiors, { part = index(c, I.part, n, false), entry = entry })
	end
	for _, c in rowsOf(tables, K.TabletPlaces) do
		table.insert(set.tabletPlaces, {
			part = index(c, TP.part, n, false),
			place = str(c, TP.place, false),
			key = str(c, TP.key, false),
			name = str(c, TP.name, false),
			tablet = bool(c, TP.tablet),
		})
	end
	for _, c in rowsOf(tables, K.TabletSeats) do
		local seat = index(c, TS.seat, n, false)
		if not hasFlag(set.parts[seat].flags, F.Seat) then
			fail(c.where, `part {seat} isn't flagged {F.Seat} (a Seat)`)
		end
		local list = index(c, TS.list, #set.tabletPlaces, false)
		table.insert(set.tabletSeats, { list = list, seat = seat, name = str(c, TS.name, false) })
	end
end

local function readGates(set: Set, tables: { [string]: unknown }, kit: SeoulKit)
	local P = C.Gates
	for _, c in rowsOf(tables, K.Gates) do
		if kit.Walls == nil then
			fail(c.where, "the kit has no Walls (Build.Walls), which a gate needs")
		end
		local sound = str(c, P.sound, false)
		if type(lookup(kit.Kit.Sound.Doors, sound)) ~= "table" then
			fail(c.where, `sound {sound} isn't a Kit.Sound.Doors kind`)
		end
		table.insert(set.gates, {
			model = index(c, P.model, #set.models, false),
			hx = num(c, P.hx),
			hy = num(c, P.hy),
			hz = num(c, P.hz),
			width = positive(c, P.width),
			cx = num(c, P.cx),
			cy = num(c, P.cy),
			openYaw = num(c, P.openYaw),
			carrier = index(c, P.carrier, #set.parts, false),
			sound = sound,
		})
	end
end

function SeoulRowsRead.read(tables: { [string]: unknown }, kit: SeoulKit): Set
	local set: Set = {
		models = {},
		parts = {},
		meta = {},
		names = {},
		tags = {},
		attrs = {},
		lights = {},
		attachments = {},
		beams = {},
		gates = {},
		emitters = {},
		signs = {},
		interiors = {},
		tabletPlaces = {},
		tabletSeats = {},
		swatches = {},
		faces = {},
	}
	readModels(set, tables)
	readParts(set, tables, kit)
	readPartRows(set, tables)
	readLights(set, tables, kit)
	readBeams(set, tables, kit)
	readSigns(set, tables, kit)
	readFixtures(set, tables, kit)
	readGates(set, tables, kit)
	return set
end

return table.freeze(SeoulRowsRead)
