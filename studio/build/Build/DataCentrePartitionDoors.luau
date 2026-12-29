--!strict
-- Portal.blend, in metres. Station increases to the right when seen from
-- the drive face (-depth). Heights start at the grate or machine floor.
-- The operating contract is the gallery's. Leaves park inside the
-- partition, with each pair of trucks and its own belt dog on the leaf.
local N = require("./DataCentreNative")
local L = require("./DataCentrePartitionLayout")
local Crossings = require("./DataCentrePartitionCrossings")
local Deck = require("./DataCentreDeckLayout")
local Door = require("../BuildNames").OperationsDoor
local Circulation = require("./Circulation")
local Rooms = require("./DataCentreKitRooms")
local Lighting = require("./DataCentreLightLayout")
local P, Kit, SCALE = N.P, N.Kit, N.MetresPerStud
local BOTH = table.freeze({ -1, 1 })
local TRIM = table.freeze({ decor = true, CastShadow = false })
local INK = table.freeze({ plate = P.Grate, color = P.Ceramic, light = Rooms.PlateLightInfluence })

-- Reserve the entire sweep between the pocket liners. The end stop
-- arrests the trailing truck before the shoe can reach the closed end.
local TRAVEL = L.HalfClear + 0.008
local WIDTH = L.HalfClear + 0.034
local SILL_GAP = 0.010
local LINER = 0.0525
local JAMB = L.HalfClear + 0.100
local CLOSURE = 0.095
local SHOE = 0.037
local FOOT = 0.082 -- guide and stainless jamb shoe both seat on the finished floor
local SEAL = 0.011
local LEAD, TAIL = 0.261, 1.553
local TRUCK = 0.239
local PIVOT = 0.086
local RUNNER = 0.0685
local ROLLER = 0.0275
local DRIVE = 0.172
local RADIUS = 0.035
local BELT = 0.009
local AXIS = 3.674
local BELT_DEPTH = 0.132
local FACE = 0.231
local COVER = 0.038
local CAP = 0.014
local LIP = 0.010
local STAIR_YAW = -90 -- local left is north, positive Z faces uphill

-- The rack doors occupy the reveal between the end of the six-stud
-- aisle and the rack cheeks. The header above the racks keeps full depth.
local STANDARD = table.freeze({
	offset = 0,
	depth = L.HalfDepth,
	inner = LINER,
	core = 0.033,
	fold = 0.008,
	shoe = 0.044,
	relief = 0.012,
})
local SLIM = table.freeze({
	offset = L.HalfDepth,
	depth = 0.040,
	inner = 0.025,
	core = 0.0105,
	fold = 0.004,
	shoe = 0.019,
	relief = 0.005,
})
type Site = { run: L.Run, gate: L.Gate, yaw: number, height: number, origin: CFrame, section: typeof(STANDARD) }
type Stock = (string, number, number, number, number, number, number, N.Finish, boolean?) -> Part

local function location(at: Site, x: number, d: number): (number, number)
	local sign = if at.yaw == STAIR_YAW then -1 else 1
	return L.uv(at.run, at.gate.station + sign * x, at.section.offset + sign * d)
end

local function stock(m: Model, at: Site, solid: boolean): Stock
	return function(name, x, d, h, w, t, rise, finish, round)
		local u, v = location(at, x, d)
		local p = N.boxAt(
			m,
			name,
			u,
			v,
			at.gate.floor + h,
			if round then t else w,
			if round then w else t,
			rise,
			if round then at.yaw + 90 else at.yaw,
			finish,
			if solid then nil else TRIM
		) :: Part
		if round then
			p.Shape = Enum.PartType.Cylinder
		end
		if not solid then
			p.CanQuery = false
		end
		return p
	end
end

local function placard(
	parent: Model,
	at: Site,
	face: number,
	x: number,
	d: number,
	z: number,
	width: number,
	line: number,
	name: string,
	text: string
)
	local sign = Circulation.sign(parent, name, "x", 0, 0, 1, 0, width / SCALE, text, line / SCALE, INK)
	local depth = if d == FACE or at.section == STANDARD then Kit.Detail.SIGN_T else at.section.relief / SCALE
	if at.yaw == STAIR_YAW then
		-- Use the thin rack plate beside the sensor and landing handrails.
		depth = SLIM.relief / SCALE
	end
	sign.Size = Vector3.new(sign.Size.X, sign.Size.Y, depth)
	local u, v = location(at, x, face * (d + depth * SCALE / 2))
	sign.CFrame = N.cf(u, v, at.gate.floor + z, at.yaw + (if face > 0 then 0 else 180))
	sign.CanQuery = false
