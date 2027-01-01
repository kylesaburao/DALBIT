--!strict
-- Private and shared bathrooms in upper GUST metres. Use footprint centres,
-- yaw CCW from +V. Vanity depth 660 mm, bidet 880 × 940 mm. The shower opens
-- at the front, the tub runs across the frame. One control per outlet.
local N = require("./ResidenceNative")
local Wet = require("./ResidencePlumbing").fitted
local Form = require("./Residence93Form")
local Fit = require("./Residence93SuitesFit")
local R = require("./Residence93")
local Names = require("./Residence93Names")
local TRAY = Names.ShowerTray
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

-- The seat controls the pose at the top of the ceramic ring. Keep its
-- rectangular support out of view through the opening in the heated rim.
local function bidet(f: Fit.Plane)
	local w, d, r = 0.43, 0.532, 0.195
	local centre, lower, top = 0.168, 0.39, 0.445
	local a, b = f.point(0, centre)
	local yaw, rim = f.yaw, 0.055
	Fit.pad(f, "Trap", 0, -0.12, 0.31, 0.44, floor, 0.27, 0.125, P.Ceramic)
	Fit.pad(f, NAME.shell, 0, 0.057, w, 0.754, 0.27, 0.304, r, P.Ceramic)
	Form.rim(f.model, "Bowl", a, b, w, d, 0.304, lower, yaw, r, rim, P.Ceramic, D)
	Form.rounded(f.model, "Pool", a, b, w - 2 * rim, d - 2 * rim, 0.304, 0.315, yaw, r - rim, P.Water, D)
	Form.rim(f.model, "HeatedRing", a, b, w, d, lower, top, yaw, r, 0.067, P.Stone, D)
	local seat = f.panel("HeatedSeat", 0, centre, w, d, lower, top, P.Stone, Fit.support)
	R.seat(seat, R.Pose.WC)
	Fit.pad(f, "Heater", 0, -0.219, w, 0.242, 0.304, 0.5, 0.045, P.Ceramic)
	Fit.face(f, "RaisedLid", 0, -0.205, 0.42, 0.038, 0.5, 0.984, 0.16, P.Ceramic)
	for _, side in SIDES do
		f.post("Damper", side * 0.145, -0.187, 0.5, 0.535, 0.019, P.Brass)
		Fit.face(f, "SoftStop", side * 0.134, -0.18, 0.035, 0.012, 0.823, 0.853, 0.012, P.Stone)
	end
end

function Bath.wc(parent: Instance, _room: string, u: number, v: number, yaw: number): Model
	local m = N.model(parent, "ElectronicBidet")
	local f = Fit.at(m, u, v, yaw)
	local p = f.panel
	p("CisternCase", 0, -0.405, 0.68, 0.13, floor, 1.1, P.Stone)
	Fit.face(f, "ServiceHatch", 0, -0.332, 0.48, 0.016, 0.81, 1.04, 0.034, P.Fin)
	Fit.face(f, "DualFlush", -0.045, -0.316, 0.084, 0.016, 0.945, 1.015, 0.028, P.Brass)
	Fit.face(f, "HalfFlush", 0.045, -0.316, 0.064, 0.016, 0.955, 1.005, 0.02, P.Stainless)
	bidet(f)
	f.post("PaperStand", -0.343, 0.134, floor, 0.035, 0.096, P.Fin)
	f.post("Spindle", -0.343, 0.134, 0.035, 0.715, 0.015, P.Brass)
	f.post("Tissue", -0.343, 0.134, 0.51, 0.67, 0.082, P.Fabric)
	p("Tail", -0.261, 0.134, 0.006, 0.152, 0.387, 0.59, P.Fabric, D)
	f.post("Finial", -0.343, 0.134, 0.715, 0.73, 0.045, P.Brass)
	return m
end

local function cosmetics(f: Fit.Plane, x: number, y: number, base: number)
	for i, finish in { P.Ceramic, P.Celadon, P.SmokedBronze } do
		local a = x + (i - 2) * 0.104
		local h = base + 0.05 + i * 0.039
		f.post("Essence", a, y, base, h, 0.038, finish)
		f.post("Collar", a, y, h, h + 0.013, 0.029, P.Brass)
		f.post(NAME.cap, a, y, h + 0.013, h + 0.038, 0.025, P.Walnut)
	end
end

