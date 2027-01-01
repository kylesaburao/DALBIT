--!strict
-- Reflected ceiling. The upper apertures and existing pool void own the
-- roof bays. Sealed acoustic and sauna rafts carry a lower finished datum.
-- General lighting is independent of the task and furniture circuits.
local Rooms = require("./ResidenceRooms")
local Layout = require("./ResidenceLayout")
local Floors = require("./ResidenceFloorsPlan")
local Plan = require("./Residence93Plan")
local Structure = require("./Residence93StructurePlan")
local Ground = require("./Residence93FinishesPlan")
local Cut = require("./Residence93FinishesCut")
local C = require("./Residence93Names").Room

local rect, box = Floors.rect, Cut.rect
local R = Plan.rooms
local STANDARD = Rooms.galleryCeiling
local STOCK = table.freeze({
	cream = "SilkPanel",
	oak = "OakLining",
	dark = "Absorber",
	wet = "StonePanel",
	smoke = "SmokedOak",
	back = "Backing",
	roof = "SaunaRoof",
	channel = "ShadowChannel",
	casing = "OakCasing",
})
local UPPER = Structure.cuts
local POOL = Rooms.byId.W01
-- The lower roof owns the shared sauna / cinema edge.
local DROP = table.freeze({ R.Sauna, R.Cinema, R.Karaoke, R.Listening, R.Hoist })
local PITCH = 3.6 -- removable ceiling panel
local RADIUS = 0.16 -- recessed opal
type Path = Cut.Path
type Rect = Layout.Reserve
type Station = { number }
export type Panel = { part: Cut.Part, stock: string, bottom: number, top: number }
export type Light = { u: number, v: number, top: number, width: number, yaw: number, room: string }
export type Schedule = { panels: { Panel }, lights: { Light } }

