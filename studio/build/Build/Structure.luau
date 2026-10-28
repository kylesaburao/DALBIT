-- Structure constructors: floor slab, mega-deck with its board-formed edge band and
-- recessed brass line, mega-column with brass rings. Plan rects are {x0, y0, x1, y1}.
-- Mirror of studio/build/Build/Structure.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

local Structure = {}

-- Floor slab: blocks {name, rect} between z0 and z1, plus optional strips {name, rect}
-- that bring bare slab up to finished-floor level (z1 + FINISH_T) where no tiles lie.
function Structure.slab(folder, name, bodies, z0, z1, strips)
	local m, flush = Kit.chunk(name)
	for _, b in bodies do
		local r = b[2]
		Kit.box(m, b[1], r[1], r[2], z0, r[3], r[4], z1, P.Concrete)
	end
	for _, s in strips or {} do
		local r = s[2]
		Kit.box(m, s[1], r[1], r[2], z1, r[3], r[4], z1 + D.FINISH_T, P.Concrete)
	end
	return flush(folder)
end

-- Board-formed edge band on a deck face running along plan x at plan y = edgeY, facing
-- outward (outward = -1: faces south). The band is RECESS thick; a recessed brass line
-- runs at mid-height and the board bands stop at it.
local function edgeBand(m, x0, x1, edgeY, outward, z0, z1)
	local inward = -outward
	local back = edgeY + inward * D.RECESS
	local mid = (z0 + z1) / 2
	local half = D.BRASS_LINE / 2
	local i = 0
	for _, run in { { z0, mid - half }, { mid + half, z1 } } do
		for _, b in Kit.bands(run[1], run[2]) do
			i += 1
			Kit.box(m, "EdgeBand" .. i, x0, edgeY, b[1], x1, back, b[2], P.Concrete,
				{ color = Kit.tone(P.Concrete[2], b[3] * D.TONE) })
		end
	end
	Kit.box(m, "BrassLine", x0, back - D.BRASS_LINE_D / 2, mid - half, x1, back + D.BRASS_LINE_D / 2,
		mid + half, P.Brass, { decor = true })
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
	edgeBand(m, edge.x0, edge.x1, edge.y, edge.outward, z0, z1)
	return flush(folder)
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
	return flush(folder)
end

return Structure
