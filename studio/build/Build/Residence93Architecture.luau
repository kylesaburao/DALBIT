--!strict
-- Fixed partitions. The centre of each opening, including both runs of a
-- telescoping stack, stays empty behind the two pocket cheeks. All lining,
-- channel and joint dimensions are contained within the scheduled depth.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture")
local Plan = require("./Residence93Plan")
local Doors = require("./ResidenceDoorsPlan")
local Floor = require("./ResidenceFloorsPlan")
local Rooms = require("./ResidenceRooms")
local Upper = require("./Residence93StructurePlan")
local Shell = require("./ResidenceShell")
local Views = Shell.views()
local K, P, M = N.Kit, N.P, N.MetresPerStud
type Wall = Plan.Wall
type Door = Plan.Door
local trim = K.Detail.BRASS_LINE_D * M
local shadow = K.Detail.PANELLING_REVEAL * M
local base = K.Detail.SKIRTING_H * M
local both = table.freeze({ -1, 1 })
local channel = K.Detail.BRASS_LINE * M
local tolerance = K.Detail.JOINT_TOL * M
local clear = K.SeoulTowers.Finish.TowerClearGlass
-- Preserve visibility of transparent water behind the pool enclosure.
-- Refractive Glass hides it. Carry the facade tint on the clear substrate.
local inserts: { [Plan.Skin]: N.Finish } = table.freeze({
	[Plan.panel.wood] = P.Oak,
	[Plan.panel.walnut] = P.Walnut,
	[Plan.panel.smoke] = {
		clear[1],
		P.EclipseGlass[2],
		Transparency = P.EclipseGlass.Transparency,
		Reflectance = clear.Reflectance,
	},
})
local vertical = CFrame.Angles(math.pi / 2, 0, 0)
local decor = table.freeze({ decor = true })
local stock: { [Plan.Skin]: N.Finish } = table.freeze({
	Oak = P.OatmealLinen,
	[Plan.salon.skin] = P.Oak,
	Walnut = P.Walnut,
	Stone = P.Stone,
	Acoustic = P.CharcoalWool,
	Glass = clear,
	Slatted = P.Fin,
})
local names = table.freeze({
	kick = "Plinth",
	shadow = "Shadow",
	reveal = "Stringing",
	lining = "Lining",
	head = "Header",
	beam = "Transom",
	glazing = "LowIron",
	cheek = "Cheek",
	track = "Track",
	seam = "Reed",
	backing = "Backing",
	skin = "Absorber",
	seal = "GlazingSeal",
	screens = "LibraryScreens",
	foot = "SolePlate",
	field = "OakField",
})
local glass, felt, slatted = "Glass", "Acoustic", "Slatted"
local sealOptions = table.freeze({ decor = true, CastShadow = true })

-- Embed continuous, lapped flashings in the existing solid courses.
-- A narrow leg fits inside the wall. The wider return starts inside
-- the slab so the visible head and the glazing aperture are untouched.
local function perimeter(parent: Instance)
	local l, level = N.Plan, Rooms.galleryCeiling
	local function collar(name: string, outline: Rooms.Polygon, inset: number, width: number, lo: number, hi: number)
		local path = {}
		local bevel = inset * (math.sqrt(2) - 1)
		for _, p in outline do
			local u = p[1] - math.sign(p[1]) * (if math.abs(p[1]) == outline[3][1] then inset else bevel)
			local v = p[2] - math.sign(p[2]) * (if math.abs(p[2]) == outline[5][2] then inset else bevel)
			local x, y = N.xyz(u, v, 0)
			table.insert(path, { x, y })
		end
		local _, _, z0 = N.xyz(0, 0, lo)
		local _, _, z1 = N.xyz(0, 0, hi)
		local section = { across = width / M, z0 = z0, z1 = z1 }
		K.run(parent, name, path, section, P.Fin, { closed = true, decor = true, CastShadow = true })
	end
	local band = l.HallWall
	local top = (Upper.roof + K.Residence.ShellTop) / 2
	local foot = level - band / 2
	for _, w in Views do
		assert(w.head < foot, "Residence93Architecture: head above shell flashing")
	end
	collar("ShellUpstand", Rooms.innerGlass, Rooms.wall / 2, Rooms.wall - 2 * trim, foot, top)
	collar("ShellLap", Rooms.innerGlass, band / 2 + trim, band, level + trim, top - trim)
	collar("HallUpstand", l.Hall, band / 2, band - 2 * trim, foot, top)
	collar("HallLap", l.Hall, 0, band, level + trim, top - trim)
	collar("HallCrown", l.Hall, band / 2, band - 2 * trim, l.Ceiling - band / 2, (l.Ceiling + l.RoofTop) / 2)
