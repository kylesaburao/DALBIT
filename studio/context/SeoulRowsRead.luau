--!strict
-- The Seoul 2100 part rows' reader (brief 42): SeoulRows' first pass, which decodes a section's table set
-- (docs/detail-notes/seoul/rows.md, its "Encoding") into typed records and checks every row before anything is
-- built, so a bad set errors whole and never half-builds. The names are SeoulNames.Rows. No instance is made here.
--   SeoulRowsRead.read(tables, kit, plan) -> Set: every row key of tables (each row a flat list of numbers in its key's
--     column order, SeoulNames.Rows.Columns; a string cell an index into tables.Strings, NoString for an empty optional
--     one; a boolean 0 or 1; a model's attrs and tags in ModelAttrs and ModelTags, a part's attrs in PartAttrs, each
--     value by its AttrKind: a number, a string, a boolean (one value cell each), a CFrame (PivotLength cells {x, y, z,
--     yaw, pitch, roll}, composed by SeoulRowsRead.frame at plan.Root.z) or a Color3 (Rgb.Length cells {r, g, b},
--     Color3.fromRGB's scale), so an attribute row's width follows its kind; a Models row is Columns.Models, then
--     optionally ModelTail's levelOfDetail (not read here), then optionally ModelTail's world pivot (PivotLength cells,
--     composed by SeoulRowsRead.frame into the ModelRow's worldPivot, nil without them); a TabletPlaces row is
--     Columns.TabletPlaces, then optionally TabletPlaceTail's offset (PivotLength cells, composed by
--     SeoulRowsRead.localFrame into the TabletPlaceRow's offset, nil without them); other keys are left alone)
--     decoded into the Set's lists, with the swatches its finish keys name and the Enum.NormalId of each face it
--     names. It errors, naming SeoulRows, the key and the row, on: a cell that isn't a finite number; a Strings index
--     that names no string (or 0 where the string is required); a boolean that isn't 0 or 1; a Models row wider than
--     its levelOfDetail cell but not exactly as wide as its world pivot; a TabletPlaces row neither as wide as its
--     columns nor as its offset; a ring part (Shape.Ring) without exactly one RingBores row, a RingBores row on a part
--     that isn't a ring, a bore that isn't positive and under the ring's outer diameter min(sy, sz), or a ring flagged a
--     Seat; an AttachTags or AttachAttrs row naming no Attachments row, or a LightTags or LightAttrs row naming no Lights
--     row; an attribute kind that isn't an AttrKind, an
--     attribute row whose width isn't its kind's, or a Color3 cell that isn't a whole number in Rgb's
--     range; a gate width that isn't positive; an index that names no row (1-based; 0 for none only in Parts' meta and
--     model and Models' parent, which must name an earlier row); an unknown shape, stream, flag (or a repeated one),
--     emitter kind or sign style; a finish key that names no swatch (P:<Kit.Palette entry>, F:<Context.Finish entry>,
--     K:<Kit table>.<entry>, Kit[table].Finish[entry]; each may end in @<signed integer>, the colour toned by Kit.tone
--     that many steps, the material kept); a light class that isn't spot, surface, point or kit:<Kit.Light kind>, or a
--     point light with a face; a face that isn't an Enum.NormalId name; a wedge flagged a Seat; a beam whose att0 or
--     att1 isn't on its part0 or part1, or whose transparency is outside 0..1; a sign font that is neither a
--     Kit.Display font family (LabelFont) nor an Enum.Font, or a face too short for its style's margins; an interior
--     entry that isn't Kit.Atmosphere.Interiors'; a tablet seat that isn't flagged a Seat; a gate whose sound isn't a
--     Kit.Sound.Doors kind, or any gate when the kit has no Walls; a Scripts key that isn't a SeoulNames.Scripts source
--     (the allowlist), or one whose Kit table isn't a table kitAttrs can write. A Scripts row reads as its model, its
--     key, the allowlist's script names for it and the attributes kitAttrs makes of its Kit table (none without one).
--     A Parts row whose sx, sy or sz isn't positive (still
--     finite) keeps its row and index, that size read as PartSize.Least, and the read warns once, naming SeoulRows, how
--     many Parts rows had one and the first.
--   SeoulRowsRead.PartSize: { Least }, the engine's least part size in studs.
--   SeoulRowsRead.frame(kit, plan, p) -> CFrame: the rows' one composition (rows.md "The exact transform") of
--     p = {x, y, z, yaw, pitch, roll}, z above the street: CFrame.new(Kit.world(x, y, plan.Root.z + z)) * Kit.yaw(yaw)
--     * CFrame.Angles(0, 0, rad(pitch)) * CFrame.Angles(rad(roll), 0, 0); a part's CFrame, a model's pivot attribute,
--     a model's world pivot and a CFrame attribute alike.
--   SeoulRowsRead.localFrame(kit, p) -> CFrame: p = {x, y, z, yaw, pitch, roll} in a part's own plan axes (x along sx,
--     y along sy, z up) as a CFrame in the part's space, composed as frame composes: CFrame.new(x, z, -y) *
--     Kit.yaw(yaw) * CFrame.Angles(0, 0, rad(pitch)) * CFrame.Angles(rad(roll), 0, 0); a tablet place's offset.
--   SeoulRowsRead.sizeOf(part) -> Vector3: a Parts row's Size: (sx, sz, sy), a cyl's or a ring's (sx, d, d) with
--     d = min(sy, sz) (a ring's outer cylinder), a ball's (sx, sx, sx).
--   SeoulRowsRead.faceSize(size, face) -> (width, height): a face's size in studs.
--   SeoulRowsRead.signLine(kit, style, height) -> number: a sign's line height on a face `height` high: "plate", the
--     house sign's, (height - 2 SIGN_MARGIN) / SIGN_LEADING; "exit", Circulation's exit sign's, EXIT_SIGN_TEXT /
--     EXIT_SIGN_H of the height.
--   SeoulRowsRead.hasFlag(flags, flag) -> boolean; SeoulRowsRead.fail(where, why) errors as the reader does.
--   SeoulRowsRead.kitAttrs(values, where) -> { [string]: AttrValue }: a Kit table's values as a model's attributes, the
--     rule the Scripts rows use (SeoulNames.Scripts.SkyGlow: the night glow's Model, which the crate's page hooks write
--     and SeoulRows builds): a number, string, boolean or Color3 as it is, an EnumItem by its Name, a list of strings
--     joined by the table's own ListSeparator (a string). Any other value, a key that isn't a string, or a list without
--     a ListSeparator errors, naming SeoulRows and `where`.
--   SeoulRowsRead.lookup(t: unknown, k: string) -> unknown: t[k] when t is a table, else nil; a typed read of a kit or
--     plan table whose shape isn't known here, for any module that needs one.
-- Types: Row ({ number }), Strings ({ string }), Tables, AttrValue, Set and one decoded record per row kind (ModelRow,
-- PartRow, MetaRow, NameRow, TagRow, AttrRow, LightRow, AttachmentRow, BeamRow, GateRow, EmitterRow, SignRow,
-- InteriorRow, TabletPlaceRow, TabletSeatRow, ScriptRow, MarkTagRow, MarkAttrRow). A Set's bores map each ring part's
-- index to its bore's diameter; its attachTags, attachAttrs, lightTags and lightAttrs name an attachment's or a light's
-- row index as `on`.
-- ModuleScript at ServerStorage.DalbitContext.SeoulRowsRead. Mirror of studio/context/SeoulRowsRead.luau in the
-- project folder.
local SeoulNames = require("./SeoulNames")
local SeoulParts = require("./SeoulParts")

type SeoulKit = SeoulParts.SeoulKit
type SeoulPlan = SeoulParts.SeoulPlan
type Swatch = SeoulParts.Swatch

-- an encoded row: numbers in its key's column order (SeoulNames.Rows.Columns); the table set's strings
export type Row = { number }
export type Strings = { string }
-- a table set: each row key a list of rows, and Strings
export type Tables = { [string]: { Row } | Strings }
export type AttrValue = string | number | boolean | CFrame | Color3

export type ModelRow = {
	name: string,
	parent: number,
	stream: string,
	attrs: { [string]: AttrValue },
	tags: { string },
	pivotAttr: string,
	pivot: { number },
	-- the model's WorldPivot (ModelTail's world pivot cells), nil when the row has none
	worldPivot: CFrame?,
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
	transparency: number,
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
export type TabletPlaceRow = {
	part: number,
	place: string,
	key: string,
	name: string,
	tablet: boolean,
	-- the place's CFrame relative to its part (TabletPlaceTail's offset cells, SeoulRowsRead.localFrame), nil when the
	-- row has none: the place stands at its part's own CFrame
	offset: CFrame?,
}
export type TabletSeatRow = { list: number, seat: number, name: string }
-- a Scripts row: its model, its source key, the allowlist's script names (cloned in this order) and the attributes the
-- model takes (kitAttrs of the source's Kit table; empty without one)
export type ScriptRow = { model: number, key: string, scripts: { string }, attrs: { [string]: AttrValue } }
-- a tag or an attribute on an Attachments or a Lights row's instance: `on` is that row's index
export type MarkTagRow = { on: number, tag: string }
export type MarkAttrRow = { on: number, name: string, value: AttrValue }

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
	scripts: { ScriptRow },
	bores: { [number]: number },
	attachTags: { MarkTagRow },
	attachAttrs: { MarkAttrRow },
	lightTags: { MarkTagRow },
	lightAttrs: { MarkAttrRow },
	swatches: { [string]: Swatch },
	faces: { [string]: Enum.NormalId },
	strings: Strings,
}

-- one row being read: its cells, its key, where it is (for the errors) and the set's Strings
type Cell = { row: { unknown }, key: string, where: string, strings: Strings }
-- where a CFrame attribute composes (SeoulRowsRead.frame): the kit and the plan
type Space = { kit: SeoulKit, plan: SeoulPlan }

-- the module the errors name: the builder, whose first pass this is
local MODULE = "SeoulRows"
local R = SeoulNames.Rows
local K, C, S, F, L = R.Key, R.Columns, R.Shape, R.Flag, R.Light
-- the engine's Transparency range, not tuned values: 0 opaque, 1 clear
local TRANSPARENCY = table.freeze({ Opaque = 0, Clear = 1 })
-- the engine's minimum part size, not a tuned value: Roblox's floor for BasePart.Size (0.001 studs)
local PART_SIZE = table.freeze({ Least = 0.001 })
-- a tone step after ToneSeparator: a signed integer (a Lua pattern)
local TONE_STEP = "^%-?%d+$"
-- the field of a Kit table whose string joins a list's entries in its attribute (Kit.SkyArt's, which SkyCeilingGlow
-- splits by)
local LIST_SEPARATOR = "ListSeparator"

