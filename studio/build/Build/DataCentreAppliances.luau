--!strict
-- Physical self-service fixtures. Local +y faces the arriving guest, +x is their left.
-- The model pivot is the centre of the plinth at floor level. No dispensing state.
local N = require("./DataCentreNative")
local Fixture = require("./DataCentreLight").Fixture
local K = require("./DataCentreKitRooms")
local Circulation = require("./Circulation")
local Union = require("./DataCentreUnion")
local Joinery = require("./DataCentreJoinery")
local P, Kit = N.P, N.Kit
local DECOR = table.freeze({ decor = true, CastShadow = false })
local HALF, FRONT = K.MachineWidth / 2, K.MachineDepth / 2
local S = K.Station
local TRAY, HEAD, CROWN = S.Tray, S.Head, S.FasciaBottom + S.HeaderHeight
local OUTLET, LINER, REAR = S.Outlet, S.Liner - FRONT, S.RearSetback - FRONT
local SIDES = table.freeze({ -1, 1 })
local INK = table.freeze({ plate = P.Grate, color = P.Ceramic, light = K.PlateLightInfluence })
local BRONZE = table.freeze({ plate = P.Fin, color = P.Ceramic, light = K.PlateLightInfluence })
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

-- The return flap sits behind its brass lip, above the removable cassette.
local function returnHatch(m: Model, split: number, bottom: number, sill: number)
	local x, z = (split - HALF) / 2, (sill + bottom) / 2
	local depth, lip = 0.032, 0.021
	local face = FRONT - depth
	N.box(m, "Bin", -HALF, -FRONT, bottom, split, face, sill, P.Hood)
	local function corner(u: number, v: number)
		return { N.xyz(x + u * 0.23, face + depth / 2, z + v * 0.09) }
	end
	local corners = { corner(-1, -1), corner(1, -1), corner(1, 1), corner(-1, 1) }
	local section = { across = lip / N.MetresPerStud, depth = depth / N.MetresPerStud }
	Kit.run(m, "ReturnTrim", corners, section, P.Brass, { closed = true, decor = true, CastShadow = false })
end

