--!strict
-- Fixed GUST shell. Build into the package's Frame folder. U,V in metres,
-- h from the machine finish. The cap and BBQ mega-deck stay intact.
local N = require("./DataCentreNative")
local D = require("./DataCentreKitFrame")
local S = require("./DataCentreKitSuspension")
local Rooms = require("./DataCentreKitRooms")
local Kit, P, L = N.Kit, N.P, N.Plan
local SCALE = N.MetresPerStud
local FIXING = Kit.Room.Finish.Fixing
local DECK = Kit.DataCentre
local RING = L.perimeter
local LOW, HIGH = L.heights.trusses[1], L.heights.trusses[2]
local TOP = L.heights.posts[2]
-- Seat both transfer faces inside the junction slabs. Nest the crossing
-- flanges around one centre plane, with the spreaders full depth.
local SET = Kit.Detail.COPLANAR_SET * SCALE
local BASE = (Kit.Building.y0 + Kit.Plan.Z_DECK_TOP - DECK.MachineY) * SCALE + SET
local SLAB = (D.UpperSlab - DECK.MachineY) * SCALE - SET
local RING_REBATE = 3 * SET
local TURN = Kit.Building.yaw - Kit.GroundHall.yaw
local DECOR = table.freeze({ decor = true })
local Frame = {}

type Point = { number }
type Finish = N.Finish

local function run(
	parent: Instance,
	name: string,
	path: { Point },
	width: number,
	lo: number,
	hi: number,
	finish: Finish,
	closed: boolean,
	decor: boolean?
)
	local points = {}
	for _, point in path do
		local x, y = N.xyz(point[1], point[2], 0)
		table.insert(points, { x, y })
	end
	local _, _, z0 = N.xyz(0, 0, lo)
	local _, _, z1 = N.xyz(0, 0, hi)
	Kit.run(
		parent,
		name,
		points,
		{ across = width / SCALE, z0 = z0, z1 = z1 },
		finish,
		{ closed = closed, decor = decor }
	)
end

-- Stop the R finish exactly against the car's outer sill. Keep a continuous
-- bed underneath, clear of the parked car floor by one construction offset.
local function machineCentre(parent: Instance, a: number, v: number, finish: Finish)
	local r, lifts = DECK.LocalShaft, Kit.Lifts
	local door = lifts.Shuttle.doors
	local front = r[3] - (door.wall + lifts.CarGap) * SCALE
	local back = front - (door.depth - 2 * lifts.CarGap) * SCALE
	local centre, half = (r[2] + r[4]) / 2, door.size * SCALE / 2
	local south, north = centre - half, centre + half
	local base = -D.AccessDepth
	local bed = -lifts.CarFloorT * SCALE - SET
	N.box(parent, "MachineFloor", -a, -v, base, a, south, 0, finish)
	N.box(parent, "MachineFloor", -a, north, base, a, v, 0, finish)
	N.box(parent, "MachineFloor", -a, south, base, back, north, 0, finish)
	N.box(parent, "MachineFloor", front, south, base, a, north, 0, finish)
	N.box(parent, "ShuttleBed", back, south, base, front, north, bed, finish)
end

-- Native wedge right angle at -Y,+Z. Put it at the re-entrant corner
-- between the rectangular centre and each wing, thickness along local X.
local function slab(parent: Instance, name: string, lo: number, hi: number, finish: Finish)
	local u, v = RING[3][1], RING[5][2]
	local a, b = RING[2][1], RING[4][2]
	if name == "MachineFloor" then
		machineCentre(parent, a, v, finish)
	else
		N.box(parent, name, -a, -v, lo, a, v, hi, finish)
	end
	for _, sx in { -1, 1 } do
		N.box(parent, name, sx * a, -b, lo, sx * u, b, hi, finish)
		for _, sy in { -1, 1 } do
			local wedge = Instance.new("WedgePart")
			wedge.Name = name
			wedge.Size = Vector3.new(hi - lo, u - a, v - b) / SCALE
			local basis = CFrame.fromMatrix(Vector3.new(), -sx * sy * Vector3.yAxis, sx * Vector3.xAxis)
			wedge.CFrame = N.cf(sx * (a + u) / 2, sy * (b + v) / 2, (lo + hi) / 2) * basis
			Kit.finish(wedge, finish)
			wedge.Parent = parent
		end
	end
