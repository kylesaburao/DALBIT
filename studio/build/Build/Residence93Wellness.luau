--!strict
-- West gallery, bathing court and gym. Build into the private residence
-- before Build.onFrame. Architecture owns room faces and automatic leaves.
-- Structure owns basin liners, drains, coping and the branch into plant.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local Plan = require("./Residence93Plan")
local Structure = require("./Residence93StructurePlan")
local Gallery = require("./ResidenceGallery")
local GalleryPlan = require("./ResidenceGalleryPlan")
local F = require("./ResidenceFurniture").fitted
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local Bath = require("./Residence93Bath")
local R = require("./Residence93")
local Gym = require("./Residence93WellnessGym")
local Pools = require("./Residence93WellnessPools")
local Deck = require("./Residence93WellnessDeck")
local W = require("./Residence93WellnessKit")
local P, Kit, TRIM = N.P, N.Kit, W.trim
local ROOMS, HALF, FLOOR = Plan.rooms, Plan.typical / 2, W.floor
local SPA, WEST, PLANT = R.Room.Spa, R.Room.West, R.Room.Plant
local WC, CHANGE = R.Room.WC4, R.Room.Changing
local HARVEST = "HarvestMoon"
local BANK_U = -58.55
local SEAM = Kit.Detail.SEAM_W * N.MetresPerStud

local function printOnPlant(m: Model)
	for _, bay in GalleryPlan.bays do
		if bay.name == HARVEST then
			local hang = table.clone(bay)
			hang.u, hang.v, hang.span = ROOMS.Plant.u1 + HALF, 3.5, 4.8
			local printModel = Gallery.single(m, hang)
			require("./Residence93Relief").remount(printModel)
			W.lights(printModel, WEST)
			return
		end
	end
	error("Residence93Wellness: missing west gallery artwork")
end

local function rill(parent: Instance)
	local m = N.model(parent, "WaterGarden")
	local u, v = -47, 0
	local tray = A.at(m, u, v, 0)
	A.rounded(tray, 2, 2.8, FLOOR, 0.22, 0.08, P.BlackStone)
	tray.panel("Liner", 0, 0, 1.84, 2.62, 0.22, 0.25, P.Fin, TRIM)
	W.water(m, u - 0.92, v - 1.31, u + 0.92, v + 1.31, 0.31, WEST, false)
	Form.rim(m, "StoneLip", u, v, 2, 2.8, 0.22, 0.35, 0, 0.08, 0.08, P.BlackStone, TRIM)
	Form.rim(m, "RillReveal", u, v, 1.96, 2.76, 0.35, 0.36, 0, 0.06, SEAM / 2, P.Fin, TRIM)
	for _, side in W.sides do
		local x, z = u - side * 0.46, v + side * 0.89
		N.cylinder(m, "Island", x, z, 0.25, 0.37, 0.34, P.BlackStone)
		N.cylinder(m, "Moss", x, z, 0.37, 0.42, 0.31, P.Lawn, TRIM)
		W.fern(m, x, z, 35, 0.42, 0.45)
	end
	local fall = u + 0.18
	Form.rounded(m, "Spring", u - 0.13, v + 0.1, 0.53, 0.78, 0.25, 1.23, 3, 0.19, P.BlackStone)
	Form.rounded(m, "Crest", u - 0.04, v + 0.1, 0.54, 0.68, 1.23, 1.30, 0, 0.08, P.PolishedBlack)
	Form.rounded(m, "Cascade", fall, v + 0.1, 0.031, 0.59, 0.31, 1.23, 0, 0.015, P.Glass, TRIM)
	Form.rounded(m, "RiverStone", u + 0.02, v - 0.51, 0.63, 0.33, 0.25, 0.57, -17, 0.165, P.BlackStone)
	for i = 1, 5 do
		local x, y = u - 0.62 + i * 0.14, v - 0.77 + math.cos(i) * SEAM
		W.stone(m, "Pebble", x, y, 0.30, 0.057 + 0.01 * math.sin(i), P.Stone)
	end
	local lens = tray.panel("PoolWash", 0.78, 0, 0.06, 1.46, 0.25, 0.27, P.Glow, TRIM)
	W.wash(lens, Enum.NormalId.Top, WEST)
end

local function gallery(parent: Instance)
	local m = N.model(parent, "WestGallery")
	rill(m)
	printOnPlant(m)
	W.controls(m, WEST, ROOMS.Plant.u1 + HALF, -2.75, -90)
end