local function drawer(parent: Model, u: number, v: number, yaw: number, width: number)
	local m = N.model(parent, "LinenDrawer")
	local f = Fit.at(m, u, v, yaw)
	local p = f.panel
	Fit.face(f, "OakFace", 0, 0.283, width, 0.028, 0.31, vanityTop - BOARD - 0.012, 0.037, P.Oak)
	local handle = Fit.face(f, NAME.handle, 0, 0.313, width / 3, 0.032, 0.61, 0.64, 0.012, P.Brass)
	p("Lining", 0, 0.019, width, 0.5, 0.32, 0.35, P.Walnut, D)
	for _, side in SIDES do
		p("Runner", side * (width / 2 - 0.01), 0.019, 0.02, 0.5, 0.35, 0.57, P.Fin, D)
		Fit.pad(f, "FoldedTowels", side * width / 4, 0.014, width / 2 - 0.1, 0.41, 0.35, 0.49, 0.043, P.OatmealLinen, D)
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
	Fit.pad(f, "Counter", 0, 0, width, 0.66, top - BOARD, top, 0.034, P.Stone)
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
		Fit.face(f, "Bezel", x, -0.308, w, 0.044, 1.12, 2.24, 0.061, P.Fin, 0.019)
		local light = p(NAME.diffuser, x, -0.277, w - 0.056, 0.018, 1.148, 2.212, P.Glow, D)
		R.light(N.Kit.light(light, TASK, FRONT), room)
		R.mirror(p(NAME.mirror, x, -0.261, w - 0.104, 0.014, 1.172, 2.188, P.Stainless, D), FRONT)
	end
	cosmetics(f, width / 2 - 0.19, -0.09, top)
	f.post("Flannel", -width / 2 + 0.11, 0.08, top, top + 0.164, 0.072, P.OatmealLinen)
	f.post("Binding", -width / 2 + 0.11, 0.08, top + 0.164, top + 0.185, 0.072, P.TealVelvet)
	return m
end

-- Each insert's bottom cap gives a stream origin. Store these in the
-- plate frame so they rotate and stream with their individual output.
local function outlets(rain: Model, plate: BasePart, tray: BasePart)
	local floorY = tray.Position.Y + tray.Size.Y / 2
	for _, insert in rain:GetChildren() do
		if insert.Name == Wet.insert and insert:IsA("BasePart") then
			local face = insert.CFrame * CFrame.new(-insert.Size.X / 2, 0, 0)
			local source = Instance.new("Attachment")
			source.Name = R.Device.Shower
			source.CFrame = plate.CFrame:ToObjectSpace(face)
			source:SetAttribute(Names.Attr.Fall, face.Position.Y - floorY)
			source.Parent = plate
		end
	end
end

