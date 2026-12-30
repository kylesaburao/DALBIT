--!strict
-- luau studio/build/tests/residence_courts.luau
-- Pure upper-grid footprints, before the placement transform.
local Courts = require("../Build/ResidenceCourtsPlan")
local Rooms = require("../Build/ResidenceRooms")
local Lines = require("../Build/ResidenceShellPlan").make()
local Tower = require("../Build/DataCentreLayout")
local R = Rooms.byId
-- The pier survey and axial widths are independent of the lift frame.
local layout = require("../Build/ResidenceLayout").make(require("../Plan"), 1, {
	GroundY = 0,
	Arrival = 0,
	OriginX = 0,
	OriginY = 0,
	WestInfill = R.H01,
})
local aisle = Rooms.doorMin
local primary = 2 * aisle
local halfWall = Rooms.wall / 2
local minGap = math.huge

local function approaches(c: Courts.Court)
	local u0, u1 = c.u - c.width / 2, c.u + c.width / 2
	local v0, v1 = c.v - c.depth / 2, c.v + c.depth / 2
	for _, group in { Lines.h, Lines.v } do
		for _, line in group do
			local h = line.axis == "h"
			local lo, hi = if h then u0 else v0, if h then u1 else v1
			local near, far = if h then v0 else u0, if h then v1 else u1
			local gap = math.max(near - line.at, line.at - far) - halfWall
			for _, span in line.spans do
				assert(hi <= span.lo or lo >= span.hi or gap >= aisle, c.name .. " wall clearance")
			end
			for _, door in line.doors do
				assert(hi <= door.lo or lo >= door.hi or gap >= door.hi - door.lo, c.name .. " door approach")
			end
		end
	end
	for _, pier in layout.Piers do
		local u, v, r = pier.u, pier.v, pier.r
		local dx, dy = math.max(u0 - u, 0, u - u1), math.max(v0 - v, 0, v - v1)
		local gap = math.sqrt(dx * dx + dy * dy) - r
		assert(gap >= aisle, c.name .. " pier " .. pier.name)
		minGap = math.min(minGap, gap)
		if math.abs(c.u - u) < layout.CourtWidth / 2 then
			assert(math.abs(c.u - u) + c.width / 2 <= r, c.name .. " projects into a collar bypass")
		end
	end
	-- Keep the service run to dining, the guest and project-room
	-- crossing, both axial walks and the continuous window walk clear.
	assert(v0 >= R.H08.v1 or v1 <= R.H08.v0, c.name .. " service")
	assert(v0 >= R.A06.v1 or v1 <= R.A06.v0, c.name .. " east-west axis")
	assert(u1 <= -layout.AxisWidth / 2 or u0 >= layout.AxisWidth / 2, c.name .. " studio axis")
	assert(math.max(-v0, v1) < R.H09.v1, c.name .. " outer gallery")
	if c.u < 0 then
		assert(v1 <= R.Q03.v1 or v0 >= R.Q03.v1 + primary, c.name .. " guest crossing")
	else
		for _, west in Lines.v[R.S03.u1].doors do
			for _, east in Lines.v[R.S01.u0].doors do
				if west.lo < east.hi and east.lo < west.hi then
					local centre = (west.lo + west.hi) / 2
					assert(v1 <= centre - primary / 2 or v0 >= centre + primary / 2, c.name .. " salon crossing")
				end
			end
		end
		assert(v1 <= R.P11.v0 - aisle or v0 >= R.P11.v0 + aisle, c.name .. " private crossing")
	end
end

local function size(item: Courts.Piece): (number, number)
	if item.yaw % 180 == 0 then
		return item.width, item.depth
	end
	assert(item.yaw % 90 == 0, "non-orthogonal court furniture")
	return item.depth, item.width
end

local seats, benches = 0, 0
for _, c in Courts.courts do
	approaches(c)
	for i, item in c.items do
		local w, d = size(item)
		assert(
			math.abs(item.x) + w / 2 <= c.width / 2 and math.abs(item.y) + d / 2 <= c.depth / 2,
			c.name .. " " .. item.kind
		)
		for j = 1, i - 1 do
			local other = c.items[j]
			local a, b = size(other)
			assert(
				math.abs(other.x - item.x) >= (a + w) / 2 or math.abs(other.y - item.y) >= (b + d) / 2,
				c.name .. " furniture overlap"
			)
		end
		if item.kind == "bench" then
			benches += 1
			assert(c.u == Tower.grid.U[#Tower.grid.U] and c.v * math.cos(math.rad(item.yaw)) > 0, c.name .. " window")
			seats += Courts.places.bench
		elseif item.kind == "armchair" or item.kind == "chair" then
			assert(item.x * item.yaw > 0, c.name .. " chair turned away")
			seats += Courts.places[item.kind]
		elseif item.kind == "settee" then
			seats += Courts.places.settee
		end
	end
end
assert(benches == 2 and #Courts.courts == 6, "brief 92 court schedule")
print("PASS residence_courts", #Courts.courts, "courts", seats, "places", minGap, "m minimum rug to pier")