local SeoulRowsRead = {}
SeoulRowsRead.PartSize = PART_SIZE

function SeoulRowsRead.fail(where: string, why: string): never
	error(`{MODULE}: {where}: {why}`, 0)
end
local fail = SeoulRowsRead.fail

function SeoulRowsRead.hasFlag(flags: string, flag: string): boolean
	return string.find(flags, flag, 1, true) ~= nil
end
local hasFlag = SeoulRowsRead.hasFlag

function SeoulRowsRead.frame(kit: SeoulKit, plan: SeoulPlan, p: { number }): CFrame
	local Kt = kit.Kit
	return CFrame.new(Kt.world(p[1], p[2], plan.Root.z + p[3]))
		* Kt.yaw(p[4])
		* CFrame.Angles(0, 0, math.rad(p[5]))
		* CFrame.Angles(math.rad(p[6]), 0, 0)
end

function SeoulRowsRead.localFrame(kit: SeoulKit, p: { number }): CFrame
	return CFrame.new(p[1], p[3], -p[2])
		* kit.Kit.yaw(p[4])
		* CFrame.Angles(0, 0, math.rad(p[5]))
		* CFrame.Angles(math.rad(p[6]), 0, 0)
end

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

-- a part's size cell and whether it was positive: a positive value as is, a non-positive one the engine's least
-- part size
local function partSize(c: Cell, pos: number): (number, boolean)
	local v = num(c, pos)
	if v > 0 then
		return v, true
	end
	return PART_SIZE.Least, false
