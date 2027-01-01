--!strict
-- Bathing court fit-out. StructurePlan owns clear liner faces, waterlines
-- and depths. Stair origins are points on those faces, descending along +V
-- in their own frames. Steps are fixed stone. Seats and fixtures stay editable.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local R = require("./Residence93")
local Plan = require("./Residence93StructurePlan")
local W = require("./Residence93WellnessKit")
local P, D, TRIM = N.P, N.Kit.Detail, W.trim
local Layout = require("./Residence93Plan")
local SPA, SAUNA = R.Room.Spa, R.Room.Sauna
local SEAM = D.SEAM_W * N.MetresPerStud
local STEP_GLOW = "CaseGlow"
local BANK_DEPTH = 1.18
local RAIL = 0.03
type Basin = Plan.Basin

local function basin(parent: Instance, name: string, b: Basin, steam: boolean): Model
	local m = N.model(parent, name)
	W.water(m, b.u0, b.v0, b.u1, b.v1, b.water, SPA, steam)
	return m
end

-- A single rail on the outer edge leaves the open lane and footwell free.
local function steps(m: Model, b: Basin, u: number, v: number, yaw: number, width: number, run: number, n: number)
	local stone = N.model(m, "Steps")
	local drop = (b.depth + W.floor) / (n + 1)
	local pitch = run / n
	local side = width / 2 - 0.09
	local function at(x: number, y: number): (number, number)
		return F.offset(u, v, yaw, x, y)
	end
	for i = 1, n do
		local a, c = at(0, (i - 0.5) * pitch)
		local h = W.floor - drop * i
		N.boxAt(stone, "Tread", a, c, (h - b.depth) / 2, width, pitch, h + b.depth, yaw, P.Paving)
		a, c = at(0, i * pitch - 0.05)
		N.boxAt(stone, "Grip", a, c, h + 0.004, width - 0.06, 0.05, 0.008, yaw, P.Grate, TRIM)
		if i == 1 or i == n then
			local x, y = at(0, i * pitch + 0.008)
			local lens = N.boxAt(m, "StepLight", x, y, h - drop / 2, width * 0.6, 0.016, 0.035, yaw, P.Glow, TRIM)
			N.Kit.light(lens, STEP_GLOW, Enum.NormalId.Front)
		end
	end
	N.Kit.structural(stone)
	local startU, startV = at(side, pitch / 2)
	local endU, endV = at(side, run - pitch / 2)
	local startH, endH = W.floor - drop, W.floor - n * drop
	local height = 0.84
	N.cylinder(m, "Post", startU, startV, startH, startH + height, RAIL, P.Stainless)
	N.cylinder(m, "Post", endU, endV, endH, endH + height, RAIL, P.Stainless)
	N.tube(m, "GripRail", startU, startV, startH + height, endU, endV, endH + height, RAIL, P.Stainless)
end

local function underwater(m: Model, u: number, v: number, h: number, yaw: number)
	local a, b = F.offset(u, v, yaw, 0, 0.012)
	N.boxAt(m, "Recess", a, b, h, 0.41, 0.024, 0.13, yaw, P.Stainless, TRIM)
	a, b = F.offset(u, v, yaw, 0, 0.034)
	local lens = N.boxAt(m, "SubmergedLens", a, b, h, 0.35, 0.02, 0.078, yaw, P.Glow, TRIM)
	W.wash(lens, Enum.NormalId.Front, SPA)
end

local function lapPool(parent: Instance)
	local b = Plan.basins.lap
	local m = basin(parent, "LapPool", b, false)
	local strip = 1.8
	steps(m, b, b.u0, b.v1 - strip / 2, -90, strip, strip, 6)
	-- Keep the dashed tile line centred in the uninterrupted lane.
	local middle = (b.v0 + b.v1 - strip) / 2
	local pitch = (b.u1 - b.u0) / 19
	for i = 1, 19 do
		local x = b.u0 + (i - 0.5) * pitch
		N.boxAt(m, "LaneMark", x, middle, -b.depth + 0.004, pitch * 0.58, 0.08, 0.008, 0, P.BlackStone, TRIM)
	end
	for i = 1, 5 do
		local u = b.u0 + (i - 0.5) * (b.u1 - b.u0) / 5
		underwater(m, u, b.v0, -0.68, 0)
		underwater(m, u, b.v1, -0.68, 180)
	end
end

