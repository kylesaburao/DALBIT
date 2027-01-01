--!strict
-- Sheet 09 training studio. Connected machines share one centreline.
-- U,V metres. Cardio faces west, press heads lie below the north rack.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture").fitted
local Fit = require("./Residence93SuitesFit")
local Decor = require("./ResidenceSocialDecor").fitted
local C = require("./Residence93EastCabinets")
local R = require("./Residence93")
local W = require("./Residence93WellnessKit")
local P, floor, TRIM = N.P, W.floor, W.trim
local GYM = R.Room.Gym
local Plan = require("./Residence93Plan")
-- Sheet 09 fixes the bar station. Keep the hip line far enough toward
-- the open end to clear the bar throughout a sit-up, in either direction.
local BAR = table.freeze({ u = -53.62, v = -14.64, post = 0.77, plate = 0.95, h = 1.42, hip = 0.98 })
local RUBBER = floor + 0.025
local RACK_TOP = 0.482
local HANDLE, GRIP = "Knurl", "Grip"

-- Local +Y points along the display normal. A continuous bezel encloses
-- a recessed screen and a pair of circular controls on the operator side.
local function westConsole(m: Model, u: number, v: number, h: number, width: number)
	local function pose(x: number)
		return N.cf(u + x, v, h) * CFrame.Angles(0, 0, -math.pi / 2)
	end
	Form.place(m, "ScreenHousing", pose(0), 0.28, width, 0.088, 0.046, P.Fin, TRIM)
	Form.rimAt(m, "MonitorBezel", pose(0.054), 0.28, width, 0.02, 0.046, 0.019, P.Stainless, TRIM)
	Form.place(m, "TouchGlass", pose(0.050), 0.242, width - 0.038, 0.012, 0.027, P.Lacquer, TRIM)
	local pivot = N.cf(u + 0.06, v, h + 0.029) * CFrame.Angles(0, 0, -math.pi / 2)
	W.ring(m, "Dial", pivot, 0.067, 0.008, 0.009, P.Celadon)
	N.tube(m, "Pointer", u + 0.06, v, h + 0.029, u + 0.06, v + 0.028, h + 0.065, 0.005, P.Brass, TRIM)
	for _, side in W.sides do
		local y = v + side * width / 4
		N.tube(m, "Control", u + 0.056, y, h - 0.072, u + 0.075, y, h - 0.072, 0.023, P.Fin, TRIM)
		N.tube(m, "Key", u + 0.075, y, h - 0.072, u + 0.081, y, h - 0.072, 0.016, P.Stainless, TRIM)
	end
end

local function pulley(parent: Instance, x: number, y: number, h: number, radius: number, span: number)
	for _, side in W.sides do
		local face = y + side * span
		local cf = N.cf(x, face + side * 0.013, h) * CFrame.Angles(math.pi / 2, 0, 0)
		W.ring(parent, "FlywheelRim", cf, radius, 0.026, 0.048, P.Fin)
		W.ring(parent, "HubTrim", cf, radius / 2, 0.026, 0.022, P.Stainless)
		for i = 1, 5 do
			local angle = i * math.pi * 2 / 5
			local a, b = x + radius * 0.67 * math.cos(angle), h + radius * 0.67 * math.sin(angle)
			N.tube(parent, "Bolt", a, face, b, a, face + side * 0.017, b, 0.021, P.Brass, TRIM)
		end
	end
end

local function treadmill(parent: Instance, u: number, v: number)
	local m = N.model(parent, "Treadmill")
	Form.rounded(m, "Drive", u, v, 2.55, 1.06, RUBBER, 0.20, 0, 0.095, P.Grate)
	Form.rounded(m, "MotorCover", u - 1.115, v, 0.30, 0.75, 0.20, 0.32, 0, 0.088, P.Fin)
	N.tube(m, "Roller", u + 1.24, v - 0.38, 0.225, u + 1.24, v + 0.38, 0.225, 0.035, P.Stainless, TRIM)
	N.boxAt(m, "Belt", u + 0.12, v, 0.22, 2.24, 0.76, 0.04, 0, P.Hood)
	for i = 1, 13 do
		N.boxAt(m, "Tread", u + 0.12 + (i - 7) * 0.17, v, 0.244, 0.025, 0.73, 0.008, 0, P.Fin, TRIM)
	end
	for _, side in W.sides do
		local y = v + side * 0.46
		Form.rounded(m, "FootRail", u, y, 2.55, 0.14, 0.20, 0.27, 0, 0.07, P.Fin)
		N.tube(m, "GripEnd", u - 0.28, y, 1.11, u - 0.25, y, 1.11, 0.041, P.Brass, TRIM)
		N.segment(m, "Riser", u - 0.81, y, 0.27, u - 0.98, y, 1.38, 0.075, P.Stainless)
		N.tube(m, GRIP, u - 0.94, y, 1.11, u - 0.28, y, 1.11, 0.041, P.Hood)
	end
	N.tube(m, "Bridge", u - 0.98, v - 0.46, 1.38, u - 0.98, v + 0.46, 1.38, 0.04, P.Stainless)
	westConsole(m, u - 0.92, v, 1.39, 0.74)
