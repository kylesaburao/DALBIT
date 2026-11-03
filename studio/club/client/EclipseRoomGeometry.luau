--!strict
-- ECLIPSE's lit runs as the Build cuts them (brief 41 item 20): the pure geometry EclipseRoom turns into the room's
-- architecture domains, from the Plan and Kit values the Build builds from, never from loaded Instances (invariant
-- I02). It ports the Build's own maths statement for statement, so the counts and the order are the built rig's.
-- Pure Luau, no Roblox API and no state: the caller passes every value in.
--   EclipseRoomGeometry.pieces(o, d) -> { Piece }
--     the straight pieces round oval o {cx, cy, rx, ry} as Club.luau's ovalCuts and ovalPieces cut a halo ring or the
--     corona (segments within d.HALO_SEG, pieces within d.HALO_SAG of the curve, cut from parametric angle 0
--     counter-clockwise, the arc sampled d.HALO_ARC_STEPS times per shortest piece): each piece's first joint p (plan
--     {x, y}), chord length L, chord yaw (plan degrees) and the half-turn tangents ta and tb at its two joints
--   EclipseRoomGeometry.haloGlows(o, d) -> { { number } }
--     the plan centre of each halo ring's Glow part, in piece order: Club.halo's block along the inner face's lower edge
--     (w / 2 * ta to L - w / 2 * tb along the chord, w / 2 + CLUB_LINE / 2 to its left, w = HALO_W)
--   EclipseRoomGeometry.coronaGlows(o, d) -> { { number } }
--     the plan centre of each corona Glow piece, in piece order: Club.corona's block (-w / 2 * ta to L + w / 2 * tb
--     along the chord, centred on it, w = GLOW_W)
--   EclipseRoomGeometry.centre(glows) -> (number, number)
--     the mean plan point of the parts (the halo's centre as RigCache finds it: the mean of both rings' Glow parts);
--     (0, 0) for none
--   EclipseRoomGeometry.ring(glows, cx, cy) -> Ring
--     a run's sample layout as RigCache sorts it: count its parts, and origin the plan angle u (0..1, a turn
--     counter-clockwise from plan +x about (cx, cy)) of the first part once sorted by u, so sample i is RigCache's
--     segment i
--   EclipseRoomGeometry.around(cx, cy, x, y) -> number
--     the plan angle u of (x, y) about (cx, cy), RigCache's
--   EclipseRoomGeometry.columns(a0, a1, pitch, mullion) -> number
--     an LED wall's panel columns from a0 to a1 at pitch inside its mullion frame (Club.ledWall's cols)
--   EclipseRoomGeometry.glassLines(a0, a1, origin, pitch) -> number
--     the north glass's line runs from a0 to a1, one stop at every pitch from origin between them (Club.glassLineRuns'
--     runs)
-- Test: studio/club/tests/show/eclipse_room.luau (against Club.luau's own maths). ModuleScript at
-- ReplicatedStorage.DalbitClub.EclipseRoomGeometry. Mirror of studio/club/client/EclipseRoomGeometry.luau.

export type Oval = { number }
export type Point = { number }
export type Piece = { p: Point, L: number, yaw: number, ta: number, tb: number }
export type Ring = { count: number, origin: number }
-- the Kit.Detail values the cuts and the glow parts read
export type Detail = {
	HALO_SAG: number,
	HALO_SEG: number,
	HALO_ARC_STEPS: number,
	HALO_W: number,
	CLUB_LINE: number,
	GLOW_W: number,
}

local TURN = 2 * math.pi -- a full turn, in radians

local EclipseRoomGeometry = {}

-- the point of oval o at parametric angle th
local function ovalAt(o: Oval, th: number): (number, number)
	return o[1] + o[3] * math.cos(th), o[2] + o[4] * math.sin(th)
end

-- the plan yaw in degrees from (x, y) toward (tx, ty) (Club.toward)
local function toward(x: number, y: number, tx: number, ty: number): number
	return math.deg(math.atan2(ty - y, tx - x))
end

-- the arc length sampled round oval o: the parametric angles and the arc length at each
local function arcOf(o: Oval, d: Detail, chordAt: (number) -> number): ({ number }, { number }, number)
	local rx, ry = o[3], o[4]
	local shortest = math.min(chordAt(0), chordAt(TURN / 4))
	local m = d.HALO_ARC_STEPS * math.ceil(TURN * math.max(rx, ry) / shortest)
	local arc, ths = { 0 }, { 0 }
	local px, py = ovalAt(o, 0)
	for i = 1, m do
		ths[i + 1] = TURN * i / m
		local x, y = ovalAt(o, ths[i + 1])
		arc[i + 1] = arc[i] + math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
		px, py = x, y
	end
	return arc, ths, m
end

-- the parametric angles of the cuts round oval o (Club.luau's ovalCuts)
local function cuts(o: Oval, d: Detail): { number }
	local rx, ry = o[3], o[4]
	local function chordAt(th: number): number
		local q = (rx * math.sin(th)) ^ 2 + (ry * math.cos(th)) ^ 2
		return 2 * math.sqrt(2 * d.HALO_SAG * q * math.sqrt(q) / (rx * ry))
	end
	local arc, ths, m = arcOf(o, d, chordAt)
	local total = arc[m + 1]
	local function thAt(s: number): number
		local lo, hi = 1, m
		while lo < hi do
			local mid = (lo + hi + 1) // 2
			if arc[mid] <= s then
				lo = mid
			else
				hi = mid - 1
			end
		end
		return ths[lo] + (ths[lo + 1] - ths[lo]) * (s - arc[lo]) / (arc[lo + 1] - arc[lo])
	end
	local n = math.ceil(total / d.HALO_SEG)
	local out: { number } = {}
	for j = 0, n - 1 do
		local s0, s1 = total * j / n, total * (j + 1) / n
		local lim = math.min(chordAt(thAt(s0)), chordAt(thAt(s1)))
		for k = 1, m do
			if arc[k] > s0 and arc[k] < s1 then
				lim = math.min(lim, chordAt(ths[k]))
			end
		end
		local count = math.ceil((s1 - s0) / lim)
		for k = 0, count - 1 do
			table.insert(out, thAt(s0 + (s1 - s0) * k / count))
		end
	end
	return out
end

function EclipseRoomGeometry.pieces(o: Oval, d: Detail): { Piece }
	local pts: { Point } = {}
	for j, th in cuts(o, d) do
		local x, y = ovalAt(o, th)
		pts[j] = { x, y }
	end
	local n = #pts
	local yaws: { number } = {}
	for j = 1, n do
		local p, q = pts[j], pts[j % n + 1]
		yaws[j] = toward(p[1], p[2], q[1], q[2])
	end
	-- the tangent of half the (leftward) turn at joint j, from chord j - 1 to chord j
	local function half(j: number): number
		local turn = math.rad(yaws[j] - yaws[(j - 2) % n + 1])
		return math.tan(((turn + TURN / 2) % TURN - TURN / 2) / 2)
	end
	local out: { Piece } = {}
	for j = 1, n do
		local p, q = pts[j], pts[j % n + 1]
		out[j] = {
			p = p,
			L = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2),
			yaw = yaws[j],
			ta = half(j),
			tb = half(j % n + 1),
		}
	end
	return out
end

-- a point a along a piece's chord and b to its left, in plan (Club's frame: a along yaw, b along yaw + 90)
local function onPiece(pc: Piece, a: number, b: number): Point
	local r = math.rad(pc.yaw)
	local c, s = math.cos(r), math.sin(r)
	return { pc.p[1] + a * c - b * s, pc.p[2] + a * s + b * c }
