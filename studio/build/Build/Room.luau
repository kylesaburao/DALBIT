--!strict
-- MOONLIGHT's walls as a room of GUST (brief 66 answer 21.23; the spec is docs/detail-notes/66/gust-room.html's DATA,
-- written out in docs/detail-notes/66/gust-room-design.md sections 3 to 6): the cladding's constructor, and the shared
-- surface it and Build/RoomSteps build on. Values are Kit.Room's and Plan's, names Kit.Room.Names', finishes
-- Kit.Room.Finish's roles.
-- A piece is a PartSpec, plain data in plate terms: a box, or a Kit.run run (Kit.Joint.plan's points, section and
-- options); its element (the Model it builds into, a Kit.Room.Names.Model value or a caps name), its part name
-- (Kit.Room.Names.Part), its finish role, whether it casts a shadow, whether it is structure (Kit.structural) and
-- whether it is a Seat; a box may face out of a face (`facing`: a Seat's front, the way a sitter looks), built turned
-- by that face's yaw (Kit.boxAt), else unturned. A run whose members belong to different elements (the cap's closed loop) lists each built
-- part's element in `split`, Kit.run's order, its first entry the spec's own element. Spec functions are pure;
-- Room.write builds specs into a folder, one chunk (Kit.chunk) per element, in first-seen order.
-- Faces: a face is the plate side S, N, W or E. Along it, a runs with plate x on S and N and with plate y on W and E;
-- d is depth in from that side's plate edge, negative outside the plate; z is on the datum. Room.loop's members run
-- S, E, N, W (Room.LOOP_FACES).
-- Keep-outs (design section 3) are reserved first: Kit.Room.KeepOut's volumes and the view glass (the space between the
-- plate edge and each pane of every facade line, between the sill's top and the head's underside), so a piece placed
-- against them clears by construction and Room.overlaps only asserts it.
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
--   Room.capsName(lineName) -> string                   -- a frame caps element's Model name (Facade line names)
--   Room.elementNames() -> {[string]: boolean}          -- every Room element's Model name, for Snapshot.elements
--   Room.elements(specs) -> {Element}                   -- the specs by element, in first-seen order
--   Room.fingerprint(element) -> number                 -- the checksum of the element's sorted spec lines
--   Room.write(f, specs) -> {Instance}                  -- builds specs into folder f, one chunk per element
--   Room.base(), Room.band(), Room.caps(), Room.upper() -> {PartSpec}   -- the cladding, one package each
--   Room.specs() -> {PartSpec}                          -- the four, in that order
--   Room.build(f) -> {Instance}                         -- Systems.Room: Room.write(f, Room.specs())
-- Allocation: each call builds its tables. State: none. ModuleScript at ServerStorage.DalbitBuild.Build.Room. Mirror of
-- studio/build/Build/Room.luau.
local Kit = require("../Kit")
local Facade = require("./Facade")
local Snapshot = require("../Snapshot")

local Plan, D, R = Kit.Plan, Kit.Detail, Kit.Room

export type Face = "S" | "N" | "W" | "E"
export type Role = "Stone" | "Joint" | "Steel" | "Oak" | "Glow"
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
	box: Box?,
	run: Run?,
}
export type Element = { name: string, pieces: { PartSpec } }

local Room = {}

local FACE: { S: Face, N: Face, W: Face, E: Face } = { S = "S", N = "N", W = "W", E = "E" }
Room.Face = table.freeze(FACE)
local ROLE: { Stone: Role, Joint: Role, Steel: Role, Oak: Role, Glow: Role } =
	{ Stone = "Stone", Joint = "Joint", Steel = "Steel", Oak = "Oak", Glow = "Glow" }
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

-- The view glass of one facade line built z0..z1: one volume per pane, between its posts (and the meeting line's corner
-- posts), from the plate edge to the glass's outer face, between the sill's top and the head's underside.
local function linePanes(out: { Volume }, line: Facade.BayLine, z0: number, z1: number)
	local o: Facade.BayOpts = if line.opts ~= nil then line.opts else {}
	local bays = Facade.bayRuns(line, z0, z1, z0, z1, {
		noFins = true,
		cornerA0 = o.cornerA0,
		cornerA1 = o.cornerA1,
		postA0 = o.postA0,
		postA1 = o.postA1,
	})
	local h = D.MULLION_D / 2
	local gaps: { Span } = {}
	for _, post in bays.posts do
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
	for _, l in Facade.mainLines() do
		linePanes(out, l, Plan.Z_MAIN, Plan.Z_SOFFIT)
	end
	for _, l in Facade.lowerLines() do
		linePanes(out, l, Plan.Z_LOWER, Plan.Z_LOWER_CEIL)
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
	return table.concat({
		s.element,
		s.name,
		s.role,
		tostring(s.shadow),
		tostring(s.structural),
		tostring(s.seat == true),
		if s.facing ~= nil then s.facing else "-",
		if s.box ~= nil then encode(s.box) else "-",
		if s.run ~= nil then encode(s.run) else "-",
	}, " ")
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
local function runOpts(o: Facade.RunOpts, shadow: boolean): { [string]: unknown }
	assert(o.cornerFinish == nil, "Room: a run's corners take its own role, not a cornerFinish")
	return {
		closed = o.closed,
		start = o.start,
		finish = o.finish,
		corner = o.corner,
		through = o.through,
		CastShadow = shadow,
	}
end

-- A box spec's part: unturned, or turned out of its facing (the plan sizes swapped on a quarter turn).
local function boxPart(m: Instance, s: PartSpec, b: Box, finish: Facade.Finish): Instance
	local opts = { CastShadow = s.shadow, className = if s.seat == true then SEAT_CLASS else nil }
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
			made = Kit.run(modelFor(s.element), s.name, run.points, run.section, finish, runOpts(run.opts, s.shadow))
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

-- The base: the kerb, the two stone courses with their joints, and the cap (design section 4: kerb, course,
-- vjoint, hjoint, cap). The cladding package fills it.
function Room.base(): { PartSpec }
	return {}
end

-- The main slab's steel band (band).
function Room.band(): { PartSpec }
	return {}
end

-- The frame caps on the facade lines' mullions and corner posts (mcap, pcap).
function Room.caps(): { PartSpec }
	return {}
end

-- The upper band: the lintel, the oak frieze and battens, the lip and the warm line (lintel, frieze, batten, lip,
-- cove).
function Room.upper(): { PartSpec }
	return {}
end

function Room.specs(): { PartSpec }
	local out: { PartSpec } = {}
	for _, part in { Room.base(), Room.band(), Room.caps(), Room.upper() } do
		table.move(part, 1, #part, #out + 1, out)
	end
	return out
end

function Room.build(f: Instance): { Instance }
	return Room.write(f, Room.specs())
end

return table.freeze(Room)
