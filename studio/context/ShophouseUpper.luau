--!strict
-- The district buildings' upper storeys and roofs (Shophouse's siblings build them): the window rhythm, a punched
-- storey with its piers, sills, heads and string course, a glass storey, a balcony, an outdoor unit, the runs round a
-- building's uncovered faces, the roof with its parapet, tank, plant, vents, stair head and mast, and the tests on a
-- building's front (a deck stair past it; another building hard against it).
--
-- Contract:
--   ShophouseUpper.windows(W, rng) -> { {a0, a1} }      the window rhythm across a facade W wide (seeded)
--   ShophouseUpper.punched(f, m, z0, wins, fin, fo, rng, bal?)   one punched upper storey at floor z0
--   ShophouseUpper.curtainWall(f, m, z0)                 one glass upper storey
--   ShophouseUpper.balcony(f, m, a0, a1, z0)             a balcony across a0..a1
--   ShophouseUpper.acUnit(f, m, a, zt)                   an outdoor unit under a window
--   ShophouseUpper.ringRuns(r, self, off) -> { Run }     runs round building self's uncovered faces (ShophouseState's
--                                                       rects), on a centre line off outside them
--   ShophouseUpper.roof(m, r, z, fin, fo, rng, self)     the roof of plan rect r at z
--   ShophouseUpper.overStair(r) -> boolean               plan rect r overlaps a deck stair or escalator
--   ShophouseUpper.frontCovered(b) -> boolean            building b's street face stands against another building
-- ModuleScript at ServerStorage.DalbitContext.ShophouseUpper. Mirror of studio/context/ShophouseUpper.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local Context = require("./Context")
local DP = require("./DistrictPlan")
local ShophouseState = require("./ShophouseState")
local Parts = require("./ShophouseParts")

local P = Kit.Palette
local D = Kit.Detail
local F = Kit.Finish
local CF = Context.Finish
local B = DP.DETAIL_BUILDINGS
local G = DP.GROUND_Z -- the street's world height; every z below is above the street
local FL = DP.STOREY.upper
local GT = D.GLASS_T
local MW = D.MULLION
local DT = D.DIFFUSER_T
local state = ShophouseState.state
local add = Parts.add
local box = Parts.box
local frame = Parts.frame
local frect = Parts.frect
local fbox = Parts.fbox

type Finish = Parts.Finish
type Opts = Parts.Opts
type Rect = Parts.Rect
type Frame = Parts.Frame

-- a run round a building: Kit.run points and whether it closes
export type Run = { pts: { { number } }, closed: boolean? }
-- a building as Shophouse.build lists it (its id i, plan rect, street face, storeys, sign, level, tag and block)
export type Building = {
	i: number,
	rect: Rect,
	front: string,
	storeys: number,
	sign: string,
	level: any,
	tag: string,
	parent: Instance,
}
-- a mass's face: its start and end corners and its outward normal
type Face = { { number } }

local ShophouseUpper = {}

-- ---------------------------------------------------------------- upper storeys and roofs
-- The window rhythm across a facade W wide: {a0, a1} per window, evenly spaced or in pairs (seeded).
local function windows(W: number, rng: Random): { { number } }
	local ww = rng:NextNumber(B.win_w[1], B.win_w[2])
	local gap = B.win_gap
	local out: { { number } } = {}
	local paired = rng:NextNumber() < 1 / 2 and W >= 2 * (2 * ww + gap) + gap * 2
	if paired then
		local pw = 2 * ww + gap
		local k = math.max(1, math.floor((W - gap * 2) / (pw + gap * 2)))
		local pier = (W - k * pw) / (k + 1)
		for j = 0, k - 1 do
			local a = pier + j * (pw + pier)
			table.insert(out, { a, a + ww })
			table.insert(out, { a + ww + gap, a + pw })
		end
	else
		local k = math.max(1, math.floor((W - gap) / (ww + gap)))
		local pier = (W - k * ww) / (k + 1)
		for j = 0, k - 1 do
			local a = pier + j * (ww + pier)
			table.insert(out, { a, a + ww })
		end
	end
	return out
end

