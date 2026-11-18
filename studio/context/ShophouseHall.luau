--!strict
-- Dalbit's G lobby hall and the own tower's podium (Shophouse.build calls ShophouseHall.hall): the podium's glass,
-- fins, piers and slab edge (one Persistent model in the folder), the G lift lobby (Build.Core and Circulation), and the
-- hall's floor, runner, walls with pilasters and panelling, coffered ceiling with its coves, services and glow panels,
-- glass front with its leaves, desk, wordmarks, benches, entrance canopy and concourse (ShophouseConcourse).
--
-- Contract:
--   ShophouseHall.hall(parentAt, folder)   the hall into the block model at the core (parentAt(x, y)), the podium into
--                                          folder
-- ModuleScript at ServerStorage.DalbitContext.ShophouseHall. Mirror of studio/context/ShophouseHall.luau in the project
-- folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Core = require(BuildRoot.Build.Core) :: BuildRoot.Core
local Walls = require(BuildRoot.Build.Walls) :: BuildRoot.Walls
local Surfaces = require(BuildRoot.Build.Surfaces) :: BuildRoot.Surfaces
local Circulation = require(BuildRoot.Build.Circulation) :: BuildRoot.Circulation
local Fitout = require(BuildRoot.Build.Fitout) :: BuildRoot.Fitout
local Props = require(BuildRoot.Build.Props) :: BuildRoot.Props
local Context = require("./Context")
local DP = require("./DistrictPlan")
local ShophouseState = require("./ShophouseState")
local Parts = require("./ShophouseParts")
local CP = require("./ContextPlan")
local Names = require("./DistrictNames")
local ShophouseConcourse = require("./ShophouseConcourse")

local Plan = Kit.Plan
local P = Kit.Palette
local D = Kit.Detail
local F = Kit.Finish
local CF = Context.Finish
local B = DP.DETAIL_BUILDINGS
local X = DP.DETAIL_POLISH -- 5g's polish values (district_plan.py's step 5g SHOPS block)
local G = DP.GROUND_Z -- the street's world height; every z below is above the street
local GT = D.GLASS_T
local MD = D.MULLION_D
local MW = D.MULLION
local FT = D.FINISH_T
local DT = D.DIFFUSER_T
local ALL_DAY = Kit.Atmosphere.DayNight.allDay -- the lit faces' and lights' OnAt: lit at every hour (Kit.dayNight)
local state = ShophouseState.state
local add = Parts.add
local box = Parts.box
local frame = Parts.frame
local fbox = Parts.fbox

