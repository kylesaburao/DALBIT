--!strict
-- Physical self-service fixtures. Local +y faces the arriving guest, +x is their left.
-- The model pivot is the centre of the plinth at floor level. No dispensing state.
local N = require("./DataCentreNative")
local Fixture = require("./DataCentreLight").Fixture
local K = require("./DataCentreKitRooms")
local Circulation = require("./Circulation")
local P, Kit = N.P, N.Kit
local DECOR = table.freeze({ decor = true })
local HALF, FRONT = K.MachineWidth / 2, K.MachineDepth / 2
local TRAY, HEAD, CROWN = 0.85, 1.49, 2.16
local OUTLET = 0.17
local NAME = table.freeze({ pipe = "Supply", band = "Band", grip = "Grip", cap = "Cap", cup = "Cup" })

-- Reuse the house bilingual plate builder, moving its flush face from plate
-- space to the appliance frame. Sign line sizes below are in metres.
local function legend(m: Model, x: number, z: number, width: number, line: number, text: string)
	local scale = N.MetresPerStud
	local plate = Circulation.sign(m, "Legend", "x", 0, 0, 1, 0, width / scale, text, line / scale)
	plate.CFrame = N.cf(x, FRONT, z) * CFrame.new(0, 0, -Kit.Detail.SIGN_T / 2)
end

local function cabinet(m: Model, drink: string, accent: N.Finish)
	local inner, foot, sill = HALF - 0.08, 0.09, TRAY - 0.13
	local split = -0.29
	N.box(m, "Plinth", -inner, -FRONT, 0, inner, FRONT - 0.05, foot, P.Grate)
	N.box(m, "ServiceDoor", split, -FRONT, foot, HALF, FRONT - 0.04, sill, P.Walnut)
	for i = 1, 15 do
		local x = split + (i - 0.5) * (HALF - split) / 15
		N.boxAt(m, "Slat", x, FRONT - 0.02, (sill + foot) / 2, 0.057, 0.04, sill - foot, 0, P.Oak, DECOR)
	end
	-- Open return hatch above the removable cassette.
	N.box(m, "Cassette", -HALF, -FRONT, foot, split, FRONT, 0.39, P.Fin)
	N.box(m, "Bin", -HALF, -FRONT, 0.39, split, 0, sill, P.Hood)
	for _, x in { -HALF + 0.035, split - 0.035 } do
		N.boxAt(m, "Cheek", x, FRONT / 2, (sill + 0.39) / 2, 0.07, FRONT, sill - 0.39, 0, P.Stainless)
	end
	N.box(m, "DrainPan", -HALF, -FRONT, sill, HALF, FRONT, TRAY, P.Stainless)
	N.box(m, "Liner", -inner, -FRONT, TRAY, inner, -FRONT + 0.08, CROWN, P.BlackStone)
	for _, s in { -1, 1 } do
		N.box(m, "Jamb", s * inner, -FRONT, TRAY, s * HALF, FRONT, CROWN, accent)
		N.boxAt(
			m,
			"BronzeEdge",
			s * (HALF - 0.04),
			FRONT + 0.008,
			(TRAY + CROWN) / 2,
			0.027,
			0.016,
			CROWN - TRAY,
			0,
			P.Brass,
			DECOR
		)
	end
	N.box(m, "Header", -inner, -FRONT + 0.08, CROWN - 0.22, inner, FRONT, CROWN, P.Grate)
	N.box(m, Fixture.TaskStrip, -inner, -0.07, CROWN - 0.24, inner, 0.01, CROWN - 0.22, P.Glow, DECOR)
	legend(m, 0, CROWN - 0.11, 1.48, 0.056, drink .. "\n셀프 서비스   SELF SERVE")
	N.boxAt(m, "VentInsert", 0.325, FRONT + 0.01, 0.4, 1.02, 0.02, 0.476, 0, P.Hood, DECOR)
	for i = 1, 11 do
		N.boxAt(m, "Louvre", 0.325, FRONT + 0.03, 0.4 + (i - 6) * 0.036, 0.91, 0.02, 0.016, 0, P.Fin, DECOR)
	end
	N.boxAt(m, "Crown", 0, 0, CROWN + 0.018, K.MachineWidth, K.MachineDepth, 0.036, 0, P.Brass, DECOR)

	legend(m, (split - HALF) / 2, 0.26, 0.59, 0.038, "컵 반납  CUP RETURN")
