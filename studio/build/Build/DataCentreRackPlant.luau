--!strict
-- Edit-only plant fit-out. Transom apertures take the overhead services.
-- The cooling bay has separate machine and building headers.
local N = require("./DataCentreNative")
local R = require("./DataCentreKitRacks")
local P = N.P
local K = R.Plant
local DETAIL = table.freeze({ decor = true })
local Plant = {}
type Sign = (BasePart, string, Enum.NormalId) -> ()
type Assemble = ({ R.Group }, Model) -> Model

type Area = { { number } }
type Bank = typeof(R.bank({}, 1))

-- Each room carries full-length independent service rails. Keep their terminations
-- within the end walls and leave the first cabinet clear of the incoming riser.
local function header(parent: Instance, run: Bank, side: number)
	local x, bottom, top = run.axis, run.start, run.stop
	local y = if side < 0 then bottom + K.Wheel else top - K.Wheel
	local metal = if side > 0 then P.Stainless else P.Brass
	N.tube(parent, "Header", x, bottom, K.BusHeight, x, top, K.BusHeight, K.BusRadius, metal, DETAIL)
	N.cylinder(parent, "Main", x, y, K.Skin, K.BusHeight, K.Pipe, metal, DETAIL)
	N.cylinder(parent, "Gland", x, y, K.Skin, K.Panel, K.ReturnPipe, P.Hood, DETAIL)
	N.cylinder(parent, "Ferrule", x, y, K.Panel, K.Panel + K.Skin, K.Flange, metal, DETAIL)
	N.cylinder(parent, "BusCollar", x, y, K.BusHeight - K.Wheel, K.BusHeight - K.Pipe, K.ReturnPipe, P.Fin, DETAIL)
end

local function switchgear(parent: Instance, name: string, area: Area, code: Sign, assemble: Assemble)
	local bank = N.model(parent, name)
	local sign = if area[1][1] < 0 then 1 else -1
	local template = assemble(R.switchFace(sign), Instance.new("Model"))
	template.Name = "SwitchFace"
	local cap = assemble(R.cap(), Instance.new("Model"))
	cap.Name = "PowerCap"
	for j, side in R.Sides do
		local run = R.bank(area, side)
		header(bank, run, side)
		local u = run.axis
		local front = u + sign * K.PanelWidth / 2
		local x = front + sign * K.Skin
		for i = 1, K.Cabinets do
			local y = run.first + (i - 1) * K.Pitch
			N.boxAt(
				bank,
				"Distribution",
				u,
				y,
				(K.PanelTop + K.Skin) / 2,
				K.PanelWidth,
				K.PanelDepth,
				K.PanelTop - K.Skin,
				0,
				P.Fin
			)
			N.box(
				bank,
				"Isolator",
				front,
				y - K.Width / 2,
				K.Skin + K.Skin / 2,
				x,
				y + K.Width / 2,
				K.PanelTop - K.Skin,
				P.Grate,
				DETAIL
			)
			local cover = cap:Clone()
			cover:PivotTo(N.cf(u, y, 0))
			cover.Parent = bank
			local port = y + (K.CapDepth + K.PanelDepth) / 4
			N.cylinder(bank, "Tap", u, port, K.PanelTop, K.BusHeight, K.Skin / 2, P.Stainless, DETAIL)
			local face = template:Clone()
			face:PivotTo(N.cf(x, y, 0))
			face.Parent = bank
			local plate = N.boxAt(
				bank,
				"Circuit",
				x + sign * R.Rim / 2,
				y,
				R.Height - K.Panel,
				R.Rim,
				K.Width - K.Panel,
				K.Skin * 2,
				0,
				P.Hood,
				DETAIL
			)
			code(
				plate,
				string.format("%s - %02d", name, (j - 1) * K.Cabinets + i),
				if sign > 0 then Enum.NormalId.Right else Enum.NormalId.Left
			)
		end
	end
	template:Destroy()
	cap:Destroy()
end

local function trolley(parent: Instance, x: number, y: number, assemble: Assemble)
	local w, l, h = K.CartWidth, K.CartLength, K.CartHeight
	local cart = N.model(parent, "ServiceCart")
	cart.WorldPivot = N.cf(x, y, 0)
	local recess = K.Skin / 2
	N.boxAt(
		cart,
		"ToolChest",
		x,
		y + recess / 2,
		h / 2 + K.Skin - R.Rim / 2,
		w,
		l - recess,
		h - 2 * K.Skin - R.Rim,
		0,
		P.Fin
	)
	N.boxAt(cart, "Worktop", x, y, h - R.Rim / 2, w, l, R.Rim, 0, P.Fin)
	local handle = y - l / 2 + K.Skin / 2
	local grip = w / 2 - K.Skin / 2
	N.tube(cart, "PushBar", x - grip, handle, h + K.Wheel, x + grip, handle, h + K.Wheel, R.Grommet, P.Oak, DETAIL)
	for _, side in R.Sides do
		local uBar = x + side * grip
		N.cylinder(cart, "PushPost", uBar, handle, h, h + K.Wheel, R.Grommet, P.Stainless, DETAIL)
		for _, edge in R.Sides do
			local v = y + edge * (l / 2 - K.Pipe)
			local u = x + side * (w / 2 - K.Skin)
			N.tube(cart, "Castor", u, v, K.Skin, u + side * K.Skin, v, K.Skin, K.Skin, P.Hood, DETAIL)
		end
	end
	local tray = R.Step - 2 * R.Rim
	N.boxAt(cart, "SpareDrawer", x, y, h + tray / 2, w - 2 * K.Skin, R.Depth, tray, 0, P.Grate)
	local trim = assemble(R.cartTrim(), Instance.new("Model"))
	trim.Name = "CartTrim"
	trim:PivotTo(N.cf(x, y, 0))
	trim.Parent = cart
	for i = 1, K.Vents do
		local u = x + (i - (K.Vents + 1) / 2) * K.Skin
		N.boxAt(
			cart,
			"CappedSocket",
			u,
			y + R.Depth / 2 + K.Skin / 2,
			h + R.Step / 2,
			K.Skin / 2,
			K.Skin,
			K.Skin / 2,
			0,
			P.Brass,
			DETAIL
		)
	end
	cart:PivotTo(N.cf(x, y, K.Skin))
