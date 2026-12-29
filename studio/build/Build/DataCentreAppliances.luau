--!strict
-- Physical self-service fixtures. Local +y faces the arriving guest, +x is their left.
-- The model pivot is the centre of the plinth at floor level. No dispensing state.
local N = require("./DataCentreNative")
local Fixture = require("./DataCentreLight").Fixture
local K = require("./DataCentreKitRooms")
local Circulation = require("./Circulation")
local Union = require("./DataCentreUnion")
local P, Kit = N.P, N.Kit
local DECOR = table.freeze({ decor = true, CastShadow = false })
local HALF, FRONT = K.MachineWidth / 2, K.MachineDepth / 2
local S = K.Station
local TRAY, HEAD, CROWN = S.Tray, S.Head, S.FasciaBottom + S.HeaderHeight
local OUTLET, LINER, REAR = S.Outlet, S.Liner - FRONT, S.RearSetback - FRONT
local SIDES = table.freeze({ -1, 1 })
local INK = table.freeze({ plate = P.Grate, color = P.Ceramic })
local BRONZE = table.freeze({ plate = P.Fin, color = P.Ceramic })
local NAME = table.freeze({ pipe = "Supply", band = "Band", grip = "Grip", cap = "Cap", cup = "Cup" })

-- Reuse the house bilingual plate builder, moving its flush face from plate
-- space to the appliance frame. Sign line sizes below are in metres.
local function legend(m: Model, x: number, z: number, width: number, line: number, text: string, rear: boolean?)
	local scale = N.MetresPerStud
	local plate =
		Circulation.sign(m, "Legend", "x", 0, 0, 1, 0, width / scale, text, line / scale, if rear then BRONZE else INK)
	plate.CFrame = N.cf(x, if rear then REAR else FRONT, z, if rear then 180 else 0)
		* CFrame.new(0, 0, -Kit.Detail.SIGN_T / 2)
end

-- Repeated battens and individual grille blades are cut from one finish per panel.
local function panel(m: Model, count: number, piece: (number) -> BasePart)
	local parts: { BasePart } = {}
	for i = 1, count do
		table.insert(parts, piece(i - (count + 1) / 2))
	end
	parts[1].CanQuery = false
	Union.join(parts).Parent = m
end

local function service(m: Model, bay: K.Cafe, index: number)
	-- The rear faces seated guests. Keep all hardware inside the side returns
	-- so the queue and the gap to nearby seats stay clear.
	legend(
		m,
		0,
		CROWN - S.HeaderHeight / 2,
		S.LegendWidth,
		S.DrinkLine,
		"W" .. index .. "   " .. bay.title .. "\n" .. bay.drink,
		true
	)
	N.boxAt(m, "Access", 0, REAR - 0.009, 1.37, 1.55, 0.018, 0.79, 0, P.Walnut, DECOR)
	panel(m, S.VentCount, function(i)
		return N.boxAt(m, "Exhaust", 0, REAR - 0.027, 1.29 + i * S.VentPitch, 1.27, 0.018, 0.016, 0, P.Fin, DECOR)
	end)
	N.boxAt(m, "ServicePull", 0, REAR - 0.028, 1.62, 0.46, 0.02, 0.042, 0, P.Brass, DECOR)
	local face = FRONT + S.VentLayer
	N.boxAt(m, "VentInsert", 0.325, FRONT + S.VentLayer / 2, 0.4, 1.02, S.VentLayer, 0.476, 0, P.Hood, DECOR)
	panel(m, S.VentCount, function(i)
		return N.boxAt(
			m,
			"Louvre",
			0.325,
			face + S.VentLayer / 2,
			0.4 + i * S.VentPitch,
			0.91,
			S.VentLayer,
			0.016,
			0,
			P.Fin,
			DECOR
		)
	end)
	N.boxAt(m, "DrawerPull", 0.325, face + S.VentLayer / 2, 0.609, 0.34, S.VentLayer, 0.024, 0, P.Brass, DECOR)
end