end

-- the string a Strings index names; NoString is "" where allowEmpty
local function stringAt(c: Cell, i: number, what: string, allowEmpty: boolean): string
	if i == R.NoString and allowEmpty then
		return ""
	end
	local v = c.strings[i]
	if i == math.floor(i) and v ~= nil then
		return v
	end
	return fail(c.where, `{what} {i} isn't a Strings index (1..{#c.strings})`)
end

-- a transparency, inside the engine's range (Opaque to Clear)
local function unit(c: Cell, pos: number): number
	local v = num(c, pos)
	if v >= TRANSPARENCY.Opaque and v <= TRANSPARENCY.Clear then
		return v
	end
	return fail(c.where, `{columnName(c.key, pos)} must be from {TRANSPARENCY.Opaque} to {TRANSPARENCY.Clear}, got {v}`)
end

local function str(c: Cell, pos: number, allowEmpty: boolean): string
	return stringAt(c, num(c, pos), columnName(c.key, pos), allowEmpty)
end

local function bool(c: Cell, pos: number): boolean
	local v = num(c, pos)
	if v == R.Bool.True or v == R.Bool.False then
		return v == R.Bool.True
	end
	return fail(c.where, `{columnName(c.key, pos)} must be {R.Bool.False} or {R.Bool.True}, got {v}`)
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

