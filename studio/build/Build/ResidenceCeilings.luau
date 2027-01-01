--!strict
-- Edit-only removable ceiling fittings. The shell and frame retain the
-- locked deckheads. Thin jointed panels leave existing surface fixtures
-- proud, with deeper beams, baffles and coffers in the clear bays.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Rooms = require("./ResidenceRooms")
local Shell = require("./ResidenceShellPlan")
local Plan = require("./ResidenceCeilingsPlan")
local Social = require("./ResidenceSocialPlan")
local Private = require("./ResidencePrivatePlan")
local Kit, P, L, R = N.Kit, N.P, N.Plan, Rooms.byId
local LINE = Kit.Detail.BRASS_LINE_D * N.MetresPerStud
local GAP = Kit.Detail.PANELLING_REVEAL * N.MetresPerStud
local EDGE = Kit.Detail.BRASS_LINE * N.MetresPerStud
local BOTH = table.freeze({ -1, 1 })
local LIGHT = table.freeze({ cove = "Cove", wash = "RaftDown", work = "ShopDown", task = "Trough", hall = "Soffit" })
local TRIM = table.freeze({ decor = true })
local NAME = table.freeze({
	beam = "Crossbeam",
	fin = "Fin",
	trim = "Fillet",
	edge = "Coping",
	lens = "Lens",
	frame = "Tray",
	lining = "Lining",
})
type Room = Rooms.Room
type Finish = N.Finish
type Bay = { u: number, v: number, yaw: number, top: number, parent: Instance }

local function bay(m: Instance, u: number, v: number, yaw: number, top: number): Bay
	return { parent = m, u = u, v = v, yaw = yaw, top = top }
end

-- Dimensions and drops are measured from the bay's backing plane.
local function board(
	b: Bay,
	name: string,
	x: number,
	y: number,
	w: number,
	d: number,
	start: number,
	stop: number,
	finish: Finish
): BasePart
	local u, v = F.offset(b.u, b.v, b.yaw, x, y)
	return N.boxAt(b.parent, name, u, v, b.top - (start + stop) / 2, w, d, stop - start, b.yaw, finish, TRIM)
end

local function rim(b: Bay, width: number, depth: number, rail: number, start: number, stop: number, finish: Finish)
	for _, side in BOTH do
		board(b, NAME.edge, 0, side * (depth - rail) / 2, width, rail, start, stop, finish)
		board(b, NAME.edge, side * (width - rail) / 2, 0, rail, depth - 2 * rail, start, stop, finish)
	end
end

-- SurfaceLight sits on the exposed underside of the inset opal strip.
local function strip(b: Bay, x: number, y: number, width: number, start: number, preset: string)
	local drop = start + EDGE
	board(b, NAME.frame, x, y, width, EDGE * 3, start, drop, P.Fin)
	local lens = board(b, NAME.lens, x, y, width - 2 * LINE, EDGE * 2, drop, drop + LINE, P.Glow)
	Kit.light(lens, preset)
end

local OAK, LINEN, CREAM, DARK = P.Oak, P.OatmealLinen, P.Ceramic, P.CharcoalWool
local LININGS: { [string]: Finish } = table.freeze({
	P01 = OAK,
	P02 = LINEN,
	P03 = LINEN,
	P04 = CREAM,
	P05 = LINEN,
	P08 = OAK,
	P09 = OAK,
	P10 = CREAM,
	P11 = P.Walnut,
	P12 = OAK,
	P13 = CREAM,
	P14 = DARK,
	P15 = CREAM,
	Q01 = LINEN,
	Q02 = CREAM,
	Q03 = OAK,
	Q04 = OAK,
	Q05 = LINEN,
	A06 = LINEN,
	A07 = CREAM,
	A07B = P.Walnut,
	S01 = CREAM,
	S02 = LINEN,
	S03 = P.Walnut,
	S04 = DARK,
	S05 = CREAM,
	S06 = CREAM,
	S07 = OAK,
	W01 = CREAM,
	W02 = LINEN,
	W03 = CREAM,
	W06 = OAK,
	H01 = CREAM,
	H02 = CREAM,
	H03 = CREAM,
	H04 = CREAM,
	H05 = CREAM,
	H06 = DARK,
	H06B = P.Stainless,
	H07 = P.Stainless,
	H08 = OAK,
	H09 = CREAM,
	H10 = CREAM,
})

