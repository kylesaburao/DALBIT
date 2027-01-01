--!strict
-- luau studio/build/tests/residence93_finishes_plan.luau
-- Reconstruct the walking faces from oriented parts. Index local neighbours
-- and test every overlapping pair, plus the source plan's protected areas.
local Layout = require("../Build/ResidenceLayout")
local Rooms = require("../Build/ResidenceRooms")
local Plan = require("../Build/Residence93Plan")
local Structure = require("../Build/Residence93StructurePlan")
local Floors = require("../Build/ResidenceFloorsPlan")
local Ground = require("../Build/Residence93FinishesPlan")
local Cut = require("../Build/Residence93FinishesCut")
local l = Layout.make(
	require("../Plan"),
	1,
	{ OriginX = 0, OriginY = 0, GroundY = 0, Arrival = 0, WestInfill = Rooms.byId.H01 }
)
local groups = Ground.make(l)
local G, S = Ground.stock, Floors.stock
local JOINT = Floors.joint
type Path = Cut.Path
type Cell = { path: Path, bounds: Layout.Reserve, name: string }
local function shape(p: Cut.Part): Path
	local x, y = p.w / 2, p.d / 2
	local hand = p.hand
	local localPoints: Path = if hand == 0
		then { { -x, -y }, { x, -y }, { x, y }, { -x, y } }
		elseif hand == 1 then { { -x, -y }, { x, -y }, { x, y } }
		else { { x, y }, { -x, y }, { x, -y } }
	local c, s = math.cos(math.rad(p.yaw)), math.sin(math.rad(p.yaw))
	local points: Path = {}
	for _, q in localPoints do
		table.insert(points, { p.u + q[1] * c - q[2] * s, p.v + q[1] * s + q[2] * c })
	end
	return points
end

local function outside(a: Path, b: Path): boolean
	for i, p in a do
		local q = a[i % #a + 1]
		local x, y = q[1] - p[1], q[2] - p[2]
		local separate = true
		for _, v in b do
			if x * (v[2] - p[2]) - y * (v[1] - p[1]) > 1e-8 then
				separate = false
				break
			end
		end
		if separate then
			return true
		end
	end
	return false
end

local index: { [number]: { [number]: { Cell } } } = {}
local count, total = 0, 0
local function insert(path: Path, name: string)
	local b = Cut.bounds(path)
	local entry = { name = name, path = path, bounds = b }
	local pitch = Plan.ringWidth
	for x = math.floor(b.u0 / pitch), math.floor(b.u1 / pitch) do
		local column = index[x] or {}
		index[x] = column
		for y = math.floor(b.v0 / pitch), math.floor(b.v1 / pitch) do
			local cell = column[y] or {}
			column[y] = cell
			for _, other in cell do
				if Cut.meet(b, other.bounds) then
					assert(
						outside(path, other.path) or outside(other.path, path),
						`{name} overlaps {other.name} at {b.u0}, {b.v0}`
					)
				end
			end
			table.insert(cell, entry)
		end
	end
end
insert(l.Hall, "retained hall")
for _, basin in Structure.basins do
	local rim = Structure.rim(basin)
	insert(Cut.rect(Floors.rect(rim[1], rim[2], rim[3], rim[4])), "coping")
end
for _, pier in l.Piers do
	if math.abs(pier.u) > l.Hall[3][1] or math.abs(pier.v) > l.Hall[5][2] then
		insert(Ground.socket(pier, pier.r), pier.name)
	end
end
for group, list in groups do
	for _, piece in list do
		local p = piece.part
		insert(shape(p), group)
		count += 1
		total += p.w * p.d / (if p.hand == 0 then 1 else 2)
	end
end

local function at(group: string, stock: string, u: number, v: number)
	for _, piece in groups[group] do
		if piece.stock ~= stock then
			continue
		end
		local p = piece.part
		local c, s = math.cos(math.rad(p.yaw)), math.sin(math.rad(p.yaw))
		local x, y = (u - p.u) * c + (v - p.v) * s, (v - p.v) * c - (u - p.u) * s
		if
			math.abs(x) <= p.w / 2 + JOINT
			and math.abs(y) <= p.d / 2 + JOINT
			and (p.hand == 0 or y * p.hand <= x * p.d / p.w + JOINT)
		then
			return
		end
	end
	error(`{group} missing {stock} at {u}, {v}`)
end
for _, wall in Plan.walls do
	if wall.base == 0 then
		for _, door in wall.doors do
			local u, v = if wall.alongV then wall.at else door.centre, if wall.alongV then door.centre else wall.at
			at(Ground.names.threshold, S.Sill, u, v)
		end
	end
end
for i, a in Plan.ring do
	local b = Plan.ring[i % #Plan.ring + 1]
	local u, v = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
	local group = if math.min(math.abs(u), math.abs(v)) < l.AxisWidth / 2 then Ground.names.axis else Ground.names.ring
	at(group, S.Parquet, u, v)
end
for _, pier in l.Piers do
	if math.abs(pier.u) > l.Hall[3][1] or math.abs(pier.v) > l.Hall[5][2] then
		at(Ground.names.piers, G.pierKey, pier.u + pier.r + Floors.stave / 2, pier.v)
	end
end
at("Daily", S.Parquet, 55, 15)
at("Dining", G.chevron, 51, -33.4)
at("Primary", G.primary, 51.6, 35.8)
at("Bar", G.dark, 0, -29)
at("Cinema", G.cinema, -22, -37)
at("Karaoke", G.karaoke, -22, -29)
at("Listening", S.Walnut, 1, -44)
at("MusicCarpet1", G.carpet, 1, -40)
at("MusicCarpet2", G.carpet, 7, -40)
at("Daybed1", G.grill, -53, -35)
at("Daybed2", G.grill, -48, -35)
at("Garden", G.stone, 54, 5)
at("Fern", S.Paver, -57, 31)
at("PoolDeck", G.spa, -48, -32)
for _, name in { "Bath01", "Bath02", "Bath03", "Bath04", "BathPrimary", "ArrivalWC", "DailyWC", "SpaWC", "BarWC" } do
	local mosaic, stone = false, false
	for _, p in groups[name] do
		mosaic = mosaic or p.stock == G.mosaic
		stone = stone or p.stock == G.stone
	end
	assert(mosaic and stone, `missing stone field or mosaic {name}`)
end
local railA, railB = false, false
for _, piece in groups.Salon do
	if piece.stock == G.parquetCross and piece.part.hand == 0 then
		railA = railA or piece.part.yaw == 45
		railB = railB or piece.part.yaw == -45
	end
end
assert(railA and railB, "woven diagonal rails on Versailles panels")
print(
	"PASS residence93_finishes_plan",
	count,
	"pieces",
	math.round(total),
	"m² outside the hall, clear of piers and coping"
)