end

local function bike(parent: Instance, u: number, v: number)
	local m = N.model(parent, "Cycle")
	local x = u + 0.38
	for _, side in W.sides do
		local a = u + side * 0.74
		N.boxAt(m, "Foot", a, v, RUBBER + 0.045, 0.12, 0.9, 0.09, 0, P.Grate)
		N.segment(m, "Fork", a, v, RUBBER + 0.09, u, v, 0.47, 0.083, P.Stainless)
		local y = v + side * 0.23
		N.tube(m, "Crank", u, y, 0.47, u + 0.1 * side, y, 0.47 + 0.16 * side, 0.024, P.Fin, TRIM)
		N.boxAt(
			m,
			"Pedal",
			u + 0.1 * side,
			v + side * 0.31,
			0.47 + 0.16 * side,
			0.17,
			0.15,
			0.055,
			0,
			P.CognacLeather,
			TRIM
		)
	end
	N.tube(m, "Flywheel", u, v - 0.108, 0.47, u, v + 0.108, 0.47, 0.33, P.Grate)
	pulley(m, u, v, 0.47, 0.33, 0.108)
	N.tube(m, "Axle", u, v - 0.23, 0.47, u, v + 0.23, 0.47, 0.071, P.Brass)
	N.segment(m, "Post", u, v, 0.47, x, v, 0.92, 0.085, P.Stainless)
	local seat = N.boxAt(m, "Saddle", x, v, 0.96, 0.38, 0.46, 0.08, 90, P.CharcoalWool, W.seat)
	W.pad(seat, 0.18, P.CharcoalWool)
	Form.rounded(m, "SaddlePan", x, v, 0.34, 0.41, 0.89, 0.92, 90, 0.16, P.Fin, TRIM)
	R.seat(seat, R.Pose.Sit)
	N.segment(m, "Stem", u - 0.74, v, 0.12, u - 0.61, v, 1.24, 0.074, P.Fin)
	N.tube(m, GRIP, u - 0.61, v - 0.39, 1.24, u - 0.61, v + 0.39, 1.24, 0.041, P.Hood)
	westConsole(m, u - 0.65, v, 1.38, 0.31)
end

local function rower(parent: Instance, u: number, v: number)
	local m = N.model(parent, "Rower")
	local x, seatU = u - 0.92, u + 0.68
	for _, a in { x, u + 1.02 } do
		N.boxAt(m, "Foot", a, v, (0.28 + RUBBER) / 2, 0.13, 0.58, 0.28 - RUBBER, 0, P.Fin)
	end
	N.boxAt(m, "Guide", u, v, 0.33, 2.5, 0.19, 0.1, 0, P.Stainless)
	N.tube(m, "Rotor", x, v - 0.23, 0.55, x, v + 0.23, 0.55, 0.30, P.Grate)
	pulley(m, x, v, 0.55, 0.30, 0.23)
	N.cylinder(m, "MonitorStem", x, v, 0.83, 0.94, 0.028, P.Fin, TRIM)
	for _, side in W.sides do
		local y = v + side * 0.235
		Form.rounded(m, "Shoe", u - 0.44, y, 0.37, 0.21, 0.29, 0.37, 0, 0.095, P.CognacLeather)
		Form.rim(m, "HeelCup", u - 0.44, y, 0.37, 0.21, 0.37, 0.392, 0, 0.095, 0.015, P.Fin)
		N.boxAt(m, "Strap", u - 0.47, y, 0.39, 0.08, 0.21, 0.04, 0, P.Hood, TRIM)
	end
	N.tube(m, "Chain", x, v, 0.79, u + 0.24, v, 0.62, 0.015, P.Stainless, TRIM)
	N.tube(m, GRIP, u + 0.24, v - 0.38, 0.62, u + 0.24, v + 0.38, 0.62, 0.031, P.Hood, TRIM)
	N.boxAt(m, "Slider", seatU, v, 0.417, 0.36, 0.22, 0.074, 0, P.Fin)
	local seat = N.boxAt(m, "Carriage", seatU, v, 0.499, 0.57, 0.53, 0.09, 90, P.CharcoalWool, W.seat)
	W.pad(seat, 0.16, P.CharcoalWool)
	R.seat(seat, R.Pose.Sit)
	westConsole(m, x, v, 0.96, 0.35)
