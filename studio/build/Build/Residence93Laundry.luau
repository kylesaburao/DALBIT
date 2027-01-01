--!strict
-- The east dressing room's south return, in upper GUST metres. Face
-- the open aisle and stop the folding top at the stacked machines.
-- Only build()'s direct children participate in the focused Edit swap.
local N = require("./ResidenceNative")
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local Plan = require("./Residence93Plan")
local Room = require("./Residence93Names").Room
local Home = require("./ResidencePrivatePlan")
local Floor = require("./ResidenceFloorsPlan").top

local EAST, HALF = Plan.rooms.DressingEast, Plan.typical / 2
local DEPTH, HEIGHT = 0.745, 2.435
local LINEN_V, LINEN_WIDTH = 29.782, 2.851
local WALL = EAST.u1 - HALF
local CORNER = WALL - DEPTH
local FOLD_V, FOLD_DEPTH = 27.584, 0.646
local FRONT = FOLD_V + FOLD_DEPTH / 2
local MACHINE = C.machine
local END = CORNER - MACHINE.w
local BOARD = A.board
local WIDTH = 2 * (MACHINE.w + 2 * BOARD) -- two bays, each a machine width between cheeks
local NAME = table.freeze({ dressing = "Dressing", back = "LaundryReturn", washer = "Washer", dryer = "Dryer" })

local function build(parent: Instance)
	local u, v = CORNER - MACHINE.w / 2, FRONT - MACHINE.d / 2
	C.appliance(parent, Room.Primary, u, v, 0, Floor, false)
	C.appliance(parent, Room.Primary, u, v, 0, Floor + MACHINE.h, true)
	C.case(parent, END - WIDTH / 2, FOLD_V, 0, WIDTH, FOLD_DEPTH, Home.counter, C.Stock.Towels)

	-- A fixed walnut end closes the blind corner against the tall towel
	-- bank. Recess the face behind a flush stile on the appliance side.
	local m = N.model(parent, NAME.back)
	local south, north = EAST.v0 + HALF, LINEN_V - LINEN_WIDTH / 2
	N.box(m, "Chase", CORNER + BOARD, south, 0, WALL, north, HEIGHT, N.P.Walnut)
	N.box(m, "Stile", CORNER, south, 0, CORNER + BOARD, FRONT, HEIGHT, N.P.Oak)
	local t = A.at(m, CORNER + BOARD / 2, (FRONT + north) / 2, 90)
	A.face(t, "Return", BOARD / 2, 0, -BOARD / 4, north - FRONT - BOARD, BOARD / 2, BOARD, HEIGHT - BOARD, N.P.Walnut)
end

return table.freeze({
	build = build,
	names = NAME,
	depth = DEPTH,
	height = HEIGHT,
	linenV = LINEN_V,
	linenWidth = LINEN_WIDTH,
	foldV = FOLD_V,
	foldDepth = FOLD_DEPTH,
})
