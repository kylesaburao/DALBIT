--!strict
-- Hall.blend screen sections in absolute station and elevation. The opaque
-- core, both skins and projecting trims all stop at the same through-cuts.
local A = require("./DataCentreLayout")
local D = require("./DataCentreKitDecks")
local F = require("./DataCentreKitFrame")
local L = require("./DataCentrePartitionLayout")
local Crossings = require("./DataCentrePartitionCrossings")

type Run = L.Run
type Cut = L.Cut
local Wall = {
	-- The returns step onto cabinet seams at the rack level.
	SouthReturn = -37.65,
	NorthReturn = 39.30,
	-- Match the lower door offset. The entire cassette stays between
	-- the six-stud aisle and the folded cabinet reveals.
	LowBack = 0.015,
	LowFace = 0.030,
	LowSkirt = 0.045,
	ScrewInset = 0.075,
	ScrewHead = 0.026,
	TrussRise = 0.82,
	TrussBar = 0.089,
	TrussFoot = 0.16,
	TrussWide = 0.2,
	TrussPlate = 0.05, -- contain the full lower arris of each sloped chord
	MarkerHeight = 6.50,
	MarkerRise = 1.41,
	BandHeight = 7.50,
	BandRise = 0.09,
	Post = 0.22,
	Edge = 0.31,
	Shoe = 0.38,
	Foot = 0.18,
	Back = 0.098,
	Face = 0.1275,
	Pitch = 1.35,
	Joint = 0.018,
	Reveal = 0.02,
	BladeCount = 12,
	Blade = 0.039,
	BladeEnd = 0.05,
	BladeDepth = 0.025,
	Reeds = 8,
	Reed = 0.019,
	Spacing = 0.043,
	Emboss = 0.016,
	ReedEnd = 0.04,
	Stride = 3, -- pilaster and reeded leaf every third panel
	Stile = 0.116,
	Bead = 0.016,
	Cap = 0.165,
	Line = D.BoardDepth, -- minimum section of detached stock
	Minimum = D.BoardDepth,
	Louvre = 3.48,
	Belt = 4.6,
	Panel = 5.46,
	Crown = 7.71,
	Kick = 0.34,
	BottomRail = 0.10, -- align with underside of the lower drive
	-- Lower chord of the transfer, measured from the roof bearing.
	Flange = 0.045,
	FlangeWidth = 0.34,
	Web = 0.08,
	GirderDepth = 0.4,
	HeadDepth = 0.10,
	HeadWidth = 0.56,
	DropWidth = 0.059,
	DropDepth = 0.052,
	DropOffset = 0.065,
	Collar = 0.12,
	CollarWidth = 0.21,
	CollarDepth = 0.25,
	Saddle = 0.35,
	SaddleDepth = 0.40,
	Hangers = table.freeze({ 17.4, 23.1, 32.2, 38.3, 44.25, 51.1, 56.8 }),
}
-- Both flanges clear the perimeter collector. Stand the inner seats
-- directly on the underside of the frame's V chords.
Wall.Bearing = A.heights.trusses[1]
Wall.Top = Wall.Bearing - Wall.HeadDepth / 4
Wall.Bottom = Wall.Top - Wall.GirderDepth - Wall.Flange
Wall.Deck = A.walkwayLevels.lowest - D.EdgeGlass
Wall.RibFace = A.perimeter[3][1] - F.RibInset - F.RibDepth / 2
Wall.HeaderFace = A.perimeter[3][1] - F.TransomInset - F.TransomDepth / 2

function Wall.rect(lo: number, hi: number, bottom: number, top: number): Cut
	return { lo = lo, hi = hi, bottom = bottom, top = top }
end

