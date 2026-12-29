--!strict
-- Suspended walk sections, metres. Plan supplies the vertical envelope and clear width.
return table.freeze({
	Plate = 0.12, -- operations pan over the cradle
	Pitch = 0.105, -- open steel grid, measured from the hall study
	Bar = 0.013, -- breadth of both sets of bars
	BarDepth = 0.052,
	TieDepth = 0.038,
	Nosing = 0.035, -- front edge and sloped footing thickness
	Tie = 0.025, -- raised stair nosing
	-- GUST study: four round rails below a full-width stainless handrail.
	RailLevels = table.freeze({ 0.17, 0.38, 0.59, 0.80 }),
	LowRail = 0.054,
	Infill = 0.026,
	PostPitch = 2, -- intermediate fixing points on long spans
	JoistPitch = 1,
	JoistWeb = 0.14,
	JoistFlange = 0.26,
	FlangeDepth = 0.025,
	PinRadius = 0.025,
	Ferrule = 0.08,
	Bearing = 0.25, -- end bearings under the bridge
	Newel = 0.8, -- solid shoulder at the head of each sloping guard
	WebBays = 8, -- divisions in each operations cradle truss
})