-- the value cells of an attribute of kind (AttrKind), nil when kind isn't one
local function attrLength(kind: number): number?
	local A = R.AttrKind
	if kind == A.Number or kind == A.String or kind == A.Boolean then
		return R.AttrScalarLength
	elseif kind == A.CFrame then
		return R.PivotLength
	elseif kind == A.Color3 then
		return R.Rgb.Length
	end
	return nil
end

-- a Color3 attribute's component: a whole number in Rgb's range
local function rgb(c: Cell, pos: number): number
	local v, G = num(c, pos), R.Rgb
	if v == math.floor(v) and v >= G.Least and v <= G.Most then
		return v
	end
	return fail(c.where, `Color3 cell {pos} must be a whole number from {G.Least} to {G.Most}, got {v}`)
end

-- the numbers of n cells from pos
local function numsFrom(c: Cell, pos: number, n: number): { number }
	local out: { number } = table.create(n)
	for i = 1, n do
		out[i] = num(c, pos + i - 1)
	end
	return out
end

-- an attribute row's value by its kind column (AttrKind) and first value column; the row is exactly as wide as its
-- kind's value needs
local function attrValue(c: Cell, space: Space, kindPos: number, valuePos: number): AttrValue
	local kind, A = num(c, kindPos), R.AttrKind
	local len = attrLength(kind)
	if len == nil then
		return fail(c.where, `{columnName(c.key, kindPos)} {kind} isn't an attribute kind`)
	end
	local width = valuePos - 1 + len
	if #c.row ~= width then
		return fail(c.where, `{#c.row} cells, but an attribute of kind {kind} takes {width}`)
	end
	if kind == A.Number then
		return num(c, valuePos)
	elseif kind == A.String then
		return str(c, valuePos, true)
	elseif kind == A.Boolean then
		return bool(c, valuePos)
	elseif kind == A.CFrame then
		return SeoulRowsRead.frame(space.kit, space.plan, numsFrom(c, valuePos, len))
	end
	return Color3.fromRGB(rgb(c, valuePos), rgb(c, valuePos + 1), rgb(c, valuePos + 2))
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
local function rowsOf(tables: { [string]: unknown }, key: string, strings: Strings): { Cell }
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
		out[i] = { row = row :: { unknown }, key = key, where = where, strings = strings }
	end
	return out
end

-- ---------------------------------------------------------------- lookups in the kit
function SeoulRowsRead.lookup(t: unknown, k: string): unknown
	if type(t) == "table" then
		return (t :: { [string]: unknown })[k]
	end
	return nil
