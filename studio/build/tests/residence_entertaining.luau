--!strict
-- luau studio/build/tests/residence_entertaining.luau
-- Installed support interfaces in the table frame and upper GUST metres.
local Plan = require("../Build/ResidenceEntertainingPlan")
local Social = require("../Build/ResidenceSocialPlan")
local Rooms = require("../Build/ResidenceRooms")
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

-- The R031 collection is a triptych with thirteen uprights per relief.
assert(#Plan.tides == 3 and Plan.waveFace > Plan.stoneFace, "collection depth and coverage")
local collection = Rooms.byId.Q05
for i, t in Plan.tides do
	assert(#t.ridges == 13 and t.v > collection.v0 and t.v < collection.v1, "missing Tide bars")
	local halo = t.radius + Plan.halo
	assert(math.abs(t.moon - t.v) + halo <= 2.9 / 2 and Plan.moonHeight + halo < 2.86, "moon outside stone")
	for _, r in t.ridges do
		assert(
			math.abs(r.v - t.v) + 0.165 / 2 < 2.9 / 2 and r.current > 0.9 and r.current < r.swell and r.swell < r.crest,
			"detached current"
		)
		if math.abs(t.moon - r.v) < halo + 0.165 / 2 then
			assert(r.crest < Plan.moonHeight - halo, "moon touches wave")
		end
	end
	if i > 1 then
		local previous = Plan.tides[i - 1]
		assert(
			t.v - previous.v > 3.05 and t.moon - t.v ~= previous.moon - previous.v,
			"duplicate or overlapping relief"
		)
	end
end
print(
	"PASS residence entertaining",
	#Social.places,
	"places",
	#Plan.tides,
	"reliefs",
	#Plan.cases,
	"cases",
	#Plan.drums,
	"tea tables"
)
