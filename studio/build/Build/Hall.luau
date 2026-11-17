--!strict
-- The hall, host side and lounge (phase 5c3; docs/detail-notes/5c3/extras.md): the waiting lounge in front of the
-- wordmark, the meat display fridge (G3) and host desk detail (G8), the coffee and tea bar (C9) with its reeded front,
-- kit, two-tap tower and brass-framed mirror (C2-C5), the living wall over it (G6), the lit wine wall (G7), the head
-- planters, the celadon vase plinths, the seokdeung and lotus in the channels (G5), the moon in its backlit hanji field
-- on the core's south face, and the hanji lantern wordmark (L5). Zones.Main.Hall builds Hall.build into its folder and
-- PropZones.Main.Hall builds Hall.props into the Props folder.
-- Linear members that turn a corner or meet (frames, brass lines, the hanji grid, the lantern's rails) build
-- through Kit.run from the run specs below. The layout functions are pure (no Roblox calls), and Hall.runs lists every
-- run for the offline joints test (studio/gates/tests/hall_joints_test.luau).
-- Every size comes from Kit.Detail, every finish from Kit.Finish or Kit.Palette, positions from Plan.
-- Mirror of studio/build/Build/Hall.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Fitout = require(script.Parent.Fitout)
local Props = require(script.Parent.Props)
local Moon = require(script.Parent.Moon)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Hall = {}

-- BuildNames (the Pivot attribute), required when first used, so the offline gates load this module with Kit alone
local function buildNames()
	return require(script.Parent.Parent.BuildNames)
end

local DECOR = { decor = true }
local PROP = { decor = true, CastShadow = false }
-- the plan normals out of the faces the wall runs lie on, and the plan directions a through member runs along
local OUT_W, OUT_E, OUT_S = { -1, 0, 0 }, { 1, 0, 0 }, { 0, -1, 0 }
local ALONG_X, ALONG_Y = { 1, 0, 0 }, { 0, 1, 0 }
-- C4: the two-tap tower's invented brands (item 23), one a tap, the Korean name over the English
local TAP_BRANDS = { "한빛\nHANBIT", "구름\nGURUM" }
-- L5's panels, top and foot: "달빛" one character over the other, then "MOON" over "LIGHT" (README section 15; brief
-- 19 item 14, the user: on two lines, this lantern only, so the English reads across the hall)
local LANTERN_TEXT = { "달\n빛", "MOON\nLIGHT" }
local TURN = 2 * math.pi -- a full turn, in radians