end

local function controls(m: Model, accent: N.Finish)
	local rack = 0.6
	for _, x in { rack - 0.09, rack + 0.09 } do
		for i = 0, 3 do
			local z = TRAY + i * 0.095
			N.cylinder(m, NAME.cup, x, OUTLET, z, z + 0.085, 0.065, P.Ceramic, DECOR)
			N.cylinder(m, "Lip", x, OUTLET, z + 0.085, z + 0.095, 0.073, P.Stainless, DECOR)
		end
	end
	for _, x in { rack - 0.18, rack, rack + 0.18 } do
		N.cylinder(m, "Guide", x, OUTLET + 0.08, TRAY, TRAY + 0.42, 0.013, P.Brass, DECOR)
	end
	N.box(m, "Rack", rack - 0.22, -0.36, TRAY + 0.42, rack + 0.22, FRONT, TRAY + 0.58, P.Fin, DECOR)
	legend(m, rack, TRAY + 0.5, 0.42, 0.046, "컵  CUPS")
	local pivot = -0.59
	N.box(m, "Actuator", pivot - 0.21, -0.36, TRAY, pivot + 0.21, 0.04, HEAD, accent)
	N.box(m, "HandlePlate", pivot - 0.21, 0.04, HEAD - 0.16, pivot + 0.21, FRONT, HEAD, P.Fin, DECOR)
	legend(m, pivot, HEAD - 0.08, 0.42, 0.046, "당김  PULL")
	N.tube(m, "Pivot", pivot - 0.1, 0.08, 1.14, pivot + 0.1, 0.08, 1.14, 0.074, P.Stainless, DECOR)
	N.tube(m, "Lever", pivot, 0.08, 1.14, pivot, 0.36, 1.26, 0.025, P.Brass, DECOR)
	N.tube(m, NAME.grip, pivot - 0.13, 0.36, 1.26, pivot + 0.13, 0.36, 1.26, 0.043, P.Oak, DECOR)
	N.boxAt(m, "DripTray", 0, OUTLET, TRAY + 0.012, 0.53, 0.46, 0.024, 0, P.Hood, DECOR)
	for i = -5, 5 do
		N.boxAt(m, "Grate", i * 0.045, OUTLET, TRAY + 0.03, 0.021, 0.43, 0.012, 0, P.Stainless, DECOR)
	end
	local dock = TRAY + 0.036
	N.cylinder(m, "Dock", 0, OUTLET, dock, dock + 0.018, 0.12, P.Brass, DECOR)
	N.cylinder(m, NAME.cup, 0, OUTLET, dock + 0.018, dock + 0.15, 0.074, P.Ceramic, DECOR)
	N.cylinder(m, "CupWell", 0, OUTLET, dock + 0.15, dock + 0.155, 0.058, P.Hood, DECOR)
end

local function coffee(m: Model)
	N.cylinder(m, "Group", 0, OUTLET, HEAD - 0.16, HEAD, 0.14, P.Stainless, DECOR)
	N.tube(m, "Portafilter", 0, OUTLET, HEAD - 0.12, 0.28, OUTLET + 0.16, HEAD - 0.12, 0.033, P.Walnut, DECOR)
	N.cylinder(m, "Mill", 0, 0, HEAD, HEAD + 0.13, 0.14, P.Fin, DECOR)
	N.cylinder(m, "Hopper", 0, 0, HEAD + 0.13, HEAD + 0.36, 0.235, P.BrownGlass, DECOR)
	N.cylinder(m, NAME.cap, 0, 0, HEAD + 0.36, HEAD + 0.4, 0.25, P.Walnut, DECOR)
end

