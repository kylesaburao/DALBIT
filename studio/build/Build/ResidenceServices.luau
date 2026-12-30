--!strict
-- R031 domestic support and wellness. The three tower connections are
-- labelled planning holds with intact slabs, independent of the house bank.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local F = require("./ResidenceFurniture")
local Bath = require("./ResidencePlumbing")
local Wellness = require("./ResidenceServicesWellness")
local Circulation = require("./Circulation")
local Kit, P, L = N.Kit, N.P, N.Plan
local R = Rooms.byId
local SCALE = N.MetresPerStud
local LINE = Kit.Detail.BRASS_LINE_D * SCALE
local HALF = Rooms.wall / 2
local TRIM = table.freeze({ decor = true })
local TASK = "ShopDown"
local BOTH = table.freeze({ -1, 1 })

local function plaque(parent: Instance, u: number, v: number, h: number, yaw: number, w: number, text: string)
	local p = Circulation.sign(
		parent,
		"Legend",
		"x",
		0,
		0,
		1,
		0,
		w / SCALE,
		text,
		w / 19 / SCALE,
		{ plate = P.Hood, color = P.Ceramic }
	)
	p.CFrame = N.cf(u, v, h, yaw) * CFrame.new(0, 0, -p.Size.Z / 2)
end

-- A surface diffuser under a folded dark tray. Read the local clear
-- height, including the two different tall sports rooms.
local function taskLight(parent: Instance, u: number, v: number, ceiling: number)
	local h = ceiling - 2 * LINE
	N.boxAt(parent, "Housing", u, v, h + LINE, 1.75, 0.26, 2 * LINE, 0, P.Fin, TRIM)
	local lens = N.boxAt(parent, "Diffuser", u, v, h - LINE / 2, 1.62, 0.18, LINE, 0, P.Glow, TRIM)
	Kit.light(lens, TASK)
end

local function receiving(parent: Instance)
	local r = L.Service
	local side = 3 -- square service hoist on the south-west corner, R031 detail
	local x, y = r.u0 + side, r.v0 + side
	local shell = N.model(parent, "HoistReserve")
	N.box(shell, "BlindReturn", r.u0 + HALF, y - Rooms.wall, 0, x, y, R.H01.ceiling, P.Charcoal)
	N.box(shell, "BlindFront", x - Rooms.wall, r.v0 + HALF, 0, x, y - Rooms.wall, R.H01.ceiling, P.Charcoal)
	Kit.structural(shell)
	plaque(parent, x, r.v0 + side / 2, 1.55, -90, 2.3, "화물 승강기 예비 공간\nHOIST RESERVE")
	local v = r.v1 - 0.59
	F.cabinet(parent, x + 1.22, v, 180, 2, 0.74, 0.9, P.Stone).Name = "Unpacking"
	F.cabinet(parent, x + 3.89, v, 180, 2.28, 0.74, 2.2, P.Oak).Name = "Parcels"
	for _, s in BOTH do
		local a = x + 1.22 + s * 0.48
		N.boxAt(parent, "Delivery", a, v, 1.05, 0.63, 0.46, 0.3, 0, P.Oak)
		N.boxAt(parent, "Tape", a, v, 1.21, 0.065, 0.46, 0.02, 0, P.Fin, TRIM)
	end
	F.shelf(parent, r.u1 - 0.48, r.v0 + 1.41, 90, 2.35, 0.62, 1.93, P.Fin).Name = "Returns"
	F.shelf(parent, r.u0 + 1.45, v, 180, 2.35, 0.58, 1.93, P.Oak).Name = "Incoming"
	taskLight(parent, x + 2.6, v - 1.63, R.H01.ceiling)
end

