--!strict
-- Listening room from furnishing sheets 01 and 02. Enter past the fully
-- upholstered return. Main seating, stereo image and desk share one axis.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local D = require("./ResidenceSocialDecor")
local A = require("./Residence93EastDetails")
local R = require("./Residence93")
local Fit = require("./Residence93SouthFit")
local Desk = require("./Residence93SouthDeck")
local Plan = require("./Residence93Plan")
local P, BOTH, TRIM = N.P, Fit.both, Fit.decor
local ROOM = R.Room.Listening
local TOP = Plan.rooms.Listening.ceiling
local WEST = Fit.wall("ListeningWest")
local EAST = Fit.wall("ListeningEast")
local ENTRY = Fit.wall("ListeningNorth")
local L, RIM = WEST.at + WEST.depth / 2, EAST.at - EAST.depth / 2
local FRONT = ENTRY.at - ENTRY.depth / 2
local REAR = Desk.v - Desk.depth / 2 - 1.875 -- clear performance strip
local RETURN = -37.5
local TOWER_Z = Desk.v + 0.15
local SUB = 1.44

-- Equal tangent at both crests and at the saddle. The narrow end slopes
-- meet the base behind a rolled edge. Extruded sections share exact heights.
local function wave(parent: Instance)
	local m = N.model(parent, "WaveChaise")
	local u, v = 7.57, -42.06
	local w, length = 1.68, 3.43
	local underside = 0.14
	N.boxAt(m, "FloatingFoot", u, v, 0.09, w - 0.22, length - 0.26, 0.1, 0, P.Lacquer)
	for _, s in BOTH do
		for i = -1, 1 do
			local x = u + s * (w / 2 - 0.16)
			local y = v + i * (length / 2 - 0.24)
			N.tube(m, "Caster", x - 0.033, y, 0.04, x + 0.033, y, 0.04, 0.04, P.Fin, TRIM)
		end
	end
	-- Profile in metres, measured from the high end. Vertical pieces
	-- terminate at the lower knot and the wedge supplies the changing rise.
	local function slice(a: number, h: number, b: number, k: number)
		local mid = v + (a + b - length) / 2
		local low = math.min(h, k)
		local run = b - a
		N.boxAt(m, "Upholstery", u, mid, (low + underside) / 2, w, run, low - underside, 0, Fit.ink)
		if h ~= k then
			local cap = Instance.new("WedgePart")
			cap.Name = "Swell"
			cap.Size = Vector3.new(w, math.abs(h - k), run) / N.MetresPerStud
			cap.CFrame = N.cf(u, mid, (h + k) / 2, if h > k then 0 else 180)
			N.Kit.finish(cap, Fit.ink)
			cap.Parent = m
		end
		for _, s in BOTH do
			local x = u + s * w / 2
			N.tube(m, "Piping", x, v + a - length / 2, h, x, v + b - length / 2, k, 0.012, Fit.taupe, TRIM)
		end
	end
	local function curve(start: number, finish: number, z0: number, z1: number, count: number)
		local a, h = start, z0
		for i = 1, count do
			local f = i / count
			local b = start + (finish - start) * f
			local k = z0 + (z1 - z0) * (1 - math.cos(math.pi * f)) / 2
			slice(a, h, b, k)
			a, h = b, k
		end
	end
	local centre = 0.428
	curve(0, 0.45, 0.64, 1.02, 7)
	curve(0.45, length / 2, 1.02, centre, 13)
	curve(length / 2, length - 0.49, centre, 0.818, 12)
	curve(length - 0.49, length, 0.818, 0.58, 6)
	local function pad(s: number)
		return N.boxAt(
			m,
			"Recline",
			u + s * w / 4,
			v,
			centre + 0.027,
			w / 2 - 0.06,
			0.43,
			0.051,
			0,
			P.Invisible,
			Fit.seat
		)
	end
	R.pair(pad(-1), pad(1), R.Pose.Recline)
end

local function tower(parent: Instance, u: number)
	local m = N.model(parent, "Floorstander")
	local v = TOWER_Z
	N.boxAt(m, "Granite", u, v, 0.065, 1.04, 1.12, 0.13, 0, P.BlackStone)
	for _, s in BOTH do
		for _, t in BOTH do
			N.cylinder(m, "Coupler", u + 0.308 * s, v + 0.348 * t, 0.13, 0.193, 0.055, P.Fin, TRIM)
		end
	end
	N.boxAt(m, "Enclosure", u, v, 0.998, 0.742, 0.88, 1.61, 0, P.Lacquer)
	N.cylinder(m, "UpperCabinet", u, v, 1.803, 2.164, 0.336, P.Walnut)
	for _, s in BOTH do
		N.cylinder(m, "CurvedFlank", u + s * 0.348, v, 0.193, 1.793, 0.114, P.Walnut, TRIM)
		for i = 1, 3 do
			N.boxAt(m, "Port", u + s * 0.26, v - 0.446, 0.276 + i * 0.06, 0.117, 0.012, 0.027, 0, P.Hood, TRIM)
		end
	end
	local function cone(y: number, z: number, r: number)
		local function disc(name: string, a: number, b: number, scale: number, finish: N.Finish)
			return N.tube(m, name, u, v + y + a, z, u, v + y + b, z, r * scale, finish, TRIM)
		end
		disc("Rim", 0, 0.023, 1, P.Brass)
		disc("Roll", 0.023, 0.056, 0.94, P.Hood)
		disc("Cone", 0.056, 0.065, 0.806, P.Fin)
		return disc("Dome", 0.065, 0.092, 0.32, P.Grate)
	end
	cone(0.44, 0.607, 0.303)
	cone(0.44, 1.284, 0.303)
	R.speaker(cone(0.285, 1.983, 0.16), ROOM)