local function living(m: Instance, r: Room)
	-- Leave a full bay for the suspended rail and stop short of the
	-- curtains. The last two beams clear the return of the enclosed pantry.
	local centre = Private.living.tableV
	local stop = r.u1 - 1.25
	for i = -2, 3 do
		local start = r.u0 + (if i >= 2 then 4.45 else 0.35)
		local v = centre + (i + 0.5) * 1.9
		local b = bay(m, (start + stop) / 2, v, 0, r.ceiling - LINE)
		local width = stop - start
		board(b, NAME.beam, 0, 0, width, 0.28, 0, 0.24, OAK)
		board(b, NAME.trim, 0, 0, width, EDGE, 0.24, 0.24 + LINE, P.Walnut)
		if i == -2 or i == 1 then
			for _, side in BOTH do
				strip(b, side * width / 4, 0, width / 4, 0.24 + LINE, LIGHT.wash)
			end
		end
	end
end

local function salon(m: Instance, r: Room)
	local setting = Social.salon
	local b = bay(m, setting.u, setting.v, 0, r.ceiling - LINE)
	local w, d = 12.6, 13.2
	local fascia, drop, shelf = 0.34, 0.26, 0.3
	rim(b, w, d, fascia, 0, drop, P.Walnut)
	rim(b, w - EDGE, d - EDGE, LINE, drop, drop + LINE, P.Brass)
	local innerW, innerD = w - 2 * fascia, d - 2 * fascia
	rim(b, innerW, innerD, shelf, drop - LINE, drop, CREAM)
	-- The inward shelf masks the source from below while the uplight
	-- has a clear path to the cream lining.
	for _, side in BOTH do
		local y = side * (innerD - shelf) / 2
		local light = board(b, NAME.lens, 0, y, innerW - 2 * shelf, EDGE, drop - 2 * LINE, drop - LINE, P.Glow)
		Kit.light(light, LIGHT.cove)
	end
	rim(b, innerW - 4 * shelf, innerD - 4 * shelf, EDGE, 0, LINE, P.Walnut)
end

local function lantern(b: Bay, x: number)
	local m = N.model(b.parent, "SilkLantern")
	local u, v = F.offset(b.u, b.v, b.yaw, x, 0)
	local low, height, radius = 2.26, 0.68, 0.48
	local high = low + height
	N.cylinder(m, "Rose", u, v, b.top - EDGE, b.top, EDGE * 2, P.Fin, TRIM)
	N.cylinder(m, "Cord", u, v, high, b.top - EDGE, GAP, P.Brass, TRIM)
	N.cylinder(m, "Drum", u, v, low + LINE, high - LINE, radius, P.Fabric, TRIM)
	for _, h in { low, high - LINE } do
		N.cylinder(m, "Hoop", u, v, h, h + LINE, radius + GAP, P.Walnut, TRIM)
	end
	for i = 1, 8 do
		local angle = 2 * math.pi * i / 8
		local a, c = u + math.cos(angle) * radius, v + math.sin(angle) * radius
		N.cylinder(m, "BambooRib", a, c, low + LINE, high - LINE, GAP, P.Brass, TRIM)
	end
	local lens = N.cylinder(m, NAME.lens, u, v, low - GAP, low, radius - LINE, P.Glow, TRIM)
	Kit.light(lens, LIGHT.task, Enum.NormalId.Left)
end

local function dining(m: Instance, r: Room)
	local c = Plan.coffer
	local t = c.table
	local b = bay(m, t.u, t.v, t.yaw, r.ceiling - LINE)
	local w, d, rail = c.width, c.depth, c.rail
	rim(b, w, d, rail, 0, rail, P.Walnut)
	rim(b, w - EDGE, d - EDGE, LINE, rail, rail + LINE, P.Brass)
	-- Leave the illuminated end bays open. Half-depth transoms
	-- separate the two central fabric coffers on the table's axis.
	for i = -1, 1 do
		local x = i * t.length / 2
		board(b, NAME.beam, x, 0, rail, d - 2 * rail, 0, rail, P.Walnut)
	end
	for _, side in BOTH do
		lantern(b, side * t.length / 4)
		for _, hand in BOTH do
			board(b, NAME.trim, side * t.length / 4, hand * d / 4, t.length / 2 - rail, EDGE, 0, rail / 2, OAK)
		end
	end
end