local function appliance(parent: Instance, u: number, v: number, name: string)
	local m = N.model(parent, name)
	N.boxAt(m, "Shell", u, v, 0.47, 0.86, 0.78, 0.94, 0, P.Stainless)
	N.tube(m, "DrumBezel", u, v + 0.39, 0.42, u, v + 0.45, 0.42, 0.29, P.Grate)
	N.tube(m, "Porthole", u, v + 0.45, 0.42, u, v + 0.48, 0.42, 0.238, P.EclipseGlass, TRIM)
	N.boxAt(m, "ControlPanel", u, v + 0.405, 0.81, 0.78, 0.03, 0.11, 0, P.Black, TRIM)
	N.tube(m, "CycleKnob", u + 0.28, v + 0.42, 0.81, u + 0.28, v + 0.45, 0.81, 0.045, P.Stainless, TRIM)
	N.boxAt(m, "Readout", u - 0.17, v + 0.43, 0.81, 0.27, 0.02, 0.035, 0, P.Glow, TRIM)
end

local function laundry(parent: Instance)
	local r = R.H02
	local v = r.v0 + 0.65
	appliance(parent, r.u0 + 0.93, v, "Washer")
	appliance(parent, r.u0 + 1.86, v, "Dryer")
	local u = r.u0 + 3.14
	F.cabinet(parent, u, v, 0, 1.4, 0.8, 0.81, P.Stainless)
	Bath.basin(parent, u, v, 0.81, 0)
	F.cabinet(parent, r.u1 - 0.93, v, 0, 1.42, 0.8, 2.27, P.Oak).Name = "DryingCupboard"
	F.desk(parent, r.u0 + 4, r.v1 - 1, 180, 4.2, 1.1, 0.92, P.Stone).Name = "FoldingTable"
	for i, label in { "PoolTowels", "Laundry" } do
		local x = r.u0 + 3.86 + i * 0.84
		N.boxAt(parent, label, x, v, 0.36, 0.7, 0.67, 0.72, 0, if i == 1 then P.OatmealLinen else P.CharcoalWool)
		N.boxAt(parent, "Lid", x, v, 0.75, 0.73, 0.7, 0.06, 0, P.Fin)
	end
	u = r.u1 - 0.58
	N.tube(parent, "DryingRail", u, v + 1.5, 1.79, u, v + 4.6, 1.79, 0.033, P.Stainless)
	for _, y in { v + 1.5, v + 4.6 } do
		N.tube(parent, "Bracket", u, y, 1.79, r.u1 - HALF, y, 1.79, 0.03, P.Fin)
	end
	taskLight(parent, u - 3, v + 1.6, r.ceiling)
	taskLight(parent, u - 3, v + 5.25, r.ceiling)
end

local function housekeeping(parent: Instance)
	local r = R.H03
	local u = (r.u0 + r.u1) / 2
	F.cabinet(parent, u - 1, r.v1 - 0.48, 180, 5.7, 0.68, 2.31, P.Oak).Name = "Linen"
	F.cabinet(parent, u + 2.98, r.v1 - 0.48, 180, 2, 0.68, 0.91, P.Stone).Name = "Sorting"
	F.cabinet(parent, u + 2.98, r.v0 + 0.48, 0, 2, 0.68, 0.74, P.Stainless)
	Bath.basin(parent, u + 2.98, r.v0 + 0.48, 0.74, 0)
	F.cabinet(parent, u + 0.72, r.v0 + 0.48, 0, 2.1, 0.68, 2.31, P.Fin).Name = "Utility"
	local v = r.v0 + 0.23
	N.boxAt(parent, "ToolRail", u - 2.32, v, 1.46, 2.45, 0.19, 0.12, 0, P.Grate)
	for i = 1, 4 do
		local x = u - 3.7 + i * 0.56
		N.cylinder(parent, "Handle", x, v + 0.11, 0.15, 1.62, 0.025, P.Stainless, TRIM)
		N.boxAt(parent, "Brush", x, v + 0.11, 0.1, 0.41, 0.2, 0.1, 0, P.CharcoalWool)
	end
end

local function stores(parent: Instance)
	local r = R.H04
	local u = (r.u0 + r.u1) / 2
	F.shelf(parent, u, r.v1 - 0.53, 180, 6.8, 0.72, 2.4, P.Oak).Name = "BulkStorage"
	for i = 1, 6 do
		local x = u + (i - 3.5) * 1.05
		local v = r.v0 + 0.56
		N.boxAt(parent, "SortingBin", x, v, 0.41, 0.86, 0.76, 0.82, 0, P.Stainless)
		N.boxAt(parent, "SealedLid", x, v, 0.88, 0.91, 0.82, 0.12, 0, P.Fin)
		N.boxAt(parent, "PullBar", x, v + 0.43, 0.88, 0.32, 0.04, 0.043, 0, P.Brass, TRIM)
	end
