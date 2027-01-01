--!strict
-- Shared apartment room extents and the main circulation ring in upper
-- GUST metres. The study rectangles stop at the nominal plate. Finished
-- partitions and door schedules belong to Build/Residence93Plan.
-- The Luau CLI cannot resolve the shared links. Use their source paths on disk.
type ShellApi = typeof(require("./ResidenceRooms"))
type TowerApi = typeof(require("./DataCentreLayout"))
local Shell = require(if script then "./ResidenceRooms" else "../../../build/Build/ResidenceRooms") :: ShellApi
local Tower = require(if script then "./DataCentreLayout" else "../../../build/Build/DataCentreLayout") :: TowerApi
local upperU, upperV = Tower.perimeter[3][1], Tower.perimeter[5][2]
local glass = Shell.innerGlass
local typical = 0.2 -- standard partition thickness
local ceiling, quiet, sauna = Shell.galleryCeiling, 3.45, 2.6
local hoist = Shell.byId.H01
local ringWidth = 4
local ring = {
	{ -35, 24 },
	{ 35, 24 },
	{ 47, 19 },
	{ 48, 9 },
	{ 48, -9 },
	{ 47, -19 },
	{ 35, -24 },
	{ 21, -24 },
	{ 11, -21.5 },
	{ -14, -21.5 },
	{ -17, -23 },
	{ -35, -23 },
}
for _, point in ring do
	table.freeze(point)
end
local westWalk = ring[1][1] + ringWidth / 2
local studioAndSnugWest = -36.5

export type Room = { u0: number, v0: number, u1: number, v1: number, ceiling: number }
local function room(u0: number, v0: number, u1: number, v1: number, top: number?): Room
	return table.freeze({ u0 = u0, v0 = v0, u1 = u1, v1 = v1, ceiling = top or ceiling })
end

local rooms = table.freeze({
	Suite01 = room(-upperU, 6, -48, 16),
	Bath01 = room(-52.8, 6, -48, 11.8),
	Walk01 = room(-51, 11.8, -48, 16),
	Suite02 = room(-upperU, 19, -48, 29),
	Bath02 = room(-52.8, 23.2, -48, 29),
	Walk02 = room(-51, 19, -48, 23.2),
	Fern = room(-upperU, 29, -54, 38.4),
	Suite03 = room(-54, 30.5, -46.6, upperV),
	Writing = room(-46.6, 40.6, -39, upperV),
	Bath03 = room(-54, 30.5, -49.6, 35.8),
	Walk03 = room(-49.6, 30.5, -46.6, 33.1),
	Reading = room(studioAndSnugWest, 34, -28.5, upperV),
	Suite04 = room(-28.3, 34.4, -18.6, upperV),
	Bath04 = room(-23.2, 34.4, -18.6, 39.4),
	Walk04 = room(-21.8, 39.4, -18.6, 42.4),
	StudioA = room(studioAndSnugWest, 27, -18.5, 32),
	Library = room(-18, 27, 18, upperV),
	StudioB = room(18.5, 27, 30, upperV),
	Primary = room(30, 27, upperU, upperV),
	Study = room(30, 27, 37.4, 31.4),
	DressingWest = room(37.4, 27, 42.5, 31.4),
	DressingEast = room(42.5, 27, 47.6, 31.4),
	BathPrimary = room(30, 34, 37.4, upperV),
	Sitting = room(48, 21.5, upperU, 31.5),
	-- The west partition sits between the walk and the room finishes.
	-- Its inside face sets out the vanity, bidet and privacy screen.
	ArrivalWC = room(westWalk + typical, 4, -27, 10),
	Coats = room(-27, 4, -24, 10),
	Laundry = room(-32.8, -13, -24, -4),
	Larder = room(24, 4, 28, 14),
	Prep = room(28, 4, 37, 14),
	DailyWC = room(26, 14, 33, 20),
	Wine = room(24, -10, 29.8, -4),
	PantryLink = room(29.8, -21, 32.2, -4),
	Daily = room(37, 10.2, upperU, 21.5),
	Garden = room(38, -10.2, upperU, 10.2),
	Salon = room(37, -25.5, upperU, -10.2),
	Dining = room(37, -upperV, upperU, -25.5),
	Plant = room(-59.6, -4, -54, 6),
	Gym = room(-59.6, -16.6, -47, -4),
	Change = room(-52, -23.8, -47, -16.6),
	SpaWC = room(-47, -23.8, -41, -16.6),
	Sauna = room(-32.3, -42, -28, -37.6, sauna),
	Bathhouse = room(-upperU, -upperV, -28, -25),
	Karaoke = room(-28, -33, -18.6, -25.4, quiet),
	Cinema = room(-28, -upperV, -18.6, -33, quiet),
	BarWC = room(-16, -31.4, -11.4, -26),
	Listening = room(-3, -upperV, 9.4, -35.2, quiet),
	Vestibule = room(4.6, -35.2, 9.4, -32.5),
	Bar = room(-3, -35.2, 9.4, -24),
	Hoist = room(hoist.u0, hoist.v0, hoist.u1, hoist.v1, hoist.ceiling),
	Pantry = room(29, -32, 37, -26.5),
})

return table.freeze({
	rooms = rooms,
	ring = table.freeze(ring),
	ringWidth = ringWidth,
	faceU = glass[3][1] - Shell.wall,
	faceV = glass[5][2] - Shell.wall,
	typical = typical,
	westWalk = westWalk,
})
