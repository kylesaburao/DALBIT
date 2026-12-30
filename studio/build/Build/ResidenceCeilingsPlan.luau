--!strict
-- Reflected ceiling plan in GUST metres. Shell returns and the pool pier
-- interrupt the lining. The room finish includes any nested allocations.
local Rooms = require("./ResidenceRooms")
local Shell = require("./ResidenceShellPlan")
local Social = require("./ResidenceSocialPlan")
local Tower = require("./DataCentreLayout")
local R = Rooms.byId
local WALL = Rooms.wall / 2
local STOCK = 3.6 -- longest removable panel
local STEP = 0.45 -- shorter courses against a diagonal
local COFFER = table.freeze({ width = 9.6, depth = 6.4, rail = 0.22, table = Social.dining })
local Plan = { coffer = COFFER }
type Room = Rooms.Room
export type Panel = { u0: number, v0: number, u1: number, v1: number }
type Cut = { lo: number, hi: number }

-- Split at the shell's wall axes before panelising. Short partition
-- returns line up with the nearest ceiling joint on the open side.
local function levels(path: Rooms.Polygon, walls: Shell.Lines): { number }
	local heights: { number } = {}
	local lo, hi = math.huge, -math.huge
	for _, p in path do
		if table.find(heights, p[2]) == nil then
			table.insert(heights, p[2])
		end
		lo, hi = math.min(lo, p[1]), math.max(hi, p[1])
	end
	table.sort(heights)
	local south, north = heights[1], heights[#heights]
	for v, line in walls.h do
		if v > south and v < north then
			for _, span in line.spans do
				if span.hi > lo and span.lo < hi and table.find(heights, v) == nil then
					table.insert(heights, v)
					break
				end
			end
		end
	end
	table.sort(heights)
	return heights
end

-- Every parent allocation has one continuous span at any given V. For a
-- sloping end use the inner of its endpoints so square panels cannot cross it.
local function spanAt(path: Rooms.Polygon, south: number, north: number): (number, number, boolean)
	local lo, hi, sloped = -math.huge, math.huge, false
	for i, p in path do
		local q = path[i % #path + 1]
		if math.min(p[2], q[2]) > south or math.max(p[2], q[2]) < north then
			continue
		end
		local slope = (q[1] - p[1]) / (q[2] - p[2])
		local x = p[1] + slope * (south - p[2])
		local y = p[1] + slope * (north - p[2])
		sloped = sloped or slope ~= 0
		if q[2] > p[2] then
			hi = math.min(hi, x, y)
		else
			lo = math.max(lo, x, y)
		end
	end
	assert(lo > -math.huge and hi < math.huge, "ResidenceCeilings: open room contour")
	return lo, hi, sloped
end

local function cutsAt(room: Room, south: number, north: number, walls: Shell.Lines): { Cut }
	local cuts: { Cut } = {}
	for u, line in walls.v do
		for _, span in line.spans do
			if span.hi > south and span.lo < north then
				table.insert(cuts, { lo = u - WALL, hi = u + WALL })
				break
			end
		end
	end
	if room == R.W01 then
		for _, pier in Tower.circles do
			local u, v, r = pier[1], pier[2], pier[3]
			assert(
				type(u) == "number" and type(v) == "number" and type(r) == "number",
				"ResidenceCeilings: invalid pier"
			)
			if v + r > south and v - r < north then
				table.insert(cuts, { lo = u - r, hi = u + r })
			end
		end
	end
	table.sort(cuts, function(a, b)
		return a.lo < b.lo
	end)
	return cuts
end

local function course(
	panels: { Panel },
	room: Room,
	path: Rooms.Polygon,
	walls: Shell.Lines,
	a: number,
	b: number,
	gap: number
)
	local lo, hi, sloped = spanAt(path, a, b)
	local edge = if sloped then Rooms.wall else WALL
	local cursor, stop = lo + edge + gap, hi - edge - gap
	if room == R.H01 then
		-- Leave the blind service hoist and its entire return uncovered.
		cursor = math.max(cursor, room.u0 + (room.v1 - room.v0))
	end
	local function fill(last: number)
		local width = last - cursor
		if width <= gap then
			return
		end
		local count = math.ceil(width / STOCK)
		local pitch = width / count
		for i = 1, count do
			local start = cursor + (i - 1) * pitch
			table.insert(panels, { u0 = start, u1 = start + pitch - gap, v0 = a, v1 = b })
		end
	end
	for _, cut in cutsAt(room, a, b, walls) do
		if cut.lo >= stop then
			break
		end
		fill(cut.lo - gap)
		cursor = math.max(cursor, cut.hi + gap)
	end
	fill(stop)
end

function Plan.fields(room: Room, walls: Shell.Lines, gap: number): { Panel }
	local path = Shell.envelope(room)
	local heights = levels(path, walls)
	local panels: { Panel } = {}
	for i = 2, #heights do
		local a, b = heights[i - 1] + WALL + gap, heights[i] - WALL - gap
		if b - a > gap then
			local _, _, sloped = spanAt(path, a, b)
			local count = math.ceil((b - a) / (if sloped then STEP else STOCK))
			local pitch = (b - a) / count
			for j = 1, count do
				course(panels, room, path, walls, a + (j - 1) * pitch, a + j * pitch - gap, gap)
			end
		end
	end
	return panels
end

-- The studio reveals reach the facade. On the west only the break
-- between the gym and the guest return is available to the gallery.
function Plan.returns(): { Panel }
	local u, v = Rooms.innerGlass[3][1] - Rooms.wall, Rooms.innerGlass[5][2] - Rooms.wall
	local panels: { Panel } = {}
	local function add(u0: number, v0: number, u1: number, v1: number)
		table.insert(panels, { u0 = u0, v0 = v0, u1 = u1, v1 = v1 })
	end
	add(-u, R.W02.v1, R.Q05.u0, R.Q01.v0)
	add(R.Q04.u1, R.Q04.v1, R.P13.u0, v)
	add(R.P14.u1, R.P10.v1, R.P05.u0, v)
	add(R.Q04.u1, -v, R.S02.u0, R.H05.v0)
	return panels
end

return table.freeze(Plan)
