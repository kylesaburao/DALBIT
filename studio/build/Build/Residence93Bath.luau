--!strict
-- Private and shared bathrooms in upper GUST metres. Use footprint centres,
-- yaw CCW from +V. Vanity depth 660 mm, bidet 880 × 940 mm. The shower opens
-- at the front, the tub runs across the frame. One control per outlet.
local N = require("./ResidenceNative")
local Wet = require("./ResidencePlumbing")
local Fit = require("./Residence93SuitesFit")
local R = require("./Residence93")
local floor = require("./ResidenceFloorsPlan").top
local Rooms = require("./ResidenceRooms")
local vanityTop = require("./ResidencePrivatePlan").vanityTop
local P, D, SIDES = N.P, Fit.decor, Fit.sides
local Bath = {}
local TASK = "CaseGlow"
local FRONT = Enum.NormalId.Front
local BOARD = N.Kit.Detail.BOARD_T * N.MetresPerStud
local GLASS = 0.012 -- toughened interior shower leaf
local NAME = table.freeze({
	plate = "SprayPlate",
	dial = "Dial",
	diffuser = "Halo",
	mirror = "Mirror",
	seal = "Seal",
	stile = "Stile",
	handle = "Handle",
	tray = "Tray",
	jamb = "Channel",
	cap = "Cap",
	valve = "Valve",
	shell = "Porcelain",
	pad = "Headrest",
})

function Bath.wc(parent: Instance, room: string, u: number, v: number, yaw: number): Model
	local m = N.model(parent, "ElectronicBidet")
	local f = Fit.at(m, u, v, yaw)
	local p = f.panel
	p("CisternCase", 0, -0.405, 0.68, 0.13, floor, 1.1, P.Stone)
	p("ServiceHatch", 0, -0.332, 0.48, 0.016, 0.81, 1.04, P.Fin, D)
	p("DualFlush", 0, -0.316, 0.16, 0.016, 0.9, 0.97, P.Brass, D)
	p("Trap", 0, -0.12, 0.31, 0.44, floor, 0.27, P.Ceramic)
	p(NAME.shell, 0, 0.015, 0.425, 0.71, 0.27, 0.39, P.Ceramic)
	f.post("RoundFront", 0, 0.245, 0.278, 0.389, 0.21, P.Ceramic)
	p("Heater", 0, -0.236, 0.43, 0.208, 0.39, 0.5, P.Ceramic, D)
	p("RaisedLid", 0, -0.205, 0.42, 0.038, 0.5, 0.984, P.Ceramic, D)
	for _, side in SIDES do
		f.post("Damper", side * 0.176, -0.165, 0.5, 0.535, 0.021, P.Brass)
		p("SoftStop", side * 0.17, -0.18, 0.035, 0.012, 0.84, 0.87, P.Stone, D)
	end
	local seat = p("HeatedSeat", 0, 0.168, 0.43, 0.532, 0.39, 0.445, P.Stone, Fit.seat)
	R.seat(seat, R.Pose.WC)
	local nozzle = p("WashNozzle", 0, -0.115, 0.07, 0.034, 0.395, 0.443, P.Stainless, D)
	p("RemoteCradle", 0.28, -0.173, 0.13, 0.22, 0.43, 0.5, P.Fin, D)
	local key = p("Wash", 0.28, -0.125, 0.095, 0.095, 0.5, 0.515, P.Glow, D)
	R.device(key, nozzle, R.Device.Bidet, room)
	for i = 1, 3 do
		p("Indicator", 0.28 + (i - 2) * 0.03, -0.22, 0.018, 0.042, 0.5, 0.511, P.Stainless, D)
	end
	f.post("PaperStand", -0.343, 0.134, floor, 0.035, 0.096, P.Fin)
	f.post("Spindle", -0.343, 0.134, 0.035, 0.715, 0.015, P.Brass)
	f.post("Tissue", -0.343, 0.134, 0.51, 0.67, 0.082, P.Fabric)
	f.post("Finial", -0.343, 0.134, 0.715, 0.73, 0.045, P.Brass)
	return m
end

local function cosmetics(f: Fit.Plane, x: number, y: number, base: number)
	for i, finish in { P.Ceramic, P.Celadon, P.SmokedBronze } do
		local a = x + (i - 2) * 0.104
		local h = base + 0.05 + i * 0.039
		f.post("Essence", a, y, base, h, 0.038, finish)
		f.post(NAME.cap, a, y, h, h + 0.038, 0.025, P.Brass)
	end
end

