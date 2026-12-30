--!strict
-- luau studio/build/tests/residence_ensuite.luau
-- Geometry in upper U,V metres, independent of the construction transform.
local Rooms = require("../Build/ResidenceRooms")
local Shell = require("../Build/ResidenceShellPlan")
local Plan = require("../Build/ResidenceEnsuitePlan")
local Floors = require("../Build/ResidenceFloorsPlan")
local glass, tip = Rooms.innerGlass[4], Rooms.sleep[3]
local jamb = Shell.chamber()
local root = math.sqrt(2)
local sum = glass[1] + glass[2] - Rooms.wall * root
local difference = tip[1] - tip[2] - Rooms.wall / root
local function inside(u: number, v: number)
	assert(u > tip[1] + Rooms.wall / 2, "crosses west partition")
	assert(v < Rooms.innerGlass[5][2] - Rooms.wall, "crosses north partition")
	assert(u + v < sum, "crosses GUST return")
	assert(u - v < difference, "crosses bedroom door or wall")
end

-- Outside the sensor width even before checking its stationary depth.
-- Projection along this diagonal is (U+V)/sqrt(2) from the same datum.
local function private(u: number, v: number)
	inside(u, v)
	assert(u + v < jamb.f[1] + jamb.f[2] or u + v > jamb.e[1] + jamb.e[2], "standing position holds door open")
end

-- Thin and deep cladding exercise the same layout against both oblique
-- boundaries. Check the cut itself, including the two corners of its wedge.
local function check(reveal: number)
	local p = Plan.make(reveal)
	local west, north = p.faces[4][1], p.faces[4][2]
	local positive, negative = false, false
	local prev: Plan.Tile? = nil
	for _, t in p.tiles do
		if prev ~= nil and prev.v == t.v then
			assert(prev.slope == 0 and prev.endU < t.u, "overlapping row")
		elseif prev ~= nil then
			assert(prev.slope ~= 0 and prev.v + prev.depth / 2 < t.v - t.depth / 2, "overlapping courses")
		end
		for _, y in { -t.depth / 2, t.depth / 2 } do
			local u = t.endU + y * t.slope
			assert(t.u < u, "missing tile at diagonal")
			inside(t.u, t.v + y)
			inside(u, t.v + y)
		end
		positive = positive or t.slope > 0
		negative = negative or t.slope < 0
		prev = t
	end
	assert(positive and negative and Plan.top > Floors.top, "wet floor does not cover both returns")
	local w, t, s = p.wc, p.vanity, p.shower
	local yaw = math.rad(t.yaw)
	local c, d = math.cos(yaw), math.sin(yaw)
	for _, x in { -t.width / 2, t.width / 2 } do
		for _, y in { 0, t.depth } do
			local u, v = t.u + x * c - y * d, t.v + x * d + y * c
			inside(u, v)
			assert(u > s.u and v > jamb.e[2] + Plan.approach / root, "vanity over glass or door")
		end
	end
	-- Test standing room half an approach from the front of each basin
	-- and the open floor in front of the WC and inside the glass.
	local stance = t.depth + Plan.approach / 2
	for _, x in { -t.width / 4, t.width / 4 } do
		local u, v = t.u + x * c - stance * d, t.v + x * d + stance * c
		private(u, v)
		assert(u > s.u or v < s.v, "basin stance inside shower")
	end
	private(w.u, (w.front + w.endV) / 2)
	private(s.head, (s.v + north) / 2)
	inside(s.u, north)
	inside(s.u, s.v)
	assert(west < s.head and s.head < s.u and p.press.stop < s.v, "blocked shower")
	assert(p.press.stop > p.press.start and p.press.start - w.endV > Rooms.doorMin, "WC approach")
	assert(s.u - (west + p.press.depth) > Rooms.doorMin, "shower approach")
	assert(west < w.u and w.u < w.screenU and w.front < w.endV, "WC beyond return")
	for _, a in { jamb.e, jamb.f } do
		local u, v = a[1] - Plan.approach / root, a[2] + Plan.approach / root
		inside(u, v)
		assert(u > w.screenU and v < p.press.start, "furniture in door approach")
		-- Project each jamb to both ends of the WC. The opaque section
		-- must intercept every extreme ray, including with the door open.
		for _, y in { w.back, w.front } do
			local crossing = y + (a[2] - y) * (w.screenU - w.u) / (a[1] - w.u)
			assert(crossing > w.startV and crossing < w.endV, "WC exposed through open door")
		end
	end
	print(
		string.format(
			"PASS ensuite: %d tiles, %.3f m to press, WC screened, all standing positions clear",
			#p.tiles,
			p.press.start - w.endV
		)
	)
end
check(Floors.joint)
check(Rooms.wall / 12)
