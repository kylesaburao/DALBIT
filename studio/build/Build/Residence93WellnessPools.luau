--!strict
-- Bathing court fit-out. StructurePlan owns clear liner faces, waterlines
-- and depths. Stair origins are points on those faces, descending along +V
-- in their own frames. Steps are fixed stone. Seats and fixtures stay editable.
-- screenWall also builds just the upright courses for the fitted exchange.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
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
local STRIP = 1.8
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
		-- A broad dark band immediately behind a pale ceramic nose remains
		-- legible under the lap water, with both ends clear of the rail.
		local lap = b == Plan.basins.lap
		local grip, nose = if lap then 0.064 else 0.05, if lap then 0.028 else 0.016
		a, c = at(0, i * pitch - (if lap then 0.068 else 0.05))
		local span = if lap and (i == 1 or i == n) then 2 * (side - RAIL * 3) else width - 0.06
		Form.rounded(
			stone,
			"Grip",
			a,
			c,
			span,
			grip,
			h,
			h + 0.008,
			yaw,
			grip / 2,
			if lap then P.BlackStone else P.Grate,
			TRIM
		)
		local noseU, noseV = at(0, i * pitch - (if lap then 0.017 else 0.012))
		Form.rounded(
			stone,
			"Nosing",
			noseU,
			noseV,
			width - 0.06,
			nose,
			h,
			h + 0.006,
			yaw,
			nose / 2,
			if lap then P.Ceramic else P.Stainless,
			TRIM
		)
		if i == 1 or i == n then
			local x, y = at(0, i * pitch + 0.008)
			local bezel = N.cf(x, y, h - drop / 2, yaw) * CFrame.Angles(math.pi / 2, 0, 0)
			Form.rimAt(m, "StepBezel", bezel, width * 0.6 + 0.032, 0.067, 0.016, 0.016, 0.016, P.Stainless)
			local lens = N.boxAt(m, "StepLight", x, y, h - drop / 2, width * 0.6, 0.016, 0.035, yaw, P.Glow, TRIM)
			N.Kit.light(lens, STEP_GLOW, Enum.NormalId.Front)
		end
	end
	N.Kit.structural(stone)
	local startU, startV = at(side, pitch / 2)
	local endU, endV = at(side, run - pitch / 2)
	local startH, endH = W.floor - drop, W.floor - n * drop
	local height = 0.84
	local function foot(x: number, y: number, z: number)
		N.cylinder(m, "Post", x, y, z, z + height, RAIL, P.Stainless)
		W.ring(m, "Socket", N.cf(x, y, z + RAIL / 2), RAIL * 2.5, RAIL, RAIL * 1.5, P.Stainless)
		W.ring(m, "Ferrule", N.cf(x, y, z + RAIL * 2), RAIL * 1.5, RAIL * 2, RAIL / 2, P.Grate)
		W.stone(m, "Elbow", x, y, z + height, RAIL, P.Stainless)
	end
	foot(startU, startV, startH)
	foot(endU, endV, endH)
	N.tube(m, "GripRail", startU, startV, startH + height, endU, endV, endH + height, RAIL, P.Stainless)
end

local function underwater(m: Model, u: number, v: number, h: number, yaw: number)
	local function bezel(distance: number)
		local a, b = F.offset(u, v, yaw, 0, distance)
		return N.cf(a, b, h, yaw) * CFrame.Angles(math.pi / 2, 0, 0)
	end
	Form.place(m, "Recess", bezel(0.012), 0.44, 0.15, 0.024, 0.052, P.Grate, TRIM)
	Form.rimAt(m, "LensTrim", bezel(0.037), 0.44, 0.15, 0.026, 0.052, 0.026, P.Stainless)
	Form.rimAt(m, "LensSeal", bezel(0.035), 0.388, 0.098, 0.022, 0.026, 0.01, P.Fin)
	for _, sign in W.sides do
		local a, b = F.offset(u, v, yaw, sign * 0.207, 0.05)
		local x, y = F.offset(u, v, yaw, sign * 0.207, 0.054)
		N.tube(m, "Bolt", a, b, h, x, y, h, 0.008, P.Fin, TRIM)
	end
	local a, b = F.offset(u, v, yaw, 0, 0.034)
	local lens = N.boxAt(m, "SubmergedLens", a, b, h, 0.35, 0.02, 0.078, yaw, P.Glow, TRIM)
	W.wash(lens, Enum.NormalId.Front, SPA)
end

local function lapSteps(m: Model)
	local b = Plan.basins.lap
	steps(m, b, b.u0, b.v1 - STRIP / 2, -90, STRIP, STRIP, 6)
end

