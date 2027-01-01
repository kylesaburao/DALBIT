--!strict
-- West wing fittings. Centres and heights above the residence floor in
-- upper GUST metres. A panel's front faces +V before the specified yaw.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture")
local R = require("./Residence93")
local Names = require("./Residence93Names")
local floor = require("./ResidenceFloorsPlan").top
local P, Kit = N.P, N.Kit
local Fit = require("./Residence93SuitesFit")
local A = require("./Residence93EastDetails")
local TRIM, BOTH = Fit.decor, Fit.sides
local CASE = "CaseGlow"
local BLADE = table.freeze({ decor = true, className = "WedgePart" })
local SEAM = Kit.Detail.PANELLING_REVEAL * N.MetresPerStud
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

local WATER = "Water"
local SHEET = 0.02 -- metres, with its top exactly at the basin datum
local TOWER = Kit.SeoulTowers.Finish
-- Cool teal across the full opening, with a quieter reflection than the
-- garden rill. Use the sauna's clear glazing material to avoid refractive
-- Glass hiding transparent objects beneath the water.
local POOL = table.freeze({
	decor = true,
	material = TOWER.TowerClearGlass[1],
	Transparency = P.SmokedBronze.Transparency,
	Reflectance = P.SmokedBronze.Reflectance,
})
local RILL = table.freeze({ decor = true, Reflectance = P.Water.Reflectance })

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
	local pool = room == R.Room.Spa
	local finish = if pool then TOWER.TowerWater else P.Glass
	local surface = N.box(parent, WATER, u0, v0, top - SHEET, u1, v1, top, finish, if pool then POOL else RILL)
	if pool then
		surface.CanQuery = true
	end
	R.water(surface, room, steam)
end