end

-- The large numeral and the upward arrow always describe the far side.
-- The smaller legend on the other side of the sensor identifies this hall.
local function wayfinding(m: Model, at: Site, box: Stock, face: number)
	local nextHall, here = L.destination(at.run, face), L.destination(at.run, -face)
	local z = at.height + L.Drive / 2
	placard(m, at, face, -face * 1.04, FACE, z, 1.51, 0.076, "Origin", `현재 {here}홀   FROM HALL {here}`)
	-- The north rack cheeks hide the liner right up to the jamb. Keep the
	-- numeral beside the direction above the opening on that approach.
	if at.section == SLIM and face > 0 then
		placard(m, at, face, 1.04, FACE, z, 1.51, 0.095, "Ahead", `↑   {nextHall}홀 방면   TO HALL {nextHall}`)
		return
	end
	local side = if L.single(at.run) then -1 else face
	local x = side * 2.79
	local depth, relief = at.section.depth, at.section.relief
	placard(m, at, face, x, depth, 1.755, 1.15, 0.49, "Destination", nextHall)
	placard(m, at, face, x, depth, 1.235, 1.15, 0.105, "Direction", "↑   방면   TO HALL")
	box("Underline", x, face * (depth + relief / 2), 1.095, 0.76, relief, 0.014, P.Brass)
	placard(m, at, face, face * 1.04, FACE, z, 1.51, 0.093, "Ahead", `↑   {nextHall}홀 방면   TO HALL {nextHall}`)
	for i = -2, 2 do
		local flute = if L.single(at.run) then x - 1.15 else -x
		box("Flute", flute + i * 0.038, face * (depth + relief / 2), 1.355, 0.014, relief, 1.919, P.Fin)
	end
end

local function pocket(wall: Stock, box: Stock, s: number, at: Site)
	local h = at.height
	local side = L.pocket(at.run, s)
	local strike = L.single(at.run) and s > 0
	local back = if strike then L.HalfClear else side - CLOSURE
	local jamb = JAMB - L.HalfClear
	local inner = at.section.inner
	local depth = at.section.depth
	local relief = at.section.relief
	wall("PocketEnd", s * (back + side) / 2, 0, h / 2, side - back, inner * 2, h, P.Stainless)
	for _, f in BOTH do
		wall("Liner", s * (side + JAMB) / 2, f * (inner + depth) / 2, h / 2, side - JAMB, depth - inner, h, P.Stainless)
		-- The steel shoes end at the jamb toes. The full opening keeps
		-- its existing grating or floor surface, without a raised sill.
		local center = s * (L.HalfClear + jamb / 2)
		local axis = f * (inner + depth) / 2
		wall("ThresholdShoe", center, axis, FOOT / 2, jamb, depth - inner, FOOT, P.Stainless)
		wall("Jamb", center, axis, (h + FOOT) / 2, jamb, depth - inner, h - FOOT, P.Fin)
		box(
			"Arris",
			s * (L.HalfClear + 0.016),
			f * (depth + relief / 2),
			(h + FOOT) / 2,
			0.032,
			relief,
			h - FOOT,
			P.Brass
		)
		box("JambLight", s * (L.HalfClear + 0.049), f * (depth + relief / 2), h / 2, 0.010, relief, h - 0.37, P.Glow)
		box(
			"LightCurtain",
			s * (L.HalfClear + (if at.yaw == STAIR_YAW then 0.065 else 0.075)),
			f * (depth + relief / 2),
			h / 2,
			0.012,
			relief,
			h - 0.26,
			P.Black
		)
		-- Guides engage the common length of the leaf at both travel limits.
		if not strike then
			local guide = 0.006
			box(
				"Guide",
				s * (WIDTH + TRAVEL) / 2,
				f * (inner - guide / 2),
				FOOT / 2,
				WIDTH - TRAVEL,
				guide,
				FOOT,
				P.Fin
			)
			local x = s * 2.12
			if at.section == STANDARD then
				box("InductionPad", x, f * (depth + 0.012), 1.31, 0.133, 0.024, 0.247, P.Hood)
				box("Glass", x, f * (depth + 0.030), 1.31, 0.115, 0.012, 0.219, P.Black)
				box("Active", x, f * (depth + 0.038), 1.377, 0.021, 0.004, 0.021, P.Glow, true)
			else
				box("InductionPad", x, f * (depth + relief / 2), 1.31, 0.133, relief, 0.247, P.Black)
				box("Active", x, f * (depth + relief / 2), 1.46, 0.021, relief, 0.021, P.Glow, true)
			end
		end
	end