end
local lookup = SeoulRowsRead.lookup

-- a list of strings joined by sep, or nil when v isn't a non-empty list of strings only
local function joined(v: { [unknown]: unknown }, sep: unknown, where: string, k: string): string?
	local n = 0
	for _ in v do
		n += 1
	end
	if n == 0 or n ~= #v then
		return nil
	end
	local items: { string } = {}
	for i = 1, n do
		local item = v[i]
		if type(item) ~= "string" then
			return nil
		end
		items[i] = item
	end
	if type(sep) ~= "string" then
		return fail(where, `{k} is a list, but the table has no {LIST_SEPARATOR} string to join it`)
	end
	return table.concat(items, sep)
end

function SeoulRowsRead.kitAttrs(values: unknown, where: string): { [string]: AttrValue }
	if type(values) ~= "table" then
		return fail(where, "isn't a Kit table")
	end
	local t = values :: { [unknown]: unknown }
	local out: { [string]: AttrValue } = {}
	for k, v in t do
		if type(k) ~= "string" then
			return fail(where, `key {tostring(k)} isn't an attribute name`)
		end
		local kind = typeof(v)
		if type(v) == "number" or type(v) == "string" or type(v) == "boolean" then
			out[k] = v
		elseif kind == "Color3" then
			out[k] = v :: Color3
		elseif kind == "EnumItem" then
			out[k] = (v :: EnumItem).Name
		else
			local list = if type(v) == "table"
				then joined(v :: { [unknown]: unknown }, t[LIST_SEPARATOR], where, k)
				else nil
			if list == nil then
				return fail(where, `{k} is a {kind}, which no attribute holds`)
			end
			out[k] = list
		end
	end
	return out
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

