--!strict
-- luau studio/build/tests/residence_entertaining.luau
-- Installed support interfaces in the table frame and upper GUST metres.
local Plan = require("../Build/ResidenceEntertainingPlan")
local Social = require("../Build/ResidenceSocialPlan")
local Rooms = require("../Build/ResidenceRooms")
local Shell = require("../Build/ResidenceShellPlan")
local doors = require("../Build/ResidenceDoorsPlan").make()

assert(#Social.places == 12, "formal dining capacity")
for _, x in Plan.candles do
	assert(math.abs(x) + Plan.candleRadius <= Social.dining.length / 2, "candle off table")
	for _, place in Social.places do
		local w = if place.head then Social.matDepth else Social.matWidth
		local d = if place.head then Social.matWidth else Social.matDepth
		assert(
			math.abs(x - place.matX) > w / 2 + Plan.candleRadius or math.abs(place.matY) > d / 2 + Plan.candleRadius,
			"candle on place setting"
		)
	end
	-- Saved ResidenceSocial.dining vase footprint.
	assert(math.abs(math.abs(x) - 0.63) > Plan.candleRadius + 0.26 * 0.34, "candle on vase")
end

local function clear(room: Rooms.Room, u: number, v: number, du: number, dv: number)
	assert(
		u - du >= room.u0 and u + du <= room.u1 and v - dv >= room.v0 and v + dv <= room.v1,
		room.id .. " outside room"
	)
	for _, opening in doors do
		local duDoor = math.abs(opening.du) * opening.width / 2 + math.abs(opening.dv) * Rooms.wall / 2
		local dvDoor = math.abs(opening.dv) * opening.width / 2 + math.abs(opening.du) * Rooms.wall / 2
		assert(
			math.abs(u - opening.u) >= duDoor + du or math.abs(v - opening.v) >= dvDoor + dv,
			room.id .. " crosses doorway"
		)
	end
end
for _, c in Plan.cases do
	local alongU = c.yaw % 180 == 0
	clear(c.room, c.u, c.v, (if alongU then c.w else c.d) / 2, (if alongU then c.d else c.w) / 2)
end
for _, drum in Plan.drums do
	clear(drum.room, drum.u, drum.v, drum.radius, drum.radius)
	assert(drum.radius >= Plan.trayRadius, "unsupported salver")
end
for _, u in Plan.vitrines do
	clear(Rooms.byId.Q02, u, Plan.displayV, 1.95 / 2, 0.87 / 2)
end

local wall = Shell.guest(false)
local seat = Social.guestSofa
local tv = Plan.television(0)
assert(Plan.television(tv.bezel).wall == tv.wall - tv.bezel, "wall finish offsets mount")
local half = tv.width / 2 + tv.bezel
local rise = tv.height / 2 + tv.bezel
assert(tv.u == seat.u and tv.front > seat.v + seat.depth / 2, "guest viewing axis")
assert(tv.centre > rise and tv.centre + rise < Rooms.byId.Q01.ceiling, "guest screen height")
assert(tv.wall == wall.at - Rooms.wall / 2 and tv.wall > tv.plate and tv.plate > tv.bracket, "guest bracket")
assert(tv.bracket > tv.back and tv.back > tv.rim and tv.rim > tv.front, "guest display layers")
assert(tv.u - half > wall.spans[1].lo and tv.u + half < wall.spans[1].hi, "guest wall support")
for _, gap in wall.doors do
	assert(tv.u + half <= gap.lo or tv.u - half >= gap.hi, "guest television crosses opening")
end
clear(Rooms.byId.Q01, tv.u, (tv.wall + tv.front) / 2, half, (tv.wall - tv.front) / 2)

local mount = Social.collection
assert(#Plan.tides == 3 and #Plan.titles == 7, "picture schedule")
local total = 0
for i, title in Plan.titles do
	local marks = Plan.draw(i)
	assert(#marks > 0, title)
	local width = if i <= 3 then mount.width elseif i == 7 then 0.71 else 1.26
	local lo = if i <= 3 then mount.base elseif i == 7 then -0.55 / 2 else -1.55 / 2
	local hi = if i <= 3 then mount.top else -lo
	for _, m in marks do
		local c, s = math.abs(math.cos(m.angle)), math.abs(math.sin(m.angle))
		local x, y = (c * m.w + s * m.h) / 2, (s * m.w + c * m.h) / 2
		assert(
			m.w > 0 and m.h > 0 and m.depth > 0 and math.abs(m.x) + x < width / 2 and m.y - y > lo and m.y + y < hi,
			title
		)
	end
	total += #marks
	print(title, #marks)
end
print("PASS residence entertaining", #Social.places, "places", #Plan.tides, "reliefs", total, "inlays")
