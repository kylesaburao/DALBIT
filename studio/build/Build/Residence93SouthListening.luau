--!strict
-- Listening room from furnishing sheets 01 and 02. Enter past the fully
-- upholstered return. Main seating, stereo image and desk share one axis.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture").fitted
local D = require("./ResidenceSocialDecor").fitted
local A = require("./Residence93EastDetails")
local R = require("./Residence93")
local Attr = require("./Residence93Names").Attr
local Fit = require("./Residence93SouthFit")
local Desk = require("./Residence93SouthDeck")
local Plan = require("./Residence93Plan")
local Motion = require("./ResidenceDoorsPlan")
local P, BOTH, TRIM = N.P, Fit.both, Fit.decor
local K, M = N.Kit, N.MetresPerStud
local ROOM = R.Room.Listening
local TOP = Plan.rooms.Listening.ceiling
local WEST = Fit.wall("ListeningWest")
local EAST = Fit.wall("ListeningEast")
local ENTRY = Fit.wall("ListeningNorth")
local L, RIM = WEST.at + WEST.depth / 2, EAST.at - EAST.depth / 2
local FRONT = ENTRY.at - ENTRY.depth / 2
local REAR = Desk.v - Desk.depth / 2 - 1.875 -- clear performance strip
local RETURN = -37.5
local TOWER_V = Desk.v + 0.15
local SOFA_V = -38.13
local PAD_V = SOFA_V - K.Detail.SOFA_BACK_T * M / 2
local SUB = 1.44
local KEY = table.freeze({
	tower = "Floorstander",
	foot = "Granite",
	coupler = "Coupler",
	cabinet = "UpperCabinet",
	dome = "Dome",
	care = "RecordCare",
	shelves = "AcousticShelves",
	cleaner = "RecordCleaner",
	sofa = "SofaVolume",
	chaise = "ChaiseVolume",
	dial = "Dial",
})
-- Carry both wall bays and the work surface on the furniture registers.
local BINS = table.freeze({ u = -1.14, v = FRONT - 0.33, w = 2.22, d = 0.5, count = 4 })
local CONSOLE = table.freeze({ u = Desk.u, v = -Plan.faceV + 0.73, w = 6.8, d = 0.79, top = 0.86 })
local BOOKS = table.freeze({ u = Desk.u, v = -40.01, w = 2.11, d = 0.872 })
local DRUM = table.freeze({ u = 7.36, v = -39.84, r = 0.365 })

