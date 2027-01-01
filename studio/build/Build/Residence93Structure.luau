--!strict
-- Upper GUST mezzanines and wet works. Build in construction space after
-- Frame.floor and Skin.ceiling. The reading portal is an automatic assembly
-- supplied with the room doors. Fixed glass stops at both pocket ends.
local N = require("./ResidenceNative")
local Plan = require("./Residence93StructurePlan")
local Basins = require("./Residence93StructureBasins")
local Surfaces = require("./Surfaces")
local Floors = require("./ResidenceFloorsPlan")

local Kit, P, L, M = N.Kit, N.P, N.Plan, N.MetresPerStud
local D = Kit.Detail
local TOP, W, G = Plan.level, Plan.width, Plan.guard
local K = G / 2
local DEPTH = L.Arrival - L.Ring.bottom
local GUARD = L.Ring.guardTop - L.Arrival
local FLOOR, LINE = D.FINISH_T * M, D.BRASS_LINE_D * M
local SHOE, CAP = D.SHOE_H * M, D.CAP_RAIL_H * M
local POST = G -- square posts on the same axes as the upper guards
local PLUMB = table.freeze({ abut = 0, across = Kit.Joint.UP })
local ENDS = table.freeze({ start = PLUMB, finish = PLUMB })
local GLASS = "Balustrade"
local PILLAR = "Column"
local PIER = "PierShoe"
local PORTAL = Plan.reading

type Point = { number }
type Rect = Plan.Rect
type Flight = Plan.Flight
type Band = { name: string, lo: number, hi: number, width: number, finish: N.Finish }

local RAILS: { Band } = table.freeze({
	{ name = "Channel", lo = 0, hi = SHOE, width = G, finish = P.Fin },
	{ name = GLASS, lo = SHOE, hi = GUARD - CAP - LINE, width = LINE, finish = P.Glass },
	{ name = "Diffuser", lo = GUARD - CAP - LINE, hi = GUARD - CAP, width = LINE, finish = P.Glow },
	{ name = "Handrail", lo = GUARD - CAP, hi = GUARD, width = G, finish = P.Brass },
})

-- The two adjacent flights of the private stair share a solid oak cheek.
-- A narrower graspable rail follows its rake, instead of doubling the glass
-- in the centre and beside the guard around the upper opening.
local RETURN: { Band } = table.freeze({
	{ name = "Cheek", lo = 0, hi = GUARD - FLOOR, width = G, finish = P.Oak },
	{ name = "Grip", lo = GUARD - FLOOR, hi = GUARD, width = FLOOR, finish = P.Brass },
})

local function point(u: number, v: number): Point
	local x, y = N.xyz(u, v, 0)
	return { x, y }
end

local function guard(m: Instance, h: number, path: { Point })
	for _, b in RAILS do
		local _, _, z0 = N.xyz(0, 0, h + b.lo)
		local _, _, z1 = N.xyz(0, 0, h + b.hi)
		Kit.run(m, b.name, path, { across = b.width / M, z0 = z0, z1 = z1 }, b.finish)
	end
end

local function newel(m: Instance, u: number, v: number, reveal: number?)
	N.box(m, "Newel", u - K, v - K, TOP, u + K + (reveal or 0), v + K, TOP + GUARD, P.Fin)
end

-- The side of the stair is a continuous cut string. Each metal course and
-- glass pane ends plumb on the same vertical plane as the deck guard.
local function stringer(m: Instance, f: Flight, hand: number)
	local width = W / 2 - K
	local u, v = f.u - f.dv * hand * width, f.v + f.du * hand * width
	local distance = (f.rises - 1) * Plan.going
	local x, y = u + f.du * distance, v + f.dv * distance
	local rise = f.high - f.low
	local uMid, vMid = (u + x) / 2, (v + y) / 2
	local yaw = math.deg(math.atan2(f.dv, f.du)) + 90
	if f.low > 0 then
		N.boxAt(m, "ReturnBase", uMid, vMid, f.low / 2, G, distance, f.low, yaw, P.Walnut)
	end
	N.boxAt(m, "Stringer", uMid, vMid, f.low + rise / 2, G, distance, rise, yaw, P.Walnut, { className = "WedgePart" })
	local function span(b: Band, a: number, z: number)
		local function at(t: number): Point
			return { N.xyz(u + (x - u) * t, v + (y - v) * t, f.low + rise * t + (b.lo + b.hi) / 2) }
		end
		local p, q = at(a), at(z)
		local section = {
			across = (b.hi - b.lo) / (M * math.sqrt(1 + (rise / distance) ^ 2)),
			depth = b.width / M,
			normal = { q[2] - p[2], p[1] - q[1], 0 },
		}
		Kit.run(m, b.name, { p, q }, section, b.finish, ENDS)
	end
	local bands: { Band } = if f.low > 0 then RETURN else RAILS
	for _, b in bands do
		if b.name == GLASS and f.high == TOP then
			-- Anchor the pane in a dark bronze return over the last two goings.
			local stop = 1 - 2 * Plan.going / distance
			span(b, 0, stop)
			span({ name = "Return", lo = b.lo, hi = b.hi, width = G, finish = P.Fin }, stop, 1)
		else
			span(b, 0, 1)
		end
	end