end

local function maintenance(parent: Instance)
	local r = R.H05
	local u = r.u0 + 2.56
	local v = r.v0 + 0.7
	F.desk(parent, u, v, 0, 4.15, 0.95, 0.95, P.Oak).Name = "Workbench"
	F.cabinet(parent, r.u1 - 1.52, v, 0, 2.1, 0.84, 2.16, P.Grate).Name = "ToolSafe"
	F.shelf(parent, u, r.v1 - 0.57, 180, 4.15, 0.7, 2.28, P.Fin).Name = "Parts"
	N.boxAt(parent, "ToolBoard", u, v - 0.51, 1.55, 4.15, 0.08, 1.08, 0, P.Grate)
	for i = 1, 8 do
		local x = u + (i - 4.5) * 0.4
		N.cylinder(parent, "Driver", x, v - 0.43, 1.4, 1.67, 0.032, P.Stainless, TRIM)
		N.cylinder(parent, "Grip", x, v - 0.43, 1.67, 1.85, 0.058, P.Oak, TRIM)
	end
	local cart = N.model(parent, "PartsCart")
	local x, y = r.u1 - 1.5, r.v1 - 0.76
	for _, s in BOTH do
		for _, t in BOTH do
			N.tube(
				cart,
				"Caster",
				x + s * 0.56,
				y + t * 0.31,
				0.09,
				x + s * 0.56,
				y + t * 0.31 + 0.06,
				0.09,
				0.09,
				P.Grate
			)
			N.cylinder(cart, "Post", x + s * 0.56, y + t * 0.31, 0.18, 0.93, 0.028, P.Stainless)
		end
	end
	for _, z in { 0.18, 0.55, 0.93 } do
		N.boxAt(cart, "Shelf", x, y, z, 1.25, 0.8, 0.046, 0, P.Fin)
	end
	taskLight(parent, u, v + 0.47, r.ceiling)
end

local function rack(parent: Instance, x: number, y: number)
	local m = N.model(parent, "Communications")
	N.boxAt(m, "Cabinet", x, y, 1.05, 0.81, 0.74, 2.1, 0, P.Grate)
	for i = 1, 10 do
		local h = 0.1 + i * 0.18
		N.boxAt(m, "PatchPanel", x, y + 0.385, h, 0.72, 0.03, 0.155, 0, P.Black)
		N.boxAt(m, "Ports", x - 0.09, y + 0.415, h, 0.42, 0.03, 0.068, 0, P.Fin, TRIM)
		N.boxAt(m, "Indicator", x + 0.28, y + 0.415, h, 0.046, 0.03, 0.046, 0, P.Glow, TRIM)
	end
end

local function av(parent: Instance)
	local r = R.H06
	local count, pitch = 4, 0.98
	local x, y = r.u0 + 0.1 + pitch, r.v0 + 0.58
	local span = (count - 1) * pitch
	for i = 0, count - 1 do
		rack(parent, x + i * pitch, y)
	end
	local width = span + 0.78
	local middle = x + span / 2
	N.boxAt(parent, "Glazing", middle, y + 0.46, 1.05, width, 0.035, 1.94, 0, P.SmokedBronze, TRIM)
	for _, s in BOTH do
		N.boxAt(parent, "Cheek", middle + s * (width + LINE) / 2, y + 0.425, 1.05, LINE, 0.11, 2.1, 0, P.Fin)
	end
	F.desk(parent, r.u1 - 1.76, r.v0 + 0.52, 0, 2.15, 0.7, 0.94, P.Oak)
	taskLight(parent, r.u0 + 3, r.v0 + 1.5, r.ceiling)
end