-- A continuous profiled shell. Both end radii meet the centre saddle
-- with horizontal tangents. Piping uses the exact contour stations.
local function wave(parent: Instance)
	local m = N.model(parent, "WaveChaise")
	local u, v = 7.57, -42.06
	local w, length = 1.68, 3.43
	local underside, centre = 0.14, 0.428
	Form.rounded(m, "FloatingFoot", u, v, w - 0.22, length - 0.26, 0.04, underside, 0, 0.295, P.Lacquer)
	Form.rim(m, "BaseLip", u, v, w - 0.204, length - 0.244, 0.102, 0.118, 0, 0.301, 0.018, P.Brass, TRIM)
	for _, s in BOTH do
		for i = -1, 1 do
			local x, y = u + s * (w / 2 - 0.16), v + i * (length / 2 - 0.24)
			N.tube(m, "Caster", x - 0.033, y, 0.04, x + 0.033, y, 0.04, 0.04, P.Fin, TRIM)
		end
	end
	local points: { Fit.Node } = { { at = 0, rise = 0.64 - underside } }
	local function curve(dest: number, z: number, count: number)
		local start = points[#points]
		for i = 1, count do
			local f = i / count
			table.insert(points, {
				at = start.at + (dest - start.at) * f,
				rise = start.rise + (z - underside - start.rise) * (1 - math.cos(math.pi * f)) / 2,
			})
		end
	end
	curve(0.45, 1.02, 8)
	curve(length / 2, centre, 13)
	curve(length - 0.49, 0.818, 12)
	curve(length, 0.58, 8)
	local v0 = v - length / 2
	Fit.profile(m, "Upholstery", N.cf(u, v0, underside), w, points, Fit.ink, TRIM)
	-- The hidden support stays below the saddle and does not close the
	-- air gap between the floating toe and the floor.
	Form.rounded(m, "Core", u, v, w - 0.034, length - 0.056, underside, centre - 0.004, 0, 0.1, P.Invisible)
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		for _, s in BOTH do
			local x = u + s * w / 2
			N.tube(
				m,
				"Piping",
				x,
				v0 + a.at,
				underside + a.rise,
				x,
				v0 + b.at,
				underside + b.rise,
				0.012,
				Fit.taupe,
				TRIM
			)
		end
		N.tube(
			m,
			"CentreSeam",
			u,
			v0 + a.at,
			underside + a.rise,
			u,
			v0 + b.at,
			underside + b.rise,
			0.005,
			P.Grate,
			TRIM
		)
	end
	for _, edge in { points[1], points[#points] } do
		local y, h = v0 + edge.at, underside + edge.rise
		N.tube(m, "EndPiping", u - w / 2, y, h, u + w / 2, y, h, 0.012, Fit.taupe, TRIM)
		for _, s in BOTH do
			local x = u + s * w / 2
			N.tube(m, "TurnUnder", x, y, underside, x, y, h, 0.012, Fit.taupe, TRIM)
		end
	end
	-- A straight leg reaches from the saddle to the tangent of the raised foot end.
	local incline = 0
	for _, point in points do
		local run = point.at - length / 2
		if run > 0 then
			incline = math.max(incline, math.deg(math.atan2(underside + point.rise - centre, run)))
		end
	end
	local function pad(s: number)
		local seat =
			N.boxAt(m, "Recline", u + s * w / 4, v, centre - 0.014, w / 2 - 0.06, 0.26, 0.03, 0, P.Invisible, Fit.seat)
		seat:SetAttribute(Attr.LongPad, incline)
		return seat
	end
	R.pair(pad(-1), pad(1), R.Pose.Recline)
end

local function tower(parent: Instance, u: number): Model
	local m = N.model(parent, KEY.tower)
	local v = TOWER_V
	Form.rounded(m, KEY.foot, u, v, 1.04, 1.12, 0, 0.13, 0, 0.217, P.BlackStone)
	Form.rim(m, "IsolatorBead", u, v, 1.021, 1.101, 0.13, 0.136, 0, 0.209, 0.016, P.Brass, TRIM)
	for _, s in BOTH do
		for _, t in BOTH do
			N.cylinder(m, KEY.coupler, u + 0.308 * s, v + 0.348 * t, 0.13, 0.193, 0.055, P.Fin, TRIM)
		end
	end
	Form.rounded(m, "Enclosure", u, v, 0.742, 0.88, 0.193, 1.803, 0, 0.109, P.Lacquer)
	Fit.face(m, "Baffle", N.cf(u, v + 0.416, 0.992), 0.689, 1.548, 0.046, 0.171, P.Fin)
	Fit.face(m, "Terminals", N.cf(u, v - 0.449, 0.712), 0.346, 0.304, 0.018, 0.06, P.Grate)
	for _, side in BOTH do
		local x = u + side * 0.094
		N.tube(m, "BindingPost", x, v - 0.458, 0.663, x, v - 0.51, 0.663, 0.037, P.Brass, TRIM)
		N.tube(m, "Socket", x, v - 0.51, 0.663, x, v - 0.514, 0.663, 0.018, P.Fin, TRIM)
	end
	N.cylinder(m, KEY.cabinet, u, v, 1.803, 2.164, 0.336, P.Walnut)
	for _, s in BOTH do
		local x = u + s * 0.34
		Form.rounded(m, "CurvedFlank", x, v, 0.241, 0.764, 0.193, 1.793, 0, 0.12, P.Walnut, TRIM)
		for _, height in { 0.257, 1.712 } do
			Form.rim(m, "Band", x, v, 0.249, 0.772, height, height + 0.021, 0, 0.124, 0.009, P.Brass, TRIM)
		end
		for i = 1, 3 do
			N.boxAt(m, "Port", u + s * 0.26, v - 0.446, 0.276 + i * 0.06, 0.117, 0.012, 0.027, 0, P.Hood, TRIM)
		end
	end
	local function cone(y: number, z: number, r: number)
		local function disc(name: string, a: number, b: number, scale: number, finish: N.Finish)
			return N.tube(m, name, u, v + y + a, z, u, v + y + b, z, r * scale, finish, TRIM)
		end
		local function annulus(name: string, f: number, g: number, radius: number, thickness: number, finish: N.Finish)
			Fit.bezel(
				m,
				name,
				N.cf(u, v + y + (f + g) / 2, z),
				radius * 2,
				radius * 2,
				g - f,
				radius,
				thickness,
				finish
			)
		end
		disc("Basket", 0, 0.021, 1, P.Hood)
		annulus("Rim", 0.021, 0.03, r, r * 0.094, P.Brass)
		annulus("Roll", 0.021, 0.055, r * 0.906, r * 0.172, P.Fin)
		disc("Cone", 0.021, 0.032, 0.734, P.Grate)
		annulus("Surround", 0.032, 0.036, r * 0.58, r * 0.034, P.Fin)
		for i = 1, 6 do
			local a = math.rad(i * 60)
			local x, h = u + r * 0.953 * math.cos(a), z + r * 0.953 * math.sin(a)
			N.tube(m, "Bolt", x, v + y + 0.03, h, x, v + y + 0.034, h, 0.027 * r, P.Fin, TRIM)
		end
		return Fit.bead(m, KEY.dome, u, v + y + 0.029, z, r * 0.264, P.Grate)
	end
	cone(0.44, 0.607, 0.303)
	cone(0.44, 1.284, 0.303)
	R.speaker(cone(0.285, 1.983, 0.16), ROOM, true)
	return m
end

-- Machine the matched pair square on the bench. In Edit these same blanks
-- describe the complete stock to check before turning either installed unit.
local function pair(parent: Instance): { Model }
	local speakers = {}
	for _, side in BOTH do
		table.insert(speakers, tower(parent, Desk.u + side * 2.65))
	end
	return speakers
end

-- Toe the isolation platforms and every driver in to the middle cushion.
-- The round upper barrel stays indexed to its separately fitted crown.
local function aim(speaker: Model)
	local foot = speaker:FindFirstChild(KEY.foot)
	assert(foot and foot:IsA("BasePart"), "Listening: missing speaker platform")
	local base = foot.CFrame
	local offset = base:PointToObjectSpace(N.cf(Desk.u, PAD_V, 0).Position)
	local target = base * CFrame.Angles(0, math.atan2(-offset.X, -offset.Z), 0)
	for _, piece in speaker:GetChildren() do
		assert(piece:IsA("BasePart"), piece.Name)
		if piece.Name ~= KEY.cabinet then
			piece.CFrame = target * base:ToObjectSpace(piece.CFrame)
		end
		if piece.Name == KEY.coupler then
			local lip = K.Detail.PANELLING_REVEAL * M
			local radius = piece.Size.Y * M / 2 + lip
			local centre = target:PointToObjectSpace(piece.Position)
			local collar = target * CFrame.new(centre.X, foot.Size.Y / 2 + lip / M, centre.Z)
			Form.rimAt(speaker, "IsolationCollar", collar, 2 * radius, 2 * radius, 2 * lip, radius, lip, P.Brass, TRIM)
		end
	end
end

local function integrated(parent: Instance)
	local m = N.model(parent, "TimberDiffusers")
	-- The last line serves the concealed rear walk behind the bass
	-- cabinets. All outputs share the Listening room transport.
	for _, p in
		{
			{ -1.4, -37.5 },
			{ 3.4, -37.5 },
			{ -1.4, -40.5 },
			{ 3.4, -40.5 },
			{ 7.5, -40 },
			{ -0.5, -45.72 },
			{ 3.7, -45.72 },
			{ 7.36, -45.72 },
		}
	do
		local u, v = p[1], p[2]
		R.speaker(N.cylinder(m, "Coaxial", u, v, TOP - 0.025, TOP, 0.234, P.Brass, TRIM), ROOM)
		N.cylinder(m, "Mesh", u, v, TOP - 0.032, TOP - 0.025, 0.217, P.Grate, TRIM)
		N.cylinder(m, "Diaphragm", u, v, TOP - 0.038, TOP - 0.032, 0.114, P.Fin, TRIM)
		Form.rim(m, "Suspension", u, v, 0.36, 0.36, TOP - 0.04, TOP - 0.032, 0, 0.18, 0.018, P.Fin, TRIM)
		N.cylinder(m, "PhasePlug", u, v, TOP - 0.047, TOP - 0.038, 0.042, P.Brass, TRIM)
	end
	for _, s in BOTH do
		local u = if s < 0 then L else RIM
		local x = u - s * 0.055
		local y = -40.884
		N.boxAt(m, "Absorption", x, y, TOP / 2, 0.11, 6.48, TOP, 0, P.CharcoalWool, TRIM)
		for i = -16, 16 do
			if math.abs(i) >= 2 then
				N.boxAt(m, "WalnutRib", x - s * 0.083, y + i * 0.19, TOP / 2, 0.056, 0.077, TOP, 0, P.Walnut, TRIM)
			end
		end
		for _, z in { 1.12, 2.1 } do
			N.tube(m, "Recess", x - s * 0.055, y, z, x - s * 0.076, y, z, 0.245, P.Fin, TRIM)
			R.speaker(N.tube(m, "WallSpeaker", x - s * 0.076, y, z, x - s * 0.095, y, z, 0.207, P.Grate, TRIM), ROOM)
			Fit.bezel(m, "SpeakerTrim", N.cf(x - s * 0.087, y, z, 90), 0.446, 0.446, 0.031, 0.223, 0.014, P.Brass)
			Fit.bezel(m, "InnerRoll", N.cf(x - s * 0.101, y, z, 90), 0.337, 0.337, 0.014, 0.1685, 0.025, P.Fin)
			N.tube(m, "DustCover", x - s * 0.095, y, z, x - s * 0.108, y, z, 0.069, P.Fin, TRIM)
		end
	end
	Fit.vent(m, -2, -36, TOP)
	local y = Desk.v - 0.4
	Form.rounded(m, "EquipmentHood", Desk.u, y, 1.99, 0.242, TOP - 0.08, TOP, 0, 0.056, P.Fin, TRIM)
	Form.rim(m, "Shield", Desk.u, y, 1.984, 0.237, TOP - 0.123, TOP - 0.08, 0, 0.054, 0.012, P.Brass, TRIM)
	local taskStrip = N.boxAt(m, "DeskLight", Desk.u, y, TOP - 0.09, 1.78, 0.155, 0.02, 0, P.Glow, TRIM)
	N.Kit.light(taskStrip, "Trough")
end

local function bass(parent: Instance)
	-- Fabric grille at the back of the performance strip. Leave service
	-- access at the east end of the cabinet to reach the deeper facade bay.
	local m = N.model(parent, "BassGallery")
	local endU = 4.413
	N.box(m, "Backing", L, REAR - 0.66, 0, endU, REAR - 0.58, TOP, P.Walnut)
	for _, s in BOTH do
		local u = Desk.u + s * 1.973
		Form.rounded(m, "Subwoofer", u, REAR - 0.365, SUB, 0.43, 0.035, 1.36, 0, 0.065, P.Lacquer)
		Form.rounded(m, "DampingPad", u, REAR - 0.365, SUB - 0.054, 0.361, 0, 0.035, 0, 0.051, P.Fin)
		Fit.bezel(m, "BassRing", N.cf(u, REAR - 0.123, 0.72), 1.14, 1.14, 0.061, 0.57, 0.038, P.Grate)
		N.tube(m, "BassCone", u, REAR - 0.15, 0.72, u, REAR - 0.04, 0.72, 0.522, P.Hood, TRIM)
	end
	N.box(m, "Textile", L, REAR - 0.03, 0, endU, REAR, TOP, P.CharcoalWool)
	Fit.bezel(
		m,
		"RearServiceBead",
		N.cf((L + endU) / 2, REAR - 0.666, TOP / 2),
		endU - L - 0.169,
		TOP - 0.167,
		0.014,
		0.116,
		0.018,
		P.Oak
	)
	for _, s in BOTH do
		Fit.bezel(
			m,
			"BassSeam",
			N.cf(Desk.u + s * 1.81, REAR + 0.003, TOP / 2),
			3.103,
			TOP - 0.163,
			0.007,
			0.122,
			0.014,
			Fit.taupe
		)
	end
	for i = 0, 8 do
		local x = L + (endU - L - 0.042) * i / 8
		N.box(m, "Rib", x, REAR - 0.58, 0, x + 0.042, REAR - 0.03, TOP, P.Walnut)
	end
	Fit.drawers(m, CONSOLE.u, CONSOLE.v, 0, CONSOLE.w, CONSOLE.d, CONSOLE.top, 7, Fit.folios)
	Fit.lamp(m, ROOM, CONSOLE.u + 2.7, CONSOLE.v, CONSOLE.top)
end

-- Fixed room-side retainers stop at the edge of the sensor. Above them
-- the header clears the entire transom, including its reader and diffuser.
-- Recess the pile behind the pocket lip up to the leaf's running clearance.
local function seal(parent: Instance, wall: Plan.Wall)
	local door = wall.doors[1]
	local m = N.model(parent, door.name .. "Seal")
	local edge = K.Detail.PANELLING_REVEAL * M
	local cheek = if door.concealed then K.Detail.BRASS_LINE_D * M else edge
	local half = door.width / 2
	local face = wall.at - wall.depth / 2
	local lintel = door.head + K.Detail.BRASS_LINE * M
	local rail = if door.concealed then P.Walnut else P.Fin
	local lo, hi = Plan.recess(door)
	local leaves = Motion.leaves(door.width, door.centre - half - lo, hi - door.centre - half)
	for _, side in BOTH do
		local u = door.centre + side * (half + edge)
		N.box(m, "SealCarrier", u - edge, face - edge, Fit.floor, u + edge, face, lintel, rail, TRIM)
		N.cylinder(m, "JambBulb", u, face - edge, Fit.floor, lintel, edge * 0.72, P.Grate, TRIM)
		for _, panel in leaves do
			if math.sign(panel.travel) == side then
				local limit = wall.at + panel.offset - panel.depth / 2 - Motion.gap
				N.box(
					m,
					"PocketPile",
					u,
					face + cheek,
					Fit.floor,
					u + side * edge,
					limit,
					door.head - Motion.gap,
					P.CharcoalWool,
					TRIM
				)
			end
		end
	end
	local a, b = door.centre - half - 2 * edge, door.centre + half + 2 * edge
	N.box(m, "HeadCarrier", a, face - edge, lintel, b, face, lintel + 2 * edge, rail, TRIM)
	local v, h = face - edge, lintel + edge
	N.tube(m, "HeadBulb", a, v, h, b, v, h, edge * 0.72, P.Grate, TRIM)
end

-- Catalogue jackets share the bins' pitch. Face-out copies sit between
-- turned brass keeper rails, the others expose their bound spines.
local function albums(m: Model, u: number, v: number, z: number, width: number, index: number)
	local size = 0.36
	if index % 4 == 2 then
		local mid = z + size / 2
		Fit.face(m, "Gatefold", N.cf(u, v, mid), size, size, 0.028, 0.012, P.OatmealLinen)
		N.tube(m, "JacketPrint", u, v - 0.014, mid, u, v - 0.02, mid, 0.134, Fit.ink, TRIM)
		N.tube(m, "CentreLabel", u, v - 0.02, mid, u, v - 0.024, mid, 0.046, P.Brass, TRIM)
		local at = v - 0.036
		N.tube(m, "Keeper", u - width / 2, at, z + 0.038, u + width / 2, at, z + 0.038, 0.009, P.Brass, TRIM)
		return
	end
	local colours = { P.Lacquer, P.CognacLeather, Fit.ink, P.OatmealLinen, P.Fin, Fit.moss }
	local pitch = 0.036
	local count = if index % 3 == 0 then 5 else 10
	for j = 1, count do
		local x = u - width / 2 + (j - 0.5) * pitch
		local stock = colours[(j + index) % #colours + 1]
		Form.rounded(m, "BoundAlbum", x, v + size / 2, pitch - 0.003, size, z, z + size, 0, 0.007, stock, TRIM)
		if j % 3 == 1 then
			N.box(m, "FoilTab", x - 0.009, v - 0.003, z + 0.24, x + 0.009, v, z + 0.31, P.Brass, TRIM)
		end
	end
	N.boxAt(m, "Bookend", u - width / 2 + count * pitch, v + 0.12, z + 0.1, 0.003, 0.225, 0.2, 0, P.Brass, TRIM)
end

-- Shallow walnut wells on a wool bed, above the browsing bins. Stagger
-- the rib depths within each bay to break up the reflecting surface.
local function shelves(parent: Instance)
	local m = N.model(parent, KEY.shelves)
	local t, depth = A.board, BINS.d
	local pitch = (BINS.w - t) / BINS.count
	local bottom, lift = 1.24, 0.48
	local v = FRONT - depth
	for row = 0, 2 do
		local z = bottom + lift * row
		Form.rounded(m, "WalnutShelf", BINS.u, v + depth / 2, BINS.w, depth, z, z + t, 0, 0.022, P.Walnut, TRIM)
		if row == 2 then
			break
		end
		local low, high = z + t, z + lift
		for i = 0, BINS.count do
			local x = BINS.u + (i - BINS.count / 2) * pitch
			Form.rounded(m, "ShelfCheek", x, v + depth / 2, t, depth, low, high, 0, t / 2, P.Walnut, TRIM)
		end
		for i = 1, BINS.count do
			local x = BINS.u + (i - (BINS.count + 1) / 2) * pitch
			local gap = pitch - t
			local bed = FRONT - t
			N.box(m, "WoolBed", x - gap / 2, bed, low, x + gap / 2, FRONT, high, P.CharcoalWool, TRIM)
			for j = -2, 2 do
				local d = if j % 2 == 0 then 0.036 else 0.018
				Form.rounded(m, "DiffuserFin", x + j * gap / 5, bed - d / 2, t, d, low, high, 0, 0.008, P.Oak, TRIM)
			end
			albums(m, x, v + 0.052, low, gap, i + row * (BINS.count + 1))
		end
	end
end

-- A wet vacuum arm pivots out over the record. Its two velvet strips
-- bear on the playing band, clear of the sealed centre clamp.
local function wash(m: Model, u: number, v: number, z: number)
	Form.rounded(m, "VacuumBase", u, v, 0.63, 0.426, z, z + 0.116, 0, 0.046, P.Fin, TRIM)
	local deck = z + 0.116
	local x = u - 0.064
	N.cylinder(m, "WashPlatter", x, v, deck, deck + 0.022, 0.184, P.Stainless, TRIM)
	N.cylinder(m, "Cork", x, v, deck + 0.022, deck + 0.03, 0.178, P.CognacLeather, TRIM)
	local face = deck + 0.036
	N.cylinder(m, "WetRecord", x, v, deck + 0.03, face, 0.18, P.Black, TRIM)
	for i = 1, 4 do
		local d = 0.334 - i * 0.039
		Form.rim(m, "PlayingBand", x, v, d, d, face, face + 0.002, 0, d / 2, 0.004, P.Lacquer, TRIM)
	end
	N.cylinder(m, "LabelSeal", x, v, face, face + 0.018, 0.061, P.Celadon, TRIM)
	N.cylinder(m, "Clamp", x, v, face + 0.018, face + 0.055, 0.029, P.Brass, TRIM)
	local pivot, start = u + 0.219, x + 0.069
	local top = face + 0.047
	N.cylinder(m, "VacuumSwivel", pivot, v, deck, top + 0.023, 0.05, P.Stainless, TRIM)
	N.tube(m, "SuctionArm", start, v, top, pivot, v, top, 0.021, P.Brass, TRIM)
	local span = 0.106
	Form.rounded(m, "VacuumHead", start + span / 2, v, span, 0.044, face + 0.016, top, 0, 0.012, P.Fin, TRIM)
	for _, side in BOTH do
		local at = v + side * 0.013
		N.boxAt(m, "VelvetLip", start + span / 2, at, face + 0.008, span, 0.011, 0.016, 0, Fit.ink, TRIM)
	end
end

-- The rear sideboard carries the tray within its inlay. Drawer fronts
-- and the illuminated turntable at the mixing desk remain independent.
local function cleaner(parent: Instance)
	local m = N.model(parent, KEY.cleaner)
	local u, v, base = CONSOLE.u, CONSOLE.v, CONSOLE.top
	local z = base + 0.042
	Form.rounded(m, "CareTray", u, v, 1.26, 0.48, base, z, 0, 0.048, P.Walnut, TRIM)
	Form.rim(m, "TrayLine", u, v, 1.248, 0.468, z, z + 0.011, 0, 0.042, 0.008, P.Brass, TRIM)
	wash(m, u, v, z)
	local x, y = u - 0.47, v - 0.106
	N.cylinder(m, "CleaningFluid", x, y, z, z + 0.174, 0.064, P.Celadon, TRIM)
	N.cylinder(m, "BottleBand", x, y, z + 0.174, z + 0.192, 0.049, P.Brass, TRIM)
	N.cylinder(m, "Pump", x, y, z + 0.192, z + 0.234, 0.019, P.Stainless, TRIM)
	Form.rounded(m, "Spout", x, y + 0.024, 0.039, 0.093, z + 0.234, z + 0.252, 0, 0.018, P.Fin, TRIM)
	for i = 0, 1 do
		local low = z + i * 0.026
		Form.rounded(m, "FoldedCloth", x, v + 0.107, 0.24, 0.167, low, low + 0.026, 0, 0.022, P.OatmealLinen, TRIM)
	end
	Form.rounded(m, "BrushPile", x, v + 0.107, 0.174, 0.042, z + 0.052, z + 0.076, 0, 0.014, P.CharcoalWool, TRIM)
	Form.rounded(m, "BrushGrip", x, v + 0.107, 0.184, 0.056, z + 0.076, z + 0.104, 0, 0.024, P.Walnut, TRIM)
	local rack = u + 0.47
	Form.rounded(m, "DryingBed", rack, v, 0.24, 0.41, z, z + 0.024, 0, 0.033, P.Fin, TRIM)
	local bed = z + 0.024
	for i = -2, 2 do
		local a = rack + i * 0.048
		for _, side in BOTH do
			N.cylinder(m, "DryingPin", a, v + side * 0.12, bed, bed + 0.213, 0.008, P.Brass, TRIM)
		end
	end
	local h = bed + 0.18
	N.tube(m, "DryRecord", rack + 0.02, v, h, rack + 0.028, v, h, 0.18, P.Black, TRIM)
	N.tube(m, "PaperLabel", rack + 0.028, v, h, rack + 0.031, v, h, 0.059, P.CognacLeather, TRIM)
end

-- Independent input dials on the common room circuit. Only the wall
-- and tabletop dials change the level. Playback stays at the console.
local function volume(parent: Instance, name: string, u: number, v: number, lift: number)
	local m = N.model(parent, name)
	local z = A.low + lift
	N.cylinder(m, "Felt", u, v, A.low, A.low + 0.007, 0.095, Fit.ink, TRIM)
	N.cylinder(m, "DialSeat", u, v, A.low + 0.007, z + 0.031, 0.088, P.Walnut, TRIM)
	Form.rim(m, "Bezel", u, v, 0.176, 0.176, z + 0.031, z + 0.039, 0, 0.088, 0.01, P.Brass, TRIM)
	local knob = N.cylinder(m, KEY.dial, u, v, z + 0.031, z + 0.089, 0.068, P.Fin, TRIM)
	N.cylinder(m, "Grip", u, v, z + 0.089, z + 0.095, 0.059, P.Lacquer, TRIM)
	for i = -2, 2 do
		local x, y = F.offset(u, v, 32 * i, 0, 0.083)
		N.cylinder(m, "Notch", x, y, z + 0.039, z + 0.042, 0.003, P.OatmealLinen, TRIM)
	end
	R.control(knob, R.Control.Volume, ROOM)
end

local function detail(parent: Instance, speakers: { Model })
	for _, speaker in speakers do
		aim(speaker)
	end
	local group = N.model(parent, KEY.care)
	seal(group, Fit.wall("HiddenEntry"))
	seal(group, ENTRY)
	shelves(group)
	cleaner(group)
	volume(group, KEY.sofa, BOOKS.u, BOOKS.v + 0.23, 0)
	-- A taller spindle clears the wave's raised foot in the reclined view.
	volume(group, KEY.chaise, DRUM.u + 0.18, DRUM.v, 0.08)
	for _, item in group:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanQuery = item.Name == KEY.dial
			item.CastShadow = false
		end
	end
end

local function build(parent: Instance)
	local screen = N.model(parent, "UpholsteredReturn")
	local west = 4.88
	N.box(screen, "Opaque", west, RETURN - 0.055, 0, RIM, RETURN + 0.055, TOP, P.Walnut)
	N.box(screen, "Panel", west + 0.04, RETURN + 0.055, 0.12, RIM - 0.03, RETURN + 0.082, TOP - 0.14, Fit.moss, TRIM)
	for i = 1, 8 do
		local x = west + (RIM - west) * (i - 0.5) / 8
		local width = (RIM - west) / 8 - 0.019
		Fit.face(
			screen,
			"Upholstery",
			N.cf(x, RETURN - 0.072, TOP / 2),
			width,
			TOP - 0.21,
			0.034,
			0.097,
			P.CharcoalWool
		)
		Fit.bezel(
			screen,
			"StitchedEdge",
			N.cf(x, RETURN - 0.091, TOP / 2),
			width - 0.057,
			TOP - 0.27,
			0.005,
			0.068,
			0.009,
			Fit.taupe
		)
	end
	Fit.bezel(
		screen,
		"LobbyReveal",
		N.cf((RIM + west) / 2, RETURN + 0.083, TOP / 2),
		RIM - west - 0.183,
		TOP - 0.394,
		0.008,
		0.154,
		0.014,
		P.Brass
	)
	Fit.panel(screen, ROOM, west + 0.385, RETURN + 0.096, 0)
	Fit.bins(parent, BINS.u, BINS.v, 180, BINS.w, BINS.d, BINS.count)
	Fit.sofa(parent, Desk.u, SOFA_V, 180, 3.82, 1.58, 3, P.CharcoalWool)
	Fit.sofa(parent, 7, -38.42, 180, 3.33, 1.44, 2, Fit.taupe)
	A.books(parent, BOOKS.u, BOOKS.v, 0, BOOKS.w, BOOKS.d)
	local t = A.drum(parent, DRUM.u, DRUM.v, DRUM.r)
	D.tumbler(t.model, DRUM.u, DRUM.v, A.low)
	A.drum(parent, -1.39, -39.06, 0.36)
	Fit.lamp(parent, ROOM, -1.39, -39.06, A.low)
	Fit.lamp(parent, ROOM, -1.36, -37.8, 0)
	Fit.lamp(parent, ROOM, 8.73, -39.695, 0)
	F.planter(parent, -2.23, -43.52, 0, 0.335, 1.42)
	wave(parent)
	integrated(parent)
	bass(parent)
	detail(parent, pair(parent))
	Desk.build(parent)
end

return table.freeze({ build = build, pair = pair, detail = detail, names = KEY })
