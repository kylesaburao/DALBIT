--!strict
-- Residence wet fittings in U,V metres, yaw CCW from +V. Centre WC on
-- its floor rectangle and basin on its bowl at counter height. Place the
-- shower at the finished wall face. Models include their own brassware.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local P = N.P
local Plumbing = {}
local INSERT = "JetInsert"
local DECOR = table.freeze({ decor = true })
local SIDES = table.freeze({ -1, 1 })
local VESSEL = table.freeze({
	name = "WashBasin",
	base = "Porcelain",
	mixer = "Mixer",
	w = 0.56,
	d = 0.36,
	rim = 0.025,
	tap = -0.23,
	knob = 0.095,
})

-- Fixture drawings use local edges measured across and forward. The basin
-- mixer sits behind its centre, allowing the bowl to sit forward of the taps.
local function fixture(parent: Instance, name: string, u: number, v: number, yaw: number)
	local model = N.model(parent, name)
	local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	local function point(x: number, y: number): (number, number)
		return u + x * c - y * s, v + x * s + y * c
	end
	local function box(
		key: string,
		x0: number,
		y0: number,
		h0: number,
		x1: number,
		y1: number,
		h1: number,
		finish: N.Finish
	)
		local a, b = point((x0 + x1) / 2, (y0 + y1) / 2)
		N.boxAt(model, key, a, b, (h0 + h1) / 2, x1 - x0, y1 - y0, h1 - h0, yaw, finish, DECOR)
	end
	return model, point, box
end

-- 560 x 360 mm vessel with a 100 mm mixer zone behind it.
function Plumbing.basin(parent: Instance, u: number, v: number, h: number, yaw: number): Model
	local model, point, box = fixture(parent, VESSEL.name, u, v, yaw)
	local halfW, halfD, rim = VESSEL.w / 2, VESSEL.d / 2, VESSEL.rim
	local base, top = h + 0.03, h + 0.12
	box(VESSEL.base, -halfW, -halfD, h, halfW, halfD, base, P.Ceramic)
	for _, side in SIDES do
		local x, y = side * (halfW - rim / 2), side * (halfD - rim / 2)
		box("Lip", x - rim / 2, -halfD, base, x + rim / 2, halfD, top, P.Ceramic)
		box("Rim", rim - halfW, y - rim / 2, base, halfW - rim, y + rim / 2, top, P.Ceramic)
	end
	N.cylinder(model, "Stopper", u, v, base, base + 0.012, 0.028, P.Fin, DECOR)
	local x, y = point(0, VESSEL.tap)
	N.cylinder(model, "Stem", x, y, h, h + 0.27, 0.022, P.Brass, DECOR)
	box("Spout", -0.022, -0.252, h + 0.27, 0.022, -0.04, h + 0.3, P.Brass)
	local a, b = point(VESSEL.knob, VESSEL.tap)
	N.cylinder(model, VESSEL.mixer, a, b, h, h + 0.07, 0.03, P.Fin, DECOR)
	return model
end

-- Compact floor-mounted sanitary ware, 420 x 720 mm.
function Plumbing.WC(parent: Instance, u: number, v: number, yaw: number): Model
	local model, point, box = fixture(parent, "WC", u, v, yaw)
	box("Pedestal", -0.145, -0.32, 0, 0.145, 0.16, 0.27, P.Ceramic)
	box("Bowl", -0.19, -0.34, 0.27, 0.19, 0.29, 0.405, P.Ceramic)
	box("Lid", -0.205, -0.128, 0.405, 0.205, 0.36, 0.445, P.Stone)
	box("Cistern", -0.2, -0.36, 0.405, 0.2, -0.15, 0.8, P.Ceramic)
	box("Cover", -0.21, -0.36, 0.8, 0.21, -0.14, 0.835, P.Stone)
	local x, y = point(0, -0.25)
	N.cylinder(model, "Flush", x, y, 0.835, 0.847, 0.034, P.Brass, DECOR)
	return model
end

