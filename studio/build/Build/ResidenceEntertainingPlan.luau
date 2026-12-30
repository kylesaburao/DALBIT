--!strict
-- Contact schedule for the installed ResidenceSocial furniture. Dimensions
-- in upper GUST metres. Only the applied work lives in Joinery.
local Rooms = require("./ResidenceRooms")
local Social = require("./ResidenceSocialPlan")
local Shell = require("./ResidenceShellPlan")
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

local mount = Social.collection
export type Tide = { u: number, v: number, moon: number, radius: number }
local tides: { Tide } = {}
for i = -1, 1 do
	local v = centreV(R.Q05) + i * mount.pitch
	table.insert(
		tides,
		table.freeze({
			u = R.Q05.u0 + Rooms.wall / 2,
			v = v,
			moon = v + (if i == 0 then -0.99 else i * 0.63),
			radius = if i == 0 then 0.29 else 0.2 + i * 0.045,
		})
	)
end

export type Mark = {
	x: number,
	y: number,
	w: number,
	h: number,
	angle: number,
	depth: number,
	round: boolean,
	ink: string,
}
local BLACK, WHITE, GREEN, RED, GOLD = "Lacquer", "Ceramic", "TealVelvet", "Oxblood", "Brass"
local titles = table.freeze({ "PlumMoon", "PondPavilion", "WhiteCrane", "Apricot", "Songbird", "Lotus", "Sketch" })
local function draw(index: number): { Mark }
	local marks: { Mark } = {}
	local scale = if index <= 3 then 1 elseif index == 7 then 0.21 else 0.44
	local base = if index <= 3 then 0.88 else -scale * 0.68
	local function stroke(x: number, y: number, a: number, b: number, w: number, layer: number, ink: string)
		local dx, dy = a - x, b - y
		local round = dx == 0 and dy == 0
		table.insert(marks, {
			x = (x + a) * scale / 2,
			y = base + (y + b) * scale / 2,
			w = scale * (if round then w else math.sqrt(dx * dx + dy * dy)),
			h = w * scale,
			angle = math.atan2(dy, dx),
			depth = scale * layer,
			round = round,
			ink = ink,
		})
	end
	local function dot(x: number, y: number, r: number, layer: number, ink: string)
		stroke(x, y, x, y, 2 * r, layer, ink)
	end
	local function bloom(x: number, y: number, r: number, ink: string)
		for j = 1, 5 do
			local theta = j * 2 * math.pi / 5 + x
			dot(x + r * math.cos(theta), y + r * math.sin(theta), r * 0.84, 6 + j * 0.1, ink)
		end
		dot(x, y, r * 0.58, 7, GOLD)
	end
	local function sprig()
		stroke(-1.21, 0.08, -0.73, 0.47, 0.119, 1, BLACK)
		stroke(-0.75, 0.46, 0.38, 0.71, 0.067, 2, BLACK)
		stroke(0.37, 0.71, 1.13, 1.17, 0.037, 3, BLACK)
		stroke(-0.62, 0.48, -0.94, 1.1, 0.043, 3, BLACK)
		stroke(0.59, 0.84, 1.17, 0.79, 0.034, 4, BLACK)
		for j, p in
			{
				{ -0.94, 1.1 },
				{ -0.78, 0.78 },
				{ -0.53, 0.52 },
				{ 0.44, 0.74 },
				{ 0.76, 0.955 },
				{ 1.12, 1.16 },
				{
					1.13,
					0.79,
				},
			}
		do
			stroke(p[1], p[2], p[1] - 0.18, p[2] - 0.095, 0.056, 5, GREEN)
			bloom(p[1], p[2], if j % 2 == 0 then 0.057 else 0.081, if j % 3 == 0 then WHITE else RED)
		end
	end
	local function bird()
		for _, s in BOTH do
			stroke(s * 0.051, 0.59, s * 0.07, 0.8, 0.025, 3, BLACK)
			stroke(0.13, 0.8, 0.72, 0.36 + s * 0.048, 0.075, 4 + s * 0.1, BLACK)
		end
		dot(-0.025, 0.88, 0.224, 5, WHITE)
		dot(-0.165, 1.104, 0.152, 6, BLACK)
		stroke(-0.26, 1.1, -0.48, 1.065, 0.055, 7, GOLD)
		dot(-0.218, 1.143, 0.035, 8, WHITE)
		dot(-0.225, 1.146, 0.02, 9, BLACK)
		for i = 0, 3 do
			stroke(
				0.008,
				0.99 - i * 0.053,
				0.38 - i * 0.057,
				0.694 - i * 0.03,
				0.093,
				7 + i,
				if i == 1 then GREEN else BLACK
			)
		end
	end
	local function lotus(x: number, y: number)
		for i = -3, 3 do
			local a = i * 0.395
			local r = 0.46 - 0.032 * math.abs(i)
			local u, v = x + math.sin(a) * r, y + math.cos(a) * r
			stroke(x, y, u, v, 0.114, 6 + i * 0.15, if i % 2 == 0 then RED else WHITE)
			dot(u, v, 0.057, 6.06 + i * 0.15, if i % 2 == 0 then RED else WHITE)
		end
		dot(x, y, 0.097, 7, GOLD)
	end
	local function pavilion()
		for _, s in BOTH do
			stroke(s * 0.1, 0.36, s * 1.26, 0.28, 0.09, 1, GREEN)
			for j = 1, 2 do
				local x = s * (0.14 + j * 0.196)
				stroke(x, 0.35, x, 0.86, 0.062, 2, RED)
				stroke(x, 0.39, x, 0.46, 0.082, 3, GOLD)
			end
			stroke(s * 0.48, 1.245, s * 0.88, 0.908, 0.146, 4, BLACK)
			stroke(s * 0.84, 0.896, s * 1.15, 1.023, 0.077, 5, BLACK)
			stroke(s * 0.84, 0.83, s * 1.16, 0.975, 0.034, 6, GOLD)
			stroke(s * 0.721, 0.86, s * 0.721, 0.68, 0.021, 3, BLACK)
			dot(s * 0.721, 0.657, 0.078, 4, RED)
			dot(s * 0.721, 0.657, 0.049, 5, GOLD)
		end
		stroke(-0.68, 0.313, 0.68, 0.313, 0.112, 3, BLACK)
		stroke(-0.89, 0.855, 0.89, 0.855, 0.125, 6, GREEN)
		stroke(-0.48, 1.064, 0.48, 1.064, 0.39, 3, BLACK)
		stroke(-0.596, 1.262, 0.596, 1.262, 0.057, 7, GOLD)
		for i = -5, 5 do
			stroke(i * 0.082, 1.23, i * 0.142, 0.92, 0.026, 7, "Fin")
			dot(i * 0.15, 0.855, 0.027, 8, GOLD)
		end
		for i = -1, 1 do
			stroke(i * 0.18 - 0.082, 0.46, i * 0.18 - 0.082, 0.79, 0.021, 4, GOLD)
			stroke(i * 0.18 - 0.082, 0.79, i * 0.18 + 0.079, 0.46, 0.023, 5, RED)
		end
	end
	local function crane()
		for _, s in BOTH do
			stroke(s * 0.118, 0.12, s * 0.096, 0.56, 0.024, 1, BLACK)
			stroke(s * 0.118, 0.12, s * 0.118 - 0.115, 0.089, 0.025, 2, BLACK)
		end
		dot(0, 0.645, 0.294, 3, WHITE)
		stroke(-0.13, 0.62, -0.435, 0.939, 0.145, 4, WHITE)
		stroke(-0.434, 0.91, -0.287, 1.244, 0.119, 5, BLACK)
		stroke(-0.292, 1.219, -0.484, 1.364, 0.096, 6, WHITE)
		dot(-0.495, 1.36, 0.102, 7, BLACK)
		dot(-0.495, 1.42, 0.066, 8, RED)
		dot(-0.529, 1.36, 0.018, 9, WHITE)
		stroke(-0.584, 1.36, -0.961, 1.297, 0.039, 8, GOLD)
		for j = 0, 5 do
			stroke(
				-0.085,
				0.83 - j * 0.057,
				0.569 - j * 0.04,
				0.481 - j * 0.061,
				0.089,
				4 + j,
				if j % 2 == 0 then BLACK else WHITE
			)
		end
		lotus(0.94, 0.183)
	end
	if index == 1 then
		sprig()
		bird()
	elseif index == 2 then
		pavilion()
	elseif index == 3 then
		crane()
	elseif index == 4 or index == 7 then
		sprig()
	elseif index == 5 then
		stroke(-1.13, 0.36, 0.89, 0.79, 0.079, 1, BLACK)
		bird()
	else
		stroke(0, 0.09, 0, 0.58, 0.052, 1, GREEN)
		stroke(0, 0.24, -0.61, 0.43, 0.084, 2, GREEN)
		stroke(0, 0.19, 0.58, 0.38, 0.093, 2, GREEN)
		lotus(0, 0.62)
	end
	return marks
end
-- Layers run south from the upholstery towards the seated viewer.
local function television(lining: number)
	local width = 2.56
	local wall = Shell.guestInfill.at - Rooms.wall / 2 - lining
	local plate = wall - 0.018
	local bracket = plate - 0.052
	local back = bracket - 0.042
	local rim = back - 0.014
	return {
		u = Social.guestSofa.u,
		centre = 1.48,
		width = width,
		height = width * 9 / 16,
		bezel = 0.026,
		wall = wall,
		plate = plate,
		bracket = bracket,
		back = back,
		rim = rim,
		front = rim - 0.009,
	}
end

return table.freeze({
	television = television,
	titles = titles,
	draw = draw,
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
	stoneFace = mount.stone + mount.depth / 2,
})
