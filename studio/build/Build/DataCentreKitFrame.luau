--!strict
-- Frame sections in upper metres unless marked. Survey datums and bearings in
-- lower GUST studs, independent of the BBQ plate origin. No Roblox dependencies.
local Frame = {
	-- GUST.blend pier survey. Band boundaries and ID face relative to the shaft axis.
	FootTop = 1.06,
	StoneStart = 1.142,
	StoneEnd = 14.20,
	CapitalBase = 14.28,
	CapitalTop = 16.98,
	FluteCount = 30,
	FluteStart = 1.15,
	FluteEnd = 14.13,
	IdFace = 2.461,
	IdHeight = 1.82,
	IdType = 0.305,
	IdDatum = 0.035, -- brass rule and stand-off for the gallery address
	DrumJoint = 0.046, -- steel closure of the flutes at the deck datum
	AccessDepth = 0.24, -- shallow sandwich clears the highest cap trim
	TilePitch = 1.2, -- paired access panels per module
	FluteWidth = 0.023,
	FluteDepth = 0.019,
	FluteStandOff = 0.002,
	-- The upper register repeats on all eight faces of the working octagon.
	RibStart = 7.01,
	RibEnd = 16.77,
	RibWidth = 0.106,
	RibDepth = 0.435,
	RibInset = 0.144,
	RibPitch = 0.696,
	SkirtTop = 4.695,
	TransomDepth = 0.123,
	TransomInset = 0.035,
	Transoms = table.freeze({
		table.freeze({ 2.2155, 2.3445 }),
		table.freeze({ 4.525, 4.655 }),
		table.freeze({
			6.936,
			7.064,
		}),
	}),
	GuardInset = 0.04,
	GuardGlass = 0.018,
	GuardFoot = 5.8575,
	GuardTop = 6.4825,
	RailHeight = 6.507,
	RailRadius = 0.042,
	GuardPostWidth = 0.039,
	GuardPostDepth = 0.085,
	GuardPostTop = 6.5,
	-- Glazed bay and horizontal acoustic register from GUST collection 27.
	CasingWidth = 0.211,
	CasingHeight = 2.72,
	CasingDepth = 0.19,
	CasingInset = 0.078,
	HeadStrip = 0.06,
	HeadInset = 0.46,
	HeadDrop = 0.021,
	HeadStripLevel = 2.467, -- relative to the lounge floor
	BladeCount = 13,
	BladeStart = 4.78,
	BladePitch = 0.163,
	BladeHeight = 0.058,
	BladeDepth = 0.104,
	BladeInset = 0.041,
	BaffleHeight = 2.21,
	BaffleDepth = 0.18,
	BaffleInset = -0.058,
	Shoe = 0.055, -- glass edge clamping channel at the sill
	Clip = 0.072, -- square guard clamp over the centre stanchion
	-- The full hall study, collection 28. Lens nests in a steel channel.
	DiffuserPitch = 3.7,
	DiffuserHeight = 16.45,
	Aperture = 0.083,
	Lens = 0.075,
	HousingHeight = 16.6,
	HousingWidth = 0.14,
	HousingDepth = 0.23,
	ShadeDrop = 0.024, -- lip below the lens
	Bed = 0.6, -- machine floor to beam bearing
	Wall = 0.36, -- insulated return outside the working octagon
	Reveal = 0.12,
	Glass = 0.045,
	Band = 0.06,
	Rim = 0.48, -- edge and shaft collectors
	LowerChord = 14.26,
	UpperChord = 16.62,
	Chord = 0.36,
	ChordWidth = 0.48,
	Panel = 3.55, -- nominal length of one diagonal panel
	Diagonal = 0.209,
	Web = 0.16,
	Socket = 0.58, -- lower chord diagonal bearing length
	Ear = 0.048, -- folded cheek standing proud of each chord face
	Stud = 0.036, -- headed pin radius at a diagonal bearing
	PinSeat = 0.2,
	CanopyBeam = 0.208, -- narrow pickup channel from the truss study
	Pickup = 0.3,
	Girder = 0.84, -- half-width clears the north core corner
	CapPostHead = 91, -- top of the perimeter posts on SeoulPlanTowers4
	UpperSlab = 98, -- junction top slab datum in the section
	PostWidth = 3, -- surveyed square head, studs
	Collector = "Perimeter collector",
	PrimaryU = "U main",
	PrimaryV = "V main",
}

