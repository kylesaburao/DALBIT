--!strict
-- Collection 03 of GUST.blend. Hanger axes and shoe bounds come from
-- DataCentreLayout.hangers. These sections are in upper U,V metres. The gallery
-- widens across U, while the two rotated braces retain their stock sections.
local stretch = 1.44
local radius, straight, jamb = 1.65, 6, 0.14
local Suspension = {
	RoofRadius = 1.85,
	OakLength = 16.33,
	OakWidth = 9.53,
	OakTop = 0.039,
	LightLength = 16.24,
	LightWidth = 9.44,
	LightRadius = 1.8,
	LiningTop = 0.197,
	LiningDrop = 0.237,
	GlassRadius = radius,
	GlassFlat = 2.74 * stretch,
	GlassSide = (2.74 + radius) * stretch,
	GlassStraight = straight,
	GlassEnd = straight + radius,
	GlassDepth = 0.018,
	Chords = 16,
	MullionWidth = 0.11 * stretch,
	MullionDepth = 0.046,
	PortalDepth = 0.23,
	JambWidth = jamb * stretch,
	NorthRelief = 1.14,
	Stretch = stretch,
	LiningLength = 15.85,
	LiningWidth = 9.05,
	LiningRadius = 1.61,
	ShaftWidth = 0.36 * stretch,
	ShaftDepth = 0.32,
	ShaftTop = 14.36,
	Plates = table.freeze({ 4.63, 5.35, 9.4, 13.98 }),
	PlateWidth = 0.57 * stretch,
	PlateDepth = 0.53,
	PlateHeight = 0.54,
	BandWidth = 0.6 * stretch,
	BandDepth = 0.55,
	BandHeight = 0.034,
	BandOffset = 0.2,
	ShoulderWidth = 0.45 * stretch,
	ShoulderDepth = 0.92,
	ShoulderHeight = 0.36,
	ShoulderLift = 9.18,
	BoltLength = 0.62 * stretch,
	BoltRadius = 0.043,
	BoltOffset = 0.15,
	ForkBase = 9.5,
	ForkTop = 14.2,
	ForkInward = 2.33,
	ForkOutward = 3.67,
	ForkSection = 0.35,
	InwardDepth = 0.25,
	OutwardDepth = 0.27,
	CrossheadSpan = 3.3 * stretch,
	CrossheadDepth = 0.56,
	CrossheadHeight = 0.57,
	CrossheadLift = 14.1,
}

-- One chain per side, starting at the south portal, ending at the north.
-- Only the north jamb lies in the widened return of the approach.
function Suspension.jamb(side: number): number
	return Suspension.JambWidth * (if side > 0 then Suspension.NorthRelief else 1)
end

function Suspension.curtain(flank: number, south: number, north: number): { { number } }
	local s = Suspension
	local points = { { flank * (south / 2 + s.jamb(-1)), -s.GlassEnd } }
	for _, side in { -1, 1 } do
		for i = 0, s.Chords do
			local step = if side < 0 then i else s.Chords - i
			local theta = (math.pi / 2) * step / s.Chords
			local u = s.GlassFlat + stretch * radius * math.sin(theta)
			local v = straight + radius * math.cos(theta)
			table.insert(points, { flank * u, side * v })
		end
	end
	table.insert(points, { flank * (north / 2 + s.jamb(1)), s.GlassEnd })
	return points
end

return table.freeze(Suspension)