type Rect = Parts.Rect
-- the G hall's runner field: the dark stone's slate in the Charcoal walls' colour (no new colour, as District's road),
-- a mid-dark stone that reads as stone under the hall's warm light
-- (typed as Surfaces.tileField's finish: a material and a colour, with optional transparency and reflectance)
local RUNNER: { [number]: Enum.Material | Color3, Transparency: number?, Reflectance: number? } =
	{ Kit.Palette.BlackStone[1], Kit.Palette.Charcoal[2] }

local ShophouseHall = {}

-- ---------------------------------------------------------------- Dalbit's G lobby hall and the podium
-- The own tower's podium (Persistent, as the tower above it): the tower's two storeys round the G hall in the
-- tower's own language (Context.segment's): the dark glass mass inside the glass line less the hall and the core,
-- bronze fins every FIN_STEP on every face (Context's fin positions, so they run on into the Base segment above)
-- except in front of the hall, the corner piers, and the slab edge at the hall's top where the Base segment starts.
-- Unlike the skyline it is in reach, so it collides.
local function podium(folder: Instance): Model
	local m, flush = Kit.chunk(Names.Hall.Podium)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local L, gi = Plan.PLATE, Plan.GLASS_IN
	local hr = DP.PLAZAS.lobby_hall
	local zt = DP.PLAZAS.lobby_h
	local e = CP.DETAIL.floor.edge
	local pw = gi * 2
	local piers: { Rect } = {}
	for _, x in { 0, L - pw } do
		for _, y in { 0, L - pw } do
			table.insert(piers, { x, y, x + pw, y + pw })
		end
	end
	for _, r in Surfaces.minus({ gi, gi, L - gi, L - gi }, { hr, Plan.CORE, table.unpack(piers) }) do
		box(m, "Glass", r[1], r[2], 0, r[3], r[4], zt - e, CF.TowerGlass, true)
	end
	-- the fins stop on the glass line (the tower's run on into its glass, where the podium's glass meets them)
	local n = math.floor(L / Plan.FIN_STEP + 1 / 2)
	local fw, fd = D.FIN_T / 2, math.min(Plan.FIN_DEPTH, gi)
	for i = 1, n - 1 do
		-- a fin beside a corner pier stops on the pier's face (the part inside it is the pier's)
		local a = i * L / n
		local a0, a1 = math.max(a - fw, pw), math.min(a + fw, L - pw)
		if a < hr[1] or a > hr[3] then
			box(m, "Fin", a0, 0, 0, a1, fd, zt, P.Fin, true)
		end
		box(m, "Fin", a0, L - fd, 0, a1, L, zt, P.Fin, true)
		box(m, "Fin", 0, a0, 0, fd, a1, zt, P.Fin, true)
		box(m, "Fin", L - fd, a0, 0, L, a1, zt, P.Fin, true)
	end
	for _, q in piers do
		box(m, "Pier", q[1], q[2], 0, q[3], q[4], zt, P.Concrete, true)
	end
	local so = CP.OWN.slab_out
	box(m, "SlabEdge", -so, -so, zt - e, L + so, L + so, zt + e, CF.SlabEdge, true)
	flush(folder)
	return m
end