local function plunge(parent: Instance)
	local b = Plan.basins.plunge
	local m = basin(parent, "ColdPlunge", b, false)
	steps(m, b, b.u0 + 0.50, b.v0, 0, 1, 1.3, 5)
	underwater(m, b.u1, (b.v0 + b.v1) / 2, -0.64, 90)
	-- A narrow perch faces the sauna, clear of the east drain and south entry.
	local u = b.u1 - 0.52
	local v = b.v1 - 0.29
	local h = -0.61
	N.boxAt(m, "Foot", u, v, (h - b.depth) / 2, 0.68, 0.48, h + b.depth, 180, P.BlackStone)
	local seat = N.boxAt(m, "DipSeat", u, v, h + SEAM / 2, 0.88, 0.58, SEAM, 180, P.Stone, W.seat)
	R.seat(seat, R.Pose.Soak)
end

-- Opposite banks face one another. The end positions have a pitched
-- shoulder rest with a neck roll and shallower seat. Jets emerge in front
-- of one hip with a matching intake on the opposite side. The outboard rim carries a separate button at elbow level.
local function jetSeat(
	parent: Instance,
	b: Basin,
	edge: number,
	v: number,
	side: number,
	pitch: number,
	reclined: boolean
)
	local m = N.model(parent, if reclined then "BathRecliner" else "JetSeat")
	local yaw = side * 90
	local function x(inset: number): number
		return edge - side * inset
	end
	local width = pitch - SEAM
	local h = b.water - (if reclined then 0.45 else 0.65)
	local r = 0.10
	local seatU = x(0.67)
	local ledge = h - SEAM
	N.boxAt(
		m,
		"Pedestal",
		x(BANK_DEPTH / 2),
		v,
		(ledge - b.depth) / 2,
		width,
		BANK_DEPTH,
		b.depth + ledge,
		yaw,
		P.Paving
	)
	local seat = N.boxAt(m, "SoakSeat", seatU, v, h - SEAM / 2, width - SEAM, 0.62, SEAM, yaw, P.Stone, W.seat)
	R.seat(seat, if reclined then R.Pose.Recline else R.Pose.Soak)
	local back = if reclined then 0.34 else 0.21
	local high = W.floor + 0.055
	local angle = math.atan((back - r) / (high - ledge))
	local support = N.boxAt(
		m,
		"Shoulder",
		x((back + r) / 2),
		v,
		(high + ledge) / 2,
		0.74,
		0.05,
		(high - ledge) / math.cos(angle),
		yaw,
		P.Ceramic,
		TRIM
	)
	support.CFrame *= CFrame.Angles(angle, 0, 0)
	N.tube(m, "NeckRoll", x(r), v - 0.31, high, x(r), v + 0.31, high, r, P.Fin, TRIM)
	local switchV = v + side * 0.48
	N.cylinder(m, "SwitchPost", x(0.26), switchV, ledge, W.floor, 0.078, P.Stainless, TRIM)
	local button = N.cylinder(m, "JetButton", x(0.26), switchV, W.floor, W.floor + SEAM, 0.062, P.Glow, TRIM)
	local u = x(BANK_DEPTH - 0.1)
	local offset = side * 0.21
	N.cylinder(m, "JetRing", u, v + offset, ledge, h, 0.093, P.Stainless, TRIM)
	N.cylinder(m, "IntakeRing", u, v - offset, ledge, h, 0.093, P.Stainless, TRIM)
	N.cylinder(m, "Intake", u, v - offset, h, h + 0.012, 0.074, P.Grate, TRIM)
	local nozzle = N.boxAt(m, "JetNozzle", u, v + offset, h + 0.006, 0.10, 0.10, 0.012, yaw, P.Grate, TRIM)
	R.device(button, nozzle, R.Device.Jet, SPA)
end

local function hotTub(parent: Instance)
	local b = Plan.basins.hot
	local m = basin(parent, "JetBath", b, true)
	local centre = (b.u0 + b.u1) / 2
	steps(m, b, centre, b.v1, 180, 1.6, 1.9, 5)
	local pitch = (b.v1 - b.v0) / 4
	for _, side in W.sides do
		local x = if side < 0 then b.u0 else b.u1
		for i = 1, 4 do
			jetSeat(m, b, x, b.v0 + pitch * (i - 0.5), side, pitch, i == 1 or i == 4)
		end
		underwater(m, centre + side * 0.78, b.v0, -0.63, 0)
		underwater(m, centre + side * 1.05, b.v1, -0.63, 180)
	end
end

local function screen(parent: Instance)
	local m = N.model(parent, "BathScreen")
	local start, stop, back = -37.7, Layout.rooms.Bathhouse.u1, -33.5
	local front, endBed = back + 0.38, -31.2
	local wall = N.box(m, "Backing", start, back, W.floor, stop, back + 0.1, 2.66, P.Walnut)
	N.Kit.structural(wall)
	local stride = (stop - start) / 28
	for i = 1, 28 do
		local u = start + (i - 0.5) * stride
		N.boxAt(m, "Flute", u, back + 0.12, 1.53, 0.045, 0.04, 2.24, 0, P.Oak, TRIM)
	end
	N.box(m, "Trough", start, back + 0.1, W.floor, endBed, front, 0.37, P.BlackStone)
	N.box(m, "Moss", start + SEAM, back + 0.13, 0.37, endBed - SEAM, front - SEAM, 0.41, P.Lawn, TRIM)
	for i = 1, 15 do
		W.fern(m, start + (i - 0.5) * (endBed - start) / 15, front - 0.12, 0, 0.41, 0.21)
	end
	local strip = N.box(m, "WallWash", start, back + 0.14, 2.56, stop, back + 0.18, 2.59, P.Glow, TRIM)
	W.wash(strip, Enum.NormalId.Bottom, SPA)