-- One upper storey's punched facade at floor z0 in frame f: spandrel and lintel bands, piers between the windows,
-- the glass (or drawn curtains) set back win_reveal behind the face, a stone sill under each window.
local function punched(
	f: Frame,
	m: Instance,
	z0: number,
	wins: { { number } },
	fin: Finish,
	fo: Opts,
	rng: Random,
	bal: { number }?
)
	local W, rv = f.W, B.win_reveal
	local zs, zh = z0 + B.win[1], z0 + B.win[2]
	fbox(f, m, "Spandrel", 0, 0, z0, W, rv, zs, fin, true, fo)
	fbox(f, m, "Lintel", 0, 0, zh, W, rv, z0 + FL, fin, true, fo)
	local prev = 0
	for _, w in wins do
		fbox(f, m, "Pier", prev, 0, zs, w[1], rv, zh, fin, true, fo)
		fbox(f, m, "Sill", w[1] - MW, -MW, zs, w[2] + MW, rv - GT, zs + MW, CF.SlabEdge, true)
		-- the head over the opening, standing COPLANAR_SET proud of the lintel (off a corner neighbour's side)
		fbox(
			f,
			m,
			"WindowHead",
			w[1] - MW,
			-MW - D.COPLANAR_SET,
			zh - MW,
			w[2] + MW,
			-D.COPLANAR_SET,
			zh,
			CF.SlabEdge,
			true
		)
		local pane = rng:NextNumber() < B.curtain and F.Upholstery or CF.TowerGlass
		fbox(f, m, "Window", w[1], rv - GT, zs + MW, w[2], rv, zh, pane, true)
		local c = (w[1] + w[2]) / 2
		fbox(f, m, "WindowMullion", c - MW / 2, rv - GT - MW, zs + MW, c + MW / 2, rv - GT, zh, P.Fin, true)
		prev = w[2]
	end
	fbox(f, m, "Pier", prev, 0, zs, W, rv, zh, fin, true, fo)
	-- the floor line: a string course standing COPLANAR_SET proud of the face (off the faces it passes: a corner
	-- neighbour's side, the slab band), level with the neighbours' (every row shares the storeys),
	-- stopping at a balcony's slab (bal: its a0, a1), which carries the line there
	local runs = bal and { { 0, bal[1] }, { bal[2], W } } or { { 0, W } }
	for _, r in runs do
		if r[2] > r[1] then
			fbox(
				f,
				m,
				"StringCourse",
				r[1],
				-MW - D.COPLANAR_SET,
				z0 - MW,
				r[2],
				-D.COPLANAR_SET,
				z0,
				CF.SlabEdge,
				true
			)
		end
	end
end

-- One upper storey of a glass facade: a bronze band at the floor, the glass set back, bronze mullions every bay.
local function curtainWall(f: Frame, m: Instance, z0: number)
	local W, rv = f.W, B.win_reveal
	local zb = z0 + B.band
	fbox(f, m, "Band", 0, 0, z0, W, rv, zb, P.Fin, true)
	fbox(f, m, "Window", 0, rv - GT, zb, W, rv, z0 + FL, CF.TowerGlass, true)
	local n = math.max(1, math.floor(W / B.bay + 1 / 2))
	for k = 0, n do
		local a = math.clamp(k * W / n, MW / 2, W - MW / 2)
		fbox(f, m, "Mullion", a - MW / 2, 0, zb, a + MW / 2, rv - GT, z0 + FL, P.Fin, true)
	end
end

-- A balcony at floor z0 across a0..a1 in front of the face: its slab, glass guards on three sides and a bronze top
-- rail run through the shared corner points (Kit.trimRun), meeting the facade.
local function balcony(f: Frame, m: Instance, a0: number, a1: number, z0: number)
	local q = B.balcony
	fbox(f, m, "BalconySlab", a0, -q.proj, z0 - q.t, a1, 0, z0, CF.SlabEdge, true)
	local zr = z0 + q.rail - q.post
	fbox(f, m, "BalconyGuard", a0, -q.proj, z0, a0 + GT, 0, zr, P.Glass, true)
	fbox(f, m, "BalconyGuard", a1 - GT, -q.proj, z0, a1, 0, zr, P.Glass, true)
	fbox(f, m, "BalconyGuard", a0 + GT, -q.proj, z0, a1 - GT, -q.proj + GT, zr, P.Glass, true)
	local h = q.post / 2
	local pts = {}
	for _, ad in { { a0 + h, 0 }, { a0 + h, -q.proj + h }, { a1 - h, -q.proj + h }, { a1 - h, 0 } } do
		local x, y = f.pt(ad[1], ad[2])
		table.insert(pts, { x, y, G + zr + h })
	end
	for _, p in Kit.trimRun(m, "BalconyRail", pts, { 0, 0, 1 }, q.post, q.post, P.Fin) do
		add(p, true)
	end
end

-- An outdoor air-conditioning unit under a window: its casing and a grille face (unlocked: it runs).
local function acUnit(f: Frame, m: Instance, a: number, zt: number)
	local q = B.ac
	fbox(f, m, "AcUnit", a - q.w / 2, -q.d, zt - q.h, a + q.w / 2, 0, zt, P.Ceramic)
	fbox(f, m, "AcGrille", a - q.w / 2 + MW, -q.d - DT, zt - q.h + MW, a + q.w / 2 - MW, -q.d, zt - MW, P.Grate)
end

-- Runs round plan rect r (building self) on a centre line `off` outside its faces (negative: inside), as Kit.run
-- points: {pts, closed}. A face with another building within B.well of it is covered (against it, or across a light
-- well) and gets no run: the whole ring when no face is covered, else open runs over the uncovered faces, whose ends
-- stop on the mass's corner where the covering building touches it and B.well / 2 short of it across a light well
-- (so a run never meets the neighbour's across the well, within the joints gate's reach).
local function ringRuns(r: Rect, self: number, off: number): { Run }
	-- the faces counter-clockwise from the south: {start corner, end corner, outward normal}
	local faces = {
		{ { r[1], r[2] }, { r[3], r[2] }, { 0, -1 } },
		{ { r[3], r[2] }, { r[3], r[4] }, { 1, 0 } },
		{ { r[3], r[4] }, { r[1], r[4] }, { 0, 1 } },
		{ { r[1], r[4] }, { r[1], r[2] }, { -1, 0 } },
	}
	local function near(fc: Face, w: number): boolean
		local n = fc[3]
		local s = {
			math.min(fc[1][1], fc[2][1]) + math.min(n[1], 0) * w,
			math.min(fc[1][2], fc[2][2]) + math.min(n[2], 0) * w,
			math.max(fc[1][1], fc[2][1]) + math.max(n[1], 0) * w,
			math.max(fc[1][2], fc[2][2]) + math.max(n[2], 0) * w,
		}
		for j, o in state.rects do
			if j ~= self and o[1] < s[3] and o[3] > s[1] and o[2] < s[4] and o[4] > s[2] then
				return true
			end
		end
		return false
	end
	local free: { boolean }, touch: { boolean } = {}, {}
	for i, fc in faces do
		free[i] = not near(fc, B.well)
		touch[i] = near(fc, D.JOINT_TOL)
	end
	local function corner(i: number): { number }
		-- the centre line's corner at the start of face i (between faces i - 1 and i)
		local q, n0, n1 = faces[i][1], faces[(i - 2) % #faces + 1][3], faces[i][3]
		return { q[1] + (n0[1] + n1[1]) * off, q[2] + (n0[2] + n1[2]) * off }
	end
	-- an open end on face i at its corner q (sgn +1 at its start, -1 at its end), beside covered face c
	local function stop(i: number, q: { number }, sgn: number, c: number): { number }
		local fc = faces[i]
		local len = math.abs(fc[2][1] - fc[1][1]) + math.abs(fc[2][2] - fc[1][2])
		local u = { (fc[2][1] - fc[1][1]) / len, (fc[2][2] - fc[1][2]) / len }
		local back = touch[c] and 0 or B.well / 2
		return { q[1] + fc[3][1] * off + sgn * u[1] * back, q[2] + fc[3][2] * off + sgn * u[2] * back }
	end
	local runs: { Run } = {}
	if free[1] and free[2] and free[3] and free[4] then
		table.insert(runs, { closed = true, pts = { corner(1), corner(2), corner(3), corner(4) } })
		return runs
	end
	local k = 1
	while free[k] do
		k += 1
	end
	local run: Run? = nil
	for s = 1, #faces do
		local i = (k + s - 1) % #faces + 1
		local fc = faces[i]
		if free[i] then
			local prev, nxt = (i - 2) % #faces + 1, i % #faces + 1
			if not run then
				run = { pts = { stop(i, fc[1], 1, prev) } }
			else
				table.insert((run :: Run).pts, corner(i))
			end
			if not free[nxt] then
				table.insert((run :: Run).pts, stop(i, fc[2], -1, nxt))
				table.insert(runs, run :: Run)
				run = nil
			end
		end
	end
	return runs
end

-- The roof of plan rect r (building self) at z: a parapet (ringRuns, its outer faces on r) in the slab-edge finish, a coping apart from the
-- facade finishes so it reads as its own member over the top storey, a water tank on its stand, a condenser box and, on
-- some, the stair head; placed in the roof's middle away from the parapet.
local function roof(m: Instance, r: Rect, z: number, fin: Finish, fo: Opts, rng: Random, self: number)
	local pt = B.parapet_t
	local section = { across = pt, z0 = G + z, z1 = G + z + B.parapet }
	for _, rn in ringRuns(r, self, -pt / 2) do
		for _, q in Kit.run(m, "Parapet", rn.pts, section, CF.SlabEdge, { closed = rn.closed }) do
			add(q, true)
		end
	end
	local tk, pl, hut = B.tank, B.plant, B.hut
	local x0, y0, x1, y1 = r[1] + pt, r[2] + pt, r[3] - pt, r[4] - pt
	local wide = x1 - x0 >= y1 - y0
	-- the tank at one end of the roof's long axis, the plant at the other
	local tx = wide and (rng:NextNumber() < 1 / 2 and x0 + tk.r or x1 - tk.r) or (x0 + x1) / 2
	local ty = wide and (y0 + y1) / 2 or (rng:NextNumber() < 1 / 2 and y0 + tk.r or y1 - tk.r)
	box(m, "TankStand", tx - tk.r, ty - tk.r, z, tx + tk.r, ty + tk.r, z + tk.stand, P.Fin, true)
	add(Kit.cylinder(m, "Tank", tx, ty, G + z + tk.stand, G + z + tk.stand + tk.h, tk.r, P.Stainless), true)
	local px = wide and x0 + x1 - tx or (x0 + x1) / 2
	local py = wide and (y0 + y1) / 2 or y0 + y1 - ty
	local hw, hd = pl.w / 2, pl.d / 2
	if not wide then
		hw, hd = hd, hw
	end
	box(m, "Plant", px - hw, py - hd, z, px + hw, py + hd, z + pl.h, P.Stainless)
	for _, s in { -1, 1 } do
		local vx = wide and px or px + s * (hw + B.vent.r)
		local vy = wide and py + s * (hd + B.vent.r) or py
		add(Kit.cylinder(m, "Vent", vx, vy, G + z, G + z + B.vent.h, B.vent.r, P.Stainless), true)
	end
	local cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
	if rng:NextNumber() < hut.share and math.min(x1 - x0, y1 - y0) > hut.w + tk.r * 2 then
		box(m, "StairHead", cx - hut.w / 2, cy - hut.d / 2, z, cx + hut.w / 2, cy + hut.d / 2, z + hut.h, fin, true, fo)
	end
	-- the aerial mast in a roof corner opposite the tank
	local ax = tx < cx and x1 - B.mast.r * 2 or x0 + B.mast.r * 2
	local ay = ty < cy and y1 - B.mast.r * 2 or y0 + B.mast.r * 2
	add(Kit.cylinder(m, "Mast", ax, ay, G + z, G + z + B.mast.h, B.mast.r, P.Fin), true)
end

-- whether plan rect r overlaps a deck stair or escalator (DistrictPlan.STAIRS, DistrictPlan.GROUND.escalators)
local function overStair(r: Rect): boolean
	local rects: { Rect } = {}
	for _, s in DP.STAIRS do
		table.insert(rects, s.rect)
	end
	for _, e in DP.GROUND.escalators do
		table.insert(rects, e.rect)
	end
	for _, q in rects do
		if r[1] < q[3] and r[3] > q[1] and r[2] < q[4] and r[4] > q[2] then
			return true
		end
	end
	return false
end

-- whether building b's street face stands against another building (the row behind it built hard against it): it
-- has no street, so it is built as a back building
local function frontCovered(b: Building): boolean
	local f = frame(b.rect, b.front)
	local r = frect(f, 0, -2 * D.JOINT_TOL, f.W, 0)
	for j, o in state.rects do
		if
			j ~= b.i
			and o[1] < r[3] - D.JOINT_TOL
			and o[3] > r[1] + D.JOINT_TOL
			and o[2] < r[4] - D.JOINT_TOL
			and o[4] > r[2] + D.JOINT_TOL
		then
			return true
		end
	end
	return false
end

ShophouseUpper.windows, ShophouseUpper.punched, ShophouseUpper.curtainWall = windows, punched, curtainWall
ShophouseUpper.balcony, ShophouseUpper.acUnit = balcony, acUnit
ShophouseUpper.ringRuns, ShophouseUpper.roof = ringRuns, roof
ShophouseUpper.overStair, ShophouseUpper.frontCovered = overStair, frontCovered

return table.freeze(ShophouseUpper)