end

local function dumbbells(m: Model)
	local u, v = BAR.u + 0.26, -18.05
	local pitch = 0.318
	Form.rounded(m, "Cradle", u, v, pitch * 8, 0.59, Decor.rugTop, 0.25, 0, 0.084, P.Fin)
	for i = 1, 8 do
		local x = u + (i - 4.5) * pitch
		local radius = 0.141 - 0.011 * math.floor((i - 1) / 2)
		local h = 0.25 + radius
		N.tube(m, HANDLE, x, v - 0.16, h, x, v + 0.16, h, 0.026, P.Stainless, TRIM)
		for _, side in W.sides do
			N.tube(m, "Bell", x, v + side * 0.16, h, x, v + side * 0.26, h, radius, P.Hood, TRIM)
			local bell = N.cf(x, v + side * 0.267, h) * CFrame.Angles(math.pi / 2, 0, 0)
			W.ring(m, "BellRim", bell, radius, 0.014, 0.025, P.Grate)
			N.tube(m, "Boss", x, v + side * 0.26, h, x, v + side * 0.28, h, 0.037, P.Stainless, TRIM)
		end
	end
end

local function bench(parent: Instance)
	local m = N.model(parent, "FreeWeights")
	local x, v = BAR.u, BAR.v
	Decor.rug(m, x, -15.98, 0, 3.26, 4.65, P.CharcoalWool, P.OatmealLinen)
	for _, side in W.sides do
		local u = x + side * BAR.post
		local hook = BAR.h - 0.138
		local base = Decor.rugTop + 0.11
		N.boxAt(m, "RackFoot", u, v, Decor.rugTop + 0.055, 0.20, 1.30, 0.11, 0, P.Grate)
		N.boxAt(m, "Upright", u, v, (hook + base) / 2, 0.105, 0.13, hook - base, 0, P.Fin)
		N.boxAt(m, "Hook", u, v, BAR.h - 0.088, 0.14, 0.26, 0.10, 0, P.Stainless)
		N.boxAt(m, "Heel", u, v - 0.105, BAR.h + 0.032, 0.12, 0.05, 0.14, 0, P.Stainless)
		local plate = x + side * BAR.plate
		local race = N.cf(plate, v, BAR.h) * CFrame.Angles(0, 0, math.pi / 2)
		W.ring(m, "Plate", race, 0.356, 0.208, 0.288, P.Grate)
		W.ring(m, "SteelSleeve", race, 0.068, 0.208, 0.030, P.Stainless)
		local lip = N.cf(plate + side * 0.115, v, BAR.h) * CFrame.Angles(0, 0, math.pi / 2)
		W.ring(m, "Bumper", lip, 0.356, 0.022, 0.052, P.Hood)
		W.ring(m, "GripRing", lip, 0.218, 0.022, 0.019, P.Stainless)
		N.tube(m, "Collar", plate + side * 0.104, v, BAR.h, plate + side * 0.159, v, BAR.h, 0.098, P.Brass, TRIM)
		N.tube(m, HANDLE, x + side * 0.28, v, BAR.h, x + side * 0.55, v, BAR.h, 0.041, P.Fin, TRIM)
	end
	N.tube(m, "Bar", x - 1.2, v, BAR.h, x + 1.2, v, BAR.h, 0.038, P.Stainless)
	for _, shift in { 0.12, -1.80 } do
		local y = v + shift
		N.boxAt(m, "Foot", x, y, (0.32 + Decor.rugTop) / 2, 0.59, 0.13, 0.32 - Decor.rugTop, 0, P.Fin)
	end
	N.boxAt(m, "Spine", x, v - 0.83, 0.36, 0.24, 2.36, 0.08, 0, P.Grate)
	local seat = N.boxAt(
		m,
		"PressPad",
		x,
		v - BAR.hip,
		(0.40 + RACK_TOP) / 2,
		0.79,
		2.06,
		RACK_TOP - 0.40,
		180,
		P.CharcoalWool,
		W.seat
	)
	R.seat(seat, R.Pose.Lie)
	W.pad(seat, 0.12, P.CharcoalWool)
	Form.rounded(m, "HeadPad", x, v + 0.215, 0.79, 0.27, 0.40, RACK_TOP, 180, 0.08, P.CharcoalWool)
	dumbbells(m)
