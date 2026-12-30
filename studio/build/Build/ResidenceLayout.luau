--!strict
-- R031 draw_plans.py (hall, hall_section and room reservations), upper GUST
-- U,V in metres. Heights above G in metres except GroundY in world studs.
-- The tower shares the survey and collar grid. The residence core is square
-- to the upper grid, independently of the lower landing.
local Tower = require("./DataCentreLayout")

export type Pier = { u: number, v: number, r: number, name: string }
export type Reserve = { u0: number, v0: number, u1: number, v1: number }
export type Residence = { GroundY: number, Arrival: number, Domestic: Reserve, OriginX: number, OriginY: number }
export type House = {
	CORE: { number },
	CORE_WALL: number,
	LOBBY: { number },
	LOBBY_WALL: number,
	LIFT_PITCH: number,
	LIFT_SIZE: number,
	LIFTS_PER_BANK: number,
	CLEAR_PRIMARY: number,
}

local piers: { Pier } = {}
for _, circle in Tower.circles do
	local u, v, r, name = circle[1], circle[2], circle[3], circle[4]
	assert(
		type(u) == "number" and type(v) == "number" and type(r) == "number" and type(name) == "string",
		"ResidenceLayout: invalid upper tower collar"
	)
	table.insert(piers, table.freeze({ u = u, v = v, r = r, name = name }))
end

local PIERS = table.freeze(piers)

local function reserve(u0: number, v0: number, u1: number, v1: number): Reserve
	return table.freeze({ u0 = u0, v0 = v0, u1 = u1, v1 = v1 })
end

-- Counterclockwise on the drawing starting at the lower left end of the long edge.
local function octagon(halfU: number, halfV: number, cut: number): { { number } }
	local u, v = halfU - cut, halfV - cut
	return table.freeze({
		{ -u, -halfV },
		{ u, -halfV },
		{ halfU, -v },
		{ halfU, v },
		{ u, halfV },
		{ -u, halfV },
		{ -halfU, v },
		{ -halfU, -v },
	})
end

local ART_TOP = 8
local CEILING = 12
local PROJECTION = 2
local HALL_U, HALL_V, HALL_CUT = 24, 18, 8
local PROMENADE = 3.6
-- The gallery chamfer leg is dimensioned to the drawing's four decimal places.
local GALLERY_CUT = 10.1088
local BACK_PANEL = 0.15 -- oak enclosure outside the passenger shafts

-- House plate x runs toward -V and y toward +U. Centre the banks on
-- their doors, which are offset from the lobby rectangle's midpoint.
local function arrivalCore(plan: House, scale: number, residence: Residence)
	local pitch = plan.LIFT_PITCH * scale
	local corridor = (plan.LOBBY[3] - plan.LOBBY[1]) * scale / 2
	local front = corridor + plan.LOBBY_WALL * scale
	local back = ((plan.CORE[3] - plan.CORE[1]) / 2 - plan.CORE_WALL) * scale
	local bank = (front + back) / 2
	local middle = (plan.LIFTS_PER_BANK - 1) / 2
	local centres: { number } = {}
	for i = 0, plan.LIFTS_PER_BANK - 1 do
		table.insert(centres, (i - middle) * pitch)
	end
	return table.freeze({
		originX = residence.OriginX,
		originY = residence.OriginY,
		halfU = 7.75,
		halfV = back + BACK_PANEL,
		baseTop = 0.65,
		corridorHalfV = corridor,
		corridorTop = 7.3,
		portalHalfV = 1.25,
		portalInnerU = 7.3,
		portalTop = 7.1,
		portalLeafInnerU = 7.32,
		portalLeafOuterU = 7.7,
		bankU = table.freeze(centres),
		bankV = table.freeze({ -bank, bank }),
		liftHalfU = plan.LIFT_SIZE * scale / 2,
		liftHalfV = (back - front) / 2,
		stripPitch = 0.25,
		stripBottom = 0.8,
		stripTop = 11.4,
	})
end

local function make(plan: House, metresPerStud: number, residence: Residence)
	local core = arrivalCore(plan, metresPerStud, residence)
	local ring = table.freeze({
		halfU = core.halfU + PROJECTION,
		halfV = core.halfV + PROJECTION,
		bottom = residence.Arrival - 0.3,
		guardTop = residence.Arrival + 1.1,
	})

	return table.freeze({
		GroundY = residence.GroundY,
		DeckheadOffset = Tower.heights.posts[2], -- above the NARAE machine floor
		SlabBottom = -0.9,
		Arrival = residence.Arrival,
		ArtTop = ART_TOP,
		Ceiling = CEILING,
		RoofTop = CEILING + 0.6,
		Plate = Tower.perimeter,
		Outer = Tower.plate,
		Piers = PIERS,
		Hall = octagon(HALL_U, HALL_V, HALL_CUT),
		HallWall = 0.6,
		Gallery = octagon(HALL_U + PROMENADE, HALL_V + PROMENADE, GALLERY_CUT),
		AxisWidth = 6,
		AxisHead = residence.Arrival,
		CourtWidth = 11,
		Core = core,
		Ring = ring,
		-- Positive U distances measured from the tower axis for both stair hands.
		Stair = table.freeze({
			halfV = 2.25,
			clearHalfV = math.max(1.75, plan.CLEAR_PRIMARY * metresPerStud / 2),
			footU = ring.halfU + 7.8,
			landingStartU = 12.83,
			landingEndU = 14.47,
			landingH = 2.15,
			pierStartU = 13,
			pierEndU = 14.3,
			pierTop = 1.65,
			stringDepth = 0.7,
		}),
		Domestic = residence.Domestic,
		DomesticTop = ART_TOP, -- cover the upper car roof at the art termination line
		Pool = reserve(-55, -32.5, -35, -29),
		PoolDepth = 1.25,
		Service = reserve(-11.2, -28, -3, -23.6), -- H01 receiving
		Escape1 = reserve(-36.5, 34, -28.5, Tower.perimeter[5][2]), -- H09
		Escape2 = reserve(-11.2, Tower.perimeter[1][2], -3, -34), -- H10
	})
end

export type Layout = typeof(make({} :: House, 0, {} :: Residence))
return table.freeze({ make = make })
