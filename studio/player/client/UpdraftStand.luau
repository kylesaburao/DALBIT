--!strict
-- The updraft's stand boxes (brief 68 (c), docs/detail-notes/68/proposals.md; README section 32): pure Luau on plain
-- values, for UpdraftRules.edges, its zones and the offline tests (studio/player/tests/updraft_skycar.luau).
-- A stand box is a Part tagged Kit.Updraft.StandTag: a box of extra standing ground past a guard (a sky car bay's deck,
-- its walkable top inside its own guard), upright and turned only about the vertical. The server reads each once at
-- start and takes it into every owner's plan terms through that owner's frame (a Stand: Owner key -> Box). Then:
--   it joins the Spared list of every edge whose catch region its footprint meets (UpdraftStand.meets), in that edge's
--   owner's terms: its footprint, oriented by its own axes (Spared's ux and uy), from its bottom up to that edge's
--   ceil, so no edge catches a body standing on it. A ring entry's runs share one Spared list, so it joins it once;
--   its owner is the first, in the caller's owner order (UpdraftRules.StandOwners), of the owners whose edges it
--   meets (meeting more than one is reported); a box that meets none has no owner, is left out and reported;
--   its four side faces become its owner's edges (UpdraftStand.faces, each marked stand), a face's line on the face,
--   the box's top as the floor, its guard StandGuard high on it, open up to StandHead over it, its hub the box's
--   centre, so each face catches only in its own sector and nothing on the box is caught; and a face catches a root
--   only where a base edge of its owner already has it outside (UpdraftStand.outside), so a face against a lobby or a
--   park's gate never catches there, only out past the guard.
--   UpdraftStand.box(c, axes, size) -> Box           -- a box from its centre and its three axes (plan vectors, unit),
--                                                     -- with its size along each, in one owner's plan terms
--   UpdraftStand.meets(e, b, K) -> boolean            -- whether box b's footprint meets edge e's catch region
--   UpdraftStand.spared(b, ceil) -> Spared            -- b as a spared box up to ceil
--   UpdraftStand.faces(b, name, owner, K) -> { Edge } -- b's four faces as edges, named name .. Face .. n
--   UpdraftStand.join(base, stands, K, name, owners) -> (stands' edges, Report)
--   UpdraftStand.outside(edges, owner, x, y) -> boolean
-- ModuleScript at ReplicatedStorage.DalbitPlayer.UpdraftStand. Mirror of studio/player/client/UpdraftStand.luau in the
-- project folder.
local UpdraftEdge = require("./UpdraftEdge")

local UpdraftStand = {}

type Edge = UpdraftEdge.Edge
-- Kit.Updraft (or a test's own table of its shape), read by name
type Tuning = { [string]: any }
-- a stand box in one owner's plan terms: its centre (x, y), its unit axis (ux, uy) and the axis a quarter turn
-- counter-clockwise from it, its half sizes along them (hu, hv), its bottom and top (plan z)
export type Box = { x: number, y: number, ux: number, uy: number, hu: number, hv: number, bottom: number, top: number }
-- a stand box in each owner's terms (UpdraftRules.Owner key -> Box)
export type Stand = { [string]: Box }
-- what join reports, by the stand's place in its list: the boxes left out (no edge met) and those whose edges met
-- more than one owner's (with the owner taken)
export type Report = { unplaced: { number }, shared: { { index: number, owner: string } } }

-- a face's name: the stand's name, this, then the face's number (1 to 4)
UpdraftStand.Face = "Face"

function UpdraftStand.box(c: { number }, axes: { { number } }, size: { number }): Box
	-- the axis nearest the vertical is up; the other two are the footprint's
	local up = 1
	for i = 2, 3 do
		if math.abs(axes[i][3]) > math.abs(axes[up][3]) then
			up = i
		end
	end
	local rise = 0
	for i = 1, 3 do
		rise += math.abs(axes[i][3]) * size[i] / 2
	end
	local i, j = up % 3 + 1, (up + 1) % 3 + 1
	local ux, uy = axes[i][1], axes[i][2]
	local len = math.sqrt(ux * ux + uy * uy)
	ux, uy = ux / len, uy / len
	-- the half sizes along the footprint's axes (each axis's plan length: 1 for an upright box); the box is symmetric,
	-- so the second axis's half size stands along the quarter turn of u whichever way the Part's axis points
	return {
		x = c[1],
		y = c[2],
		ux = ux,
		uy = uy,
		hu = size[i] * len / 2,
		hv = size[j] * math.sqrt(axes[j][1] ^ 2 + axes[j][2] ^ 2) / 2,
		bottom = c[3] - rise,
		top = c[3] + rise,
	}
end

-- b's footprint's corners, counter-clockwise
local function corners(b: Box): { { number } }
	local vx, vy = -b.uy, b.ux
	local list = {}
	for _, s in { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } } do
		local du, dv = s[1] * b.hu, s[2] * b.hv
		table.insert(list, { b.x + du * b.ux + dv * vx, b.y + du * b.uy + dv * vy })
	end
	return list
