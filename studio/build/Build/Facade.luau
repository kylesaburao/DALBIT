-- Facade constructors: facade bays (glass, sill, head, mullions, kinetic fins), glass
-- lines with sliding openings and parked panels, and the portal's open-end balustrade
-- with its invisible wall.
-- A line runs along plan axis "x" or "y" at the fixed other coordinate c. Positions on
-- it are "along" values; offsets across it are in the plan's positive direction of the
-- other axis.
-- Bays, glass lines (their parked panels included) and portal ends are structure, locked
-- (Kit.structural); a balustrade is locked with the chunk it is built into.
-- Mirror of studio/build/Build/Facade.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

local Facade = {}

-- Box on a line: along a0..a1, across c+o0..c+o1, z0..z1.
local function onLine(m, line, name, a0, a1, o0, o1, z0, z1, finish, opts)
	if line.axis == "x" then
		return Kit.box(m, name, a0, line.c + o0, z0, a1, line.c + o1, z1, finish, opts)
	end
	return Kit.box(m, name, line.c + o0, a0, z0, line.c + o1, a1, z1, finish, opts)
end

-- Plan angle (degrees) of the line's outward normal (line.outward = +1/-1 across).
local function normalAngle(line)
	if line.axis == "x" then
		return line.outward > 0 and 90 or -90
	end
	return line.outward > 0 and 0 or 180
end

-- Plan point {x, y} on a line: along a, offset o across it.
local function linePoint(line, a, o)
	if line.axis == "x" then
		return { a, line.c + o }
	end
	return { line.c + o, a }
end

