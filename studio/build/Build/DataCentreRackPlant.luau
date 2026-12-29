--!strict
-- Edit-only plant fit-out. All connections outside these three reservations go below
-- the access floor. The cooling bay has separate machine and building headers.
local N = require("./DataCentreNative")
local R = require("./DataCentreKitRacks")
local P = N.P
local K = R.Plant
local DETAIL = table.freeze({ decor = true })
local Plant = {}
type Sign = (BasePart, string, Enum.NormalId) -> ()
type Assemble = ({ R.Group }, Model) -> Model

local function switchgear(parent: Instance, name: string, area: { { number } }, code: Sign, assemble: Assemble)
	local bank = N.model(parent, name)
	local sign = if area[1][1] < 0 then 1 else -1
	local outer = if sign > 0 then area[1][1] else area[3][1]
	local v = (area[1][2] + area[3][2]) / 2
	local u = outer + sign * K.StandOff
	local front = u + sign * K.BayWidth
	local span = K.Cabinets * K.Pitch
	local metal = if sign > 0 then P.Stainless else P.Brass
	local template = assemble(R.switchFace(sign), Instance.new("Model"))
	template.Name = "SwitchFace"
	N.box(bank, "Distribution", u, v - span / 2, 0, front, v + span / 2, R.PlantTop, P.Grate)
	for i = 1, K.Cabinets do
		local y = v + (i - (K.Cabinets + 1) / 2) * K.Pitch
		local x = front + sign * K.Skin
		N.box(bank, "Isolator", front, y - K.Width / 2, K.Skin, x, y + K.Width / 2, K.BusHeight - K.Skin, P.Fin, DETAIL)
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
		code(plate, string.format("%s - %02d", name, i), if sign > 0 then Enum.NormalId.Right else Enum.NormalId.Left)
	end
	template:Destroy()
	local x = front + sign * K.Pipe
	N.tube(bank, "Busbar", x, v - span / 2, K.BusHeight, x, v + span / 2, K.BusHeight, K.Pipe, metal, DETAIL)
	for _, side in R.Sides do
		local y = v + side * span / 2
		N.cylinder(bank, "Feeder", x, y, 0, K.BusHeight, K.Pipe, metal, DETAIL)
		N.cylinder(bank, "Gland", x, y, 0, K.Panel, K.ReturnPipe, P.Hood, DETAIL)
		N.cylinder(bank, "Ferrule", x, y, K.Panel, K.Panel + K.Skin, K.ReturnPipe, metal, DETAIL)
		N.cylinder(bank, "BusCollar", x, y, K.BusHeight - K.Wheel, K.BusHeight - K.Pipe, K.ReturnPipe, P.Fin, DETAIL)
	end
end

local function trolley(parent: Instance, x: number, y: number)
	local w, l, h = K.CartWidth, K.CartLength, K.CartHeight
	local cart = N.model(parent, "ServiceCart")
	N.boxAt(cart, "ToolChest", x, y, h / 2 + K.Skin, w, l, h - 2 * K.Skin, 0, P.Fin)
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
	N.boxAt(cart, "SpareDrawer", x, y, h + R.Step / 2, w - 2 * K.Skin, R.Depth, R.Step, 0, P.Grate)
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
end

