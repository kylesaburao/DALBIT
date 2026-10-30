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

-- Facade bays on line {axis, c, outward, a0, a1, origin}: full-height glass with sill,
-- head and mullions from z0 to z1, and a kinetic fin outside each mullion running
-- finZ0..finZ1. Mullions and fins stand every FIN_STEP from line.origin. Options:
--   noFins      glass and mullions only (the fins come from the other floor's bays)
--   cornerA0/1  the mullion at a0 / a1 belongs to the meeting facade: leave it out, keep the fin
--   tints       list of {a0, a1, finish}: the glass over each span in that finish; elsewhere Glass
-- Returns the glass model and the fins model (nil with noFins).
function Facade.facadeBays(folder, glassName, finsName, line, z0, z1, finZ0, finZ1, opts)
	opts = opts or {}
	local glass, flushGlass = Kit.chunk(glassName)
	local fins, flushFins = Kit.chunk(finsName or "Fins")
	local depth = D.MULLION_D
	local g, h = D.GLASS_T / 2, depth / 2
	local spans = {}
	for _, t in opts.tints or {} do
		local t0, t1 = math.max(t[1], line.a0), math.min(t[2], line.a1)
		if t1 > t0 then
			table.insert(spans, { t0, t1, t[3] })
		end
	end
	table.sort(spans, function(p, q)
		return p[1] < q[1]
	end)
	local pos = line.a0
	for _, sp in spans do
		if sp[1] > pos then
			onLine(glass, line, "Glass", pos, sp[1], -g, g, z0, z1, P.Glass)
		end
		onLine(glass, line, "Glass", sp[1], sp[2], -g, g, z0, z1, sp[3])
		pos = sp[2]
	end
	if pos < line.a1 then
		onLine(glass, line, "Glass", pos, line.a1, -g, g, z0, z1, P.Glass)
	end
	onLine(glass, line, "Sill", line.a0, line.a1, -h, h, z0, z0 + D.MULLION, P.Fin)
	onLine(glass, line, "Head", line.a0, line.a1, -h, h, z1 - D.MULLION, z1, P.Fin)
	local dir = math.rad(normalAngle(line) + Plan.FIN_ANGLE)
	local yaw = normalAngle(line) + Plan.FIN_ANGLE + 90
	local k = math.ceil((line.a0 - line.origin) / Plan.FIN_STEP)
	local a = line.origin + k * Plan.FIN_STEP
	while a <= line.a1 do
		local corner = (a == line.a0 and opts.cornerA0) or (a == line.a1 and opts.cornerA1)
		if not corner then
			onLine(glass, line, "Mullion_" .. a, a - D.MULLION / 2, a + D.MULLION / 2, -h, h, z0, z1, P.Fin)
		end
		if not opts.noFins then
			-- the fin's inner edge sits on the mullion's outer face
			local bx, by
			if line.axis == "x" then
				bx, by = a, line.c + line.outward * h
			else
				bx, by = line.c + line.outward * h, a
			end
			local r = Plan.FIN_DEPTH / 2
			Kit.boxAt(fins, "Fin_" .. a, bx + math.cos(dir) * r, by + math.sin(dir) * r, (finZ0 + finZ1) / 2,
				D.FIN_T, Plan.FIN_DEPTH, finZ1 - finZ0, yaw, P.Fin)
		end
		a += Plan.FIN_STEP
	end
	if opts.noFins then
		fins:Destroy()
		return Kit.structural(flushGlass(folder)), nil
	end
	return Kit.structural(flushGlass(folder)), Kit.structural(flushFins(folder))
end

-- Glass line {axis, c, a0, a1, lo, hi} from z0 to z1 (glass, mullions, jambs) with
-- sliding openings {d0, d1} DOOR_H high from the floor zFloor. lo/hi name the line's
-- two ends (e.g. "S"/"N"). Options:
--   endA0/endA1 an end mullion at a0 / a1 (the line starts or ends at a plate edge or corner)
--   mullions    {origin, pitch}: mullions at origin + k * pitch, k >= 1, inside glass
--   panelSide   -1/+1: the side of the line the parked panels sit on, PANEL_OFFSET off it
--   stackHi     park both panels on the hi side, the second one MULLION_D further off the line
-- Everything stops at a1 (a cut edge of the build); a parked panel or jamb past a1 is
-- left out.
function Facade.glassLine(folder, name, line, z0, z1, zFloor, openings, opts)
	local m, flush = Kit.chunk(name)
	local mw, depth = D.MULLION, D.MULLION_D
	local g, h = D.GLASS_T / 2, depth / 2
	local zDoor = zFloor + Plan.DOOR_H
	-- glass segments between the jambs
	local segments, pos = {}, line.a0
	for _, o in openings do
		table.insert(segments, { pos, o[1] - mw })
		pos = o[2] + mw
	end
	table.insert(segments, { pos, line.a1 })
	for _, s in segments do
		if s[2] > s[1] then
			onLine(m, line, "Glass", s[1], s[2], -g, g, z0, z1, P.Glass)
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
		onLine(m, line, pre .. "Glass", p0 + mw, p1 - mw, side - g, side + g, zFloor + mw, zDoor - mw, P.Glass)
	end
	for _, o in openings do
		local d0, d1 = o[1], math.min(o[2], line.a1)
		onLine(m, line, "Jamb" .. line.lo, o[1] - mw, o[1], -h, h, z0, z1, P.Fin)
		if o[2] + mw <= line.a1 then
			onLine(m, line, "Jamb" .. line.hi, o[2], o[2] + mw, -h, h, z0, z1, P.Fin)
		end
		onLine(m, line, "Head", d0, d1, -h, h, zDoor, zDoor + mw, P.Fin)
		onLine(m, line, "Transom", d0, d1, -g, g, zDoor + mw, z1, P.Glass)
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

return Facade