local function cabinet(m: Model, bay: K.Cafe, accent: N.Finish)
	local inner, foot, sill = HALF - 0.08, 0.09, TRAY - 0.13
	local split = -0.29
	N.box(m, "Plinth", -inner, -FRONT, 0, inner, FRONT - 0.05, foot, P.Grate)
	N.box(m, "ServiceDoor", split, -FRONT, foot, HALF, FRONT - 0.04, sill, P.Walnut)
	panel(m, S.Slats, function(i)
		local x = (split + HALF) / 2 + i * (HALF - split) / S.Slats
		return N.boxAt(m, "Slat", x, FRONT - 0.02, (sill + foot) / 2, 0.057, 0.04, sill - foot, 0, P.Oak, DECOR)
	end)
	-- Open return hatch above the removable cassette.
	N.box(m, "Cassette", -HALF, -FRONT, foot, split, FRONT, 0.39, P.Fin)
	N.box(m, "Bin", -HALF, -FRONT, 0.39, split, 0, sill, P.Hood)
	for _, x in { -HALF + 0.035, split - 0.035 } do
		N.boxAt(m, "Cheek", x, FRONT / 2, (sill + 0.39) / 2, 0.07, FRONT, sill - 0.39, 0, P.Stainless)
	end
	N.box(m, "DrainPan", -HALF, -FRONT, sill, HALF, FRONT, TRAY, P.Stainless)
	N.box(m, "Liner", -inner, REAR, TRAY, inner, LINER, CROWN, P.BlackStone)
	N.box(m, "Reflector", -0.55, LINER, HEAD, 0.55, LINER + 0.018, S.FasciaBottom, P.Stainless, DECOR)
	for _, s in SIDES do
		N.box(m, "Jamb", s * inner, -FRONT, TRAY, s * HALF, FRONT, CROWN, accent)
		N.boxAt(m, "SideInlay", s * (HALF + S.SideLayer / 2), 0, 1.48, S.SideLayer, 0.69, 1.05, 0, P.Fin, DECOR)
		N.boxAt(m, "SideReveal", s * (HALF + S.SideLayer * 1.5), 0, 1.48, S.SideLayer, 0.64, 1, 0, accent, DECOR)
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
	N.box(m, "Header", -inner, LINER, S.FasciaBottom, inner, FRONT, CROWN, P.Grate)
	N.box(m, Fixture.TaskStrip, -inner, -0.07, S.FasciaBottom - 0.02, inner, 0.01, S.FasciaBottom, P.Glow, DECOR)
	legend(m, 0, CROWN - S.HeaderHeight / 2, S.LegendWidth, S.DrinkLine, bay.drink .. "\n셀프 서비스   SELF SERVE")
	N.boxAt(m, "Crown", 0, 0, CROWN + S.CapHeight / 2, K.MachineWidth, K.MachineDepth, S.CapHeight, 0, P.Brass, DECOR)

	legend(m, (split - HALF) / 2, 0.26, 0.62, S.CommandLine, "컵 반납  CUP RETURN")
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
	N.box(m, "Rack", rack - 0.22, LINER, TRAY + 0.42, rack + 0.22, FRONT, TRAY + 0.58, P.Fin, DECOR)
	legend(m, rack, TRAY + 0.5, 0.42, S.CommandLine, "컵  CUPS")
	local pivot = -0.59
	N.box(m, "Actuator", pivot - 0.21, LINER, TRAY, pivot + 0.21, 0.04, HEAD, accent)
	N.box(m, "HandlePlate", pivot - 0.21, 0.04, HEAD - 0.16, pivot + 0.21, FRONT, HEAD, P.Fin, DECOR)
	legend(m, pivot, HEAD - 0.08, 0.42, S.CommandLine, "당김  PULL")
	for _, s in SIDES do
		N.tube(m, "Escutcheon", pivot + s * 0.1, 0.08, 1.14, pivot + s * 0.119, 0.08, 1.14, 0.09, P.Brass, DECOR)
	end
	N.tube(m, "Pivot", pivot - 0.1, 0.08, 1.14, pivot + 0.1, 0.08, 1.14, 0.074, P.Stainless, DECOR)
	N.tube(m, "Lever", pivot, 0.08, 1.14, pivot, 0.36, 1.26, 0.025, P.Brass, DECOR)
	N.tube(m, NAME.grip, pivot - 0.13, 0.36, 1.26, pivot + 0.13, 0.36, 1.26, 0.043, P.Oak, DECOR)
	N.boxAt(m, "DripTray", 0, OUTLET, TRAY + 0.012, 0.53, 0.46, 0.024, 0, P.Hood, DECOR)
	panel(m, S.GrateCount, function(i)
		return N.boxAt(m, "Grate", i * S.GratePitch, OUTLET, TRAY + 0.03, 0.021, 0.43, 0.012, 0, P.Stainless, DECOR)
	end)
	local dock = TRAY + 0.036
	N.cylinder(m, "Dock", 0, OUTLET, dock, dock + 0.018, 0.12, P.Brass, DECOR)
	N.cylinder(m, NAME.cup, 0, OUTLET, dock + 0.018, dock + 0.15, 0.074, P.Ceramic, DECOR)
	N.cylinder(m, "CupWell", 0, OUTLET, dock + 0.15, dock + 0.155, 0.058, P.Hood, DECOR)