end

local function carriage(box: Stock, x: number, top: number)
	local h = top + RUNNER + ROLLER
	box("Plate", x, -0.056, top + 0.007, 0.186, 0.150, 0.014, P.Stainless)
	box("Hanger", x, -0.129, top + 0.043, 0.106, 0.018, 0.058, P.Brass)
	box("Yoke", x, -0.146, top + 0.039, 0.128, 0.016, 0.044, P.Fin)
	box("Bogie", x, -0.139, h, TRUCK, 0.021, 0.048, P.Stainless)
	box("Isolator", x, -0.153, h, 0.134, 0.007, 0.028, P.Grate)
	for _, s in BOTH do
		local wheel = x + s * PIVOT
		box("Roller", wheel, -0.086, h, ROLLER * 2, 0.039, ROLLER * 2, P.Black, true)
		box("Bearing", wheel, -0.117, h, 0.044, 0.023, 0.044, P.Stainless, true)
		box("Pivot", wheel, -0.154, h, 0.030, 0.009, 0.030, P.Brass, true)
		box("Nut", wheel, -0.162, h, 0.016, 0.007, 0.016, P.Grate, true)
		box("Stud", x + s * 0.044, -0.158, top + 0.039, 0.014, 0.008, 0.014, P.Stainless, true)
	end
end

local function dog(box: Stock, x: number, top: number, s: number)
	local z = top + DRIVE + s * RADIUS
	local start = top + RUNNER + ROLLER
	-- Both risers sit outboard of the return strand. Only the jaws reach in.
	local jaw = z - 0.0165
	box("BeltDog", x, -0.165, (start + jaw) / 2, 0.063, 0.017, jaw - start, P.Fin)
	box("Clamp", x, -0.161, z, 0.135, 0.027, 0.033, P.Brass)
	box("Backing", x, -0.1125, z, 0.117, 0.008, 0.022, P.Grate)
	for _, f in BOTH do
		box("Jaw", x, -BELT_DEPTH, z + f * (BELT / 2 + 0.0035), 0.117, 0.031, 0.007, P.Fin)
		box("Setscrew", x + f * 0.049, -0.178, z, 0.012, 0.007, 0.012, P.Stainless, true)
	end
end

local function faceplate(
	box: Stock,
	s: number,
	f: number,
	edge: number,
	top: number,
	extension: number,
	section: typeof(STANDARD)
)
	local center, width = edge + s * (0.944 + extension / 2), 1.747 + extension
	local seam = 1.0155
	local plate = section.core + section.fold / 2
	local trim = section.core + section.fold + 0.002
	for _, limits in { { 0.115, seam - 0.0115 }, { seam + 0.0115, top - 0.04 } } do
		local a, b = limits[1], limits[2]
		box("FoldedLeaf", center, f * plate, (a + b) / 2, width, section.fold, b - a, P.Fin)
		for i = 0, 4 do
			box("Comb", edge + s * (0.173 + i * 0.017), f * trim, (a + b) / 2, 0.007, 0.004, b - a - 0.080, P.Grate)
		end
	end
	box("GuideStripe", center, f * plate, seam, width, section.fold, 0.009, P.Brass)
	box("Kick", center, f * plate, 0.059, width, section.fold, 0.091, P.Black)
	box("Toe", center, f * trim, 0.018, width, 0.004, 0.010, P.Stainless)
	box(
		"Stile",
		edge + s * 0.043,
		f * plate,
		(top - SHOE + SILL_GAP) / 2,
		0.042,
		section.fold,
		top - SHOE - SILL_GAP,
		P.Brass
	)
	box("InsetLight", edge + s * 0.043, f * trim, 1.16, 0.007, 0.004, 0.595, P.Glow)
	box("DirectionField", edge + s * 0.449, f * trim, 1.412, 0.233, 0.004, 0.132, P.Grate)
	for _, step in BOTH do
		for _, arm in BOTH do
			local stroke = box(
				"Chevron",
				edge + s * (0.449 + step * 0.032),
				f * (trim + 0.004),
				1.412 + arm * 0.018,
				0.050,
				0.004,
				0.009,
				P.Ceramic
			)
			stroke.CFrame *= CFrame.Angles(0, 0, -arm * s * math.pi / 4)
		end
	end
