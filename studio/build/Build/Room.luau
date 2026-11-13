--!strict
-- MOONLIGHT's walls as a room of GUST (brief 66 answer 21.23; the spec is docs/detail-notes/66/gust-room.html's DATA,
-- written out in docs/detail-notes/66/gust-room-design.md sections 3 to 6, and its near-view detail, section 15 and
-- DATA.detail, brief 66 21.30): the cladding's constructor, and the shared surface it and Build/RoomSteps build on. Values are Kit.Room's and Plan's, names Kit.Room.Names', finishes
-- Kit.Room.Finish's roles.
-- A piece is a PartSpec, plain data in plate terms: a box, or a Kit.run run (Kit.Joint.plan's points, section and
-- options); its element (the Model it builds into, a Kit.Room.Names.Model value or a caps name), its part name
-- (Kit.Room.Names.Part), its finish role, whether it casts a shadow, whether it is structure (Kit.structural) and
-- whether it is a Seat; a box may face out of a face (`facing`: a Seat's front, the way a sitter looks), built turned
-- by that face's yaw (Kit.boxAt), else unturned; a decor piece (`decor`) is built with collision and touch off
-- (Kit.finish's decor). A run whose members belong to different elements (the cap's closed loop) lists each built
-- part's element in `split`, Kit.run's order, its first entry the spec's own element. Spec functions are pure;
-- Room.write builds specs into a folder, one chunk (Kit.chunk) per element, in first-seen order.
-- Faces: a face is the plate side S, N, W or E. Along it, a runs with plate x on S and N and with plate y on W and E;
-- d is depth in from that side's plate edge, negative outside the plate; z is on the datum. Room.loop's members run
-- S, E, N, W (Room.LOOP_FACES).
-- Keep-outs (design section 3) are reserved first: Kit.Room.KeepOut's volumes and the view glass (the space between the
-- plate edge and each pane of every facade line, between the sill's top and the head's underside), so a piece placed
-- against them clears by construction and Room.specs only asserts it (every piece inside the plate's volume and clear of
-- the rest, by Room.overlaps). The declared contacts: the near-view detail's strips and plates that stand Kit.Room.Proud
-- out of the plate's face (kjoint, capjoint's face strips, bandplate; design section 15 "Declared stand-outs") are
-- asserted less that stand-out, by part name (Room.Declared, b6's ruling: each class's exact overreach, so a piece
-- past by more still fails); capjoint's face strips on W and N west stand in the steps'
-- keep-out by the same stand-out.
--   Room.Face, Room.Role                                -- the faces, and the finish roles (Kit.Room.Finish's keys)
--   Room.LOOP_FACES                                     -- the faces of Room.loop's members, in order
--   Room.faceBox(face, a0, a1, d0, d1, z0, z1) -> Box   -- a plate box on a face
--   Room.facePoint(face, a, d) -> Point                 -- a plate point {x, y} on a face
--   Room.loop(d) -> {Point}                             -- the closed loop d in from the plate edge
--   Room.lines(origin, pitch, a0, a1) -> {number}       -- origin + pitch * k within a0..a1
--   Room.cut(a0, a1, gaps) -> {Span}                    -- a0..a1 less the gaps {lo, hi}, in order
--   Room.spans(a0, a1, centres, w) -> {Span}            -- a0..a1 less a gap w wide on each centre
--   Room.viewGlass() -> {Volume}                        -- the view glass keep-outs
--   Room.keepOuts() -> {Volume}                         -- Kit.Room.KeepOut's volumes, then the view glass
--   Room.overlaps(a, b) -> boolean                      -- two boxes share volume beyond float tolerance
--   Room.outward(b, face, by) -> Box                    -- b with its side out of face moved out by `by` (in if < 0)
--   Room.bounds(spec) -> {Box}                          -- a spec's box, or the bounds of each piece of its run
--   Room.Declared: {[string]: number}                   -- the declared contacts: part name -> overreach past the plate
--   Room.capsName(lineName) -> string                   -- a frame caps element's Model name (Facade line names)
--   Room.elementNames() -> {[string]: boolean}          -- every Room element's Model name, for Snapshot.elements
--   Room.elements(specs) -> {Element}                   -- the specs by element, in first-seen order
--   Room.fingerprint(element) -> number                 -- the checksum of the element's sorted spec lines
--   Room.write(f, specs) -> {Instance}                  -- builds specs into folder f, one chunk per element
--   Room.base(), Room.band(), Room.caps(), Room.upper() -> {PartSpec}   -- the cladding, one package each
--   Room.detail() -> {PartSpec}                         -- its near-view detail: kjoint, capjoint, bandplate
--   Room.specs() -> {PartSpec}                          -- the five, in that order, asserted against the keep-outs
--   Room.build(f) -> {Instance}                         -- Systems.Room: Room.write(f, Room.specs())
-- Allocation: each call builds its tables. State: none. ModuleScript at ServerStorage.DalbitBuild.Build.Room. Mirror of
-- studio/build/Build/Room.luau.
local Kit = require("../Kit")
local Facade = require("./Facade")
local Snapshot = require("../Snapshot")

local Plan, D, R = Kit.Plan, Kit.Detail, Kit.Room

export type Face = "S" | "N" | "W" | "E"
export type Role = "Stone" | "Joint" | "Steel" | "Oak" | "Glow" | "Fixing"
export type Point = Facade.Point
export type Span = { number }
export type Box = { x0: number, y0: number, z0: number, x1: number, y1: number, z1: number }
export type Volume = { id: string, x0: number, y0: number, z0: number, x1: number, y1: number, z1: number }
-- A Kit.run run: Kit.Joint.plan's points, section and options (no cornerFinish: a run's corners take its own role)
export type Run = { points: { Point }, section: Facade.Section, opts: Facade.RunOpts, split: { string }? }
export type PartSpec = {
	element: string,
	name: string,
	role: Role,
	shadow: boolean,
	structural: boolean,
	seat: boolean?,
	facing: Face?,
	decor: boolean?,
	box: Box?,
	run: Run?,
}
export type Element = { name: string, pieces: { PartSpec } }

