--!strict
-- Convex cutting table in upper GUST metres. Fields claim the floor in order.
-- A later board is sawn at the exact edge of each earlier claim. Rectangles
-- keep their grain axis, with right triangles at oblique terminations.
local Floors = require("./ResidenceFloorsPlan")
local Layout = require("./ResidenceLayout")
type Rect = Layout.Reserve
type Point = { number }
export type Path = { Point }
export type Mask = { path: Path, bounds: Rect }
export type Part = { u: number, v: number, w: number, d: number, yaw: number, hand: number }
local Cut = {}
-- Numerical noise at coincident edges and the shortest useful offcut.
local EPS = 1e-8
local KERF = Floors.joint / 2

function Cut.rect(r: Rect): Path
	return { { r.u0, r.v0 }, { r.u1, r.v0 }, { r.u1, r.v1 }, { r.u0, r.v1 } }
end

function Cut.bounds(path: Path): Rect
	local u0, v0, u1, v1 = math.huge, math.huge, -math.huge, -math.huge
	for _, p in path do
		u0, v0 = math.min(u0, p[1]), math.min(v0, p[2])
		u1, v1 = math.max(u1, p[1]), math.max(v1, p[2])
	end
	return Floors.rect(u0, v0, u1, v1)
end

function Cut.meet(a: Rect, b: Rect): boolean
	return a.u0 < b.u1 - EPS and a.u1 > b.u0 + EPS and a.v0 < b.v1 - EPS and a.v1 > b.v0 + EPS
end

local function unit(a: Point, b: Point): (number, number)
	local x, y = b[1] - a[1], b[2] - a[2]
	local length = math.sqrt(x * x + y * y)
	return x / length, y / length
end

