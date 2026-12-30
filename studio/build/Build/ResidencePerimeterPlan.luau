--!strict
-- Fitted gallery furniture, in upper GUST metres. Set out along the inside
-- glass counterclockwise from each face midpoint, as for the shell windows.
-- Each footprint includes pulls, upholstery and the full spread of stems.
local Rooms = require("./ResidenceRooms")
local grid = require("./DataCentreLayout").grid
local R = Rooms.byId
local SOUTH, NORTH, WEST, NW, SW = 1, 5, 7, 6, 8
local GLASS = Rooms.innerGlass
local DEPTH = table.freeze({ reading = 0.78, tea = 0.72, linen = 0.54, console = 0.58, garden = 0.68 })
export type Kind = "reading" | "tea" | "linen" | "console" | "garden"
export type Run = {
	name: string,
	face: number,
	station: number,
	kind: Kind,
	width: number,
	depth: number,
	places: number,
	u: number,
	v: number,
	yaw: number,
}

local runs: { Run } = {}
local function fit(face: number, station: number, name: string, kind: Kind, width: number, places: number?)
	local a, b = GLASS[face], GLASS[face % #GLASS + 1]
	local angle = math.atan2(b[2] - a[2], b[1] - a[1])
	local du, dv = math.cos(angle), math.sin(angle)
	local depth = DEPTH[kind]
	local inset = Rooms.wall + depth / 2
	table.insert(
		runs,
		table.freeze({
			name = name,
			face = face,
			station = station,
			kind = kind,
			width = width,
			depth = depth,
			places = places or 0,
			u = (a[1] + b[1]) / 2 + station * du - inset * dv,
			v = (a[2] + b[2]) / 2 + station * dv + inset * du,
			yaw = math.deg(angle),
		})
	)
end

-- Low pieces face the pictures. The taller arrangements stand in the
-- solid piers between windows, leaving the studio and service axes open.
local east, west = grid.U[#grid.U], grid.U[1]
fit(NORTH, -east, "DaybedQuilts", "linen", 4.1)
fit(NORTH, -37, "OrchidCourt", "garden", 2.65)
fit(NORTH, -32.2, "BathLibrary", "reading", 4.7, 3)
fit(NORTH, -27.5, "LacquerTray", "console", 2.42)
fit(NORTH, -22.8, "PersimmonTea", "tea", 3.56, 2)
fit(NORTH, -18.5, "ReedBed", "garden", 1.8)
fit(NORTH, 18.4, "GuestVessels", "console", 2.2)
fit(NORTH, 23.3, "InkLibrary", "reading", 5.04, 3)
fit(NORTH, 27.8, "MossBed", "garden", 2.7)
fit(NORTH, 37, "WinterConsole", "console", 2.95)
fit(NORTH, -west, "WinterTea", "tea", 3.8, 2)

fit(SOUTH, west, "PoolReading", "reading", 4.94, 3)
fit(SOUTH, -37, "Ceramics", "console", 3.04)
fit(SOUTH, -32.4, "PoolTowels", "linen", 3.92)
fit(SOUTH, -27.5, "Lagoon", "garden", 2.5)
fit(SOUTH, -23, "TideTea", "tea", 3.35, 2)
fit(SOUTH, -18.6, "Riverside", "garden", 2.12)
fit(SOUTH, (R.H10.u0 + R.H10.u1) / 2, "FulcrumLibrary", "reading", 4.84, 3)
fit(SOUTH, (R.H04.u0 + R.H04.u1) / 2, "OrbitPorcelain", "console", 4.18)
fit(SOUTH, 18.76, "PalmBed", "garden", 1.9)
fit(SOUTH, 23.12, "PendulumTea", "tea", 3.44, 2)
fit(SOUTH, 27.5, "BrassVessels", "console", 2.35)
fit(SOUTH, 32.2, "SouthReading", "reading", 4.16, 2)
fit(SOUTH, 36.9, "Bamboo", "garden", 2.85)
fit(SOUTH, east, "SunsetQuilts", "linen", 4.6)

-- The guest suite and gym meet the glass. Fit the two discrete west
-- returns only, then follow both blind chamfers around the winter garden
-- and swimming pool. Keep the tangent ends of the bends open.
fit(WEST, -13.2, "GuestThrows", "linen", 3.12)
fit(WEST, -8.52, "FoothillsReading", "reading", 3.7, 2)
fit(WEST, -4.7, "Fronds", "garden", 1.72)
fit(WEST, 27.2, "SwimmersTea", "tea", 3.6, 2)
fit(WEST, 31.88, "Rushes", "garden", 2.14)
fit(NW, -6, "WinterBranches", "garden", 3.45)
fit(NW, 0, "WinterLibrary", "reading", 5.42, 3)
fit(NW, 5.86, "PorcelainStudy", "console", 4.42)
fit(SW, -5.9, "SpaLinen", "linen", 4.62)
fit(SW, 0, "PoolBranches", "garden", 3.86)
fit(SW, 5.7, "PoolLibrary", "reading", 5.15, 3)

return table.freeze({ runs = table.freeze(runs) })