end

local function moving(m: Model, root: BasePart, at: Site, pose: CFrame)
	root.PivotOffset = root.CFrame:ToObjectSpace(at.origin * pose)
	m.PrimaryPart = root
	m:SetAttribute(Door.Attr.Open, pose)
end

local function leaf(portal: Model, at: Site, s: number)
	local m = N.model(portal, if s < 0 then Door.Name.Left else Door.Name.Right)
	local box = stock(m, at, false)
	local top = at.height
	local edge = s * TRAVEL
	local extension = if L.single(at.run) then L.HalfClear else 0
	local length = WIDTH - SEAL + extension
	local x = edge + s * (SEAL + length / 2)
	local h = top - SHOE - SILL_GAP
	box("Core", x, 0, SILL_GAP + h / 2, length, 2 * at.section.core, h, P.Grate)
	box("ContactStrip", edge + s * SEAL / 2, 0, SILL_GAP + h / 2, SEAL, 1.7 * at.section.core, h, P.Black)
	local root = box("SuspensionBar", x, 0, top - SHOE / 2, length, 2 * at.section.shoe, SHOE, P.Stainless)
	for _, f in BOTH do
		faceplate(box, s, f, edge, top, extension, at.section)
	end
	carriage(box, edge + s * LEAD, top)
	local tail = edge + s * (TAIL + extension)
	carriage(box, tail, top)
	dog(box, tail, top, s)
	moving(m, root, at, CFrame.new(x / SCALE, 0, 0))
end

local function pulley(portal: Model, at: Site, x: number)
	local m = N.model(portal, if x < 0 then Door.Name.LeftPulley else Door.Name.RightPulley)
	local box = stock(m, at, false)
	local z = at.height + DRIVE
	local rim = 2 * RADIUS + BELT
	local root = box("Sheave", x, -BELT_DEPTH, z, rim, 0.031, rim, P.Black, true)
	box("Flange", x, -0.151, z, 2 * RADIUS, 0.007, 2 * RADIUS, P.Stainless, true)
	box("Hub", x, -0.159, z, 0.041, 0.009, 0.041, P.Brass, true)
	box("Key", x, -0.168, z + RADIUS / 4, 0.009, 0.009, 0.019, P.Grate)
	-- The gallery has the opposite clamp arrangement. Reverse the shaft
	-- axis so the lower strand drives the left carriage towards the centre.
	local pose = CFrame.new(x / SCALE, z / SCALE, BELT_DEPTH / SCALE) * CFrame.Angles(0, math.pi, 0)
	moving(m, root, at, pose)
end

local function motor(box: Stock, axis: number, top: number)
	local z = top + DRIVE
	local x = axis - 0.321
	box("GearCase", axis - 0.13275, -0.063, z, 0.1295, 0.090, 0.122, P.Fin)
	box("GearHub", axis - 0.132, -0.115, z, 0.096, 0.014, 0.096, P.Stainless, true)
	box("GearCover", axis - 0.132, -0.128, z, 0.074, 0.012, 0.074, P.Grate, true)
	box("Motor", x, -0.100, z, 0.247, 0.164, 0.119, P.Grate)
	box("StatorBand", x + 0.067, -0.100, z, 0.025, 0.171, 0.126, P.Brass)
	for i = 0, 8 do
		box("CoolingFin", x - 0.089 + i * 0.015, -0.187, z, 0.007, 0.010, 0.095, P.Stainless)
	end
	for _, s in BOTH do
		box("Foot", x + s * 0.081, -0.100, z - 0.072, 0.042, 0.164, 0.025, P.Fin)
		box("Bolt", x + s * 0.081, -0.187, z - 0.072, 0.013, 0.010, 0.013, P.Stainless, true)
	end
	box("Gland", axis - 0.036, -0.068, top + 0.043, 0.072, 0.100, 0.064, P.Grate)
	for i, finish in { P.Black, P.Brass, P.Fin } do
		local level = top + 0.015 + i * 0.013
		local start = x + (i - 2) * 0.013
		local stop = axis - 0.072
		local base = z - 0.0595
		box("Lead", start, -0.085, (base + level + 0.005) / 2, 0.010, 0.010, base - level - 0.005, finish)
		box("Loom", (start - 0.005 + stop) / 2, -0.085, level, stop - start + 0.005, 0.010, 0.010, finish)
	end
