--!strict
-- luau studio/build/tests/residence_amenities.luau
-- Check the supports and approaches without constructing the residence.
local Plan = require("../Build/ResidenceAmenitiesPlan")
local Utility = require("../Build/ResidenceUtilityPlan")
local Rooms = require("../Build/ResidenceRooms")
local Layout = require("../Build/ResidenceLayout")
local House = require("../Plan")
local Door = require("../../services/ReplicatedStorage/DalbitShared/ResidenceDoor")
local openings = require("../Build/ResidenceDoorsPlan").make()
local R = Rooms.byId
local scale = Rooms.doorMin / House.CLEAR_AISLE
-- Only the pool edges and service reserves are used below.
local layout = Layout.make(House, scale, { GroundY = 0, Arrival = 0, OriginX = 0, OriginY = 0, WestInfill = R.H01 })
local deck = Utility.deck(layout.Pool.u0, layout.Pool.u1)
local half = Rooms.wall / 2

local function check(r: Rooms.Room, u: number, v: number, a: number, b: number)
	local west, east, south, north = u - a, u + a, v - b, v + b
	assert(
		west >= r.u0 + half and east <= r.u1 - half and south >= r.v0 + half and north <= r.v1 - half,
		r.id .. " edges"
	)
	for _, keep in { layout.Service, layout.Escape1, layout.Escape2, layout.Pool } do
		assert(west >= keep.u1 or east <= keep.u0 or south >= keep.v1 or north <= keep.v0, r.id .. " reserve")
	end
	for _, o in openings do
		local du, dv = math.abs(o.du), math.abs(o.dv)
		local x = (o.width * du + Door.Depth * scale * dv) / 2
		local y = (o.width * dv + Door.Depth * scale * du) / 2
		assert(math.abs(o.u - u) >= x + a or math.abs(o.v - v) >= y + b, `{r.id} within door at {o.u}, {o.v}`)
	end
end

local cases = Plan.cabinets(deck.press)
for _, c in cases do
	local a, b = c.width / 2, c.depth / 2
	if c.yaw % 180 ~= 0 then
		a, b = b, a
	end
	check(c.room, c.u, c.v, a, b)
	assert(c.top < c.room.ceiling, c.room.id .. " case height")
end

local p = Plan.daybed
local endOfRunner = p.runnerStart
for _, band in p.bands do
	endOfRunner += band
end
assert(p.runnerStart >= p.padStart and p.padStart > p.seatFront and endOfRunner <= p.padEnd, "runner on foot pad")
-- The installed bath sheet's bound edge faces the seat from this station.
assert(endOfRunner < 0.71 - 0.165, "runner under pool linens")
assert(-p.bolsterV < p.seatBack and p.bolsterEnd < p.cushion, "bolster end support")
local chaises = Plan.chaises(deck)
local t = Plan.tea
for _, c in chaises do
	check(c.room, c.u, c.v, p.tray, p.endV)
	if c.room == R.W01 then
		assert(c.front == -1 and c.v - p.endV > layout.Pool.v1 + Rooms.doorMin, "clear deck")
		assert(math.abs(c.u - deck.press.u) >= deck.press.width / 2 + Rooms.doorMin + p.tray, "linen press aisle")
		for _, x in deck.drums do
			assert(math.abs(c.u - x) > deck.drumRadius + p.tray, "drink service")
		end
	else
		assert(c.front == 1 and math.abs(c.u - t.u) > p.tray + t.radius, "tea service")
	end
end
check(R.W06, t.u, t.v, t.radius, t.radius)
assert(t.potOffset + t.potRadius <= t.radius, "pot support")
assert(t.potOffset ^ 2 + t.cupX ^ 2 > (t.cupRadius + t.potRadius) ^ 2, "cup spacing")
local b = Plan.bench
check(R.W03, b.u, b.v, b.depth / 2, b.width / 2)
for _, x in Plan.lockers do
	local a = Plan.valet
	check(R.W03, x + a.x, a.v, a.reach, a.roll)
end
for _, x in Plan.showerU do
	local wand = Plan.handset
	-- Keep the fittings between the mixer backplate and dispenser shelf.
	assert(wand.riser - wand.grip - wand.head > 0.16 and wand.riser + wand.mount < 0.68 - 0.14, "shower fittings")
	check(R.W04, x + wand.riser / 2, wand.wall + wand.line, wand.riser / 2 + wand.mount, wand.head)
end
local hot = Plan.hot
assert(hot.start + hot.pitch * hot.count <= R.W05.u1 - half, "sauna return")
assert(hot.frame < hot.cap and hot.face + hot.cap < Utility.bucket.v - Utility.bucket.depth / 2, "sauna slats")
local belts = Plan.treads
for _, v in belts.rows do
	check(R.W02, belts.u, v, belts.halfLength, belts.halfWidth)
	assert(belts.u + belts.halfLength <= Utility.beltEdge, "treadmill outside rowing aisle")
end
local couch = Plan.gymSeat
check(R.W02, couch.u, couch.v, couch.width / 2, couch.depth / 2)
print(
	`PASS residence_amenities: {#cases} cabinets, {#chaises} daybeds, wet fittings, gym, {#openings} door sensors and reserves`
)
