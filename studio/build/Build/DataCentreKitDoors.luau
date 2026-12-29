--!strict
-- GUST centre-opening operator, in metres. Depth is measured into the
-- gallery from the fixed glass plane. Heights start at the finished pan.
local S = require("./DataCentreKitSuspension")
local K = require("./DataCentreKitRooms")
local D = {
	Lane = 0.225,
	ShoeDepth = 0.08,
	SillGap = 0.025,
	Seal = 0.016,
	Overrun = 0.03,
	Lap = 0.126,
	GuideLength = 0.068,
	GuidePlay = 0.005,
	GuideRise = 0.074,
	TruckInset = 0.165,
	CarrierWidth = 0.05,
	CarrierDepth = 0.026,
	CarrierBack = 0.245,
	TrackBack = S.PortalDepth / 2 + 0.045,
	TrackFront = 0.225,
	TrackRise = K.Lintel + 0.09,
	TreadDepth = 0.038,
	TreadCenter = 0.2,
	RollerRadius = 0.042,
	BeltDepth = 0.036,
	BeltThickness = 0.016,
	PitchRadius = 0.072,
	DriveCenter = 0.31,
	DriveLift = K.Lintel + 0.3,
	PulleyInset = 0.145,
	Hood = 0.36,
}

-- The fixed guide is centred under the length common to all leaf positions.
-- At either travel limit it still has the same engagement beyond both cheeks.
function D.layout(clear: number)
	local half = clear / 2
	local travel, width = half + D.Overrun, half + D.Lap
	local extent = travel + width
	return {
		travel = travel,
		width = width,
		extent = extent,
		guide = (width + travel) / 2,
		stop = extent - D.TruckInset + D.CarrierWidth / 2,
		axis = extent - D.PulleyInset,
	}
end

export type Layout = typeof(D.layout(0))
return table.freeze(D)