-- I2 and I3 on a side wall of the G hall: its face at x = xw, the room toward s (+1 east, -1 west), over y0..y1 (a bay
-- between pilasters): a dark-stone skirting, a dark backing and walnut slats PANELLING_PITCH apart with a brass line in
-- each gap up to zl (the hall's brass line caps them), and an oak crown under the ceiling zc. Wall cladding: locked.
local SLAT_D = D.PANELLING_D / 2 -- a slat's depth and the backing's (as Build/Architecture's)
local function panelling(m: Instance, xw: number, s: number, y0: number, y1: number, zf: number, zl: number, zc: number)
	local function across(o0: number, o1: number): (number, number)
		return math.min(xw + s * o0, xw + s * o1), math.max(xw + s * o0, xw + s * o1)
	end
	local zs = zf + D.SKIRTING_H
	local a, b = across(0, D.SKIRTING_D)
	box(m, "Skirting", a, y0, zf, b, y1, zs, F.Skirting, true)
	a, b = across(0, SLAT_D)
	box(m, "PanelBacking", a, y0, zs, b, y1, zl, F.PanelBack, true)
	local n = math.max(1, math.floor((y1 - y0) / D.PANELLING_PITCH + 1 / 2))
	local pitch = (y1 - y0) / n
	local sa, sb = across(SLAT_D, D.PANELLING_D)
	local ra, rb = across(SLAT_D, SLAT_D + SLAT_D / 2)
	for k = 1, n do
		local y = y0 + (k - 1 / 2) * pitch
		box(m, "PanelSlat", sa, y - D.PANELLING_SLAT / 2, zs, sb, y + D.PANELLING_SLAT / 2, zl, F.PanelSlat, true)
		if k < n then
			local yr = y + pitch / 2
			box(
				m,
				"PanelReveal",
				ra,
				yr - D.PANELLING_REVEAL / 2,
				zs,
				rb,
				yr + D.PANELLING_REVEAL / 2,
				zl,
				F.ArchTrim,
				true
			)
		end
	end
	a, b = across(0, D.CROWN_D)
	box(m, "Crown", a, y0, zc - D.CROWN_H, b, y1, zc, F.Crown, true)
end

-- A coffer of the G hall over a0..a1, b0..b1 under the ceiling zc: an unlit cove (Fitout.cove, its strip glowing all
-- day) along its north face and, but for the front row (south: the glass), its south face, and X.hall.services
-- ceiling services (I6, HWA's kinds and finishes) on its middle line under the glow panel.
local HALL_SERVICE = { trim = F.HwaTrim, body = P.Hood, grille = P.Grate }
local function coffer(m: Instance, a0: number, b0: number, a1: number, b1: number, zc: number, south: boolean)
	local edges = { { b1, -1 } }
	if south then
		table.insert(edges, { b0, 1 })
	end
	for _, e in edges do
		-- the ledge and lip are fixed to the ceiling (locked); the strip glows (not)
		local cm = Instance.new("Model")
		cm.Name = "Cove"
		local _, glow = Fitout.cove(cm, "x", a0, a1, e[1], e[2], G + zc, CF.SlabEdge, { light = false })
		Kit.dayNight(glow, ALL_DAY)
		for _, p in cm:GetChildren() do
			if p ~= glow then
				add(p, true)
			end
		end
		cm.Parent = m
	end
	for _, x in Props.spread(a0, a1, X.hall.services) do
		state.services += 1
		local kinds = X.shop.services
		Fitout.ceilingService(m, kinds[(state.services - 1) % #kinds + 1], x, (b0 + b1) / 2, G + zc - DT, HALL_SERVICE)
	end
end

-- Dalbit's G lobby hall (Q7) in the podium: a double-height stone hall from the glass front on the tower's glass
-- line to the core, with the G lift lobby (Build.Core, as the 150 and 151 lobbies, so the lift doors match), a
-- dark-stone floor border and axis runner with brass lines, stone side walls with dark-stone pilasters and a brass
-- line at the lift lobby's ceiling height, a coffered ceiling with glow panels (six lit), a glazed front with one
-- clear door opening (glass leaves slid open) and transoms at the door head and the canopy, the concierge desk with the
-- wordmark (as the main floor's host desk), the core's wordmark, two stone benches, two trees in planters, and the
-- entrance canopy over the plaza.
function ShophouseHall.hall(parentAt: (number, number) -> Instance, folder: Instance)
	local H = B.hall
	local hr = DP.PLAZAS.lobby_hall
	local x0, y0, x1, y1 = hr[1], hr[2], hr[3], hr[4]
	local zt = DP.PLAZAS.lobby_h
	local zc = zt - CP.DETAIL.floor.edge -- the ceiling: the podium slab's underside
	local doors = DP.PLAZAS.lobby_doors
	local ax = (doors[1] + doors[2]) / 2
	local parent = parentAt((Plan.CORE[1] + Plan.CORE[3]) / 2, (Plan.CORE[2] + Plan.CORE[4]) / 2)
	podium(folder)
	-- the G lift lobby: the core's walls up to the hall's ceiling, its lift lobby, the closed service and fire doors
	-- on the north face (as the lower floor's)
	local zF = G + FT
	local sv, fi = Plan.SVC_DOOR_LOWER, Plan.FIRE_DOOR_LOWER
	-- whole board bands from the floor (as the 150 and 151 cores', so the door heads fall on band lines), the last
	-- cut at the podium slab
	local zBands = zF + D.BAND * math.floor((G + zc - zF) / D.BAND + 1 / 2)
	local coreG = Core.floor(parent, Names.Hall.CoreG, zF, G, G + zc, Walls.bands(zF, zBands, G, G + zc), {
		south = { Plan.CORE_DOOR },
		service = { face = "north", sv[1], sv[2] },
		fire = { face = "north", fi[1], fi[2] },
	}, B.seed, Kit.Lifts.STREET)
	-- the lift lobby's fittings as 150's (Circulation.lobby: the architraves, benches, the console with its flowers,
	-- the planters, the directory and the floor plate), without its call panels and indicators (the lifts' landing
	-- has them at G)
	local fittings = Instance.new("Model")
	fittings.Name = "LobbyFittings"
	Circulation.lobby(fittings, "lower", { zF = zF, plate = X.lift.plate })
	fittings.Parent = coreG
	local m, flush = Kit.chunk(Names.Hall.Hall)
	local f = frame(hr, "S")
	local w = H.wall
	-- floor
	for _, p in Kit.trimRect(m, "FloorBorder", hr, G, G + FT, H.border, P.BlackStone) do
		add(p, true)
	end
	local ix0, iy0, ix1, iy1 = x0 + H.border, y0 + H.border, x1 - H.border, y1 - H.border
	local rx0, rx1 = ax - H.runner / 2, ax + H.runner / 2
	local X5 = X.hall
	-- the door mat in a brass ring across the doors' opening inside the border (the house's entrance mat)
	local mat = { doors[1], iy0, doors[2], iy0 + X5.mat }
	for _, p in Kit.trimRect(m, "MatLine", mat, G, G + FT + D.INLAY_STEP, D.INLAY_LINE, F.ArchTrim) do
		add(p, true)
	end
	local l = D.INLAY_LINE
	box(m, "Mat", mat[1] + l, mat[2] + l, 0, mat[3] - l, mat[4] - l, FT + D.INLAY_STEP, F.Mat)
	-- stone slabs with joints (X5.tile), the channels and the mat cut out; the runner from the mat to the core: a field
	-- of mid-dark slate paving inlaid in a dark-stone border as wide as the hall's, between brass edges
	local holes = { { rx0, iy0, rx1, iy1 }, mat }
	for _, ch in X5.channels do
		table.insert(holes, ch)
	end
	Surfaces.tileField(m, "HallFloor", { ix0, iy0, ix1, iy1 }, G + FT, P.Stone, B.seed, "rows", holes, false, X5.tile)
	Surfaces.tileField(
		m,
		"Runner",
		{ rx0 + MW + H.border, mat[4], rx1 - MW - H.border, iy1 },
		G + FT,
		RUNNER,
		B.seed,
		"rows",
		{},
		false
	)
	box(m, "RunnerBorder", rx0 + MW, mat[4], 0, rx0 + MW + H.border, iy1, FT, P.BlackStone, true)
	box(m, "RunnerBorder", rx1 - MW - H.border, mat[4], 0, rx1 - MW, iy1, FT, P.BlackStone, true)
	box(m, "RunnerBrass", rx0, mat[4], 0, rx0 + MW, iy1, FT, P.Brass, true)
	box(m, "RunnerBrass", rx1 - MW, mat[4], 0, rx1, iy1, FT, P.Brass, true)
	-- walls: the side walls behind the glass front's mullions, the north wall either side of the core
	local yf = y0 + GT / 2 + MD / 2
	box(m, "Wall", x0, yf, FT, x0 + w, y1, zc, P.Stone, true)
	box(m, "Wall", x1 - w, yf, FT, x1, y1, zc, P.Stone, true)
	box(m, "Wall", x0 + w, y1 - w, FT, Plan.CORE[1], y1, zc, P.Stone, true)
	box(m, "Wall", Plan.CORE[3], y1 - w, FT, x1 - w, y1, zc, P.Stone, true)
	-- pilasters every `pitch` from the north wall, and the brass line between them
	local zl = FT + Plan.LOBBY_H
	for _, side in { { x0 + w, 1 }, { x1 - w, -1 } } do
		local xw, s = side[1], side[2]
		local xa, xb = math.min(xw, xw + s * w), math.max(xw, xw + s * w)
		local xla, xlb = math.min(xw, xw + s * MW), math.max(xw, xw + s * MW)
		local prev = y1 - w
		local yp = y1 - w - H.pitch
		local bays = {}
		while yp - H.pilaster / 2 > yf + H.pitch / 2 do
			box(m, "Pilaster", xa, yp - H.pilaster / 2, FT, xb, yp + H.pilaster / 2, zc, P.BlackStone, true)
			box(m, "WallBrass", xla, yp + H.pilaster / 2, zl, xlb, prev, zl + MW, P.Brass, true)
			table.insert(bays, { yp + H.pilaster / 2, prev })
			prev = yp - H.pilaster / 2
			yp -= H.pitch
		end
		box(m, "WallBrass", xla, yf, zl, xlb, prev, zl + MW, P.Brass, true)
		table.insert(bays, { yf, prev })
		-- I2 and I3 in each bay: walnut slats on a dark backing with a brass line in each gap, from the skirting up
		-- to the brass line, and an oak crown under the ceiling
		for _, bay in bays do
			panelling(m, xw, s, bay[1], bay[2], FT, zl, zc)
		end
	end
	-- coffered ceiling: beams across and along, a glow panel in each coffer, lights in the lit ones
	local nx, ny = H.coffers[1], H.coffers[2]
	local cx0, cx1, cy0, cy1 = x0 + w, x1 - w, yf, y1 - w
	local zbm = zc - H.beam_d
	local hb = H.beam / 2
	local function cx(i: number): number
		return cx0 + (cx1 - cx0) * i / nx
	end
	local function cy(j: number): number
		return cy0 + (cy1 - cy0) * j / ny
	end
	for i = 1, nx - 1 do
		box(m, "Beam", cx(i) - hb, cy0, zbm, cx(i) + hb, cy1, zc, CF.SlabEdge, true)
	end
	local lit: { [string]: { [number]: boolean } } = {}
	for _, li in { { H.lit[1], nx, "x" }, { H.lit[2], ny, "y" } } do
		lit[li[3]] = {}
		for k = 0, li[1] - 1 do
			lit[li[3]][math.round(1 + (li[2] - 1) * k / (li[1] - 1))] = true
		end
	end
	for j = 1, ny do
		for i = 1, nx do
			local a0 = i == 1 and cx0 or cx(i - 1) + hb
			local a1 = i == nx and cx1 or cx(i) - hb
			if j < ny then
				box(m, "Beam", a0, cy(j) - hb, zbm, a1, cy(j) + hb, zc, CF.SlabEdge, true)
			end
			local b0 = j == 1 and cy0 or cy(j - 1) + hb
			local b1 = j == ny and cy1 or cy(j) - hb
			coffer(m, a0, b0, a1, b1, zc, j > 1)
			local glow = box(
				m,
				"CeilingGlow",
				a0 + H.beam,
				b0 + H.beam,
				zc - DT,
				a1 - H.beam,
				b1 - H.beam,
				zc,
				P.Glow,
				false,
				{ CastShadow = false }
			)
			if lit.x[i] and lit.y[j] then
				Kit.light(glow, "Soffit")
			end
			Kit.dayNight(glow, ALL_DAY)
		end
	end
	-- the glass front on the glass line: mullions at bay edges either side of the door opening, its jambs at the
	-- opening's edges and no post inside it; transoms at the door head and at the canopy; panes between; the opening's
	-- leaves stacked open behind the glass at both its ends
	local zd, zk = FT + Plan.DOOR_H, DP.PLAZAS.canopy_z
	local m0, m1 = GT / 2 - MD / 2, GT / 2 + MD / 2
	local W = x1 - x0
	local da0, da1 = doors[1] - x0, doors[2] - x0
	local centres: { number } = {}
	local function run(s0: number, s1: number)
		local k = math.max(1, math.floor((s1 - s0) / H.front_bay + 1 / 2))
		for i = 0, k do
			table.insert(centres, s0 + (s1 - s0) * i / k)
		end
	end
	run(MW / 2, da0 - MW / 2)
	run(da1 + MW / 2, W - MW / 2)
	for _, c in centres do
		fbox(f, m, "Mullion", c - MW / 2, m0, FT, c + MW / 2, m1, zc, P.Fin, true)
	end
	local rows = { { FT, zd - MW / 2 }, { zd + MW / 2, zk - MW / 2 }, { zk + MW / 2, zc } }
	for k = 1, #centres - 1 do
		local c0, c1 = centres[k], centres[k + 1]
		local door = c0 >= da0 - MW and c1 <= da1 + MW
		for r, row in rows do
			if not (door and r == 1) then
				fbox(f, m, "HallGlass", c0, 0, row[1], c1, GT, row[2], P.Glass, true)
			end
		end
		for _, z in { zd, zk } do
			fbox(f, m, "Transom", c0 + MW / 2, m0, z - MW / 2, c1 - MW / 2, m1, z + MW / 2, P.Fin, true)
		end
		if door then
			-- H.leaves leaves stacked open behind the glass beyond each jamb; together they close the opening
			local lw = (c1 - c0) / (2 * H.leaves)
			for _, e in { { c0, -1 }, { c1, 1 } } do
				local edge, out = e[1], e[2]
				for t = 0, H.leaves - 1 do
					local dl = m1 + t * D.LEAF_T
					fbox(
						f,
						m,
						"DoorLeaf",
						edge + out * MW / 2,
						dl,
						FT,
						edge + out * (MW / 2 + lw),
						dl + D.LEAF_T,
						zd - MW / 2,
						P.Glass
					)
				end
			end
		end
	end
	-- the concierge desk east of the axis, its front toward the doors, and the wordmarks
	local cz = Plan.CORE[2]
	local desk = { ax + H.desk_off, cz - H.desk_set - H.desk[2], ax + H.desk_off + H.desk[1], cz - H.desk_set }
	Fitout.block(
		m,
		"Desk",
		desk,
		G + FT,
		G + FT + Plan.COUNTER_Z,
		P.BlackStone,
		{ kick = { S = true, W = true, E = true, N = true }, brass = "S" }
	)
	Fitout.wordmark(m, "Wordmark", (desk[1] + desk[3]) / 2, desk[2], G + FT + D.WORDMARK_DESK_Z, -1)
	local wm = Plan.WORDMARK
	Fitout.wordmark(m, "Wordmark", (wm[1] + wm[3]) / 2, cz, G + FT + D.WORDMARK_CORE_Z, -1)
	-- stone benches facing each other across the hall, before the pilasters
	local ym, bl, bd = (y0 + y1) / 2, H.bench[1] / 2, H.bench[2]
	Fitout.bench(m, { x0 + w * 2, ym - bl, x0 + w * 2 + bd, ym + bl }, G + FT, G + FT + Plan.SEAT_Z, -90, P.BlackStone)
	Fitout.bench(m, { x1 - w * 2 - bd, ym - bl, x1 - w * 2, ym + bl }, G + FT, G + FT + Plan.SEAT_Z, 90, P.BlackStone)
	-- the concourse: the trees in planters, the water channels, the lounges, the coffee counter, the newsstand, the
	-- desk's props, the hanji moon on the core
	ShophouseConcourse.concourse(parent, m, desk, zc, zbm)
	-- the entrance canopy over the plaza: a slab with a brass edge on its three free sides, two glow strips with
	-- lights under it, and two bronze rods hanging it from the podium's face at the hall's top
	local c = DP.PLAZAS.canopy
	local zk1 = DP.PLAZAS.canopy_z
	local zk0 = zk1 - H.canopy_t
	box(m, "Canopy", c[1], c[2], zk0, c[3], c[4], zk1, CF.SlabEdge, true)
	box(m, "CanopyBrass", c[1] - MW, c[2] - MW, zk0, c[3] + MW, c[2], zk1, P.Brass, true)
	box(m, "CanopyBrass", c[1] - MW, c[2], zk0, c[1], c[4], zk1, P.Brass, true)
	box(m, "CanopyBrass", c[3], c[2], zk0, c[3] + MW, c[4], zk1, P.Brass, true)
	for k = 1, H.strips do
		local yc = c[2] + (c[4] - c[2]) * k / (H.strips + 1)
		local strip = box(
			m,
			"CanopyGlow",
			c[1] + H.border,
			yc - D.GLOW_W / 2,
			zk0 - DT,
			c[3] - H.border,
			yc + D.GLOW_W / 2,
			zk0,
			P.Glow,
			false,
			{ CastShadow = false }
		)
		Kit.light(strip, "Soffit")
		Kit.dayNight(strip, ALL_DAY)
	end
	for _, xr in { c[1] + H.border, c[3] - H.border } do
		add(Kit.tube(m, "CanopyRod", xr, c[2] + H.border, G + zk1, xr, -CP.OWN.slab_out, G + zc, H.rod, P.Fin), true)
	end
	flush(parent)
end

return table.freeze(ShophouseHall)