end

local function coffee(m: Model)
	N.cylinder(m, "Group", 0, OUTLET, HEAD - 0.16, HEAD, 0.14, P.Stainless, DECOR)
	N.tube(m, "Portafilter", 0, OUTLET, HEAD - 0.12, 0.28, OUTLET + 0.16, HEAD - 0.12, 0.033, P.Walnut, DECOR)
	N.cylinder(m, "Mill", 0, 0, HEAD, HEAD + 0.092, 0.14, P.Fin, DECOR)
	N.cylinder(m, "BurrCollar", 0, 0, HEAD + 0.092, HEAD + 0.13, 0.168, P.Brass, DECOR)
	N.cylinder(m, "Throat", 0, 0, HEAD + 0.13, HEAD + 0.172, 0.201, P.BrownGlass, DECOR)
	N.cylinder(m, "Hopper", 0, 0, HEAD + 0.172, HEAD + 0.36, 0.235, P.BrownGlass, DECOR)
	N.cylinder(m, "Beans", 0, 0, HEAD + 0.174, HEAD + 0.273, 0.225, P.Walnut, DECOR)
	N.cylinder(m, NAME.cap, 0, 0, HEAD + 0.36, HEAD + 0.4, 0.25, P.Brass, DECOR)
end

local function cold(m: Model)
	-- Continuous helical heat exchanger around a cylindrical cold reservoir.
	local turns, facets, radius = 4, 12, 0.225
	N.cylinder(m, "Chiller", 0, 0, HEAD, HEAD + 0.4, 0.18, P.Stainless, DECOR)
	local x, y, z = radius, 0, HEAD
	local coils: { BasePart } = {}
	for i = 1, turns * facets do
		local angle = 2 * math.pi * i / facets
		local u, v, h = radius * math.cos(angle), radius * math.sin(angle), HEAD + 0.37 * i / (turns * facets)
		table.insert(coils, N.tube(m, "Coil", x, y, z, u, v, h, 0.022, P.Brass, DECOR))
		x, y, z = u, v, h
	end
	coils[1].CanQuery = false
	Union.join(coils).Parent = m
	N.tube(m, NAME.pipe, x, y, z, 0, 0, z, 0.022, P.Brass, DECOR)
	N.tube(m, "ReturnLine", radius, 0, HEAD + 0.025, 0.31, 0, HEAD + 0.025, 0.021, P.Fin, DECOR)
	N.cylinder(m, "ColdValve", 0.31, 0, HEAD, HEAD + 0.09, 0.04, P.Stainless, DECOR)
	N.tube(m, "Butterfly", 0.25, 0, HEAD + 0.09, 0.37, 0, HEAD + 0.09, 0.016, P.Celadon, DECOR)
end