local function lapPool(parent: Instance)
	local b = Plan.basins.lap
	local m = basin(parent, "LapPool", b, false)
	lapSteps(m)
	-- Keep the dashed tile line centred in the uninterrupted lane.
	local middle = (b.v0 + b.v1 - STRIP) / 2
	local pitch = (b.u1 - b.u0) / 19
	for i = 1, 19 do
		local x = b.u0 + (i - 0.5) * pitch
		Form.rounded(
			m,
			"LaneMark",
			x,
			middle,
			pitch * 0.58,
			0.08,
			-b.depth,
			-b.depth + 0.008,
			0,
			0.04,
			P.BlackStone,
			TRIM
		)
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
	Form.rounded(m, "Foot", u, v, 0.68, 0.48, -b.depth, h, 180, 0.12, P.BlackStone)
	local seat = N.boxAt(m, "DipSeat", u, v, h + SEAM / 2, 0.88, 0.58, SEAM, 180, P.Stone, W.seat)
	R.seat(seat, R.Pose.Soak)
	W.pad(seat, 0.11, P.Stone)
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
	Form.rounded(m, "Pedestal", x(BANK_DEPTH / 2), v, width, BANK_DEPTH, -b.depth, ledge, yaw, 0.12, P.Paving)
	local seat = N.boxAt(m, "SoakSeat", seatU, v, h - SEAM / 2, width - SEAM, 0.62, SEAM, yaw, P.Stone, W.seat)
	R.seat(seat, if reclined then R.Pose.Recline else R.Pose.Soak)
	W.pad(seat, 0.12, P.Stone)
	local back = if reclined then 0.34 else 0.21
	local high = W.floor + 0.055
	local angle = math.atan((back - r) / (high - ledge))
	local cf = N.cf(x((back + r) / 2), v, (high + ledge) / 2, yaw) * CFrame.Angles(math.pi / 2 + angle, 0, 0)
	Form.place(m, "Shoulder", cf, 0.74, (high - ledge) / math.cos(angle), 0.05, 0.136, P.Ceramic, TRIM)
	for _, sign in W.sides do
		local cap = N.cf(x(r), v + sign * 0.317, high) * CFrame.Angles(math.pi / 2, 0, 0)
		W.ring(m, "NeckWelt", cap, r, 0.014, 0.022, P.Stainless)
	end
	N.tube(m, "NeckRoll", x(r), v - 0.31, high, x(r), v + 0.31, high, r, P.Fin, TRIM)
	local switchV = v + side * 0.48
	N.cylinder(m, "SwitchPost", x(0.26), switchV, ledge, W.floor, 0.078, P.Stainless, TRIM)
	W.ring(m, "ButtonTrim", N.cf(x(0.26), switchV, W.floor + SEAM / 3), 0.078, SEAM * 2 / 3, 0.016, P.Fin)
	local button = N.cylinder(m, "JetButton", x(0.26), switchV, W.floor, W.floor + SEAM, 0.062, P.Glow, TRIM)
	local u = x(BANK_DEPTH - 0.1)
	local offset = side * 0.21
	W.ring(m, "JetRing", N.cf(u, v + offset, (ledge + h) / 2), 0.093, SEAM, 0.02, P.Stainless)
	W.ring(m, "IntakeRing", N.cf(u, v - offset, (ledge + h) / 2), 0.093, SEAM, 0.02, P.Stainless)
	N.cylinder(m, "Intake", u, v - offset, ledge, h, 0.073, P.Grate, TRIM)
	for i = -2, 2 do
		local a = 0.024 * i
		local length = 2 * math.sqrt(0.063 ^ 2 - a ^ 2)
		Form.rounded(m, "Strainer", u + a, v - offset, 0.009, length, h, h + 0.008, 0, 0.0045, P.Stainless, TRIM)
	end
	N.cylinder(m, "JetWell", u, v + offset, ledge, h, 0.073, P.Fin, TRIM)
	W.ring(m, "JetLip", N.cf(u, v + offset, h + 0.005), 0.063, 0.01, 0.008, P.Stainless)
	-- Keep the emitter's local Y vertical and its top at the outlet face.
	local nozzle = Form.rounded(m, "JetNozzle", u, v + offset, 0.10, 0.10, h, h + 0.012, yaw, 0.044, P.Grate, TRIM)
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

local DATUM = 2.66 -- BathScreen survey, measured above G
local SCREEN = table.freeze({
	name = "BathScreen",
	backing = "Backing",
	flute = "Flute",
	strip = "WallWash",
	count = 28,
	height = DATUM - W.floor,
})
local START, STOP, BACK = -37.7, Layout.rooms.Bathhouse.u1, -33.5
local FACE, MOSS = BACK + 0.1, 0.41

-- Add one quarter of the clear height. Keep the planter at the foot
-- and the light's recess and flute reveals registered to the top.
local function screenWall(m: Instance)
	local top = DATUM + SCREEN.height / 4
	local wall = N.box(m, SCREEN.backing, START, BACK, W.floor, STOP, FACE, top, P.Walnut)
	N.Kit.structural(wall)
	local stride = (STOP - START) / SCREEN.count
	local radius = 0.02
	for i = 1, SCREEN.count do
		local u = START + (i - 0.5) * stride
		N.cylinder(m, SCREEN.flute, u, FACE + radius, MOSS, top - radius / 2, radius, P.Oak, TRIM)
	end
	local lo, edge = top - (FACE - BACK), FACE + 2 * radius
	local strip = N.box(m, SCREEN.strip, START, edge, lo, STOP, edge + 2 * radius, lo + 0.03, P.Glow, TRIM)
	W.wash(strip, Enum.NormalId.Bottom, SPA)
