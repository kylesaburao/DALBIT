--!strict
-- West wing fittings. Centres and heights above the residence floor in
-- upper GUST metres. A panel's front faces +V before the specified yaw.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local R = require("./Residence93")
local floor = require("./ResidenceFloorsPlan").top
local P, Kit = N.P, N.Kit
local Fit = require("./Residence93SuitesFit")
local A = require("./Residence93EastDetails")
local TRIM, BOTH = Fit.decor, Fit.sides
local CASE = "CaseGlow"
local W = {
	sides = BOTH,
	trim = TRIM,
	seat = Fit.seat,
	floor = floor,
	seatTop = Kit.Plan.SEAT_Z * N.MetresPerStud,
}

function W.wash(lens: BasePart, face: Enum.NormalId, room: string)
	R.glow(lens, room)
	R.light(Kit.light(lens, CASE, face), room)
end

function W.lights(parent: Instance, room: string)
	for _, piece in parent:GetDescendants() do
		if piece:IsA("Light") then
			R.light(piece, room)
		end
	end
end

-- EastDetails centres its plate on the datum. Mount flush with the finished face.
function W.controls(parent: Instance, room: string, u: number, v: number, yaw: number)
	local a, b = F.offset(u, v, yaw, 0, 0.014)
	A.panel(parent, a, b, yaw, room)
end

function W.water(
	parent: Instance,
	u0: number,
	v0: number,
	u1: number,
	v1: number,
	top: number,
	room: string,
	steam: boolean
)
	local surface = N.box(parent, "Water", u0, v0, top - 0.02, u1, v1, top, P.Glass, {
		decor = true,
		Reflectance = P.Water.Reflectance,
	})
	R.water(surface, room, steam)
end

-- Rolled hand towel with contrasting selvedges, lying across the ledge.
function W.towel(parent: Instance, u: number, v: number, yaw: number, h: number)
	local function roll(name: string, x0: number, x1: number, finish: N.Finish)
		local a, b = F.offset(u, v, yaw, x0, 0)
		local c, d = F.offset(u, v, yaw, x1, 0)
		N.tube(parent, name, a, b, h + 0.098, c, d, h + 0.098, 0.098, finish, TRIM)
	end
	roll("Roll", -0.15, 0.15, P.OatmealLinen)
	for _, side in BOTH do
		roll("Selvedge", side * 0.15, side * 0.17, P.TealVelvet)
		roll("Hem", side * 0.17, side * 0.21, P.OatmealLinen)
	end
end

function W.carafe(parent: Instance, u: number, v: number, h: number)
	N.cylinder(parent, "Coaster", u, v, h, h + 0.018, 0.13, P.Fin, TRIM)
	N.cylinder(parent, "StillWater", u, v, h + 0.018, h + 0.27, 0.09, P.Glass, TRIM)
	N.cylinder(parent, "Neck", u, v, h + 0.27, h + 0.34, 0.053, P.Glass, TRIM)
	N.cylinder(parent, "Stopper", u, v, h + 0.34, h + 0.375, 0.058, P.Oak, TRIM)
end

-- Fronds fan out along the planter axis. Alternating lengths make the
-- buds visible without spreading across the narrow pool walk.
function W.fern(parent: Instance, u: number, v: number, yaw: number, h: number, radius: number)
	N.cylinder(parent, "Root", u, v, h, h + radius / 3, radius / 3, P.Lawn, TRIM)
	for i = 1, 7 do
		local a = i * 360 / 7
		local l = if i % 2 == 0 then radius else radius * 0.8
		local x = l * math.cos(math.rad(a))
		local y = l * math.sin(math.rad(a)) / 2
		local b, c = F.offset(u, v, yaw, x, y)
		N.tube(
			parent,
			"Frond",
			u,
			v,
			h,
			b,
			c,
			h + 2 * radius - l,
			radius / 5,
			if i % 2 == 0 then P.Lawn else P.Foliage,
			TRIM
		)
	end
end

return table.freeze(W)
