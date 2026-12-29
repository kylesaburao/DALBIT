--!strict
-- Collection 03 of GUST.blend. Hanger axes and shoe bounds come from
-- DataCentreLayout.hangers. These sections are in upper U,V metres. The gallery
-- widens across U, while the two rotated braces retain their stock sections.
local stretch = 1.44
local Suspension = {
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

return table.freeze(Suspension)