end

local function screen(parent: Instance)
	local m = N.model(parent, SCREEN.name)
	screenWall(m)
	local front, endBed = BACK + 0.38, -31.2
	local width, depth = endBed - START, front - FACE
	local x, y = (START + endBed) / 2, front - depth / 2
	Form.bowl(m, "Trough", x, y, width, depth, W.floor, 0.37, 0, 0.11, SEAM, P.BlackStone, {})
	Form.rounded(
		m,
		"Moss",
		x,
		y,
		width - 2 * SEAM,
		depth - 2 * SEAM,
		W.floor + SEAM,
		MOSS,
		0,
		0.11 - SEAM,
		P.Lawn,
		TRIM
	)
	for i = 1, 15 do
		W.fern(m, START + (i - 0.5) * width / 15, front - 0.12, 0, MOSS, 0.21)
	end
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
		W.pad(seat, 0.042, P.Oak)
		for j = 1, 5 do
			local y = v + (j - 3) * 0.12
			Form.rounded(m, "Joint", x, y, pitch - 0.018, 0.009, h, h + 0.004, 0, 0.0045, P.Walnut, TRIM)
		end
	end
	N.tube(
		m,
		"Bullnose",
		u - width / 2,
		v + depth / 2,
		h - 0.025,
		u + width / 2,
		v + depth / 2,
		h - 0.025,
		0.025,
		P.Oak,
		TRIM
	)
	local y = v + depth / 2
	local strip = N.boxAt(m, "ConcealedGlow", u, y - 0.043, low - 0.015, width, 0.036, 0.03, 0, P.Glow, TRIM)
	W.wash(strip, Enum.NormalId.Bottom, SAUNA)
end

local function heater(m: Model)
	local u, v = -28.73, -39.5
	N.cylinder(m, "Heater", u, v, W.floor, 0.73, 0.34, P.Grate)
	W.ring(m, "Crown", N.cf(u, v, 0.745), 0.36, 0.03, 0.038, P.Stainless)
	for i = 1, 7 do
		local t = math.pi * 2 * i / 7
		local x, y = u + 0.223 * math.sin(t), v + 0.223 * math.cos(t)
		local radius = 0.078 + (i % 3) * 0.006
		W.stone(m, "HeaterStone", x, y, 0.73 + radius, radius, if i % 2 == 0 then P.BlackStone else P.Charcoal)
	end
	W.stone(m, "Capstone", u, v, 0.848, 0.118, P.BlackStone)
	for i = 1, 3 do
		W.ring(m, "HeaterBand", N.cf(u, v, 0.18 * i), 0.351, 0.019, 0.011, P.Stainless)
	end
	for _, side in W.sides do
		local x = u + side * 0.47
		for _, endSign in W.sides do
			local y = v + endSign * 0.55
			Form.rounded(m, "Post", x, y, 0.08, 0.08, W.floor, 1, 0, 0.018, P.Oak)
		end
		for i = 1, 5 do
			local h = i * 0.18
			N.tube(m, "HeaterRail", x, v - 0.51, h, x, v + 0.51, h, 0.033, P.Oak)
			local y = v + side * 0.55
			N.tube(m, "HeaterRail", u - 0.43, y, h, u + 0.43, y, h, 0.033, P.Oak)
		end
	end
end

local function bucket(m: Model)
	local u, v = -31.72, -39.81
	Form.bowl(m, "Pail", u, v, 0.4, 0.4, W.floor, 0.35, 0, 0.2, 0.02, P.Walnut, {})
	for _, h in { 0.06, 0.325 } do
		W.ring(m, "Band", N.cf(u, v, h), 0.207, 0.03, 0.007, P.Fin)
	end
	N.cylinder(m, "Waterline", u, v, W.floor + 0.02, 0.304, 0.18, P.Water, TRIM)
	for _, side in W.sides do
		N.tube(m, "Lug", u, v + side * 0.2, 0.282, u, v + side * 0.252, 0.282, 0.025, P.Fin, TRIM)
	end
	local handle = N.cf(u, v, 0.282) * CFrame.Angles(0, 0, math.pi / 2)
	W.ring(m, "Bail", handle, 0.237, 0.022, 0.017, P.Brass)
	N.tube(m, "Ladle", u + 0.02, v, 0.358, u - 0.28, v, 0.65, 0.021, P.Oak, TRIM)
	Form.bowl(m, "Scoop", u + 0.085, v, 0.15, 0.15, 0.29, 0.371, 0, 0.075, 0.012, P.Oak, TRIM)
	W.ring(m, "LadleRim", N.cf(u + 0.085, v, 0.377), 0.078, 0.012, 0.015, P.Fin)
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

return table.freeze({ build = build, screen = SCREEN, screenWall = screenWall, lapSteps = lapSteps })