local function primary(m: Instance, r: Room)
	local bed = Private.bed
	local u, v = F.offset(bed.u, bed.v, bed.yaw, 0, -bed.raftD)
	local b = bay(m, u, v, bed.yaw, r.ceiling - bed.raftDrop)
	local w, d, rail = bed.raftWidth, bed.raftLength, 2 * EDGE
	rim(b, w, d, rail, 0, rail, P.Walnut)
	rim(b, w - EDGE, d - EDGE, LINE, rail, rail + LINE, P.Brass)
	local depth = (d - 2 * rail - bed.raftStripDepth - 2 * LINE) / 2
	for _, side in BOTH do
		local y = side * (d / 2 - rail - depth / 2)
		local pitch = (w - 2 * rail) / 7
		for i = -3, 3 do
			local fullness = (4 - math.abs(i)) * GAP
			board(b, "CanopyFold", i * pitch, y, pitch - GAP, depth, 0, LINE + fullness, P.Fabric)
		end
	end
end

local function guest(m: Instance, r: Room)
	local centre = Social.guest
	local b = bay(m, centre.u, centre.v, 0, r.ceiling - LINE)
	-- The guest wash runs parallel to the foot of the bed.
	local w, d = 3.6, 4.8
	rim(b, w, d, EDGE * 2, 0, EDGE * 2, OAK)
	rim(b, w, d, LINE, EDGE * 2, EDGE * 2 + LINE, P.Walnut)
	for i = -2, 2 do
		board(b, "SilkPleat", 0, i * 0.86, w - 4 * EDGE, 0.84, 0, EDGE, P.Fabric)
	end
end

local function studio(m: Instance, r: Room)
	local u = (r.u0 + r.u1) / 2
	local b = bay(m, u, Private.studio.deskV, 0, r.ceiling - LINE)
	for _, side in BOTH do
		local x = side * 2.38
		if r == R.P14 then
			for i = -6, 6 do
				local drop = EDGE * (if i % 2 == 0 then 2 else 3)
				board(b, "FeltBaffle", x, i * 0.93, 2.48, EDGE, 0, drop, if i % 3 == 0 then P.TealVelvet else DARK)
				board(b, NAME.trim, x, i * 0.93, 2.48, EDGE, drop, drop + GAP, OAK)
			end
		else
			local run = bay(m, u + x, b.v, 90, b.top)
			board(run, "DrawingRail", 0, 0, 11.8, 0.45, 0, EDGE, OAK)
			for _, endSign in BOTH do
				strip(run, endSign * 2.92, 0, 4.3, EDGE, LIGHT.work)
			end
		end
	end
end

local function bar(m: Instance, r: Room)
	local c = Social.bar
	local b = bay(m, c.u, c.v, 90, r.ceiling - LINE)
	for _, side in BOTH do
		for i = 1, 6 do
			local y = side * (0.34 + i * 0.25)
			board(b, NAME.fin, 0, y, c.length * 2, 0.14, 0, 0.16, OAK)
		end
		board(b, NAME.trim, 0, side * 0.34, c.length * 2, LINE, 0, EDGE, P.Brass)
	end
end

local function cinema(m: Instance, r: Room)
	local c = Social.cinema
	local b = bay(m, c.u, c.face, 0, r.ceiling - LINE)
	for i = 1, 8 do
		local y = -i
		board(b, "Absorber", 0, y, 6.1, 0.91, 0, EDGE, DARK)
		if i % 2 == 0 then
			for _, side in BOTH do
				board(b, NAME.trim, side * 2.75, y, LINE, 0.91, EDGE, EDGE + GAP, P.Glow)
			end
		end
	end
end

local function pool(m: Instance, r: Room)
	-- Dry lounge between the north row of task lights and the gym.
	-- Slats turn across the room with bronze end stops. Leave the
	-- water and the opposite pier free of hanging fittings.
	local inner = L.Pool.v1 + 1.8
	local outer = r.v1 - Rooms.wall
	local width, depth = r.u1 - r.u0 - 2 * Rooms.wall, outer - inner
	local b = bay(m, (r.u1 + r.u0) / 2, (inner + outer) / 2, 0, r.ceiling - LINE)
	local count = math.floor(width / 0.3)
	for i = 1, count do
		local x = width * ((i - 0.5) / count - 0.5)
		board(b, NAME.fin, x, 0, 0.18, depth - 2 * EDGE, 0, 0.15, OAK)
	end
	for _, side in BOTH do
		board(b, NAME.trim, 0, side * (depth - EDGE) / 2, width, EDGE, 0, 0.15, P.Fin)
	end
end

local function kitchen(m: Instance, r: Room)
	local u = (r.u0 + r.u1) / 2
	local b = bay(m, u, r.v1 - 0.96, 0, r.ceiling - LINE)
	local w = r.u1 - r.u0 - 1.2
	board(b, "TaskPelmet", 0, 0, w, 0.62, 0, EDGE, OAK)
	for _, side in BOTH do
		strip(b, side * w / 4, 0, w / 2 - 0.34, EDGE, LIGHT.work)
	end