end

local function beam(
	parent: Instance,
	name: string,
	a: Point,
	b: Point,
	width: number,
	lo: number,
	hi: number,
	finish: Finish
)
	local dx, dy = b[1] - a[1], b[2] - a[2]
	local length = math.sqrt(dx * dx + dy * dy)
	N.boxAt(
		parent,
		name,
		(a[1] + b[1]) / 2,
		(a[2] + b[2]) / 2,
		(lo + hi) / 2,
		length,
		width,
		hi - lo,
		math.deg(math.atan2(dy, dx)),
		finish,
		DECOR
	)
end

-- Lower supports finish at different heights. Continue inside solid deck to
-- the cap, then spread in the overlapping slab band, clear of the exterior.
local function supports(parent: Instance)
	local c, s = SCALE * math.cos(math.rad(TURN)), SCALE * math.sin(math.rad(TURN))
	local head = (D.CapPostHead - DECK.MachineY) * SCALE
	local soffit = (Kit.Building.y0 + Kit.Plan.Z_SOFFIT - DECK.MachineY) * SCALE
	local function tie(x: number, y: number, perimeter: boolean)
		local u, v = c * x - s * y, s * x + c * y
		local tx, ty = D.foot(L.truss_lines, u, v, perimeter)
		local width = if perimeter then D.PostWidth * SCALE else D.Girder
		local bottom = if perimeter then head else soffit
		N.boxAt(
			parent,
			if perimeter then "PostShoe" else "HeadSeat",
			u,
			v,
			(bottom + BASE) / 2,
			width,
			width,
			BASE - bottom,
			TURN,
			P.Grate,
			DECOR
		)
		beam(parent, "Spreader", { u, v }, { tx, ty }, width, BASE, SLAB, P.Grate)
	end
	for _, headPosition in D.postHeads() do
		tie(headPosition[1], headPosition[2], true)
	end
	local function column(p: Point)
		tie(p[1] - Kit.Building.plateX, p[2] - Kit.Building.plateY, false)
	end
	for _, p in Kit.Plan.COLS do
		column(p)
	end
	column(Kit.Plan.CROSS)
end