local Room = {}

local FACE: { S: Face, N: Face, W: Face, E: Face } = { S = "S", N = "N", W = "W", E = "E" }
Room.Face = table.freeze(FACE)
local ROLE: { Stone: Role, Joint: Role, Steel: Role, Oak: Role, Glow: Role, Fixing: Role } =
	{ Stone = "Stone", Joint = "Joint", Steel = "Steel", Oak = "Oak", Glow = "Glow", Fixing = "Fixing" }
Room.Role = table.freeze(ROLE)
local LOOP_FACES: { Face } = { FACE.S, FACE.E, FACE.N, FACE.W }
Room.LOOP_FACES = table.freeze(LOOP_FACES)

-- float tolerance in studs
local EPS = 1e-6
-- Facade's axis name for a line along plan x
local AXIS_X = "x"
-- the class of a seat pad's part
local SEAT_CLASS = "Seat"
-- the plan yaw (Kit.yaw's degrees) that turns an unturned part's front (plan north) out of each face
local FACING_YAW: { [string]: number } = { N = 0, W = 90, S = 180, E = -90 }
-- a view glass volume's id prefix, before its Facade line's name and pane number
local VIEW_GLASS = "ViewGlass"
-- a decor spec's token in its fingerprint line (absent on every other spec, so their lines stay as they are)
local DECOR = "decor"

local function box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): Box
	return { x0 = x0, y0 = y0, z0 = z0, x1 = x1, y1 = y1, z1 = z1 }
end

function Room.faceBox(face: Face, a0: number, a1: number, d0: number, d1: number, z0: number, z1: number): Box
	local p = Plan.PLATE
	if face == FACE.S then
		return box(a0, d0, z0, a1, d1, z1)
	elseif face == FACE.N then
		return box(a0, p - d1, z0, a1, p - d0, z1)
	elseif face == FACE.W then
		return box(d0, a0, z0, d1, a1, z1)
	end
	return box(p - d1, a0, z0, p - d0, a1, z1)
end

function Room.facePoint(face: Face, a: number, d: number): Point
	local p = Plan.PLATE
	if face == FACE.S then
		return { a, d }
	elseif face == FACE.N then
		return { a, p - d }
	elseif face == FACE.W then
		return { d, a }
	end
	return { p - d, a }
end

function Room.loop(d: number): { Point }
	local p = Plan.PLATE
	return { { d, d }, { p - d, d }, { p - d, p - d }, { d, p - d } }
end

function Room.lines(origin: number, pitch: number, a0: number, a1: number): { number }
	local out: { number } = {}
	local k = math.ceil((a0 - origin) / pitch - EPS)
	while origin + k * pitch <= a1 + EPS do
		table.insert(out, origin + k * pitch)
		k += 1
	end
	return out
end

function Room.cut(a0: number, a1: number, gaps: { Span }): { Span }
	local sorted = table.clone(gaps)
	table.sort(sorted, function(p: Span, q: Span): boolean
		return p[1] < q[1]
	end)
	local out: { Span } = {}
	local pos = a0
	for _, g in sorted do
		if g[1] > pos + EPS and pos < a1 - EPS then
			table.insert(out, { pos, math.min(g[1], a1) })
		end
		pos = math.max(pos, g[2])
	end
	if pos < a1 - EPS then
		table.insert(out, { pos, a1 })
	end
	return out
end

