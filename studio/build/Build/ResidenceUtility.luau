--!strict
-- Edit-only loose equipment for Detail.Services. Nothing here modifies
-- installed Services. Each setting takes its height from its supporting top.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local F = require("./ResidenceFurniture")
local Decor = require("./ResidenceSocialDecor")
local Plan = require("./ResidenceUtilityPlan")
local FLOOR = require("./ResidenceFloorsPlan").top
local R, P = Rooms.byId, N.P
local BOTH = table.freeze({ -1, 1 })
local DETAIL = table.freeze({ decor = true })
local TASK = "ShopTask"
local BOARD = N.Kit.Detail.BOARD_T * N.MetresPerStud

-- Bound bath sheets. The narrow stripe replaces the fabric through the
-- folded edge so the stripe and the terry have no coincident faces.
local function linen(parent: Instance, u: number, v: number, bottom: number, count: number)
	local m = N.model(parent, "BathSheets")
	local thickness = 0.064
	for i = 1, count do
		local h = bottom + (i - 0.5) * thickness
		local w = 0.5 - i * 0.008
		local cloth = if i % 2 == 0 then P.CharcoalWool else P.OatmealLinen
		N.boxAt(m, "Fold", u, v, h, w, 0.25, thickness, 0, cloth, DETAIL)
		for _, s in BOTH do
			N.boxAt(m, "Stripe", u, v + s * 0.135, h, w, 0.02, thickness, 0, P.TealVelvet, DETAIL)
			N.boxAt(m, "Hem", u, v + s * 0.155, h, w, 0.02, thickness, 0, cloth, DETAIL)
		end
	end
end

local function pump(parent: Instance, u: number, v: number, h: number, body: N.Finish)
	local m = N.model(parent, "Dispenser")
	N.cylinder(m, "Soap", u, v, h, h + 0.155, 0.051, body, DETAIL)
	N.cylinder(m, "Collar", u, v, h + 0.155, h + 0.18, 0.037, P.Brass, DETAIL)
	N.cylinder(m, "Stem", u, v, h + 0.18, h + 0.218, 0.012, P.Fin, DETAIL)
	N.boxAt(m, "Spout", u, v + 0.027, h + 0.23, 0.028, 0.092, 0.024, 0, P.Brass, DETAIL)
end

local function drinks(parent: Instance, u: number, v: number, h: number)
	local m = N.model(parent, "WaterService")
	local tray = Plan.tray
	local top = h + 0.024
	N.cylinder(m, "Tray", u, v, h, top, tray.radius, P.Walnut, DETAIL)
	for _, cup in tray.cups do
		local x, y = u + cup.du, v + cup.dv
		N.cylinder(m, "Coaster", x, y, top, top + 0.012, tray.coaster, P.Brass, DETAIL)
		Decor.tumbler(m, x, y, top + 0.012)
	end
	local y = v + tray.flaskV
	N.cylinder(m, "Carafe", u, y, top, top + 0.22, tray.flaskRadius, P.Celadon, DETAIL)
	N.cylinder(m, "Neck", u, y, top + 0.22, top + 0.31, 0.041, P.Celadon, DETAIL)
	N.cylinder(m, "Cork", u, y, top + 0.31, top + 0.336, 0.048, P.Oak, DETAIL)
end

local function pool(parent: Instance)
	local p = N.Plan.Pool
	local deck = Plan.deck(p.u0, p.u1)
	local press = deck.press
	local u, v, h = press.u, press.v, press.top
	F.cabinet(parent, u, v, 180, press.width, press.depth, h, P.Oak).Name = "LinenPress"
	F.lamp(parent, u, v, 0, 0.66, h)
	local pad = (N.Kit.Plan.SEAT_Z + N.Kit.Detail.CUSHION_T / 2) * N.MetresPerStud
	for _, side in BOTH do
		linen(parent, u + side * 0.62, v, h, 3)
		linen(parent, u + side * 1.23, v, h, 4)
	end
	for _, x in deck.drums do
		drinks(parent, x, deck.v, deck.drumTop)
		for _, side in BOTH do
			-- The towels sit entirely on the fixed foot pad.
			linen(parent, x + side * deck.halfPitch, deck.v - 0.71, pad, 1)
		end
	end
