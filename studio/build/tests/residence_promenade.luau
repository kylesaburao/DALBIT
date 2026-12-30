--!strict
-- luau studio/build/tests/residence_promenade.luau
-- Check the complete rug and case envelopes before instance construction.
local Plan = require("../Plan")
local Doors = require("../../services/ReplicatedStorage/DalbitShared/ResidenceDoor")
local Rooms = require("../Build/ResidenceRooms")
local Shell = require("../Build/ResidenceShellPlan")
local openings = require("../Build/ResidenceDoorsPlan").make()
local Layout = require("../Build/ResidenceLayout")
local Courts = require("../Build/ResidenceCourtsPlan")
local Settings = require("../Build/ResidencePromenadePlan")
local R = Rooms.byId
local scale = Rooms.doorMin / Plan.CLEAR_AISLE
local aisle, primary = Plan.CLEAR_AISLE * scale, Plan.CLEAR_PRIMARY * scale
-- Only horizontal dimensions enter the furniture clearances.
local l = Layout.make(Plan, scale, { GroundY = 0, Arrival = 0, OriginX = 0, OriginY = 0, WestInfill = R.H01 })
local lines = Shell.make()
local groups = Settings.make(l)
type Box = Layout.Reserve
local function box(u: number, v: number, w: number, d: number, yaw: number): Box
	assert(yaw % 90 == 0, "promenade footprint must align to the upper grid")
	if yaw % 180 ~= 0 then
		w, d = d, w
	end
	return { u0 = u - w / 2, v0 = v - d / 2, u1 = u + w / 2, v1 = v + d / 2 }
end
local function gap(a: Box, b: Box): number
	local x = math.max(a.u0 - b.u1, b.u0 - a.u1)
	local y = math.max(a.v0 - b.v1, b.v0 - a.v1)
	return if math.min(x, y) < 0 then math.max(x, y) else math.sqrt(x * x + y * y)
end

local wallGap, doorGap, pierGap, turnGap = math.huge, math.huge, math.huge, math.huge
local function passages(name: string, b: Box, fitted: boolean)
	local u, v = math.min(math.abs(b.u0), math.abs(b.u1)), math.min(math.abs(b.v0), math.abs(b.v1))
	assert(b.u1 <= -l.AxisWidth / 2 or b.u0 >= l.AxisWidth / 2, name .. " studio axis")
	assert(b.v1 <= -l.AxisWidth / 2 or b.v0 >= l.AxisWidth / 2, name .. " arrival axis")
	assert(b.v1 <= R.H08.v0 or b.v0 >= R.H08.v1, name .. " service crossing")
	assert(math.max(b.v1, -b.v0) < R.P08.v1 and math.max(b.u1, -b.u0) < R.P02.u0, name .. " outer walk")
	local hallU, hallV = l.Hall[3][1], l.Hall[5][2]
	if fitted then
		-- Leave the bronze niches free and restrict the new cases to
		-- the straights. The primary ring must pass the exposed fronts.
		if u > hallU then
			assert(math.max(b.v1, -b.v0) < l.Hall[4][2], name)
		else
			assert(v > hallV and u > l.Hall[2][1] / 2 + l.AxisWidth / 4 and math.max(b.u1, -b.u0) < l.Hall[5][1], name)
		end
	elseif u < hallU and v < hallV and u + v < hallU + l.Hall[4][2] then
		-- Keep the chairs under the high lanterns, clear of stairs,
		-- landing guards, the west crossing, trees and all four portrait walls.
		assert(v >= l.Stair.halfV + aisle, name)
		local reserve = l.Ring.halfU + if b.u1 < 0 and b.v1 < 0 then primary else 0
		assert(u >= reserve + aisle, name .. " landing")
		assert(math.max(-b.v0, b.v1) < l.Hall[4][2] - aisle, name .. " picture bay")
	elseif u < hallU and v < hallV then
		local distance = (u + v - hallU - l.Hall[4][2]) / math.sqrt(2)
		assert(distance >= primary, name .. " chamfer")
		turnGap = math.min(turnGap, distance)
	elseif u < hallU then
		assert(v >= hallV + primary, name .. " north/south ring")
	else
		assert(u >= hallU + primary, name .. " east/west ring")
	end
end

local function shell(name: string, b: Box, fitted: boolean)
	for _, set in { lines.h, lines.v } do
		for _, line in set do
			local h = line.axis == "h"
			local lo, hi = if h then b.u0 else b.v0, if h then b.u1 else b.v1
			local edge = if h
				then math.max(b.v0 - line.at, line.at - b.v1)
				else math.max(b.u0 - line.at, line.at - b.u1)
			local distance = edge - Rooms.wall / 2
			for _, span in line.spans do
				if lo < span.hi and hi > span.lo then
					assert(distance >= (if fitted then primary else aisle), `{name} wall at {line.at} gap {distance}`)
					wallGap = math.min(wallGap, distance)
				end
			end
			for _, door in line.doors do
				if lo < door.hi and hi > door.lo then
					assert(edge >= Doors.Depth * scale / 2 and distance >= aisle, name .. " opening")
					doorGap = math.min(doorGap, distance)
				end
			end
		end
	end
	-- The conservative axis-aligned bounds include oblique sensors.
	for _, opening in openings do
		local du, dv = math.abs(opening.du), math.abs(opening.dv)
		local width, depth = opening.width, Doors.Depth * scale
		local sensor = box(opening.u, opening.v, du * width + dv * depth, dv * width + du * depth, 0)
		assert(gap(b, sensor) > 0, name .. " pocket sensor")
	end
	for _, pier in l.Piers do
		local distance = gap(b, box(pier.u, pier.v, 0, 0, 0)) - pier.r
		assert(distance >= Plan.CLEAR_COLUMN * scale, `{name} {pier.name} gap {distance}`)
		pierGap = math.min(pierGap, distance)
	end
end

local footprints: { [string]: Box } = {}
for _, c in Courts.courts do
	footprints[c.name] = box(c.u, c.v, c.width, c.depth, 0)
end
local seats, lights = 0, 0
for _, s in groups do
	local b = box(s.u, s.v, s.width, s.depth, s.yaw)
	passages(s.name, b, s.fitted)
	shell(s.name, b, s.fitted)
	for name, other in footprints do
		assert(gap(b, other) >= aisle, `{s.name} against {name}`)
	end
	footprints[s.name] = b
	local pieces: { Box } = {}
	for _, p in s.pieces do
		local f = box(p.x, p.y, p.width, p.depth, p.yaw)
		assert(math.max(-f.u0, f.u1) <= s.width / 2 and math.max(-f.v0, f.v1) <= s.depth / 2, s.name .. " " .. p.kind)
		for _, other in pieces do
			assert(gap(f, other) > 0, s.name .. " overlaps " .. p.kind)
		end
		table.insert(pieces, f)
		if p.kind == "chair" or p.kind == "bench" or p.kind == "sofa" or p.kind == "occasional" then
			seats += Settings.places[p.kind]
		elseif p.kind == "light" or p.kind == "lamp" or p.kind == "writing" then
			lights += 1
		end
	end
end
print(
	"PASS residence_promenade",
	#openings,
	"openings",
	#groups,
	"groups",
	seats,
	"seats",
	lights,
	"lamps",
	wallGap,
	"wall",
	doorGap,
	"door",
	pierGap,
	"pier",
	turnGap,
	"turn (m)"
)
