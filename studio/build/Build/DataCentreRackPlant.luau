--!strict
-- Edit-only plant fit-out. All connections outside these three reservations go below
-- the access floor. The cooling bay has separate machine and building headers.
local N = require("./DataCentreNative")
local R = require("./DataCentreKitRacks")
local P = N.P
local K = R.Plant
local DETAIL = table.freeze({ decor = true })
local Plant = {}

local function switchgear(parent: Instance, name: string, area: { { number } })
	local bank = N.model(parent, name)
	local sign = if area[1][1] < 0 then 1 else -1
	local outer = if sign > 0 then area[1][1] else area[3][1]
	local v = (area[1][2] + area[3][2]) / 2
	local u = outer + sign * K.StandOff
	local front = u + sign * K.BayWidth
	local span = K.Cabinets * K.Pitch
	local metal = if sign > 0 then P.Stainless else P.Brass
	N.box(bank, "Distribution", u, v - span / 2, 0, front, v + span / 2, R.PlantTop, P.Grate)
	for i = 1, K.Cabinets do
		local y = v + (i - (K.Cabinets + 1) / 2) * K.Pitch
		local x = front + sign * K.Skin
		N.box(bank, "Isolator", front, y - K.Width / 2, K.Skin, x, y + K.Width / 2, K.BusHeight - K.Skin, P.Fin, DETAIL)
		N.boxAt(
			bank,
			"Meter",
			x + sign * K.Skin / 2,
			y,
			R.Height,
			K.Skin,
			K.Width - K.Panel,
			K.Panel,
			0,
			P.Black,
			DETAIL
		)
		N.boxAt(bank, "Disconnect", x + sign * K.Skin / 2, y, R.Height / 2, K.Skin, K.Panel, K.Skin, 0, metal, DETAIL)
		for j = 1, K.Vents do
			N.boxAt(
				bank,
				"Exhaust",
				x + sign * K.Skin / 2,
				y,
				j * K.Skin + K.Skin,
				K.Skin,
				K.Width - K.Panel,
				K.Skin / 2,
				0,
				P.Grate,
				DETAIL
			)
		end
	end
	local x = front + sign * K.Pipe
	N.tube(bank, "Busbar", x, v - span / 2, K.BusHeight, x, v + span / 2, K.BusHeight, K.Pipe, metal, DETAIL)
	for _, side in R.Sides do
		local y = v + side * span / 2
		N.cylinder(bank, "Feeder", x, y, 0, K.BusHeight, K.Pipe, metal, DETAIL)
		N.cylinder(bank, "Gland", x, y, 0, K.Panel, K.ReturnPipe, P.Hood, DETAIL)
	end
end

local function trolley(parent: Instance, x: number, y: number)
	local w, l, h = K.CartWidth, K.CartLength, K.CartHeight
	local cart = N.model(parent, "ServiceCart")
	N.boxAt(cart, "ToolChest", x, y, h / 2 + K.Skin, w, l, h - 2 * K.Skin, 0, P.Fin)
	for _, side in R.Sides do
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

local function cooling(parent: Instance, area: { { number } })
	local bay = N.model(parent, "HeatExchange")
	local u = area[1][1] + K.StandOff
	local v = (area[1][2] + area[3][2]) / 2
	local x = u + K.BayWidth
	local span = K.PumpPitch * K.Pumps
	local z = R.Height / 2
	N.box(bay, "DripTray", u - K.Panel, v - span / 2, 0, x + K.Panel, v + span / 2, K.Skin, P.Grate)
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
		N.tube(bay, "Return", u + K.Panel, v - side * span / 2, h, bus, v - side * span / 2, h, K.Pipe, metal, DETAIL)
		for _, endSide in R.Sides do
			local y = v + endSide * span / 4 + side * K.PumpPitch / 2
			N.cylinder(bay, "Pump", bus, y, K.Skin, z, K.Wheel, P.Grate)
			N.cylinder(bay, "Riser", bus, y, z, h, K.Pipe, metal, DETAIL)
			N.cylinder(bay, "Strainer", bus, y, z, z + K.Panel, K.Flange, P.Fin, DETAIL)
			local tap = z + 2 * K.Panel
			N.tube(bay, "Stem", bus, y, tap, bus + K.Panel, y, tap, K.Skin, metal, DETAIL)
			N.tube(bay, "Shutoff", bus + K.Panel, y, tap, bus + K.Panel + K.Skin, y, tap, K.Wheel, metal, DETAIL)
			N.tube(bay, "ColdLeg", u + K.Panel, y, z / 2, bus, y, z / 2, K.ReturnPipe, metal, DETAIL)
		end
	end
	trolley(bay, x, area[1][2] + K.CartLength)
end

function Plant.build(parent: Instance)
	local areas = N.Plan.plant
	switchgear(parent, R.Feed[1], areas.A)
	switchgear(parent, R.Feed[2], areas.B)
	cooling(parent, areas.Cooling)
end
return table.freeze(Plant)