local function cabinet(m: Model, bay: K.Cafe, accent: N.Finish, moulds: Joinery.Stock)
	local inner, foot, sill = HALF - 0.08, 0.09, TRAY - 0.13
	local split = -0.29
	local function layer(
		name: string,
		x: number,
		y: number,
		width: number,
		depth: number,
		lo: number,
		hi: number,
		finish: N.Finish
	)
		Joinery.place(m, moulds.cabinet, name, N.cf(x, y, (lo + hi) / 2), width, depth, hi - lo, finish, true)
	end
	layer("Plinth", 0, 0, 2 * inner, K.MachineDepth - 0.08, 0, foot - K.ToeLight, P.Grate)
	layer("ToeLight", 0, 0, 2 * inner, K.MachineDepth - 0.08, foot - K.ToeLight, foot, P.Glow)
	layer("ServiceDoor", (split + HALF) / 2, -0.02, HALF - split, K.MachineDepth - 0.04, foot, sill, P.Walnut)
	panel(m, S.Slats, function(i)
		local x = (split + HALF) / 2 + i * (HALF - split) / S.Slats
		return N.boxAt(m, "Slat", x, FRONT - 0.02, (sill + foot) / 2, 0.057, 0.04, sill - foot, 0, P.Oak, DECOR)
	end)
	local cassetteTop = 0.39
	layer("Cassette", (split - HALF) / 2, 0, split + HALF, K.MachineDepth, foot, cassetteTop, P.Fin)
	returnHatch(m, split, cassetteTop, sill)
	layer("Belt", 0, 0, K.MachineWidth, K.MachineDepth, sill, TRAY - 0.035, P.Oak)
	layer("DrainPan", 0, 0, K.MachineWidth, K.MachineDepth, TRAY - 0.035, TRAY, P.Grate)
	N.box(m, "Liner", -inner, REAR, TRAY, inner, LINER, S.FasciaBottom, P.BlackStone)
	N.box(m, "Reflector", -0.55, LINER, HEAD, 0.55, LINER + 0.018, S.FasciaBottom, P.Stainless, DECOR)
	for _, s in SIDES do
		N.box(m, "Jamb", s * inner, -FRONT, TRAY, s * HALF, FRONT, S.FasciaBottom, accent)
		N.boxAt(m, "SideInlay", s * (HALF + S.SideLayer / 2), 0, 1.48, S.SideLayer, 0.69, 1.05, 0, P.Fin, DECOR)
		N.boxAt(m, "SideReveal", s * (HALF + S.SideLayer * 1.5), 0, 1.48, S.SideLayer, 0.64, 1, 0, accent, DECOR)
		N.boxAt(
			m,
			"BronzeEdge",
			s * (HALF - 0.04),
			FRONT + 0.008,
			(TRAY + S.FasciaBottom) / 2,
			0.027,
			0.016,
			S.FasciaBottom - TRAY,
			0,
			P.Brass,
			DECOR
		)
	end
	layer(
		"Header",
		0,
		S.RearSetback / 2,
		K.MachineWidth,
		K.MachineDepth - S.RearSetback,
		S.FasciaBottom,
		CROWN,
		P.Grate
	)
	N.box(m, Fixture.TaskStrip, -inner, -0.07, S.FasciaBottom - 0.02, inner, 0.01, S.FasciaBottom, P.Glow, DECOR)
	legend(m, 0, CROWN - S.HeaderHeight / 2, S.LegendWidth, S.DrinkLine, bay.drink .. "\n셀프 서비스   SELF SERVE")
	layer("Crown", 0, 0, K.MachineWidth, K.MachineDepth, CROWN, CROWN + S.CapHeight, P.Brass)

	legend(m, (split - HALF) / 2, 0.26, 0.62, S.CommandLine, "컵 반납  CUP RETURN")
end

local function controls(m: Model, accent: N.Finish)
	local rack, pivot = S.CupX, S.LeverX
	local bottom = TRAY + S.LegendRise
	local face = FRONT - S.FaceInset
	local grip = TRAY + S.GripRise
	local axis = TRAY + S.PivotRise
	N.box(m, "Rack", rack - 0.20, LINER, TRAY, rack + 0.20, 0.06, HEAD - 0.12, P.Fin, DECOR)
	for _, x in { rack - 0.09, rack + 0.09 } do
		for i = 0, 4 do
			local z = TRAY + i * 0.095
			N.cylinder(m, NAME.cup, x, OUTLET, z, z + 0.079, 0.065, P.Ceramic, DECOR)
			N.cylinder(m, "Lip", x, OUTLET, z + 0.079, z + 0.095, 0.073, P.Stainless, DECOR)
		end
	end
	for _, x in { rack - 0.18, rack, rack + 0.18 } do
		N.cylinder(m, "Guide", x, OUTLET + 0.08, TRAY, TRAY + 0.48, 0.013, P.Brass, DECOR)
	end
	N.box(m, "CupRail", rack - 0.21, OUTLET + 0.095, TRAY, rack + 0.21, FRONT, TRAY + 2 * S.LegendRise, P.Grate, DECOR)
	legend(m, rack, bottom, 0.42, S.CommandLine, "컵  CUPS")
	N.box(m, "Actuator", pivot - 0.21, LINER, TRAY, pivot + 0.21, face, HEAD, accent)
	N.box(m, "HandlePlate", pivot - 0.21, face, TRAY, pivot + 0.21, FRONT, TRAY + 2 * S.LegendRise, P.Grate, DECOR)
	legend(m, pivot, bottom, 0.42, S.CommandLine, "당김  PULL")
	N.tube(m, "Escutcheon", pivot, face, axis, pivot, face + 0.043, axis, 0.092, P.Brass, DECOR)
	N.tube(m, "Pivot", pivot, face + 0.043, axis, pivot, face + 0.083, axis, 0.063, P.Fin, DECOR)
	N.tube(m, "Lever", pivot, face + 0.083, axis, pivot, FRONT, grip, 0.022, P.Stainless, DECOR)
	N.cylinder(m, NAME.grip, pivot, FRONT, grip - S.GripHeight / 2, grip + S.GripHeight / 2, S.GripRadius, P.Oak, DECOR)
	N.boxAt(m, "ViewLamp", pivot, face + 0.01, axis - 0.126, 0.08, 0.02, 0.018, 0, P.Glow, DECOR)
	N.boxAt(m, "DripTray", 0, OUTLET, TRAY + 0.012, 0.53, 0.46, 0.024, 0, P.Hood, DECOR)
	panel(m, S.GrateCount, function(i)
		return N.boxAt(m, "Grate", i * S.GratePitch, OUTLET, TRAY + 0.03, 0.021, 0.43, 0.012, 0, P.Stainless, DECOR)
	end)
	local dock = TRAY + 0.036
	N.cylinder(m, "Dock", 0, OUTLET, dock, dock + 0.018, 0.12, P.Brass, DECOR)
	N.cylinder(m, NAME.cup, 0, OUTLET, dock + 0.018, dock + 0.15, 0.074, P.Ceramic, DECOR)
	N.cylinder(m, "Glaze", 0, OUTLET, dock + 0.055, dock + 0.073, 0.076, P.Celadon, DECOR)
	N.cylinder(m, "CupWell", 0, OUTLET, dock + 0.15, dock + 0.155, 0.058, P.Hood, DECOR)