-- A run spec { name, points, section, finish, opts } (Kit.run's arguments) along a line from a0 to
-- a1, offset o across it.
local function lineRun(line, name, a0, a1, o, section, finish, opts)
	return { name = name, points = { linePoint(line, a0, o), linePoint(line, a1, o) }, section = section,
		finish = finish, opts = opts or {} }
end

-- Builds run specs (Kit.run's arguments: { name, points, section, finish, opts }) into parent.
function Facade.buildRuns(parent, runs)
	for _, r in runs do
		Kit.run(parent, r.name, r.points, r.section, r.finish, r.opts)
	end
	return parent
end

-- The facade lines of the main floor, each {name, axis, c, outward, a0, a1, origin, opts} for
-- Facade.facadeBays (Systems.Envelope builds them; other zones read their bays from here). The west
-- and east lines own the corner posts; the lines meeting them leave their corner mullion out.
function Facade.mainLines()
	local G, w = Plan.GLASS_IN, Plan.PLATE - Plan.GLASS_IN
	local x0, x1 = Plan.INT_X, Plan.PORTAL_X1
	local function line(name, axis, c, outward, a0, a1, opts)
		return { name = name, axis = axis, c = c, outward = outward, a0 = a0, a1 = a1, origin = G, opts = opts }
	end
	return {
		line("South", "x", G, -1, G, x0, { cornerA0 = true }),
		line("North", "x", w, 1, G, x0, { cornerA0 = true }),
		line("West", "y", G, -1, G, w, { postA0 = true, postA1 = true }),
		line("WingSouth", "x", G, -1, x1, w, { cornerA1 = true }),
		line("WingNorth", "x", w, 1, x1, w, { cornerA1 = true }),
		line("East", "y", w, 1, G, w, { postA0 = true, postA1 = true }),
	}
end

-- The lower floor's facade lines, as Facade.mainLines (no fins: the main floor's fins run over both
-- floors, except under the open portal). Systems.Envelope adds each line's tints.
function Facade.lowerLines()
	local G, w = Plan.GLASS_IN, Plan.PLATE - Plan.GLASS_IN
	local x0, x1 = Plan.INT_X, Plan.PORTAL_X1
	local function line(name, axis, c, outward, a0, a1, opts)
		return { name = name, axis = axis, c = c, outward = outward, a0 = a0, a1 = a1, origin = G, opts = opts }
	end
	return {
		line("LowerSouth", "x", G, -1, G, x0, { noFins = true, cornerA0 = true }),
		line("LowerSouthPortal", "x", G, -1, x0, x1, {}),
		line("LowerSouthWing", "x", G, -1, x1, w, { noFins = true, cornerA1 = true }),
		line("LowerNorth", "x", w, 1, G, x0, { noFins = true, cornerA0 = true }),
		line("LowerNorthPortal", "x", w, 1, x0, x1, {}),
		line("LowerNorthWing", "x", w, 1, x1, w, { noFins = true, cornerA1 = true }),
		line("LowerWest", "y", G, -1, G, w, { noFins = true, postA0 = true, postA1 = true }),
		line("LowerEast", "y", w, 1, G, w, { noFins = true, postA0 = true, postA1 = true }),
	}
end

-- The facade bays of line {axis, c, outward, a0, a1, origin} as plain specs (pure: Plan and Kit
-- only): full-height glass with sill, head and mullions from z0 to z1, and a kinetic fin outside
-- each mullion running finZ0..finZ1. Mullions and fins stand every FIN_STEP from line.origin.
-- Options:
--   noFins      glass and mullions only (the fins come from the other floor's bays)
--   cornerA0/1  a0 / a1 is a corner whose post belongs to the meeting line: leave the mullion
--               out, stop the glass on the post's face and the sill and head on the meeting
--               line's (keep the fin, which lands on the post)
--   postA0/1    a0 / a1 is a corner whose post this line owns: a square post MULLION_D a side
--               centred on the corner point, the glass stopping on its face and the sill and head
--               running on to its outer face
--   tints       list of {a0, a1, finish}: the glass over each span in that finish; elsewhere Glass
-- Returns { runs = glass, sill and head (Kit.run specs), posts = mullions and corner posts
-- ({ name, box = {x0, y0, z0, x1, y1, z1}, finish }), fins = Kit.run specs (nil with noFins) }.
-- A fin is a plan run from the mullion's centre line out at FIN_ANGLE to the facade normal,
-- abutting the mullion (its root narrowed onto the mullion's or corner post's outer face, within its
-- width) and free FIN_DEPTH out.
function Facade.bayRuns(line, z0, z1, finZ0, finZ1, opts)
	opts = opts or {}
	local depth = D.MULLION_D
	local h = depth / 2
	local post0, post1 = opts.postA0 == true, opts.postA1 == true
	local corner0 = post0 or opts.cornerA0 == true
	local corner1 = post1 or opts.cornerA1 == true
	local out = { runs = {}, posts = {}, fins = not opts.noFins and {} or nil }
	-- glass, stopping on any corner post's faces
	local g0, g1 = line.a0 + (corner0 and h or 0), line.a1 - (corner1 and h or 0)
	local glass = { across = D.GLASS_T, z0 = z0, z1 = z1 }
	local spans = {}
	for _, t in opts.tints or {} do
		local t0, t1 = math.max(t[1], g0), math.min(t[2], g1)
		if t1 > t0 then
			table.insert(spans, { t0, t1, t[3] })
		end
	end
	table.sort(spans, function(p, q)
		return p[1] < q[1]
	end)
	local pos = g0
	for _, sp in spans do
		if sp[1] > pos then
			table.insert(out.runs, lineRun(line, "Glass", pos, sp[1], 0, glass, P.Glass))
		end
		table.insert(out.runs, lineRun(line, "Glass", sp[1], sp[2], 0, glass, sp[3]))
		pos = sp[2]
	end
	if pos < g1 then
		table.insert(out.runs, lineRun(line, "Glass", pos, g1, 0, glass, P.Glass))
	end
	-- sill and head: at a corner the post's owner runs on to the post's outer face and the meeting
	-- line stops on the owner's inner face (a flush butt)
	local meeting = line.axis == "x" and { 0, 1, 0 } or { 1, 0, 0 }
	local function cornerEnd(post, corner)
		if post then
			return { extend = h }
		elseif corner then
			return { abut = depth, across = meeting }
		end
		return nil
	end
	local function ends()
		return { start = cornerEnd(post0, corner0), finish = cornerEnd(post1, corner1) }
	end
	table.insert(out.runs, lineRun(line, "Sill", line.a0, line.a1, 0, { across = depth, z0 = z0, z1 = z0 + D.MULLION },
		P.Fin, ends()))
	table.insert(out.runs, lineRun(line, "Head", line.a0, line.a1, 0, { across = depth, z0 = z1 - D.MULLION, z1 = z1 },
		P.Fin, ends()))
	-- posts and mullions; fins outside each mullion
	local function post(a, w)
		local p0, p1 = linePoint(line, a - w / 2, -h), linePoint(line, a + w / 2, h)
		table.insert(out.posts, { name = "Mullion_" .. a, box = { math.min(p0[1], p1[1]), math.min(p0[2], p1[2]), z0,
			math.max(p0[1], p1[1]), math.max(p0[2], p1[2]), z1 }, finish = P.Fin })
	end
	if post0 then
		post(line.a0, depth)
	end
	if post1 then
		post(line.a1, depth)
	end
	local nrm = linePoint({ axis = line.axis, c = 0 }, 0, line.outward)
	local th = math.rad(normalAngle(line) + Plan.FIN_ANGLE)
	local dir = { math.cos(th), math.sin(th) }
	local toFace = h / (dir[1] * nrm[1] + dir[2] * nrm[2]) -- along the fin, from the line's centre to the face
	local along = line.axis == "x" and { 1, 0, 0 } or { 0, 1, 0 }
	local fin = { across = D.FIN_T, z0 = finZ0, z1 = finZ1 }
	local k = math.ceil((line.a0 - line.origin) / Plan.FIN_STEP)
	local a = line.origin + k * Plan.FIN_STEP
	while a <= line.a1 do
		local atCorner = (a == line.a0 and corner0) or (a == line.a1 and corner1)
		if not atCorner then
			post(a, D.MULLION)
		end
		if out.fins then
			local face = linePoint(line, a, line.outward * h)
			-- the root seated within its mullion's or corner post's face
			local root = { abut = depth, across = along, seat = atCorner and depth or D.MULLION }
			table.insert(out.fins, { name = "Fin_" .. a,
				points = { { face[1] - dir[1] * toFace, face[2] - dir[2] * toFace },
					{ face[1] + dir[1] * Plan.FIN_DEPTH, face[2] + dir[2] * Plan.FIN_DEPTH } },
				section = fin, finish = P.Fin, opts = { start = root } })
		end
		a += Plan.FIN_STEP
	end
	return out
end

-- Facade bays on line {axis, c, outward, a0, a1, origin} (Facade.bayRuns, with its options):
-- glass, sill, head and posts in the glass model, the fins in their own. Returns the glass model
-- and the fins model (nil with noFins).
function Facade.facadeBays(folder, glassName, finsName, line, z0, z1, finZ0, finZ1, opts)
	local spec = Facade.bayRuns(line, z0, z1, finZ0, finZ1, opts)
	local glass, flushGlass = Kit.chunk(glassName)
	Facade.buildRuns(glass, spec.runs)
	for _, p in spec.posts do
		local b = p.box
		Kit.box(glass, p.name, b[1], b[2], b[3], b[4], b[5], b[6], p.finish)
	end
	if not spec.fins then
		return Kit.structural(flushGlass(folder)), nil
	end
	local fins, flushFins = Kit.chunk(finsName or "Fins")
	Facade.buildRuns(fins, spec.fins)
	return Kit.structural(flushGlass(folder)), Kit.structural(flushFins(folder))
end

-- Glass line {axis, c, a0, a1, lo, hi} from z0 to z1 (glass, mullions, jambs) with
-- sliding openings {d0, d1} DOOR_H high from the floor zFloor. lo/hi name the line's
-- two ends (e.g. "S"/"N"). Options:
--   endA0/endA1 an end mullion at a0 / a1 (the line starts or ends at a plate edge or corner)
--   mullions    {origin, pitch}: mullions at origin + k * pitch, k >= 1, inside glass
--   panelSide   -1/+1: the side of the line the parked panels sit on, PANEL_OFFSET off it
--   stackHi     park both panels on the hi side, the second one MULLION_D further off the line
--   glass       the glass's finish (Palette Glass by default): the line's glass, its transoms and its panels
-- Everything stops at a1 (a cut edge of the build); a parked panel or jamb past a1 is
-- left out.
function Facade.glassLine(folder, name, line, z0, z1, zFloor, openings, opts)
	local m, flush = Kit.chunk(name)
	local mw, depth = D.MULLION, D.MULLION_D
	local g, h = D.GLASS_T / 2, depth / 2
	local zDoor = zFloor + Plan.DOOR_H
	local glass = opts.glass or P.Glass
	-- glass segments between the jambs
	local segments, pos = {}, line.a0
	for _, o in openings do
		table.insert(segments, { pos, o[1] - mw })
		pos = o[2] + mw
	end
	table.insert(segments, { pos, line.a1 })
	for _, s in segments do
		if s[2] > s[1] then
			onLine(m, line, "Glass", s[1], s[2], -g, g, z0, z1, glass)
		end
	end
	if opts.endA0 then
		onLine(m, line, "MullionEnd", line.a0, line.a0 + mw, -h, h, z0, z1, P.Fin)
	end
	if opts.endA1 then
		onLine(m, line, "MullionEnd", line.a1 - mw, line.a1, -h, h, z0, z1, P.Fin)
	end
	local mu = opts.mullions
	local a = mu.origin + mu.pitch
	while a + mw / 2 <= line.a1 do
		for _, s in segments do
			if a - mw / 2 >= s[1] and a + mw / 2 <= s[2] then
				onLine(m, line, "Mullion", a - mw / 2, a + mw / 2, -h, h, z0, z1, P.Fin)
			end
		end
		a += mu.pitch
	end
	local function panel(q)
		local tag, p0, p1, side = q.tag, q.p0, q.p1, q.off
		local pre = "Panel" .. tag
		onLine(m, line, pre .. "Frame" .. line.lo, p0, p0 + mw, side - h, side + h, zFloor, zDoor, P.Fin)
		onLine(m, line, pre .. "Frame" .. line.hi, p1 - mw, p1, side - h, side + h, zFloor, zDoor, P.Fin)
		onLine(m, line, pre .. "FrameB", p0 + mw, p1 - mw, side - h, side + h, zFloor, zFloor + mw, P.Fin)
		onLine(m, line, pre .. "FrameT", p0 + mw, p1 - mw, side - h, side + h, zDoor - mw, zDoor, P.Fin)
		onLine(m, line, pre .. "Glass", p0 + mw, p1 - mw, side - g, side + g, zFloor + mw, zDoor - mw, glass)
	end
	for _, o in openings do
		local d0, d1 = o[1], math.min(o[2], line.a1)
		onLine(m, line, "Jamb" .. line.lo, o[1] - mw, o[1], -h, h, z0, z1, P.Fin)
		if o[2] + mw <= line.a1 then
			onLine(m, line, "Jamb" .. line.hi, o[2], o[2] + mw, -h, h, z0, z1, P.Fin)
		end
		onLine(m, line, "Head", d0, d1, -h, h, zDoor, zDoor + mw, P.Fin)
		onLine(m, line, "Transom", d0, d1, -g, g, zDoor + mw, z1, glass)
		for _, q in Facade.parkedPanels(line, o, opts) do
			panel(q)
		end
	end
	return Kit.structural(flush(folder))
end

-- The parked panels of opening o {d0, d1} on glass line `line` (Facade.glassLine's line and opts), in build order:
-- each {tag, p0, p1, off}, its span p0..p1 along the line (its frame's outer edges) and its centre plane `off` across
-- it; a panel past line.a1 is left out.
function Facade.parkedPanels(line, o, opts)
	local half = (o[2] - o[1]) / 2
	local list
	if opts.stackHi then
		list = { { line.hi .. "1", o[2], o[2] + half }, { line.hi .. "2", o[2], o[2] + half, D.MULLION_D } }
	else
		list = { { line.lo, o[1] - half, o[1] }, { line.hi, o[2], o[2] + half } }
	end
	local out = {}
	for _, q in list do
		if q[3] <= line.a1 then
			table.insert(out, { tag = q[1], p0 = q[2], p1 = q[3], off = opts.panelSide * (Plan.PANEL_OFFSET + (q[4] or 0)) })
		end
	end
	return out
end

-- Open end of the portal at plate edge y = edgeY, between the glass lines x0 and x1;
-- inward = +1 at the south end, -1 at the north end. A glass balustrade on a shoe
-- stands BALUSTRADE_INSET in from the edge, and an invisible wall fills the strip
-- between them from the floor zFloor up to z1.
function Facade.portalEnd(folder, name, x0, x1, edgeY, inward, zSlab, zFloor, z1)
	local m, flush = Kit.chunk(name)
	local y = edgeY + inward * Plan.BALUSTRADE_INSET
	local g = D.GLASS_T / 2
	Kit.box(m, "BalustradeShoe", x0 + g, y - D.SHOE_D / 2, zSlab, x1 - g, y + D.SHOE_D / 2, zSlab + D.SHOE_H, P.Fin)
	Kit.box(m, "BalustradeGlass", x0 + g, y - g, zSlab, x1 - g, y + g, zFloor + Plan.BALUSTRADE_H, P.Glass)
	Kit.box(m, "PortalEndInvisibleWall", x0 - g, edgeY, zFloor, x1 + g, y, z1, P.Invisible)
	return Kit.structural(flush(folder))
end

-- Glass balustrade on a shoe along the straight run (x0, y0)-(x1, y1) (one coordinate
-- equal), standing on zBase with its glass up to zTop. The shoe and glass are centred on
-- the run.
function Facade.balustrade(parent, name, x0, y0, x1, y1, zBase, zTop)
	local m = Instance.new("Model")
	m.Name = name
	local g, sd = D.GLASS_T / 2, D.SHOE_D / 2
	if y0 == y1 then
		Kit.box(m, "Shoe", x0, y0 - sd, zBase, x1, y0 + sd, zBase + D.SHOE_H, P.Fin)
		Kit.box(m, "Glass", x0, y0 - g, zBase, x1, y0 + g, zTop, P.Glass)
	else
		Kit.box(m, "Shoe", x0 - sd, y0, zBase, x0 + sd, y1, zBase + D.SHOE_H, P.Fin)
		Kit.box(m, "Glass", x0 - g, y0, zBase, x0 + g, y1, zTop, P.Glass)
	end
	m.Parent = parent
	return m
end

-- A glass balustrade on a shoe through plan points {x, y} (Kit.run specs; pure): the shoe and the
-- glass share one centre line, so each meets once at every corner (Kit.Joint.plan's rule), standing
-- on zBase with the glass up to zTop. opts: Kit.Joint.plan's (closed, start, finish, corner,
-- through).
function Facade.balustradeRuns(points, zBase, zTop, opts)
	return {
		{ name = "Shoe", points = points, section = { across = D.SHOE_D, z0 = zBase, z1 = zBase + D.SHOE_H },
			finish = P.Fin, opts = opts or {} },
		{ name = "Glass", points = points, section = { across = D.GLASS_T, z0 = zBase, z1 = zTop }, finish = P.Glass,
			opts = opts or {} },
	}
end

-- Facade.balustradeRuns built as a model `name` in parent.
function Facade.balustradeRun(parent, name, points, zBase, zTop, opts)
	local m = Instance.new("Model")
	m.Name = name
	Facade.buildRuns(m, Facade.balustradeRuns(points, zBase, zTop, opts))
	m.Parent = parent
	return m
end

return Facade