local function transfer(parent: Instance)
	supports(parent)
	run(parent, "TransferRing", RING, D.Girder, BASE + RING_REBATE, SLAB - RING_REBATE, P.Grate, true)
	for _, line in L.truss_lines do
		if D.isMain(line.type) then
			local rebate = if line.type == D.PrimaryU then SET else 2 * SET
			beam(parent, "TransferGirder", line.start, line["end"], D.Girder, BASE + rebate, SLAB - rebate, P.Grate)
		end
	end
	-- Offset the four sides by half the section to reserve the full shaft.
	local core = L.corePolygon
	local path = {}
	local side = (Kit.Plan.CORE[3] - Kit.Plan.CORE[1]) * SCALE
	for i, p in core do
		local q = core[(i + 1) % #core + 1]
		table.insert(path, { p[1] + (p[1] - q[1]) * D.Rim / (2 * side), p[2] + (p[2] - q[2]) * D.Rim / (2 * side) })
	end
	run(parent, "ShaftTrim", path, D.Rim, BASE + RING_REBATE + SET, SLAB - RING_REBATE - SET, FIXING, true)
	run(parent, "ShaftHead", path, D.Rim, LOW, HIGH, FIXING, true)
	-- Buried rack seats stop at the access panel underside.
	for _, r in L.rows do
		N.box(parent, "EquipmentBearing", r[1], r[2], -D.Bed, r[3], r[4], -D.AccessDepth, P.Grate, DECOR)
	end
end

-- Limestone grid marker at the south survey face, dark inset marker at
-- the gallery. Both keys extend to the shaft behind the flutes.
local function address(shaft: Model, u: number, v: number, radius: number, gallery: boolean)
	local line = D.IdType
	local width = 2 * line
	local side = if gallery then D.walkFace(L.walkwayDecks, u, v) else -1
	local face = if gallery then radius + D.IdDatum else D.IdFace
	local level = if gallery then L.walkwayLevels.top + D.IdHeight else D.IdHeight
	local thickness = face - math.sqrt(radius ^ 2 - (width / 2) ^ 2)
	local height = line * Kit.Detail.SIGN_LEADING
	local centre = v + side * (face - thickness / 2)
	local plate = N.boxAt(
		shaft,
		if gallery then "GalleryAddress" else "Address",
		u,
		centre,
		level,
		width,
		thickness,
		height,
		0,
		if gallery then P.Grate else P.Stone,
		DECOR
	)
	N.boxAt(shaft, "Datum", u, centre, level - (height + D.IdDatum) / 2, width, thickness, D.IdDatum, 0, P.Brass, DECOR)
	local gui = Instance.new("SurfaceGui")
	gui.Face = if side > 0 then Enum.NormalId.Front else Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = Kit.Detail.WORDMARK_PPS
	gui.MaxDistance = math.max(table.unpack(L.grid.spans)) * 2 / SCALE
	gui.LightInfluence = Kit.Detail.WORDMARK_LIGHT
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = shaft.Name
	label.Font = Kit.Detail.SIGN_FONT
	label.TextColor3 = if gallery then P.Ceramic[2] else P.Grate[2]
	Kit.fitLine(label, math.round(line / SCALE * gui.PixelsPerStud), height / SCALE * gui.PixelsPerStud)
	label.Parent = gui
	gui.Parent = plate
end

local function columns(parent: Instance)
	local radius = Kit.Plan.COL_R * SCALE
	for _, pier in L.circles do
		local u, v, r = pier[1] :: number, pier[2] :: number, pier[3] :: number
		local shaft = N.model(parent, pier[4] :: string)
		N.cylinder(shaft, "Plinth", u, v, SLAB - SET, D.FootTop, r, FIXING)
		N.cylinder(shaft, "FootBand", u, v, D.FootTop, D.StoneStart, r, P.Brass)
		N.cylinder(shaft, "Pier", u, v, D.StoneStart, D.StoneEnd, radius, P.Stone)
		N.cylinder(shaft, "HeadBand", u, v, D.StoneEnd, D.CapitalBase, r, P.Brass)
		N.cylinder(shaft, "Collar", u, v, D.CapitalBase, D.CapitalTop, r, FIXING)
		local orbit = radius + D.FluteStandOff
		for j = 0, D.FluteCount - 1 do
			local angle = j * 2 * math.pi / D.FluteCount
			N.boxAt(
				shaft,
				"Flute",
				u + orbit * math.cos(angle),
				v + orbit * math.sin(angle),
				(D.FluteStart + D.FluteEnd) / 2,
				D.FluteDepth,
				D.FluteWidth,
				D.FluteEnd - D.FluteStart,
				math.deg(angle),
				P.Grate,
				DECOR
			)
		end
		-- Stepped head and a narrow joint at the suspended floor line.
		local joint = D.DrumJoint
		local floor = L.walkwayLevels.top
		N.cylinder(shaft, "SkirtRing", u, v, D.StoneStart, D.StoneStart + joint, r - SET, P.Grate, DECOR)
		N.cylinder(shaft, "DrumSeam", u, v, floor - joint, floor, r - SET, P.Fin, DECOR)
		N.cylinder(shaft, "CapitalLip", u, v, D.StoneEnd - joint, D.StoneEnd, r - SET, P.Grate, DECOR)
		address(shaft, u, v, radius, false)
		address(shaft, u, v, radius, true)
	end
end

-- A surround returns through the service pocket to the façade liner. The
-- clear collision pane leaves the existing tower glass as the visible skin.
local function reveal(parent: Instance, i: number, centre: Point, along: Point, depth: number)
	local w = L.windows[i]
	local sill, head = w.clear[1], w.clear[2]
	local half = w.width / 2
	local yaw = L.cafes[i].yaw
	local function part(
		name: string,
		x: number,
		y: number,
		lo: number,
		hi: number,
		width: number,
		d: number,
		finish: Finish,
		opts: N.Options?
	)
		N.boxAt(
			parent,
			name,
			centre[1] + along[1] * x + along[2] * y,
			centre[2] + along[2] * x - along[1] * y,
			(lo + hi) / 2,
			width,
			d,
			hi - lo,
			yaw,
			finish,
			opts
		)
	end
	part("Apron", 0, D.Wall / 2, 0, D.SkirtTop, w.width, D.Wall, P.Grate)
	part("Spandrel", 0, D.Wall / 2, D.SkirtTop, sill - D.Reveal, w.width, D.Wall, P.Stone)
	part("Lintel", 0, D.Wall / 2, head + D.Reveal, TOP, w.width, D.Wall, P.Stone)
	part("Sill", 0, depth / 2, sill - D.Reveal, sill, w.width, depth, P.Oak)
	part("Head", 0, depth / 2, head, head + D.Reveal, w.width, depth, FIXING)
	local back = depth - D.Wall
	for _, side in { -1, 1 } do
		part(
			"Jamb",
			side * (half + D.Reveal / 2),
			D.Wall + back / 2,
			sill - D.Reveal,
			head + D.Reveal,
			D.Reveal,
			back,
			FIXING
		)
		-- A shadow joint separates the oak casing from the reveal.
		-- The projecting bronze arris protects the outer corner.
		local x = side * (half + SET + D.CasingWidth / 2)
		local base = L.walkwayLevels.top
		part("Casing", x, -D.CasingDepth / 2, base, base + D.CasingHeight, D.CasingWidth, D.CasingDepth, P.Oak, DECOR)
		part(
			"Arris",
			x + side * (D.CasingWidth - D.Glass) / 2,
			-D.CasingDepth - D.Glass / 2,
			base,
			base + D.CasingHeight,
			D.Glass,
			D.Glass,
			P.Fin,
			DECOR
		)
	end
	local clear = w.width + 2 * SET
	part("Valance", 0, -D.CasingInset / 2, head, head + D.Reveal, clear, D.CasingInset, P.Grate, DECOR)
	local strip = L.walkwayLevels.top + D.HeadStripLevel
	part(
		"RevealLight",
		0,
		D.HeadInset,
		strip - D.HeadDrop / 2,
		strip + D.HeadDrop / 2,
		w.width,
		D.HeadStrip,
		P.Glow,
		DECOR
	)
	-- Guard at the lounge edge. The façade's own glass remains behind the recess.
	part("GuardGlass", 0, -D.GuardInset, D.GuardFoot, D.GuardTop, w.width, D.GuardGlass, P.Glass)
	part("GuardPost", 0, -D.GuardInset, sill + D.Shoe, D.GuardPostTop, D.GuardPostWidth, D.GuardPostDepth, P.Grate)
	-- Capture the glass toe in a continuous channel. Independent pads
	-- straddle the upright below the handrail without a second glass skin.
	local toe = D.GuardPostDepth + 2 * SET
	part("GlassShoe", 0, -D.GuardInset, sill, sill + D.Shoe, clear, toe, P.Grate, DECOR)
	for _, z in { sill + D.Shoe + D.Clip, D.GuardTop - D.Clip } do
		part("GlassClamp", 0, -D.GuardInset, z - D.Clip / 2, z + D.Clip / 2, 2 * D.Clip, toe, P.Stainless, DECOR)
	end
	local u, v = centre[1] - along[2] * D.GuardInset, centre[2] + along[1] * D.GuardInset
	for _, side in { -1, 1 } do
		local du, dv = side * along[1], side * along[2]
		N.tube(
			parent,
			"RailSocket",
			u + du * (half - D.Clip),
			v + dv * (half - D.Clip),
			D.RailHeight,
			u + du * (half + SET),
			v + dv * (half + SET),
			D.RailHeight,
			D.Shoe,
			P.Fin,
			DECOR
		)
	end
	N.tube(
		parent,
		"WindowRail",
		u - along[1] * half,
		v - along[2] * half,
		D.RailHeight,
		u + along[1] * half,
		v + along[2] * half,
		D.RailHeight,
		D.RailRadius,
		P.Brass
	)
	part("Outlook", 0, depth - D.Glass / 2, sill, head, w.width, D.Glass, P.Invisible)
end

local function liner(parent: Instance, path: { Point }, runs: { Point })
	run(parent, "Skirt", path, D.Wall, 0, D.SkirtTop, P.Grate, false)
	run(parent, "Liner", path, D.Wall, D.SkirtTop, TOP, P.Stone, false)
	local head = D.Transoms[#D.Transoms]
	run(parent, "Header", runs, D.TransomDepth, head[1], head[2], P.Stainless, false)
	-- Interpolate corresponding mitres. At each free end, push along
	-- the wall normal only so the rails stop against the oak casing.
	local function course(inset: number, endSeat: number): { Point }
		local points = {}
		local t = (D.Wall / 2 + inset) / (D.Wall / 2 + D.TransomInset)
		for i, p in runs do
			local q = path[i]
			if i == 1 or i == #runs then
				local step = if i == 1 then 1 else -1
				local nextPoint = runs[i + step]
				local dx, dy = nextPoint[1] - p[1], nextPoint[2] - p[2]
				local length = math.sqrt(dx * dx + dy * dy)
				local d = step * (inset - D.TransomInset) / length
				table.insert(points, { p[1] - dy * d - dx * endSeat / length, p[2] + dx * d - dy * endSeat / length })
			else
				table.insert(points, { q[1] + t * (p[1] - q[1]), q[2] + t * (p[2] - q[2]) })
			end
		end
		return points
	end
	run(
		parent,
		"BaffleBed",
		course(D.BaffleInset, SET),
		D.BaffleDepth,
		D.SkirtTop,
		D.SkirtTop + D.BaffleHeight,
		P.Grate,
		false,
		true
	)
	local louvres = course(D.BladeInset + SET, 0)
	for j = 0, D.BladeCount - 1 do
		local z = D.BladeStart + j * D.BladePitch
		local lo = z - D.BladeHeight / 2
		if z > L.walkwayLevels.top then
			lo = math.max(lo, L.walkwayLevels.top + SET)
		end
		run(parent, "Louvre", louvres, D.BladeDepth, lo, z + D.BladeHeight / 2, FIXING, false, true)
	end
end

local function walls(parent: Instance)
	local path = D.wallPath(RING, D.Wall / 2)
	local rail = D.wallPath(RING, -D.TransomInset)
	local headers = {}
	local firstHeader: Point? = nil
	local after = {}
	local first: Point? = nil
	for i, w in L.windows do
		local a, b = w.opening[1], w.opening[2]
		local direction = { (b[1] - a[1]) / w.width, (b[2] - a[2]) / w.width }
		local mid = { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 }
		local anchor = L.cafes[i].anchor
		local depth = (mid[1] - anchor[1]) * direction[2] - (mid[2] - anchor[2]) * direction[1]
		local function inset(p: Point, d: number, trim: number?): Point
			local offset = trim or 0
			return { p[1] - d * direction[2] + offset * direction[1], p[2] + d * direction[1] + offset * direction[2] }
		end
		local start = inset(a, depth - D.Wall / 2)
		local entry = inset(a, depth + D.TransomInset, -D.CasingWidth)
		if first == nil then
			firstHeader = entry
			first = start
		else
			table.insert(after, start)
			table.insert(headers, entry)
			liner(parent, after, headers)
		end
		reveal(parent, i, inset(mid, depth), direction, depth)
		headers = { inset(b, depth + D.TransomInset, D.CasingWidth) }
		after = { inset(b, depth - D.Wall / 2) }
		local edge = if direction[1] > 0 then 1 elseif direction[2] > 0 then 3 elseif direction[1] < 0 then 5 else 7
		local nextBay = L.cafes[i % #L.cafes + 1]
		if nextBay.yaw ~= L.cafes[i].yaw then
			table.insert(headers, rail[edge + 1])
			table.insert(headers, rail[(edge + 1) % #rail + 1])
			table.insert(after, path[edge + 1])
			table.insert(after, path[(edge + 1) % #path + 1])
		end
	end
	assert(first ~= nil, "Frame missing window layout")
	table.insert(after, first)
	assert(firstHeader ~= nil, "Frame missing transom return")
	table.insert(headers, firstHeader)
	liner(parent, after, headers)
end

-- Steel saddle and cross pin at a lower web joint. Centre both on the
-- panel node. Pins are horizontal, perpendicular to the chord axis.
local function saddle(parent: Instance, u: number, v: number, alongU: boolean)
	local depth = D.ChordWidth + 2 * D.Ear
	local reach = depth / 2 + D.Stud
	local x, y = if alongU then 0 else reach, if alongU then reach else 0
	local h = D.LowerChord
	N.boxAt(parent, "Saddle", u, v, h, D.Socket, depth, D.Chord + 2 * D.Band, if alongU then 0 else 90, FIXING, DECOR)
	N.tube(parent, "CrossPin", u - x, v - y, h, u + x, v + y, h, D.Stud, P.Brass, DECOR)
end

local function truss(parent: Instance, line: D.Member)
	local a, b = line.start, line["end"]
	local du, dv = b[1] - a[1], b[2] - a[2]
	-- Nest crossing flanges at distinct depths. Web ends bury into the chords.
	local half = D.Chord / 2 - (if du == 0 then SET else 0)
	local bottom, top = D.LowerChord, D.UpperChord
	beam(parent, "LowerChord", a, b, D.ChordWidth, bottom - half, bottom + half, P.Grate)
	beam(parent, "UpperChord", a, b, D.ChordWidth, top - half, top + half, P.Grate)
	local span = math.sqrt(du * du + dv * dv)
	local count = math.max(2, math.round(span / D.Panel))
	-- Stop each square web inside its chord. The horizontal projection
	-- of a half-section leaves the next web its own bearing face.
	local rise = top - bottom
	local pitch = span / count
	local seat = D.Diagonal / 2 * rise / math.sqrt(pitch * pitch + rise * rise) + SET
	local fraction = seat / pitch
	for j = 1, count do
		local t0, t1 = (j - 1 + fraction) / count, (j - fraction) / count
		local lift = (top - bottom) * fraction
		N.segment(
			parent,
			"Web",
			a[1] + du * t0,
			a[2] + dv * t0,
			bottom + lift,
			a[1] + du * t1,
			a[2] + dv * t1,
			top - lift,
			D.Diagonal,
			FIXING,
			DECOR
		)
		if D.isMain(line.type) and j % 2 == 0 and j < count then
			saddle(parent, a[1] + du * j / count, a[2] + dv * j / count, dv == 0)
		end
		bottom, top = top, bottom
	end
end

-- Group rods on transverse channels between the collectors. Turn a channel
-- alongside the shaft rather than spanning its keep-out. The apron joins
-- the same grid. Centre crossing channels on a common bearing axis.
local function pickups(parent: Instance)
	local us, vs = {}, {}
	local cut = RING[3][1] + RING[4][2]
	for _, p in L.walkwayPins do
		if p[2] < L.core[2] or p[2] > L.core[4] then
			table.insert(vs, p[2])
		else
			table.insert(us, p[1])
		end
	end
	table.insert(vs, DECK.LocalApron[4])
	-- Adjacent pickup lanes share one flange where their widths overlap.
	local function channels(axes: { number }, alongU: boolean)
		table.sort(axes)
		local first = axes[1]
		for i, last in axes do
			if i == #axes or axes[i + 1] - last > D.Pickup then
				local axis = (first + last) / 2
				local reach = math.min(if alongU then RING[3][1] else RING[5][2], cut - math.abs(axis))
				local a = if alongU then { -reach, axis } else { axis, -reach }
				local b = if alongU then { reach, axis } else { axis, reach }
				local inset = if alongU then 0 else D.Band / 2
				beam(
					parent,
					"Channel",
					a,
					b,
					D.Pickup + last - first,
					LOW + 2 * SET + inset,
					LOW + D.PinSeat + SET + D.Band / 2 - inset,
					FIXING
				)
				first = axes[i + 1]
			end
		end
	end
	channels(us, false)
	channels(vs, true)
end

-- A pair of channels per canopy bridges the perimeter collector to
-- the first main truss, extending past it for any inboard rod.
local function canopyBearers(parent: Instance)
	for i, cafe in L.cafes do
		local a = cafe.anchor
		local yaw = math.rad(cafe.yaw)
		local c, s = math.cos(yaw), math.sin(yaw)
		local grid = if math.abs(c) > math.abs(s) then L.grid.V else L.grid.U
		local edge = math.abs(a[2] * c - a[1] * s) - grid[#grid]
		for _, raft in Rooms.Rafts[i] do
			local pins = Rooms.canopyPins(raft)
			for j = 2, #pins, 2 do
				local pin = pins[j]
				local reach = math.max(edge, pin.y + D.CanopyBeam / 2)
				local x, y = a[1] + pin.x * c, a[2] + pin.x * s
				beam(
					parent,
					"RaftBearer",
					{ x - s * D.Rim / 2, y + c * D.Rim / 2 },
					{ x - s * reach, y + c * reach },
					D.CanopyBeam,
					LOW,
					D.LowerChord,
					P.Grate
				)
			end
		end
	end
end

local function roof(parent: Instance)
	slab(parent, "Deckhead", HIGH, TOP, P.Charcoal)
	run(parent, "Collector", RING, D.Rim, LOW, HIGH, P.Grate, true)
	for _, line in L.truss_lines do
		if line.type ~= D.Collector then
			truss(parent, line)
		end
	end
	for _, r in L.hangers do
		-- One arm from the centreline to each cast hanger head. The outer
		-- lip on the head receives the end face of the arm.
		local side = math.sign(r[1] + r[3])
		local span = S.CrossheadSpan - SET
		N.boxAt(
			parent,
			"HangerSeat",
			side * span / 2,
			(r[2] + r[4]) / 2,
			S.CrossheadLift,
			span,
			S.CrossheadDepth,
			S.CrossheadHeight,
			0,
			P.Grate,
			DECOR
		)
	end
	pickups(parent)
	canopyBearers(parent)
end

-- Wind bracing lives in the solid chamfer pockets, away from all five bays.
local function brace(parent: Instance)
	run(parent, "DeckTie", RING, D.Web, -D.Bed, -D.AccessDepth, FIXING, true)
	for i = 2, #RING, 2 do
		local a, b = RING[i], RING[i % #RING + 1]
		for _, p in { a, b } do
			N.cylinder(parent, "EdgeBearing", p[1], p[2], SLAB - RING_REBATE, LOW, D.Rim / 2, P.Grate)
		end
		local u, v = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local x, y = math.sign(u) * D.Band, math.sign(v) * D.Band
		for _, p in { a, b } do
			N.segment(parent, "Chevron", p[1] + x, p[2] + y, -D.Bed, u + x, v + y, LOW, D.Web, FIXING, DECOR)
		end
	end
end

-- Cross-aisle panel joints, clipped to the same four chamfers as the slab.
-- Round joint beads sit half-buried in the access panels.
local function joints(parent: Instance)
	local cut = RING[3][1] + RING[4][2]
	local half = Kit.Detail.SEAM_W * SCALE / 4
	local shaft = DECK.LocalShaft
	for axis = 1, 2 do
		local other = 3 - axis
		local max = if axis == 1 then RING[3][1] else RING[5][2]
		local cross = if axis == 1 then RING[5][2] else RING[3][1]
		local n = math.ceil(max / D.TilePitch) - 1
		for i = -n, n do
			local x = D.TilePitch * i
			local span = math.min(cross, cut - math.abs(x) - half)
			local function bead(lo: number, hi: number)
				if axis == 1 then
					N.tube(parent, "JointU", x, lo, 0, x, hi, 0, half, P.Concrete, DECOR)
				else
					N.tube(parent, "JointV", lo, x, 0, hi, x, 0, half, P.Concrete, DECOR)
				end
			end
			if x + half > shaft[axis] and x - half < shaft[axis + 2] then
				bead(-span, shaft[other])
				bead(shaft[other + 2], span)
			else
				bead(-span, span)
			end
		end
	end
end

-- Recessed white slots on either side of the core, facing the floor.
local function slots(parent: Instance)
	local cut = RING[3][1] + RING[4][2]
	local n = math.floor((RING[5][2] - D.Rim) / D.DiffuserPitch)
	local function strip(v: number, a: number, b: number)
		local u, length = (a + b) / 2, b - a
		N.boxAt(parent, "Housing", u, v, D.HousingHeight, length, D.HousingWidth, D.HousingDepth, 0, P.Grate, DECOR)
		N.boxAt(
			parent,
			"Diffuser",
			u,
			v,
			D.DiffuserHeight,
			length - D.Band,
			D.Aperture,
			D.Lens,
			0,
			Kit.SeoulTowers.Finish.TowerWhite,
			DECOR
		)
		-- Keep the lens bright directly underneath, but shield eyes
		-- looking across the gallery from the grazing neon edge.
		local lo = D.DiffuserHeight - D.Lens / 2 - D.ShadeDrop
		local hi = D.HousingHeight - D.HousingDepth / 2
		local width = (D.HousingWidth - D.Aperture) / 2
		for _, side in { -1, 1 } do
			N.boxAt(
				parent,
				"GlareShield",
				u,
				v + side * (D.Aperture + width) / 2,
				(lo + hi) / 2,
				length,
				width,
				hi - lo,
				0,
				P.Fin,
				DECOR
			)
		end
	end
	for i = -n, n do
		local v = i * D.DiffuserPitch
		local reach = math.min(RING[3][1], cut - math.abs(v) - D.HousingWidth / 2) - D.Rim / 2
		local west, east = D.coreCut(L.corePolygon, v)
		if west < east then
			strip(v, -reach, west - SET)
			strip(v, east + SET, reach)
		else
			strip(v, -reach, reach)
		end
	end
end

-- Fins align to the wall segments and turn independently at the chamfers.
-- Trim their lower ends over the glazed bays to leave the full clear opening.
local function register(parent: Instance)
	for i, a in RING do
		local b = RING[i % #RING + 1]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local length = math.sqrt(dx * dx + dy * dy)
		local yaw = math.deg(math.atan2(dy, dx))
		local count = math.round(length / D.RibPitch)
		for j = 1, count do
			local t = (j - 0.5) / count
			local u, v = a[1] + dx * t, a[2] + dy * t
			local start = D.RibStart
			for index, w in L.windows do
				local anchor = L.cafes[index].anchor
				if
					(
						dy == 0
						and a[2] == anchor[2]
						and math.abs(u - w.target[1]) < (w.width + D.RibWidth) / 2 + D.CasingWidth
					)
					or (
						dx == 0
						and a[1] == anchor[1]
						and math.abs(v - w.target[2]) < (w.width + D.RibWidth) / 2 + D.CasingWidth
					)
				then
					start = L.walkwayLevels.top + D.CasingHeight
				end
			end
			N.boxAt(
				parent,
				"Rib",
				u - dy / length * D.RibInset,
				v + dx / length * D.RibInset,
				(start + D.RibEnd) / 2,
				D.RibWidth,
				D.RibDepth,
				D.RibEnd - start,
				yaw,
				P.Ceramic,
				DECOR
			)
		end
	end
	local path = D.wallPath(RING, -D.TransomInset)
	for _, band in D.Transoms do
		if band[1] < L.windows[1].clear[1] then
			run(parent, "Transom", path, D.TransomDepth, band[1], band[2], P.Stainless, true)
		end
	end
end

function Frame.build(parent: Instance)
	transfer(N.model(parent, "Transfer"))
	slab(parent, "MachineFloor", -D.AccessDepth, 0, P.Stone)
	columns(parent)
	joints(N.model(parent, "AccessPanels"))
	slots(N.model(parent, "Slots"))
	local shell = N.model(parent, "Shell")
	walls(shell)
	register(shell)
	brace(shell)
	roof(N.model(parent, "Roof"))
	Kit.structural(parent)
end

return table.freeze(Frame)
