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
insert(Cut.rect(Floors.rect(52, -10.3, 57, -10.1)), "salon sole plate")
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
			local endU = if wall.alongV then u else u + door.width / 2 - JOINT
			local endV = if wall.alongV then v + door.width / 2 - JOINT else v
			at(Ground.names.threshold, S.String, endU, endV)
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
-- A full thin string needs two small wedges at every shallow bend.
-- Check the exact finished corners, including both hands of each mitre.
local function completeMitres(group: string, stock: string, path: Path)
	local hits = table.create(#path, 0)
	for _, piece in groups[group] do
		if piece.stock == stock then
			for _, p in shape(piece.part) do
				for i, corner in path do
					if math.abs(corner[1] - p[1]) + math.abs(corner[2] - p[2]) < 1e-7 then
						hits[i] += 1
					end
				end
			end
		end
	end
	for i, n in hits do
		assert(n >= 2, `open {stock} mitre at {path[i][1]}, {path[i][2]}`)
	end
end
for _, pier in l.Piers do
	if math.abs(pier.u) > l.Hall[3][1] or math.abs(pier.v) > l.Hall[5][2] then
		local stringWidth = JOINT * 4
		completeMitres(Ground.names.piers, G.pierEdge, Ground.socket(pier, pier.r + stringWidth))
		completeMitres(Ground.names.piers, S.String, Ground.socket(pier, pier.r + Floors.stave + 2 * stringWidth))
	end
end
for _, side in { -1, 1 } do
	for _, inset in { 0, JOINT * 4 } do
		local distance = side * (Plan.ringWidth / 2 - Floors.stave / 2 - inset)
		completeMitres(Ground.names.ring, S.String, Cut.offset(Plan.ring, distance))
	end
end
-- Both applied rugs and flush inlays share exact 45-degree corners.
for _, name in { "MusicCarpet1", "MusicCarpet2", "Karaoke", "Cinema", "Daybed1", "Daybed2" } do
	local trim = if string.sub(name, 1, 6) == "Daybed" then S.String else G.binding
	local corners: Path = {}
	for _, piece in groups[name] do
		if piece.stock == trim then
			for _, q in shape(piece.part) do
				table.insert(corners, q)
			end
		end
	end
	local outer = Cut.bounds(corners)
	completeMitres(name, trim, Cut.rect(outer))
	if trim == G.binding and name ~= "Karaoke" and name ~= "Cinema" then
		local second = Floors.inside(outer, 4 * JOINT + Floors.stave / 3)
		completeMitres(name, trim, Cut.rect(second))
	end
end
-- The lounge leaf has gone. Nothing interrupts the walnut at the old
-- opening, while the piano arch still carries its threshold.
at("Bar", S.Border, 6.9, Plan.rooms.Bar.v1 - Plan.typical / 4)
at(Ground.names.threshold, S.Sill, Plan.rooms.Bar.u1, -25.55)
-- Measure both end lines over the full six metres. The former overhangs
-- are finished in the surrounding oak, allowing just the board joints.
local function endLine(side: number, v: number, stop: number)
	local halfWidth = l.AxisWidth / 2
	local area, edge = 0, 0
	for _, piece in groups[Ground.names.axis] do
		for _, p in shape(piece.part) do
			assert((p[2] - v) * side <= 1e-7, "projecting gallery")
		end
		if piece.stock == S.Border then
			local path = shape(piece.part)
			for i, a in path do
				local b = path[i % #path + 1]
				if math.abs(a[2] - v) + math.abs(b[2] - v) < 1e-7 then
					edge += math.abs(b[1] - a[1])
				end
			end
		end
	end
	for _, piece in groups.OpenOak do
		local p = piece.part
		if math.abs(p.u) < halfWidth + p.w / 2 and math.abs(p.v - (v + stop) / 2) < (math.abs(stop - v) + p.d) / 2 then
			assert(piece.stock == S.Oak and p.yaw == 0 and p.hand == 0, "interrupted crossing")
			local w, d = (p.w + JOINT) / 2, (p.d + JOINT) / 2
			local span = math.min(p.u + w, halfWidth) - math.max(p.u - w, -halfWidth)
			local depth = math.min(p.v + d, math.max(v, stop)) - math.max(p.v - d, math.min(v, stop))
			area += span * depth
		end
	end
	assert(math.abs(edge - l.AxisWidth) < 1e-7, "short gallery end")
	assert(math.abs(area - l.AxisWidth * math.abs(stop - v)) < 1e-7, `exposed substrate {area}`)
end
endLine(1, 26, Plan.rooms.Library.v0)
endLine(-1, -23.5, Plan.rooms.Bar.v1)
at(Ground.names.axis, S.Parquet, Plan.faceU - Floors.board, 0)
at(Ground.names.axis, S.Parquet, Plan.rooms.Plant.u1 + Floors.board, 0)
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
at(Ground.names.fern, S.Oak, -57, 31)
at(Ground.names.fern, S.Oak, -55.25, 38.4)
at(Ground.names.fern, S.Border, -60, Plan.rooms.Fern.v0 + Floors.stave / 2)
at("PoolDeck", G.spa, -48, -32)
for _, name in { "Bath01", "Bath02", "Bath03", "Bath04", "BathPrimary", "ArrivalWC", "DailyWC", "SpaWC", "BarWC" } do
	local mosaic, stone = false, false
	for _, p in groups[name] do
		mosaic = mosaic or p.stock == G.mosaic
		stone = stone or p.stock == G.stone
	end
	assert(mosaic and stone, `missing stone field or mosaic {name}`)
end
-- Each side of the walk has one mitred rim and uninterrupted U courses.
-- The collar trims the oak directly, with no second border around the pier.
local salon = Ground.names.salon
local room = Plan.rooms.Salon
local west, east = Plan.rooms.PantryLink.u1, Plan.faceU
local mid = (room.v0 + room.v1) / 2
local border = Floors.stave
local boards, rims = 0, 0
for _, piece in groups[salon] do
	local p = piece.part
	if piece.stock == S.Oak then
		boards += 1
		assert(p.hand ~= 0 or p.yaw == 0, "crossed salon grain")
	else
		assert(piece.stock == S.Border, "unexpected salon inlay")
		rims += 1
	end
	for _, q in shape(p) do
		assert(q[1] >= west - JOINT and q[1] <= east + JOINT, "salon past pantry or reveal")
		assert(q[2] >= room.v0 - JOINT and q[2] <= room.v1 + JOINT, "salon past dining or garden")
	end
end
at(salon, S.Border, west + border / 2, mid)
at(salon, S.Border, east - border / 2, mid)
at(salon, S.Border, east - Floors.board, room.v0 + border / 2)
at(salon, S.Border, east - Floors.board, room.v1 - border / 2)
for _, sign in { -1, 1 } do
	-- Probe the slanted and steep sections of each ring edge from its
	-- centre line, a half-border in, and again on the adjoining oak.
	for _, offset in { border / 2, border + Floors.board / 2 } do
		local path = Cut.offset(Plan.ring, sign * (Plan.ringWidth / 2 + offset))
		for i, a in path do
			local b = path[i % #path + 1]
			local u, v = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
			if u > west and v > room.v0 and v < room.v1 then
				at(salon, if offset < border then S.Border else S.Oak, u, v)
			end
		end
	end
end
for _, pier in l.Piers do
	if pier.u > west and pier.v > room.v0 and pier.v < room.v1 then
		local trim = math.huge
		for _, piece in groups[Ground.names.piers] do
			local b = Cut.bounds(shape(piece.part))
			if b.u0 <= pier.u and b.u1 >= pier.u and b.v1 <= pier.v and piece.stock == S.String then
				trim = math.min(trim, pier.v - b.v0)
			end
		end
		at(salon, S.Oak, pier.u, pier.v - trim - JOINT)
	end
end
print("Salon", boards, "oak", rims, "border", count - #groups[salon], "other floor pieces")
print(
	"PASS residence93_finishes_plan",
	count,
	"pieces",
	math.round(total),
	"m² outside the hall, clear of piers and coping"
)