end

local function cable(parent: Instance)
	local m = N.model(parent, "CableCrossover")
	local u, v = -49.47, -9.94
	Form.rounded(m, "Rubber", u, v - 0.16, 4.12, 2.75, floor, RUBBER, 0, 0.24, P.CharcoalWool, TRIM)
	N.boxAt(m, "Overbar", u, v + 0.79, 2.32, 3.10, 0.14, 0.15, 0, P.Fin)
	for _, side in W.sides do
		local x = u + side * 1.49
		N.boxAt(m, "Base", x, v, RUBBER + 0.06, 0.55, 1.75, 0.12, 0, P.Grate)
		for _, endSign in W.sides do
			N.cylinder(m, "Guide", x, v + endSign * 0.79, RUBBER + 0.12, 2.245, 0.069, P.Stainless)
		end
		for i = 1, 10 do
			local h = RUBBER + 0.16 + (i - 1) * 0.089
			Form.rounded(m, "Stack", x, v, 0.44, 1.25, h - 0.04, h + 0.04, 0, 0.065, P.Hood)
			N.tube(m, "Port", x - side * 0.22, v, h, x - side * 0.232, v, h, 0.021, P.Grate, TRIM)
			if i == 5 then
				N.tube(m, "Selector", x - side * 0.232, v, h, x - side * 0.32, v, h, 0.018, P.Brass, TRIM)
				W.stone(m, "Knob", x - side * 0.32, v, h, 0.039, P.Fin)
			end
		end
		N.segment(m, "Top", x, v + 0.79, 2.23, x, v - 0.79, 2.23, 0.10, P.Fin)
		local endU = u + side * 0.33
		N.tube(m, "Pulley", x - 0.091, v - 0.79, 1.43, x + 0.091, v - 0.79, 1.43, 0.118, P.Brass, TRIM)
		local spool = N.cf(x - side * 0.101, v - 0.79, 1.43) * CFrame.Angles(0, 0, math.pi / 2)
		W.ring(m, "Sheave", spool, 0.126, 0.02, 0.026, P.Fin)
		N.tube(m, "ReturnCable", x, v, RUBBER + 1, x, v, 2.18, 0.016, P.Fin, TRIM)
		N.tube(m, "TopCable", x, v, 2.18, x, v - 0.65, 2.18, 0.016, P.Fin, TRIM)
		N.tube(m, "DropCable", x, v - 0.65, 2.18, x, v - 0.65, 1.43, 0.016, P.Fin, TRIM)
		N.tube(m, "Cable", x, v - 0.79, 1.43, endU, v - 0.09, 1.21, 0.016, P.Fin, TRIM)
	end
	N.tube(m, GRIP, u - 0.33, v - 0.09, 1.21, u + 0.33, v - 0.09, 1.21, 0.062, P.Hood)
end

local function reformer(parent: Instance)
	local m = N.model(parent, "Pilates")
	local u, v = -49.66, -14.54
	Form.rounded(m, "Base", u, v, 3.23, 1.14, floor, 0.28, 0, 0.145, P.Walnut)
	Form.rim(m, "RailLip", u, v, 3.23, 1.14, 0.28, 0.292, 0, 0.145, 0.028, P.Brass)
	for _, side in W.sides do
		local y = v + 0.49 * side
		N.tube(m, "Runner", u - 1.54, y, 0.32, u + 1.54, y, 0.32, 0.038, P.Stainless)
		local x, a = u - 1.39, v + side * 0.29
		N.cylinder(m, "PulleyPost", x, a, 0.28, 0.77, 0.037, P.Fin)
		N.tube(m, "Strap", x, a, 0.76, u - 0.92, v + side * 0.35, 0.52, 0.019, P.Fin, TRIM)
	end
	N.boxAt(m, "Carriage", u - 0.18, v, 0.33, 2.02, 0.79, 0.10, 0, P.Fin)
	local seat = N.boxAt(m, "Pad", u - 0.18, v, 0.435, 0.78, 2.00, 0.11, -90, P.CharcoalWool, W.seat)
	R.seat(seat, R.Pose.Lie)
	W.pad(seat, 0.13, P.CharcoalWool)
	for _, side in W.sides do
		local y = v + side * 0.42
		N.tube(m, "FootStrut", u + 1.36, y, 0.28, u + 1.28, y, 0.64, 0.041, P.Stainless)
		N.tube(m, "Spring", u + 0.82, v + side * 0.19, 0.336, u + 1.30, v + side * 0.19, 0.336, 0.024, P.Grate, TRIM)
		Form.rounded(m, "ShoulderStop", u - 0.92, v + side * 0.35, 0.16, 0.11, 0.49, 0.65, 0, 0.05, P.Hood, TRIM)
	end
	N.tube(m, "Footbar", u + 1.28, v - 0.48, 0.64, u + 1.28, v + 0.48, 0.64, 0.06, P.Grate)