-- Mitre at the intersection of adjacent tangents. Positive is left of travel.
function Cut.offset(path: Path, distance: number): Path
	local out: Path = {}
	for i, p in path do
		local x, y = unit(path[(i - 2) % #path + 1], p)
		local u, v = unit(p, path[i % #path + 1])
		local reach = distance / (1 + x * u + y * v)
		table.insert(out, { p[1] - reach * (y + v), p[2] + reach * (x + u) })
	end
	return out
end

-- Split once per line, sharing each intersection between the two cuts.
local function split(path: Path, a: Point, b: Point): (Path, Path)
	local x, y = unit(a, b)
	local function side(p: Point): number
		return x * (p[2] - a[2]) - y * (p[1] - a[1])
	end
	local left: Path, right: Path = {}, {}
	local previous = path[#path]
	local before = side(previous)
	for _, p in path do
		local after = side(p)
		if (before > EPS and after < -EPS) or (before < -EPS and after > EPS) then
			local t = before / (before - after)
			local point = { previous[1] + (p[1] - previous[1]) * t, previous[2] + (p[2] - previous[2]) * t }
			table.insert(left, point)
			table.insert(right, point)
		end
		if after >= -EPS then
			table.insert(left, p)
		end
		if after <= EPS then
			table.insert(right, p)
		end
		previous, before = p, after
	end
	return left, right
end

-- The cutter winds anticlockwise. If it misses, preserve the uncut piece.
function Cut.clip(path: Path, cutter: Path, offcuts: { Path }?): Path
	local inside = path
	local mark = if offcuts ~= nil then #offcuts else 0
	for i, a in cutter do
		local nextPath, outside = split(inside, a, cutter[i % #cutter + 1])
		if #nextPath < 3 then
			if offcuts ~= nil then
				for j = #offcuts, mark + 1, -1 do
					offcuts[j] = nil
				end
				table.insert(offcuts, path)
			end
			return {}
		end
		if offcuts ~= nil and #outside >= 3 then
			table.insert(offcuts, outside)
		end
		inside = nextPath
	end
	return inside
end

function Cut.mask(path: Path): Mask
	return { path = path, bounds = Cut.bounds(path) }
end

function Cut.minus(path: Path, masks: { Mask }): { Path }
	local bounds = Cut.bounds(path)
	local pieces = { path }
	for _, mask in masks do
		if Cut.meet(bounds, mask.bounds) then
			local nextPieces: { Path } = {}
			for _, p in pieces do
				if #pieces == 1 or Cut.meet(Cut.bounds(p), mask.bounds) then
					-- A pier has many short tangents. Only the facets within
					-- this stave can cut it. Extending the others through
					-- the grain would fan a long board into tiny wedges.
					local edge = mask.path
					if #edge > 4 then
						edge = Cut.clip(edge, Cut.rect(Cut.bounds(p)))
					end
					if #edge == 0 then
						table.insert(nextPieces, p)
					else
						Cut.clip(p, edge, nextPieces)
					end
				else
					table.insert(nextPieces, p)
				end
			end
			pieces = nextPieces
			if #pieces == 0 then
				break
			end
		end
	end
	return pieces
end

-- Capture the keep-outs for this field before reserving its entire footprint,
-- joints included. The same cut list serves every piece of its pattern.
function Cut.claim(masks: { Mask }, boundary: Path, region: Path): (Path) -> { Path }
	local limits = Cut.clip(region, boundary)
	local holes: { Mask } = {}
	if #limits > 0 then
		local area = Cut.mask(limits)
		for _, mask in masks do
			if Cut.meet(area.bounds, mask.bounds) then
				table.insert(holes, mask)
			end
		end
		table.insert(masks, area)
	end
	return function(path: Path): { Path }
		if #limits == 0 then
			return {}
		end
		local inside = Cut.clip(path, limits)
		return if #inside == 0 then {} else Cut.minus(inside, holes)
	end
end

function Cut.turn(path: Path, yaw: number, u: number, v: number): Path
	if yaw == 0 then
		return path
	end
	local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	local turned: Path = {}
	for _, p in path do
		local x, y = p[1] - u, p[2] - v
		table.insert(turned, { u + x * c - y * s, v + x * s + y * c })
	end
	return turned
end

-- A right triangle points from the toe A to the square end B, with C
-- directly over B. Its hand chooses which side of the base rises to C.
local function wedge(out: { Part }, a: Point, b: Point, c: Point, minimum: number)
	local x, y = b[1] - a[1], b[2] - a[2]
	local dx, dy = c[1] - b[1], c[2] - b[2]
	local width, depth = math.sqrt(x * x + y * y), math.sqrt(dx * dx + dy * dy)
	if math.min(width, depth) >= minimum then
		table.insert(out, {
			u = (a[1] + c[1]) / 2,
			v = (a[2] + c[2]) / 2,
			w = width,
			d = depth,
			yaw = math.deg(math.atan2(y, x)),
			hand = math.sign(x * dy - y * dx),
		})
	end
end

-- General offcut. Drop the altitude onto the longest side so its foot
-- cannot fall beyond an endpoint. A square corner only needs one wedge.
local function triangle(out: { Part }, a: Point, b: Point, c: Point)
	local function length2(p: Point, q: Point): number
		return (q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2
	end
	local ab, bc, ca = length2(a, b), length2(b, c), length2(c, a)
	if math.max(ab, bc, ca) < KERF ^ 2 then
		return
	end
	if bc > ab and bc >= ca then
		a, b, c = b, c, a
	elseif ca > ab then
		a, b, c = c, a, b
	end
	local x, y = unit(a, b)
	local t = (c[1] - a[1]) * x + (c[2] - a[2]) * y
	local foot = { a[1] + t * x, a[2] + t * y }
	wedge(out, a, foot, c, KERF)
	wedge(out, b, foot, c, KERF)
end

-- For the common straight stave or trapezoid, cut end wedges and keep
-- the long middle in a single timber. Only complex corners need a fan.
function Cut.parts(path: Path, yaw: number, inlay: boolean?): { Part }
	local output: { Part } = {}
	local straight = Cut.turn(path, -yaw, 0, 0)
	local r = Cut.bounds(straight)
	local top, bottom = r.v1, r.v0
	if math.min(r.u1 - r.u0, top - bottom) < KERF then
		return output
	end
	local left, right = { math.huge, math.huge }, { -math.huge, -math.huge }
	local simple = true
	for _, p in straight do
		local i = if p[2] < bottom + EPS then 1 elseif p[2] > top - EPS then 2 else 0
		if i == 0 then
			simple = false
			break
		end
		left[i], right[i] = math.min(left[i], p[1]), math.max(right[i], p[1])
	end
	local lo, hi = math.max(left[1], left[2]), math.min(right[1], right[2])
	if not simple or hi < lo - EPS then
		for i = 3, #path do
			triangle(output, path[1], path[i - 1], path[i])
		end
		return output
	end
	if hi - lo >= KERF then
		local centre = Cut.turn({ { (lo + hi) / 2, (bottom + top) / 2 } }, yaw, 0, 0)[1]
		table.insert(output, { u = centre[1], v = centre[2], w = hi - lo, d = top - bottom, yaw = yaw, hand = 0 })
	end
	-- Thin strings turn through shallow angles. Their mitre tips finish
	-- an unbroken inlay, even when narrower than a board joint.
	local minimum = if inlay then EPS else KERF
	for _, pair in { left, right } do
		if math.abs(pair[2] - pair[1]) >= minimum then
			local edge = if pair == left then lo else hi
			local v = if pair[1] == edge then top else bottom
			local p = Cut.turn({ { pair[1] + pair[2] - edge, v }, { edge, v }, { edge, top + bottom - v } }, yaw, 0, 0)
			wedge(output, p[1], p[2], p[3], minimum)
		end
	end
	return output
end

return table.freeze(Cut)