local function drawer(parent: Model, u: number, v: number, yaw: number, width: number)
	local m = N.model(parent, "LinenDrawer")
	local f = Fit.at(m, u, v, yaw)
	local p = f.panel
	p("OakFace", 0, 0.283, width, 0.028, 0.31, vanityTop - BOARD - 0.012, P.Oak)
	local handle = p(NAME.handle, 0, 0.313, width / 3, 0.032, 0.61, 0.64, P.Brass, D)
	p("Lining", 0, 0.019, width, 0.5, 0.32, 0.35, P.Walnut, D)
	for _, side in SIDES do
		p("Runner", side * (width / 2 - 0.01), 0.019, 0.02, 0.5, 0.35, 0.57, P.Fin, D)
		p("FoldedTowels", side * width / 4, 0.014, width / 2 - 0.1, 0.41, 0.35, 0.49, P.OatmealLinen, D)
	end
	p("Dovetail", 0, -0.241, width, 0.02, 0.35, 0.57, P.Walnut, D)
	R.slide(handle, m, R.Slide.Drawer, f.move(0, 0.38))
end

function Bath.vanity(
	parent: Instance,
	room: string,
	u: number,
	v: number,
	yaw: number,
	width: number,
	frameWidth: number?
): Model
	local m = N.model(parent, "LitVanity")
	local f = Fit.at(m, u, v, yaw)
	local p = f.panel
	local top = vanityTop
	p("Counter", 0, 0, width, 0.66, top - BOARD, top, P.Stone)
	p("PlumbingChase", 0, -0.297, width, 0.066, 0.24, top - BOARD, P.Walnut)
	p("Underside", 0, 0.016, width, 0.56, 0.24, 0.294, P.Fin)
	for _, side in SIDES do
		p(NAME.stile, side * (width / 2 - 0.02), 0.016, 0.04, 0.56, 0.294, top - BOARD, P.Walnut)
	end
	local count = if width >= 2.6 then 2 else 1
	local bay = (width - 0.1) / count
	for i = 1, count do
		local x = (i - (count + 1) / 2) * bay
		local a, b = f.point(x, 0)
		drawer(m, a, b, yaw, bay - 0.016)
		a, b = f.point(x, 0.045)
		Wet.basin(m, a, b, top, yaw)
		local w = math.min(bay - 0.1, frameWidth or 1.4)
		p("Bezel", x, -0.309, w, 0.042, 1.12, 2.24, P.Fin, D)
		local light = p(NAME.diffuser, x, -0.279, w - 0.04, 0.018, 1.14, 2.22, P.Glow, D)
		R.light(N.Kit.light(light, TASK, FRONT), room)
		R.mirror(p(NAME.mirror, x, -0.263, w - 0.104, 0.014, 1.172, 2.188, P.Stainless, D), FRONT)
	end
	cosmetics(f, width / 2 - 0.19, -0.09, top)
	f.post("Flannel", -width / 2 + 0.11, 0.08, top, top + 0.164, 0.072, P.OatmealLinen)
	f.post("Binding", -width / 2 + 0.11, 0.08, top + 0.164, top + 0.185, 0.072, P.TealVelvet)
	return m
end

-- The rear chase is hollow at its centre. The product niche is inset
-- between projecting stone cheeks, with the valves on the cheeks.
local function chase(m: Model, f: Fit.Plane, w: number, d: number, yaw: number, heads: number, room: string)
	local p = f.panel
	local y = -d / 2 + 0.22
	local lo, hi = 1.27, 1.76
	p("Back", 0, y - 0.2, w, 0.04, 0.05, Rooms.doorHead, P.BlackStone)
	p("Spandrel", 0, y - 0.09, w, 0.18, 0.05, lo, P.Stone)
	p("UpperSlab", 0, y - 0.09, w, 0.18, hi, Rooms.doorHead, P.Stone)
	for _, side in SIDES do
		p("Cheek", side * (w + 0.56) / 4, y - 0.09, (w - 0.56) / 2, 0.18, lo, hi, P.Stone)
	end
	cosmetics(f, 0, y - 0.082, lo)
	local glow = p("NicheLight", 0, y - 0.02, 0.52, 0.04, hi - 0.018, hi, P.Glow, D)
	R.light(N.Kit.light(glow, TASK, Enum.NormalId.Bottom), room)
	for i = 1, heads do
		local x = (i - (heads + 1) / 2) * w / heads
		local a, b = f.point(x, y)
		local rain = Wet.shower(m, a, b, yaw)
		local plate = assert(rain:FindFirstChild(NAME.plate))
		local dial = assert(rain:FindFirstChild(NAME.dial))
		assert(plate:IsA("BasePart") and dial:IsA("BasePart"), "Missing rain controls")
		R.device(dial, plate, R.Device.Shower, room)
		p("Drain", x, y + 0.4, w / heads * 0.65, 0.088, 0.05, 0.056, P.Grate, D)
	end
end