local function cold(m: Model)
	-- Continuous helical heat exchanger around a cylindrical cold reservoir.
	local turns, facets, radius = 4, 12, 0.225
	N.cylinder(m, "Chiller", 0, 0, HEAD, HEAD + 0.4, 0.18, P.Stainless, DECOR)
	local x, y, z = radius, 0, HEAD
	for i = 1, turns * facets do
		local angle = 2 * math.pi * i / facets
		local u, v, h = radius * math.cos(angle), radius * math.sin(angle), HEAD + 0.37 * i / (turns * facets)
		N.tube(m, "Coil", x, y, z, u, v, h, 0.022, P.Brass, DECOR)
		x, y, z = u, v, h
	end
	N.tube(m, NAME.pipe, x, y, z, 0, 0, z, 0.022, P.Brass, DECOR)
end

local function hot(m: Model)
	N.cylinder(m, "Kettle", 0.11, 0, HEAD, HEAD + 0.27, 0.23, P.Ceramic, DECOR)
	N.cylinder(m, NAME.cap, 0.11, 0, HEAD + 0.27, HEAD + 0.31, 0.205, P.Brass, DECOR)
	N.cylinder(m, "Knob", 0.11, 0, HEAD + 0.31, HEAD + 0.37, 0.055, P.Walnut, DECOR)
	N.tube(m, "Spout", -0.04, 0, HEAD + 0.08, -0.36, 0, HEAD + 0.28, 0.058, P.Ceramic, DECOR)
	N.tube(m, NAME.pipe, -0.36, 0, HEAD + 0.28, -0.36, 0, HEAD, 0.027, P.Stainless, DECOR)
	for _, h in { 0.06, 0.22 } do
		N.tube(m, "Loop", 0.28, 0, HEAD + h, 0.46, 0, HEAD + h, 0.024, P.Brass, DECOR)
	end
	N.cylinder(m, NAME.grip, 0.46, 0, HEAD + 0.04, HEAD + 0.24, 0.035, P.Walnut, DECOR)
end

local function cocoa(m: Model)
	N.cylinder(m, "Churn", 0, 0, HEAD, HEAD + 0.3, 0.255, P.Brass, DECOR)
	N.cylinder(m, "Motor", 0, 0, HEAD + 0.3, HEAD + 0.41, 0.115, P.Grate, DECOR)
	N.cylinder(m, "PaddleShaft", 0, 0.27, HEAD, HEAD + 0.29, 0.02, P.Stainless, DECOR)
	for _, h in { 0.08, 0.21 } do
		N.boxAt(m, "Paddle", 0, 0.27, HEAD + h, 0.31, 0.026, 0.05, 0, P.Walnut, DECOR)
	end
	N.cylinder(m, "WideSpout", 0, OUTLET, HEAD - 0.14, HEAD, 0.106, P.Brass, DECOR)
end

local function barley(m: Model)
	N.cylinder(m, "Urn", 0, 0, HEAD, HEAD + 0.37, 0.22, P.Fin, DECOR)
	for _, h in { 0.04, 0.32 } do
		N.cylinder(m, NAME.band, 0, 0, HEAD + h, HEAD + h + 0.03, 0.245, P.Brass, DECOR)
	end
	N.cylinder(m, "SightGlass", 0, 0.235, HEAD + 0.07, HEAD + 0.32, 0.036, P.Crystal, DECOR)
	for i = 1, 4 do
		N.boxAt(m, "Measure", 0, 0.272, HEAD + 0.07 + i * 0.05, 0.05, 0.012, 0.01, 0, P.Ceramic, DECOR)
	end
end

local HEADS = table.freeze({ coffee, cold, hot, cocoa, barley })
local Appliances = {}
function Appliances.build(parent: Instance, index: number)
	local bay = K.Lounges[index]
	local m = N.model(parent, "Dispenser")
	m.WorldPivot = N.cf(0, 0, 0)
	local accent = ({ P.Walnut, P.Stainless, P.TealVelvet, P.CognacLeather, P.Oak })[index]
	cabinet(m, bay.drink, accent)
	controls(m, accent)
	N.box(m, "Manifold", -0.38, -0.36, HEAD - 0.06, 0.38, 0.36, HEAD, P.Grate, DECOR)
	N.cylinder(m, "Nozzle", 0, OUTLET, HEAD - 0.21, HEAD - 0.06, 0.045, P.Stainless, DECOR)
	HEADS[index](m)
	m:PivotTo(N.cf(bay.machine.x, bay.machine.y, 0))
end
return table.freeze(Appliances)