end

local function saunaBench(m: Model, v: number, h: number)
	local u = -30.14
	local width, depth = 3.74, 0.70
	local low = h - 0.05
	for i = 1, 3 do
		local x = u + (i - 2) * (width / 2 - 0.09)
		N.boxAt(m, "Bearer", x, v, (low + W.floor) / 2, 0.09, depth - 0.1, low - W.floor, 0, P.Walnut)
	end
	local pitch = width / 4
	for i = 1, 4 do
		local x = u + (i - 2.5) * pitch
		local seat = N.boxAt(m, "CedarSeat", x, v, h - 0.025, pitch - 0.012, depth, 0.05, 0, P.Oak, W.seat)
		R.seat(seat, R.Pose.Sit)
	end
	for i = 1, 5 do
		local y = v + (i - 3) * 0.12
		N.boxAt(m, "Joint", u, y, h + 0.002, width - 0.02, 0.009, 0.004, 0, P.Walnut, TRIM)
	end
	local y = v + depth / 2
	local strip = N.boxAt(m, "ConcealedGlow", u, y - 0.043, low - 0.015, width, 0.036, 0.03, 0, P.Glow, TRIM)
	W.wash(strip, Enum.NormalId.Bottom, SAUNA)
end

local function heater(m: Model)
	local u, v = -28.73, -39.5
	N.cylinder(m, "Heater", u, v, W.floor, 0.73, 0.34, P.Grate)
	N.cylinder(m, "Crown", u, v, 0.73, 0.76, 0.36, P.Stainless, TRIM)
	for i = 1, 7 do
		local t = math.pi * 2 * i / 7
		local x, y = u + 0.234 * math.sin(t), v + 0.234 * math.cos(t)
		local stone = N.boxAt(m, "HeaterStone", x, y, 0.8, 0.17, 0.15, 0.13, i * 19, P.BlackStone, TRIM)
		stone.CFrame *= CFrame.Angles(0, 0, t / 9)
	end
	N.cylinder(m, "Capstone", u, v, 0.76, 0.93, 0.13, P.Charcoal, TRIM)
	for _, side in W.sides do
		local x = u + side * 0.47
		for _, endSign in W.sides do
			local y = v + endSign * 0.55
			N.boxAt(m, "Post", x, y, (1 + W.floor) / 2, 0.08, 0.08, 1 - W.floor, 0, P.Oak)
		end
		for i = 1, 5 do
			local h = i * 0.18
			N.boxAt(m, "HeaterRail", x, v, h, 0.05, 1.02, 0.085, 0, P.Oak)
			N.boxAt(m, "HeaterRail", u, v + side * 0.55, h, 0.86, 0.05, 0.085, 0, P.Oak)
		end
	end
end

local function bucket(m: Model)
	local u, v = -31.72, -39.81
	N.cylinder(m, "Pail", u, v, W.floor, 0.35, 0.2, P.Walnut)
	N.cylinder(m, "Band", u, v, 0.315, 0.345, 0.207, P.Fin, TRIM)
	N.cylinder(m, "Waterline", u, v, 0.35, 0.36, 0.18, P.Water, TRIM)
	N.tube(m, "Ladle", u + 0.03, v, 0.352, u - 0.28, v, 0.65, 0.021, P.Oak, TRIM)
	N.cylinder(m, "Cup", u + 0.08, v, 0.36, 0.43, 0.075, P.Oak, TRIM)
end

local function sauna(parent: Instance)
	local m = N.model(parent, SAUNA)
	for i = 1, 14 do
		N.boxAt(m, "Slat", -30.1, -41.85, 0.09 + (i - 1) * 0.18, 3.94, 0.10, 0.165, 0, P.Oak, TRIM)
	end
	saunaBench(m, -41.43, 0.86)
	saunaBench(m, -40.68, 0.43)
	heater(m)
	bucket(m)
	W.controls(m, SAUNA, Layout.rooms.Sauna.u0 + Layout.typical, -38.48, -90)
end

local function build(parent: Instance)
	lapPool(parent)
	hotTub(parent)
	plunge(parent)
	screen(parent)
	sauna(parent)
end

return table.freeze({ build = build })