-- Stage a single fitted basin in the saved frame. Its original stays in
-- place for the caller's comparison. Never transform the preview again.
function W.stageWater(parent: Instance, source: Part): Part
	assert(parent ~= game and not parent:IsDescendantOf(game), "Water: detached parent required")
	local room, steam = source:GetAttribute(Names.Attr.Room), source:GetAttribute(Names.Attr.Steam)
	assert(source.Name == WATER and source:HasTag(Names.Tag.Water) and room == R.Room.Spa, "Water: expected spa water")
	assert(
		type(steam) == "boolean" and #source:GetChildren() == 0 and source.Shape == Enum.PartType.Block,
		"Water: expected bare surface"
	)
	assert(#source:GetTags() == 1, "Water: unexpected tag")
	for key in source:GetAttributes() do
		assert(key == Names.Attr.Room or key == Names.Attr.Steam, "Water: unexpected property")
	end
	assert(
		source.Anchored and not source.Locked and not source.CanCollide and not source.CanTouch and source.CanQuery,
		"Water: unexpected flags"
	)
	local part = Instance.new("Part")
	part.Name, part.CFrame, part.Size = source.Name, source.CFrame, source.Size
	Kit.finish(part, TOWER.TowerWater, POOL)
	part.CanQuery = source.CanQuery
	R.water(part, R.Room.Spa, steam)
	part.Parent = parent
	return part
end

-- Keep the real Seat and its contact height under a radiused skin.
-- Roblox Seats remain box shaped and own all pose and partner references.
function W.pad(seat: BasePart, radius: number, finish: N.Finish)
	local size = seat.Size * N.MetresPerStud
	local parent = assert(seat.Parent, "seat needs a support")
	local skin = Form.place(parent, "SeatCover", seat.CFrame, size.X, size.Z, size.Y, radius, finish, TRIM)
	seat.Transparency = 1
	seat.CastShadow = false
	return skin
end

-- The bore faces along local Y. Turn the entire ring for valve handwheels,
-- pipe unions, bearing races, and rolled textile ends.
function W.ring(parent: Instance, name: string, cf: CFrame, r: number, depth: number, wall: number, finish: N.Finish)
	return Form.rimAt(parent, name, cf, 2 * r, 2 * r, depth, r, wall, finish, TRIM)
end

function W.stone(parent: Instance, name: string, u: number, v: number, h: number, radius: number, finish: N.Finish)
	local diameter = 2 * radius
	local orb = N.boxAt(parent, name, u, v, h, diameter, diameter, diameter, 0, finish, TRIM)
	assert(orb:IsA("Part"), "wellness stone needs a spherical part")
	orb.Shape = Enum.PartType.Ball
	return orb
end

-- Rolled hand towel with contrasting selvedges and an inset curl at each end.
function W.towel(parent: Instance, u: number, v: number, yaw: number, h: number)
	local function roll(name: string, x0: number, x1: number, finish: N.Finish)
		local a, b = F.offset(u, v, yaw, x0, 0)
		local c, d = F.offset(u, v, yaw, x1, 0)
		N.tube(parent, name, a, b, h + 0.098, c, d, h + 0.098, 0.098, finish, TRIM)
	end
	roll("Roll", -0.15, 0.15, P.OatmealLinen)
	for _, side in BOTH do
		roll("Selvedge", side * 0.15, side * 0.17, P.TealVelvet)
		roll("Hem", side * 0.17, side * 0.20, P.OatmealLinen)
		local a, b = F.offset(u, v, yaw, side * (0.20 + SEAM / 2), 0)
		local cf = N.cf(a, b, h + 0.098, yaw) * CFrame.Angles(0, 0, math.pi / 2)
		W.ring(parent, "Fold", cf, 0.098, SEAM, SEAM, P.Fabric)
		W.ring(parent, "Curl", cf, 0.058, SEAM, SEAM, P.Fabric)
	end
end

function W.carafe(parent: Instance, u: number, v: number, h: number)
	local base = h + 0.018
	N.cylinder(parent, "Coaster", u, v, h, base, 0.13, P.Fin, TRIM)
	Form.bowl(parent, "StillWater", u, v, 0.18, 0.18, base, h + 0.27, 0, 0.09, SEAM, P.Crystal, TRIM)
	N.cylinder(parent, "Fill", u, v, base + SEAM, h + 0.22, 0.09 - SEAM, P.Water, TRIM)
	W.ring(parent, "Shoulder", N.cf(u, v, h + 0.27 + SEAM / 2), 0.09, SEAM, 0.05, P.Crystal)
	Form.rim(parent, "Neck", u, v, 0.106, 0.106, h + 0.27 + SEAM, h + 0.34, 0, 0.053, 0.013, P.Crystal, TRIM)
	N.cylinder(parent, "Seal", u, v, h + 0.34, h + 0.35, 0.053, P.Brass, TRIM)
	N.cylinder(parent, "Stopper", u, v, h + 0.35, h + 0.375, 0.058, P.Oak, TRIM)
end

-- An arching rachis carries paired tapering blades. Compress the spread
-- across each trough to protect the walking line beside the pool.
function W.fern(parent: Instance, u: number, v: number, yaw: number, h: number, radius: number)
	for i = 1, 7 do
		local angle = i * math.pi * 2 / 7
		local reach = radius * (if i % 2 == 0 then 1 else 0.75)
		local rise = 2 * radius - reach
		local function point(t: number, lateral: number): (number, number, number)
			local x = reach * t * math.cos(angle) - lateral * math.sin(angle)
			local y = reach * t * math.sin(angle) + lateral * math.cos(angle)
			local a, b = F.offset(u, v, yaw, x, y / 2)
			return a, b, h + rise * (2 * t - t * t)
		end
		local x, y, z = u, v, h
		for j = 1, 3 do
			local t = j / 3
			local a, b, c = point(t, 0)
			N.tube(parent, "Frond", x, y, z, a, b, c, radius / 36, P.Foliage, TRIM)
			for _, side in BOTH do
				local p, q, top = point(t, side * radius * (1 - t / 2) / 3)
				local length = math.sqrt((p - x) ^ 2 + (q - y) ^ 2)
				local finish = if side > 0 then P.Foliage else P.Lawn
				local leaf = N.boxAt(
					parent,
					"Leaflet",
					(x + p) / 2,
					(y + q) / 2,
					(z + top) / 2,
					radius / 5,
					math.sqrt(length ^ 2 + (top - z) ^ 2),
					radius / 16,
					math.deg(math.atan2(q - y, p - x)) - 90,
					finish,
					BLADE
				)
				leaf.CFrame *= CFrame.Angles(math.atan2(top - z, length), 0, 0)
			end
			x, y, z = a, b, c
		end
	end
end

return table.freeze(W)