end
local function uv(w: Wall, x: number, y: number): (number, number)
	return if w.alongV then w.at - y else x, if w.alongV then x else w.at + y
end

-- Only lap solid heads. End over the cheek of a permanent opening,
-- and omit any part opposite an upper gallery or the pool recess.
local function wallSeal(parent: Instance, w: Wall, first: number, last: number)
	local radius = w.depth / 4
	local function span(lo: number, hi: number)
		if hi - lo > tolerance then
			local u, v = uv(w, (lo + hi) / 2, 0)
			N.boxAt(
				parent,
				"CrownLap",
				u,
				v,
				w.top + shadow,
				hi - lo,
				2 * radius,
				4 * shadow,
				if w.alongV then 90 else 0,
				P.Fin,
				sealOptions
			)
		end
	end
	local intervals = { { first, last } }
	local function omit(u0: number, v0: number, u1: number, v1: number)
		local a, b = if w.alongV then u0 else v0, if w.alongV then u1 else v1
		if w.at + radius <= a or w.at - radius >= b then
			return
		end
		local from, to = if w.alongV then v0 else u0, if w.alongV then v1 else u1
		local keep = {}
		for _, interval in intervals do
			local lo, hi = interval[1], interval[2]
			if lo < from then
				table.insert(keep, { lo, math.min(hi, from) })
			end
			if hi > to then
				table.insert(keep, { math.max(lo, to), hi })
			end
		end
		intervals = keep
	end
	if w.top == Rooms.galleryCeiling then
		local pool = Rooms.byId.W01
		omit(pool.u0, pool.v0, pool.u1, pool.v1)
		for _, r in Upper.cuts do
			omit(r[1], r[2], r[3], r[4])
		end
	end
	for _, pair in intervals do
		span(pair[1], pair[2])
	end
end

-- An abutment vector follows the adjacent face at the chamfer. Shorten
-- each course by the same slope so that every exposed end is mitred.
local function abut(w: Wall, slope: number): { abut: number, across: { number } }?
	if slope == 0 then
		return nil
	end
	local a, b = N.xyz(0, 0, 0)
	local c, d = N.xyz(if w.alongV then 1 else slope, if w.alongV then slope else 1, 0)
	return { abut = 0, across = { c - a, d - b, 0 } }
end
local function member(
	parent: Instance,
	w: Wall,
	name: string,
	lo: number,
	hi: number,
	z0: number,
	z1: number,
	offset: number,
	depth: number,
	finish: N.Finish
)
	local start = if lo == w.lo then w.startSlope else 0
	local stop = if hi == w.hi then w.endSlope else 0
	if start == 0 and stop == 0 then
		local u, v = uv(w, (lo + hi) / 2, offset)
		N.boxAt(parent, name, u, v, (z0 + z1) / 2, hi - lo, depth, z1 - z0, if w.alongV then 90 else 0, finish)
		return
	end
	local y = if w.alongV then -offset else offset
	local u0, v0 = uv(w, lo + start * y, offset)
	local u1, v1 = uv(w, hi + stop * y, offset)
	local x0, y0, h0 = N.xyz(u0, v0, z0)
	local x1, y1, h1 = N.xyz(u1, v1, z1)
	K.run(
		parent,
		name,
		{ { x0, y0 }, { x1, y1 } },
		{ across = depth / M, z0 = h0, z1 = h1 },
		finish,
		{ start = abut(w, start), finish = abut(w, stop) }
	)
end

-- Inset panels around a continuous, opaque core. The
-- rounded returns and the open joints stay within the wall datum.
local function pads(parent: Instance, w: Wall, lo: number, hi: number, bottom: number, top: number)
	local oak = w.skin == Plan.salon.skin
	local panelled = w.skin == "Oak" or oak
	local pitch = if panelled then Floor.length * Floor.stave else 0.72
	local depth = if panelled then shadow else trim
	local count = math.max(1, math.round((hi - lo) / pitch))
	local step = (hi - lo) / count
	local joint = if panelled then Doors.gap else shadow
	local yaw = if w.alongV then 90 else 0
	member(parent, w, names.backing, lo, hi, bottom, top, 0, w.depth - 2 * depth, if oak then P.Oak else P.Fin)
	for _, side in both do
		local face = side * (w.depth - depth) / 2
		for i = 1, count do
			local u, v = uv(w, lo + (i - 0.5) * step, face)
			local cf = N.cf(u, v, (bottom + top) / 2, yaw) * vertical
			Form.place(
				parent,
				if oak then names.field elseif panelled then "LinenPanel" else names.skin,
				cf,
				step - joint,
				top - bottom,
				depth,
				depth,
				stock[w.skin]
			)
		end
	end
