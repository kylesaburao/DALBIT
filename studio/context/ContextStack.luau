--!strict
-- The floor-plate stack of a skyline tower's shaft, and a near tower's base course where its curtain wall meets the
-- street. Built with Context.Finish, which Context hands in (ContextStack.new(F, shaft); a sibling can't require
-- Context).
--
-- Contract:
--   ContextStack.new(F: Finishes, shaft: Shaft) -> Stack      shaft: ContextShaft.new(F)'s (its floor lines)
--   Stack.stack(k, s)
--     the floor-plate stack between s.zs[1] and s.zs[#s.zs] for tower k. s.shape(z) gives the pieces at height z:
--     rects {c, hx, hy, yaw, faces} on the slab-edge line, glazed T.glass_in inside it, and glass prisms
--     {prism = {A, B, C}}. Each band between breakpoints takes the shape at its middle, and equal neighbours merge
--     into one plate. Every floor line gets Shaft.floorLine round the rects of s.floor(z) (default shape; false: no
--     floor lines), taken half a floor above the line, with its spandrels on the rects half a floor below; `grid`
--     and `skip` give the members on the faces, for the lit panels. A near tower's stack from the street also builds
--     the base course (DistrictPlan.PLACES.D.base). s = ContextTypes.StackSpec, k = ContextTypes.TowerBuild
-- ModuleScript at ServerStorage.DalbitContext.ContextStack. Mirror of studio/context/ContextStack.luau in the project
-- folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local CP = require("./ContextPlan")
local DP = require("./DistrictPlan")
local Geom = require("./ContextGeom")
local Members = require("./ContextMembers")
local Shaft = require("./ContextShaft")
local Types = require("./ContextTypes")

type Finishes = Types.Finishes
type Piece = Types.Piece
type Pt = Types.Pt
type Finish = Types.Finish
type StackSpec = Types.StackSpec
type TowerBuild = Types.TowerBuild

export type Stack = { stack: (k: TowerBuild, s: StackSpec) -> () }

local P = Kit.Palette
local KD = Kit.Detail
local OPT, SET, FLOOR = Geom.OPT, Geom.SET, Geom.FLOOR
local faces, onFace = Geom.faces, Geom.onFace
local plate, prism, samePieces = Members.plate, Members.prism, Members.samePieces

local SIDE: { [string]: Pt } = { N = { 0, 1 }, S = { 0, -1 }, E = { 1, 0 }, W = { -1, 0 } }

-- a run of a base course: a closed plan polygon, or an open chain of points
type Run = { closed: boolean, pts: { Pt } }

local ContextStack = {}

function ContextStack.new(F: Finishes, shaft: Shaft.Shaft): Stack
	local floorLine = shaft.floorLine

	-- A near tower's base course (5g; DistrictPlan.PLACES.D.base) where its curtain wall meets the street, between the
	-- glass line and the slab-edge line round the outline pieces at the ground ({c, hx, hy, yaw, faces}, as
	-- Context.stack's shape gives them): a dark kick set back, two courses of dark-stone panels set back from the cap
	-- (the upper course's joints staggered half a panel), a recessed brass line between the courses and a slab-edge cap.
	-- The kick, the brass and the cap run round each piece (Kit.run: flush corners), or along each exterior face where a
	-- piece marks them (faces); the panels go face by face, the face along the outline's x running over a corner whose
	-- faces both show (span, as the ring beams'). Everything stops at the street lobby's pavilion (its width either side
	-- of the lobby's line, on the faces toward it). The course stands a COPLANAR_SET over the street and its inner face a
	-- step off the glass line, its cap's face two inside the slab-edge line (clear of the fins' and mullions' planes),
	-- and each piece's course a step over the last's (crossing pieces never share a plane; inside each other they pass
	-- through mid-run, so no ends meet there).
	local function baseCourse(k: TowerBuild, pieces: { Piece }, grid: number?, skip: number?)
		local B, Lb = DP.PLACES.D.base, DP.DETAIL_BUILDINGS.lobby
		local gi, G = k.T.glass_in, CP.GROUND_Z
		local lobby, dir = DP.LOBBIES[k.t.name], SIDE[Lb.faces[k.t.name]]
		local ax = if dir ~= nil and dir[1] ~= 0 then 2 else 1 -- the coordinate across the lobby's line
		local d0 = -gi + SET -- the course's inner face
		-- the part of plan segment a-b (parameters 0..1) in front of the pavilion, when its outward normal n faces it
		local function cut(a: Pt, b: Pt, n: Pt): Pt?
			if lobby == nil or dir == nil or n[1] * dir[1] + n[2] * dir[2] <= 0 then
				return nil
			end
			local c0, c1 = lobby[ax] - Lb.w / 2, lobby[ax] + Lb.w / 2
			local u = b[ax] - a[ax]
			if math.abs(u) < SET then
				return (a[ax] > c0 and a[ax] < c1) and { 0, 1 } or nil
			end
			local t0, t1 = (c0 - a[ax]) / u, (c1 - a[ax]) / u
			t0, t1 = math.max(0, math.min(t0, t1)), math.min(1, math.max(t0, t1))
			return t1 > t0 and { t0, t1 } or nil
		end
		-- the runs of a closed plan polygon pts (outward normals ns) less the pavilion: one closed run, or open chains
		local function runs(pts: { Pt }, ns: { Pt }): { Run }
			local n, kept, whole = #pts, {} :: { { Pt } }, true
			for i = 1, n do
				local c = cut(pts[i], pts[i % n + 1], ns[i])
				kept[i] = if c ~= nil then {} else { { 0, 1 } }
				if c ~= nil then
					whole = false
					if c[1] > 0 then
						table.insert(kept[i], { 0, c[1] })
					end
					if c[2] < 1 then
						table.insert(kept[i], { c[2], 1 })
					end
				end
			end
			if whole then
				return { { closed = true, pts = pts } }
			end
			local function at(i: number, t: number): Pt
				local a, b = pts[i], pts[i % n + 1]
				return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t }
			end
			local out: { Run } = {}
			for i = 1, n do
				for _, q in kept[i] do
					if q[1] > 0 then
						-- a chain starts after a cut: follow whole edges round to the next cut
						local chain, j, t1 = { at(i, q[1]) }, i, q[2]
						while t1 >= 1 do
							j = j % n + 1
							local first = kept[j][1]
							table.insert(chain, pts[j])
							if not first or first[1] > 0 then
								break
							end
							t1 = first[2]
							if t1 < 1 then
								table.insert(chain, at(j, t1))
							end
						end
						table.insert(out, { closed = false, pts = chain })
					end
				end
			end
			return out
		end
		for i, p in pieces do
			local z = G + i * SET
			local fs = faces(p.c, p.hx, p.hy, p.yaw)
			-- a band from depth d1 to the inner face, z0 to z1: round the piece, or along its exterior faces
			local function band(name: string, d1: number, z0: number, z1: number, finish: Finish)
				if p.faces then
					for j, f in fs do
						if p.faces[j] then
							local o = f.o
							local q = cut(
								{ o[1] - f.u[1] * f.h, o[2] - f.u[2] * f.h },
								{ o[1] + f.u[1] * f.h, o[2] + f.u[2] * f.h },
								f.n
							)
							local spans = q and { { -f.h, -f.h + 2 * f.h * q[1] }, { -f.h + 2 * f.h * q[2], f.h } }
								or { { -f.h, f.h } }
							for _, sp in spans do
								if sp[2] > sp[1] then
									onFace(k.m, name, f, sp[1], sp[2], d0, d1, z0, z1, finish)
								end
							end
						end
					end
					return
				end
				local dm = (d0 + d1) / 2
				local pts, ns = {}, {}
				for _, f in fs do
					-- each face's start corner on the run's centre line (faces run anticlockwise round the outline)
					table.insert(
						pts,
						{ f.o[1] - f.u[1] * (f.h + dm) + f.n[1] * dm, f.o[2] - f.u[2] * (f.h + dm) + f.n[2] * dm }
					)
					table.insert(ns, f.n)
				end
				local o = table.clone(OPT)
				for _, r in runs(pts, ns) do
					o.closed = r.closed
					Kit.run(k.m, name, r.pts, { across = d1 - d0, z0 = z0, z1 = z1 }, finish, o)
				end
			end
			-- panels B.joint apart, face by face, their joints on the face's member grid (`grid`, the finest members' step,
			-- and `skip`, another family's step they split, spaced as finPositions spaces them; default T.fin_step) halved
			-- down to about B.panel, so a joint falls on a member's centre line or clear of every member; staggered: on
			-- the half steps between
			local function panels(d1: number, z0: number, z1: number, staggered: boolean)
				for j, f in fs do
					if p.faces and not p.faces[j] then
						continue
					end
					local both = not p.faces
					local e = both and (f.ux and f.h + d1 or f.h + d0) or f.h
					local a, b =
						{ f.o[1] - f.u[1] * e, f.o[2] - f.u[2] * e }, { f.o[1] + f.u[1] * e, f.o[2] + f.u[2] * e }
					local q = cut(a, b, f.n)
					local spans = q and { { -e, -e + 2 * e * q[1] }, { -e + 2 * e * q[2], e } } or { { -e, e } }
					local n = math.max(1, math.floor(2 * f.h / (grid or k.T.fin_step) + 1 / 2))
					if skip then
						local bays = math.max(1, math.floor(2 * f.h / skip + 1 / 2))
						n = bays * math.max(1, math.floor(n / bays + 1 / 2))
					end
					local step = 2 * f.h / n
					while step / 2 >= B.panel do
						step /= 2
					end
					for _, sp in spans do
						if sp[2] > sp[1] then
							local cuts = { sp[1] }
							for c = 1, math.floor(2 * f.h / step + 1 / 2) do
								local at = -f.h + (staggered and c - 1 / 2 or c) * step
								if at > sp[1] + B.joint and at < sp[2] - B.joint then
									table.insert(cuts, at)
								end
							end
							table.insert(cuts, sp[2])
							for c = 1, #cuts - 1 do
								local a0 = cuts[c] + (c > 1 and B.joint / 2 or 0)
								local a1 = cuts[c + 1] - (c < #cuts - 1 and B.joint / 2 or 0)
								if a1 > a0 then
									onFace(k.m, "BasePanel", f, a0, a1, d0, d1, z0, z1, P.BlackStone)
								end
							end
						end
					end
				end
			end
			local zb = z + B.h1 + KD.BRASS_LINE
			band("BaseKick", -B.set - KD.KICK_D, z, z + B.kick, P.Hood)
			panels(-B.set, z + B.kick, z + B.h1, false)
			band("BaseBrass", -B.set - KD.RECESS, z + B.h1, zb, P.Brass)
			panels(-B.set, zb, z + B.h2, true)
			band("BaseCap", -2 * SET, z + B.h2, z + B.h2 + B.cap, F.SlabEdge)
		end
	end

	-- Floor-plate stack between zs[1] and zs[#zs] for tower k. shape(z) gives the pieces at height z:
	-- rects {c, hx, hy, yaw, faces} on the slab-edge line, glazed T.glass_in inside it, and glass
	-- prisms {prism = {A, B, C}}. Each band between breakpoints takes the shape at its middle, and
	-- equal neighbours merge into one plate. Every floor line gets floorLine round the rects of
	-- floor(z) (default shape; false: no floor lines), taken half a floor above the line, with its
	-- spandrels on the rects half a floor below; `grid` and `skip` give the members on the faces, for
	-- the lit panels (floorLine). s = {zs, shape, floor, glass, grid, skip}
	local function stack(k: TowerBuild, s: StackSpec)
		local T, zs = k.T, s.zs
		-- a near tower's floor stack from the street: its base course round the outline at the ground
		if s.floor ~= false and zs[1] == CP.GROUND_Z and k.t.tier == "near" then
			local pieces: { Piece } = {}
			for _, p in s.shape(zs[1]) do
				if not p.prism then
					table.insert(pieces, p)
				end
			end
			baseCourse(k, pieces, s.grid, s.skip)
		end
		local function glaze(pieces: { Piece }, z0: number, z1: number)
			for _, p in pieces do
				if p.prism then
					prism(k.m, "Glass", p.prism, z0, z1, s.glass)
				else
					plate(k.m, "Glass", p, z0, z1, s.glass, -T.glass_in, true)
				end
			end
		end
		local run, from = s.shape((zs[1] + zs[2]) / 2), zs[1]
		for i = 2, #zs - 1 do
			local pieces = s.shape((zs[i] + zs[i + 1]) / 2)
			if not samePieces(run, pieces) then
				glaze(run, from, zs[i])
				from = zs[i]
			end
			run = pieces
		end
		glaze(run, from, zs[#zs])
		if s.floor == false then
			return
		end
		local top = zs[#zs]
		local z = zs[1] + FLOOR - (zs[1] - CP.GROUND_Z) % FLOOR
		local function rects(zz: number): { Piece }
			local out: { Piece } = {}
			for _, p in (s.floor or s.shape)(zz) do
				if not p.prism then
					table.insert(out, p)
				end
			end
			return out
		end
		while z < top do
			floorLine(
				k.m,
				k.dm,
				rects(z + FLOOR / 2),
				z,
				T,
				k.rng,
				z + FLOOR < top,
				rects(z - FLOOR / 2),
				s.grid,
				s.skip
			)
			z += FLOOR
		end
	end

	return { stack = stack }
end

return ContextStack