local function filter(m: Model, v: number)
	local u, h = BANK_U, 2.37
	N.cylinder(m, "Foot", u, v, 0.19, 0.30, 0.64, P.Fin)
	N.cylinder(m, "Filter", u, v, 0.30, h, 0.70, P.Stainless)
	for _, y in { 0.39, 1.94, h } do
		N.cylinder(m, "Band", u, v, y, y + 0.053, 0.73, P.Fin, TRIM)
	end
	N.cylinder(m, "Shoulder", u, v, h + 0.053, h + 0.19, 0.51, P.Grate)
	N.cylinder(m, "Cap", u, v, h + 0.19, h + 0.26, 0.38, P.Stainless)
	N.tube(m, "Gauge", u + 0.69, v, 1.48, u + 0.79, v, 1.48, 0.14, P.Fin)
	N.tube(m, "Face", u + 0.79, v, 1.48, u + 0.81, v, 1.48, 0.11, P.Ceramic, TRIM)
	N.segment(m, "Needle", u + 0.818, v, 1.48, u + 0.818, v + 0.052, 1.55, 0.014, P.Hood, TRIM)
	W.ring(m, "DialBezel", N.cf(u + 0.812, v, 1.48) * CFrame.Angles(0, 0, math.pi / 2), 0.14, 0.044, 0.03, P.Brass)
	N.tube(m, "Pivot", u + 0.81, v, 1.48, u + 0.838, v, 1.48, 0.018, P.Fin, TRIM)
	for i = 1, 8 do
		local angle = i * math.pi / 4
		local x, y = u + 0.61 * math.cos(angle), v + 0.61 * math.sin(angle)
		N.cylinder(m, "CapBolt", x, y, h + 0.053, h + 0.096, 0.034, P.Stainless, TRIM)
	end
	local pipe = Structure.riser.radius
	N.cylinder(m, "Branch", u, v, h + 0.26, 3.12, pipe, P.Stainless)
	N.tube(m, "Inlet", u, v, 3.12, u - 1.03, v, 3.12, pipe, P.Stainless)
	W.stone(m, "Elbow", u, v, 3.12, pipe, P.Stainless)
	N.cylinder(m, "UnionNut", u, v, 2.81, 2.81 + SEAM * 2, pipe * 1.45, P.Fin, TRIM)
end

local function plant(parent: Instance)
	local m = N.model(parent, "DryPlant")
	local r, riser = ROOMS.Plant, Structure.riser
	local u, v, diameter = riser.u, riser.v, riser.radius * 2
	local manifold = BANK_U - 1.03
	local valvePitch = 0.63
	N.boxAt(m, "MaintenanceBed", BANK_U, -0.19, (0.19 + FLOOR) / 2, 1.70, 6.02, 0.19 - FLOOR, 0, P.BlackStone)
	for _, station in { -2.27, -0.19, 1.89 } do
		filter(m, station)
	end
	-- Above-head supply line joins the filters to the low, independently
	-- accessible valve bank. The wet branch is isolated at the south return.
	N.tube(m, "Manifold", manifold, v, 3.12, manifold, 1.89, 3.12, riser.radius, P.Stainless)
	N.cylinder(m, "Return", manifold, v, 0.84, 3.12, riser.radius, P.Stainless)
	N.tube(m, "Header", manifold, v, 0.84, u + 1.5 * valvePitch, v, 0.84, riser.radius, P.Stainless)
	N.cylinder(m, "DrainConnection", u, v, riser.top, 0.84, riser.radius, P.Stainless)
	N.cylinder(m, "Flange", u, v, riser.top, riser.top + SEAM, diameter, P.Fin, TRIM)
	N.boxAt(m, "Isolation", u, v - 0.20, 0.81, 2.90, 0.08, 1.62, 0, P.Fin)
	for i = 1, 4 do
		local x = u + (i - 2.5) * valvePitch
		N.tube(m, "Valve", x, v - 0.16, 0.84, x, v + 0.14, 0.84, riser.radius, P.Stainless)
		local axle = v + 0.165
		local front = N.cf(x, axle, 0.84) * CFrame.Angles(math.pi / 2, 0, 0)
		W.ring(m, "Wheel", front, diameter, 0.05, SEAM, P.Brass)
		N.tube(m, "Hub", x, v + 0.14, 0.84, x, v + 0.21, 0.84, riser.radius / 2, P.Fin, TRIM)
		for ray = 1, 3 do
			local angle = ray * math.pi * 2 / 3
			local reach = diameter - SEAM / 2
			N.tube(
				m,
				"Spoke",
				x,
				axle,
				0.84,
				x + reach * math.cos(angle),
				axle,
				0.84 + reach * math.sin(angle),
				SEAM / 2,
				P.Brass,
				TRIM
			)
		end
	end
	-- Reserve a dry service gallery behind the filter bank to inspect
	-- the rear ventilation cabinet without crossing the equipment face.
	local grille = -Plan.faceU
	N.box(m, "Ventilation", grille, -3.62, FLOOR, grille + 0.76, 2.67, 2.48, P.Fin)
	for i = 1, 3 do
		local y = -2.53 + (i - 1) * 2.01
		N.boxAt(m, "Grille", grille + 0.79, y, 1.3, 0.06, 1.83, 1.94, 0, P.Grate, TRIM)
		local face = N.cf(grille + 0.842, y, 1.3) * CFrame.Angles(0, 0, math.pi / 2)
		Form.rimAt(m, "ServiceFrame", face, 1.94, 1.83, 0.044, 0.12, SEAM, P.Fin)
		for j = 1, 8 do
			local fin =
				N.boxAt(m, "Vane", grille + 0.86, y, 0.52 + 0.21 * (j - 1), 0.09, 1.70, 0.074, 0, P.Stainless, TRIM)
			fin.CFrame *= CFrame.Angles(0, 0, -math.pi / 6)
		end
	end
	local cabinetV = r.v1 - HALF - 0.40
	C.case(m, -56.92, cabinetV, 180, 5, 0.8, 2.15, C.Stock.Supply)
	W.controls(m, PLANT, r.u1 - HALF, -2.75, 90)