local function cooling(parent: Instance, area: { { number } }, assemble: Assemble)
	local bay = N.model(parent, "HeatExchange")
	local u = area[1][1] + K.StandOff
	local v = (area[1][2] + area[3][2]) / 2
	local x = u + K.BayWidth
	local span = K.PumpPitch * K.Pumps
	local z = R.Height / 2
	local template = assemble(R.pumpTrim(), Instance.new("Model"))
	template.Name = "PumpTrim"
	local edge = x + K.Wheel * 2 + K.Skin
	N.box(bay, "DripTray", u - K.Panel, v - span / 2, 0, edge, v + span / 2, K.Skin, P.Grate)
	N.box(
		bay,
		"DripLip",
		edge - R.Rim,
		v - span / 2,
		K.Skin,
		edge,
		v + span / 2,
		K.Skin + R.Grommet,
		P.Stainless,
		DETAIL
	)
	N.box(bay, "Exchanger", u, v - span / 2, K.Skin, u + K.Panel, v + span / 2, R.PlantTop, P.Fin)
	for i = 1, K.Plates do
		local y = v + (i - (K.Plates + 1) / 2) * K.PlatePitch
		N.box(
			bay,
			"Plate",
			u + K.Panel,
			y - K.Skin / 2,
			K.Skin,
			u + 2 * K.Panel,
			y + K.Skin / 2,
			R.PlantTop - K.Skin,
			P.Stainless,
			DETAIL
		)
	end
	for _, side in R.Sides do
		local metal = if side > 0 then P.Stainless else P.Brass
		local h = K.BusHeight + side * K.Flange
		local bus = x + side * K.Wheel
		N.tube(bay, "Header", bus, v - span / 2, h, bus, v + span / 2, h, K.Pipe, metal, DETAIL)
		N.cylinder(bay, "Main", bus, v + side * span / 2, 0, h, K.Pipe, metal, DETAIL)
		N.cylinder(bay, "Drain", bus, v + side * span / 2, 0, K.Wheel, K.ReturnPipe, P.Hood, DETAIL)
		N.cylinder(bay, "UnionNut", bus, v + side * span / 2, K.Wheel, K.Wheel + K.Skin, K.Flange, metal, DETAIL)
		N.tube(bay, "Return", u + K.Panel, v - side * span / 2, h, bus, v - side * span / 2, h, K.Pipe, metal, DETAIL)
		for _, endSide in R.Sides do
			local y = v + endSide * span / 4 + side * K.PumpPitch / 2
			N.cylinder(bay, "Pump", bus, y, K.Skin, z, K.Wheel, P.Grate)
			N.cylinder(bay, "Riser", bus, y, z, h, K.Pipe, metal, DETAIL)
			N.cylinder(bay, "Strainer", bus, y, z, z + K.Panel, K.Flange, P.Fin, DETAIL)
			local tap = z + 2 * K.Panel
			N.tube(bay, "Stem", bus, y, tap, bus + K.Panel, y, tap, K.Skin, metal, DETAIL)
			N.tube(bay, "Shutoff", bus + K.Panel, y, tap, bus + K.Panel + K.Skin, y, tap, K.Wheel, metal, DETAIL)
			local gauge = tap + K.Panel
			N.tube(bay, "Gauge", bus, y, gauge, bus + K.Panel, y, gauge, K.Pipe, P.Stainless, DETAIL)
			local trim = template:Clone()
			trim:PivotTo(N.cf(bus, y, 0))
			trim.Parent = bay
			N.tube(bay, "ColdLeg", u + K.Panel, y, z / 2, bus, y, z / 2, K.ReturnPipe, metal, DETAIL)
		end
	end
	template:Destroy()
	local work = area[1][2] + K.CartLength
	trolley(bay, x, work)
	for i = 1, K.Pumps do
		-- Reserve the cart width at the end of the bench, bins to its left.
		local bin = u + (i - 0.5) * K.Panel
		N.boxAt(bay, "LeadBin", bin, work, K.Panel / 2, K.Panel - R.Rim, K.CartWidth, K.Panel, 0, P.Grate)
		N.cylinder(bay, "StowedLead", bin, work, K.Panel, K.CartHeight, R.Rim, P.Hood, DETAIL)
		N.cylinder(bay, "DustCap", bin, work, K.CartHeight, K.CartHeight + K.Skin, R.Grommet, P.Brass, DETAIL)
	end
end

-- Glazed service panels give inspection access to the physical equipment inside.
local function enclosure(parent: Instance, area: { { number } }, name: string, code: Sign)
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
	N.box(bay, "ServiceWall", back, a, 0, back + side * k.Wall, b, height, P.Fin)
	local inner = front - side * k.Wall
	local left, right = middle - k.Sign / 2, middle + k.Sign / 2
	for _, s in R.Sides do
		local start, stop = if s < 0 then a else right, if s < 0 then left else b
		N.box(bay, "Inspection", inner, start, 0, inner + side * k.Glass, stop, height, P.Glass)
		for i = 1, math.floor(k.Count / 2) do
			local y = start + (i - 0.5) * (stop - start) / math.floor(k.Count / 2)
			N.boxAt(
				bay,
				"Mullion",
				front - side * (k.Wall - k.Glass) / 2,
				y,
				height / 2,
				k.Wall - k.Glass,
				k.Rib,
				height,
				0,
				P.Stainless
			)
		end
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
	N.box(bay, "Transom", inner, left, k.Head + k.Trim, front, right, height, P.Fin)
end

function Plant.build(parent: Instance, code: Sign, assemble: Assemble)
	local areas = N.Plan.plant
	switchgear(parent, R.Feed[1], areas.A, code, assemble)
	switchgear(parent, R.Feed[2], areas.B, code, assemble)
	cooling(parent, areas.Cooling, assemble)
	enclosure(parent, areas.Cooling, "냉각  COOLING", code)
	for _, feed in R.Feed do
		enclosure(parent, areas[feed], "전력  POWER  " .. feed, code)
	end
end
return table.freeze(Plant)