function Room.spans(a0: number, a1: number, centres: { number }, w: number): { Span }
	local gaps: { Span } = {}
	for _, c in centres do
		table.insert(gaps, { c - w / 2, c + w / 2 })
	end
	return Room.cut(a0, a1, gaps)
end

-- The plate side a facade line faces, and its distance in from that side's edge.
local function lineFace(line: Facade.BayLine): (Face, number)
	if line.axis == AXIS_X then
		if line.outward < 0 then
			return FACE.S, line.c
		end
		return FACE.N, Plan.PLATE - line.c
	end
	if line.outward < 0 then
		return FACE.W, line.c
	end
	return FACE.E, Plan.PLATE - line.c
end

-- A facade line's options, or none.
local function optsOf(line: Facade.BayLine): Facade.BayOpts
	return if line.opts ~= nil then line.opts else {}
end

-- A facade line's bays built z0..z1 as Envelope builds them (Facade.bayRuns with the line's corner options), no fins.
local function lineBays(line: Facade.BayLine, z0: number, z1: number): Facade.Bays
	local o = optsOf(line)
	return Facade.bayRuns(line, z0, z1, z0, z1, {
		noFins = true,
		cornerA0 = o.cornerA0,
		cornerA1 = o.cornerA1,
		postA0 = o.postA0,
		postA1 = o.postA1,
	})
end

-- The facade's two sets of lines: each with the levels Envelope builds it between and its frame caps' levels.
type FacadeSet = { lines: { Facade.BayLine }, z0: number, z1: number, caps: Span }
local function facadeSets(): { FacadeSet }
	return {
		{ lines = Facade.mainLines(), z0 = Plan.Z_MAIN, z1 = Plan.Z_SOFFIT, caps = R.Caps.Main },
		{ lines = Facade.lowerLines(), z0 = Plan.Z_LOWER, z1 = Plan.Z_LOWER_CEIL, caps = R.Caps.Lower },
	}
end

-- The view glass of one facade line built z0..z1: one volume per pane, between its posts (and the meeting line's corner
-- posts), from the plate edge to the glass's outer face, between the sill's top and the head's underside.
local function linePanes(out: { Volume }, line: Facade.BayLine, z0: number, z1: number)
	local o = optsOf(line)
	local h = D.MULLION_D / 2
	local gaps: { Span } = {}
	for _, post in lineBays(line, z0, z1).posts do
		local b = post.box
		if line.axis == AXIS_X then
			table.insert(gaps, { b[1], b[4] })
		else
			table.insert(gaps, { b[2], b[5] })
		end
	end
	if o.cornerA0 == true then
		table.insert(gaps, { line.a0 - h, line.a0 + h })
	end
	if o.cornerA1 == true then
		table.insert(gaps, { line.a1 - h, line.a1 + h })
	end
	local face: Face, dist: number = lineFace(line)
	local name = if line.name ~= nil then line.name else ""
	for i, s in Room.cut(line.a0, line.a1, gaps) do
		local b = Room.faceBox(face, s[1], s[2], 0, dist - D.GLASS_T / 2, z0 + D.MULLION, z1 - D.MULLION)
		table.insert(out, {
			id = VIEW_GLASS .. name .. "_" .. i,
			x0 = b.x0,
			y0 = b.y0,
			z0 = b.z0,
			x1 = b.x1,
			y1 = b.y1,
			z1 = b.z1,
		})
	end
end

function Room.viewGlass(): { Volume }
	local out: { Volume } = {}
	for _, set in facadeSets() do
		for _, l in set.lines do
			linePanes(out, l, set.z0, set.z1)
		end
	end
	return out
end

function Room.keepOuts(): { Volume }
	local out: { Volume } = {}
	local ids: { string } = {}
	for id in R.KeepOut do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local v = R.KeepOut[id]
		table.insert(out, { id = id, x0 = v[1], y0 = v[2], z0 = v[3], x1 = v[4], y1 = v[5], z1 = v[6] })
	end
	for _, v in Room.viewGlass() do
		table.insert(out, v)
	end
	return out
end

function Room.overlaps(a: Box, b: Box): boolean
	return a.x0 < b.x1 - EPS
		and b.x0 < a.x1 - EPS
		and a.y0 < b.y1 - EPS
		and b.y0 < a.y1 - EPS
		and a.z0 < b.z1 - EPS
		and b.z0 < a.z1 - EPS
end

function Room.outward(b: Box, face: Face, by: number): Box
	local t = table.clone(b)
	if face == FACE.S then
		t.y0 -= by
	elseif face == FACE.N then
		t.y1 += by
	elseif face == FACE.W then
		t.x0 -= by
	else
		t.x1 += by
	end
	return t
end

function Room.capsName(lineName: string): string
	return R.Names.CapsPrefix .. lineName
end