end

local function changing(parent: Instance)
	local m = N.model(parent, "ChangingSuite")
	local r = ROOMS.Change
	local w, d = 1.60, 1.82
	local u, v = r.u0 + HALF + d / 2, r.v1 - HALF - w / 2
	for i = 0, 1 do
		Bath.shower(m, CHANGE, u, v - i * (w + SEAM), -90, w, d, 1)
	end
	local endU = -49.73
	local edge = v - 1.5 * w - 2 * SEAM
	local wall = N.box(m, "RinseReturn", r.u0 + HALF, edge - Plan.typical, FLOOR, endU, edge, r.ceiling, P.Stone)
	Kit.structural(wall)
	local strip =
		N.box(m, "Recess", r.u0 + HALF, edge - Plan.typical - 0.04, 2.29, endU, edge - Plan.typical, 2.36, P.Glow, TRIM)
	W.wash(strip, Enum.NormalId.Bottom, CHANGE)
	local hookV = edge - Plan.typical
	for i = 1, 3 do
		local a = endU - i * 0.42
		N.tube(m, "RobePin", a, hookV, 1.61, a, hookV - 0.092, 1.61, 0.025, P.Brass, TRIM)
		W.stone(m, "RobeStop", a, hookV - 0.092, 1.61, 0.041, P.Fin)
	end
	C.case(m, -48.4, r.v1 - HALF - 0.33, 180, 2.40, 0.66, 2.15, C.Stock.Towels)
	C.case(m, r.u1 - HALF - 0.32, -20.0, 90, 3.78, 0.64, 2.15, C.Stock.Coats)
	A.bench(m, -51.39, -22.1, -90, 1.98, 0.73, 2, P.OatmealLinen)
	W.controls(m, CHANGE, r.u0 + HALF, -20.68, -90)
end

local function vanityWall(): Plan.Wall
	for _, wall in Plan.walls do
		if wall.name == "SpaReturn" then
			return wall
		end
	end
	error("Residence93Wellness: WC4 has no vanity backing")
end

local function washroom(parent: Instance)
	local m = N.model(parent, "SpaWashroom")
	local r = ROOMS.SpaWC
	local face = r.u0 + HALF
	Bath.shower(m, WC, face + 1.37, r.v1 - HALF - 0.9, 180, 2.74, 1.8, 1)
	Bath.wc(m, WC, face + 0.47, -19.59, -90)
	Bath.bath(m, WC, face + 0.52, -21.58, 90, 2.14, 1.04, 1)
	local wall = vanityWall()
	Bath.vanity(m, WC, wall.at + wall.depth / 2 + 0.33, -19.3, -90, 2.16)
	F.planter(m, -41.61, -23.1, 0, 0.33, 1.63)
	W.controls(m, WC, r.u1 - HALF, -21.05, 90)
end

local function arrival(parent: Instance)
	local m = N.model(parent, "SpaArrival")
	local wall = ROOMS.Gym.u1 + HALF
	C.case(m, wall + 0.31, -6.60, -90, 3.21, 0.62, 0.88, C.Stock.Towels)
	for i = 1, 3 do
		W.towel(m, wall + 0.31, -5.18 - i * 0.30, 0, 0.88)
	end
	A.lamp(m, SPA, wall + 0.31, -7.78, 0.88, 0.61)
	F.planter(m, -45.36, -5.04, 0, 0.42, 1.85)
	A.bench(m, -44.61, -7.09, 180, 2.26, 0.71, 2, P.OatmealLinen)
	W.controls(m, SPA, wall, -8.95, -90)
end

local function build(parent: Instance)
	local function group(name: string, construct: (Instance) -> ())
		local m, flush = Kit.chunk(name)
		construct(m)
		flush(parent)
	end
	group(WEST, gallery)
	group(PLANT, plant)
	group(R.Room.Gym, Gym.build)
	group(CHANGE, changing)
	group(WC, washroom)
	group(SPA, function(m: Instance)
		arrival(m)
		Deck.build(m)
		Pools.build(m)
	end)
end

return table.freeze({ build = build })