end

function EclipseRoomGeometry.haloGlows(o: Oval, d: Detail): { Point }
	local w, g = d.HALO_W, d.CLUB_LINE
	local out: { Point } = {}
	for _, pc in EclipseRoomGeometry.pieces(o, d) do
		local g0, g1 = w / 2 * pc.ta, pc.L - w / 2 * pc.tb
		table.insert(out, onPiece(pc, (g0 + g1) / 2, w / 2 + g / 2))
	end
	return out
end

function EclipseRoomGeometry.coronaGlows(o: Oval, d: Detail): { Point }
	local w = d.GLOW_W
	local out: { Point } = {}
	for _, pc in EclipseRoomGeometry.pieces(o, d) do
		local a0, a1 = -w / 2 * pc.ta, pc.L + w / 2 * pc.tb
		table.insert(out, onPiece(pc, (a0 + a1) / 2, 0))
	end
	return out
end

function EclipseRoomGeometry.centre(glows: { Point }): (number, number)
	if #glows == 0 then
		return 0, 0
	end
	local sx, sy = 0, 0
	for _, q in glows do
		sx += q[1]
		sy += q[2]
	end
	return sx / #glows, sy / #glows
end

function EclipseRoomGeometry.around(cx: number, cy: number, x: number, y: number): number
	return (math.atan2(y - cy, x - cx) / TURN) % 1
end

function EclipseRoomGeometry.ring(glows: { Point }, cx: number, cy: number): Ring
	local first = math.huge
	for _, q in glows do
		first = math.min(first, EclipseRoomGeometry.around(cx, cy, q[1], q[2]))
	end
	return { count = #glows, origin = if #glows > 0 then first else 0 }
end

function EclipseRoomGeometry.columns(a0: number, a1: number, pitch: number, mullion: number): number
	return math.max(1, math.round((a1 - mullion - (a0 + mullion)) / pitch))
end

function EclipseRoomGeometry.glassLines(a0: number, a1: number, origin: number, pitch: number): number
	local runs = 1
	local a = origin + math.ceil((a0 - origin) / pitch) * pitch
	while a < a1 do
		if a > a0 then
			runs += 1
		end
		a += pitch
	end
	return runs
end

return table.freeze(EclipseRoomGeometry)
