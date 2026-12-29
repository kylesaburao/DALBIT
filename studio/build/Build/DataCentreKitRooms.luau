--!strict
-- GUST interior kit. Coordinates in metres from the window centre, +y into the hall.
-- The seating sheet (narae-seating.svg) supplies the furniture centres. The hall
-- plan supplies each bay transform, floor heights, desk reserves and door widths.
local KitRooms = {}

export type Bench = { x: number, y: number, count: number, pitch: number, yaw: number }
export type Point = { x: number, y: number }
export type Cafe = {
	drink: string,
	title: string,
	machine: Point,
	benches: { Bench },
	stools: { Point },
	crescents: { Point },
	tables: { Point },
}

-- Shuttle and dispenser lettering stays readable between local spotlights.
KitRooms.PlateLightInfluence = 0.4
KitRooms.SofaY = 2.99
KitRooms.SofaOffset = 0.41
KitRooms.SeatDepth = 0.66
KitRooms.Seam = 0.02
KitRooms.BarX = 4.83
KitRooms.BarY = 2.38
KitRooms.LibraryX = 4.84
KitRooms.LibraryY = 4.69
KitRooms.LibraryDepth = 1.238
KitRooms.LibraryWidth = 3.902
KitRooms.LibraryRadius = 0.143
KitRooms.LibraryTop = 0.092
KitRooms.BlotterDepth = 1.098
KitRooms.BlotterWidth = 3.742
KitRooms.BlotterRadius = 0.105
KitRooms.BlotterHeight = 0.016
KitRooms.TableRadius = table.freeze({ 0.4, 0.417, 0.4, 0.403, 0.434 })
KitRooms.ShelfY = 8.73
KitRooms.MachineWidth = 1.88
KitRooms.MachineDepth = 0.88
KitRooms.CrescentCount = 5
KitRooms.CrescentRadius = 1.12
KitRooms.CrescentPitch = 39 -- degrees between adjacent radial chairs
KitRooms.RoundSeat = 0.32
-- Upholstery and backboards share one envelope. The oak cap covers both.
KitRooms.BackDepth = KitRooms.SofaOffset - KitRooms.SeatDepth / 2
KitRooms.BackBoard = 0.03
KitRooms.BackTop = 0.88
KitRooms.Cap = 0.04
KitRooms.FlutesPerSeat = 6
KitRooms.FootringRadius = 0.235
KitRooms.FootringSides = 12
KitRooms.PerchRadius = 0.245
KitRooms.PerchFacets = 12
-- The sofa and appliance profiles are sized once and repeated at each seat.
KitRooms.PadRadius = 0.082
KitRooms.PlinthRadius = 0.11
KitRooms.BarWidth = 4.56
KitRooms.BarBaseWidth = 4.32
KitRooms.BarBaseDepth = 0.43
KitRooms.BarStone = 0.02
KitRooms.BarEdge = 0.06
KitRooms.BarRib = 0.018
KitRooms.BarFlutes = 54
KitRooms.Toe = 0.065
KitRooms.ToeLight = 0.016
KitRooms.SeatRail = 0.05
KitRooms.BaseInset = 0.07
KitRooms.BaseDepth = KitRooms.SeatDepth - 0.12
KitRooms.FluteDepth = 0.02
KitRooms.LampBands = 9
KitRooms.CupHandle = 0.037
-- Cafe.blend slat centres and recessed lines above the finished deck.
-- The canopy light pool has a separate datum from the timber underside.
KitRooms.BafflePitch = 0.155
KitRooms.BaffleGap = 0.037
KitRooms.BaffleDrop = 0.107
KitRooms.BaffleCentre = 3.226
KitRooms.BaffleInset = 0.131
KitRooms.SoffitCentre = 3.34
KitRooms.SoffitDepth = 0.147
KitRooms.SoffitBottom = KitRooms.SoffitCentre - KitRooms.SoffitDepth / 2
KitRooms.RailInset = 0.036
KitRooms.RailCentre = 3.227
KitRooms.RailTrim = 0.062
KitRooms.RailDepth = 0.064
KitRooms.RailDrop = 0.099
KitRooms.DiffuserWidth = 0.031
KitRooms.DiffuserCentre = 3.192
KitRooms.DiffuserDrop = 0.025
KitRooms.DiffuserInset = 0.345
KitRooms.FirstGap = 4
KitRooms.GapStep = 7
KitRooms.Station = table.freeze({
	Tray = 0.85,
	Head = 1.49,
	FasciaBottom = 1.94, -- clear of every vessel and its light strip
	Outlet = 0.17,
	Liner = 0.08,
	RearSetback = 0.04, -- the visitor-side legend and vents fit inside the rear edge
	SideLayer = 0.008, -- one frame and one inset on each jamb
	VentLayer = 0.02, -- a vent insert and the blades project toward the queue
	CapHeight = 0.036,
	Radius = 0.078,
	LeverX = -0.59,
	CupX = 0.6,
	LegendRise = 0.1,
	PivotRise = 0.36,
	GripRise = 0.62,
	GripHeight = 0.15,
	GripRadius = 0.044,
	FaceInset = 0.15,
	JadeSize = 0.302,
	ArchSegments = 12,
	CopperSize = 0.334,
	UrnBase = 0.128,
	UrnRim = 0.214,
	UrnCourses = 10, -- stepped flare from foot to shoulder
	LegendWidth = 1.59,
	HeaderHeight = 0.34, -- the two bilingual lines share the upper fascia
	DrinkLine = 0.082,
	CommandLine = 0.056,
	GrateCount = 11,
	HopperBase = 0.078,
	HopperRim = 0.171,
	HopperSteps = 7,
	HopperFins = 22,
	GratePitch = 0.045,
	VentCount = 11,
	VentPitch = 0.036,
	Slats = 15,
})
KitRooms.Mullion = 0.12
KitRooms.Glass = 0.045
KitRooms.Roof = 0.46
KitRooms.Lintel = 2.65
KitRooms.Canopy = 3.15
KitRooms.CanopyInset = 0.26 -- perimeter clearance for the shared lounge light pool
-- Paired floating rafts: local centres, widths and depths from Cafe.blend.
KitRooms.Rafts = table.freeze({
	{ { -4.912, 5, 5.168, 7.856 }, { 4.918, 5, 5.334, 8.605 } },
	{ { -4.83, 3.945, 5.21, 5.822 }, { 4.83, 3.945, 5.21, 5.822 } },
	{ { -4.839, 5, 5.301, 7.324 }, { 4.839, 5, 5.301, 7.324 } },
	{ { -4.751, 5, 5.252, 8.163 }, { 4.751, 5, 5.252, 8.163 } },
	{ { -3.201, 5, 2.043, 8.021 }, { 3.201, 5, 2.043, 8.021 } },
})