function Room.elementNames(): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, name in R.Names.Model do
		out[name] = true
	end
	for _, lines in { Facade.mainLines(), Facade.lowerLines() } do
		for _, l in lines do
			if l.name ~= nil then
				out[Room.capsName(l.name)] = true
			end
		end
	end
	return out
end

-- Every element a spec builds into: its own, and each of its run's split elements.
local function elementsOf(s: PartSpec): { string }
	local run = s.run
	if run ~= nil and run.split ~= nil then
		return run.split
	end
	return { s.element }
end

function Room.elements(specs: { PartSpec }): { Element }
	local out: { Element } = {}
	local byName: { [string]: Element } = {}
	for _, s in specs do
		local seen: { [string]: boolean } = {}
		for _, name in elementsOf(s) do
			if not seen[name] then
				seen[name] = true
				local e = byName[name]
				if e == nil then
					e = { name = name, pieces = {} }
					byName[name] = e
					table.insert(out, e)
				end
				table.insert(e.pieces, s)
			end
		end
	end
	return out
end

local function num(v: number): string
	local s = string.format("%.3f", v)
	if s == "-0.000" then
		s = "0.000"
	end
	return s
end

-- A plain value's text: numbers rounded as Snapshot's, tables by sorted key, so equal specs read the same.
local function encode(v: unknown): string
	if type(v) == "number" then
		return num(v)
	elseif type(v) == "string" then
		return v
	elseif type(v) == "boolean" then
		return tostring(v)
	elseif type(v) == "table" then
		local pairsOf: { { string } } = {}
		for k, x in v :: { [unknown]: unknown } do
			table.insert(pairsOf, { tostring(k), encode(x) })
		end
		table.sort(pairsOf, function(p: { string }, q: { string }): boolean
			return p[1] < q[1]
		end)
		local parts: { string } = {}
		for _, p in pairsOf do
			table.insert(parts, p[1] .. "=" .. p[2])
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	error("Room: a spec holds a " .. type(v) .. ", not plain data")
end

local function lineOf(s: PartSpec): string
	local fields = {
		s.element,
		s.name,
		s.role,
		tostring(s.shadow),
		tostring(s.structural),
		tostring(s.seat == true),
		if s.facing ~= nil then s.facing else "-",
		if s.box ~= nil then encode(s.box) else "-",
		if s.run ~= nil then encode(s.run) else "-",
	}
	if s.decor == true then
		table.insert(fields, DECOR)
	end
	return table.concat(fields, " ")
end

function Room.fingerprint(e: Element): number
	local lines: { string } = {}
	for _, s in e.pieces do
		table.insert(lines, lineOf(s))
	end
	table.sort(lines)
	return Snapshot.sum(table.concat(lines, "\n") .. "\n")
end

local function finishOf(role: Role): Facade.Finish
	local finish = R.Finish[role]
	assert(finish ~= nil, "Room: no finish for the role " .. role)
	return finish
end

-- Kit.run's options for a run: Kit.Joint.plan's, and the shadow Kit.finish applies.
local function runOpts(o: Facade.RunOpts, shadow: boolean, decor: boolean?): { [string]: unknown }
	assert(o.cornerFinish == nil, "Room: a run's corners take its own role, not a cornerFinish")
	return {
		closed = o.closed,
		start = o.start,
		finish = o.finish,
		corner = o.corner,
		through = o.through,
		CastShadow = shadow,
		decor = if decor == true then true else nil,
	}
end