end

-- The flywheel, footplates and sliding carriage all share a single spine.
-- Its upholstered saddle is part of the exercise prop.
local function gym(parent: Instance)
	local m = N.model(parent, "RowingMachine")
	local s = Plan.rower
	local u, v = s.u, s.v
	local h = FLOOR + s.top
	F.surface(m, u, v, 0, s.width, s.depth, FLOOR, h, P.CharcoalWool)
	local front = v - 0.9
	for _, y in { front, v + 0.99 } do
		N.boxAt(m, "Stabilizer", u, y, h + 0.045, 0.77, 0.12, 0.09, 0, P.Grate)
		N.boxAt(m, "Riser", u, y, h + 0.15, 0.15, 0.1, 0.12, 0, P.Fin)
	end
	N.boxAt(m, "Spine", u, v, h + 0.27, 0.14, 2.38, 0.12, 0, P.Oak)
	N.boxAt(m, "Slide", u, v + 0.35, h + 0.348, 0.104, 1.66, 0.036, 0, P.Stainless, DETAIL)
	N.boxAt(m, "Carriage", u, v + 0.35, h + 0.398, 0.22, 0.26, 0.064, 0, P.Fin)
	N.boxAt(m, "Saddle", u, v + 0.35, h + 0.471, 0.41, 0.3, 0.082, 0, P.CognacLeather)
	local axle = h + 0.61
	N.tube(m, "Flywheel", u - 0.16, front, axle, u + 0.16, front, axle, 0.28, P.Grate)
	for _, side in BOTH do
		local x = u + side * 0.19
		N.tube(m, "Trim", u + side * 0.16, front, axle, x, front, axle, 0.253, P.Oak, DETAIL)
		N.tube(m, "Hub", x, front, axle, u + side * 0.216, front, axle, 0.083, P.Fin, DETAIL)
		N.boxAt(m, "Footplate", x, v - 0.34, h + 0.28, 0.24, 0.33, 0.078, 0, P.Fin)
		N.boxAt(m, "Instep", x, v - 0.32, h + 0.34, 0.23, 0.071, 0.042, 0, P.CognacLeather, DETAIL)
	end
	N.tube(m, "Draw", u, front, axle, u, v - 0.48, axle, 0.02, P.Stainless, DETAIL)
	N.tube(m, "Grip", u - 0.29, v - 0.48, axle, u + 0.29, v - 0.48, axle, 0.034, P.Hood, DETAIL)
	N.segment(m, "MonitorArm", u, front, axle + 0.25, u, v - 0.73, h + 1.04, 0.052, P.Fin)
	N.boxAt(m, "Meter", u, v - 0.73, h + 1.11, 0.28, 0.063, 0.16, 0, P.Grate)
	N.boxAt(m, "Screen", u, v - 0.692, h + 1.11, 0.244, 0.013, 0.12, 0, P.Water, DETAIL)
	for i = 1, 5 do
		local bar = i * 0.014
		N.boxAt(m, "Split", u + (i - 3) * 0.034, v - 0.68, h + 1.066 + bar / 2, 0.019, 0.011, bar, 0, P.Glow, DETAIL)
	end
end

local function changing(parent: Instance)
	local r = R.W03
	local v = r.v1 - Rooms.wall / 2 - 0.18
	-- The upper valet boards leave the pegs and the bench available.
	for _, offset in { 1.75, 3.95 } do
		linen(parent, r.u0 + offset, v, 1.84, 2)
	end
end