-- The rear chase is hollow at its centre. The product niche is inset
-- between projecting stone cheeks, with the valves on the cheeks.
local function chase(m: Model, f: Fit.Plane, w: number, d: number, yaw: number, heads: number, room: string)
	local p = f.panel
	local y = -d / 2 + 0.22
	local lo, hi = 1.27, 1.76
	p("Back", 0, y - 0.2, w, 0.04, TRAY, Rooms.doorHead, P.BlackStone)
	p("Spandrel", 0, y - 0.09, w, 0.18, TRAY, lo, P.Stone)
	p("UpperSlab", 0, y - 0.09, w, 0.18, hi, Rooms.doorHead, P.Stone)
	for _, side in SIDES do
		p("Cheek", side * (w + 0.56) / 4, y - 0.09, (w - 0.56) / 2, 0.18, lo, hi, P.Stone)
	end
	cosmetics(f, 0, y - 0.082, lo)
	local glow = p("NicheLight", 0, y - 0.02, 0.52, 0.04, hi - 0.018, hi, P.Glow, D)
	R.light(N.Kit.light(glow, TASK, Enum.NormalId.Bottom), room)
	local tray = assert(m:FindFirstChild(NAME.tray))
	assert(tray:IsA("BasePart"), "Missing shower tray")
	for i = 1, heads do
		local x = (i - (heads + 1) / 2) * w / heads
		local a, b = f.point(x, y)
		local rain = Wet.shower(m, a, b, yaw)
		local plate = assert(rain:FindFirstChild(NAME.plate))
		local dial = assert(rain:FindFirstChild(NAME.dial))
		assert(plate:IsA("BasePart") and dial:IsA("BasePart"), "Missing rain controls")
		outlets(rain, plate, tray)
		R.device(dial, plate, R.Device.Shower, room)
		local span = w / heads * 0.65
		Fit.pad(f, "Drain", x, y + 0.4, span, 0.088, TRAY, 0.058, 0.035, P.Grate, D)
		local slots = 7
		for j = 1, slots do
			local at = x + span * ((j - 0.5) / slots - 0.5)
			p("GrateSlot", at, y + 0.4, span / slots - 0.039, 0.026, 0.058, 0.063, P.BlackStone, D)
		end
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
	Fit.pad(f, NAME.tray, 0, 0, w, d, floor, TRAY, edge / 2, P.Ceramic)
	for _, side in SIDES do
		local x = side * (w - edge) / 2
		local back = -front + 0.22
		local depth = front - back - 0.12
		p(NAME.seal, x, back + depth / 2, edge, depth, TRAY, 0.075, P.Fin, D)
		p("SideGlass", x, back + depth / 2, GLASS, depth, 0.075, top - 0.04, P.Glass)
		p(NAME.jamb, x, back + depth / 2, edge, depth, top - 0.04, top, P.Brass, D)
		p(NAME.stile, x, front - 0.06, edge, 0.12, TRAY, top, P.Fin)
	end
	p("Track", 0, front - 0.06, span, 0.12, TRAY, 0.078, P.Fin)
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
		Fit.face(sliding, "Rose", x, GLASS / 2 + 0.022, 0.048, 0.044, h - 0.024, h + 0.024, 0.02, P.Brass)
		Fit.face(sliding, "Stop", x, -GLASS / 2 - 0.006, 0.038, 0.012, h - 0.019, h + 0.019, 0.016, P.Fin)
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
	Fit.pad(f, NAME.pad, side * (inside / 2 - 0.065), 0, 0.13, 0.66, 0.48, 0.71, 0.059, P.OatmealLinen, D)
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
	local rim, radius = 0.115, 0.229
	local skin = 0.006 -- stone veneer over the two concealed core faces
	local w, d = width - 2 * rim, depth - 2 * rim
	Fit.pad(f, "Liner", 0, 0, width, depth, floor, 0.092, radius, P.Ceramic)
	-- A continuous curved stone jacket carries the narrow brass reveal and
	-- ceramic deck. Straight core panels stop before the corner radii.
	Form.rim(m, "StoneJacket", u, v, width, depth, 0.092, 0.566, yaw, radius, rim, P.Stone, D)
	Form.rim(m, "Inlay", u, v, width, depth, 0.566, 0.578, yaw, radius, rim, P.Brass, D)
	Form.rim(m, "Deck", u, v, width, depth, 0.578, 0.63, yaw, radius, rim, P.Ceramic, D)
	for _, side in SIDES do
		p("End", side * (width - rim) / 2, 0, rim - 2 * skin, depth - 2 * radius, 0.092, 0.626, P.Ceramic)
		p("Apron", 0, side * (depth - rim) / 2, width - 2 * radius, rim - 2 * skin, 0.092, 0.626, P.Stone)
		if places == 2 or side < 0 then
			tubSeat(m, f, yaw, side, w)
		end
		if places == 2 then
			for _, bank in SIDES do
				local x = side * (w / 2 - 0.41)
				local jetY = bank * (d / 2 - 0.115)
				local jet = f.post("Nozzle", x, jetY, 0.092, 0.28, 0.049, P.Stainless)
				f.post("Venturi", x, jetY, 0.28, 0.288, 0.032, P.Grate)
				local valve = f.post(NAME.valve, x, bank * (depth - rim) / 2, 0.63, 0.66, 0.044, P.Brass)
				R.device(valve, jet, R.Device.Jet, room)
			end
		end
	end
	local surface = Fit.pad(
		f,
		"Ripple",
		0,
		0,
		w,
		d,
		0.445,
		0.465,
		radius - rim,
		P.Water,
		{ decor = true, Transparency = P.Glass.Transparency }
	)
	R.water(surface, room, true)
	local y = -(depth - rim) / 2
	f.post("Mixer", 0, y, 0.63, 0.815, 0.033, P.Fin)
	Fit.pad(f, "Filler", 0, y + 0.088, 0.068, 0.244, 0.815, 0.858, 0.029, P.Brass, D)
	f.post("Outlet", 0, y + 0.176, 0.792, 0.815, 0.021, P.Fin)
	for _, side in SIDES do
		f.post("Tap", side * 0.154, y, 0.63, 0.698, 0.032, P.Brass)
	end
	local led = p("Submerged", 0, d / 2 - 0.012, w * 0.65, 0.024, 0.252, 0.284, P.Glow, D)
	R.light(N.Kit.light(led, TASK, Enum.NormalId.Back), room)
	return m
end
return table.freeze(Bath)
