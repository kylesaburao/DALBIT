--!strict
-- Suspend all five overhead services together. Reuse the actual walk ribs
-- and steel lounge pans. Between walks take the rods to the roof steel.
local N = require("./DataCentreNative")
local Routes = require("./DataCentreNetworkLayout")
local Union = require("./DataCentreUnion")
local Deck = require("./DataCentreDeckLayout")
local D = require("./DataCentreKitDecks")
local F = require("./DataCentreKitFrame")
local R = require("./DataCentreKitRacks")
local S = require("./DataCentreKitSuspension")
local P, A = N.P, N.Plan
local DETAIL = table.freeze({ decor = true, CastShadow = false })
local BOLT = 0.014
local NUT = 0.032
local CLIP = 0.052
local CHANNEL = 0.115
local EDGE = (A.landing[3] - A.landing[1] - A.walkwayLevels.net) / 2
local BED = A.walkwayLevels.lowest
local RIB = A.walkwayLevels.top - D.BearerDrop - D.BearerDepth / 2
local ROOF = A.heights.trusses[1]
type Station = Routes.Station
type Point = Routes.Point
type Beam = { alongU: boolean, axis: number, lo: number, hi: number, h: number }

local function inside(r: Deck.Rect, p: Point): boolean
	return p.u >= r[1] and p.u <= r[3] and p.v >= r[2] and p.v <= r[4]
end

-- Match the rib pitch and side closures in DataCentreDecks.crossing.
-- At an edge use the lower channel itself so no rod pierces its flange.
local function deckSeat(p: Point): Point?
	for _, cafe in A.cafes do
		if inside(Deck.bounds(cafe.footprint), p) then
			return { u = p.u, v = p.v, h = BED }
		end
	end
	for _, r in A.walkwayDecks do
		if not inside(r, p) then
			continue
		end
		local du, dv = r[3] - r[1], r[4] - r[2]
		local longU = du > dv
		local across = if longU then p.v - r[2] else r[3] - p.u
		local length, breadth = math.max(du, dv), math.min(du, dv)
		local edge = math.min(EDGE, breadth / 2)
		local axis = if longU then p.u - r[1] else p.v - r[2]
		local step = (length - D.BearerWidth) / math.max(1, math.round(length / D.BearerPitch))
		local half = D.BearerWidth / 2
		local rib = half + step * math.round((axis - half) / step)
		local cross = math.clamp(across, edge + NUT, breadth - edge - NUT)
		local height = RIB
		if math.min(across, breadth - across) < edge + NUT then
			cross = if across < breadth / 2 then edge / 2 else breadth - edge / 2
			rib, height = axis, BED
		elseif rib < D.BearerWidth or rib > length - D.BearerWidth then
			height = BED
		end
		return {
			u = if longU then r[1] + rib else r[3] - cross,
			v = if longU then r[2] + cross else r[2] + rib,
			h = height,
		}
	end
	return nil
end

-- Split the inner rails on the two sides of the lift reservation. Nest
-- crossing channels on different levels below the existing truss pins.
local function pick(rails: { [string]: Beam }, s: Station): Point
	local p = s.at
	local axis = if s.alongU then p.v else p.u
	local t = if s.alongU then p.u else p.v
	local cut = if not s.alongU and axis > A.core[1] and axis < A.core[3] then math.sign(t) else 0
	-- The southern inner rail passes both forks. Step its head out one
	-- brace width. At the wet inlet move the cleats half a pickup width
	-- off the walk pin line. The saddles remain on the service axes.
	if cut < 0 then
		axis += math.sign(axis) * S.ForkSection
	elseif s.alongU and axis == (R.PlantPorts.Supply + R.PlantPorts.Return) / 2 then
		axis += F.Pickup / 2
	end
	local id = string.format("%s:%.3f:%d", tostring(s.alongU), axis, cut)
	local beam = rails[id]
	if beam == nil then
		local h = ROOF - (if s.alongU then 3 else 2) * CHANNEL
		beam = { alongU = s.alongU, axis = axis, lo = t, hi = t, h = h }
		rails[id] = beam
	end
	beam.lo, beam.hi = math.min(beam.lo, t), math.max(beam.hi, t)
	return { u = if s.alongU then t else axis, v = if s.alongU then axis else t, h = beam.h }