end

local function library(m: Instance, r: Room)
	local b = bay(m, (r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2, 0, r.ceiling - LINE)
	local w, d = r.u1 - r.u0 - 1.1, r.v1 - r.v0 - 1.1
	rim(b, w, d, 0.42, 0, 0.14, OAK)
	rim(b, w, d, LINE, 0.14, 0.14 + LINE, P.Brass)
	for _, side in BOTH do
		strip(b, 0, side * (d - 0.42) / 2, w - 1.2, 0.14, LIGHT.wash)
	end
end

local FEATURES: { [string]: (Instance, Room) -> () } = table.freeze({
	P02 = living,
	P04 = kitchen,
	P05 = primary,
	P11 = library,
	P13 = studio,
	P14 = studio,
	P15 = kitchen,
	Q01 = guest,
	S01 = salon,
	S02 = dining,
	S03 = bar,
	S04 = cinema,
	S05 = kitchen,
	H02 = kitchen,
	W01 = pool,
})

local function gallery(parent: Instance)
	local m, flush = Kit.chunk("WindowGallery")
	for _, field in Plan.returns() do
		local w, d = field.u1 - field.u0, field.v1 - field.v0
		local long = math.max(w, d)
		local count = math.ceil(long / L.AxisWidth)
		local pitch = long / count
		local width = math.min(w, d) - Rooms.wall * 2
		local b =
			bay(m, (field.u0 + field.u1) / 2, (field.v0 + field.v1) / 2, if w > d then 0 else 90, Rooms.galleryCeiling)
		for i = 1, count do
			local x = (i - 0.5) * pitch - long / 2
			board(b, NAME.lining, x, 0, pitch - 2 * EDGE, width, 0, LINE, LINEN)
			for _, side in BOTH do
				board(b, NAME.trim, x, side * (width - EDGE) / 2, pitch - 2 * EDGE, EDGE, LINE, EDGE, OAK)
			end
			if i % 2 == 1 then
				strip(b, x, 0, pitch / 2, LINE, LIGHT.wash)
			end
		end
	end
	flush(parent)
end

-- Cross-shaped ceiling garden around the arrival core. The west and
-- east fields end on the core returns. The north and south arms are
-- narrower to leave the four tree lights and pier capitals exposed.
local COFFERS = "HallCoffers"
local function hall(parent: Instance)
	local m, flush = Kit.chunk(COFFERS)
	local function arm(u: number, v: number, yaw: number, w: number, d: number)
		local b = bay(m, u, v, yaw, L.Ceiling)
		local rail = L.HallWall / 2
		board(b, NAME.lining, 0, 0, w, d, 0, LINE, P.Walnut)
		rim(b, w, d, rail, LINE, rail, OAK)
		rim(b, w - EDGE, d - EDGE, LINE, rail, rail + LINE, P.Brass)
		local pitch = (w - 2 * rail) / 5
		for i = -2, 2 do
			local x = i * pitch
			board(b, "Hanji", x, 0, pitch - EDGE, d - 2 * rail - EDGE, LINE, EDGE, LINEN)
			if math.abs(i) == 1 then
				local a, c = F.offset(u, v, yaw, x, 0)
				strip(bay(m, a, c, yaw + 90, L.Ceiling - EDGE), 0, 0, d * 0.68, 0, LIGHT.hall)
			end
		end
	end
	local u, v = L.Hall[3][1] - L.HallWall, L.Hall[5][2] - L.HallWall
	local core = L.Core
	for _, side in BOTH do
		arm(side * (u + core.halfU) / 2, 0, 0, u - core.halfU - L.HallWall, 2 * core.halfV)
		arm(0, side * (v + core.halfV) / 2, 90, v - core.halfV - L.HallWall, 2 * L.AxisWidth)
	end
	flush(parent)
end

local function build(parent: Instance)
	local walls = Shell.make()
	for _, r in Rooms.list do
		if not r.subspace then
			local m, flush = Kit.chunk(r.id)
			local finish = assert(LININGS[r.id], `ResidenceCeilings: missing finish for {r.id}`)
			for _, panel in Plan.fields(r, walls, LINE) do
				N.box(m, NAME.lining, panel.u0, panel.v0, r.ceiling - LINE, panel.u1, panel.v1, r.ceiling, finish, TRIM)
			end
			local fit = FEATURES[r.id]
			if fit ~= nil then
				fit(m, r)
			end
			flush(parent)
		end
	end
	gallery(parent)
	hall(parent)
end

return table.freeze({ build = build, hall = hall, coffers = COFFERS })