-- a finish key's swatch, toned when the key ends in ToneSeparator and a step (nil when it names none)
local function toned(kit: SeoulKit, key: string): Swatch?
	local cut = string.find(key, R.ToneSeparator, 1, true)
	local base = finishOf(kit, if cut ~= nil then string.sub(key, 1, cut - 1) else key)
	if type(base) ~= "table" or (base :: { unknown })[1] == nil or (base :: { unknown })[2] == nil then
		return nil
	end
	local sw = base :: Swatch
	if cut == nil then
		return sw
	end
	local step = string.sub(key, cut + #R.ToneSeparator)
	local n = tonumber(step)
	if string.match(step, TONE_STEP) == nil or n == nil then
		return nil
	end
	-- a swatch is { material, colour, ... } (SeoulParts.Swatch)
	local colour = kit.Kit.tone(sw[2] :: Color3, n)
	return { sw[1], colour, Transparency = sw.Transparency, Reflectance = sw.Reflectance }
end

local function swatch(set: Set, kit: SeoulKit, c: Cell, pos: number): string
	local key = str(c, pos, false)
	if set.swatches[key] == nil then
		local sw = toned(kit, key)
		if sw == nil then
			return fail(
				c.where,
				`{columnName(c.key, pos)} {key} isn't a finish key (P:, F: or K:<table>.<entry>, @step)`
			)
		end
		set.swatches[key] = sw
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
	if p.shape == S.Cyl or p.shape == S.Ring then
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
-- a Models row's world pivot: SeoulRowsRead.frame of its ModelTail world pivot cells when the row is that wide, nil
-- when it ends at Columns.Models or at levelOfDetail; any width between those and past the last pivot cell errors
local function worldPivotOf(c: Cell, space: Space): CFrame?
	local T, n = R.ModelTail, #c.row
	local full = T.worldPivot - 1 + R.PivotLength
	if n == full then
		return SeoulRowsRead.frame(space.kit, space.plan, numsFrom(c, T.worldPivot, R.PivotLength))
	elseif n > T.levelOfDetail then
		return fail(c.where, `{n} cells, but a Models row with a world pivot takes {full}`)
	end
	return nil
end

local function readModels(set: Set, tables: { [string]: unknown }, space: Space)
	local P, MA, MT, strings = C.Models, C.ModelAttrs, C.ModelTags, set.strings
	for i, c in rowsOf(tables, K.Models, strings) do
		local pivotAttr = str(c, P.pivotAttr, true)
		local pivot: { number } = {}
		if pivotAttr ~= "" then
			pivot = { num(c, P.px), num(c, P.py), num(c, P.pz), num(c, P.pyaw), num(c, P.ppitch), num(c, P.proll) }
		end
		set.models[i] = {
			name = str(c, P.name, false),
			parent = index(c, P.parent, i - 1, true),
			stream = oneOf(c, P.stream, R.Stream),
			attrs = {},
			tags = {},
			pivotAttr = pivotAttr,
			pivot = pivot,
			worldPivot = worldPivotOf(c, space),
		}
	end
	for _, c in rowsOf(tables, K.ModelAttrs, strings) do
		local m = set.models[index(c, MA.model, #set.models, false)]
		m.attrs[str(c, MA.name, false)] = attrValue(c, space, MA.kind, MA.value)
	end
	for _, c in rowsOf(tables, K.ModelTags, strings) do
		table.insert(set.models[index(c, MT.model, #set.models, false)].tags, str(c, MT.tag, false))
	end
end

local function readParts(set: Set, tables: { [string]: unknown }, kit: SeoulKit)
	local M, P = C.Meta, C.Parts
	for _, c in rowsOf(tables, K.Meta, set.strings) do
		table.insert(set.meta, {
			sourceId = str(c, M.sourceId, false),
			group = str(c, M.group, false),
			component = str(c, M.component, false),
			placement = str(c, M.placement, false),
		})
	end
	-- the Parts rows with a non-positive size, and the first of them
	local undersized, first = 0, 0
	for i, c in rowsOf(tables, K.Parts, set.strings) do
		-- read in column order: a bad row errors on its first bad column
		local shape = oneOf(c, P.shape, S)
		local cx, cy, cz = num(c, P.cx), num(c, P.cy), num(c, P.cz)
		local sx, okX = partSize(c, P.sx)
		local sy, okY = partSize(c, P.sy)
		local sz, okZ = partSize(c, P.sz)
		local row: PartRow = {
			shape = shape,
			cx = cx,
			cy = cy,
			cz = cz,
			sx = sx,
			sy = sy,
			sz = sz,
			yaw = num(c, P.yaw),
			pitch = num(c, P.pitch),
			roll = num(c, P.roll),
			finish = swatch(set, kit, c, P.finish),
			meta = index(c, P.meta, #set.meta, true),
			flags = flagsOf(c, P.flags),
			model = index(c, P.model, #set.models, true),
		}
		if (row.shape == S.Wedge or row.shape == S.Ring) and hasFlag(row.flags, F.Seat) then
			fail(c.where, `a {row.shape} can't be a Seat ({F.Seat})`)
		end
		if not (okX and okY and okZ) then
			undersized += 1
			if first == 0 then
				first = i
			end
		end
		set.parts[i] = row
	end
	if undersized > 0 then
		warn(
			`{MODULE}: {undersized} Parts rows have a non-positive size; built at the engine's least size (first: row {first})`
		)
	end
end

local function readPartRows(set: Set, tables: { [string]: unknown }, space: Space)
	local n = #set.parts
	local PN, PT, PA, A = C.PartNames, C.PartTags, C.PartAttrs, C.Attachments
	for _, c in rowsOf(tables, K.PartNames, set.strings) do
		table.insert(set.names, { part = index(c, PN.part, n, false), name = str(c, PN.name, false) })
	end
	for _, c in rowsOf(tables, K.PartTags, set.strings) do
		table.insert(set.tags, { part = index(c, PT.part, n, false), tag = str(c, PT.tag, false) })
	end
	for _, c in rowsOf(tables, K.PartAttrs, set.strings) do
		local name = str(c, PA.name, false)
		local value = attrValue(c, space, PA.kind, PA.value)
		table.insert(set.attrs, { part = index(c, PA.part, n, false), name = name, value = value })
	end
	for _, c in rowsOf(tables, K.Attachments, set.strings) do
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
	for _, c in rowsOf(tables, K.Lights, set.strings) do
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

-- each ring's bore: one RingBores row per ring part, positive and under its outer diameter; no bore on another shape
local function readBores(set: Set, tables: { [string]: unknown })
	local P = C.RingBores
	for _, c in rowsOf(tables, K.RingBores, set.strings) do
		local part = index(c, P.part, #set.parts, false)
		local row, inner = set.parts[part], positive(c, P.inner)
		if row.shape ~= S.Ring then
			fail(c.where, `part {part} is a {row.shape}, not a {S.Ring}`)
		elseif set.bores[part] ~= nil then
			fail(c.where, `part {part} has a second bore`)
		elseif inner >= math.min(row.sy, row.sz) then
			fail(c.where, `the bore {inner} isn't under the ring's outer diameter {math.min(row.sy, row.sz)}`)
		end
		set.bores[part] = inner
	end
	for i, row in set.parts do
		if row.shape == S.Ring and set.bores[i] == nil then
			fail(`{K.Parts} row {i}`, `a {S.Ring} without a {K.RingBores} row`)
		end
	end
end

-- where a marks key's row names its instance, how many rows its list has, and the list its rows go into
type MarkTarget<T> = { key: string, on: number, count: number, out: { T } }

-- a tags key's rows (its instance's row index, then the tag)
local function readTags(set: Set, tables: { [string]: unknown }, t: MarkTarget<MarkTagRow>, tagPos: number)
	for _, c in rowsOf(tables, t.key, set.strings) do
		table.insert(t.out, { on = index(c, t.on, t.count, false), tag = str(c, tagPos, false) })
	end
end

-- an attributes key's rows (its instance's row index, the name, the value by its kind)
local function readAttrs(set: Set, tables: { [string]: unknown }, space: Space, t: MarkTarget<MarkAttrRow>)
	local P = C.AttachAttrs
	for _, c in rowsOf(tables, t.key, set.strings) do
		local on, name = index(c, t.on, t.count, false), str(c, P.name, false)
		table.insert(t.out, { on = on, name = name, value = attrValue(c, space, P.kind, P.value) })
	end
end

-- the tags and attributes on the attachments' and the lights' instances, each naming a row of its list (the attrs
-- keys share one column layout, Columns.AttachAttrs's and LightAttrs's)
local function readMarks(set: Set, tables: { [string]: unknown }, space: Space)
	local nA, nL = #set.attachments, #set.lights
	local AT, AA, LT, LA = C.AttachTags, C.AttachAttrs, C.LightTags, C.LightAttrs
	readTags(set, tables, { key = K.AttachTags, on = AT.attachment, count = nA, out = set.attachTags }, AT.tag)
	readAttrs(set, tables, space, { key = K.AttachAttrs, on = AA.attachment, count = nA, out = set.attachAttrs })
	readTags(set, tables, { key = K.LightTags, on = LT.light, count = nL, out = set.lightTags }, LT.tag)
	readAttrs(set, tables, space, { key = K.LightAttrs, on = LA.light, count = nL, out = set.lightAttrs })
end

local function readBeams(set: Set, tables: { [string]: unknown }, kit: SeoulKit)
	local P = C.Beams
	for _, c in rowsOf(tables, K.Beams, set.strings) do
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
			transparency = unit(c, P.transparency),
		}
		if set.attachments[row.att0].part ~= row.part0 or set.attachments[row.att1].part ~= row.part1 then
			fail(c.where, "att0 and att1 must be attachments on part0 and part1")
		end
		table.insert(set.beams, row)
	end
end

local function readSigns(set: Set, tables: { [string]: unknown }, kit: SeoulKit)
	local P = C.Signs
	for _, c in rowsOf(tables, K.Signs, set.strings) do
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

-- a TabletPlaces row's offset: SeoulRowsRead.localFrame of its TabletPlaceTail offset cells when the row is that wide,
-- nil when it ends at its last column; any other width errors
local function placeOffsetOf(c: Cell, kit: SeoulKit): CFrame?
	local at, n = R.TabletPlaceTail.offset, #c.row
	local full = at - 1 + R.PivotLength
	if n == full then
		return SeoulRowsRead.localFrame(kit, numsFrom(c, at, R.PivotLength))
	elseif n ~= at - 1 then
		return fail(c.where, `{n} cells, but a TabletPlaces row takes {at - 1}, or {full} with its offset`)
	end
	return nil
end

local function readFixtures(set: Set, tables: { [string]: unknown }, kit: SeoulKit)
	local n = #set.parts
	local E, I, TP, TS = C.Emitters, C.Interiors, C.TabletPlaces, C.TabletSeats
	for _, c in rowsOf(tables, K.Emitters, set.strings) do
		local kind = oneOf(c, E.kind, R.Emitter)
		table.insert(set.emitters, { part = index(c, E.part, n, false), kind = kind, enabled = bool(c, E.enabled) })
	end
	for _, c in rowsOf(tables, K.Interiors, set.strings) do
		local entry = str(c, I.entry, false)
		if lookup(kit.Kit.Atmosphere.Interiors.Entries, entry) == nil then
			fail(c.where, `{entry} isn't a Kit.Atmosphere.Interiors entry`)
		end
		table.insert(set.interiors, { part = index(c, I.part, n, false), entry = entry })
	end
	for _, c in rowsOf(tables, K.TabletPlaces, set.strings) do
		table.insert(set.tabletPlaces, {
			part = index(c, TP.part, n, false),
			place = str(c, TP.place, false),
			key = str(c, TP.key, false),
			name = str(c, TP.name, false),
			tablet = bool(c, TP.tablet),
			offset = placeOffsetOf(c, kit),
		})
	end
	for _, c in rowsOf(tables, K.TabletSeats, set.strings) do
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
	for _, c in rowsOf(tables, K.Gates, set.strings) do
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

local function readScripts(set: Set, tables: { [string]: unknown }, kit: SeoulKit)
	local P = C.Scripts
	for _, c in rowsOf(tables, K.Scripts, set.strings) do
		local key = str(c, P.key, false)
		local source: SeoulNames.ScriptSource? = SeoulNames.Scripts[key]
		if source == nil then
			fail(c.where, `key {key} isn't a SeoulNames.Scripts source`)
			continue
		end
		local attrs: { [string]: AttrValue } = {}
		local kitTable = source.kit
		if kitTable ~= nil then
			attrs = SeoulRowsRead.kitAttrs(lookup(kit.Kit, kitTable), `{c.where}: Kit.{kitTable}`)
		end
		table.insert(set.scripts, {
			model = index(c, P.model, #set.models, false),
			key = key,
			scripts = source.scripts,
			attrs = attrs,
		})
	end
end

-- the table set's Strings: a list of non-empty strings (none when absent)
local function stringsOf(tables: { [string]: unknown }): Strings
	local list = tables[K.Strings]
	local out: Strings = {}
	if list == nil then
		return out
	end
	if type(list) ~= "table" then
		return fail(K.Strings, "must be a list of strings")
	end
	for i, v in ipairs(list :: { unknown }) do
		if type(v) ~= "string" or v == "" then
			return fail(`{K.Strings} {i}`, "must be a non-empty string")
		end
		out[i] = v
	end
	return out
end

function SeoulRowsRead.read(tables: { [string]: unknown }, kit: SeoulKit, plan: SeoulPlan): Set
	local strings = stringsOf(tables)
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
		scripts = {},
		bores = {},
		attachTags = {},
		attachAttrs = {},
		lightTags = {},
		lightAttrs = {},
		swatches = {},
		faces = {},
		strings = strings,
	}
	local space: Space = { kit = kit, plan = plan }
	readModels(set, tables, space)
	readParts(set, tables, kit)
	readPartRows(set, tables, space)
	readLights(set, tables, kit)
	readBores(set, tables)
	readMarks(set, tables, space)
	readBeams(set, tables, kit)
	readSigns(set, tables, kit)
	readFixtures(set, tables, kit)
	readGates(set, tables, kit)
	readScripts(set, tables, kit)
	return set
end

return table.freeze(SeoulRowsRead)
