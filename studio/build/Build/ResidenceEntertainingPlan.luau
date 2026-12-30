--!strict
-- Contact schedule for the installed ResidenceSocial furniture. Dimensions
-- in upper GUST metres. Only the applied work lives in Joinery.
local Rooms = require("./ResidenceRooms")
local Social = require("./ResidenceSocialPlan")
local R = Rooms.byId
local BOTH = table.freeze({ -1, 1 })
local counter, diningTop = 0.92, 0.76

local function centreV(r: Rooms.Room): number
	return (r.v0 + r.v1) / 2
end

export type Case = { room: Rooms.Room, u: number, v: number, yaw: number, w: number, d: number, top: number }
local cases: { Case } = {}
local function cabinet(room: Rooms.Room, u: number, v: number, yaw: number, w: number, d: number, top: number)
	table.insert(cases, table.freeze({ room = room, u = u, v = v, yaw = yaw, w = w, d = d, top = top }))
end
local sideboardV = R.S01.v1 - 0.54
local washU, washV = R.S06.u1 - 0.65, centreV(R.S06)
local pantryU, pantryV = R.S07.u1 - 2.9, R.S07.v1 - 0.56
cabinet(R.A07B, (R.A07B.u0 + R.A07B.u1) / 2, R.A07B.v0 + Rooms.wall / 2 + 0.35, 0, 2.54, 0.7, 2.35)
cabinet(R.S01, Social.salon.u, sideboardV, 180, 5.6, 0.8, counter)
cabinet(R.S02, R.S02.u0 + 0.55, Social.dining.v - 2, -90, 4.4, 0.78, counter)
cabinet(R.S03, Social.bar.u, Social.bar.v, 90, Social.bar.length - 0.24, 0.65, 1)
cabinet(R.S05, Social.island.u, Social.island.v, 0, 3.8, 1.25, counter)
cabinet(R.S06, washU, washV, 90, 6.8, 0.86, counter)
cabinet(R.S06, R.S06.u0 + 0.57, washV, -90, 6.7, 0.74, 2.33)
cabinet(R.S07, R.S07.u0 + 0.58, centreV(R.S07), -90, 6.87, 0.72, 2.35)
cabinet(R.S07, pantryU, pantryV, 180, 2.82, 0.76, counter)
cabinet(R.Q01, R.Q01.u0 + 8.57, R.Q01.v0 + 2.5, -90, 4.05, 0.65, 2.55)
cabinet(R.Q02, Social.studio.u, R.Q02.v1 - 0.63, 180, 7.8, 0.84, 2.53)
for _, side in BOTH do
	local y = centreV(R.Q03) + side * 3.77
	cabinet(R.Q03, R.Q03.u0 + 0.7, y, -90, 5.83, 0.9, 2.49)
end
cabinet(R.Q05, R.Q05.u1 - 0.37, R.Q05.v0 + 2.38, 90, 2.6, 0.41, 1.12)

export type Drum = { room: Rooms.Room, u: number, v: number, radius: number }
local drums: { Drum } = {}
local function drum(room: Rooms.Room, u: number, v: number, radius: number)
	table.insert(drums, table.freeze({ room = room, u = u, v = v, radius = radius }))
end
for _, side in BOTH do
	drum(R.A06, R.A06.u1 - 6, centreV(R.A06) + side * 4.95, 0.47)
end
drum(R.S01, Social.salon.u + 6.14, Social.salon.v, 0.53)
drum(R.S03, Social.lounge.u, Social.lounge.v, 0.65)
drum(R.Q01, R.Q01.u0 + 2.74, R.Q01.v0 + 2.98, 0.47)
drum(R.Q04, R.Q04.u0 + 4.95, R.Q04.v0 + 2.27, 0.45)
drum(R.Q04, R.Q04.u0 + 9.65, R.Q04.v0 + 7.58, 0.45)

-- The end chargers define the length of the free channel. Two vases
-- divide it into three islands for candlesticks.
local candles: { number } = { 0 }
for _, place in Social.places do
	if place.head then
		table.insert(candles, (place.matX - math.sign(place.matX) * Social.matDepth / 2) * 0.7)
	end
end

-- Each ridge aligns with one standing bronze or slate bar. Two ribbons
-- divide its exposed face, with a moon in the clear sky above the trough.
export type Ridge = { v: number, crest: number, swell: number, current: number }
export type Tide = { u: number, v: number, moon: number, radius: number, ridges: { Ridge } }
local tides: { Tide } = {}
local west = R.Q05.u0 + Rooms.wall / 2
for i = -1, 1 do
	local v = centreV(R.Q05) + i * 4.14
	local ridges: { Ridge } = {}
	for j = -6, 6 do
		local crest = 1.69 + 0.55 * math.cos(j * 0.52 + i * 1.8)
		local base = 0.9
		table.insert(
			ridges,
			table.freeze({
				v = v + j * 0.21,
				crest = crest,
				swell = base + (crest - base) * 0.79,
				current = base + (crest - base) * 0.36,
			})
		)
	end
	table.insert(
		tides,
		table.freeze({
			u = west,
			v = v,
			moon = v + (if i == 0 then -0.99 else i * 0.63),
			radius = if i == 0 then 0.29 else 0.2 + i * 0.045,
			ridges = table.freeze(ridges),
		})
	)
end

return table.freeze({
	counter = counter,
	diningTop = diningTop,
	drumTop = 0.45,
	trayRadius = 0.37,
	moonHeight = 2.48,
	halo = 0.034,
	drums = table.freeze(drums),
	cases = table.freeze(cases),
	candles = table.freeze(candles),
	candleRadius = 0.097,
	sideboardV = sideboardV,
	washU = washU,
	washV = washV,
	pantryU = pantryU,
	pantryV = pantryV,
	vitrines = table.freeze({ R.Q02.u0 + 1.74, R.Q02.u0 + 7.75, R.Q02.u1 - 2.05 }),
	displayV = R.Q02.v0 + 2.82,
	tides = table.freeze(tides),
	waveFace = 0.15 + 0.088 / 2,
	stoneFace = 0.09 + 0.032 / 2,
})