end

local function integrated(parent: Instance)
	local m = N.model(parent, "TimberDiffusers")
	for _, p in { { -1.4, -37.5 }, { 3.4, -37.5 }, { -1.4, -40.5 }, { 3.4, -40.5 }, { 7.5, -40 } } do
		local u, v = p[1], p[2]
		N.cylinder(m, "Coaxial", u, v, TOP - 0.025, TOP, 0.234, P.Brass, TRIM)
		N.cylinder(m, "Mesh", u, v, TOP - 0.032, TOP - 0.025, 0.217, P.Grate, TRIM)
		N.cylinder(m, "Diaphragm", u, v, TOP - 0.038, TOP - 0.032, 0.114, P.Fin, TRIM)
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
			N.tube(m, "WallSpeaker", x - s * 0.076, y, z, x - s * 0.095, y, z, 0.207, P.Grate, TRIM)
		end
	end
	Fit.vent(m, -2, -36, TOP)
	local y = Desk.v - 0.4
	N.boxAt(m, "EquipmentHood", Desk.u, y, TOP - 0.04, 1.95, 0.2, 0.08, 0, P.Fin, TRIM)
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
		N.boxAt(m, "Subwoofer", u, REAR - 0.365, 0.68, SUB, 0.43, 1.36, 0, P.Lacquer)
		N.tube(m, "BassCone", u, REAR - 0.15, 0.72, u, REAR - 0.04, 0.72, 0.522, P.Hood, TRIM)
	end
	N.box(m, "Textile", L, REAR - 0.03, 0, endU, REAR, TOP, P.CharcoalWool)
	for i = 0, 8 do
		local x = L + (endU - L - 0.042) * i / 8
		N.box(m, "Rib", x, REAR - 0.58, 0, x + 0.042, REAR - 0.03, TOP, P.Walnut)
	end
	Fit.drawers(m, Desk.u, -Plan.faceV + 0.73, 0, 6.8, 0.79, 0.86, 7, Fit.folios)
	Fit.lamp(m, ROOM, Desk.u + 2.7, -Plan.faceV + 0.73, 0.86)
end

local function build(parent: Instance)
	local screen = N.model(parent, "UpholsteredReturn")
	local west = 4.88
	N.box(screen, "Opaque", west, RETURN - 0.055, 0, RIM, RETURN + 0.055, TOP, P.Walnut)
	N.box(screen, "Panel", west + 0.04, RETURN + 0.055, 0.12, RIM - 0.03, RETURN + 0.082, TOP - 0.14, Fit.moss, TRIM)
	for i = 1, 8 do
		local x = west + (RIM - west) * (i - 0.5) / 8
		N.boxAt(
			screen,
			"Upholstery",
			x,
			RETURN - 0.072,
			TOP / 2,
			(RIM - west) / 8 - 0.019,
			0.034,
			TOP - 0.21,
			0,
			P.CharcoalWool,
			TRIM
		)
	end
	Fit.panel(screen, ROOM, west + 0.385, RETURN + 0.096, 0)
	Fit.bins(parent, ROOM, -1.14, FRONT - 0.33, 180, 2.22, 0.5, 4)
	Fit.sofa(parent, Desk.u, -38.13, 180, 3.82, 1.58, 3, P.CharcoalWool)
	Fit.sofa(parent, 7, -38.42, 180, 3.33, 1.44, 2, Fit.taupe)
	A.books(parent, Desk.u, -40.01, 0, 2.11, 0.872)
	local t = A.drum(parent, 7.36, -39.84, 0.365)
	D.tumbler(t.model, 7.36, -39.84, A.low)
	A.drum(parent, -1.39, -39.06, 0.36)
	Fit.lamp(parent, ROOM, -1.39, -39.06, A.low)
	Fit.lamp(parent, ROOM, -1.36, -37.8, 0)
	Fit.lamp(parent, ROOM, 8.73, -39.695, 0)
	F.planter(parent, -2.23, -43.52, 0, 0.335, 1.42)
	wave(parent)
	integrated(parent)
	bass(parent)
	for _, s in BOTH do
		tower(parent, Desk.u + s * 2.65)
	end
	Desk.build(parent)
end

return table.freeze({ build = build })
