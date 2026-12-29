--!strict
-- Fixed GUST shell. Build into the package's Frame folder. U,V in metres,
-- h from the machine finish. The cap and BBQ mega-deck stay intact.
local N = require("./DataCentreNative")
local D = require("./DataCentreKitFrame")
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
	closed: boolean
)
	local points = {}
	for _, point in path do
		local x, y = N.xyz(point[1], point[2], 0)
		table.insert(points, { x, y })
	end
	local _, _, z0 = N.xyz(0, 0, lo)
	local _, _, z1 = N.xyz(0, 0, hi)
	Kit.run(parent, name, points, { across = width / SCALE, z0 = z0, z1 = z1 }, finish, { closed = closed })
end

-- Native wedge right angle at -Y,+Z. Put it at the re-entrant corner
-- between the rectangular centre and each wing, thickness along local X.
local function slab(parent: Instance, name: string, lo: number, hi: number, finish: Finish)
	local u, v = RING[3][1], RING[5][2]
	local a, b = RING[2][1], RING[4][2]
	N.box(parent, name, -a, -v, lo, a, v, hi, finish)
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

-- The south tangent carries the pier's actual grid address. The letter face
-- sits at the survey radius and the limestone backing keys into the shaft.
local function address(shaft: Model, u: number, v: number, radius: number)
	local line = D.IdType
	local width = 2 * line
	local thickness = D.IdFace - math.sqrt(radius ^ 2 - (width / 2) ^ 2)
	local height = line * Kit.Detail.SIGN_LEADING
	local plate = N.boxAt(
		shaft,
		"Address",
		u,
		v - D.IdFace + thickness / 2,
		D.IdHeight,
		width,
		thickness,
		height,
		0,
		P.Stone,
		DECOR
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = Kit.Detail.WORDMARK_PPS
	gui.LightInfluence = Kit.Detail.WORDMARK_LIGHT
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = shaft.Name
	label.Font = Kit.Detail.SIGN_FONT
	label.TextColor3 = P.Grate[2]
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
		address(shaft, u, v, radius)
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
		finish: Finish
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
			finish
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
	end
	-- Guard at the lounge edge. The façade's own glass remains behind the recess.
	part("GuardGlass", 0, -D.GuardInset, D.GuardFoot, D.GuardTop, w.width, D.GuardGlass, P.Glass)
	part("GuardPost", 0, -D.GuardInset, sill, D.GuardPostTop, D.GuardPostWidth, D.GuardPostDepth, P.Grate)
	local u, v = centre[1] - along[2] * D.GuardInset, centre[2] + along[1] * D.GuardInset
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
		local entry = inset(a, depth + D.TransomInset, -D.Reveal)
		if first == nil then
			firstHeader = entry
			first = start
		else
			table.insert(after, start)
			table.insert(headers, entry)
			liner(parent, after, headers)
		end
		reveal(parent, i, inset(mid, depth), direction, depth)
		headers = { inset(b, depth + D.TransomInset, D.Reveal) }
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

local function truss(parent: Instance, line: D.Member)
	local a, b = line.start, line["end"]
	local du, dv = b[1] - a[1], b[2] - a[2]
	-- Nest crossing flanges at distinct depths. Web ends bury into the chords.
	local inset = if du == 0 then D.Band / 2 else 0
	if not D.isMain(line.type) then
		inset += D.Band
	end
	local thickness = D.Chord - inset
	local bottom = LOW + SET + D.Chord / 2
	local top = HIGH - SET - D.Chord / 2
	beam(parent, "LowerChord", a, b, thickness, bottom - thickness / 2, bottom + thickness / 2, P.Grate)
	beam(parent, "UpperChord", a, b, thickness, top - thickness / 2, top + thickness / 2, P.Grate)
	local count = math.ceil(math.sqrt(du * du + dv * dv) / D.Panel)
	-- Tubular diagonals socket into the rectangular chords.
	for j = 1, count do
		local t0, t1 = (j - 1) / count, j / count
		N.tube(
			parent,
			"Web",
			a[1] + du * t0,
			a[2] + dv * t0,
			bottom,
			a[1] + du * t1,
			a[2] + dv * t1,
			top,
			D.Web / 2,
			FIXING,
			DECOR
		)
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

local function roof(parent: Instance)
	slab(parent, "Deckhead", HIGH, TOP, P.Charcoal)
	run(parent, "Collector", RING, D.Rim, LOW, HIGH, P.Grate, true)
	for _, line in L.truss_lines do
		if line.type ~= D.Collector then
			truss(parent, line)
		end
	end
	for _, r in L.hangers do
		N.box(parent, "HangerSeat", r[1], r[2], LOW - D.Band, r[3], r[4], L.heights.hangers[2], P.Brass, DECOR)
	end
	pickups(parent)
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
	for axis = 1, 2 do
		local max = if axis == 1 then RING[3][1] else RING[5][2]
		local cross = if axis == 1 then RING[5][2] else RING[3][1]
		local n = math.ceil(max / D.TilePitch) - 1
		for i = -n, n do
			local x = D.TilePitch * i
			local span = math.min(cross, cut - math.abs(x) - half)
			if axis == 1 then
				N.tube(parent, "JointU", x, -span, 0, x, span, 0, half, P.Concrete, DECOR)
			else
				N.tube(parent, "JointV", -span, x, 0, span, x, 0, half, P.Concrete, DECOR)
			end
		end
	end
end

-- Recessed white slots on either side of the core, facing the floor.
local function slots(parent: Instance)
	local cut = RING[3][1] + RING[4][2]
	local n = math.floor(RING[3][1] / D.DiffuserPitch)
	local function strip(u: number, a: number, b: number)
		N.boxAt(parent, "Housing", u, (a + b) / 2, HIGH - D.Band / 2, D.Rim, b - a, D.Band, 0, P.Grate, DECOR)
		N.boxAt(
			parent,
			"Diffuser",
			u,
			(a + b) / 2,
			HIGH - D.Band - D.Glass / 2,
			D.Pickup,
			b - a - D.Band,
			D.Glass,
			0,
			Kit.SeoulTowers.Finish.TowerWhite,
			DECOR
		)
	end
	for i = -n, n - 1 do
		local u = (i + 0.5) * D.DiffuserPitch
		local reach = math.min(RING[5][2], cut - math.abs(u)) - D.Rim
		if u >= L.core[1] - D.Rim and u <= L.core[3] + D.Rim then
			strip(u, -reach, L.core[2] - D.Rim)
			strip(u, L.core[4] + D.Rim, reach)
		else
			strip(u, -reach, reach)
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
					(dy == 0 and a[2] == anchor[2] and math.abs(u - w.target[1]) < (w.width + D.RibWidth) / 2)
					or (dx == 0 and a[1] == anchor[1] and math.abs(v - w.target[2]) < (w.width + D.RibWidth) / 2)
				then
					start = w.clear[2] + D.Reveal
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