local function enclosure(m: Model, u: number, v: number, yaw: number, w: number, d: number)
	local f = Fit.at(m, u, v, yaw)
	local p = f.panel
	local top = Rooms.doorHead
	local front = d / 2
	local edge = 0.036
	local y = front - 0.096
	local span = w - 2 * edge
	local half = span / 2
	local offset = GLASS + 0.044
	p(NAME.tray, 0, 0, w, d, floor, 0.05, P.Ceramic)
	for _, side in SIDES do
		local x = side * (w - edge) / 2
		local back = -front + 0.22
		local depth = front - back - 0.12
		p(NAME.seal, x, back + depth / 2, edge, depth, 0.05, 0.075, P.Fin, D)
		p("SideGlass", x, back + depth / 2, GLASS, depth, 0.075, top - 0.04, P.Glass)
		p(NAME.jamb, x, back + depth / 2, edge, depth, top - 0.04, top, P.Brass, D)
		p(NAME.stile, x, front - 0.06, edge, 0.12, 0.05, top, P.Fin)
	end
	p("Track", 0, front - 0.06, span, 0.12, 0.05, 0.078, P.Fin)
	p("Lintel", 0, front - 0.06, span, 0.12, top - 0.05, top, P.Brass)
	p("Fixed", half / 2, y, half, GLASS, 0.078, top - 0.05, P.Glass)
	local leaf = N.model(m, "SlidingGlass")
	local a, b = f.point(-half / 2, y + offset)
	local sliding = Fit.at(leaf, a, b, yaw)
	local door = sliding.panel
	door("Leaf", 0, 0, half, GLASS, 0.078, top - 0.05, P.Glass)
	door(NAME.seal, (half - edge) / 2, 0, edge, GLASS + 0.016, 0.08, top - 0.06, P.Fin, D)
	local x = -half / 2 + 0.105
	for _, h in { 0.91, 1.33 } do
		door("Rose", x, GLASS / 2 + 0.022, 0.048, 0.044, h - 0.024, h + 0.024, P.Brass, D)
	end
	local grip = sliding.post(NAME.handle, x, GLASS / 2 + 0.057, 0.87, 1.37, 0.016, P.Brass)
	R.slide(grip, leaf, R.Slide.ShowerDoor, f.move(half, 0))
end

function Bath.shower(
	parent: Instance,
	room: string,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	heads: number
): Model
	local m = N.model(parent, "RainEnclosure")
	local f = Fit.at(m, u, v, yaw)
	enclosure(m, u, v, yaw, width, depth)
	chase(m, f, width, depth, yaw, heads, room)
	return m
end

local function tubSeat(m: Model, f: Fit.Plane, yaw: number, side: number, inside: number)
	local x = side * (inside / 2 - 0.32)
	local a, b = f.point(x, 0)
	local seat = N.boxAt(m, "SoakSeat", a, b, 0.136, 0.58, 0.52, 0.088, yaw + side * 90, P.Stone, Fit.seat)
	R.seat(seat, R.Pose.Soak)
	f.panel(NAME.pad, side * (inside / 2 - 0.065), 0, 0.13, 0.66, 0.48, 0.71, P.OatmealLinen, D)
end

function Bath.bath(
	parent: Instance,
	room: string,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	places: number
): Model
	local m = N.model(parent, if places == 2 then "Jacuzzi" else "Bath")
	local f = Fit.at(m, u, v, yaw)
	local p = f.panel
	local rim = 0.115
	local w, d = width - 2 * rim, depth - 2 * rim
	p("Liner", 0, 0, width, depth, floor, 0.092, P.Ceramic)
	for _, side in SIDES do
		p("End", side * (width - rim) / 2, 0, rim, depth, 0.092, 0.63, P.Ceramic)
		p("Apron", 0, side * (depth - rim) / 2, w, rim, 0.092, 0.63, P.Stone)
		if places == 2 or side < 0 then
			tubSeat(m, f, yaw, side, w)
		end
		if places == 2 then
			for _, bank in SIDES do
				local x = side * (w / 2 - 0.41)
				local jet = f.post("Nozzle", x, bank * (d / 2 - 0.115), 0.092, 0.28, 0.049, P.Stainless)
				local valve = f.post(NAME.valve, x, bank * (depth - rim) / 2, 0.63, 0.66, 0.044, P.Brass)
				R.device(valve, jet, R.Device.Jet, room)
			end
		end
	end
	local surface =
		p("Ripple", 0, 0, w, d, 0.445, 0.465, P.Water, { decor = true, Transparency = P.Glass.Transparency })
	R.water(surface, room, true)
	local y = -(depth - rim) / 2
	f.post("Mixer", 0, y, 0.63, 0.815, 0.033, P.Fin)
	p("Filler", 0, y + 0.088, 0.068, 0.244, 0.815, 0.858, P.Brass, D)
	for _, side in SIDES do
		f.post("Tap", side * 0.154, y, 0.63, 0.698, 0.032, P.Brass)
	end
	local led = p("Submerged", 0, d / 2 - 0.012, w * 0.65, 0.024, 0.252, 0.284, P.Glow, D)
	R.light(N.Kit.light(led, TASK, Enum.NormalId.Back), room)
	return m
end
return table.freeze(Bath)