end

-- polygon poly clipped to the half-plane gx * x + gy * y + k >= 0 (Sutherland-Hodgman)
local function clip(poly: { { number } }, gx: number, gy: number, k: number): { { number } }
	local out = {}
	for n, p in poly do
		local q = poly[n % #poly + 1]
		local fp, fq = gx * p[1] + gy * p[2] + k, gx * q[1] + gy * q[2] + k
		if fp >= 0 then
			table.insert(out, p)
		end
		if (fp >= 0) ~= (fq >= 0) then
			local t = fp / (fp - fq)
			table.insert(out, { p[1] + t * (q[1] - p[1]), p[2] + t * (q[2] - p[2]) })
		end
	end
	return out
end

-- Whether box b's footprint meets edge e's catch region in plan (both in e's owner's terms), its band's and its net's
-- together, as UpdraftRules.pastGuard reads it: in its sector, past its guard's outer face out to NetOut, along its
-- span and NetOut past its ends (so a deck anywhere a band or a net would take its walkers is spared).
function UpdraftStand.meets(e: Edge, b: Box, K: Tuning): boolean
	local poly = corners(b)
	-- the plan origin's o and a in e's terms, so a point's are x * n + y * n less them
	local oOrigin, aOrigin = e.x * e.nx + e.y * e.ny, e.x * e.ux + e.y * e.uy
	-- o - outer >= 0, NetOut - o >= 0, a - (a0 - NetOut) >= 0, (a1 + NetOut) - a >= 0
	local planes = {
		{ e.nx, e.ny, -oOrigin - e.outer },
		{ -e.nx, -e.ny, oOrigin + K.NetOut },
		{ e.ux, e.uy, -aOrigin - e.a0 + K.NetOut },
		{ -e.ux, -e.uy, aOrigin + e.a1 + K.NetOut },
	}
	local cx, cy = e.cx, e.cy
	if cx ~= nil and cy ~= nil then
		-- the sector's two rays from the hub through the run's ends (UpdraftEdge.inSector's test, as half-planes)
		local ax, ay = e.x + e.a0 * e.ux - cx, e.y + e.a0 * e.uy - cy
		local bx, by = e.x + e.a1 * e.ux - cx, e.y + e.a1 * e.uy - cy
		local turn = if ax * by - ay * bx >= 0 then 1 else -1
		table.insert(planes, { -turn * ay, turn * ax, turn * (ay * cx - ax * cy) })
		table.insert(planes, { turn * by, -turn * bx, turn * (bx * cy - by * cx) })
	end
	for _, h in planes do
		poly = clip(poly, h[1], h[2], h[3])
		if #poly == 0 then
			return false
		end
	end
	return true
end

function UpdraftStand.spared(b: Box, ceil: number): UpdraftEdge.Spared
	local cu, cv = b.x * b.ux + b.y * b.uy, b.y * b.ux - b.x * b.uy
	return {
		x0 = cu - b.hu,
		y0 = cv - b.hv,
		z0 = b.bottom,
		x1 = cu + b.hu,
		y1 = cv + b.hv,
		z1 = ceil,
		ux = b.ux,
		uy = b.uy,
	}
end

function UpdraftStand.faces(b: Box, name: string, owner: string, K: Tuning): { Edge }
	local vx, vy = -b.uy, b.ux
	-- each face: its outward unit direction and its half depth and half width from the centre
	local list: { Edge } = {}
	for n, f in
		{ { b.ux, b.uy, b.hu, b.hv }, { vx, vy, b.hv, b.hu }, { -b.ux, -b.uy, b.hu, b.hv }, { -vx, -vy, b.hv, b.hu } }
	do
		local nx, ny, depth, half = f[1], f[2], f[3], f[4]
		table.insert(list, {
			name = name .. UpdraftStand.Face .. n,
			owner = owner,
			x = b.x + nx * depth,
			y = b.y + ny * depth,
			-- along: a quarter turn counter-clockwise from outward
			ux = -ny,
			uy = nx,
			nx = nx,
			ny = ny,
			a0 = -half,
			a1 = half,
			floor = b.top,
			guardTop = b.top + K.StandGuard,
			ceil = b.top + K.StandHead,
			outer = 0,
			inner = 0,
			slab = 0,
			slope = 0,
			stepA0 = 0,
			stepA1 = 0,
			stepRise = 0,
			cx = b.x,
			cy = b.y,
			spared = {},
			stand = true,
		})
	end
	return list
end

-- The stands' edges and their report, base being the edges they join (each joined in place) and owners the order in
-- which a stand takes its owner. The stand at place i in the list is named name .. i.
function UpdraftStand.join(
	base: { Edge },
	stands: { Stand },
	K: Tuning,
	name: string,
	owners: { string }
): ({ Edge }, Report)
	local list: { Edge } = {}
	local report: Report = { unplaced = {}, shared = {} }
	for i, stand in stands do
		local joined: { [{ UpdraftEdge.Spared }]: boolean } = {}
		local met: { [string]: boolean } = {}
		for _, e in base do
			local b = stand[e.owner]
			if b ~= nil and UpdraftStand.meets(e, b, K) then
				met[e.owner] = true
				if not joined[e.spared] then
					joined[e.spared] = true
					table.insert(e.spared, UpdraftStand.spared(b, e.ceil))
				end
			end
		end
		local owner: string? = nil
		local count = 0
		for _, o in owners do
			if met[o] then
				count += 1
				owner = owner or o
			end
		end
		if owner == nil then
			table.insert(report.unplaced, i)
			continue
		end
		if count > 1 then
			table.insert(report.shared, { index = i, owner = owner })
		end
		for _, e in UpdraftStand.faces(stand[owner], name .. i, owner, K) do
			table.insert(list, e)
		end
	end
	return list, report
end

-- Whether a base edge (not a stand's) of owner has plan (x, y) outside its guard: in its sector (an edge with a hub:
-- the sector bounds it, and a run's sector slides along its line going out) or along its span (one without), past its
-- guard's outer face (its spared boxes aside: a stand box spares what is outside).
function UpdraftStand.outside(edges: { Edge }, owner: string, x: number, y: number): boolean
	for _, e in edges do
		if e.stand ~= true and e.owner == owner and UpdraftEdge.inSector(e, x, y) then
			local a, o = UpdraftEdge.toLocal(e, x, y, 0)
			local along = e.cx ~= nil or (a >= e.a0 and a <= e.a1)
			if o >= e.outer and along then
				return true
			end
		end
	end
	return false
end

return table.freeze(UpdraftStand)
