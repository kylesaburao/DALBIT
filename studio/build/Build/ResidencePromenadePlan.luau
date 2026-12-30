--!strict
-- Loose islands and shallow casework in the clear runs of A04 and A05.
-- Upper GUST metres. The local front is +V before turning each setting.
-- The envelope includes the rug, plant spread and projecting soft goods.
local Layout = require("./ResidenceLayout")
local grid = require("./DataCentreLayout").grid
local Rooms = require("./ResidenceRooms")
local R = Rooms.byId
local WEST, EAST = grid.U[1], grid.U[#grid.U]
local BOTH = table.freeze({ -1, 1 })

export type Kind =
	"sofa"
	| "low"
	| "tree"
	| "lamp"
	| "chair"
	| "writing"
	| "record"
	| "bench"
	| "journals"
	| "pottery"
	| "linen"
	| "light"
	| "occasional"
	| "foot"
	| "folios"
	| "water"
export type Piece = { kind: Kind, x: number, y: number, yaw: number, width: number, depth: number }
export type Setting = {
	name: string,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	pieces: { Piece },
	fitted: boolean,
}
local PLACES = table.freeze({ sofa = 2, chair = 1, occasional = 1, bench = 2 })

local function piece(kind: Kind, x: number, y: number, width: number, depth: number, yaw: number?): Piece
	return table.freeze({ kind = kind, x = x, y = y, width = width, depth = depth, yaw = yaw or 0 })
end

local function setting(
	name: string,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	pieces: { Piece }
): Setting
	return table.freeze({
		name = name,
		u = u,
		v = v,
		yaw = yaw,
		width = width,
		depth = depth,
		pieces = table.freeze(pieces),
		fitted = false,
	})
end

local function lounge(name: string, u: number, v: number, yaw: number): Setting
	return setting(name, u, v, yaw, 4.54, 2.74, {
		piece("sofa", 0, -0.63, 2.54, 1.06),
		piece("low", 0, 0.83, 1.84, 0.74),
		piece("lamp", -1.75, -0.63, 0.68, 0.68),
		piece("tree", 1.76, -0.55, 0.84, 0.84),
	})
end

local function conversation(name: string, u: number, v: number, yaw: number): Setting
	return setting(name, u, v, yaw, 4.54, 2.6, {
		piece("occasional", -1.43, 0, 1.24, 1.12, -90),
		piece("occasional", 1.43, 0, 1.24, 1.12, 90),
		piece("water", 0, 0, 0.76, 1.18),
		piece("light", 1.43, -0.94, 0.36, 0.36),
		piece("journals", -1.43, 0.94, 0.62, 0.56),
	})
end

local function work(name: string, u: number, v: number, yaw: number, kind: Kind): Setting
	return setting(name, u, v, yaw, 4.52, 2.64, {
		piece(kind, 0, 0.63, 2.72, 0.96, 180),
		piece("chair", 0, -0.64, 0.88, 0.82),
		piece("tree", -1.82, 0.59, 0.8, 0.8),
		piece("folios", 1.82, 0.04, 1.54, 0.56, 90),
	})
end

local function bench(name: string, u: number, v: number, yaw: number, kind: Kind): Setting
	return setting(name, u, v, yaw, 3.94, 1.7, {
		piece("bench", 0, 0, 2.14, 0.88),
		piece(kind, -1.51, 0, 0.68, 0.68),
		piece("tree", 1.51, 0, 0.74, 0.74),
	})
end

local function reader(name: string, u: number, v: number, yaw: number): Setting
	return setting(name, u, v, yaw, 2.58, 2.74, {
		piece("occasional", 0, -0.59, 1.18, 1.08),
		piece("foot", 0, 0.87, 0.84, 0.58),
		piece("light", 0.94, -0.75, 0.4, 0.4),
		piece("journals", -0.94, -0.2, 0.58, 0.6),
	})
end

-- Keep each cabinet against the outside of the hall, between the axis
-- returns and mitres. Shorter banks stop clear of the bronze reliefs.
local function fitted(name: string, u: number, v: number, yaw: number, width: number, kind: Kind): Setting
	local depth = 0.64
	return table.freeze({
		name = name,
		u = u,
		v = v,
		yaw = yaw,
		width = width,
		depth = depth,
		fitted = true,
		pieces = table.freeze({ piece(kind, 0, 0, width, depth) }),
	})
end

local function hall(groups: { Setting }, l: Layout.Layout)
	-- Behind the west lift, shorten and move out the seat to leave both
	-- the landing and the back of the shaft accessible. The three deeper
	-- rugs stop before the portrait mounts and the planted bays.
	local v = l.Stair.halfV + Rooms.doorMin + 1.57
	local x = grid.U[3]
	table.insert(groups, lounge("ConcertLounge", x, v, 0))
	table.insert(groups, conversation("Intermission", -x, v, 0))
	table.insert(groups, lounge("OpeningLounge", x, -v, 180))
	table.insert(groups, bench("LiftSettle", -l.Stair.footU, -v, 180, "lamp"))

	local a, b = l.Hall[3][1], l.Hall[5][2]
	local side = (l.AxisWidth / 2 + l.Hall[4][2]) / 2
	local endBay = l.Hall[5][1] * 0.8
	-- Shadow joint behind the cases keeps the wall's bands exposed.
	local mount = 0.4
	for _, sign in BOTH do
		local u, yaw = sign * (a + mount), -sign * 90
		local hand = if sign > 0 then "East" else "West"
		table.insert(groups, fitted(hand .. "Press", u, side, yaw, 4.52, "pottery"))
		table.insert(groups, fitted(hand .. "Albums", u, -side, yaw, 4.34, "folios"))
		table.insert(groups, fitted(hand .. "Celadon", sign * endBay, -b - mount, 180, 3.98, "pottery"))
		table.insert(groups, fitted(hand .. "Editions", sign * endBay, b + mount, 0, 4.16, "folios"))
	end
end

local function make(l: Layout.Layout): { Setting }
	-- The diagonal walk follows the chamfer, inside all four rugs.
	-- Keep the southern crossing in H08 and the east-west walk centred
	-- on the main axis. The outer groups stay in the pier shadows.
	local turn, rise = 24.48, 18.26
	local groups = {
		work("GuestLetters", -turn, rise, 180, "writing"),
		lounge("GardenRoom", turn, rise, 0),
		conversation("SpaRest", -turn, -rise, 180),
		work("ListeningRoom", turn, -rise, 0, "record"),

		bench("BootSettle", WEST, 5.95, 180, "journals"),
		bench("GymTowels", WEST, -5.95, 0, "linen"),
		reader("LoggiaPause", EAST + 0.85, -6.04, 0),
		work("GuestAlbums", WEST, 42, 0, "record"),
		reader("SpaReading", WEST - 1.5, -18.5, 180),
		bench("MorningPapers", EAST, 30.35, 180, "journals"),

		work("DrawingTable", -33.2, 5.63, 0, "writing"),
		conversation("SupperClub", 10, -24.6, 180),
		reader("WestWindow", grid.U[2] - 0.6, 42, 0),
		reader("EastWindow", grid.U[3] + 0.6, 42, 0),
		reader("LinenCourt", grid.U[2] - 0.6, -42, 180),
		reader("QuietRoom", grid.U[3] + 0.86, -42, 180),
		reader("Proofs", (R.Q02.u1 + R.P13.u0) / 2, 27, 180),
		reader("Manuscripts", (R.P14.u1 + R.P11.u0) / 2, 27, 0),
	}
	hall(groups, l)
	return table.freeze(groups)
end
return table.freeze({ make = make, places = PLACES })
