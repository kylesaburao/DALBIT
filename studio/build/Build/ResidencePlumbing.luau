--!strict
-- Residence wet fittings in U,V metres, yaw CCW from +V. Centre WC on
-- its floor rectangle and basin on its bowl at counter height. Place the
-- shower at the finished wall face. Models include their own brassware.
local N = require("./ResidenceNative")
local P = N.P
local Plumbing = {}
local DECOR = table.freeze({ decor = true })
local SIDES = table.freeze({ -1, 1 })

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
	local model, point, box = fixture(parent, "WashBasin", u, v, yaw)
	local halfW, halfD, rim = 0.28, 0.18, 0.025
	local base, top = h + 0.03, h + 0.12
	box("Porcelain", -halfW, -halfD, h, halfW, halfD, base, P.Ceramic)
	for _, side in SIDES do
		local x, y = side * (halfW - rim / 2), side * (halfD - rim / 2)
		box("Lip", x - rim / 2, -halfD, base, x + rim / 2, halfD, top, P.Ceramic)
		box("Rim", rim - halfW, y - rim / 2, base, halfW - rim, y + rim / 2, top, P.Ceramic)
	end
	N.cylinder(model, "Stopper", u, v, base, base + 0.012, 0.028, P.Fin, DECOR)
	local x, y = point(0, -0.23)
	N.cylinder(model, "Stem", x, y, h, h + 0.27, 0.022, P.Brass, DECOR)
	box("Spout", -0.022, -0.252, h + 0.27, 0.022, -0.04, h + 0.3, P.Brass)
	local a, b = point(0.095, -0.23)
	N.cylinder(model, "Mixer", a, b, h, h + 0.07, 0.03, P.Fin, DECOR)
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
function Plumbing.shower(parent: Instance, u: number, v: number, yaw: number): Model
	local model, point, box = fixture(parent, "Shower", u, v, yaw)
	box("Backplate", -0.16, 0, 1, 0.16, 0.026, 1.15, P.Fin)
	for _, side in SIDES do
		local x, y = point(side * 0.09, 0.026)
		local a, b = point(side * 0.09, 0.09)
		N.tube(model, "Dial", x, y, 1.075, a, b, 1.075, 0.045, P.Brass, DECOR)
	end
	local reach, radius = 0.4, 0.15
	box("Arm", -0.018, 0, 2.26, 0.018, reach + 0.018, 2.296, P.Brass)
	local x, y = point(0, reach)
	N.cylinder(model, "Collar", x, y, 2.19, 2.26, 0.026, P.Brass, DECOR)
	N.cylinder(model, "RainHead", x, y, 2.16, 2.19, radius, P.Fin, DECOR)
	N.cylinder(model, "SprayPlate", x, y, 2.15, 2.16, radius - 0.01, P.Stainless, DECOR)
	return model
end

return table.freeze(Plumbing)