local function shower(parent: Instance)
	local r = R.W04
	local v = r.v0 + Rooms.wall / 2 + 0.14
	for _, fraction in { 0.25, 0.75 } do
		local u = r.u0 + (r.u1 - r.u0) * fraction
		for _, side in BOTH do
			pump(parent, u + side * 0.68, v, 1.07, if side < 0 then P.Celadon else P.Ceramic)
		end
	end
end

local function sauna(parent: Instance)
	local m = N.model(parent, "WaterPail")
	local p = Plan.bucket
	local u, v, h, r = p.u, p.v, FLOOR + p.top, p.width / 2
	N.cylinder(m, "Staves", u, v, FLOOR, h, r, P.Oak)
	for _, z in { FLOOR + 0.045, h - 0.052 } do
		N.cylinder(m, "Hoop", u, v, z, z + 0.023, r + 0.008, P.Fin, DETAIL)
	end
	N.cylinder(m, "Well", u, v, h, h + 0.009, r - 0.025, P.Water, DETAIL)
	N.cylinder(m, "Scoop", u - 0.085, v, h + 0.009, h + 0.074, 0.066, P.Walnut, DETAIL)
	N.tube(m, "Dipper", u - 0.04, v, h + 0.05, u + 0.34, v, h + 0.15, 0.019, P.Walnut, DETAIL)
end

local function rest(parent: Instance)
	local r = R.W06
	local u, v = r.u1 - 0.58, r.v0 + 3.2
	drinks(parent, u, v - 0.58, 0.9)
	Decor.book(parent, u, v, 90, 0.9, P.TealVelvet)
end

-- Labelled bins stand on the actual shelf courses. Follow the
-- bay widths and board stock of ResidenceFurniture, including its backing.
local function stock(parent: Instance, s: Plan.Station, finish: N.Finish)
	local m = N.model(parent, "Supplies")
	local bays, rows, pitch, rise = F.shelfLayout(s.width, s.top)
	local width, depth = (pitch - BOARD) * 0.82, (s.depth - BOARD) * 0.76
	local height = (rise - BOARD) * 0.64
	local y = s.v - BOARD / 2
	local run = Plan.stockRun(s)
	local lid = width + 0.028
	for i = 1, bays do
		local x = s.u + (i - (bays + 1) / 2) * pitch
		if x - lid / 2 < run.u - run.width / 2 then
			continue
		end
		for j = 0, rows - 1 do
			if (i + j) % 4 ~= 0 then
				local h = BOARD + j * rise
				N.boxAt(m, "Bin", x, y, h + height / 2, width, depth, height, 0, finish, DETAIL)
				N.boxAt(m, "Lid", x, y, h + height + 0.016, lid, depth + 0.028, 0.032, 0, P.Fin, DETAIL)
				N.boxAt(m, "Ticket", x, y - depth / 2 - 0.006, h + height / 2, 0.19, 0.012, 0.071, 0, P.Ceramic, DETAIL)
			end
		end
	end
end

local function laundry(parent: Instance)
	local s = Plan.folding
	local u, v, h = s.u, s.v, s.top
	linen(parent, u - 1.61, v, h, 3)
	linen(parent, u - 0.96, v, h, 2)
	local m = N.model(parent, "Pressing")
	local pad = h + 0.034
	F.surface(m, u + 0.79, v, 0, 1.92, 0.74, h, pad, P.TealVelvet)
	local x = u + 1.34
	N.boxAt(m, "Soleplate", x, v, pad + 0.016, 0.31, 0.16, 0.032, 0, P.Stainless, DETAIL)
	N.boxAt(m, "SteamTank", x, v, pad + 0.078, 0.278, 0.14, 0.092, 0, P.Ceramic, DETAIL)
	for _, side in BOTH do
		local a = x + side * 0.084
		N.cylinder(m, "Mount", a, v, pad + 0.124, pad + 0.203, 0.021, P.Fin, DETAIL)
	end
	N.tube(m, "Handle", x - 0.11, v, pad + 0.203, x + 0.11, v, pad + 0.203, 0.027, P.Hood, DETAIL)

	local rail = Plan.drying
	local hem = 0.022
	for i = -1, 1 do
		local y = rail.v + i * 0.86
		local cloth = if i == 0 then P.TealVelvet else P.OatmealLinen
		-- Both drops hang from the fold over the rail.
		local roll = rail.radius + hem
		N.tube(m, "Fold", rail.u, y - 0.33, rail.axis, rail.u, y + 0.33, rail.axis, roll, cloth, DETAIL)
		for _, side in BOTH do
			local a = rail.u + side * (roll - hem / 2)
			local low = rail.axis - 0.98 + side * 0.1
			N.box(m, "Drape", a - hem / 2, y - 0.33, low, a + hem / 2, y + 0.33, rail.axis, cloth, DETAIL)
			N.boxAt(m, "Binding", a, y, low - hem / 2, hem, 0.66, hem, 0, P.CharcoalWool, DETAIL)
		end
	end