-- Bearing survey of the straight faces, lower axis offsets from the tower
-- centre. Keep the paired corner posts on the chamfers free of the spreaders.
-- tests/data_centre_frame checks these seats against the generated tower page.
function Frame.postHeads(): { { number } }
	local heads = {}
	for _, sign in { -1, 1 } do
		for _, x in { -186.75, -126.5, -63.25, 0, 63.25, 126.5, 186.75 } do
			table.insert(heads, { x, sign * 187.5 })
		end
		for _, y in { -131.75, -67.375, 0, 67.375, 131.75 } do
			table.insert(heads, { sign * 242.5, y })
		end
	end
	return heads
end

export type Member = { start: { number }, ["end"]: { number }, type: string }

-- Cut the housing over its whole width against the slanting core.
-- The cut ends bury in the shaft head but never enter the shaft.
function Frame.coreCut(polygon: { { number } }, v: number): (number, number)
	local a, b = math.huge, -math.huge
	local half = Frame.HousingWidth / 2
	for i, p in polygon do
		local q = polygon[i % #polygon + 1]
		if math.max(p[2], q[2]) >= v - half and math.min(p[2], q[2]) <= v + half then
			for _, edge in { v - half, v + half } do
				local t = math.clamp((edge - p[2]) / (q[2] - p[2]), 0, 1)
				local u = p[1] + t * (q[1] - p[1])
				a, b = math.min(a, u), math.max(b, u)
			end
		end
	end
	return a, b
end

-- Panels face the nearest transverse walk on the pier's own U line.
-- All upper pier centres have a walk above or below them in plan.
function Frame.walkFace(decks: { { number } }, u: number, v: number): number
	local delta = math.huge
	for _, deck in decks do
		if deck[1] <= u and deck[3] >= u then
			local gap = math.clamp(v, deck[2], deck[4]) - v
			if math.abs(gap) < math.abs(delta) then
				delta = gap
			end
		end
	end
	assert(delta ~= math.huge and delta ~= 0, "Missing walk opposite pier")
	return math.sign(delta)
end

function Frame.isMain(kind: string): boolean
	return kind == Frame.PrimaryU or kind == Frame.PrimaryV
end

-- Tie directly to a member, including the return from outside the ring.
function Frame.foot(lines: { Member }, u: number, v: number, perimeter: boolean): (number, number)
	local best, x, y = math.huge, 0, 0
	for _, line in lines do
		if (perimeter and line.type == Frame.Collector) or (not perimeter and Frame.isMain(line.type)) then
			local a, b = line.start, line["end"]
			local dx, dy = b[1] - a[1], b[2] - a[2]
			local t = math.clamp(((u - a[1]) * dx + (v - a[2]) * dy) / (dx * dx + dy * dy), 0, 1)
			local px, py = a[1] + t * dx, a[2] + t * dy
			local distance = (u - px) ^ 2 + (v - py) ^ 2
			if distance < best then
				best, x, y = distance, px, py
			end
		end
	end
	assert(best < math.huge, "Frame missing transfer members")
	return x, y
end

-- Half-offset to the wall centre line at a 135 degree inside corner.
function Frame.wallPath(perimeter: { { number } }, half: number): { { number } }
	local path = {}
	local endOffset = (math.sqrt(2) - 1) * half
	for _, p in perimeter do
		local du = if math.abs(p[1]) == perimeter[3][1] then half else endOffset
		local dv = if math.abs(p[2]) == perimeter[5][2] then half else endOffset
		table.insert(path, { p[1] + math.sign(p[1]) * du, p[2] + math.sign(p[2]) * dv })
	end
	return path
end

return table.freeze(Frame)