local function electrical(parent: Instance)
	local r = R.H06B
	for _, s in BOTH do
		local u = if s < 0 then r.u0 + 0.67 else r.u1 - 0.67
		F.cabinet(parent, u, (r.v1 + r.v0) / 2, -90 * s, 3.05, 0.79, 2.34, P.Stainless).Name = "Switchgear"
		for _, v in { r.v0 + 1.3, r.v1 - 1.3 } do
			N.boxAt(parent, "Isolator", u - s * 0.42, v, 1.45, 0.05, 0.31, 0.46, 0, P.Grate, TRIM)
			N.boxAt(parent, "Switch", u - s * 0.47, v, 1.45, 0.05, 0.12, 0.27, 0, P.Brass, TRIM)
		end
	end
	taskLight(parent, (r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2, r.ceiling)
end

local function airHandler(parent: Instance, u: number, v: number)
	local m = N.model(parent, "AirHandler")
	N.boxAt(m, "Pad", u, v, 0.1, 3.45, 1.45, 0.2, 0, P.Concrete)
	N.boxAt(m, "Plenum", u, v, 1.05, 3.3, 1.35, 1.7, 0, P.Stainless)
	for _, s in BOTH do
		local x = u + s * 0.8
		N.boxAt(m, "Intake", x, v + 0.7, 1.05, 1.43, 0.05, 1.41, 0, P.Grate)
		for i = 1, 9 do
			N.boxAt(m, "Louvre", x, v + 0.75, 0.35 + i * 0.14, 1.32, 0.05, 0.055, 0, P.Fin)
		end
		N.boxAt(m, "Spigot", x, v, 2.12, 0.76, 0.76, 0.44, 0, P.Fin)
	end
	N.boxAt(m, "Duct", u, v, 2.52, 3.04, 0.88, 0.36, 0, P.Stainless)
end

local function plant(parent: Instance)
	local r = R.H07
	local v = r.v0 + 1.21
	local u = r.u0 + 1.39
	airHandler(parent, u + 1.14, v)
	airHandler(parent, r.u1 - 3, v)
	local x = r.u0 + 5.27
	for i = 1, 3 do
		local a = x + (i - 1) * 1.72
		N.cylinder(parent, "Filter", a, v, 0, 1.74, 0.64, P.Stainless)
		for _, h in { 0.23, 1.47 } do
			N.cylinder(parent, "Band", a, v, h, h + 0.064, 0.67, P.Fin, TRIM)
		end
		N.cylinder(parent, "Collar", a, v, 1.74, 1.84, 0.31, P.Grate)
		N.cylinder(parent, "Feed", a, v, 1.84, 2.38, 0.076, P.Stainless)
		N.tube(parent, "Valve", a, v, 2, a, v + 0.34, 2, 0.048, P.Brass, TRIM)
	end
	N.tube(parent, "Manifold", x - 0.34, v, 2.38, x + 3.78, v, 2.38, 0.098, P.Stainless)
	N.boxAt(parent, "FloorDrain", x + 1.72, v + 1.11, LINE / 2, 5.2, 0.19, LINE, 0, P.Grate, TRIM)
	F.cabinet(parent, r.u1 - 0.65, r.v1 - 3.5, 90, 4.6, 0.82, 2.26, P.Fin).Name = "Controls"
	F.cabinet(parent, x + 4.95, r.v1 - 3.17, 90, 3.6, 0.82, 1.88, P.Stainless).Name = "Treatment"
	for _, a in { u + 1.14, x + 1.72, r.u1 - 3 } do
		taskLight(parent, a, v + 1.62, r.ceiling)
	end
	taskLight(parent, r.u1 - 3, r.v1 - 2, r.ceiling)
	taskLight(parent, x + 1.2, r.v1 - 2, r.ceiling)
end

-- Inlay only along the edges. No fittings project into the support route
-- or the dry connection from the gallery to the south escape approach.
local function gallery(parent: Instance)
	local r = R.H08
	local west, east = R.W01.u1, r.u0
	local south, north = R.H07.v1, R.W04.v0
	local offset = 0.55
	for _, u in { west + offset, east - offset } do
		N.boxAt(parent, "DryPath", u, (south + north) / 2, LINE / 2, LINE, north - south, LINE, 0, P.Brass, TRIM)
	end
	for _, v in { r.v0 + offset, r.v1 - offset } do
		N.boxAt(parent, "GalleryInlay", (r.u0 + r.u1) / 2, v, LINE / 2, r.u1 - r.u0, LINE, LINE, 0, P.Brass, TRIM)
	end
	for i = 1, 10 do
		taskLight(parent, r.u0 + (i - 0.5) * (r.u1 - r.u0) / 10, (r.v0 + r.v1) / 2, r.ceiling)
	end
end

local function escape(parent: Instance, r: Rooms.Room)
	local u, v = (r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2
	local north = r.id == R.H09.id
	local title = if north
		then "북측 피난 연결 예비 공간\nNORTH ESCAPE RESERVE"
		else "남측 피난 연결 예비 공간\nSOUTH ESCAPE RESERVE"
	if north then
		plaque(parent, r.u1 - HALF, v, 1.55, 90, 3.2, title)
	else
		plaque(parent, u, r.v0 + HALF, 1.55, 0, 3.2, title)
	end
	local w, d = (r.u1 - r.u0) / 2 - 1, (r.v1 - r.v0) / 2 - 1
	for _, s in BOTH do
		N.boxAt(parent, "ReserveEdge", u + s * w, v, LINE / 2, LINE, 2 * d, LINE, 0, P.Fin, TRIM)
		N.boxAt(parent, "ReserveEnd", u, v + s * (d + LINE / 2), LINE / 2, 2 * w + LINE, LINE, LINE, 0, P.Fin, TRIM)
		taskLight(parent, u, v + s * 2, r.ceiling)
	end
end

type Fitout = (Instance) -> ()
-- Lighting follows the furnished bays, keeping the pool surface free from
-- overhead sources. Wet cubicles receive their own compact diffusers.
local function wellnessLighting(parent: Instance, r: Rooms.Room)
	local function lens(u: number, v: number)
		taskLight(parent, u, v, r.ceiling)
	end
	if r == R.W01 then
		for i = 1, 4 do
			local u = L.Pool.u0 + (i - 0.5) * (L.Pool.u1 - L.Pool.u0) / 4
			lens(u, L.Pool.v1 + 1.4)
			lens(u, L.Pool.v0 - 0.6)
		end
	elseif r == R.W02 then
		for _, v in { -7, -13, -19 } do
			lens(r.u0 + 4, v)
			lens(r.u1 - 4, v)
		end
	elseif r == R.W03 then
		lens(r.u0 + 2.4, r.v0 + 6)
		lens(r.u0 + 5.1, r.v0 + 1.2)
		lens(r.u0 + 9, r.v0 + 6)
	elseif r == R.W04 then
		for _, fraction in { 0.25, 0.75 } do
			lens(r.u0 + fraction * (r.u1 - r.u0), (r.v0 + r.v1) / 2)
		end
		lens(R.W03.u0 + 6, R.W03.v0 + 6)
	elseif r == R.W06 then
		lens(r.u0 + 2.4, r.v1 - 1)
		lens(r.u1 - 2.4, r.v1 - 1)
	end
end

local function build(parent: Instance)
	local function room(r: Rooms.Room, fit: Fitout)
		local m, flush = Kit.chunk("Fitout")
		fit(m)
		flush(Kit.folder(parent, r.id))
	end
	local spaces: { [string]: Fitout } = Wellness
	for id, fit in spaces do
		local r = R[id]
		room(r, function(m)
			fit(m)
			wellnessLighting(m, r)
		end)
	end
	room(R.H01, receiving)
	room(R.H02, laundry)
	local paired: { [string]: Fitout } = { H03 = housekeeping, H04 = stores }
	for id, fit in paired do
		local r = R[id]
		room(r, function(m)
			fit(m)
			for _, fraction in { 0.25, 0.75 } do
				taskLight(m, (r.u0 + r.u1) / 2, r.v0 + fraction * (r.v1 - r.v0), r.ceiling)
			end
		end)
	end
	room(R.H05, maintenance)
	room(R.H06, av)
	room(R.H06B, electrical)
	room(R.H07, plant)
	room(R.H08, gallery)
	for _, r in { R.H09, R.H10 } do
		room(r, function(m)
			escape(m, r)
		end)
	end
end
return table.freeze({ build = build })