end

local function coffee(m: Model)
	N.cylinder(m, "Group", 0, OUTLET, HEAD - 0.16, HEAD, 0.14, P.Stainless, DECOR)
	N.tube(m, "Portafilter", 0, OUTLET, HEAD - 0.12, 0.28, OUTLET + 0.16, HEAD - 0.12, 0.033, P.Walnut, DECOR)
	N.cylinder(m, "Mill", 0, 0, HEAD, HEAD + 0.092, 0.14, P.Fin, DECOR)
	N.cylinder(m, "BurrCollar", 0, 0, HEAD + 0.092, HEAD + 0.13, 0.168, P.Brass, DECOR)
	local y, throat = 0.095, HEAD + 0.13
	local bottom, rim = throat + 0.049, throat + 0.156
	N.cylinder(m, "Throat", 0, y, throat, bottom, S.HopperBase, P.Fin, DECOR)
	local steps: { BasePart } = {}
	local rise = (rim - bottom) / S.HopperSteps
	for i = 1, S.HopperSteps do
		local r = S.HopperBase + (S.HopperRim - S.HopperBase) * i / S.HopperSteps
		local z = bottom + (i - 1) * rise
		table.insert(steps, N.cylinder(m, "Hopper", 0, y, z, z + rise, r, P.BrownGlass, DECOR))
	end
	table.insert(steps, N.cylinder(m, "Barrel", 0, y, rim, rim + 0.086, S.HopperRim, P.BrownGlass, DECOR))
	steps[1].CanQuery = false
	Union.join(steps).Parent = m
	N.cylinder(m, "Beans", 0, y, rim, rim + 0.055, S.HopperRim - 0.01, P.Walnut, DECOR)
	panel(m, S.HopperFins, function(i)
		local angle = 2 * math.pi * i / S.HopperFins
		local x, v = S.HopperRim * math.cos(angle), y + S.HopperRim * math.sin(angle)
		return N.cylinder(m, "Knurl", x, v, rim + 0.006, rim + 0.061, 0.021, P.Fin, DECOR)
	end)
	N.cylinder(m, NAME.cap, 0, y, rim + 0.086, rim + 0.113, S.HopperRim + 0.013, P.Brass, DECOR)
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