end

local function housekeeping(parent: Instance)
	local s = Plan.sorting
	linen(parent, s.u - 0.59, s.v, s.top, 4)
	linen(parent, s.u, s.v, s.top, 3)
	for i = 1, 3 do
		pump(parent, s.u + 0.25 + i * 0.17, s.v, s.top, if i == 2 then P.Celadon else P.Ceramic)
	end
end

local function workshop(parent: Instance)
	local m = N.model(parent, "WorkbenchTools")
	local s = Plan.bench
	local u, v, h = s.u, s.v, s.top
	F.surface(m, u, v, 0, 1.55, 0.67, h, h + 0.017, P.CharcoalWool)
	local x = u - 1.37
	N.cylinder(m, "Foot", x, v, h, h + 0.048, 0.176, P.Fin, DETAIL)
	N.segment(m, "LowerArm", x, v, h + 0.048, x - 0.21, v, h + 0.56, 0.045, P.Stainless, DETAIL)
	N.segment(m, "UpperArm", x - 0.21, v, h + 0.56, x + 0.42, v, h + 0.8, 0.045, P.Stainless, DETAIL)
	N.tube(m, "Pivot", x - 0.21, v - 0.046, h + 0.56, x - 0.21, v + 0.046, h + 0.56, 0.053, P.Fin, DETAIL)
	N.boxAt(m, "Shade", x + 0.56, v, h + 0.8, 0.37, 0.21, 0.09, 0, P.Grate, DETAIL)
	local lens = N.boxAt(m, "Lens", x + 0.56, v, h + 0.745, 0.34, 0.18, 0.02, 0, P.Glow, DETAIL)
	N.Kit.light(lens, TASK)
	x = u + 1.37
	N.cylinder(m, "Swivel", x, v, h, h + 0.08, 0.19, P.Grate, DETAIL)
	N.boxAt(m, "Vise", x, v, h + 0.151, 0.33, 0.21, 0.142, 0, P.Fin, DETAIL)
	for _, side in BOTH do
		N.boxAt(m, "Jaw", x + side * 0.127, v, h + 0.284, 0.076, 0.246, 0.124, 0, P.Stainless, DETAIL)
	end
	N.tube(m, "Screw", x + 0.165, v, h + 0.15, x + 0.32, v, h + 0.15, 0.039, P.Stainless, DETAIL)
	N.tube(m, "TommyBar", x + 0.29, v, h + 0.023, x + 0.29, v, h + 0.277, 0.015, P.Brass, DETAIL)
end

