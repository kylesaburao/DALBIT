--!strict
-- Operable curtains author open against the jamb. Each pleat has its
-- own cross-section. The runtime unfolds a complete course along local X.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Fit = require("./Residence93SuitesFit")
local R = require("./Residence93")
local Shell = require("./ResidenceRooms")
local Plan = require("./Residence93Plan")
local P, D = N.P, Fit.decor
local K = N.Kit.Residence
local FRONT = 0.16
local CLEAR = 0.035
local DROP = K.ViewHead + N.Kit.Detail.BRASS_LINE * N.MetresPerStud
local BOTH = table.freeze({ R.Slide.Sheer, R.Slide.Blackout } :: { R.Slide })
local LABEL = table.freeze({ pleat = "Pleat", key = "Rocker", track = "Runner", drive = "Motor", led = "Pilot" })
local function layer(
	m: Model,
	frame: Fit.Plane,
	u: number,
	v: number,
	yaw: number,
	w: number,
	kind: R.Slide,
	sign: number
)
	local sheer = kind == R.Slide.Sheer
	local pleats = N.model(m, kind)
	local f = Fit.at(pleats, u, v, yaw)
	local y = if sheer then -0.059 else 0.059
	local count = math.ceil(w / 0.245)
	local pitch = R.CurtainStack * w / count
	local x = sign * (w / 2 - 0.086)
	frame.panel(LABEL.track, 0, y, w, 0.042, DROP, DROP + 0.025, P.Fin, D)
	Fit.pad(frame, LABEL.drive, x, y, 0.152, 0.082, DROP + 0.025, DROP + 0.109, 0.033, P.Hood, D)
	frame.panel("TrackStop", -x, y, 0.052, 0.082, DROP + 0.025, DROP + 0.109, P.Brass, D)
	local finish = if sheer then P.Fabric else P.CharcoalWool
	local options: N.Options =
		{ decor = true, CastShadow = false, Transparency = if sheer then P.SmokedBronze.Transparency else 0 }
	-- Alternating folds retain a flat overlapping depth at each seam.
	-- Width alone expands, so both courses close without slits.
	local stagger, radius = 0.018, pitch * 0.36
	local depth = stagger + 2 * radius + N.Kit.Detail.WELT_D * N.MetresPerStud
	for i = 1, count do
		local at = sign * (w / 2 - (i - 0.5) * pitch)
		Fit.pad(f, LABEL.pleat, at, y + (i % 2) * stagger, pitch, depth, CLEAR, DROP, radius, finish, options)
	end
	local elevation = if sheer then 1.174 else 1.037
	local button = Fit.face(frame, LABEL.key, x, 0.174, 0.076, 0.015, elevation, elevation + 0.084, 0.021, P.Brass)
	frame.panel(LABEL.led, x, 0.186, 0.028, 0.009, elevation + 0.018, elevation + 0.03, P.Glow, D)
	R.slide(button, pleats, kind, f.move(sign * w, 0))
end

local function rail(parent: Instance, a: number, b: number, yaw: number, opening: number, sign: number)
	local m = N.model(parent, "CurtainPocket")
	local w = opening + 0.18
	local u, v = F.offset(a, b, yaw, 0, FRONT)
	local f = Fit.at(m, u, v, yaw)
	local p = f.panel
	Fit.pad(f, "Box", 0, 0, w, FRONT * 2, DROP + 0.109, DROP + 0.146, 0.041, P.Walnut, D)
	Fit.face(f, "Valance", 0, FRONT - 0.012, w, 0.024, DROP - 0.056, DROP + 0.109, 0.042, P.Oak)
	p("Shadow", 0, FRONT - 0.012, w, 0.024, DROP - 0.068, DROP - 0.056, P.Brass, D)
	p("ControlStile", sign * (w / 2 - 0.086), 0.138, 0.136, 0.057, CLEAR, DROP - 0.068, P.Fin, D)
	for i = 1, #BOTH do
		layer(m, f, u, v, yaw, w, BOTH[i], sign)
	end
end

local function primary(parent: Instance)
	local a, b = Shell.innerGlass[4], Shell.innerGlass[5]
	local inset = Shell.wall / math.sqrt(2)
	rail(parent, (a[1] + b[1]) / 2 - inset, (a[2] + b[2]) / 2 - inset, 135, K.DiagonalWidth, 1)
	rail(parent, 42, Plan.faceV, 180, 5.6, -1)
	rail(parent, Plan.faceU, 28.64, 90, 5.32, 1)
end

local function west(parent: Instance, lo: number, hi: number)
	rail(parent, -Plan.faceU, (lo + hi) / 2, -90, hi - lo, 1)
end
local function north(parent: Instance, u: number)
	rail(parent, u, Plan.faceV, 180, 5.6, 1)
end
return table.freeze({ west = west, north = north, primary = primary })