end

local function drive(portal: Model, at: Site, box: Stock, center: number, span: number)
	local top = at.height
	local z = top + DRIVE
	local pan = top + 0.028
	local upper = top + L.Drive - CAP
	local mid = if L.single(at.run) then -L.HalfClear else 0
	box("DrivePan", center, (LINER - 0.018) / 2, (pan + upper) / 2, span, LINER + 0.018, upper - pan, P.Fin)
	if at.section == SLIM then
		local inner = at.section.inner
		box("Return", center, (LINER + inner) / 2, (pan + top) / 2, span, LINER - inner, pan - top, P.Grate)
	end
	box("Saddle", mid, -0.060, top + RUNNER - 0.0225, 2 * AXIS, 0.084, 0.027, P.Grate)
	box("Runner", mid, -0.086, top + RUNNER - 0.0045, 2 * AXIS, 0.026, 0.009, P.Stainless)
	motor(box, mid - AXIS, top)
	for _, s in BOTH do
		local axle = mid + s * AXIS
		box("Mount", axle, -0.061, z, 0.136, 0.086, 0.118, P.Grate)
		box("Spindle", axle, -0.11025, z, 0.033, 0.0125, 0.033, P.Stainless, true)
		box("Belt", mid, -BELT_DEPTH, z + s * RADIUS, 2 * AXIS, 0.031, BELT, P.Black)
		local stop = if L.single(at.run) and s > 0
			then L.HalfClear - LEAD + TRUCK / 2
			else mid + s * (TRAVEL + TAIL + TRUCK / 2)
		local roller = top + RUNNER + ROLLER
		box("Snubber", stop + s * 0.017, -0.130, roller, 0.034, 0.053, 0.039, P.Black)
		box("Stop", stop + s * 0.056, -0.095, roller, 0.044, 0.154, 0.054, P.Fin)
		pulley(portal, at, axle)
	end
end

local function fascia(m: Model, at: Site, box: Stock, f: number, left: number, right: number)
	local top = at.height
	local z = top + (L.Drive - CAP + LIP) / 2
	local width, center = left + right, (right - left) / 2
	box("Cassette", center, f * (FACE - COVER / 2), z, width, COVER, L.Drive - CAP - LIP, P.Grate)
	box("Seam", center, f * (FACE + 0.003), top + LIP, width, 0.006, 0.006, P.Brass)
	for _, s in BOTH do
		local edge = if s < 0 then left else right
		for k = 1, math.min(19, math.floor((edge - JAMB) / 0.025)) do
			box("Vent", s * (edge - k * 0.025), f * (FACE + 0.003), z, 0.011, 0.006, 0.099, P.Black)
		end
	end
	-- On the stair rest the flush sensor fits between the sill and deck.
	local stair = at.yaw == STAIR_YAW
	local body = if stair then 0.006 else 0.062
	local glass = if stair then 0.006 else 0.024
	local lens = if stair then 0.005 else 0.010
	local front = FACE + body + glass
	box("Sensor", 0, f * (FACE + body / 2), z, 0.352, body, 0.129, P.Fin)
	local aperture = if stair then front - glass / 2 else FACE + 0.074
	box("Aperture", 0, f * aperture, z, 0.287, glass, 0.105, P.Black)
	box("Ready", 0, f * (front + 0.003), z - 0.032, 0.046, 0.006, 0.006, P.Glow)
	for _, s in BOTH do
		box("Lens", s * 0.074, f * (front + lens / 2), z + 0.009, 0.046, lens, 0.046, P.Fin, true)
	end
	wayfinding(m, at, box, f)
end