end

local function flight(m: Instance, name: string, f: Flight, finish: N.Finish)
	local stair = N.model(m, name)
	local width = W - 2 * G
	local turn = math.deg(math.atan2(f.dv, f.du))
	local rise = (f.high - f.low) / f.rises
	-- A closed base keeps the low underside outside the walking surface.
	local function strip(label: string, a: number, b: number, lo: number, hi: number, material: N.Finish)
		local d = (a + b) / 2
		N.boxAt(stair, label, f.u + f.du * d, f.v + f.dv * d, (lo + hi) / 2, b - a, width, hi - lo, turn, material)
	end
	for i = 1, f.rises - 1 do
		local a, b = (i - 1) * Plan.going, i * Plan.going
		local h = f.low + rise * i
		strip("Riser", a, b, 0, h - FLOOR, P.Fin)
		strip("Nosing", a, a + LINE, h - FLOOR, h, P.Brass)
		strip("Tread", a + LINE, b, h - FLOOR, h, finish)
	end
	for _, hand in { -1, 1 } do
		stringer(stair, f, hand)
	end
end

local function column(m: Instance, u: number, v: number)
	local x, y = u - POST / 2, v - POST / 2
	N.box(m, PIER, x, y, Floors.top, x + POST, y + POST, SHOE, P.Fin)
	N.box(m, PILLAR, x, y, SHOE, x + POST, y + POST, TOP - DEPTH - SHOE, P.Walnut)
	N.box(m, "Bearing", x, y, TOP - DEPTH - SHOE, x + POST, y + POST, TOP - DEPTH, P.Fin)
end

local function supports(m: Instance, r: Rect, inset: number, stations: { number })
	for _, v in { r[2] + inset, r[4] - inset } do
		for _, u in stations do
			column(m, u, v)
		end
	end
end

-- A border and a fine brass line contain each field. Crosswise joints
-- divide the bridge into stone flags and the library into oak boards.
local function surface(m: Instance, r: Rect, finish: N.Finish)
	local function inset(d: number): Rect
		return { r[1] + d, r[2] + d, r[3] - d, r[4] - d }
	end
	local function lay(name: string, piece: Rect, material: N.Finish)
		N.box(m, name, piece[1], piece[2], TOP - FLOOR, piece[3], piece[4], TOP, material)
	end
	local stone = finish == P.Stone
	local margin, field = inset(G), inset(G + LINE / 2)
	for _, p in Surfaces.minus(r, { margin }) do
		lay("Border", p, if stone then P.BlackStone else P.Walnut)
	end
	for _, p in Surfaces.minus(margin, { field }) do
		lay("String", p, P.Brass)
	end
	local span = field[4] - field[2]
	local count = math.ceil(span / (if stone then Floors.length * Floors.stave else Floors.stave))
	for i = 1, count do
		local a, b = field[2] + span * (i - 1) / count, field[2] + span * i / count
		if i > 1 then
			lay("Joint", { field[1], a, field[3], a + Floors.joint }, P.Fin)
			a += Floors.joint
		end
		lay("Walk", { field[1], a, field[3], b }, finish)
	end
end

-- The oak underside and the shadow line are contained in the deck depth.
-- All vertical layers terminate at the stair opening, including the inlay.
local function deck(m: Instance, area: Rect, holes: { Rect }, finish: N.Finish)
	for _, p in Surfaces.minus(area, holes) do
		local function layer(name: string, lo: number, hi: number, material: N.Finish)
			N.box(m, name, p[1], p[2], lo, p[3], p[4], hi, material)
		end
		layer("Soffit", TOP - DEPTH, TOP - DEPTH + LINE, P.Oak)
		layer("Girder", TOP - DEPTH + LINE, TOP - FLOOR - LINE, P.BlackStone)
		layer("BrassReveal", TOP - FLOOR - LINE, TOP - FLOOR, P.Brass)
		surface(m, p, finish)
	end
end

local function garden(parent: Instance)
	local m, flush = Kit.chunk("GardenBridge")
	local r = Plan.decks.garden
	local west, south, east, north = r[1], r[2], r[3], r[4]
	deck(m, r, {}, P.Stone)
	supports(m, r, POST / 2, { west + POST / 2, east - POST / 2 })
	supports(m, r, W - POST / 2, { west + POST / 2, east - POST / 2 })
	flight(m, "SouthStair", Plan.flights.south, P.Stone)
	flight(m, "NorthStair", Plan.flights.north, P.Stone)
	guard(m, TOP, {
		point(west, south + K),
		point(east - K, south + K),
		point(east - K, north - K),
		point(west, north - K),
	})
	local a, b = south + W, north - W
	newel(m, west + K, a - K)
	newel(m, west + K, b + K)
	guard(m, TOP, { point(west + K, a), point(west + K, b) })
	Kit.structural(flush(parent))