local function bowl(m: Model, name: string, x: number, diameter: number, finish: N.Finish)
	local part = N.boxAt(m, name, x, 0, HEAD + diameter / 2, diameter, diameter, diameter, 0, finish, DECOR) :: Part
	part.Shape = Enum.PartType.Ball
end

local function hot(m: Model)
	-- The jade pot sits to the left of the central outlet. An arch clears
	-- its lid and two brass eyes carry the handle on the shoulders.
	local x = 0.276
	local axis = HEAD + S.JadeSize / 2
	local radius = S.JadeSize / 2 + 0.029
	N.cylinder(m, "Steeper", x, 0, HEAD, HEAD + 0.046, 0.137, P.Fin, DECOR)
	bowl(m, "Kettle", x, S.JadeSize, P.Celadon)
	N.cylinder(m, NAME.cap, x, 0, HEAD + S.JadeSize - 0.022, HEAD + S.JadeSize + 0.01, 0.105, P.Brass, DECOR)
	N.cylinder(m, "Knob", x, 0, HEAD + S.JadeSize + 0.01, HEAD + S.JadeSize + 0.043, 0.036, P.Walnut, DECOR)
	local loop: { BasePart } = {}
	local function arch(i: number): (number, number)
		local a = math.pi * i / S.ArchSegments
		return x + radius * math.cos(a), axis + 0.06 + (radius + 0.007) * math.sin(a)
	end
	for i = 1, S.ArchSegments do
		local u, z = arch(i - 1)
		local v, h = arch(i)
		table.insert(loop, N.tube(m, "KettleArch", u, 0, z, v, 0, h, 0.014, P.Brass, DECOR))
	end
	for _, sign in SIDES do
		table.insert(
			loop,
			N.tube(m, "Eye", x + sign * radius, 0, axis + 0.06, x + sign * 0.118, 0, axis + 0.06, 0.017, P.Brass, DECOR)
		)
	end
	loop[1].CanQuery = false
	Union.join(loop).Parent = m
	N.tube(m, "Spout", x - 0.09, 0, axis, 0, OUTLET, axis + 0.03, 0.039, P.Celadon, DECOR)
	N.cylinder(m, NAME.pipe, 0, OUTLET, HEAD, axis + 0.051, 0.034, P.Celadon, DECOR)
	N.cylinder(m, "Strainer", 0, OUTLET, HEAD, HEAD + 0.055, 0.045, P.Fin, DECOR)
end

local function cocoa(m: Model)
	bowl(m, "Churn", 0, S.CopperSize, P.Brass)
	N.cylinder(m, "ChurnBelt", 0, 0, HEAD + 0.202, HEAD + 0.219, S.CopperSize / 2, P.Fin, DECOR)
	for _, side in SIDES do
		for _, height in { 0.08, 0.246 } do
			N.tube(m, "Bail", side * 0.134, 0, HEAD + height, side * 0.249, 0, HEAD + height, 0.015, P.Stainless, DECOR)
		end
		N.cylinder(m, NAME.grip, side * 0.249, 0, HEAD + 0.065, HEAD + 0.261, 0.023, P.Walnut, DECOR)
	end
	N.cylinder(m, "Motor", 0, 0, HEAD + 0.3, HEAD + 0.41, 0.115, P.Grate, DECOR)
	N.tube(m, "Drive", 0, 0, HEAD + 0.327, 0, 0.186, HEAD + 0.327, 0.041, P.Fin, DECOR)
	N.cylinder(m, "PaddleShaft", 0, 0.186, HEAD, HEAD + 0.29, 0.02, P.Stainless, DECOR)
	for _, h in { 0.08, 0.21 } do
		N.boxAt(m, "Paddle", 0, 0.186, HEAD + h, 0.204, 0.026, 0.05, 0, P.Walnut, DECOR)
	end
	N.cylinder(m, "WideSpout", 0, OUTLET, HEAD - 0.14, HEAD, 0.106, P.Brass, DECOR)
