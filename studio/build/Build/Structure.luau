-- Structure constructors: floor slab, mega-deck with its board-formed edge bands and
-- recessed brass line, mega-column with brass rings, cruciform centre column.
-- Plan rects are {x0, y0, x1, y1}. Every chunk is structure, locked (Kit.structural).
-- Mirror of studio/build/Build/Structure.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

local Structure = {}

-- Floor slab: blocks {name, rect, zTop?} between z0 and z1 (zTop overrides z1, e.g. under a
-- recess), plus optional strips {name, rect} that bring bare slab up to finished-floor level
-- (z1 + FINISH_T) where no tiles lie.
function Structure.slab(folder, name, bodies, z0, z1, strips)
	local m, flush = Kit.chunk(name)
	for _, b in bodies do
		local r = b[2]
		Kit.box(m, b[1], r[1], r[2], z0, r[3], r[4], b[3] or z1, P.Concrete)
	end
	for _, s in strips or {} do
		local r = s[2]
		Kit.box(m, s[1], r[1], r[2], z1, r[3], r[4], z1 + D.FINISH_T, P.Concrete)
	end
	return Kit.structural(flush(folder))
end

-- Box from an edge's along range a0..a1, across range c0..c1 (plan y for axis "x", plan x
-- for axis "y") and z0..z1.
local function edgeBox(m, name, axis, a0, a1, c0, c1, z0, z1, finish, opts)
	if axis == "x" then
		return Kit.box(m, name, a0, c0, z0, a1, c1, z1, finish, opts)
	end
	return Kit.box(m, name, c0, a0, z0, c1, a1, z1, finish, opts)
end

-- Board-formed edge band on a deck face: edge {axis, c, a0, a1, outward} runs along plan
-- axis ("x" or "y") at the fixed other coordinate c and faces outward (+1/-1 along the
-- other axis). The band is RECESS thick; a recessed brass line runs at mid-height and the
-- board bands stop at it.
local function edgeBand(m, edge, z0, z1)
	local inward = -edge.outward
	local back = edge.c + inward * D.RECESS
	local mid = (z0 + z1) / 2
	local half = D.BRASS_LINE / 2
	local i = 0
	for _, run in { { z0, mid - half }, { mid + half, z1 } } do
		for _, b in Kit.bands(run[1], run[2]) do
			i += 1
			edgeBox(m, "EdgeBand" .. i, edge.axis, edge.a0, edge.a1, edge.c, back, b[1], b[2], P.Concrete,
				{ color = Kit.tone(P.Concrete[2], b[3] * D.TONE) })
		end
	end
	-- at a deck corner (edge.corners) the lines butt as the bands do: a "through" edge's line (its band the full
	-- length) runs to the other line's outer face, a "butt" edge's line (its band stopping RECESS short) to the
	-- through line's inner face, so the two meet flush in the groove
	local l0, l1 = edge.a0, edge.a1
	if edge.corners then
		local e = edge.corners == "through" and D.RECESS - D.BRASS_LINE_D / 2 or D.BRASS_LINE_D / 2
		l0, l1 = l0 + e, l1 - e
	end
	edgeBox(m, "BrassLine", edge.axis, l0, l1, back - D.BRASS_LINE_D / 2, back + D.BRASS_LINE_D / 2,
		mid - half, mid + half, P.Brass, { decor = true })
end

-- Mega-deck between z0 and z1: body blocks {name, rect} set back RECESS from the edge
-- face, and the edge band along plan y = edge.y from edge.x0 to edge.x1.
function Structure.megaDeck(folder, name, bodies, z0, z1, edge)
	local m, flush = Kit.chunk(name)
	local inward = -edge.outward
	for _, b in bodies do
		local r = b[2]
		local y0, y1 = r[2], r[4]
		if edge.outward < 0 then
			y0 = math.max(y0, edge.y + inward * D.RECESS)
		else
			y1 = math.min(y1, edge.y + inward * D.RECESS)
		end
		Kit.box(m, b[1], r[1], y0, z0, r[3], y1, z1, P.Concrete)
	end
	edgeBand(m, { axis = "x", c = edge.y, a0 = edge.x0, a1 = edge.x1, outward = edge.outward }, z0, z1)
	return Kit.structural(flush(folder))
end

-- Mega-deck between z0 and z1 with body blocks {name, rect, zTop?} (zTop overrides z1, e.g.
-- under a recess) and an edge band on each edge {name, axis, c, a0, a1, outward, corners?}. The
-- caller sets the bodies back RECESS from the banded faces.
function Structure.deck(folder, name, bodies, z0, z1, edges)
	local m, flush = Kit.chunk(name)
	for _, b in bodies do
		local r = b[2]
		Kit.box(m, b[1], r[1], r[2], z0, r[3], r[4], b[3] or z1, P.Concrete)
	end
	for _, e in edges do
		local em = Instance.new("Model")
		em.Name = e.name
		edgeBand(em, e, z0, z1)
		em.Parent = m
	end
	return Kit.structural(flush(folder))
end

-- Round mega-column at plan (cx, cy) from z0 to z1: board bands, brass rings at both ends.
function Structure.megaColumn(folder, name, cx, cy, z0, z1)
	local m, flush = Kit.chunk(name)
	for i, b in Kit.bands(z0, z1) do
		Kit.cylinder(m, "Band" .. i, cx, cy, b[1], b[2], Plan.COL_R, P.Concrete,
			{ color = Kit.tone(P.Concrete[2], b[3] * D.TONE) })
	end
	local ringR = Plan.COL_R + D.RECESS
	Kit.cylinder(m, "BrassRing_Base", cx, cy, z0, z0 + D.RING_H, ringR, P.Brass, { decor = true })
	Kit.cylinder(m, "BrassRing_Capital", cx, cy, z1 - D.RING_H, z1, ringR, P.Brass, { decor = true })
	return Kit.structural(flush(folder))
end

-- Cruciform column centred on plan (cx, cy): two crossing arms `arm` thick and `span`
-- long from z0 to z1, in board bands, with brass rings (the cross outline RECESS proud)
-- at both ends.
function Structure.cruciform(folder, name, cx, cy, arm, span, z0, z1)
	local m, flush = Kit.chunk(name)
	local a, b = arm / 2, span / 2
	local function cross(tag, za, zb, grow, finish, opts)
		Kit.box(m, tag .. "_NS", cx - a - grow, cy - b - grow, za, cx + a + grow, cy + b + grow, zb, finish, opts)
		Kit.box(m, tag .. "_EW", cx - b - grow, cy - a - grow, za, cx + b + grow, cy + a + grow, zb, finish, opts)
	end
	for i, band in Kit.bands(z0, z1) do
		cross("Band" .. i, band[1], band[2], 0, P.Concrete, { color = Kit.tone(P.Concrete[2], band[3] * D.TONE) })
	end
	cross("BrassRing_Base", z0, z0 + D.RING_H, D.RECESS, P.Brass, { decor = true })
	cross("BrassRing_Capital", z1 - D.RING_H, z1, D.RECESS, P.Brass, { decor = true })
	return Kit.structural(flush(folder))
end

return Structure