local function stairApproach(portal: Model, line: number)
	local plan = N.Plan
	local flights = Deck.flights(
		plan.landing,
		plan.stairs,
		plan.walkwayLevels.top,
		Kit.Plan.STAIR_RISER * SCALE,
		Kit.Plan.CLEAR_AISLE * SCALE
	)
	local upper, lower = flights[3], flights[4]
	local lengths = Vector3.new(line - upper.finish, lower.start - line, lower.finish - lower.start)
	portal:SetAttribute(Door.Attr.Stair, lengths / SCALE)
	portal:SetAttribute(Door.Attr.Rise, (lower.top - lower.bottom) / SCALE)
end

local function crossing(parent: Model, at: Site)
	local portal = N.model(parent, at.gate.code)
	portal.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local fixed = N.model(portal, "Fixed")
	local wall, box = stock(fixed, at, true), stock(fixed, at, false)
	local left, right = L.header(at.run, -1), L.header(at.run, 1)
	local center, span = (right - left) / 2, left + right
	local cap = wall("Cap", center, 0, at.height + L.Drive - CAP / 2, span, FACE * 2, CAP, P.Grate)
	wall(
		"Girder",
		center,
		(LINER + FACE - COVER) / 2,
		at.height + (L.Drive - CAP) / 2,
		span,
		FACE - COVER - LINER,
		L.Drive - CAP,
		P.Grate
	)
	cap.PivotOffset = cap.CFrame:ToObjectSpace(at.origin)
	portal.PrimaryPart = cap
	local single = L.single(at.run)
	local cover = N.model(fixed, "Fascia")
	local trim = stock(cover, at, false)
	for _, s in BOTH do
		pocket(wall, box, s, at)
		fascia(cover, at, trim, s, left, right)
		if not single or s < 0 then
			leaf(portal, at, s)
		end
		box(
			"EndCap",
			s * ((if s < 0 then left else right) - 0.008),
			-(FACE - COVER + 0.018) / 2,
			at.height + (L.Drive - CAP) / 2,
			0.016,
			FACE - COVER - 0.018,
			L.Drive - CAP,
			P.Grate
		)
	end
	drive(portal, at, box, center, span)
	Kit.structural(fixed)
	-- Lock the casing first so each shadowless lamp remains editable.
	for _, f in BOTH do
		local wash = trim("Wash", 0, f * (FACE - COVER / 2), at.height + LIP / 2, L.HalfClear * 2, COVER, LIP, P.Glow)
		Kit.light(wash, Lighting.Preset.dock)
	end
	if single then
		portal:SetAttribute(Door.Attr.Single, true)
	end
	if at.yaw == STAIR_YAW then
		stairApproach(portal, at.run.line)
	elseif at.gate.floor == 0 and (at.run == Crossings.north or at.run == Crossings.south) then
		-- A player can turn directly from the longitudinal aisle into the opening.
		local aisle = N.Plan.primary[if at.run == Crossings.north then 2 else 1]
		portal:SetAttribute(Door.Attr.TurnDepth, (at.run.line - aisle[1]) / SCALE)
	end
	portal:SetAttribute(Door.Attr.Travel, (if single then TRAVEL + L.HalfClear else TRAVEL) / SCALE)
	portal:SetAttribute(Door.Attr.Clear, 2 * L.HalfClear / SCALE)
	portal:SetAttribute(Door.Attr.Radius, RADIUS / SCALE)
	portal:SetAttribute(Door.Attr.Enclosed, true)
	portal:AddTag(Door.Tag)
end

local function buildRun(parent: Model, run: L.Run, yaw: number)
	for _, gate in run.gates do
		local section = if run.alongU and gate.floor == 0 then SLIM else STANDARD
		local u, v = L.uv(run, gate.station, section.offset)
		crossing(parent, {
			run = run,
			gate = gate,
			yaw = yaw,
			height = gate.head - gate.floor,
			origin = N.cf(u, v, gate.floor, yaw),
			section = section,
		})
	end
end

local Doors = {}
function Doors.build(parent: Model)
	for _, run in L.runs do
		buildRun(parent, run, if run.alongU then 0 else 90)
	end
end

function Doors.extensions(parent: Model)
	for _, run in Crossings.runs do
		buildRun(parent, run, 90)
	end
	-- Rotate the complete south-sliding drive through a half turn. Keep
	-- station in world coordinates and swap the hall names with the faces.
	local stair = table.clone(Crossings.stair)
	stair.slideSouth = true
	stair.positive, stair.negative = stair.negative, stair.positive
	buildRun(parent, stair, STAIR_YAW)
end

return table.freeze(Doors)