-- A box spec's part: unturned, or turned out of its facing (the plan sizes swapped on a quarter turn).
local function boxPart(m: Instance, s: PartSpec, b: Box, finish: Facade.Finish): Instance
	local opts = {
		CastShadow = s.shadow,
		className = if s.seat == true then SEAT_CLASS else nil,
		decor = if s.decor == true then true else nil,
	}
	local facing = s.facing
	if facing == nil then
		return Kit.box(m, s.name, b.x0, b.y0, b.z0, b.x1, b.y1, b.z1, finish, opts)
	end
	local yaw = FACING_YAW[facing]
	local sx, sy = b.x1 - b.x0, b.y1 - b.y0
	if yaw % 180 ~= 0 then
		sx, sy = sy, sx
	end
	local cx, cy, cz = (b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2, (b.z0 + b.z1) / 2
	return Kit.boxAt(m, s.name, cx, cy, cz, sx, sy, b.z1 - b.z0, yaw, finish, opts)
end

function Room.write(f: Instance, specs: { PartSpec }): { Instance }
	local models: { [string]: Instance } = {}
	local flushes: { (Instance) -> Instance } = {}
	local function modelFor(name: string): Instance
		local m: Instance? = models[name]
		if m == nil then
			local made, flush = Kit.chunk(name)
			models[name] = made
			table.insert(flushes, flush)
			return made
		end
		return m
	end
	for _, s in specs do
		local finish = finishOf(s.role)
		local b, run = s.box, s.run
		local made: { Instance } = {}
		if b ~= nil and run == nil then
			table.insert(made, boxPart(modelFor(s.element), s, b, finish))
		elseif run ~= nil and b == nil and s.seat ~= true and s.facing == nil then
			made = Kit.run(
				modelFor(s.element),
				s.name,
				run.points,
				run.section,
				finish,
				runOpts(run.opts, s.shadow, s.decor)
			)
			local split = run.split
			if split ~= nil then
				assert(split[1] == s.element, "Room: run " .. s.name .. "'s split does not start with its element")
				assert(#made == #split, "Room: run " .. s.name .. " built " .. #made .. " parts for " .. #split)
				for i, p in made do
					p.Parent = modelFor(split[i])
				end
			end
		else
			error("Room: spec " .. s.name .. " in " .. s.element .. " is not one box or one plain run")
		end
		if s.structural then
			for _, p in made do
				Kit.structural(p)
			end
		end
	end
	local out: { Instance } = {}
	for _, flush in flushes do
		table.insert(out, flush(f))
	end
	return out
end

local MODEL, PART = R.Names.Model, R.Names.Part
-- each face's element of the cap, and of the upper band's battens
local CAP_OF: { [Face]: string } =
	{ [FACE.S] = MODEL.CapS, [FACE.N] = MODEL.CapN, [FACE.W] = MODEL.CapW, [FACE.E] = MODEL.CapE }
local UPPER_OF: { [Face]: string } =
	{ [FACE.S] = MODEL.UpperS, [FACE.N] = MODEL.UpperN, [FACE.W] = MODEL.UpperW, [FACE.E] = MODEL.UpperE }
-- the index of plan x and of plan y in a plan point {x, y} and in a box's near corner {x0, y0, z0, x1, y1, z1}, and
-- how far on the same axis's far side is
local PX, PY, FAR = 1, 2, 3

-- A box piece of the cladding (structure).
local function boxPiece(element: string, name: string, role: Role, shadow: boolean, b: Box): PartSpec
	return { element = element, name = name, role = role, shadow = shadow, structural = true, box = b }
end

-- A closed loop round the plate (Room.loop), d0..d1 in from the plate edge and z0..z1 high, its corners butted by
-- Kit.Joint (structure); split names each member's element, in Room.LOOP_FACES order.
local function loopPiece(
	element: string,
	name: string,
	role: Role,
	shadow: boolean,
	d0: number,
	d1: number,
	z: Span,
	split: { string }?
): PartSpec
	return {
		element = element,
		name = name,
		role = role,
		shadow = shadow,
		structural = true,
		run = {
			points = Room.loop((d0 + d1) / 2),
			section = { across = d1 - d0, z0 = z[1], z1 = z[2] },
			opts = { closed = true },
			split = split,
		},
	}
end

-- The faces with a stone base: each face's element, its kerb's span along the face and its field's (the courses and
-- the horizontal joint). The south kerb runs through both corners and the north kerb through the north-east one, from
-- the north steps' end; the east kerb stops on their backs. The fields stop on the quoins at the east corners.
type BaseRun = { face: Face, element: string, kerb: Span, field: Span }
local function baseRuns(): { BaseRun }
	local p, c, n = Plan.PLATE, R.CladIn, R.Steps.NorthRun[2]
	return {
		{ face = FACE.S, element = MODEL.BaseS, kerb = { 0, p }, field = { 0, p - c } },
		{ face = FACE.E, element = MODEL.BaseE, kerb = { c, p - c }, field = { c, p - c } },
		{ face = FACE.N, element = MODEL.BaseN, kerb = { n, p }, field = { n, p - c } },
	}
end

-- One face's base: the kerb, the two courses between the joint lines with a joint strip on each line in each course,
-- and the horizontal joint between the courses.
local function baseFace(out: { PartSpec }, r: BaseRun)
	local f: Face = r.face
	local B, e, c = R.Base, r.element, R.CladIn
	local a0, a1 = r.field[1], r.field[2]
	local joint, hw = R.FieldIn + R.JointSet, R.JointW / 2
	table.insert(
		out,
		boxPiece(e, PART.Kerb, ROLE.Stone, true, Room.faceBox(f, r.kerb[1], r.kerb[2], 0, c, B.Kerb[1], B.Kerb[2]))
	)
	local lines = Room.lines(R.Joint.Origin, R.Joint.Pitch, a0, a1)
	for _, z in B.Courses do
		for _, s in Room.spans(a0, a1, lines, R.JointW) do
			table.insert(
				out,
				boxPiece(e, PART.Course, ROLE.Stone, true, Room.faceBox(f, s[1], s[2], R.FieldIn, c, z[1], z[2]))
			)
		end
		for _, a in lines do
			table.insert(
				out,
				boxPiece(e, PART.VJoint, ROLE.Joint, false, Room.faceBox(f, a - hw, a + hw, joint, c, z[1], z[2]))
			)
		end
	end
	table.insert(
		out,
		boxPiece(e, PART.HJoint, ROLE.Joint, false, Room.faceBox(f, a0, a1, joint, c, B.HJoint[1], B.HJoint[2]))
	)
end

-- The base: the kerb, the two stone courses with their joints on the south, east and north faces, the quoins at the
-- east corners, and the cap round the plate (design section 4: kerb, course, vjoint, hjoint, quoin, cap).
function Room.base(): { PartSpec }
	local out: { PartSpec } = {}
	for _, r in baseRuns() do
		baseFace(out, r)
	end
	-- the quoins: CladIn square, filling each east corner to the plate edge on both faces, kerb to cap
	local p, c, B = Plan.PLATE, R.CladIn, R.Base
	local z0, z1 = B.Courses[1][1], B.Courses[#B.Courses][2]
	for _, s in { { 0, c }, { p - c, p } } do
		table.insert(
			out,
			boxPiece(MODEL.BaseE, PART.Quoin, ROLE.Stone, true, Room.faceBox(FACE.E, s[1], s[2], 0, c, z0, z1))
		)
	end
	local split: { string } = {}
	for _, f: Face in LOOP_FACES do
		table.insert(split, CAP_OF[f])
	end
	table.insert(out, loopPiece(split[1], PART.Cap, ROLE.Stone, true, 0, c, B.Cap, split))
	return out
end

-- The main slab's steel band (band).
function Room.band(): { PartSpec }
	return { loopPiece(MODEL.Band, PART.Band, ROLE.Steel, true, 0, R.CladIn, R.Band) }
end

-- A cap CapT thick on one side of a post's plan box {x0, y0, z0, x1, y1, z1}, over that side's whole width, z0..z1:
-- the side across plan axis i (PX or PY), toward sign.
local function capOn(b: { number }, i: number, sign: number, z: Span): Box
	local lo, hi = { b[PX], b[PY] }, { b[PX + FAR], b[PY + FAR] }
	if sign < 0 then
		hi[i] = lo[i]
		lo[i] -= R.CapT
	else
		lo[i] = hi[i]
		hi[i] += R.CapT
	end
	return box(lo[PX], lo[PY], z[1], hi[PX], hi[PY], z[2])
end

-- The two caps of a corner post as one Kit.run round its corner arris: the cap on the line's outer face runs through
-- the arris and the cap on the post's end face (toward sign along the line) stops on it.
local function postCaps(element: string, line: Facade.BayLine, b: { number }, sign: number, z: Span): PartSpec
	local across = if line.axis == AXIS_X then PY else PX
	local along = if across == PX then PY else PX
	local h = R.CapT / 2
	local outer = if line.outward < 0 then b[across] else b[across + FAR]
	local inner = if line.outward < 0 then b[across + FAR] else b[across]
	local endFace = if sign < 0 then b[along] else b[along + FAR]
	local farEnd = if sign < 0 then b[along + FAR] else b[along]
	local co, ce = outer + line.outward * h, endFace + sign * h
	local function point(a: number, c: number): Point
		local q = { 0, 0 }
		q[along], q[across] = a, c
		return q
	end
	return {
		element = element,
		name = PART.PostCap,
		role = ROLE.Steel,
		shadow = true,
		structural = true,
		run = {
			points = { point(farEnd, co), point(ce, co), point(ce, inner) },
			section = { across = R.CapT, z0 = z[1], z1 = z[2] },
			opts = {},
		},
	}
end

-- One facade line's frame caps, from its posts (Facade.bayRuns): a cap on each mullion's outer face, and on each corner
-- post the line owns, its two caps round the corner.
local function lineCaps(out: { PartSpec }, line: Facade.BayLine, set: FacadeSet)
	local name = line.name
	assert(name ~= nil, "Room.caps: a facade line has no name")
	local element, o = Room.capsName(name), optsOf(line)
	local across = if line.axis == AXIS_X then PY else PX
	local along = if across == PX then PY else PX
	for _, post in lineBays(line, set.z0, set.z1).posts do
		local b = post.box
		local a = (b[along] + b[along + FAR]) / 2
		if o.postA0 == true and math.abs(a - line.a0) < EPS then
			table.insert(out, postCaps(element, line, b, -1, set.caps))
		elseif o.postA1 == true and math.abs(a - line.a1) < EPS then
			table.insert(out, postCaps(element, line, b, 1, set.caps))
		else
			table.insert(
				out,
				boxPiece(element, PART.MullionCap, ROLE.Steel, true, capOn(b, across, line.outward, set.caps))
			)
		end
	end
end

-- The frame caps on the facade lines' mullions and corner posts, the mullion's whole height (mcap, pcap).
function Room.caps(): { PartSpec }
	local out: { PartSpec } = {}
	for _, set in facadeSets() do
		for _, line in set.lines do
			lineCaps(out, line, set)
		end
	end
	return out
end

-- The upper band: the lintel, the oak frieze and battens, the lip and the warm line (lintel, frieze, batten, lip,
-- cove).
function Room.upper(): { PartSpec }
	local U, c, field = R.Upper, R.CladIn, R.FieldIn
	local out: { PartSpec } = {
		loopPiece(MODEL.Upper, PART.Lintel, ROLE.Steel, true, 0, c, U.Lintel),
		loopPiece(MODEL.Upper, PART.Frieze, ROLE.Oak, true, field, c, U.Frieze),
	}
	local hw = R.BattenW / 2
	for _, f: Face in LOOP_FACES do
		for _, a in Room.lines(R.Joint.Origin, R.Joint.Pitch, 0, Plan.PLATE) do
			local b = Room.faceBox(f, a - hw, a + hw, 0, field, U.Frieze[1], U.Frieze[2])
			table.insert(out, boxPiece(UPPER_OF[f], PART.Batten, ROLE.Oak, true, b))
		end
	end
	table.insert(out, loopPiece(MODEL.Upper, PART.Lip, ROLE.Steel, true, 0, c, U.Lip))
	table.insert(out, loopPiece(MODEL.Upper, PART.Cove, ROLE.Glow, false, c - R.CoveT, c, U.Cove))
	return out
end

-- the near-view detail's elements, by face: the kerb's joints, the cap's and the band's (design section 15's
-- room.detail.base, .cap and .band)
local DETAIL_BASE: { [Face]: string } =
	{ [FACE.S] = MODEL.DetailBaseS, [FACE.E] = MODEL.DetailBaseE, [FACE.N] = MODEL.DetailBaseN }
local DETAIL_CAP: { [Face]: string } = {
	[FACE.S] = MODEL.DetailCapS,
	[FACE.N] = MODEL.DetailCapN,
	[FACE.W] = MODEL.DetailCapW,
	[FACE.E] = MODEL.DetailCapE,
}
local DETAIL_BAND: { [Face]: string } = {
	[FACE.S] = MODEL.DetailBandS,
	[FACE.N] = MODEL.DetailBandN,
	[FACE.W] = MODEL.DetailBandW,
	[FACE.E] = MODEL.DetailBandE,
}

-- Every keep-out but the plate's.
local function foreign(): { Volume }
	local plate = R.KeepOut.Plate
	local out: { Volume } = {}
	for _, v in Room.keepOuts() do
		if R.KeepOut[v.id] ~= plate then
			table.insert(out, v)
		end
	end
	return out
end

-- A joint or fixing of the detail (structure, no shadow).
local function detailPiece(element: string, name: string, role: Role, b: Box): PartSpec
	return boxPiece(element, name, role, false, b)
end

-- kjoint: a strip on the kerb's face on each base joint line, Proud of it, from gust-hall's paving top to Proud under
-- the kerb's top arris.
local function kerbJoints(out: { PartSpec })
	local hw, set = R.JointW / 2, R.Proud
	local z0, z1 = R.Steps.Base + R.Detail.HallPave, R.Base.Kerb[2] - set
	for _, r in baseRuns() do
		for _, a in Room.lines(R.Joint.Origin, R.Joint.Pitch, r.kerb[1] + hw, r.kerb[2] - hw) do
			local b = Room.faceBox(r.face, a - hw, a + hw, -set, 0, z0, z1)
			table.insert(out, detailPiece(DETAIL_BASE[r.face], PART.KerbJoint, ROLE.Joint, b))
		end
	end
end

-- capjoint: on each cap joint line (the steps' riser lines), a strip Proud of the cap's face, and over the steps' runs
-- a second Proud on its top, each Proud inside the cap's edges.
local function capJoints(out: { PartSpec })
	local hw, set, cap, ST = R.JointW / 2, R.Proud, R.Base.Cap, R.Steps
	for _, f: Face in LOOP_FACES do
		for _, a in Room.lines(R.Joint.Origin, ST.JointPitch, hw, Plan.PLATE - hw) do
			local b = Room.faceBox(f, a - hw, a + hw, -set, 0, cap[1] + set, cap[2] - set)
			table.insert(out, detailPiece(DETAIL_CAP[f], PART.CapJoint, ROLE.Joint, b))
		end
	end
	for _, top in { { face = FACE.W, run = ST.WestRun }, { face = FACE.N, run = ST.NorthRun } } do
		for _, a in Room.lines(R.Joint.Origin, ST.JointPitch, top.run[1] + hw, top.run[2] - hw) do
			local b = Room.faceBox(top.face, a - hw, a + hw, set, R.CladIn - set, cap[2], cap[2] + set)
			table.insert(out, detailPiece(DETAIL_CAP[top.face], PART.CapJoint, ROLE.Joint, b))
		end
	end
end

-- bandplate: two square plates on each mullion line, Proud of the band's face, PlateIn from its edges; a plate that
-- would enter a keep-out (the deck pieces' frames) is left out.
local function bandPlates(out: { PartSpec })
	local h, set, band = R.CladIn / 2, R.Proud, R.Band
	local others = foreign()
	for _, f: Face in LOOP_FACES do
		for _, a in Room.lines(R.Joint.Origin, R.Joint.Pitch, h, Plan.PLATE - h) do
			for _, zc in { band[1] + R.Detail.PlateIn, band[2] - R.Detail.PlateIn } do
				local b = Room.faceBox(f, a - h, a + h, -set, 0, zc - h, zc + h)
				local free = true
				for _, v in others do
					free = free and not Room.overlaps(b, v)
				end
				if free then
					table.insert(out, detailPiece(DETAIL_BAND[f], PART.BandPlate, ROLE.Fixing, b))
				end
			end
		end
	end
end

-- The cladding's near-view detail (design section 15: kjoint, capjoint, bandplate), each element per face.
function Room.detail(): { PartSpec }
	local out: { PartSpec } = {}
	kerbJoints(out)
	capJoints(out)
	bandPlates(out)
	return out
end

function Room.bounds(s: PartSpec): { Box }
	local b, run = s.box, s.run
	if b ~= nil then
		return { b }
	end
	assert(run ~= nil, "Room: spec " .. s.name .. " has neither a box nor a run")
	local out: { Box } = {}
	for _, p in Kit.Joint.plan(run.points, run.section, run.opts) do
		local half = { 0, 0, 0 }
		for i, axis in { p.x, p.y, p.z } do
			for k = 1, 3 do
				half[k] += math.abs(axis[k]) * p.size[i] / 2
			end
		end
		local c = p.centre
		table.insert(
			out,
			box(c[1] - half[1], c[2] - half[2], c[3] - half[3], c[1] + half[1], c[2] + half[2], c[3] + half[3])
		)
	end
	return out
end

-- The declared contacts past the plate's face (design section 15 "Declared stand-outs"), by part: how far such a piece
-- stands out of its element's face. Its stand-out is the declared contact; the rest of it is asserted as any piece.
local PAST: { [string]: number } = { [PART.KerbJoint] = R.Proud, [PART.CapJoint] = R.Proud, [PART.BandPlate] = R.Proud }
Room.Declared = table.freeze(PAST)
-- each detail element's face, which its declared contacts stand out of
local FACE_OF: { [string]: Face } = {}
for _, f: Face in LOOP_FACES do
	for _, byFace in { DETAIL_BASE, DETAIL_CAP, DETAIL_BAND } do
		local element = byFace[f]
		if element ~= nil then
			FACE_OF[element] = f
		end
	end
end
table.freeze(FACE_OF)

-- Asserts every piece (less a declared contact's stand-out) stands inside the plate's keep-out and clear of every other
-- keep-out (reserved first, so this never fires), and returns the specs.
local function clear(specs: { PartSpec }): { PartSpec }
	local plate = R.KeepOut.Plate
	local inside = box(plate[1], plate[2], plate[3], plate[4], plate[5], plate[6])
	local others = foreign()
	for _, s in specs do
		local past: number?, face: Face? = PAST[s.name], FACE_OF[s.element]
		for _, whole in Room.bounds(s) do
			local b = if past ~= nil and face ~= nil then Room.outward(whole, face, -past) else whole
			assert(
				b.x0 >= inside.x0 - EPS
					and b.y0 >= inside.y0 - EPS
					and b.z0 >= inside.z0 - EPS
					and b.x1 <= inside.x1 + EPS
					and b.y1 <= inside.y1 + EPS
					and b.z1 <= inside.z1 + EPS,
				"Room: " .. s.element .. "." .. s.name .. " leaves the plate"
			)
			for _, v in others do
				assert(
					not Room.overlaps(b, v),
					"Room: " .. s.element .. "." .. s.name .. " enters the keep-out " .. v.id
				)
			end
		end
	end
	return specs
end

function Room.specs(): { PartSpec }
	local out: { PartSpec } = {}
	for _, part in { Room.base(), Room.band(), Room.caps(), Room.upper(), Room.detail() } do
		table.move(part, 1, #part, #out + 1, out)
	end
	return clear(out)
end

function Room.build(f: Instance): { Instance }
	return Room.write(f, Room.specs())
end

return table.freeze(Room)
