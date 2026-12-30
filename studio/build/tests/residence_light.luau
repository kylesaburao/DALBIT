--!strict
-- luau studio/build/tests/residence_light.luau
-- Pure geometric reach from the lens centre. Ignore accent lights and
-- conservatively treat every partition as opaque even at its doorways.
local Lights = require("../Build/ResidenceLightPlan")
local Rooms = require("../Build/ResidenceRooms")
local Shell = require("../Build/ResidenceShellPlan")
local Ceilings = require("../Build/ResidenceCeilingsPlan")
local Bed = require("../Build/ResidencePrivatePlan").bed
local Plan = require("../Plan")
local Layout = require("../Build/ResidenceLayout")
local scale = Rooms.doorMin / Plan.CLEAR_AISLE
-- R031 section datum. Origin and west floor joint are unused by the fixture plan.
local l = Layout.make(Plan, scale, {
	GroundY = 0,
	OriginX = 0,
	OriginY = 0,
	Arrival = 4,
	WestInfill = Rooms.byId.H01,
})
local lines = Shell.make()
local R = Rooms.byId
local half = Rooms.wall / 2
local lining = half / 3
local groups = Lights.make(l, lining, half)
local cone = math.tan(math.rad(Lights.angle / 2))
local samples = 0
type Station = Lights.Station
local sources: { Station } = {}
local function inside(poly: Rooms.Polygon, u: number, v: number)
	local hit = false
	local a = poly[#poly]
	for _, b in poly do
		if (v < a[2]) ~= (v < b[2]) and u < a[1] + (b[1] - a[1]) * (v - a[2]) / (b[2] - a[2]) then
			hit = not hit
		end
		a = b
	end
	return hit
end
local diagonal: { Rooms.Polygon } = {}
for _, poly in { R.Q04.poly, R.W01.poly, R.P05.poly, R.S02.poly, Rooms.sleep } do
	for i, a in poly do
		local b = poly[i % #poly + 1]
		if
			a[1] ~= b[1]
			and a[2] ~= b[2]
			and math.abs(a[1]) < Rooms.innerGlass[3][1]
			and math.abs(b[1]) < Rooms.innerGlass[3][1]
		then
			table.insert(diagonal, { a, b })
		end
	end
end
local function blocked(u: number, v: number, x: number, y: number)
	local dx, dy = x - u, y - v
	for _, edge in diagonal do
		local a, b = edge[1], edge[2]
		local du, dv = b[1] - a[1], b[2] - a[2]
		local det = dx * dv - dy * du
		if det ~= 0 then
			local p, q = a[1] - u, a[2] - v
			local t = (p * dv - q * du) / det
			local z = (p * dy - q * dx) / det
			if t > 0 and t < 1 and z > 0 and z < 1 then
				return true
			end
		end
	end
	if dx ~= 0 or dy ~= 0 then
		for _, p in l.Piers do
			local t = math.clamp(((p.u - u) * dx + (p.v - v) * dy) / (dx * dx + dy * dy), 0, 1)
			if (u + t * dx - p.u) ^ 2 + (v + t * dy - p.v) ^ 2 < p.r ^ 2 then
				return true
			end
		end
	end
	for _, set in { lines.h, lines.v } do
		for _, line in set do
			local horizontal = line.axis == "h"
			local a, b = if horizontal then v else u, if horizontal then y else x
			if (a < line.at) ~= (b < line.at) then
				local t = (line.at - a) / (b - a)
				local p = if horizontal then u + (x - u) * t else v + (y - v) * t
				for _, span in line.spans do
					if p >= span.lo and p <= span.hi then
						return true
					end
				end
			end
		end
	end
	return false
end
local function clear(u: number, v: number, margin: number)
	for _, p in l.Piers do
		if (p.u - u) ^ 2 + (p.v - v) ^ 2 < (p.r + margin) ^ 2 then
			return false
		end
	end
	for _, set in { lines.h, lines.v } do
		for _, line in set do
			local horizontal = line.axis == "h"
			local a, b = if horizontal then v else u, if horizontal then u else v
			if math.abs(a - line.at) < margin + half then
				for _, span in line.spans do
					if b >= span.lo - margin and b <= span.hi + margin then
						return false
					end
				end
			end
		end
	end
	return true
end
local function clearFeature(s: Station, u: number, v: number, yaw: number, width: number, depth: number)
	local a = math.rad(yaw)
	local dx, dy = s.u - u, s.v - v
	local x = dx * math.cos(a) + dy * math.sin(a)
	local y = dy * math.cos(a) - dx * math.sin(a)
	return math.abs(x) > width / 2 + s.radius or math.abs(y) > depth / 2 + s.radius
end
local canopy = math.rad(Bed.yaw)
local coffer = Ceilings.coffer
local dining = coffer.table
for _, g in groups do
	local room = R[g.name]
	for _, s in g.stations do
		local at = `{g.name} {s.u}, {s.v}`
		assert(clear(s.u, s.v, s.radius), at .. " pier or partition")
		if room ~= nil then
			assert(inside(Shell.envelope(room), s.u, s.v), at .. " outside ceiling")
			local support = if room.subspace then R.W03 else room
			local touch = false
			for _, p in Ceilings.fields(support, lines, lining) do
				local dx = s.u - math.clamp(s.u, p.u0, p.u1)
				local dy = s.v - math.clamp(s.v, p.v0, p.v1)
				if dx ^ 2 + dy ^ 2 < (s.radius - lining) ^ 2 then
					touch = true
				end
			end
			assert(touch, at .. " missing soffit")
			assert(s.h < support.ceiling - lining, at .. " covered lens")
			if room == R.P05 then
				assert(
					clearFeature(
						s,
						Bed.u + Bed.raftD * math.sin(canopy),
						Bed.v - Bed.raftD * math.cos(canopy),
						Bed.yaw,
						Bed.raftWidth,
						Bed.raftLength
					),
					at .. " canopy"
				)
			elseif room == R.S02 then
				assert(clearFeature(s, dining.u, dining.v, dining.yaw, coffer.width, coffer.depth), at .. " coffer")
			end
		else
			for _, other in Rooms.list do
				if not other.subspace then
					assert(not inside(Shell.envelope(other), s.u, s.v), at .. " under " .. other.id)
				end
			end
		end

		table.insert(sources, s)
	end
end

local maxDistances: { [string]: number } = {}
local function probe(u: number, v: number, h: number, band: string)
	local nearest = math.huge
	for _, s in sources do
		local dh = s.h - h
		local d2 = (s.u - u) ^ 2 + (s.v - v) ^ 2
		local d = math.sqrt(dh ^ 2 + d2)
		if dh <= 0 or d >= s.reach or d >= nearest or d2 > (dh * cone) ^ 2 then
			continue
		end
		local hall = inside(l.Hall, s.u, s.v)
		if hall ~= (band ~= "outside") then
			continue
		end
		if band == "lobby" and s.top ~= l.Core.corridorTop then
			continue
		end
		if band == "under" and s.top ~= l.Ring.bottom then
			continue
		end
		if band == "hall" and s.h ~= l.ArtTop then
			continue
		end
		if not blocked(u, v, s.u, s.v) then
			nearest = d
		end
	end
	assert(nearest < math.huge, `No light at {u}, {v}, {h} ({band})`)

	maxDistances[band] = math.max(maxDistances[band] or 0, nearest)

	samples += 1
end
local step = Rooms.doorMin / 2
for i = -math.floor(Rooms.innerGlass[3][1] / step), math.floor(Rooms.innerGlass[3][1] / step) do
	for j = -math.floor(Rooms.innerGlass[5][2] / step), math.floor(Rooms.innerGlass[5][2] / step) do
		local u, v = i * step, j * step
		if not inside(Rooms.innerGlass, u, v) or not clear(u, v, 0) then
			continue
		end
		if not inside(l.Hall, u, v) then
			probe(u, v, 0, "outside")
			probe(u, v, 1, "outside")
		elseif math.abs(u) < l.Core.halfU and math.abs(v) < l.Core.halfV then
			if math.abs(v) <= l.Core.corridorHalfV then
				probe(u, v, l.Arrival, "lobby")
			end
		elseif math.abs(u) < l.Ring.halfU and math.abs(v) < l.Ring.halfV then
			if math.abs(v) > l.Stair.halfV then
				probe(u, v, 0, "under")
			end
			probe(u, v, l.Arrival, "hall")
		else
			probe(u, v, 0, "hall")
		end
	end
end
for _, side in { -1, 1 } do
	for _, u in { l.Ring.halfU, l.Stair.landingStartU, l.Stair.landingEndU, l.Stair.footU } do
		local h = if u == l.Ring.halfU then l.Arrival elseif u == l.Stair.footU then 0 else l.Stair.landingH
		for _, v in { -l.Stair.clearHalfV, 0, l.Stair.clearHalfV } do
			probe(side * u, v, h, "hall")
		end
	end
end
for k, d in maxDistances do
	print(k, d, "m maximum nearest-lens distance")
end
print("PASS residence_light", #sources, "general lights", samples, "probes")