-- Coordinates in clear lanes between piers, speaker cones, screen tracks
-- and pendant cords. A length and yaw denote a shielded linear cove.
local STUDY_COVES: { Station } = table.freeze({
	table.freeze({ 0, Structure.desk.v - Structure.desk.row, 6 }),
	table.freeze({ 0, Structure.desk.v + Structure.desk.row, 5 }),
})
local BAYS: { [string]: { Station } } = table.freeze({
	[C.Suite01] = { { -59, 9 }, { -55, 13.8 }, { -49.5, 14 }, { -60.5, 11, 6, 90 } },
	[C.Suite02] = { { -59, 26 }, { -55, 21 }, { -49.5, 21 }, { -60.5, 24, 6, 90 }, { -57, 32, 4 }, { -55.8, 38 } },
	[C.Suite03] = { { -52, 37 }, { -49, 42 }, { -43, 43 }, { -49, 39, 4, 90 }, { -48, 31.8 } },
	[C.Suite04] = { { -25.8, 37 }, { -26.8, 42 }, { -20.2, 40.8 }, { -23.5, 43.6, 6 } },
	[C.Suite01Bath] = { { -50.3, 10.5 }, { -51.3, 7.7 }, { -49, 7.7 } },
	[C.Suite02Bath] = { { -50.3, 24.5 }, { -51.3, 27.5 }, { -49, 27.5 } },
	[C.Suite03Bath] = { { -52, 35 }, { -52.8, 32 }, { -50.6, 32 } },
	[C.Suite04Bath] = { { -21, 38.4 }, { -22, 35.7 }, { -19.7, 35.7 } },
	[C.Snug] = { { -33, 36.5 }, { -31, 41.5 }, { -32.5, 44, 5 } },
	[C.Lounge] = {
		{ -58, 17.5 },
		{ -51, 17.5 },
		{ -45, 18 },
		{ -41, 21 },
		{ -45, 25 },
		{ -41, 30 },
		{ -51, 29.75, 4 },
		{ -45.5, 36 },
		{ -37.8, 44 },
		{ -33, 33, 5 },
		{ -26, 33, 5 },
		{ -20.5, 33 },
		{ -38.5, 35 },
		{ -39, 40 },
		{ -38.5, 12 },
		{ -46, 11 },
		{ -44, 6 },
		{ -42, 26, 6 },
	},
	[C.StudioA] = { { -33, 29.5 }, { -27, 29.5, 5 }, { -21, 29.5 } },
	[C.StudioB] = { { 21, 30 }, { 26.5, 30 }, { 22, 36 }, { 27, 36 }, { 23.5, 42, 7 }, { 24, 45 } },
	[C.Library] = {
		{ -15.5, 30 },
		{ -17.5, 36 },
		{ 17.5, 36 },
		{ -12, 42 },
		{ -16, 44 },
		{ -11, 32 },
		{ -6, 30 },
		{ 0, 30 },
		{ 6, 30 },
		{ 11, 32 },
		{ 16, 30 },
		{ 16, 43 },
		{ 11.7, 41 },
		STUDY_COVES[1],
		STUDY_COVES[2],
		{ -6, 38.5 },
		{ 0, 38.5 },
		{ 6, 38.5 },
		{ -6, 41.7 },
		{ 0, 41.7 },
		{ 6, 41.7 },
		{ 0, 46, 9 },
	},
	[C.Primary] = {
		{ 33.6, 29.3, 4 },
		{ 40, 29.2 },
		{ 45, 29.2 },
		{ 50.5, 23.5 },
		{ 50.5, 28 },
		{ 54.8, 26, 5, 90 },
		{ 55, 29.2 },
		{ 59, 25 },
		{ 60, 30 },
		{ 34, 32.7 },
		{ 39, 33 },
		{ 46, 34 },
		{ 51, 34 },
		{ 56, 37 },
		{ 60, 35 },
		{ 38.5, 39 },
		{ 45, 40 },
		{ 42, 44, 8 },
		{ 50, 42 },
		{ 54, 40, 3, -45 },
	},
	[C.PrimaryBath] = { { 33.5, 35.5, 4 }, { 32.4, 39 }, { 36, 39 }, { 32, 43 }, { 36, 43 } },
	[C.WC1] = { { -29.6, 5.5 }, { -31.1, 8.6 } },
	[C.WC2] = { { 30, 15.8 }, { 27.8, 19 } },
	[C.WC3] = { { -13.8, -29.7 }, { -12.8, -27 } },
	[C.WC4] = { { -42.4, -19 }, { -45.6, -18.3 }, { -45.2, -22 } },
	[C.Arrival] = { { -25.5, 5.5 }, { -25.5, 8.7 }, { -29, 13.7, 5 }, { -28, -16.3, 6 } },
	[C.Laundry] = { { -30, -8, 5, 90 }, { -26, -8.5, 5, 90 } },
	[C.Prep] = { { 25.7, 8 }, { 24, 12.5 }, { 32, 8.5, 5, 90 }, { 35, 11.5 }, { 35, 6 } },
	[C.Wine] = { { 26.8, -7, 3, 90 } },
	[C.Pantry] = { { 31, -8 }, { 31, -14 }, { 31, -19 }, { 22, -27.8 }, { 27, -27.8 }, { 31, -29 }, { 35, -30 } },
	[C.MorningBooth] = { { 22, 17, 5 } },
	[C.Tasting] = { { 26, -14 }, { 24, -18.5, 6 } },
	[C.Kitchen] = { { 35, 16 }, { 38, 15.4 }, { 38.8, 19.7 }, { 44, 19 }, { 45.5, 13 }, { 39, 11.6 } },
	[C.Everyday] = { { 52, 13 }, { 57, 13 }, { 52, 18 }, { 57, 18 }, { 60, 16, 7, 90 } },
	[C.Garden] = {
		{ 40, 5.5 },
		{ 45, 5.5 },
		{ 40, -5.5 },
		{ 45, -5.5 },
		{ 53, 4 },
		{ 53, -4 },
		{ 58.5, 5 },
		{ 58.5, 0 },
		{ 58.5, -5 },
		{ 51, 8.4, 13 },
		{ 51, -8.4, 13 },
		{ 61, 0, 14, 90 },
	},
	[C.Salon] = {
		{ 35, -7 },
		{ 36, -12.5 },
		{ 36, -18 },
		{ 40, -17 },
		{ 44, -18 },
		{ 45.5, -12 },
		{ 53, -13 },
		{ 58, -13 },
		{ 53, -19 },
		{ 58, -19 },
		{ 55, -23, 8 },
	},
	[C.Dining] = {
		{ 40, -29 },
		{ 46, -29 },
		{ 52, -28 },
		{ 58, -28 },
		{ 60, -32 },
		{ 46, -34 },
		{ 56, -35 },
		{ 40, -41 },
		{ 46, -41 },
		{ 51, -42 },
		{ 43, -45.5, 8 },
		{ 55, -39, 5, 45 },
	},
	[C.Piano] = { { 13, -28 }, { 18, -26 }, { 18, -31 } },
	[C.Wagashi] = {
		{ 12, -32 },
		{ 20, -35 },
		{ 25, -34 },
		{ 31, -34 },
		{ 35, -34 },
		{ 14, -41 },
		{ 20, -41 },
		{
			25,
			-41,
		},
		{
			19,
			-45.5,
			12,
		},
	},
	[C.Alcove] = { { 28, -37 }, { 34, -37 }, { 31, -44 } },
	[C.Bar] = {
		{ -0.5, -25.5 },
		{ 4.5, -25.5 },
		{ 7.3, -25.5 },
		{ -1, -29 },
		{ 4, -29 },
		{ 7.5, -29 },
		{ 1, -31.8, 6 },
		{
			7,
			-33.8,
		},
	},
	[C.Listening] = { { -1.7, -39 }, { 2.4, -39 }, { 6, -36.5 }, { 7.5, -42.8 }, { 1.7, -43.7, 6 }, { 2, -46 } },
	[C.Cinema] = { { -26, -36.5 }, { -21, -36.5 }, { -26, -41.8 }, { -21, -41.8 }, { -19.4, -38, 7, 90 } },
	[C.Karaoke] = { { -25, -27.3 }, { -25, -31.3 }, { -20.3, -29 }, { -27.2, -28.5, 4, 90 } },
	[C.Records] = {
		{ -17.3, -29 },
		{ -6.7, -30.5 },
		{ -11, -33 },
		{ -8, -38 },
		{ -15, -41 },
		{ -7, -42 },
		{
			-11,
			-45.5,
			11,
		},
	},
	[C.West] = {
		{ -51, 0 },
		{ -45, 0 },
		{ -39, 0 },
		{ -32, 0 },
		{ -26, 0 },
		{ -35, -7 },
		{ -35, -14 },
		{ -35, -20 },
		{
			-35,
			7,
		},
		{
			-35,
			14,
		},
		{
			-35,
			20,
		},
	},
	[C.Plant] = { { -57.5, 0 }, { -57.5, 4.6 }, { -61, 1 } },
	[C.Gym] = { { -58, -7 }, { -52, -7 }, { -58, -13 }, { -52, -13 }, { -61, -11, 10, 90 }, { -56, -17.5, 5 } },
	[C.Changing] = { { -51, -18 }, { -48.5, -18 }, { -49.5, -22 } },
	[C.Sauna] = { { -30.4, -38.5, 2.4 }, { -30.4, -41, 2.4 } },
	[C.Spa] = {
		{ -44, -7 },
		{ -39, -8 },
		{ -45, -13 },
		{ -39, -13 },
		{ -39, -20 },
		{ -56, -21 },
		{ -61, -24 },
		{ -57, -26, 3 },
		{ -51, -25.5, 6 },
		{ -43, -25.5, 6 },
		{ -35, -25.5, 5 },
		{ -29.5, -28 },
		{ -58, -31 },
		{ -59, -35 },
		{ -53, -41 },
		{ -52, -32.4, 7 },
		{ -43, -32.4, 6 },
		{ -35, -32.4, 6 },
		{ -53, -37 },
		{ -47, -37 },
		{ -38, -37 },
		{ -34, -37 },
		{ -30, -35 },
		{ -48, -42 },
		{ -41, -42 },
		{ -35, -41 },
		{ -36, -44, 12 },
	},
	[C.Gallery] = {
		{ -32, 24 },
		{ -24, 24 },
		{ -16, 24 },
		{ -8, 24 },
		{ 0, 24 },
		{ 8, 24 },
		{ 16, 24 },
		{ 24, 24 },
		{ 32, 24 },
		{ -11, 20, 7 },
		{ 11, 20, 7 },
		{ 0, 20 },
		{ 39, 22.3 },
		{ 45, 24 },
		{ 46.5, 19.3 },
		{ 48, 12 },
		{ 48, 6 },
		{ 48, 0 },
		{ 48, -6 },
		{ 48, -12 },
		{ 47, -19 },
		{ 28, 0 },
		{ 35, 0 },
		{ 41, 0 },
		{ 54, 0 },
		{ 42, -21 },
		{ 36, -23.5 },
		{ 30, -24 },
		{ 23, -24 },
		{ 16, -22.7 },
		{ 8, -21.5 },
		{ 0, -21.5 },
		{ -8, -21.5 },
		{ -15, -22 },
		{ -22, -23 },
		{ -29, -23 },
		{ -34, -23 },
		{ -16, -18.7 },
		{ 16, -18.7 },
		{ -21, 16 },
		{ -21, -16 },
		{ -6.8, -32.5 },
		{ -17, -35 },
		{ -18.05, -35.7 },
		{ -18.05, -28.1 },
	},
})

