--!strict
-- Suspended walk sections, metres. Plan supplies the vertical envelope and clear width.
local Suspension = require("./DataCentreKitSuspension")
local stretch = Suspension.Stretch
local D = {
	Plate = 0.12, -- shoulder below the first nosing
	Pitch = 0.105, -- open steel grid, measured from the hall study
	Bar = 0.013, -- breadth of both sets of bars
	BarDepth = 0.052,
	TieDepth = 0.038,
	BearerPitch = 1.8, -- transverse ribs in the open crossings
	BearerWidth = 0.078,
	BearerDepth = 0.122,
	BearerDrop = 0.174, -- rib centre below finished walk
	EdgeInsert = 0.047, -- passive diffuser applied to the bottom of each exposed channel
	EdgeGlass = 0.015,
	TreadInsert = 0.028,
	TreadWidth = 3.72,
	TreadGlass = 0.036,
	-- GUST collection 32, quarter-board stagger across each lounge.
	OakRows = 42,
	OakTones = 6,
	OakStride = 13,
	OakSample = 7,
	Board = 2.84,
	Stagger = 4,
	BoardGap = 0.003,
	BoardDepth = 0.015, -- full minimum native section above the steel pan
	Batch = 32, -- parallel bars per detached union, from the native grate trial
	SeatWeb = 0.032, -- vertical fin from the channel flange to the ties
	ShoeLip = 0.016, -- brass wear line on top of the toe board
	SpliceLength = 0.31, -- rod adjuster, above the handrail
	Shoulder = 0.045, -- bearing band at either end of the adjuster
	Rib = 0.018, -- anti-slip inserts on the stair
	RibCount = 2,
	SplicePlate = 0.028, -- outboard joint on the primary web
	BoltRadius = 0.024,
	Nosing = 0.035, -- front edge and sloped footing thickness
	Tie = 0.025, -- raised stair nosing
	-- GUST study: four round rails below a full-width stainless handrail.
	RailLevels = table.freeze({ 0.17, 0.38, 0.59, 0.80 }),
	LowRail = 0.054,
	Infill = 0.026,
	PostPitch = 2, -- intermediate fixing points on long spans
	-- Collection 03, turned onto V and stretched across U. Offsets measured
	-- down from the gallery floor keep the soffit registered to its shoes.
	PrimaryWidth = 0.38 * stretch,
	PrimaryLength = 17,
	PrimaryDepth = 0.48,
	PrimaryDrop = 0.86,
	FlangeWidth = Suspension.PlateWidth,
	FlangeDrop = 1.105,
	FlangeDepth = 0.052,
	StripWidth = 0.088 * stretch,
	StripLength = 16,
	StripDrop = 1.139,
	StripDepth = 0.02,
	CrossOffset = 7.73,
	CrossWidth = 0.29,
	CrossFlange = 0.48,
	CrossSpan = 6.19 * stretch,
	CrossFlangeDepth = 0.04,
	CrossFlangeDrop = 1.06,
	JoistCount = 15,
	JoistPitch = 1,
	JoistLength = 8.35 * stretch,
	JoistDrop = 0.835,
	JoistWeb = 0.14,
	JoistFlange = 0.26,
	JoistFlangeDrop = 0.916,
	JoistFlangeDepth = 0.036,
	-- Collection 03 lengths, widths, radii before the gallery transform.
	-- Vertical courses butt from the bottom flange up to the walk datum.
	Bed = table.freeze({ length = 15.64, width = 8.84, radius = 1.5, drop = 0.79 }),
	Skirt = table.freeze({ length = 16.15, width = 9.35, radius = 1.75, drop = 0.60 }),
	Sill = table.freeze({ length = 16.25, width = 9.45, radius = 1.8, drop = 0.24 }),
	Reveal = table.freeze({ length = 16.18, width = 9.38, radius = 1.76, drop = 0.14 }),
	Oak = table.freeze({ length = 16.32, width = 9.52, radius = 1.85, drop = 0.092 }),
	Stone = table.freeze({
		length = Suspension.LiningLength,
		width = Suspension.LiningWidth,
		radius = Suspension.LiningRadius,
		drop = 0.015, -- minimum rounded course measured in detached Studio trial
	}),
	-- Collection 10. Thin joint inlays in the continuous rounded porcelain.
	TileU = 1.23 * stretch,
	TileV = 1.17,
	TileGap = 0.004,
	TileHalfU = 3,
	TileHalfV = 6,
	InlayRise = 0.001,
	DrainU = 4.305 * stretch,
	DrainWidth = 0.104 * stretch,
	DrainLength = 12,
	SlotLength = 11.97,
	SlotWidth = 0.012 * stretch,
	SlotPitch = 0.025 * stretch,
	MarkDrop = 0.405,
	MarkWidth = 2.8,
	MarkHeight = 0.32, -- nominal font size on the transparent fascia overlay
	FootCuts = 8, -- collision bands per quarter ellipse
	PinRadius = 0.04, -- slim below the rail to preserve the full net walk
	UpperRadius = 0.06,
	Sleeve = 0.14,
	Nut = 0.16,
	Ferrule = 0.08,
	Bearing = 0.25, -- end bearings under the bridge
	Newel = 0.8, -- solid shoulder at the head of each sloping guard
}

-- Joint endpoints in the axes of the gallery. Turn the four outer
-- cells around the glazing and stop the transverse joints at each drain.
export type Joint = { u: number, v: number, a: number, b: number, gap: number }
function D.stoneJoints(): { Joint }
	local list: { Joint } = {}
	local function joint(u: number, v: number, a: number, b: number, gap: number)
		table.insert(list, { u = u, v = v, a = a, b = b, gap = gap })
	end
	local x, y = D.TileU * (D.TileHalfU - 0.5), D.TileV * (D.TileHalfV - 0.5)
	local endV = y + D.TileV
	for i = 1, D.TileHalfU * 2 do
		local u = i * D.TileU - x - D.TileU
		joint(u, -endV, u, endV, D.TileGap * stretch)
	end
	for i = 1, D.TileHalfV * 2 do
		local v = i * D.TileV - endV
		local edge = if math.abs(v) <= D.DrainLength / 2 then D.DrainU - D.DrainWidth / 2 else D.DrainU
		joint(-edge, v, edge, v, D.TileGap)
	end
	for _, side in { -1, 1 } do
		joint(-x, side * endV, x, side * endV, D.TileGap)
		for _, flank in { -1, 1 } do
			local u, v = flank * x, side * endV
			for i = 1, D.FootCuts do
				local t = math.pi / 2 * i / D.FootCuts
				local a, b = flank * (x + D.TileU * math.sin(t)), side * (y + D.TileV * math.cos(t))
				joint(u, v, a, b, D.TileGap)
				u, v = a, b
			end
			joint(u, v, u, side * D.DrainLength / 2, D.TileGap * stretch)
		end
	end
	return list
end

return table.freeze(D)