end

local function pump(bay: Instance, template: Model, run: Bank, y: number, side: number)
	local x, z = run.centre, R.Height / 2
	local metal = if side > 0 then P.Stainless else P.Brass
	N.cylinder(bay, "Pump", x, y, K.Skin + R.Grommet, z - R.Grommet, K.Wheel, P.Grate)
	N.cylinder(bay, "Strainer", x, y, z, z + K.Panel, K.Flange, P.Fin, DETAIL)
	local tap = z + 2 * K.Panel
	N.tube(bay, "Stem", x, y, tap, x + K.Panel, y, tap, K.Skin, metal, DETAIL)
	N.tube(bay, "Shutoff", x + K.Panel, y, tap, x + K.Panel + K.Skin, y, tap, K.Wheel, metal, DETAIL)
	local gauge = tap + K.Panel
	N.tube(bay, "Gauge", x, y, gauge, x + K.Panel, y, gauge, K.Pipe, P.Stainless, DETAIL)
	local trim = template:Clone()
	trim:PivotTo(N.cf(x, y, 0))
	trim.Parent = bay
	N.tube(bay, "ColdLeg", run.axis, y, z / 2, x, y, z / 2, K.ReturnPipe, metal, DETAIL)
end

local function cooling(parent: Instance, area: Area, assemble: Assemble)
	local bay = N.model(parent, "HeatExchange")
	local controls = assemble(R.pumpTrim(), Instance.new("Model"))
	controls.Name = "PumpTrim"
	for j, side in R.Sides do
		local template = assemble(R.pumpReturn(side), controls:Clone())
		local run = R.bank(area, side)
		header(bay, run, side)
		local x = run.axis
		local lip = x + side * (K.Tank + K.Skin)
		N.box(
			bay,
			"DripLip",
			lip,
			run.start,
			K.Skin,
			lip + side * R.Rim,
			run.stop,
			K.Skin + R.Grommet,
			P.Stainless,
			DETAIL
		)
		for i = 1, K.Tanks do
			local y = run.first + (i - 1) * K.Pitch
			N.cylinder(bay, "Tank", x, y, K.Skin, K.TankTop, K.Tank, P.Stainless)
			N.cylinder(bay, "Head", x, y, K.TankTop, K.HeadTop, K.Head, P.Fin, DETAIL)
			N.cylinder(bay, "Feed", x, y, K.HeadTop, K.BusHeight, K.BusRadius, P.Stainless, DETAIL)
			N.cylinder(bay, "Connector", x, y, K.HeadTop, K.HeadTop + K.Skin, K.Flange, P.Grate, DETAIL)
			if i == j or i == K.Tanks - j + 1 then
				pump(bay, template, run, y, side)
			elseif i > K.Pumps / 2 and i <= K.Tanks - K.Pumps / 2 then
				-- The opposed inner tanks flank the exchanger stack.
				local z = R.Height / 2 + side * K.Panel
				N.tube(bay, "PlateLoop", x, y, z, run.centre, y, z, K.ReturnPipe, P.Fin, DETAIL)
			end
		end
		template:Destroy()
	end
	controls:Destroy()
	local run = R.bank(area, 1)
	local v = run.first + (K.Tanks - 1) * K.Pitch / 2
	local u = run.centre
	local half = K.Plates * K.PlatePitch / 2
	N.box(bay, "Exchanger", u - K.Panel, v - half, K.Skin, u, v + half, R.PlantTop, P.Fin)
	for i = 1, K.Plates do
		local y = v + (i - (K.Plates + 1) / 2) * K.PlatePitch
		N.box(
			bay,
			"Plate",
			u,
			y - K.Skin / 2,
			K.Skin,
			u + K.Panel,
			y + K.Skin / 2,
			R.PlantTop - K.Skin,
			P.Stainless,
			DETAIL
		)
	end
	local work = run.bench
	trolley(bay, run.axis, work, assemble)
	for i = 1, K.Pumps do
		local bin = u + (i - (K.Pumps + 1) / 2) * K.Panel
		N.boxAt(bay, "LeadBin", bin, work, K.Skin + K.Panel / 2, K.Panel - R.Rim, K.CartWidth, K.Panel, 0, P.Grate)
		N.cylinder(bay, "StowedLead", bin, work, K.Skin + K.Panel, K.CartHeight, R.Rim, P.Hood, DETAIL)
		N.cylinder(bay, "DustCap", bin, work, K.CartHeight, K.CartHeight + K.Skin, R.Grommet, P.Brass, DETAIL)
	end