end

local function barley(m: Model)
	-- Closely pitched ceramic courses flare out to the shoulder on the urn.
	local rings: { BasePart } = {}
	local height = 0.32 / S.UrnCourses
	for i = 1, S.UrnCourses do
		local radius = S.UrnBase + (S.UrnRim - S.UrnBase) * (i - 1) / (S.UrnCourses - 1)
		table.insert(
			rings,
			N.cylinder(m, "Urn", 0, 0, HEAD + (i - 1) * height, HEAD + i * height, radius, P.Ceramic, DECOR)
		)
	end
	rings[1].CanQuery = false
	Union.join(rings).Parent = m
	N.cylinder(m, "Shoulder", 0, 0, HEAD + 0.32, HEAD + 0.37, S.UrnRim - 0.012, P.Ceramic, DECOR)
	N.cylinder(m, "GrainJar", 0.49, 0, HEAD, HEAD + 0.37, 0.103, P.BrownGlass, DECOR)
	N.cylinder(m, "GrainLid", 0.49, 0, HEAD + 0.37, HEAD + 0.41, 0.11, P.Oak, DECOR)
	N.boxAt(m, "JarFoot", 0.49, 0, HEAD - 0.025, 0.22, 0.24, 0.05, 0, P.Fin, DECOR)
	N.cylinder(m, "Dome", 0, 0, HEAD + 0.37, HEAD + 0.395, 0.184, P.Ceramic, DECOR)
	N.cylinder(m, NAME.cap, 0, 0, HEAD + 0.395, HEAD + 0.418, 0.063, P.Brass, DECOR)
	N.cylinder(m, "Float", 0, 0.235, HEAD + 0.076, HEAD + 0.213, 0.024, P.Brass, DECOR)
	N.cylinder(m, "Tap", 0, OUTLET, HEAD - 0.112, HEAD - 0.06, 0.09, P.Fin, DECOR)
	for i, h in { 0.04, 0.32 } do
		local r = if i == 1 then S.UrnBase + 0.025 else S.UrnRim + 0.008
		N.cylinder(m, NAME.band, 0, 0, HEAD + h, HEAD + h + 0.03, r, P.Brass, DECOR)
		N.tube(m, "GaugeFoot", 0, r - 0.02, HEAD + h + 0.015, 0, 0.235, HEAD + h + 0.015, 0.03, P.Brass, DECOR)
	end
	N.cylinder(m, "SightGlass", 0, 0.235, HEAD + 0.07, HEAD + 0.32, 0.036, P.Crystal, DECOR)
	for i = 1, 4 do
		N.boxAt(m, "Measure", 0, 0.272, HEAD + 0.07 + i * 0.05, 0.05, 0.012, 0.01, 0, P.Ceramic, DECOR)
	end
end

local HEADS = table.freeze({ coffee, cold, hot, cocoa, barley })
local Appliances = {}
function Appliances.build(parent: Instance, index: number, moulds: Joinery.Stock)
	local bay = K.Lounges[index]
	local m = N.model(parent, "Dispenser")
	m.WorldPivot = N.cf(0, 0, 0)
	local accent = ({ P.Celadon, P.TealVelvet, P.Ceramic, P.Brass, P.Walnut })[index]
	cabinet(m, bay, accent, moulds)
	service(m, bay, index)
	controls(m, accent)
	N.box(m, "Manifold", -0.38, LINER, HEAD - 0.06, 0.38, 0.36, HEAD, P.Grate, DECOR)
	N.cylinder(m, "Nozzle", 0, OUTLET, HEAD - 0.21, HEAD - 0.06, 0.045, P.Stainless, DECOR)
	HEADS[index](m)
	m:PivotTo(N.cf(bay.machine.x, bay.machine.y, 0))
end
return table.freeze(Appliances)