local function hot(m: Model)
	N.cylinder(m, "Steeper", 0.11, 0, HEAD, HEAD + 0.046, 0.175, P.Fin, DECOR)
	N.cylinder(m, "Kettle", 0.11, 0, HEAD + 0.046, HEAD + 0.227, 0.23, P.Celadon, DECOR)
	N.cylinder(m, "Shoulder", 0.11, 0, HEAD + 0.227, HEAD + 0.27, 0.19, P.Ceramic, DECOR)
	N.cylinder(m, NAME.cap, 0.11, 0, HEAD + 0.27, HEAD + 0.31, 0.205, P.Brass, DECOR)
	N.cylinder(m, "Knob", 0.11, 0, HEAD + 0.31, HEAD + 0.37, 0.055, P.Walnut, DECOR)
	N.tube(m, "Spout", -0.04, 0, HEAD + 0.08, -0.36, 0, HEAD + 0.28, 0.058, P.Ceramic, DECOR)
	N.tube(m, NAME.pipe, -0.36, 0, HEAD + 0.28, -0.36, 0, HEAD, 0.027, P.Stainless, DECOR)
	N.cylinder(m, "Strainer", -0.36, 0, HEAD, HEAD + 0.106, 0.065, P.Fin, DECOR)
	for _, h in { 0.06, 0.22 } do
		N.tube(m, "Loop", 0.28, 0, HEAD + h, 0.46, 0, HEAD + h, 0.024, P.Brass, DECOR)
	end
	N.cylinder(m, NAME.grip, 0.46, 0, HEAD + 0.04, HEAD + 0.24, 0.035, P.Walnut, DECOR)
end

local function cocoa(m: Model)
	N.cylinder(m, "Churn", 0, 0, HEAD, HEAD + 0.3, 0.255, P.Brass, DECOR)
	for _, side in SIDES do
		for _, height in { 0.08, 0.246 } do
			N.tube(m, "Bail", side * 0.248, 0, HEAD + height, side * 0.343, 0, HEAD + height, 0.015, P.Stainless, DECOR)
		end
		N.cylinder(m, NAME.grip, side * 0.343, 0, HEAD + 0.065, HEAD + 0.261, 0.023, P.Walnut, DECOR)
	end
	N.cylinder(m, "Motor", 0, 0, HEAD + 0.3, HEAD + 0.41, 0.115, P.Grate, DECOR)
	N.tube(m, "Drive", 0, 0, HEAD + 0.327, 0, 0.27, HEAD + 0.327, 0.041, P.Fin, DECOR)
	N.cylinder(m, "PaddleShaft", 0, 0.27, HEAD, HEAD + 0.29, 0.02, P.Stainless, DECOR)
	for _, h in { 0.08, 0.21 } do
		N.boxAt(m, "Paddle", 0, 0.27, HEAD + h, 0.31, 0.026, 0.05, 0, P.Walnut, DECOR)
	end
	N.cylinder(m, "WideSpout", 0, OUTLET, HEAD - 0.14, HEAD, 0.106, P.Brass, DECOR)
end

local function barley(m: Model)
	N.cylinder(m, "Urn", 0, 0, HEAD, HEAD + 0.37, 0.22, P.Fin, DECOR)
	N.cylinder(m, "Dome", 0, 0, HEAD + 0.37, HEAD + 0.395, 0.184, P.Ceramic, DECOR)
	N.cylinder(m, NAME.cap, 0, 0, HEAD + 0.395, HEAD + 0.418, 0.063, P.Brass, DECOR)
	N.cylinder(m, "Float", 0, 0.235, HEAD + 0.076, HEAD + 0.213, 0.024, P.Brass, DECOR)
	N.cylinder(m, "Tap", 0, OUTLET, HEAD - 0.112, HEAD - 0.06, 0.09, P.Fin, DECOR)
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
	cabinet(m, bay, accent)
	service(m, bay, index)
	controls(m, accent)
	N.box(m, "Manifold", -0.38, LINER, HEAD - 0.06, 0.38, 0.36, HEAD, P.Grate, DECOR)
	N.cylinder(m, "Nozzle", 0, OUTLET, HEAD - 0.21, HEAD - 0.06, 0.045, P.Stainless, DECOR)
	HEADS[index](m)
	m:PivotTo(N.cf(bay.machine.x, bay.machine.y, 0))
end
return table.freeze(Appliances)