end

-- Glazed service panels give inspection access to the physical equipment inside.
local function enclosure(parent: Instance, area: Area, name: string, code: Sign, ports: { number })
	local k = R.Utility
	local u0, v0, u1, v1 = area[1][1], area[1][2], area[3][1], area[3][2]
	local height = N.Plan.plant_height[2]
	local side = if u0 < 0 then 1 else -1
	local front = if side == 1 then u1 else u0
	local back = if side == 1 then u0 else u1
	local middle = (v0 + v1) / 2
	local bay = N.model(parent, name)
	for _, s in R.Sides do
		local edge = if s == 1 then v1 else v0
		N.box(bay, "EndWall", u0, edge, 0, u1, edge - s * k.Wall, height, P.Grate)
		N.box(bay, "Parapet", u0, edge, height, u1, edge - s * k.Wall, height + k.Wall / 2, P.Fin)
	end
	local a, b = v0 + k.Wall, v1 - k.Wall
	N.box(bay, "ServiceWall", back + side * k.RibDepth, a, 0, back + side * k.Wall, b, height, P.Fin)
	local inner = front - side * k.Wall
	N.box(bay, "Plinth", back + side * k.Wall, a, 0, inner, b, K.Skin, P.Black)
	local left, right = middle - k.Sign / 2, middle + k.Sign / 2
	for _, s in R.Sides do
		local start, stop = if s < 0 then a else right, if s < 0 then left else b
		N.box(bay, "Inspection", inner, start, 0, front - side * k.RibDepth, stop, height, P.Glass)
	end
	for i = 1, k.Count do
		local y = v0 + (i - 0.5) * (v1 - v0) / k.Count
		local lower = if y + k.Rib / 2 > left and y - k.Rib / 2 < right then k.Head + k.Trim else 0
		N.boxAt(bay, "BackRib", back + side * k.RibDepth / 2, y, height / 2, k.RibDepth, k.Rib, height, 0, P.Stainless)
		N.boxAt(
			bay,
			"Mullion",
			front - side * k.RibDepth / 2,
			y,
			(height + lower) / 2,
			k.RibDepth,
			k.Rib,
			height - lower,
			0,
			P.Stainless
		)
	end
	N.box(bay, "Door", inner, left, 0, front - side * k.Trim, right, k.Head, P.Grate)
	local edge = front - side * k.Trim
	local grip = front - side * R.Rim
	for _, s in R.Sides do
		local y = middle + s * K.Skin
		N.cylinder(bay, "DoorPull", grip, y, R.Height / 2 - K.Wheel, R.Height / 2 + K.Wheel, R.Rim, P.Brass, DETAIL)
		for _, d in R.Sides do
			local h = R.Height / 2 + d * K.Flange
			N.tube(bay, "PullShoe", edge, y, h, grip, y, h, R.Rim, P.Stainless, DETAIL)
		end
	end
	local plate = N.boxAt(
		bay,
		"Sign",
		front - side * k.Trim / 2,
		middle,
		k.Head * 0.72,
		k.Trim,
		k.Sign,
		K.Panel,
		0,
		P.Fin,
		DETAIL
	)
	code(plate, name, if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left)
	N.box(bay, "DoorHead", inner, left, k.Head, front, right, k.Head + k.Trim, P.Ceramic)
	-- Cut only the sealed transom, leaving all jambs, ribs and glazing intact.
	local face = front - side * k.RibDepth
	local r = R.PortSize / 2
	local low, high = R.PlantTop - r, R.PlantTop + r
	N.box(bay, "Transom", inner, left, k.Head + k.Trim, face, right, low, P.Fin)
	N.box(bay, "Transom", inner, left, high, face, right, height, P.Fin)
	local start = left
	for _, y in ports do
		N.box(bay, "Transom", inner, start, low, face, y - r, high, P.Fin)
		start = y + r
	end
	N.box(bay, "Transom", inner, start, low, face, right, high, P.Fin)
end

function Plant.build(parent: Instance, code: Sign, assemble: Assemble)
	local areas = N.Plan.plant
	switchgear(parent, R.Feed[1], areas.A, code, assemble)
	switchgear(parent, R.Feed[2], areas.B, code, assemble)
	cooling(parent, areas.Cooling, assemble)
	local ports = R.PlantPorts
	enclosure(parent, areas.Cooling, "냉각  COOLING", code, { ports.Supply, ports.Return })
	for i, feed in R.Feed do
		enclosure(parent, areas[feed], "전력  POWER  " .. feed, code, { if i == 1 then ports.A else ports.B })
	end
end
return table.freeze(Plant)