end

local function framed(w: Wall): boolean
	return w.skin == glass or inserts[w.skin] ~= nil
end

local function lining(
	parent: Instance,
	w: Wall,
	lo: number,
	hi: number,
	z0: number,
	z1: number,
	offset: number,
	depth: number
)
	local function course(name: string, a: number, b: number, finish: N.Finish)
		member(parent, w, name, lo, hi, a, b, offset, depth, finish)
	end
	local continuous = framed(w)
	local shoe = z0 + (if continuous then trim else base)
	local head = z1 - channel
	if continuous then
		course(names.kick, z0, shoe, P.Fin)
		course("SillGasket", shoe, shoe + shadow, P.Brass)
		local steps = math.max(1, math.ceil((hi - lo) / (2 * Floor.length * Floor.stave)))
		local pitch = (hi - lo) / steps
		for i = 1, steps do
			local a, b = lo + (i - 1) * pitch, lo + i * pitch
			if i < steps then
				member(parent, w, "GlazingBar", b - shadow, b, shoe + shadow, head, offset, depth, P.Fin)
				b -= shadow
			end
			member(parent, w, names.glazing, a, b, shoe + shadow, head, offset, depth, inserts[w.skin] or clear)
		end
		course("HeadGasket", head, z1 - trim, P.Fin)
	else
		course("Toe", z0, z0 + trim, P.Fin)
		course(names.kick, z0 + trim, shoe, P.BlackStone)
		course(names.reveal, shoe, shoe + shadow, P.Brass)
		local finish = stock[w.skin]
		local mitre = (w.startSlope ~= 0 and lo == w.lo) or (w.endSlope ~= 0 and hi == w.hi)
		if (w.skin == felt or w.skin == "Oak" or w.skin == Plan.salon.skin) and hi - lo > channel and not mitre then
			pads(parent, w, lo, hi, shoe + shadow, head)
		elseif w.skin == slatted then
			local back = depth - 2 * trim
			member(parent, w, names.backing, lo, hi, shoe + shadow, head, offset, back, P.Fin)
			for _, side in both do
				local face = offset + side * (depth - trim) / 2
				local pitch = base / 2
				local count = math.max(1, math.floor((hi - lo) / pitch))
				local step = (hi - lo) / count
				for i = 0, count - 1 do
					member(
						parent,
						w,
						names.skin,
						lo + i * step + shadow / 2,
						lo + (i + 1) * step - shadow / 2,
						shoe + shadow,
						head,
						face,
						trim,
						P.Walnut
					)
				end
			end
		else
			course("BaseCap", shoe + shadow, shoe + trim, P.Fin)
			course(names.lining, shoe + trim, head, finish)
		end
		course("Cornice", head, z1 - trim - shadow, if w.skin == "Stone" then P.BlackStone else P.Walnut)
		course("CrownBead", z1 - trim - shadow, z1 - trim, P.Brass)
	end
	course(names.shadow, z1 - trim, z1, P.Fin)
end

local function fixed(parent: Instance, w: Wall, lo: number, hi: number)
	if hi - lo <= tolerance then
		return
	end
	lining(parent, w, lo, hi, w.base + Floor.top, w.top, 0, w.depth)
end