end

-- Bronze stiles break the reading enclosure at the stack bays. The front
-- stiles meet the sliding assembly directly against its two pocket ends.
local function reading(m: Instance, r: Rect)
	local function screen(u: number, v: number, x: number, y: number, bays: number)
		local yaw = math.deg(math.atan2(y - v, x - u))
		local length = math.sqrt((x - u) ^ 2 + (y - v) ^ 2)
		local function panel(
			label: string,
			a: number,
			b: number,
			lo: number,
			hi: number,
			width: number,
			material: N.Finish
		)
			local t = (a + b) / (2 * length)
			N.boxAt(m, label, u + (x - u) * t, v + (y - v) * t, (lo + hi) / 2, b - a, width, hi - lo, yaw, material)
		end
		panel("GlassBase", 0, length, TOP, TOP + CAP, G, P.Fin)
		panel("GlassHead", 0, length, Plan.roof - CAP, Plan.roof, G, P.Fin)
		local pitch = (length + G) / bays
		for i = 1, bays do
			local a, b = (i - 1) * pitch, i * pitch - G
			panel("ReadingPane", a, b, TOP + CAP, Plan.roof - CAP, LINE, P.Glass)
			if i < bays then
				panel("Stile", b, b + G, TOP + CAP, Plan.roof - CAP, G, P.Fin)
			end
		end
	end
	local front, back = PORTAL.v - PORTAL.depth / 2, r[4]
	local edge = r[3] - G
	for _, hand in { -1, 1 } do
		local u = (edge + K) * hand
		for _, v in { front + K, back - K } do
			N.box(m, "ReadingCorner", u - K, v - K, TOP, u + K, v + K, Plan.roof, P.Fin)
		end
		screen(u, front + G, u, back - G, 1)
		screen(hand * PORTAL.half, front + K, hand * edge, front + K, 3)
	end
	screen(-edge, back - K, edge, back - K, 6)
end

local function library(parent: Instance)
	local m, flush = Kit.chunk("LibraryGallery")
	local r, f = Plan.decks.library, Plan.flights.library
	local edge = r[3] - POST / 2
	deck(m, r, {}, P.Oak)
	supports(m, r, POST / 2, { -edge, r[1] / 3, r[3] / 3, edge })
	flight(m, "StackStair", f, P.Oak)
	local front = PORTAL.v - PORTAL.depth / 2
	for _, hand in { -1, 1 } do
		local side, opening = hand * (r[3] - K), f.u + hand * W / 2
		newel(m, opening - hand * K, r[2] + K)
		guard(m, TOP, { point(opening, r[2] + K), point(side, r[2] + K), point(side, front) })
	end
	reading(m, r)
	Kit.structural(flush(parent))
end

local function turn(m: Instance)
	local r, h = Plan.landing, Plan.flights.outward.high
	local a, b, c, d = r[1], r[2], r[3], r[4]
	-- Carry the rear guard outside the turn on a continuous bearer.
	N.box(m, "ReturnPlinth", a, b, 0, c, d + G, h - FLOOR, P.Walnut)
	N.box(m, "Rest", a, b, h - FLOOR, c, d + G, h, P.Oak)
	guard(m, h, { point(a + K, b), point(a + K, d + K), point(c - K, d + K), point(c - K, b) })
end

local function retreat(parent: Instance)
	local m, flush = Kit.chunk("PrivateRetreat")
	local r, well = Plan.decks.retreat, Plan.void
	deck(m, r, { well }, P.Oak)
	supports(m, r, POST / 2, { r[1] + POST / 2, r[3] - POST / 2 })
	column(m, well[3] + POST / 2, well[4] + POST / 2)
	flight(m, "LowerFlight", Plan.flights.outward, P.Oak)
	flight(m, "UpperFlight", Plan.flights.inward, P.Oak)
	turn(m)
	local west, east, south, north = r[1] + K, r[3] - K, r[2] + K, r[4] - K
	local split = well[1] + W
	newel(m, split + K, well[2] - K)
	newel(m, well[3] - K, well[2] - K, G)
	guard(m, TOP, {
		point(split, well[2] - K),
		point(west, well[2] - K),
		point(west, south),
		point(east, south),
		point(east, north),
		point(west, north),
		point(west, well[4] + K),
		point(well[3] + K, well[4] + K),
		point(well[3] + K, well[2]),
	})
	Kit.structural(flush(parent))
end

local function build(parent: Instance)
	garden(parent)
	library(parent)
	retreat(parent)
	Basins.build(parent)
end

return table.freeze({ build = build })
