--!strict
-- Where a hotbar slot's ring segments lie on screen (brief 37 answer 35): pure Luau on numbers passed in, so the offline
-- test (studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_ring_path.luau) drives it. HotbarRing gives each
-- segment as px along the slot's rounded square (`size` square, `corner` corners) clockwise from twelve o'clock; this
-- turns one into the straight pieces HotbarSlot draws as thin turned Frames, `width` thick.
-- The ring lies inside the slot: its pieces are centred on the rounded square inset by half the width (so nothing pokes
-- past the slot's edge and nothing is clipped by the bar's scroller), and a segment keeps its share of the way round.
-- Straight edges are one piece; a corner's quarter circle is cut into chords no longer than the ring is wide, so the
-- line's own thickness hides every join.
--   HotbarRingPath.pieces(size, corner, width, start, length) -> { Piece }   the segment from `start` px along the
--                                    slot's ring for `length` px (HotbarRing.Arc's), px in the slot's own frame
--   Piece = { x, y (its centre, px from the slot's top left), length (px), rotation (degrees clockwise, a Frame's) }
-- ModuleScript at ReplicatedStorage.DalbitFood.HotbarRingPath. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HotbarRingPath.luau in the project folder.
local HotbarRing = require("./HotbarRing")

local HotbarRingPath = {}

export type Piece = { x: number, y: number, length: number, rotation: number }

-- one stretch of the path: a line from (x0, y0) to (x1, y1), or a quarter arc round (cx, cy) from angle a0 to a1
-- (radians, screen y down, so a rising angle runs clockwise)
type Stretch = {
	line: boolean,
	length: number,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	cx: number,
	cy: number,
	a0: number,
	a1: number,
	r: number,
}

local QUARTER = math.pi / 2

local function line(x0: number, y0: number, x1: number, y1: number): Stretch
	local length = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
	return { line = true, length = length, x0 = x0, y0 = y0, x1 = x1, y1 = y1, cx = 0, cy = 0, a0 = 0, a1 = 0, r = 0 }
end

local function arc(cx: number, cy: number, r: number, a0: number): Stretch
	return {
		line = false,
		length = r * QUARTER,
		x0 = 0,
		y0 = 0,
		x1 = 0,
		y1 = 0,
		cx = cx,
		cy = cy,
		a0 = a0,
		a1 = a0 + QUARTER,
		r = r,
	}
end

-- the path clockwise from twelve o'clock: the square from `lo` to `hi` on both axes with corners of radius r
local function path(lo: number, hi: number, r: number): { Stretch }
	local mid = (lo + hi) / 2
	return {
		line(mid, lo, hi - r, lo),
		arc(hi - r, lo + r, r, -QUARTER),
		line(hi, lo + r, hi, hi - r),
		arc(hi - r, hi - r, r, 0),
		line(hi - r, hi, lo + r, hi),
		arc(lo + r, hi - r, r, QUARTER),
		line(lo, hi - r, lo, lo + r),
		arc(lo + r, lo + r, r, math.pi),
		line(lo + r, lo, mid, lo),
	}
end

local function at(s: Stretch, t: number): (number, number)
	if s.line then
		return s.x0 + (s.x1 - s.x0) * t, s.y0 + (s.y1 - s.y0) * t
	end
	local a = s.a0 + (s.a1 - s.a0) * t
	return s.cx + s.r * math.cos(a), s.cy + s.r * math.sin(a)
end

local function piece(ax: number, ay: number, bx: number, by: number): Piece
	return {
		x = (ax + bx) / 2,
		y = (ay + by) / 2,
		length = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2),
		rotation = math.deg(math.atan2(by - ay, bx - ax)),
	}
end

-- the pieces of stretch `s` from t0 to t1 (shares of it), appended to out
local function cut(s: Stretch, t0: number, t1: number, width: number, out: { Piece })
	if t1 <= t0 then
		return
	end
	local n = if s.line then 1 else math.max(1, math.ceil(s.length * (t1 - t0) / width))
	local px, py = at(s, t0)
	for i = 1, n do
		local x, y = at(s, t0 + (t1 - t0) * i / n)
		table.insert(out, piece(px, py, x, y))
		px, py = x, y
	end
end

function HotbarRingPath.pieces(size: number, corner: number, width: number, start: number, length: number): { Piece }
	local around = HotbarRing.perimeter(size, corner)
	local half = width / 2
	local r = math.clamp(corner - half, 0, size / 2 - half)
	local stretches = path(half, size - half, r)
	local inner = HotbarRing.perimeter(size - width, r)
	-- the segment's span on the inset path: the same share of the way round
	local from = math.clamp(start / around, 0, 1) * inner
	local to = math.clamp((start + length) / around, 0, 1) * inner
	local out: { Piece } = {}
	local walked = 0
	for _, s in stretches do
		local s0, s1 = walked, walked + s.length
		walked = s1
		if s.length > 0 and to > s0 and from < s1 then
			cut(s, (math.max(from, s0) - s0) / s.length, (math.min(to, s1) - s0) / s.length, width, out)
		end
	end
	return out
end

return table.freeze(HotbarRingPath)