local function pocket(parent: Instance, w: Wall, d: Door, edge: number, side: number)
	local endAt = edge + side * d.pocket
	local lo, hi = math.min(edge, endAt), math.max(edge, endAt)
	local cheek = shadow
	local thickness = if d.concealed then trim else cheek
	local margin = (w.depth - thickness) / 2
	local z0, z1 = w.base + Floor.top, w.base + d.head - Doors.gap
	local finish = if w.skin == felt then P.Walnut else inserts[w.skin] or stock[w.skin]
	for _, face in both do
		local y = face * margin
		if d.concealed then
			local gap = Doors.gap
			member(parent, w, names.cheek, lo, hi, z0, z1, y - face * gap / 2, thickness - gap, P.Fin)
			local count = math.max(1, math.round((hi - lo) / base))
			local pitch = (hi - lo) / count
			for i = 0, count - 1 do
				member(
					parent,
					w,
					names.seam,
					lo + i * pitch + gap / 2,
					lo + (i + 1) * pitch - gap / 2,
					z0,
					z1,
					face * (w.depth - gap) / 2,
					gap,
					P.Walnut
				)
			end
		else
			local a, b = if side == 1 then lo + trim else lo, if side == 1 then hi else hi - trim
			local x = if side == 1 then lo else b
			member(parent, w, "Jamb", x, x + trim, z0, z1, y, thickness, P.Fin)
			local shoe = z0 + (if framed(w) then trim else base)
			member(parent, w, "PocketKick", a, b, z0, shoe, y, thickness, P.BlackStone)
			member(parent, w, names.reveal, a, b, shoe, shoe + shadow, y, thickness, P.Brass)
			member(parent, w, names.cheek, a, b, shoe + shadow, z1, y, thickness, finish)
		end
		local lip = if side == 1 then lo else hi - shadow
		member(
			parent,
			w,
			names.reveal,
			lip,
			lip + shadow,
			z0,
			z1,
			face * (margin - thickness / 2 - Doors.gap / 2),
			Doors.gap,
			P.Fin
		)
	end
end

local function portal(parent: Instance, w: Wall, d: Door, lo: number, hi: number)
	if d.leaves == 0 then
		return
	end
	local z = w.base + d.head
	local header = inserts[w.skin] or stock[w.skin]
	local cap = if d.concealed then w.top else w.top - trim
	member(parent, w, names.head, lo, hi, z + channel, cap, 0, w.depth, header)
	if d.concealed then
		member(parent, w, names.beam, lo, hi, z, z + channel, 0, w.depth, header)
	else
		member(parent, w, names.shadow, lo, hi, cap, w.top, 0, w.depth, P.Fin)
		member(parent, w, names.beam, lo, hi, z, z + channel - shadow, 0, w.depth, P.Fin)
		member(parent, w, "HeadBead", lo, hi, z + channel - shadow, z + channel, 0, w.depth, P.Brass)
	end
	member(parent, w, names.track, lo, hi, z - Doors.gap, z, 0, w.depth - 2 * shadow, P.BlackStone)
	local left, right = d.centre - d.width / 2, d.centre + d.width / 2
	if d.side <= 0 then
		pocket(parent, w, d, left, -1)
	end
	if d.side >= 0 then
		pocket(parent, w, d, right, 1)
	end
end
-- At a clear window the wall must reach the inside glass, between
-- sill and blind pocket. Clip the fin to the clear portion of the bay
-- so a wall meeting a jamb only fills its exposed half.
type Seal = { lo: number, hi: number, edge: number, far: number, offset: number }
local function seal(w: Wall, opening: Shell.Window): Seal?
	local endAt = if w.alongV then Plan.faceV else Plan.faceU
	for _, sign in both do
		local edge = if sign > 0 then w.hi else w.lo
		if math.abs(edge - sign * endAt) > tolerance then
			continue
		end
		local face = if w.alongV then (if sign > 0 then 5 else 1) else (if sign > 0 then 3 else 7)
		local centre = (if w.alongV then -sign else sign) * w.at
		local a, b = math.max(opening.lo, centre - w.depth / 2), math.min(opening.hi, centre + w.depth / 2)
		if opening.face == face and b - a > tolerance then
			return {
				lo = a,
				hi = b,
				edge = edge,
				far = edge + sign * Rooms.wall,
				offset = sign * ((a + b) / 2 - centre),
			}
		end
	end
	return nil
end
local function glazing(parent: Instance, w: Wall)
	for _, opening in Views do
		local cut = seal(w, opening)
		if cut then
			member(
				parent,
				w,
				names.seal,
				math.min(cut.edge, cut.far),
				math.max(cut.edge, cut.far),
				opening.sill,
				opening.head,
				cut.offset,
				cut.hi - cut.lo,
				P.Fin
			)
		end
	end
