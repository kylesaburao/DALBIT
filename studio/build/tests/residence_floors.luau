--!strict
-- luau studio/build/tests/residence_floors.luau
-- Inspect the real upper-grid polygons. Floor geometry is independent of
-- house lift scale, elevation and arrival coordinates, so use a unit frame.
local Layout = require("../Build/ResidenceLayout")
local Rooms = require("../Build/ResidenceRooms")
local Plan = require("../Build/ResidenceFloorsPlan")
local R, S = Rooms.byId, Plan.stock
local layout = Layout.make(require("../Plan"), 1, {
	GroundY = 0,
	Arrival = 0,
	OriginX = 0,
	OriginY = 0,
	WestInfill = R.H01,
})
local schedule = Plan.make(layout.Pool, layout.Piers)
type Piece = Plan.Piece

local function has(field: { Piece }, stock: string): boolean
	for _, p in field do
		if p.stock == stock then
			return true
		end
	end
	return false
end

-- Recover the full parquet over its joint lines. A stave ends against the
-- long side of the next one unless it meets the perimeter string.
local function checkWeave(field: { Piece })
	local cells: { [number]: { [number]: Piece } } = {}
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, p in field do
		if p.stock == S.Parquet then
			x0, y0 = math.min(x0, p.u0), math.min(y0, p.v0)
			x1, y1 = math.max(x1, p.u1), math.max(y1, p.v1)
		end
	end
	local function count(span: number): number
		return math.round((span + Plan.joint) / Plan.stave)
	end
	local cols, rows = count(x1 - x0), count(y1 - y0)
	assert(cols > 0 and rows > 0 and has(field, S.Border) and has(field, S.String), "missing parquet surround")
	for _, p in field do
		if p.stock ~= S.Parquet then
			continue
		end
		local x, y = math.round((p.u0 - x0) / Plan.stave), math.round((p.v0 - y0) / Plan.stave)
		local w, d = count(p.u1 - p.u0), count(p.v1 - p.v0)
		assert(if p.alongV then w == 1 else d == 1, "board width")
		local a, b, n = if p.alongV then y else x, if p.alongV then y + d else x + w, if p.alongV then rows else cols
		assert(b - a <= Plan.length and (b - a == Plan.length or a == 0 or b == n), "cut away from perimeter")
		for i = x, x + w - 1 do
			cells[i] = cells[i] or {}
			for j = y, y + d - 1 do
				assert(cells[i][j] == nil, "double parquet")
				cells[i][j] = p
			end
		end
	end
	for i = 0, cols - 1 do
		for j = 0, rows - 1 do
			local p = assert(cells[i][j], "hole in parquet")
			local x, y = if p.alongV then i else i + 1, if p.alongV then j + 1 else j
			if x < cols and y < rows then
				local nextPiece = cells[x][y]
				assert(nextPiece == p or nextPiece.alongV ~= p.alongV, "non-interlocking staves")
			end
		end
	end
end

checkWeave(schedule.P02)
checkWeave(schedule.S01)
for _, field in { schedule.S02, schedule.P05, schedule.Q01 } do
	assert(has(field, S.Oak), "missing broad boards")
end
for _, field in { schedule.P10, schedule.A07, schedule.Q01, schedule.W03 } do
	assert(has(field, S.Tile) and has(field, S.Slate), "missing bordered tile")
end
assert(has(schedule.S04, S.Wool) and has(schedule.Thresholds, S.Sill), "carpet and door strips")

-- Every exposed passage panel takes oak while its slate border, the pool
-- tiles and the back-of-house paving keep their own surfaces.
local circulation: { [string]: boolean } = table.freeze({ H08 = true, P12 = true, Q05 = true })
local overlays = 0
for name, field in schedule do
	for _, p in field do
		local stock = Plan.finishStock(name, p.stock)
		if circulation[name] and p.stock == S.Paver then
			assert(stock == S.Oak, name .. " passage floor")
			overlays += 1
		else
			assert(stock == p.stock, name .. " unrelated finish")
		end
	end
end
for name in circulation do
	assert(has(schedule[name], S.Paver) and has(schedule[name], S.Slate), name .. " passage border")
end
print("PASS oak overlays", overlays)

-- A threshold fills one opening and no jamb. Internal bathroom transitions
-- use the same returns as the wet wall panels.
local Shell = require("../Build/ResidenceShellPlan")
local lines = Shell.make()
local guestU, guestV = Plan.guestBath(lines)
for _, p in schedule.Q01 do
	if p.stock == S.Tile then
		assert(p.u0 > guestU and p.v0 > guestV, "guest tile escaped bathroom")
	end
end
for _, p in schedule.Thresholds do
	local group: { [number]: Shell.Line } = if p.alongV then lines.v else lines.h
	local lo, hi = if p.alongV then p.v0 else p.u0, if p.alongV then p.v1 else p.u1
	local start, stop = if p.alongV then p.u0 else p.v0, if p.alongV then p.u1 else p.v1
	local located = false
	for at, line in group do
		if start == at - Rooms.wall / 2 and stop == at + Rooms.wall / 2 then
			for _, door in line.doors do
				if door.lo == lo and door.hi == hi then
					located = true
				end
			end
		end
	end
	assert(located, "threshold detached from jambs")
end

-- Sweep the U bounds of each course (including the wedge cuts) in V.
-- Overlap is tested only against pieces still on the active scan line.
type Box = { u0: number, v0: number, u1: number, v1: number, label: string }
local bounds: { Box } = {}
local parts = 0
for name, field in schedule do
	for _, p in field do
		local half = (p.v1 - p.v0) / 2
		local left, right = math.abs(p.left) * half, math.abs(p.right) * half
		assert(half > 0 and p.u0 + left < p.u1 - right, name .. " inverted board")
		parts += 1 + (if left > 0 then 1 else 0) + (if right > 0 then 1 else 0)
		local a, b = p.u0 - left, p.u1 + right
		for _, r in { layout.Pool, layout.Service, layout.Escape1, layout.Escape2 } do
			assert(a >= r.u1 or b <= r.u0 or p.v0 >= r.v1 or p.v1 <= r.v0, `{name} reserve {a},{p.v0}..{b},{p.v1}`)
		end
		for _, pier in layout.Piers do
			local x, y = math.max(a - pier.u, 0, pier.u - b), math.max(p.v0 - pier.v, 0, pier.v - p.v1)
			assert(x * x + y * y >= pier.r * pier.r, name .. " pier " .. pier.name)
		end
		table.insert(bounds, { u0 = a, u1 = b, v0 = p.v0, v1 = p.v1, label = name .. " " .. p.stock })
	end
end
table.sort(bounds, function(a, b)
	return a.v0 < b.v0
end)
for i, a in bounds do
	for j = i + 1, #bounds do
		local b = bounds[j]
		if b.v0 >= a.v1 then
			break
		end
		assert(a.u0 >= b.u1 or a.u1 <= b.u0, a.label .. " overlaps " .. b.label)
	end
end
print("PASS residence_floors", parts, "parts including chamfer cuts, clear of piers and reserves")
