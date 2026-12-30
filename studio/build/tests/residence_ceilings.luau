--!strict
-- From the repository root: luau studio/build/tests/residence_ceilings.luau
-- Inspect the actual room schedule without constructing instances.
local Plan = require("../Build/ResidenceCeilingsPlan")
local Rooms = require("../Build/ResidenceRooms")
local Shell = require("../Build/ResidenceShellPlan")
local Tower = require("../Build/DataCentreLayout")
local R, walls = Rooms.byId, Shell.make()

-- Independent horizontal ray test for clipped rooms, including the two
-- east chamfers and the steps in the plant, changing and project spaces.
local function contains(poly: Rooms.Polygon, x: number, y: number): boolean
	local inside = false
	local a = poly[#poly]
	for _, b in poly do
		if (y < a[2]) ~= (y < b[2]) and x < b[1] + (y - b[2]) * (a[1] - b[1]) / (a[2] - b[2]) then
			inside = not inside
		end
		a = b
	end
	return inside
end

local function outsideWalls(panel: Plan.Panel, room: Rooms.Room)
	local half = Rooms.wall / 2
	for u, line in walls.v do
		if u + half > panel.u0 and u - half < panel.u1 then
			for _, span in line.spans do
				assert(span.lo >= panel.v1 or span.hi <= panel.v0, `{room.id} crosses a wall at U={u}`)
			end
		end
	end
	for v, line in walls.h do
		if v + half > panel.v0 and v - half < panel.v1 then
			for _, span in line.spans do
				assert(span.lo >= panel.u1 or span.hi <= panel.u0, `{room.id} crosses a wall at V={v}`)
			end
		end
	end
end

local function clearPiers(panel: Plan.Panel, room: Rooms.Room)
	for _, pier in Tower.circles do
		local u, v, r = pier[1], pier[2], pier[3]
		assert(type(u) == "number" and type(v) == "number" and type(r) == "number", "expected GUST pier")
		local du = u - math.clamp(u, panel.u0, panel.u1)
		local dv = v - math.clamp(v, panel.v0, panel.v1)
		assert(du * du + dv * dv >= r * r, `{room.id} cuts pier {pier[4]}`)
	end
end

local rooms = 0
for _, room in Rooms.list do
	if room.subspace then
		continue
	end
	rooms += 1
	local path = Shell.envelope(room)
	-- Exercise the parametric reveals at a wall half-width as well as
	-- a fine joint. Neither case needs the live finish palette.
	for _, gap in { Rooms.wall / 2, Rooms.wall / 10 } do
		local panels = Plan.fields(room, walls, gap)
		assert(#panels > 0, `{room.id} has no lining`)
		for _, p in panels do
			assert(p.u1 > p.u0 and p.v1 > p.v0, `{room.id} degenerate panel`)
			for _, u in { p.u0, p.u1 } do
				for _, v in { p.v0, p.v1 } do
					assert(contains(path, u, v), `{room.id} outside envelope at {u}, {v}`)
				end
			end
			outsideWalls(p, room)
			clearPiers(p, room)
		end
	end
end

for _, p in Plan.returns() do
	for _, room in Rooms.list do
		if not room.subspace then
			local path = Shell.envelope(room)
			for _, corner in path do
				local u, v = corner[1], corner[2]
				assert(u <= p.u0 or u >= p.u1 or v <= p.v0 or v >= p.v1, `gallery crosses {room.id}`)
			end
		end
	end
end

local c = Plan.coffer
local t = c.table
local yaw = math.rad(t.yaw)
assert(t.length < c.width - 2 * c.rail and t.width < c.depth - 2 * c.rail, "dining table outside coffer")
for _, x in { -c.width / 2, c.width / 2 } do
	for _, y in { -c.depth / 2, c.depth / 2 } do
		local u = t.u + x * math.cos(yaw) - y * math.sin(yaw)
		local v = t.v + x * math.sin(yaw) + y * math.cos(yaw)
		assert(contains(Shell.envelope(R.S02), u, v), "diagonal coffer crosses dining wall")
	end
end
print(`PASS residence ceilings: {rooms} parent rooms, perimeter returns and dining coffer`)