end
-- Fit the room side of the retained openings without cutting their
-- existing frames. The face station is measured on the glazing polygon.
local function windows(m: Instance)
	local ring = Rooms.innerGlass
	for _, w in Views do
		local p, q = ring[w.face], ring[w.face % #ring + 1]
		local u, v = (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
		local yaw = math.deg(math.atan2(q[2] - p[2], q[1] - p[1]))
		local function rail(name: string, x: number, z: number, width: number, height: number, finish: N.Finish)
			local a, b = F.offset(u, v, yaw, x, Rooms.wall + Doors.gap / 2)
			local cf = N.cf(a, b, z, yaw) * vertical
			Form.place(m, name, cf, width, height, Doors.gap, shadow / 2, finish, decor)
		end
		-- Blind end fittings and the stop bars stay outside the light.
		for _, side in both do
			local x = if side < 0 then w.lo - shadow else w.hi + shadow
			rail("RevealBead", x, (w.sill + w.head) / 2, shadow, w.head - w.sill, P.Brass)
			rail("BlindBracket", x, w.head + channel / 2, channel, channel, P.BlackStone)
			rail("SillReturn", x - side * channel, w.sill - shadow, channel, shadow, P.Brass)
		end
	end
end

-- The architrave takes a raised walnut key over each axis. Leave
-- the original reveal and the full six metres between returns clear.
local function arches(m: Instance)
	local l = N.Plan
	local width, h = l.AxisWidth, l.AxisHead
	local post = 2 * channel
	for _, hand in both do
		for _, yaw in { 0, 90 } do
			local wall = (if yaw == 0 then l.Hall[5][2] else l.Hall[3][1]) - l.HallWall
			local sign = if yaw == 0 then hand else -hand
			local function face(x: number, y: number, z: number): CFrame
				local u, v = F.offset(0, 0, yaw, x, sign * (wall - y))
				return N.cf(u, v, z, yaw) * vertical
			end
			for _, side in both do
				local x = side * (width + post) / 2
				Form.place(m, "CasingFoot", face(x, trim, base / 2), post, base, 2 * trim, shadow, P.BlackStone, decor)
				local z = (h + base) / 2
				Form.place(m, "JambPlate", face(x, shadow, z), post, h - base, trim, trim, P.Walnut, decor)
				Form.rimAt(
					m,
					"Casing",
					face(x, trim + shadow / 2, z),
					post - 2 * shadow,
					h - base - 2 * trim,
					shadow,
					trim,
					shadow,
					P.Brass
				)
			end
			local z = h + post / 2
			Form.place(m, "CasingHead", face(0, shadow, z), width + 2 * post, post, trim, trim, P.Walnut, decor)
			Form.place(
				m,
				"CasingInlay",
				face(0, trim + shadow / 2, z),
				width,
				shadow,
				shadow,
				shadow / 2,
				P.Brass,
				decor
			)
			Form.place(m, "ArchKey", face(0, 2 * trim, z), 2 * post, post, trim, trim, P.Fin, decor)
			Form.rimAt(
				m,
				"KeyBezel",
				face(0, 2 * trim + shadow + shadow / 2, z),
				post,
				post - 2 * shadow,
				shadow,
				trim,
				shadow,
				P.Brass
			)
		end
	end
end

-- Two-piece glass clamps seated above the retained bronze channels.
-- The first two goings beside each stair newel are solid returns.
local function rails(m: Instance)
	local l, d = N.Plan, K.Detail
	local s, r = l.Stair, l.Ring
	local shoe = d.SHOE_D * M
	local panel = d.GLASS_T * M
	local crown = d.SHOE_H * M + base / 2 + 2 * trim
	local function clamp(u: number, v: number, z: number, yaw: number)
		for _, side in both do
			local function face(depth: number): CFrame
				local x, y = F.offset(u, v, yaw, 0, side * (panel / 2 + depth))
				return N.cf(x, y, z + crown, yaw) * vertical
			end
			Form.place(m, "Saddle", face(shadow / 2), channel, base, shadow, trim, P.Fin, decor)
			Form.place(m, "Rose", face(shadow * 1.5), 2 * trim, 2 * trim, shadow, trim, P.Brass, decor)
			Form.place(m, "Pin", face(2 * shadow + Doors.gap / 2), trim, trim, Doors.gap, shadow, P.BlackStone, decor)
		end
	end
	local function stations(a: number, b: number, place: (number) -> ())
		local count = math.ceil((b - a) / (Floor.length * Floor.stave))
		for i = 1, count do
			place(a + (b - a) * (i - 0.5) / count)
		end
	end
	for _, side in both do
		stations(-r.halfU + shoe, r.halfU - shoe, function(x)
			clamp(x, side * (r.halfV - shoe / 2), l.Arrival, 0)
		end)
		for _, hand in both do
			stations(s.halfV, r.halfV - shoe, function(y)
				clamp(hand * (r.halfU - shoe / 2), side * y, l.Arrival, 90)
			end)
			local function flight(a: number, b: number, high: number, low: number)
				stations(a, b, function(x)
					clamp(hand * x, side * (s.clearHalfV + shoe / 2), high + (low - high) * (x - a) / (b - a), 0)
				end)
			end
			local skip = 2 / math.ceil((l.Arrival - s.landingH) / (K.Plan.STAIR_RISER * M / 2))
			flight(
				r.halfU + (s.landingStartU - r.halfU) * skip,
				s.landingStartU,
				l.Arrival + (s.landingH - l.Arrival) * skip,
				s.landingH
			)
			flight(s.landingStartU, s.landingEndU, s.landingH, s.landingH)
			flight(s.landingEndU, s.footU, s.landingH, 0)
		end
	end
end

-- Freestanding dividers with radiused ends and matched oak faces. The
-- continuous walnut core carries the joinery, with no tie into the ceiling.
local function screens(parent: Instance): Model
	local m, flush = K.chunk(names.screens)
	local spec = Plan.screens
	local v, height = spec.v, spec.height
	local foot = Floor.top + base
	local function run(lo: number, hi: number)
		local u, width = (lo + hi) / 2, hi - lo
		local depth = spec.depth - 2 * shadow
		local function layer(name: string, d: number, bottom: number, top: number, finish: N.Finish)
			Form.rounded(m, name, u, v, width, d, bottom, top, 0, trim, finish)
		end
		layer(names.kick, depth, Floor.top, foot - shadow, P.Fin)
		layer(names.reveal, spec.depth, foot - shadow, foot, P.Brass)
		layer(names.backing, depth, foot, height - trim, P.Walnut)
		layer("Capping", spec.depth, height - trim, height, P.Walnut)
		local bays = math.ceil(width / (2 * Floor.length * Floor.stave))
		local pitch = (width - 2 * trim) / bays
		local h = height - trim - foot
		for i = 1, bays do
			local x = lo + trim + pitch * (i - 0.5)
			for _, face in both do
				local y = v + face * (depth + shadow) / 2
				local cf = N.cf(x, y, foot + h / 2) * vertical
				Form.place(m, names.field, cf, pitch - 2 * trim, h - 2 * trim, shadow, base, P.Oak, decor)
			end
		end
	end
	local inner, outer = spec.side - spec.passage / 2, spec.side + spec.passage / 2
	local axis = N.Plan.AxisWidth / 2
	run(Plan.rooms.Library.u0, -outer)
	run(-inner, -axis)
	run(axis, inner)
	run(outer, Plan.rooms.Library.u1)
	return flush(parent)
end

-- Roof laps have a separate owner. Replacing a closed stack with a
-- continuous wall leaves its existing full-span lap in place.
local function partition(parent: Instance, w: Wall, seals: Instance?): Model
	local panel, flush = K.chunk(w.name)
	local cursor = w.lo
	local start = w.lo + math.abs(w.startSlope) * w.depth / 4
	for _, d in w.doors do
		local lo, hi = Plan.recess(d)
		assert(
			lo >= cursor - tolerance and hi <= w.hi + tolerance,
			"Residence93Architecture: blocked recess " .. d.name
		)
		fixed(panel, w, cursor, lo)
		portal(panel, w, d, lo, hi)
		if seals and d.leaves == 0 then
			wallSeal(seals, w, start, lo)
			start = hi
		end
		cursor = hi
	end
	fixed(panel, w, cursor, w.hi)
	if w.name == Plan.salon.track and w.skin == Plan.salon.skin then
		local foot = Plan.salon.foot
		member(panel, w, names.foot, foot.lo, foot.hi, w.base, w.base + Floor.top, 0, w.depth, P.Fin)
	end
	if seals then
		wallSeal(seals, w, start, w.hi - math.abs(w.endSlope) * w.depth / 4)
	end
	glazing(panel, w)
	return K.structural(flush(parent))
end

local function build(parent: Instance)
	local retained, close = K.chunk("RetainedTrim")
	windows(retained)
	arches(retained)
	rails(retained)
	K.structural(close(parent))
	local seals, finish = K.chunk("RoofJunctions")
	perimeter(seals)
	for _, w in Plan.walls do
		partition(parent, w, seals)
	end
	K.structural(finish(parent))
	screens(parent)
end
return table.freeze({
	build = build,
	partition = partition,
	names = names,
	inserts = inserts,
	screens = screens,
	seal = seal,
})