local function monitor(parent: Instance)
	local s = Plan.console
	local m = N.model(parent, "Monitoring")
	local u, v, h = s.u, s.v - 0.11, s.top
	N.boxAt(m, "Stand", u, v, h + 0.019, 0.43, 0.26, 0.038, 0, P.Fin, DETAIL)
	N.cylinder(m, "Stem", u, v, h + 0.038, h + 0.17, 0.048, P.Stainless, DETAIL)
	N.boxAt(m, "Display", u, v, h + 0.45, s.width, 0.08, 0.56, 0, P.Grate, DETAIL)
	N.boxAt(m, "Screen", u, v + 0.048, h + 0.45, s.width - 0.05, 0.016, 0.5, 0, P.Water, DETAIL)
	for i = 1, 8 do
		local level = 0.13 + 0.074 * math.sin(i)
		N.boxAt(
			m,
			"Meter",
			u + (i - 4.5) * s.width / 10,
			v + 0.062,
			h + 0.32 + level / 2,
			0.069,
			0.012,
			level,
			0,
			P.Glow,
			DETAIL
		)
	end
	N.boxAt(m, "Keyboard", u, v + 0.31, h + 0.017, 0.54, 0.18, 0.034, 0, P.Fin, DETAIL)
	for i = -1, 1 do
		N.boxAt(m, "KeyRow", u, v + 0.31 + i * 0.047, h + 0.041, 0.496, 0.036, 0.014, 0, P.Hood, DETAIL)
	end
end

local function electrical(parent: Instance)
	local r = R.H06B
	for _, side in BOTH do
		local x = if side < 0 then r.u0 + 0.67 else r.u1 - 0.67
		for _, v in { r.v0 + 1.3, r.v1 - 1.3 } do
			-- Pilot lamps sit directly above each isolator handle.
			local u = x - side * 0.445
			N.tube(parent, "Bezel", u, v, 1.625, u - side * 0.024, v, 1.625, 0.036, P.Stainless, DETAIL)
			N.tube(parent, "Pilot", u - side * 0.024, v, 1.625, u - side * 0.033, v, 1.625, 0.022, P.Glow, DETAIL)
		end
	end
end

local function plant(parent: Instance)
	local s = Plan.filters
	local v, h = s.valveV, s.height
	for i = 0, 2 do
		local m = N.model(parent, "FlowGauge")
		local u = s.first + i * s.pitch
		N.tube(m, "Case", u, v, h, u, v + 0.086, h, 0.15, P.Fin, DETAIL)
		N.tube(m, "Dial", u, v + 0.086, h, u, v + 0.103, h, 0.131, P.Ceramic, DETAIL)
		for j = -3, 3 do
			local a = math.rad(j * 33)
			local x, z = math.sin(a), math.cos(a)
			N.segment(
				m,
				"Tick",
				u + x * 0.095,
				v + 0.109,
				h + z * 0.095,
				u + x * 0.119,
				v + 0.109,
				h + z * 0.119,
				0.012,
				P.Fin,
				DETAIL
			)
		end
		N.segment(m, "Pointer", u, v + 0.111, h, u + (i - 1) * 0.042, v + 0.111, h + 0.078, 0.016, P.Walnut, DETAIL)
		N.tube(m, "Boss", u, v + 0.103, h, u, v + 0.127, h, 0.023, P.Brass, DETAIL)
	end
end

local function hoist(parent: Instance)
	local id = R.H01.id
	stock(N.Kit.folder(parent, id), Plan.shelves[id], P.Oak)
end

local function build(parent: Instance)
	local function room(r: Rooms.Room): Folder
		return N.Kit.folder(parent, r.id)
	end
	pool(room(R.W01))
	gym(room(R.W02))
	changing(room(R.W03))
	shower(room(R.W04))
	sauna(room(R.W05))
	rest(room(R.W06))
	hoist(parent)
	laundry(room(R.H02))
	housekeeping(room(R.H03))
	stock(room(R.H04), Plan.shelves[R.H04.id], P.OatmealLinen)
	local shop = room(R.H05)
	stock(shop, Plan.shelves[R.H05.id], P.Stainless)
	workshop(shop)
	monitor(room(R.H06))
	electrical(room(R.H06B))
	plant(room(R.H07))
end

return table.freeze({ build = build, hoist = hoist })
