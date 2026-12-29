--!strict
-- GUST interior kit. Coordinates in metres from the window centre, +y into the hall.
-- The seating sheet (narae-seating.svg) supplies the furniture centres. The hall
-- plan supplies each bay transform, floor heights, desk reserves and door widths.
local KitRooms = {}

export type Bench = { x: number, y: number, count: number, pitch: number, yaw: number }
export type Point = { x: number, y: number }
export type Cafe = {
	drink: string,
	machine: Point,
	benches: { Bench },
	stools: { Point },
	crescents: { Point },
	tables: { Point },
}

KitRooms.SofaY = 2.99
KitRooms.SofaOffset = 0.41
KitRooms.SeatDepth = 0.66
KitRooms.Seam = 0.02
KitRooms.BarX = 4.83
KitRooms.BarY = 2.38
KitRooms.LibraryX = 4.84
KitRooms.LibraryY = 4.69
KitRooms.LibraryDepth = 1.24
KitRooms.ShelfY = 8.73
KitRooms.MachineWidth = 1.88
KitRooms.MachineDepth = 0.88
KitRooms.CrescentCount = 5
KitRooms.CrescentRadius = 1.12
KitRooms.CrescentPitch = 39 -- degrees between adjacent radial chairs
KitRooms.RoundSeat = 0.32
KitRooms.HangerRadius = 0.09
KitRooms.Mullion = 0.12
KitRooms.Glass = 0.045
KitRooms.Roof = 0.46
KitRooms.Lintel = 2.65
KitRooms.Canopy = 3.15
KitRooms.CanopyInset = 0.26
KitRooms.DeskCount = 4 -- twin consoles along the glazed side
KitRooms.DeskWidth = 3.28
KitRooms.ChairDepth = 0.62
KitRooms.ChairWidth = 0.64
KitRooms.ConsoleOffset = 1.11

local function cafe(drink: string, sofa: number, pitch: number, machineX: number, machineY: number): Cafe
	local bay: Cafe = {
		drink = drink,
		machine = { x = machineX, y = machineY },
		benches = {},
		stools = {},
		crescents = {},
		tables = {},
	}
	for _, side in { -1, 1 } do
		table.insert(bay.benches, {
			x = 0,
			y = KitRooms.SofaY + side * KitRooms.SofaOffset,
			count = sofa,
			pitch = pitch,
			yaw = if side > 0 then 0 else 180,
		})
	end
	return bay
end

local function pair(bay: Cafe, x: number, y: number, offset: number, count: number, pitch: number)
	for _, side in { -1, 1 } do
		table.insert(
			bay.benches,
			{ x = x, y = y + side * offset, count = count, pitch = pitch, yaw = if side > 0 then 180 else 0 }
		)
	end
end

local function lounges(): { Cafe }
	local machineX, machineY = 4.8, 7.12
	local coffee = cafe("커피   COFFEE", 4, 0.68, machineX, machineY)
	local bar = cafe("콜드 브루   COLD BREW", 2, 0.66, machineX, machineY)
	local library = cafe("따뜻한 차   HOT TEA", 3, 0.66, machineX, machineY)
	local north = cafe("코코아   COCOA", 4, 0.68, machineX, machineY)
	local west = cafe("보리차   BARLEY TEA", 2, 0.66, 3.22, machineY)
	local railSeats, stoolPitch = 6, 0.75
	for _, side in { -1, 1 } do
		for index = 1, railSeats do
			local x = side * (KitRooms.BarX + (index - (railSeats + 1) / 2) * stoolPitch)
			table.insert(bar.stools, { x = x, y = 3.15 })
		end
		pair(library, side * KitRooms.LibraryX, KitRooms.LibraryY, 1.16, 4, 0.84)
	end
	table.insert(bar.benches, { x = -KitRooms.BarX, y = 7.67, pitch = 0.67, count = 4, yaw = 180 })
	table.insert(bar.tables, { x = -KitRooms.BarX, y = 6.69 })
	-- The fourth corner is always reserved for the appliance and its queue.
	for _, corner in { { -1, -1 }, { 1, -1 }, { -1, 1 } } do
		local side, row = corner[1], corner[2]
		local x, y = side * 4.75, 5 + row * 2.395
		pair(north, x, y, 0.965, 4, 0.74)
		for _, sign in { -1, 1 } do
			table.insert(north.tables, { x = x + sign * 0.58, y = y })
		end
		local nookX, nookY = side * 3.2, 5 + row * 2.44
		pair(west, nookX, nookY, 0.955, 2, 0.65)
		table.insert(west.tables, { x = nookX, y = nookY })
		table.insert(coffee.crescents, { x = side * 4.79, y = 5 + row * 2.4 })
	end
	return { coffee, bar, library, north, west }
end

KitRooms.Lounges = table.freeze(lounges())

return table.freeze(KitRooms)