-- Split above and below first, leaving long cores intact over openings.
-- Reuse the same subtraction on face courses, reveals and steel webs.
function Wall.outside(rect: Cut, cuts: { Cut }): { Cut }
	local pieces = { rect }
	for _, hole in cuts do
		local nextPieces: { Cut } = {}
		for _, p in pieces do
			local a, b = math.max(p.lo, hole.lo), math.min(p.hi, hole.hi)
			local c, d = math.max(p.bottom, hole.bottom), math.min(p.top, hole.top)
			if a >= b or c >= d then
				table.insert(nextPieces, p)
				continue
			end
			if c > p.bottom then
				table.insert(nextPieces, Wall.rect(p.lo, p.hi, p.bottom, c))
			end
			if d < p.top then
				table.insert(nextPieces, Wall.rect(p.lo, p.hi, d, p.top))
			end
			if a > p.lo then
				table.insert(nextPieces, Wall.rect(p.lo, a, c, d))
			end
			if b < p.hi then
				table.insert(nextPieces, Wall.rect(b, p.hi, c, d))
			end
		end
		pieces = nextPieces
	end
	return pieces
end

function Wall.bounds(run: Run): Cut
	local lo = if run.alongU then math.max(run.lo, -Wall.RibFace) else run.lo
	local hi = if run.alongU then math.min(run.hi, Wall.RibFace) else run.hi
	return Wall.rect(lo, hi, if run.alongU then L.Soffit else 0, L.Top)
end

local function portals(run: Run, cuts: { Cut })
	for _, gate in run.gates do
		local x = gate.station
		table.insert(cuts, Wall.rect(x - L.pocket(run, -1), x + L.pocket(run, 1), gate.floor, gate.head))
		table.insert(cuts, Wall.rect(x - L.header(run, -1), x + L.header(run, 1), gate.head, gate.head + L.Drive))
		if gate.floor > 0 then
			table.insert(cuts, Wall.rect(x - L.HalfOpening, x + L.HalfOpening, Wall.Deck, gate.floor))
		end
	end
end

function Wall.openings(run: Run, services: { Cut }): { Cut }
	local cuts = table.clone(services)
	portals(run, cuts)
	if run.alongU then
		local face = math.sign(run.lo) * Wall.HeaderFace
		local edge = if face > 0 then run.hi else run.lo
		for _, band in F.Transoms do
			table.insert(cuts, Wall.rect(math.min(edge, face), math.max(edge, face), band[1], band[2]))
		end
	elseif L.single(run) then
		table.insert(cuts, Wall.rect(run.lo, Wall.SouthReturn, 0, L.Soffit))
	else
		table.insert(cuts, Wall.rect(Wall.NorthReturn, run.hi, 0, L.Soffit))
		-- The lower drive and parked pocket span the join between the
		-- walk crossing wall and its inner continuation.
		portals(Crossings.north, cuts)
	end
	return cuts
end

-- Reserve the sloped network stays where they rise into the underside
-- of the grating. The long stays enter at the top, the short one leaves
-- from the south cassette. Slot ends include the full locknut diameter.
local ROD_HALF = 0.05
local LOWER_EXIT = 4.75
local UPPER_ENTRY = 4.79
function Wall.stay(run: Run, service: Cut): Cut?
	local axis = (service.lo + service.hi) / 2
	local lo, hi = axis - ROD_HALF, axis + ROD_HALF
	if run.alongU then
		for _, gate in run.gates do
			if gate.floor > 0 and math.abs(axis - gate.station) < L.HalfOpening then
				return Wall.rect(lo, hi, UPPER_ENTRY, Wall.Deck)
			end
		end
		return nil
	end
	return Wall.rect(lo, hi, service.top, LOWER_EXIT)
end

-- A window in the transfer web for each existing service channel.
-- Leave full-width steel above and below the crossing.
local CHANNEL_HALF = 0.08
function Wall.channel(service: Cut): Cut
	local x = (service.lo + service.hi) / 2
	return Wall.rect(x - CHANNEL_HALF, x + CHANNEL_HALF, Wall.Bearing - 0.25, Wall.Bearing - 0.09)
end

return table.freeze(Wall)
