--!strict
-- Loose settings in upper GUST metres (brief 92). A rug bounds each
-- arrangement, including its end tables. Even the long side stays within
-- the collar silhouette so both continuous through aisles remain open.
local grid = require("./DataCentreLayout").grid
local EAST, WEST = grid.U[#grid.U], grid.U[1]
local ARRIVAL_V = 19.25
local WINDOW_V = 42
local WIDTH = 4.8

export type Kind =
	"bench"
	| "lamp"
	| "books"
	| "tea"
	| "armchair"
	| "tree"
	| "settee"
	| "luggage"
	| "board"
	| "chair"
	| "drinks"
export type Piece = {
	kind: Kind,
	x: number,
	y: number,
	width: number,
	depth: number,
	yaw: number,
}
export type Court = {
	name: string,
	u: number,
	v: number,
	width: number,
	depth: number,
	items: { Piece },
}

local function piece(kind: Kind, x: number, y: number, width: number, depth: number, yaw: number?): Piece
	return table.freeze({ kind = kind, x = x, y = y, width = width, depth = depth, yaw = yaw or 0 })
end

local function court(name: string, u: number, v: number, depth: number, items: { Piece }): Court
	return table.freeze({ name = name, u = u, v = v, width = WIDTH, depth = depth, items = table.freeze(items) })
end

local function daybench(name: string, side: number): Court
	return court(name, EAST, side * WINDOW_V, 2.1, {
		piece("bench", 0, 0, 3.06, 0.88, if side > 0 then 0 else 180),
		piece("lamp", side * 2, 0, 0.6, 0.62),
		piece("books", -side * 2, 0, 0.6, 0.62),
	})
end

-- Width and depth follow the furniture frame. Opposed chairs look along
-- U so their backs leave the crossings at the ends of each rug open.
local courts = {
	court("Tea", EAST, ARRIVAL_V, 3.4, {
		piece("tea", 0, 0, 1.06, 1.24),
		piece("armchair", -1.43, 0, 1.18, 1.04, -90),
		piece("armchair", 1.43, 0, 1.18, 1.04, 90),
		piece("lamp", -1.43, -1.08, 0.62, 0.62),
		piece("tree", 1.43, 1.1, 0.86, 0.86),
	}),
	court("GuestArrival", WEST, ARRIVAL_V, 3.4, {
		piece("settee", 0, -0.55, 2.44, 1.04),
		piece("lamp", 1.75, -0.55, 0.7, 0.7),
		piece("tree", -1.8, -0.55, 0.88, 0.88),
		piece("luggage", -0.55, 0.99, 1.54, 0.72),
	}),
	court("Baduk", WEST, 28.6, 2.6, {
		piece("board", 0, 0, 1.1, 1.52),
		piece("chair", -1.26, 0, 0.84, 0.78, -90),
		piece("chair", 1.26, 0, 0.84, 0.78, 90),
		piece("books", -2.02, 0, 0.54, 0.6),
		piece("lamp", 2.02, 0, 0.54, 0.6),
	}),
	court("Refreshments", EAST, -21.7, 1.92, {
		piece("drinks", -0.39, 0, 3.28, 0.82),
		piece("tree", 1.82, 0, 0.88, 0.88),
	}),
	daybench("NorthWindow", 1),
	daybench("SouthWindow", -1),
}

return table.freeze({
	courts = table.freeze(courts),
	places = table.freeze({ bench = 3, settee = 2, armchair = 1, chair = 1 }),
})