KitRooms.DeskCount = 3 -- twin consoles along the glazed side
KitRooms.DeskWidth = 3.28
KitRooms.ChairDepth = 0.62
KitRooms.ChairWidth = 0.64
KitRooms.ConsoleOffset = 1.11
KitRooms.DispatchPitch = 4
KitRooms.DispatchSeat = 0.659
KitRooms.SetteeX = -2.24
KitRooms.SetteeOffset = 2.85
KitRooms.SetteeWidth = 2.396
KitRooms.SetteeDepth = 0.697
KitRooms.SetteeSeats = 3
KitRooms.Faders = 6
KitRooms.PatchRows = 4
KitRooms.PatchColumns = 9
KitRooms.Plants = table.freeze({
	{ { -6.875, 1.35, 0.32 }, { -6.875, 8.65, 0.32 }, { 6.812, 4.967, 0.424 } },
	{ { -6.98, 7.6, 0.32 }, { 6.98, 7.6, 0.32 } },
	{ { 6.698, 1.148, 0.32 } },
	{ { -6.646, 4.982, 0.411 }, { 6.646, 4.982, 0.411 } },
	{ { -3.609, 5, 0.241 }, { 3.609, 5, 0.241 } },
})

local function cafe(title: string, drink: string, sofa: number, pitch: number, machineX: number, machineY: number): Cafe
	local bay: Cafe = {
		drink = drink,
		title = title,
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
	local machineX, machineY = -4.8, 7.12
	local coffee = cafe("남쪽 카페   SOUTH CAFÉ", "커피   COFFEE", 4, 0.68, machineX, machineY)
	local bar = cafe("창가 바   WINDOW BAR", "콜드 브루   COLD BREW", 2, 0.66, machineX, machineY)
	local library = cafe("열람실   READING ROOM", "따뜻한 차   HOT TEA", 3, 0.66, machineX, machineY)
	local north = cafe("북쪽 라운지   NORTH LOUNGE", "코코아   COCOA", 4, 0.68, machineX, machineY)
	local west = cafe("서쪽 다실   WEST TEA ROOM", "보리차   BARLEY TEA", 2, 0.66, -3.22, machineY)
	local railSeats, stoolPitch = 6, 0.75
	for _, side in { -1, 1 } do
		for index = 1, railSeats do
			local x = side * (KitRooms.BarX + (index - (railSeats + 1) / 2) * stoolPitch)
			table.insert(bar.stools, { x = x, y = 3.15 })
		end
		pair(library, side * KitRooms.LibraryX, KitRooms.LibraryY, 1.16, 4, 0.84)
	end
	table.insert(bar.benches, { x = KitRooms.BarX, y = 7.67, pitch = 0.67, count = 4, yaw = 180 })
	table.insert(bar.tables, { x = KitRooms.BarX, y = 6.69 })
	-- The fourth corner is always reserved for the appliance and its queue.
	for _, corner in { { -1, -1 }, { 1, -1 }, { 1, 1 } } do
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

-- Both canopy suspenders and frame pickups share these window-local axes.
KitRooms.CanopyInsetRod = 0.12
function KitRooms.canopyPins(raft: { number }): { Point }
	local pins: { Point } = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			table.insert(pins, {
				x = raft[1] + sx * (raft[3] / 2 - KitRooms.CanopyInsetRod),
				y = raft[2] + sy * (raft[4] / 2 - KitRooms.CanopyInsetRod),
			})
		end
	end
	return pins
end

return table.freeze(KitRooms)