end

local function exercise(parent: Instance)
	local m = N.model(parent, "Stretch")
	for i, u in { -53.72, -51.91 } do
		local finish = if i == 1 then P.OatmealLinen else P.TealVelvet
		Form.rounded(m, "Mat", u, -6.14, 1.18, 2.66, floor, RUBBER, 0, 0.115, finish, TRIM)
		Form.rim(m, "Binding", u, -6.14, 1.22, 2.70, floor, RUBBER, 0, 0.135, 0.02, P.Fabric)
		N.tube(m, "RolledEnd", u - 0.58, -5.18, RUBBER + 0.095, u + 0.58, -5.18, RUBBER + 0.095, 0.095, P.Fabric, TRIM)
	end
end

local function chiller(parent: Instance, u: number, v: number, h: number)
	local m = N.model(parent, "TowelChiller")
	local t = Fit.at(m, u, v, 90)
	local p = t.panel
	local back, front, fixed, thickness = -0.25, 0.27, 0.227, 0.02
	p("Back", 0, back - thickness / 2, 0.98, thickness, h, h + 0.56, P.Stainless)
	for _, side in W.sides do
		p("Cheek", side * 0.48, (back + front) / 2, thickness, front - back, h, h + 0.56, P.Stainless)
	end
	for i = 0, 2 do
		local z = h + i * 0.265
		-- The end caps carry the tracks. Keep the shelf behind both panes.
		local edge = if i == 1 then fixed - thickness else front
		p("Tray", 0, (back + edge) / 2, 0.94, edge - back, z, z + 0.03, P.Stainless)
		if i < 2 then
			for _, side in W.sides do
				local a, b = t.point(0.228 * side, 0)
				W.towel(m, a, b, 90, z + 0.03)
			end
		end
	end
	p("Glass", 0.235, fixed, 0.46, thickness, h + 0.03, h + 0.53, P.Glass, TRIM)
	local door = N.model(m, "ChillerDoor")
	local sliding = Fit.at(door, u, v, 90)
	sliding.panel("Leaf", -0.235, front - thickness / 2, 0.46, thickness, h + 0.03, h + 0.53, P.EclipseGlass, TRIM)
	local centre, along = sliding.point(-0.42, 0.296)
	local key = Form.rounded(door, "Pull", centre, along, 0.053, 0.052, h + 0.18, h + 0.36, 90, 0.022, P.Brass, TRIM)
	local a, b = sliding.point(-0.235, front)
	local frame = N.cf(a, b, h + 0.28, 90) * CFrame.Angles(math.pi / 2, 0, 0)
	Form.rimAt(door, "GlassFrame", frame, 0.46, 0.50, 0.012, 0.022, 0.012, P.Fin)
	R.slide(key, door, R.Slide.Cabinet, t.move(0.47, 0))
	p("Indicator", 0.34, 0.278, 0.12, 0.016, h + 0.539, h + 0.551, P.Glow, TRIM)
end

local function build(parent: Instance)
	local x, v, pitch = -57.65, -8.35, 3.53
	Form.rounded(parent, "CardioMat", x, -11.75, 3.44, 10.4, floor, RUBBER, 0, 0.26, P.CharcoalWool, TRIM)
	treadmill(parent, x, v)
	bike(parent, x, v - pitch)
	rower(parent, x, v - 2 * pitch)
	bench(parent)
	cable(parent)
	reformer(parent)
	exercise(parent)
	F.planter(parent, -58.85, -4.77, 0, 0.39, 1.84)
	C.case(parent, -56.96, -4.49, 180, 2.40, 0.65, 0.88, C.Stock.Towels)
	C.case(parent, -47.51, -6.22, 90, 3.84, 0.68, 0.88, C.Stock.Towels)
	for i = 1, 4 do
		W.towel(parent, -58.18 + i * 0.5, -4.51, 0, 0.88)
		W.towel(parent, -47.51, -6.43 - i * 0.31, 0, 0.88)
	end
	chiller(parent, -47.51, -5.12, 0.88)
	W.controls(parent, GYM, -52.63, Plan.rooms.Gym.v1 - Plan.typical / 2, 180)
end

return table.freeze({ build = build })