type Point = { number }
type Rect = { number }
type Finish = { [number]: Enum.Material | Color3, Transparency: number?, Reflectance: number? }
type Section = { across: number, z0: number?, z1: number?, depth: number?, normal: Point? }
type RunEnd = { abut: number, across: Point }
type RunOpts = { closed: boolean?, start: RunEnd?, finish: RunEnd?, decor: boolean? }
-- The part options Kit.finish reads.
type PartOpts = { decor: boolean?, CastShadow: boolean? }
-- A run spec (Kit.run's arguments).
type RunSpec = { name: string, finish: Finish, points: { Point }, section: Section, opts: RunOpts }
-- A label of Hall's signGui: its text, the top and height fractions of the face and the inset.
type Label = { text: string, top: number, height: number, inset: number? }

-- A run spec (Kit.run's arguments): its part name, finish, points, section and opts.
local function run(name: string, finish: Finish, points: { Point }, section: Section, opts: RunOpts?): RunSpec
	return { name = name, finish = finish, points = points, section = section, opts = opts or {} }
end

-- An open run's end on the near face of a through member `w` wide running along `across`.
local function abut(w: number, across: Point): RunEnd
	return { abut = w, across = across }
end

-- A closed run w wide and d deep round the rectangle a0..a1 (along plan `axis`) by z0..z1 in the upright plane
-- at c (across the axis), its outer edges on the rectangle; `normal` is the plane's normal out of the wall.
local function frameRun(
	name: string,
	finish: Finish,
	axis: string,
	a0: number,
	a1: number,
	c: number,
	z0: number,
	z1: number,
	w: number,
	d: number,
	normal: Point
): RunSpec
	local h = w / 2
	local function pt(a: number, z: number): Point
		return axis == "x" and { a, c, z } or { c, a, z }
	end
	return run(
		name,
		finish,
		{ pt(a0 + h, z0 + h), pt(a1 - h, z0 + h), pt(a1 - h, z1 - h), pt(a0 + h, z1 - h) },
		{ across = w, depth = d, normal = normal },
		{ closed = true }
	)
end

-- A closed plan run `across` wide round rect r (its outer edges on r) over the band z0..z1.
local function rectRun(name: string, finish: Finish, r: Rect, across: number, z0: number, z1: number): RunSpec
	local h = across / 2
	return run(
		name,
		finish,
		{ { r[1] + h, r[2] + h }, { r[3] - h, r[2] + h }, { r[3] - h, r[4] - h }, { r[1] + h, r[4] - h } },
		{ across = across, z0 = z0, z1 = z1 },
		{ closed = true }
	)
end

local function build(m: Instance, spec: RunSpec, extra: typeof(DECOR)?)
	local opts = spec.opts
	if extra then
		opts = table.clone(opts)
		opts.decor = extra.decor
	end
	return Kit.run(m, spec.name, spec.points, spec.section, spec.finish, opts)
end

-- ---------------------------------------------------------------- layout (pure)

-- The waiting lounge (WAIT_LOUNGE), split as the plan draws it: a sofa against the core face, the table in front of
-- it, an armchair at each end of the table facing across it, and a square rug {x, y, half side} under the sofa and
-- table.
function Hall.lounge()
	local w = Plan.WAIT_LOUNGE
	local sd, g, td = Plan.WAIT_SOFA_D, Plan.WAIT_GAP, Plan.WAIT_TABLE_D
	local t0, t1 = w[1] + sd + g, w[3] - sd - g
	return {
		sofa = { t0, w[4] - sd, t1, w[4] },
		table = { t0, w[2], t1, w[2] + td },
		chairs = {
			{ r = { w[1], w[2], w[1] + sd, w[2] + sd }, back = "W" },
			{ r = { w[3] - sd, w[2], w[3], w[2] + sd }, back = "E" },
		},
		rug = { (t0 + t1) / 2, (w[2] + w[4]) / 2, (w[4] - w[2]) / 2 },
	}
end

-- The host desk's top: its cell centres west to east, its middle line and its height.
function Hall.desk()
	local hd = Plan.HOST_DESK
	return Props.spread(hd[1], hd[3], D.DESK_CELLS), (hd[2] + hd[4]) / 2, Plan.Z_MAIN + Plan.COUNTER_Z
end

-- The coffee bar: its rect and top, the back panel's face (px) and top, the items' line x and its cells south to
-- north ({y0, y1, middle} each).
function Hall.coffee()
	local r = Plan.COFFEE_BAR
	local px = Plan.CORE[1] - D.COFFEE_PANEL_T
	local cells = {}
	local w = (r[4] - r[2]) / D.COFFEE_CELLS
	for i = 1, D.COFFEE_CELLS do
		local y0 = r[2] + (i - 1) * w
		table.insert(cells, { y0, y0 + w, y0 + w / 2 })
	end
	return {
		r = r,
		zTop = Plan.Z_MAIN + Plan.COUNTER_Z,
		px = px,
		x = (r[1] + px) / 2,
		cells = cells,
		panelTop = Plan.Z_MAIN + Plan.DOOR_H,
	}
end

-- C5: the mirror on the back panel: its brass frame and bevel (runs) and its glass {y0, y1, z0, z1}.
function Hall.mirror()
	local c = Hall.coffee()
	local i, fw = D.COFFEE_MIRROR_INSET, D.MIRROR_FRAME_W
	local a0, a1 = c.r[2] + i, c.r[4] - i
	local z0, z1 = c.zTop + D.COFFEE_MIRROR_SILL, c.panelTop - i
	local fd = D.MIRROR_T + D.FRAME_D -- the frame stands FRAME_D proud of the glass
	local bd = D.MIRROR_T + D.MIRROR_BEVEL_D
	return {
		frame = frameRun("MirrorFrame", P.Brass, "y", a0, a1, c.px - fd / 2, z0, z1, fw, fd, OUT_W),
		bevel = frameRun(
			"MirrorBevel",
			F.HallMirror,
			"y",
			a0 + fw,
			a1 - fw,
			c.px - bd / 2,
			z0 + fw,
			z1 - fw,
			D.MIRROR_BEVEL_W,
			bd,
			OUT_W
		),
		glass = { a0 + fw, a1 - fw, z0 + fw, z1 - fw },
		px = c.px,
	}
end

-- G6: the living wall on the core's west face: the trough (rect, foot, top), the planting field {y0, y1, z0, z1},
-- the frame (open at the trough) and the trough's brass line (runs).
function Hall.living()
	local x = Plan.CORE[1]
	local y0, y1 = Plan.COFFEE_BAR[2], Plan.KITCHEN[2] - Plan.HWA_PIECE_GAP
	local zt0 = Plan.Z_MAIN + Plan.DOOR_H
	local zt = zt0 + D.LIVING_TROUGH_H
	local z1 = Plan.Z_RAFT
	local trough = { x - D.LIVING_TROUGH_D, y0, x, y1 }
	local hd = D.BRASS_LINE_D / 2
	local fw, fd = D.LIVING_FRAME_W, D.LIVING_FRAME_D
	local h = fw / 2
	local xc = x - fd / 2
	return {
		x = x,
		trough = trough,
		zt0 = zt0,
		zt = zt,
		field = { y0 + fw, y1 - fw, zt, z1 - fw },
		brass = run(
			"TroughBrass",
			P.Brass,
			{ { x, y0 - hd }, { trough[1] - hd, y0 - hd }, { trough[1] - hd, y1 + hd }, { x, y1 + hd } },
			{ across = D.BRASS_LINE_D, z0 = zt - D.BRASS_LINE, z1 = zt }
		),
		frame = run(
			"LivingFrame",
			P.Fin,
			{ { xc, y0 + h, zt }, { xc, y0 + h, z1 - h }, { xc, y1 - h, z1 - h }, { xc, y1 - h, zt } },
			{ across = fw, depth = fd, normal = OUT_W }
		),
	}
end

-- G7: the wine wall: its rect, plinth top, cap's underside and top; its front frame and mullions (runs); the mullion
-- lines; the bays inside ({y0, y1} each); the inside's depth (x0, x1); the glass (x0, x1); a row's height.
function Hall.wine()
	local r = Plan.WINE_WALL
	local zp = Plan.Z_MAIN + D.WINE_PLINTH_H
	local zTop = Plan.Z_MAIN + D.WALL_DATUM
	local zc = zTop - D.WINE_CAP_H
	local fw, fd = D.WINE_FRAME_W, D.WINE_FRAME_D
	local h = fw / 2
	local xc = r[3] - fd / 2
	local runs = { frameRun("WineFrame", P.Fin, "y", r[2], r[4], xc, zp, zc, fw, fd, OUT_E) }
	local pitch = (r[4] - r[2]) / D.WINE_BAYS
	local lines = {}
	for k = 1, D.WINE_BAYS - 1 do
		local y = r[2] + k * pitch
		table.insert(lines, y)
		table.insert(
			runs,
			run(
				"WineMullion",
				P.Fin,
				{ { xc, y, zp + h }, { xc, y, zc - h } },
				{ across = fw, depth = fd, normal = OUT_E },
				{ start = abut(fw, ALONG_Y), finish = abut(fw, ALONG_Y) }
			)
		)
	end
	local e, u = D.WINE_END_T, D.WINE_UPRIGHT_T / 2
	local bays = {}
	for k = 1, D.WINE_BAYS do
		local b0 = k == 1 and r[2] + e or lines[k - 1] + u
		local b1 = k == D.WINE_BAYS and r[4] - e or lines[k] - u
		table.insert(bays, { b0, b1 })
	end
	local glass1 = r[3] - fd
	local glass0 = glass1 - D.GLASS_T
	return {
		r = r,
		zp = zp,
		zc = zc,
		zTop = zTop,
		runs = runs,
		lines = lines,
		bays = bays,
		inner = { r[1] + D.DIFFUSER_T, glass0 },
		glass = { glass0, glass1 },
		rowH = (zc - zp) / D.WINE_ROWS,
	}
end

-- The hanji field on the core's south face: its face, extents and the moon's square {x0, x1, z0, z1}; the oak grid
-- (runs): the frame round the field and the members between its cells, HANJI_COLS by HANJI_ROWS, the cells the moon
-- covers merged into its one bay; horizontals run through every crossing they cross, verticals stop on them; and
-- the glow sheets behind the hanji ({x0, x1, z0, z1} each), the moon's bay left dark behind the moon. zFloor (the
-- floor under it), zTop (the field's top) and zMoon (the moon's foot), world heights, default to the main floor's.
function Hall.hanji(zFloorIn: number?, zTop: number?, zMoon: number?)
	local zFloor = zFloorIn or Plan.Z_MAIN
	local face = Plan.CORE[2]
	local x0, x1 = Plan.CORE[1], Plan.CORE[3]
	local z0, z1 = zFloor + D.WALL_DATUM, zTop or zFloor + D.HANJI_Z1
	local C, R = D.HANJI_COLS, D.HANJI_ROWS
	local xs, zs = {}, {}
	for k = 0, C do
		xs[k] = x0 + k * (x1 - x0) / C
	end
	for k = 0, R do
		zs[k] = z0 + k * (z1 - z0) / R
	end
	local mx0, mx1 = D.MOON_X - D.MOON_D / 2, D.MOON_X + D.MOON_D / 2
	local mz0 = zMoon or zFloor + D.MOON_Z0
	local mz1 = mz0 + D.MOON_D
	local c0, c1, r0, r1 = C + 1, 0, R + 1, 0
	for c = 1, C do
		if xs[c - 1] >= mx0 and xs[c] <= mx1 then
			c0, c1 = math.min(c0, c), math.max(c1, c)
		end
	end
	for r = 1, R do
		if zs[r] > mz0 and zs[r - 1] < mz1 then
			r0, r1 = math.min(r0, r), math.max(r1, r)
		end
	end
	local function merged(c, r)
		return c >= c0 and c <= c1 and r >= r0 and r <= r1
	end
	-- vertical line i lies between columns i and i + 1 (vAt: beside row r), horizontal line j between rows j and
	-- j + 1 (hAt: over column c)
	local function vAt(i, r)
		return not (merged(i, r) and merged(i + 1, r))
	end
	local function hAt(j, c)
		return not (merged(c, j) and merged(c, j + 1))
	end
	local w, d = D.HANJI_W, D.HANJI_D
	local h = w / 2
	local yc = face - d / 2
	local section = { across = w, depth = d, normal = OUT_S }
	local runs = { frameRun("HanjiFrame", P.Oak, "x", x0, x1, yc, z0, z1, w, d, OUT_S) }
	for j = 1, R - 1 do
		local c = 1
		while c <= C do
			if hAt(j, c) then
				local s = c
				while c < C and hAt(j, c + 1) do
					c += 1
				end
				-- an end inside the field stops on a vertical that runs through it
				assert(s == 1 or (vAt(s - 1, j) and vAt(s - 1, j + 1)), "Hall.hanji: a rail ends on no stile")
				assert(c == C or (vAt(c, j) and vAt(c, j + 1)), "Hall.hanji: a rail ends on no stile")
				local a = s == 1 and xs[0] + h or xs[s - 1]
				local b = c == C and xs[C] - h or xs[c]
				table.insert(
					runs,
					run(
						"HanjiRail",
						P.Oak,
						{ { a, yc, zs[j] }, { b, yc, zs[j] } },
						section,
						{ start = abut(w, Kit.Joint.UP), finish = abut(w, Kit.Joint.UP) }
					)
				)
			end
			c += 1
		end
	end
	for i = 1, C - 1 do
		local r = 1
		while r <= R do
			if vAt(i, r) then
				local s = r
				while r < R and vAt(i, r + 1) and not (hAt(r, i) and hAt(r, i + 1)) do
					r += 1
				end
				assert(s == 1 or hAt(s - 1, i) or hAt(s - 1, i + 1), "Hall.hanji: a stile starts on no rail")
				assert(r == R or hAt(r, i) or hAt(r, i + 1), "Hall.hanji: a stile ends on no rail")
				local a = s == 1 and zs[0] + h or zs[s - 1]
				local b = r == R and zs[R] - h or zs[r]
				table.insert(
					runs,
					run(
						"HanjiStile",
						P.Oak,
						{ { xs[i], yc, a }, { xs[i], yc, b } },
						section,
						{ start = abut(w, ALONG_X), finish = abut(w, ALONG_X) }
					)
				)
			end
			r += 1
		end
	end
	local glows = {}
	local g0, g1 = x0 + w, x1 - w
	if r0 > 1 then
		table.insert(glows, { g0, g1, z0 + w, zs[r0 - 1] })
	end
	table.insert(glows, { g0, xs[c0 - 1], zs[r0 - 1], z1 - w })
	table.insert(glows, { xs[c1], g1, zs[r0 - 1], z1 - w })
	return { face = face, x0 = x0, x1 = x1, z0 = z0, z1 = z1, runs = runs, glows = glows, moon = { mx0, mx1, mz0, mz1 } }
end

-- L5: the lantern's centre, foot and top, its posts' offset from the centre, its rails (runs: three rings, each
-- side between two posts) and its posts ({x, y, z0, z1} each).
function Hall.lantern()
	local cx, cy = D.LANTERN_X, D.LANTERN_Y
	local p = D.LANTERN_POST
	local z0 = Plan.Z_MAIN + D.LANTERN_Z0
	local z1 = z0 + D.LANTERN_H
	local o = D.LANTERN_W / 2 - p / 2
	local runs = {}
	local ends = { start = abut(p, Kit.Joint.UP), finish = abut(p, Kit.Joint.UP) }
	-- each rail lies in its face's upright plane, so it stops on the posts' sides (the posts run up that plane)
	for _, zl in { z0 + p / 2, z0 + D.LANTERN_SPLIT, z1 - p / 2 } do
		for _, s in { -1, 1 } do
			table.insert(
				runs,
				run(
					"LanternRail",
					P.Oak,
					{ { cx - o, cy + s * o, zl }, { cx + o, cy + s * o, zl } },
					{ across = p, depth = p, normal = { 0, s, 0 } },
					ends
				)
			)
			table.insert(
				runs,
				run(
					"LanternRail",
					P.Oak,
					{ { cx + s * o, cy - o, zl }, { cx + s * o, cy + o, zl } },
					{ across = p, depth = p, normal = { s, 0, 0 } },
					ends
				)
			)
		end
	end
	local posts = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			table.insert(posts, { cx + sx * o, cy + sy * o, z0, z1 })
		end
	end
	return { cx = cx, cy = cy, z0 = z0, z1 = z1, o = o, runs = runs, posts = posts }
end

-- A head planter on rect r: its top and soil, its rim round the planting and its brass line (runs).
function Hall.planter(r: Rect)
	local zTop = Plan.Z_MAIN + D.HEAD_PLANTER_H
	local zSoil = zTop - D.PLANTER_GRASS_DROP
	local d = D.BRASS_LINE_D
	return {
		zTop = zTop,
		zSoil = zSoil,
		rim = rectRun("PlanterRim", P.Concrete, r, D.HEAD_RIM, zSoil, zTop),
		brass = rectRun(
			"PlanterBrass",
			P.Brass,
			{ r[1] - d, r[2] - d, r[3] + d, r[4] + d },
			d,
			zTop - D.BRASS_LINE,
			zTop
		),
	}
end

-- The meat fridge's inside (Fitout.vitrineLayout), for its trays.
function Hall.fridge()
	return Fitout.vitrineLayout(
		Plan.MEAT_FRIDGE,
		"N",
		Plan.Z_MAIN,
		Plan.Z_MAIN + D.MEAT_FRIDGE_H,
		{ shelves = D.MEAT_SHELVES }
	)
end

-- Every run the hall builds (the offline joints test plans and audits them).
function Hall.runs()
	local out = {}
	local function add(list)
		for _, s in list do
			table.insert(out, s)
		end
	end
	local m = Hall.mirror()
	local l = Hall.living()
	add({ m.frame, m.bevel, l.brass, l.frame })
	add(Hall.wine().runs)
	add(Hall.hanji().runs)
	add(Hall.lantern().runs)
	for _, r in Plan.HALL_PLANTERS do
		local q = Hall.planter(r)
		add({ q.rim, q.brass })
	end
	return out
end

-- The plain boxes that meet those runs (the lantern's posts), as the test reads them: {finish, centre {x, y, z},
-- size along plan x, y, z}.
function Hall.boxes()
	local out = {}
	local p = D.LANTERN_POST
	for _, q in Hall.lantern().posts do
		table.insert(out, { finish = P.Oak, centre = { q[1], q[2], (q[3] + q[4]) / 2 }, size = { p, p, q[4] - q[3] } })
	end
	return out
end

-- ---------------------------------------------------------------- fit-out

-- A text SurfaceGui on `face` of part with one label per {text, top, height, inset} (top and height fractions of the
-- face's height; inset, given, a fraction of its width kept clear at each side), in the house's sign type (as
-- Fitout.wordmark and the ECLIPSE plaque), scaled to fit.
local function signGui(part: Instance, face: Enum.NormalId, pps: number, color: Color3, labels: { Label })
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.LightInfluence = D.WORDMARK_LIGHT
	for _, l in labels do
		local inset = l.inset or 0
		local label = Instance.new("TextLabel")
		label.Position = UDim2.fromScale(inset, l.top)
		label.Size = UDim2.fromScale(1 - 2 * inset, l.height)
		label.BackgroundTransparency = P.Invisible.Transparency
		label.Text = l.text
		label.Font = D.SIGN_FONT
		label.TextScaled = true
		label.TextColor3 = color
		label.Parent = gui
	end
	gui.Parent = part
	return gui
end

-- K3: part leans about pivot on each client (Kit.Motion.SwayTag, BuildNames.Motion.Pivot; Build/Ambient).
local function sway(p: BasePart, pivot: CFrame)
	p:AddTag(Kit.Motion.SwayTag)
	p:SetAttribute(buildNames().Motion.Pivot, pivot)
end

-- The waiting lounge (item 8): the sofa and two armchairs (A13 rolled arms, A14 throws, A5 tufted backs) in the main
-- floor's oatmeal linen on oak, the A7 table on slim legs, and the rug.
local function waitingLounge(f: Instance)
	local zM = Plan.Z_MAIN
	local L = Hall.lounge()
	local m, flush = Kit.chunk("WaitingLounge")
	local seat = { frame = P.Oak, trim = P.Brass, seat = F.MainSeat, piping = F.Upholstery, throw = F.Upholstery }
	local zSeat, zBack = zM + Plan.SEAT_Z, zM + Plan.LOUNGE_SOFA_H
	local sofa = Instance.new("Model")
	sofa.Name = "Sofa"
	local len = L.sofa[3] - L.sofa[1] - 2 * D.SOFA_ARM_W
	Fitout.loungeChair(
		sofa,
		L.sofa,
		"N",
		zM,
		zSeat,
		zBack,
		seat,
		{ n = math.max(1, math.floor(len / Plan.SEAT_PITCH)), throw = true, tuft = true }
	)
	sofa.Parent = m
	for _, c in L.chairs do
		local chair = Instance.new("Model")
		chair.Name = "Armchair_" .. c.back
		Fitout.loungeChair(
			chair,
			c.r,
			c.back,
			zM,
			zSeat,
			zBack,
			seat,
			{ n = D.WAIT_ARMCHAIR_SEATS, throw = true, arms = { w = D.WAIT_ARM_W, z = zM + D.SOFA_ARM_H } }
		)
		chair.Parent = m
	end
	Fitout.loungeTable(m, L.table, zM, zM + Plan.LOUNGE_TABLE_H, P.Oak, {
		top = { field = P.Oak, border = P.Oak, inlay = P.Brass },
		legs = { frame = P.Oak, trim = P.Brass, joinery = P.Walnut },
	})
	local rug = Instance.new("Model")
	rug.Name = "Rug"
	Fitout.rug(rug, L.rug[3], zM, { field = F.MainSeat, band = F.Upholstery, line = F.RugLine })
	Fitout.place(rug, L.rug[1], L.rug[2], 0)
	rug.Parent = m
	flush(f)
end

-- G3: the meat display fridge beside the host desk, against the core: a stainless vitrine with its glow and shelves
-- (its trays of cuts are props).
local function meatFridge(f: Instance)
	local m, flush = Kit.chunk("MeatFridge")
	Fitout.vitrine(
		m,
		Plan.MEAT_FRIDGE,
		"N",
		Plan.Z_MAIN,
		Plan.Z_MAIN + D.MEAT_FRIDGE_H,
		{ frame = P.Stainless, back = P.Stainless, glass = P.Glass, shelf = P.Stainless, glow = P.Glow },
		"CaseGlow",
		{ shelves = D.MEAT_SHELVES }
	)
	flush(f)
end

-- C4: the two-tap tower standing on z at plan (x, y), its taps toward plan -x (the bar's front): a drip tray with a
-- grate, a column, a head across it, and per brand a spout and a black handle lettered in brass on both faces.
local function tapTower(m: Instance, x: number, y: number, z: number)
	local n = #TAP_BRANDS
	local pitch = D.TAP_BRAND_PITCH
	local w = (n + 1) * pitch
	local tr = D.TOWER_R
	local zt = Props.block(m, "DripTray", x - pitch / 2, y, z, 2 * tr + pitch, w, D.DRIP_T, 0, P.Stainless)
	Props.block(m, "DripGrate", x - pitch / 2, y, zt, pitch, w - 2 * D.SEAM_W, D.FOOT_H, 0, P.Grate)
	local zh = zt + D.TOWER_H
	Kit.cylinder(m, "TowerColumn", x, y, zt, zh, tr, P.Stainless, DECOR)
	local ys = Props.spread(y - w / 2 + pitch / 2, y + w / 2 - pitch / 2, n)
	Kit.tube(m, "TowerHead", x, ys[1] - tr, zh, x, ys[n] + tr, zh, tr, P.Stainless, DECOR)
	for k, ty in ys do
		Kit.tube(m, "TapSpout", x, ty, zh, x - pitch, ty, zh - tr, tr / 2, P.Stainless, PROP)
		local zb = zh + tr
		local bt, bw = D.TAP_BRAND_T / 2, D.TAP_BRAND_W / 2
		local handle = Kit.box(m, "TapHandle", x - bt, ty - bw, zb, x + bt, ty + bw, zb + D.TAP_BRAND_H, P.Hood, PROP)
		for _, face in { Fitout.SIDE_FACE.W, Fitout.SIDE_FACE.E } do
			signGui(handle, face, D.TAP_BRAND_PPS, P.Brass[2], { { text = TAP_BRANDS[k], top = 0, height = 1 } })
		end
	end
end

-- C9 with C2-C5: the reeded oak bar (cognac bumper, brass kick plate and line) against the core's west face; the oak
-- back panel behind it with the brass-framed bevelled mirror; the espresso machine and grinder; the bar mat with the
-- tap tower; the drop-in ice well and the glass washer; the wall speed rail behind the taps and the well. Built-in
-- bar counters stay unlocked (DECISIONS 5s-3).
local function coffeeBar(f: Instance)
	local zM = Plan.Z_MAIN
	local c = Hall.coffee()
	local s = D.SEAM_W
	local zt = c.zTop
	local m, flush = Kit.chunk("CoffeeBar")
	Fitout.barCounter(
		m,
		"CoffeeBar",
		c.r,
		"W",
		zM,
		zt,
		{ top = P.BlackStone, bumper = F.CoffeeBumper, body = P.Oak, kick = P.Brass },
		{ edge = "brass" }
	)
	Kit.box(m, "BackPanel", c.px, c.r[2], zt, Plan.CORE[1], c.r[4], c.panelTop, P.Oak)
	local mi = Hall.mirror()
	build(m, mi.frame)
	build(m, mi.bevel)
	local g = mi.glass
	Kit.box(m, "Mirror", mi.px - D.MIRROR_T, g[1], g[3], mi.px, g[2], g[4], F.HallMirror)
	flush(f)
	m, flush = Kit.chunk("Espresso")
	local e = c.cells[2]
	local y0 = e[3] - (D.ESPRESSO_W + D.GRINDER_W + 2 * s) / 2
	local y1 = y0 + D.ESPRESSO_W
	local fx = c.px - D.ESPRESSO_D
	Kit.box(m, "EspressoBody", fx, y0, zt, c.px, y1, zt + D.ESPRESSO_H, P.Stainless)
	Kit.box(m, "EspressoRail", fx, y0, zt + D.ESPRESSO_H, c.px, y1, zt + D.ESPRESSO_H + D.BRASS_LINE, P.Brass, DECOR)
	Kit.box(m, "EspressoTray", fx - D.ESPRESSO_TRAY, y0, zt, fx, y1, zt + D.DRIP_T, P.Grate, DECOR)
	local zg = zt + D.ESPRESSO_H / 2
	for _, gy in Props.spread(y0, y1, D.ESPRESSO_GROUPS) do
		Kit.tube(m, "GroupHead", fx, gy, zg, fx - D.GROUP_R, gy, zg, D.GROUP_R, P.Brass, DECOR)
		local zh = zg - D.GROUP_R
		Kit.tube(
			m,
			"Portafilter",
			fx - D.GROUP_R,
			gy,
			zh,
			fx - D.GROUP_R - D.PORTAFILTER_L,
			gy,
			zh,
			D.GROUP_R / 2,
			P.Hood,
			DECOR
		)
	end
	local gy0 = y1 + 2 * s
	Kit.box(m, "Grinder", c.px - D.GRINDER_W, gy0, zt, c.px, gy0 + D.GRINDER_W, zt + D.GRINDER_H, P.Hood)
	Kit.cylinder(
		m,
		"Hopper",
		c.px - D.GRINDER_W / 2,
		gy0 + D.GRINDER_W / 2,
		zt + D.GRINDER_H,
		zt + D.GRINDER_H + D.HOPPER_H,
		D.HOPPER_R,
		P.Bark,
		DECOR
	)
	flush(f)
	m, flush = Kit.chunk("TapTower")
	local t = c.cells[3]
	local mx1 = c.px - D.SPEED_RAIL_D - s
	Kit.box(m, "BarMat", c.r[1] + s, t[1] + s, zt, mx1, t[2] - s, zt + D.MAT_T, P.Hood, DECOR)
	for _, rx in Props.spread(c.r[1] + s, mx1, D.MAT_RIBS) do
		Kit.box(m, "MatRib", rx - s / 2, t[1] + s, zt + D.MAT_T, rx + s / 2, t[2] - s, zt + 2 * D.MAT_T, P.Hood, DECOR)
	end
	tapTower(m, (c.r[1] + mx1) / 2, t[3], zt + D.MAT_T)
	flush(f)
	m, flush = Kit.chunk("BarWash")
	local w = c.cells[4]
	local wx0 = c.r[1] + s
	Kit.box(m, "IceWell", wx0, w[1] + s, zt, mx1, w[1] + s + D.ICE_WELL_W, zt + D.WELL_D, P.Stainless)
	Kit.box(
		m,
		"Ice",
		wx0 + s,
		w[1] + 2 * s,
		zt + D.WELL_D,
		mx1 - s,
		w[1] + D.ICE_WELL_W,
		zt + D.WELL_D + D.FOOD_H,
		P.Crystal,
		DECOR
	)
	local q0, q1 = w[2] - s - D.GLASS_WASHER, w[2] - s
	local qx = mx1 - D.GLASS_WASHER
	Kit.box(m, "GlassWasher", qx, q0, zt, mx1, q1, zt + D.GLASS_WASHER, P.Stainless)
	Kit.box(m, "WasherDoor", qx - D.DOOR_T, q0 + s, zt + s, qx, q1 - s, zt + D.GLASS_WASHER - s, P.Grate, DECOR)
	local zh = zt + D.GLASS_WASHER - s - D.HANDLE_DROP
	Kit.box(
		m,
		"WasherHandle",
		qx - D.DOOR_T - D.HANDLE_D,
		q0 + D.HANDLE_INSET,
		zh - D.HANDLE_H,
		qx - D.DOOR_T,
		q1 - D.HANDLE_INSET,
		zh,
		P.Stainless,
		DECOR
	)
	local zr = zt + D.COFFEE_RAIL_Z
	local rx0 = c.px - D.SPEED_RAIL_D
	Kit.box(m, "SpeedRail", rx0, t[1], zr, c.px, w[2], zr + D.SPEED_RAIL_T, P.Stainless)
	Kit.box(
		m,
		"SpeedRailLip",
		rx0,
		t[1],
		zr + D.SPEED_RAIL_T,
		rx0 + D.SPEED_RAIL_T,
		w[2],
		zr + D.SPEED_RAIL_H / 2,
		P.Stainless,
		DECOR
	)
	flush(f)
end

-- G6: the living wall over the coffee bar: its board-formed trough with a brass line and its hidden washer, the dark
-- bronze frame (open at the trough) and a grid of planting clumps in plant tones, every LIVING_SWAY_EVERY-th
-- swaying about its root on the wall. A fitting with a light: unlocked.
local function livingWall(f: Instance)
	local L = Hall.living()
	local m, flush = Kit.chunk("LivingWall")
	local t = L.trough
	Kit.box(m, "Trough", t[1], t[2], L.zt0, t[3], t[4], L.zt, P.Concrete)
	build(m, L.brass, DECOR)
	local wash = Kit.box(m, "LivingWash", t[1], t[2], L.zt, t[3], t[4], L.zt + D.CARRIER_T, P.Invisible, DECOR)
	Kit.light(wash, "LivingWash")
	build(m, L.frame, DECOR)
	local fl = L.field
	local cell = D.LIVING_CELL
	local cols = math.floor((fl[2] - fl[1]) / cell)
	local rows = math.floor((fl[4] - fl[3]) / cell)
	local rng = Random.new(D.LIVING_SEED)
	local k = 0
	for _, cz in Props.spread(fl[3], fl[4], rows) do
		for _, cy in Props.spread(fl[1], fl[2], cols) do
			k += 1
			local sy = rng:NextNumber(D.LIVING_CLUMP[1], D.LIVING_CLUMP[2])
			local sz = rng:NextNumber(D.LIVING_CLUMP[1], D.LIVING_CLUMP[2])
			local sd = rng:NextNumber(D.LIVING_CLUMP_D[1], D.LIVING_CLUMP_D[2])
			local finish = F.LivingWall[rng:NextInteger(1, #F.LivingWall)]
			local p = Kit.boxAt(m, "Clump", L.x - sd / 2, cy, cz, sd, sy, sz, 0, finish, DECOR)
			if k % D.LIVING_SWAY_EVERY == 0 then
				sway(p, CFrame.new(Kit.world(L.x, cy, cz)))
			end
		end
	end
	flush(f)
end

-- G7: the lit glass cellar on the core's east face: a dark-stone plinth, bronze ends and cap, the back glow (its
-- CaseGlow lights toward the room), oak uprights and shelves in each bay, the glass front, and the bronze frame and
-- mullions over it (Kit.run). A fitting, as the back-bars (DECISIONS 5s-3): unlocked. The bottles are props.
local function wineWall(f: Instance)
	local W = Hall.wine()
	local r = W.r
	local m, flush = Kit.chunk("WineWall")
	Fitout.block(m, "WinePlinth", r, Plan.Z_MAIN, W.zp, P.BlackStone, { kick = { E = true } })
	Kit.box(m, "WineCap", r[1], r[2], W.zc, r[3], r[4], W.zTop, P.Fin)
	local e = D.WINE_END_T
	Kit.box(m, "WineEnd", r[1], r[2], W.zp, W.glass[2], r[2] + e, W.zc, P.Fin)
	Kit.box(m, "WineEnd", r[1], r[4] - e, W.zp, W.glass[2], r[4], W.zc, P.Fin)
	local g0, g1 = r[2] + e, r[4] - e
	local n = D.WINE_GLOWS
	for k = 1, n do
		local a0, a1 = g0 + (k - 1) * (g1 - g0) / n, g0 + k * (g1 - g0) / n
		local glow =
			Kit.box(m, "WineGlow", r[1], a0, W.zp, W.inner[1], a1, W.zc, P.Glow, { decor = true, CastShadow = false })
		Kit.light(glow, "CaseGlow", Fitout.SIDE_FACE.E)
	end
	local u = D.WINE_UPRIGHT_T / 2
	for _, y in W.lines do
		Kit.box(m, "WineUpright", W.inner[1], y - u, W.zp, W.inner[2], y + u, W.zc, P.Oak)
	end
	for _, b in W.bays do
		for j = 1, D.WINE_ROWS - 1 do
			local z = W.zp + j * W.rowH
			Kit.box(m, "WineShelf", W.inner[1], b[1], z - D.WALL_SHELF_T, W.inner[2], b[2], z, P.Oak)
		end
	end
	Kit.box(m, "WineGlass", W.glass[1], g0, W.zp, W.glass[2], g1, W.zc, P.Glass)
	for _, s in W.runs do
		build(m, s)
	end
	flush(f)
end

-- A fern rooted at plan (x, y, z): FERN_FRONDS fronds arching out FROND_PITCH from upright, round the compass from
-- `turn` degrees, swaying about the root (decor).
local function fern(m: Instance, x: number, y: number, z: number, turn: number)
	local root = CFrame.new(Kit.world(x, y, z))
	for k = 0, D.FERN_FRONDS - 1 do
		local yaw = turn + k * math.deg(TURN) / D.FERN_FRONDS
		local p = Kit.boxAt(m, "Frond", x, y, z, D.FROND_T, D.FROND_W, D.FROND_L, 0, P.Greens, PROP)
		-- a frond's length on its local Y, leaning out toward its yaw (its local X)
		p.Size = Vector3.new(D.FROND_T, D.FROND_L, D.FROND_W)
		p.CFrame = root * Kit.yaw(yaw) * CFrame.Angles(0, 0, -math.rad(D.FROND_PITCH)) * CFrame.new(0, D.FROND_L / 2, 0)
		sway(p, root)
	end
end

-- The head planters (HALL_PLANTERS): board-formed concrete in bands up to the soil, a rim round the planting and a
-- brass line round the top (Kit.run), low planting, a small tree in the middle (its canopy swaying, Fitout.tree's
-- spec.sway) and a fern near each end. Planters and trees stay unlocked (DECISIONS 5s-3).
local function planters(f: Instance)
	for i, r in Plan.HALL_PLANTERS do
		local m, flush = Kit.chunk("HeadPlanter_" .. i)
		local q = Hall.planter(r)
		for _, b in Kit.bands(Plan.Z_MAIN, q.zSoil) do
			Kit.box(
				m,
				"Planter",
				r[1],
				r[2],
				b[1],
				r[3],
				r[4],
				b[2],
				P.Concrete,
				{ color = Kit.tone(P.Concrete[2], b[3] * D.TONE) }
			)
		end
		build(m, q.rim)
		build(m, q.brass, DECOR)
		local k = D.HEAD_RIM
		local zg = q.zSoil + D.HEAD_GRASS_T
		Kit.box(m, "Planting", r[1] + k, r[2] + k, q.zSoil, r[3] - k, r[4] - k, zg, P.Lawn, DECOR)
		local cy = (r[2] + r[4]) / 2
		local tree = Instance.new("Model")
		tree.Name = "Tree"
		Fitout.tree(tree, (r[1] + r[3]) / 2, cy, zg, {
			height = D.HEAD_TREE_H,
			trunk = D.HEAD_TREE_TRUNK,
			stems = D.HEAD_TREE_STEMS,
			levels = D.HEAD_TREE_LEVELS,
			lean = D.HEAD_TREE_LEAN,
			kink = D.HEAD_TREE_KINK,
			branch = D.HEAD_TREE_BRANCH,
			branchLen = D.HEAD_TREE_BRANCH_LEN,
			taper = D.HEAD_TREE_TAPER,
			seed = D.HEAD_TREE_SEED + i,
			finish = P.Bark,
			collideBelow = Plan.Z_MAIN + Plan.AVATAR_H,
			foliage = { finish = P.Foliage, size = D.HEAD_TREE_FOLIAGE },
			sway = true,
		})
		tree.Parent = m
		fern(m, r[1] + D.FERN_INSET, cy, zg, 0)
		fern(m, r[3] - D.FERN_INSET, cy, zg, math.deg(TURN) / D.FERN_FRONDS / 2) -- its fronds between the first's
		flush(f)
	end
end

-- The vase plinths (VASE_PLINTHS): dark stone on a recessed kick, a brass line on the face toward the core door.
local function vasePlinths(f: Instance)
	for i, r in Plan.VASE_PLINTHS do
		local m, flush = Kit.chunk("VasePlinth_" .. i)
		Fitout.block(
			m,
			"VasePlinth",
			r,
			Plan.Z_MAIN,
			Plan.Z_MAIN + D.VASE_PLINTH_H[i],
			P.BlackStone,
			{ kick = { S = true, N = true, W = true, E = true }, brass = "N" }
		)
		flush(f)
	end
end

-- G5: a seokdeung standing in the channel on plan rect c from zBed (the basin's bed) under a floor at zM: base, shaft,
-- platform, a firebox of four corner posts round its glowing core (its Seokdeung light; both flicker,
-- Kit.Motion.FlickerTag), the eave, the roof's upper step and the finial. Players may stand on it, as on the cubes. Its
-- own chunk: not locked with the channel. Returns the glowing core.
local function seokdeung(m: Instance, c: Rect, zM: number, zBed: number)
	local cx, cy = (c[1] + c[3]) / 2, (c[2] + c[4]) / 2
	local s = F.Seokdeung
	local function square(name: string, side: number, z0: number, z1: number, finish: Finish, opts: PartOpts?)
		local h = side / 2
		return Kit.box(m, name, cx - h, cy - h, z0, cx + h, cy + h, z1, finish, opts)
	end
	square("SeokBase", c[3] - c[1], zBed, zM + D.SEOK_BASE_TOP, s)
	square("SeokShaft", D.SEOK_SHAFT, zM + D.SEOK_BASE_TOP, zM + D.SEOK_SHAFT_TOP, s)
	local zd = zM + D.SEOK_SHAFT_TOP + D.SEOK_DECK_T
	square("SeokDeck", D.SEOK_DECK, zM + D.SEOK_SHAFT_TOP, zd, s)
	local zf = zd + D.SEOK_BOX_H
	local o, h = D.SEOK_CORE / 2 + D.SEOK_POST / 2, D.SEOK_POST / 2
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			Kit.box(m, "SeokPost", cx + sx * o - h, cy + sy * o - h, zd, cx + sx * o + h, cy + sy * o + h, zf, s)
		end
	end
	local core = square("SeokFire", D.SEOK_CORE, zd, zf, P.Glow, { decor = true, CastShadow = false })
	core:AddTag(Kit.Motion.FlickerTag)
	Kit.light(core, "Seokdeung"):AddTag(Kit.Motion.FlickerTag)
	local ze = zf + D.SEOK_EAVE_T
	square("SeokEave", D.SEOK_EAVE, zf, ze, s)
	local zr = ze + D.SEOK_ROOF_T
	square("SeokRoof", D.SEOK_ROOF, ze, zr, s)
	square("SeokFinial", D.SEOK_FINIAL, zr, zr + D.SEOK_FINIAL_H, s)
	return core
end

local function seokdeungs(f: Instance)
	for i, c in Plan.CHANNEL_LANTERNS do
		local m, flush = Kit.chunk("Seokdeung_" .. i)
		seokdeung(m, c, Plan.Z_MAIN, Plan.Z_MAIN - Plan.CHANNEL_DROP - D.WATER_T)
		flush(f)
	end
end

-- A seokdeung (G5) into m centred on plan point c ({x, y}), its heights over the world height zFloor, its base `side`
-- square (default the main hall's lanterns' base, Plan.CHANNEL_LANTERNS) from zBed (default zFloor) up: for builds
-- off the main floor (the ground district's hall, plaza and streets). Returns m and the glowing core (the fire part,
-- with its Seokdeung light; both tagged Kit.Motion.FlickerTag).
local SEOK_SIDE = Plan.CHANNEL_LANTERNS[1][3] - Plan.CHANNEL_LANTERNS[1][1]
function Hall.seokdeung(m: Instance, c: Point, zFloor: number, side: number?, zBed: number?)
	local h = (side or SEOK_SIDE) / 2
	return m, seokdeung(m, { c[1] - h, c[2] - h, c[1] + h, c[2] + h }, zFloor, zBed or zFloor)
end

-- The hanji field and the moon on the core's south face. The field: glow sheets on the wall (their Panel lights toward
-- the hall; the moon's bay dark), the hanji at the grid's mid-depth and the oak grid (Kit.run); the grid and hanji are
-- wall cladding, locked (DECISIONS 5s-3), the lit sheets not. The moon (item 23, round and backlit, a README section 8
-- exception): Build/Moon's moon jar in its bezel on a dark mount off the grid, sized (MOON_R) so the bezel clears the
-- bay's oak members by MOON_CLEAR, its upper base carrying the Moon light toward the hall like the light shaft's; art
-- with a light, unlocked. zFloor, zTop, zMoon: Hall.hanji's (default the main floor's); exported for the G lobby hall.
-- `tag`, when given, is an attribute set true on each of the hanji panels, for a client that drives them (the main
-- floor's hall passes Kit.HallLights.Names.Panel; a lobby's call leaves them untagged).
function Hall.moonField(f: Instance, zFloor: number?, zTop: number?, zMoon: number?, tag: string?)
	local H = Hall.hanji(zFloor, zTop, zMoon)
	local face = H.face
	local m, flush = Kit.chunk("HanjiField")
	local grid = Instance.new("Model")
	grid.Name = "Grid"
	for _, s in H.runs do
		build(grid, s)
	end
	local w, d = D.HANJI_W, D.HANJI_D
	local yf = face - d / 2
	Kit.box(grid, "Hanji", H.x0 + w, yf - D.FABRIC_T / 2, H.z0 + w, H.x1 - w, yf + D.FABRIC_T / 2, H.z1 - w, F.Hanji)
	Kit.structural(grid)
	grid.Parent = m
	for _, g in H.glows do
		local glow = Kit.box(m, "HanjiGlow", g[1], face - D.DIFFUSER_T, g[3], g[2], face, g[4], P.Glow, DECOR)
		Kit.light(glow, "Panel", Fitout.SIDE_FACE.S)
		if tag ~= nil then
			glow:SetAttribute(tag, true)
		end
	end
	flush(f)
	m, flush = Kit.chunk("Moon")
	local R = D.MOON_R
	local x, zc = D.MOON_X, (H.moon[3] + H.moon[4]) / 2
	local yBack = face - d - D.MOON_GAP
	local yFront = yBack - D.MOON_T
	Kit.tube(m, "MoonMount", x, face - D.DIFFUSER_T, zc, x, yBack, zc, D.MOON_MOUNT_R, P.Hood, DECOR)
	-- the moon faces plan south; its upper base disc carries the Moon light, whose Right face is the front
	local base = Moon.build(m, { x, yBack, zc }, R, -1, yFront, Kit.Moon.Hall)
	Kit.light(base, "Moon", Enum.NormalId.Right)
	flush(f)
end

-- L5: the hanji lantern wordmark hung over the waiting lounge's front: four oak posts and three rings of rails
-- (Kit.run), the paper lit inside (its Lantern light), lettered "달빛" over "MOON" and "LIGHT" in ink on its south and north
-- faces, an oak lid and foot, and two fine cables to the soffit. Above head height: decor.
local function lantern(f: Instance)
	local L = Hall.lantern()
	local m, flush = Kit.chunk("HanjiLantern")
	local p = D.LANTERN_POST
	for _, q in L.posts do
		Kit.box(m, "LanternPost", q[1] - p / 2, q[2] - p / 2, q[3], q[1] + p / 2, q[2] + p / 2, q[4], P.Oak, DECOR)
	end
	for _, s in L.runs do
		build(m, s, DECOR)
	end
	local o, cx, cy = L.o, L.cx, L.cy
	local b0, b1 = L.z0 + p, L.z1 - p
	local paper = Kit.box(
		m,
		"LanternPaper",
		cx - o,
		cy - o,
		b0,
		cx + o,
		cy + o,
		b1,
		F.LanternPaper,
		{ decor = true, CastShadow = false }
	)
	Kit.light(paper, "Lantern")
	local hgt = b1 - b0
	local foot = (D.LANTERN_SPLIT - p / 2 - p) / hgt -- the foot panel, between the bottom and middle rails
	local top = (b1 - (L.z0 + D.LANTERN_SPLIT + p / 2)) / hgt -- the upper panel, over the middle rail
	-- the posts stand over the paper's last half post at each side: the lettering keeps a further half post clear
	local inset = p / (2 * o)
	for _, face in { Fitout.SIDE_FACE.S, Fitout.SIDE_FACE.N } do
		signGui(paper, face, D.LANTERN_PPS, P.BlackStone[2], {
			{ text = LANTERN_TEXT[1], top = 0, height = top, inset = inset },
			{ text = LANTERN_TEXT[2], top = 1 - foot, height = foot, inset = inset },
		})
	end
	local h = D.LANTERN_W / 2
	Kit.box(m, "LanternLid", cx - h, cy - h, L.z1, cx + h, cy + h, L.z1 + D.LANTERN_CAP_T, P.Oak, DECOR)
	Kit.box(m, "LanternFoot", cx - h, cy - h, L.z0 - D.LANTERN_CAP_T, cx + h, cy + h, L.z0, P.Oak, DECOR)
	for _, s in { -1, 1 } do
		Kit.tube(
			m,
			"LanternCable",
			cx + s * o,
			cy + s * o,
			L.z1 + D.LANTERN_CAP_T,
			cx + s * o,
			cy + s * o,
			Plan.Z_SOFFIT,
			D.LANTERN_CABLE_R,
			P.Stainless,
			PROP
		)
	end
	flush(f)
end

-- Everything above, into the Hall zone's folder.
function Hall.build(f: Instance)
	waitingLounge(f)
	meatFridge(f)
	coffeeBar(f)
	livingWall(f)
	wineWall(f)
	planters(f)
	vasePlinths(f)
	seokdeungs(f)
	Hall.moonField(f, nil, nil, nil, Kit.HallLights.Names.Panel)
	lantern(f)
end

-- ---------------------------------------------------------------- props

-- A celadon vase (Kit.Finish.Vase) standing on z at plan (x, y): VASE_PROFILE's discs, scaled. Returns its top.
local function vase(m: Instance, x: number, y: number, z: number, scale: number): number
	for _, q in D.VASE_PROFILE do
		z = Props.disc(m, "Vase", x, y, z, q[1] * scale, q[2] * scale, F.Vase)
	end
	return z
end

-- A cup on its saucer, standing on z at plan (x, y); returns the cup's top.
local function cup(m: Instance, x: number, y: number, z: number)
	local zs = Props.disc(m, "Saucer", x, y, z, D.SAUCER_R, D.SAUCER_T, P.Ceramic)
	return Props.disc(m, "Cup", x, y, zs, D.BAR_CUP_R, D.BAR_CUP_H, P.Ceramic)
end

-- G8: on the host desk, west to east: the reservation tablet on its brass stand, the pen pot, the stone bowl of
-- mints, the brass call bell and the walnut menu holder with oak-bound menus standing in it.
local function deskProps(f: Instance)
	local xs, y, z = Hall.desk()
	local m, flush = Kit.chunk("HostDeskTop")
	local st = D.HOST_TABLET_STAND
	local zf = Props.block(m, "TabletFoot", xs[1], y, z, st, st, D.MAT_T, 0, P.Brass)
	Props.block(m, "TabletStem", xs[1], y, zf, D.SEAM_W, D.SEAM_W, D.HOST_TABLET_STAND_H, 0, P.Brass)
	local tablet = Kit.boxAt(
		m,
		"Tablet",
		xs[1],
		y,
		zf + D.HOST_TABLET_STAND_H,
		D.HOST_TABLET_W,
		D.HOST_TABLET_D,
		D.HOST_TABLET_T,
		0,
		P.Water,
		PROP
	)
	tablet.CFrame *= CFrame.Angles(math.rad(D.HOST_TABLET_TILT), 0, 0) -- its screen tipped toward the hall
	local zp = Props.disc(m, "PenPot", xs[2], y, z, D.PENPOT_R, D.PENPOT_H, P.BlackStone)
	for k = 1, D.PENS do
		local a = TURN * k / D.PENS
		local dx, dy = math.cos(a) * D.PENPOT_R / 2, math.sin(a) * D.PENPOT_R / 2
		Kit.tube(
			m,
			"Pen",
			xs[2] + dx,
			y + dy,
			zp - D.PENPOT_H / 2,
			xs[2] + 2 * dx,
			y + 2 * dy,
			z + D.PEN_L,
			D.PEN_R,
			k % 2 == 0 and P.Brass or P.Hood,
			PROP
		)
	end
	local zb = Props.disc(m, "MintBowl", xs[3], y, z, D.MINT_BOWL_R, D.MINT_BOWL_H, P.BlackStone)
	for k = 1, D.MINTS do
		local a = TURN * k / D.MINTS
		Props.disc(
			m,
			"Mint",
			xs[3] + math.cos(a) * D.MINT_BOWL_R / 2,
			y + math.sin(a) * D.MINT_BOWL_R / 2,
			zb,
			D.MINT_R,
			D.MINT_H,
			P.Ceramic
		)
	end
	local zl = Props.disc(m, "BellBase", xs[4], y, z, D.BELL_R + D.COLLAR_D, D.BELL_KNOB, P.Brass)
	local zd = Props.disc(m, "BellDome", xs[4], y, zl, D.BELL_R, D.BELL_H, P.Brass)
	Props.disc(m, "BellKnob", xs[4], y, zd, D.BELL_KNOB, D.BELL_KNOB, P.Brass)
	local zh = Props.block(
		m,
		"MenuHolder",
		xs[5],
		y,
		z,
		D.MENU_HOLDER_W,
		D.MENU_L + 2 * D.SEAM_W,
		D.MENU_HOLDER_H,
		0,
		P.Walnut
	)
	for _, mx in Props.spread(xs[5] - D.MENU_HOLDER_W / 2, xs[5] + D.MENU_HOLDER_W / 2, D.MENU_STAND) do
		Props.block(m, "Menu", mx, y, zh - D.MENU_HOLDER_H / 2, D.MENU_T, D.MENU_L, D.MENU_W, 0, P.Oak)
	end
	flush(f)
end

-- G3's trays: on the fridge's floor and each shelf MEAT_TRAYS stainless trays, two cuts on each, beef and pork in
-- turn.
local function fridgeProps(f: Instance)
	local L = Hall.fridge()
	local q = L.rect
	local m, flush = Kit.chunk("MeatTrays")
	local levels = { L.zFloor }
	for _, z in L.shelves do
		table.insert(levels, z)
	end
	local s = D.SEAM_W
	local tx = (q[3] - q[1]) / D.MEAT_TRAYS - 2 * s
	local ty = q[4] - q[2] - 2 * s
	local cy = (q[2] + q[4]) / 2
	local k = 0
	for _, z in levels do
		for _, x in Props.spread(q[1], q[3], D.MEAT_TRAYS) do
			k += 1
			local zt = Props.tray(m, x, cy, z, tx, ty, 0)
			for j, fy in Props.spread(q[2], q[4], D.MEAT_TRAY_CUTS) do
				Props.cut(m, x, fy, zt, Props.alternate(j) * D.CUT_YAW, (k + j) % 2 == 0 and P.Beef or P.Pork)
			end
		end
	end
	flush(f)
end

-- The coffee bar's props: the kettle, tea tins and cup stacks in the tea cell, cups warming on the espresso machine,
-- and the soju and brown bottles standing in the speed rail.
local function coffeeProps(f: Instance)
	local c = Hall.coffee()
	local zt = c.zTop
	local m, flush = Kit.chunk("CoffeeKit")
	local ys = Props.spread(c.cells[1][1], c.cells[1][2], D.TEA_SPOTS)
	local zk = Props.disc(m, "Kettle", c.x, ys[1], zt, D.KETTLE_R, D.KETTLE_H, P.Stainless)
	Props.disc(m, "KettleKnob", c.x, ys[1], zk, D.BELL_KNOB, D.BELL_KNOB, P.Brass)
	local zs = zt + D.KETTLE_H / 2
	Kit.tube(
		m,
		"KettleSpout",
		c.x - D.KETTLE_R,
		ys[1],
		zs,
		c.x - D.KETTLE_R - D.KETTLE_SPOUT,
		ys[1],
		zk,
		2 * D.PEN_R,
		P.Stainless,
		PROP
	)
	Props.block(
		m,
		"KettleHandle",
		c.x + D.KETTLE_R,
		ys[1],
		zs,
		D.KETTLE_SPOUT / 2,
		D.SEAM_W,
		D.KETTLE_H / 2,
		0,
		P.Brass
	)
	for k, x in Props.spread(c.r[1], c.px, D.TINS) do
		local zz =
			Props.disc(m, "TeaTin", x, ys[2], zt, D.TEA_TIN_R, D.TEA_TIN_H, k % 2 == 0 and P.Brass or P.BlackStone)
		Props.disc(m, "TinLid", x, ys[2], zz, D.TEA_TIN_R + D.COLLAR_D, D.SAUCER_T, P.Brass)
	end
	for _, x in Props.spread(c.r[1], c.px, D.CUP_STACKS) do
		Props.stack(D.CUPS_PER_STACK, zt, function(z)
			return cup(m, x, ys[3], z)
		end)
	end
	local e = c.cells[2]
	local y0 = e[3] - (D.ESPRESSO_W + D.GRINDER_W + 2 * D.SEAM_W) / 2
	for _, y in Props.spread(y0, y0 + D.ESPRESSO_W, D.ESPRESSO_GROUPS) do
		cup(m, c.px - D.ESPRESSO_D / 2, y, zt + D.ESPRESSO_H + D.BRASS_LINE)
	end
	local zr = zt + D.COFFEE_RAIL_Z + D.SPEED_RAIL_T
	local rx = c.px - D.SPEED_RAIL_D / 2
	for k, y in Props.spread(c.cells[3][1], c.cells[4][2], D.COFFEE_RAIL_BOTTLES) do
		Props.bottle(m, rx, y, zr, k % 2 == 0 and F.BarSoju or F.BarBrown)
	end
	flush(f)
end

-- The wine wall's bottles: on each shelf of each bay WINE_PER_ROW bottles lying across the cellar, as long as its
-- inside is deep, in WineBottles in turn.
local function wineBottles(f: Instance)
	local W = Hall.wine()
	local m, flush = Kit.chunk("WineBottles")
	local r = D.WINE_BOTTLE_R
	local x0, x1 = W.inner[1] + D.SEAM_W, W.inner[2] - D.SEAM_W
	local k = 0
	for _, b in W.bays do
		for j = 1, D.WINE_ROWS do
			local z = W.zp + (j - 1) * W.rowH + r
			for _, y in Props.spread(b[1], b[2], D.WINE_PER_ROW) do
				k += 1
				Kit.tube(m, "WineBottle", x0, y, z, x1, y, z, r, F.WineBottles[k % #F.WineBottles + 1], PROP)
			end
		end
	end
	flush(f)
end

-- G5 lotus: in each listed gap of each channel two pads floating on the water, one in each half of the channel
-- (placed by LOTUS_SEED), and on the larger pad of every other gap a flower with its heart. They float on the
-- service ripple sheet's reach over the water (Kit.Detail.RIPPLE_REACH, Build/Service).
local function lotus(f: Instance)
	local zPad = Plan.Z_MAIN - Plan.CHANNEL_DROP + D.RIPPLE_REACH
	local rng = Random.new(D.LOTUS_SEED)
	local half = (Plan.CHANNEL_CUBE_STEP - Plan.CHANNEL_CUBE) / 2
	local n = 0
	for ci, ch in Plan.CHANNELS do
		local m, flush = Kit.chunk("Lotus_" .. ci)
		local x0, x1 = ch[1] + D.KERB, ch[3] - D.KERB
		local mid = (x0 + x1) / 2
		for _, g in D.LOTUS_GAPS[ci] do
			n += 1
			local gy = Plan.CHANNEL_CUBE_Y[g] + Plan.CHANNEL_CUBE_STEP / 2
			for k, pr in D.LOTUS_PAD_R do
				local a, b = k == 1 and x0 or mid, k == 1 and mid or x1
				local x = rng:NextNumber(a + pr, b - pr)
				local y = rng:NextNumber(gy - half + pr, gy + half - pr)
				local zt = Props.disc(m, "LotusPad", x, y, zPad, pr, D.LOTUS_PAD_T, P.Greens)
				if k == 1 and n % 2 == 1 then
					local zf = Props.disc(m, "LotusFlower", x, y, zt, D.LOTUS_FLOWER_R, D.LOTUS_FLOWER_H, P.Pork)
					Props.disc(m, "LotusHeart", x, y, zf, D.LOTUS_HEART_R, D.LOTUS_PAD_T, P.Oak)
				end
			end
		end
		flush(f)
	end
end

-- The celadon vases on their plinths, and on the waiting lounge's table a menu stack and a bud vase.
local function vases(f: Instance)
	for i, r in Plan.VASE_PLINTHS do
		local m, flush = Kit.chunk("Vase_" .. i)
		vase(m, (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, Plan.Z_MAIN + D.VASE_PLINTH_H[i], D.VASE_SCALE[i])
		flush(f)
	end
	local t = Hall.lounge().table
	local zt = Plan.Z_MAIN + Plan.LOUNGE_TABLE_H
	local m, flush = Kit.chunk("LoungeTableTop")
	local xs = Props.spread(t[1], t[3], D.LOUNGE_TABLE_SPOTS)
	local cy = (t[2] + t[4]) / 2
	Props.menus(m, xs[1], cy, zt)
	vase(m, xs[#xs], cy, zt, D.BUD_VASE_SCALE)
	flush(f)
end

-- Every hall prop, into the Hall zone's Props folder.
function Hall.props(f: Instance)
	deskProps(f)
	fridgeProps(f)
	coffeeProps(f)
	wineBottles(f)
	lotus(f)
	vases(f)
end

return Hall