-- Wall arm carries the rainhead independently of the room's ceiling.
local function shower(parent: Instance, u: number, v: number, yaw: number, detailed: boolean): Model
	local model, point, box = fixture(parent, "Shower", u, v, yaw)
	local plate, axis = 0.026, 1.075
	box("Backplate", -0.16, 0, 1, 0.16, plate, 1.15, P.Fin)
	for _, side in SIDES do
		local offset, face = side * 0.09, 0.09
		local x, y = point(offset, plate)
		local a, b = point(offset, face)
		if detailed then
			local c, d = point(offset, face + 0.008)
			local index = axis + 0.028
			N.tube(model, "Index", a, b, index, c, d, index, 0.007, P.Ceramic, DECOR)
			c, d = point(offset, plate + 0.012)
			N.tube(model, "Bezel", x, y, axis, c, d, axis, 0.058, P.Fin, DECOR)
			x, y = c, d
		end
		N.tube(model, "Dial", x, y, axis, a, b, axis, 0.045, P.Brass, DECOR)
	end
	local reach, radius = 0.4, 0.15
	box("Arm", -0.018, 0, 2.26, 0.018, reach + 0.018, 2.296, P.Brass)
	local x, y = point(0, reach)
	N.cylinder(model, "Collar", x, y, 2.19, 2.26, 0.026, P.Brass, DECOR)
	N.cylinder(model, "RainHead", x, y, 2.16, 2.19, radius, P.Fin, DECOR)
	local bottom = 2.15
	N.cylinder(model, "SprayPlate", x, y, bottom, 2.16, radius - 0.01, P.Stainless, DECOR)
	if detailed then
		local jets = 12
		for i = 1, jets do
			local angle = math.pi * 2 * i / jets
			local a, b = point(0.105 * math.cos(angle), reach + 0.105 * math.sin(angle))
			N.cylinder(model, INSERT, a, b, bottom - 0.006, bottom, 0.007, P.Fin, DECOR)
		end
	end
	return model
end

function Plumbing.shower(parent: Instance, u: number, v: number, yaw: number): Model
	return shower(parent, u, v, yaw, false)
end

-- Fitted ceramic vessel with a continuous rolled lip and an open well.
-- The spout crosses over the wall of the bowl and ends above its drain.
local function vessel(parent: Instance, u: number, v: number, h: number, yaw: number): Model
	local m, point = fixture(parent, VESSEL.name, u, v, yaw)
	local w, d, r, wall = VESSEL.w, VESSEL.d, 0.145, VESSEL.rim
	local pan, lip = h + 0.03, h + 0.12
	Form.rounded(m, VESSEL.base, u, v, w, d, h, pan, yaw, r, P.Ceramic, DECOR)
	Form.rim(m, "RolledRim", u, v, w, d, pan, lip, yaw, r, wall, P.Ceramic, DECOR)
	N.cylinder(m, "Waste", u, v, pan, pan + 0.005, 0.037, P.Fin, DECOR)
	N.cylinder(m, "PopUp", u, v, pan + 0.005, pan + 0.011, 0.03, P.Brass, DECOR)
	local a, b = point(0, VESSEL.tap)
	local x, y = point(VESSEL.knob, VESSEL.tap)
	local top = h + 0.27
	N.cylinder(m, "Rosette", a, b, h, h + 0.013, 0.038, P.Stainless, DECOR)
	N.cylinder(m, "Column", a, b, h + 0.013, top, 0.022, P.Fin, DECOR)
	N.tube(m, "Reach", a, b, top, u, v, top, 0.023, P.Brass, DECOR)
	N.cylinder(m, "Aerator", u, v, top - 0.046, top, 0.019, P.Fin, DECOR)
	N.cylinder(m, VESSEL.mixer, x, y, h, h + 0.056, 0.031, P.Fin, DECOR)
	N.cylinder(m, "Knurl", x, y, h + 0.056, h + 0.066, 0.033, P.Brass, DECOR)
	local leverU, leverV = point(VESSEL.knob + 0.078, VESSEL.tap)
	N.tube(m, "Lever", x, y, h + 0.068, leverU, leverV, h + 0.082, 0.009, P.Brass, DECOR)
	return m
end

-- Retain the downward spray plate and the controls' local axes.
local function rain(parent: Instance, u: number, v: number, yaw: number): Model
	return shower(parent, u, v, yaw, true)
end

Plumbing.fitted = table.freeze({ basin = vessel, shower = rain, insert = INSERT })
return table.freeze(Plumbing)