end

local function carrier(parent: Instance, b: Beam)
	local grid: { number } = if b.alongU then A.grid.U else A.grid.V
	local first, last = grid[1], grid[#grid]
	for _, x in grid do
		if x <= b.lo then
			first = x
		end
		if x >= b.hi then
			last = x
			break
		end
	end
	-- Do not extend a collector through the core to reach a second
	-- bearing. End the short cantilever on its own side of the shaft.
	if not b.alongU and b.axis > A.core[1] and b.axis < A.core[3] then
		if b.lo > 0 then
			first = math.max(first, grid[3])
		else
			last = math.min(last, grid[2])
		end
	end
	local lo, hi = math.min(first, b.lo) - CHANNEL, math.max(last, b.hi) + CHANNEL
	local mid = (lo + hi) / 2
	local u, v = if b.alongU then mid else b.axis, if b.alongU then b.axis else mid
	N.boxAt(
		parent,
		"ServiceChannel",
		u,
		v,
		b.h + CHANNEL / 2,
		hi - lo,
		CHANNEL,
		CHANNEL,
		if b.alongU then 0 else 90,
		P.Grate,
		DETAIL
	)
	for _, x in grid do
		if x >= first and x <= last then
			local a, c = if b.alongU then x else b.axis, if b.alongU then b.axis else x
			N.box(
				parent,
				"Cleat",
				a - CHANNEL / 2,
				c - CHANNEL / 2,
				b.h + CHANNEL,
				a + CHANNEL / 2,
				c + CHANNEL / 2,
				F.LowerChord,
				P.Fin,
				DETAIL
			)
		end
	end
end

-- The lower strap wraps the outside lanes and bears on the water
-- pipes. Its ears clamp against the cap on top of the rectangular stock.
local function strap(length: number, depth: number, radius: number): BasePart
	local stock: { BasePart } = {}
	local scale = N.MetresPerStud
	local gauge = CLIP / 3
	local half = length / 2 + gauge
	local function block(x: number, z: number, a: number, b: number)
		local part = N.Kit.box(
			nil,
			"Strap",
			x / scale,
			-gauge / scale,
			z / scale,
			a / scale,
			gauge / scale,
			b / scale,
			P.Stainless,
			DETAIL
		)
		part.CanQuery = false
		table.insert(stock, part)
	end
	block(-half, -radius - gauge, half, -radius)
	block(-half, -radius, -length / 2, depth / 2 + CLIP)
	block(length / 2, -radius, half, depth / 2 + CLIP)
	return Union.join(stock)
end

local function build(parent: Instance, graph: Routes.Graph, depth: number, radius: number)
	local stock: { [number]: BasePart } = {}
	local rails: { [string]: Beam } = {}
	for _, s in graph.stations do
		local p = s.at
		local seat = deckSeat(p)
		local anchor = if seat == nil then pick(rails, s) else seat
		local h = p.h + depth / 2
		N.boxAt(
			parent,
			"Saddle",
			p.u,
			p.v,
			h + CLIP / 2,
			s.length,
			CLIP,
			CLIP,
			if s.alongU then 90 else 0,
			P.Fin,
			DETAIL
		)
		local die = stock[s.length]
		if not die then
			die = strap(s.length, depth, radius)
			stock[s.length] = die
		end
		local clamp = die:Clone()
		clamp.CFrame = N.cf(p.u, p.v, p.h, if s.alongU then 90 else 0) * die.CFrame
		clamp.Parent = parent
		local foot = h + CLIP
		N.cylinder(parent, "Locknut", p.u, p.v, foot, foot + NUT, NUT, P.Brass, DETAIL)
		N.tube(parent, "Rod", p.u, p.v, foot, anchor.u, anchor.v, anchor.h - NUT / 2, BOLT, P.Stainless, DETAIL)
		N.cylinder(parent, "Head", anchor.u, anchor.v, anchor.h - NUT, anchor.h, NUT, P.Grate, DETAIL)
	end
	for _, die in stock do
		die:Destroy()
	end
	for _, rail in rails do
		carrier(parent, rail)
	end
end

return table.freeze({ build = build })
