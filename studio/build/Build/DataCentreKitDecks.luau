--!strict
-- Suspended walk sections, metres. Plan supplies the vertical envelope and clear width.
return table.freeze({
	Plate = 0.12, -- walking plate over edge beams
	Grating = 0.85, -- viewing strip either side of the solid spine
	Pitch = 0.18, -- grate cross bars over two longitudinal ties
	Bar = 0.035,
	Tie = 0.025,
	Cap = 0.055,
	Glass = 0.025,
	PinRadius = 0.025,
	Ferrule = 0.08,
	Bearing = 0.25, -- end bearings under the bridge
	Newel = 0.8, -- solid shoulder at the head of each sloping guard
	WebBays = 8, -- divisions in each operations cradle truss
})