local function contains(poly: Path, u: number, v: number): boolean
	for i, a in poly do
		local b = poly[i % #poly + 1]
		if (b[1] - a[1]) * (v - a[2]) < (b[2] - a[2]) * (u - a[1]) then
			return false
		end
	end
	return true
end

-- The sauna plan stops on the front and rear wall axes. Support the
-- outer half of each wall too, up to the face beside the landing.
local function dropSpan(r: Rect): Rect
	if r == R.Sauna then
		local half = Plan.typical / 2
		return rect(r.u0, r.v0 - half, r.u1, r.v1 + half)
	end
	return Ground.extend(r)
end

local function height(u: number, v: number, lining: number): number
	for _, r in DROP do
		local b = dropSpan(r)
		if u >= b.u0 and u <= b.u1 and v >= b.v0 and v <= b.v1 then
			return r.ceiling
		end
	end
	for _, cut in UPPER do
		if u >= cut[1] and u <= cut[3] and v >= cut[2] and v <= cut[4] then
			return Structure.roof - lining
		end
	end
	return (if contains(POOL.poly, u, v) then POOL.ceiling else STANDARD) - lining
end

local function panels(l: Layout.Layout, lining: number, gap: number): { Panel }
	local out: { Panel } = {}
	local masks = { Cut.mask(l.Hall) }
	for _, pier in l.Piers do
		table.insert(masks, Cut.mask(Ground.socket(pier, pier.r)))
	end
	local function create(region: Path, stock: string, bottom: number, top: number)
		local trim = Cut.claim(masks, Ground.outline, region)
		local r = Cut.bounds(region)
		local cols, rows = math.ceil((r.u1 - r.u0) / PITCH), math.ceil((r.v1 - r.v0) / PITCH)
		local w, d = (r.u1 - r.u0) / cols, (r.v1 - r.v0) / rows
		local joint = (bottom + top) / 2
		local function lay(tile: Rect, finish: string, low: number, high: number)
			local yaw = if tile.u1 - tile.u0 > tile.v1 - tile.v0 then 0 else 90
			for _, path in trim(box(tile)) do
				for _, part in Cut.parts(path, yaw) do
					table.insert(out, { part = part, stock = finish, bottom = low, top = high })
				end
			end
		end
		-- The upper leaf bridges recessed joints. The removable faces stop
		-- at the original finished soffit, even inside the three roof cuts.
		local function cassette(tile: Rect)
			local silk = stock == STOCK.cream
			local reveal = if silk then STOCK.casing else STOCK.channel
			lay(tile, reveal, joint, top)
			local edge = if silk then lining else gap
			local inner = Floors.inside(tile, edge)
			if silk or stock == STOCK.wet then
				lay(inner, stock, bottom, joint)
				return
			end
			-- Paired bookmatched leaves over timber bays, deeper fins in the
			-- soundproof rooms. The shadow channel continues behind each slot.
			local n = if stock == STOCK.dark then 4 else 2
			local pitch = (inner.u1 - inner.u0 + gap) / n
			for i = 1, n do
				local start = inner.u0 + (i - 1) * pitch
				lay(rect(start, inner.v0, start + pitch - gap, inner.v1), stock, bottom, joint)
			end
		end
		for u = 1, cols do
			for v = 1, rows do
				local size = rect(r.u0 + (u - 1) * w, r.v0 + (v - 1) * d, r.u0 + u * w, r.v0 + v * d)
				cassette(Floors.inside(size, gap / 2))
			end
		end
	end
	for _, r in DROP do
		local span = dropSpan(r)
		local stock = if r == R.Sauna then STOCK.smoke elseif r == R.Hoist then STOCK.wet else STOCK.dark
		table.insert(out, {
			part = Cut.parts(box(span), 0)[1],
			stock = if r == R.Sauna then STOCK.roof else STOCK.back,
			bottom = r.ceiling + lining,
			top = r.ceiling + Rooms.wall,
		})
		create(box(span), stock, r.ceiling, r.ceiling + lining)
	end
	local function aperture(r: { number }, stock: string)
		create(box(rect(r[1], r[2], r[3], r[4])), stock, Structure.roof - lining, Structure.roof)
	end
	aperture(UPPER.library, STOCK.oak)
	aperture(UPPER.garden, STOCK.cream)
	aperture(UPPER.retreat, STOCK.oak)
	create(POOL.poly, STOCK.wet, POOL.ceiling - lining, POOL.ceiling)
	local function bay(r: Rect, stock: string)
		create(box(Ground.extend(r)), stock, STANDARD - lining, STANDARD)
	end
	for _, r in
		{
			R.BathPrimary,
			R.Bath01,
			R.Bath02,
			R.Bath03,
			R.Bath04,
			R.Change,
			R.SpaWC,
			R.ArrivalWC,
			R.DailyWC,
			R.BarWC,
			R.Pantry,
			R.Prep,
			R.Wine,
			R.Laundry,
			R.Plant,
			R.Bathhouse,
		}
	do
		bay(r, STOCK.wet)
	end
	for _, r in { R.Bar, R.Reading, R.StudioB, R.Suite02, R.Suite04 } do
		bay(r, STOCK.smoke)
	end
	for _, r in { R.Library, R.Salon, R.Suite03, R.Study, R.DressingEast, R.DressingWest, R.Fern, R.Gym } do
		bay(r, STOCK.oak)
	end
	create(Ground.outline, STOCK.cream, STANDARD - lining, STANDARD)
	return out
end

local function make(l: Layout.Layout, lining: number, gap: number): Schedule
	local lights: { Light } = {}
	for room, rows in BAYS do
		for _, s in rows do
			local u, v = s[1], s[2]
			table.insert(
				lights,
				{ room = room, u = u, v = v, top = height(u, v, lining), width = s[3] or 0, yaw = s[4] or 0 }
			)
		end
	end
	return { panels = panels(l, lining, gap), lights = lights }
end

return table.freeze({ make = make, height = height, radius = RADIUS, stock = STOCK, studyCoves = STUDY_COVES })
