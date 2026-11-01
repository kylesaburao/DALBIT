--!strict
-- Where a visit's bodyguards walk out of an arriving lift car to (LifeCelebParty's car exit), as a pure rule over plan
-- points, so the offline tests drive it. No Roblox API: the hall's pieces, its rect and the door's front points are
-- passed in.
--
--   GuardExits.points(lines, out, step, rows, n, isClear) -> { Point } -- up to n exit points: the door's front points
--                         -- (lines: Lifts.front(door, Kit.Npc.Waiting.ExitLines), at most that many) first, then each
--                         -- line a row further out (out: the unit plan direction into the hall; step: a row's depth,
--                         -- Kit.Lifts.FrontStep) row by row, rows rows in all, keeping those isClear says are clear;
--                         -- fewer than n when the hall has no more
--   GuardExits.rows(depth, first, step, clear) -> number -- the rows that fit a hall depth deep: the first row first out
--                         -- from the door wall, each next step further, the last at least clear short of the far wall
--   GuardExits.depth(rect, out, from) -> number -- how far rect (the hall's floor, a plan rect) reaches from plan point
--                         -- from (on the door wall) along out
--   GuardExits.clearOf(p, pieces, rect, clear) -> boolean -- whether plan point p stands at least clear from every
--                         -- piece (a plan rect { x0, y0, x1, y1 }) and clear inside rect (the hall's floor)
--
-- The lift lobbies' pieces (benches, consoles, planters, the vitrine) stand off the first two front points of every
-- door (b4's measure: Lifts.front(door, n) for n up to 2); the staff teleport's landing takes the second of door 2's,
-- and the main floor's spawn pad some of the rows further out. Two lines keep the door's middle free for the guests
-- behind; a third guard on a door stands a row further out on the first line, and so on, each checked against the
-- pieces.
-- Mirror of studio/npc/GuardExits.luau in the project folder.
local GuardExits = {}

export type Point = { number }
export type Rect = { number }

function GuardExits.clearOf(p: Point, pieces: { Rect }, rect: Rect, clear: number): boolean
	if p[1] < rect[1] + clear or p[1] > rect[3] - clear or p[2] < rect[2] + clear or p[2] > rect[4] - clear then
		return false
	end
	for _, q in pieces do
		local dx = math.max(q[1] - p[1], 0, p[1] - q[3])
		local dy = math.max(q[2] - p[2], 0, p[2] - q[4])
		if dx * dx + dy * dy < clear * clear then
			return false
		end
	end
	return true
end

function GuardExits.depth(rect: Rect, out: Point, from: Point): number
	local far = -math.huge
	for _, x in { rect[1], rect[3] } do
		for _, y in { rect[2], rect[4] } do
			far = math.max(far, x * out[1] + y * out[2])
		end
	end
	return far - (from[1] * out[1] + from[2] * out[2])
end

function GuardExits.rows(depth: number, first: number, step: number, clear: number): number
	local room = depth - clear - first
	if room < 0 then
		return 0
	elseif step <= 0 then
		return 1
	end
	return math.floor(room / step) + 1
end

function GuardExits.points(
	lines: { Point },
	out: Point,
	step: number,
	rows: number,
	n: number,
	isClear: (Point) -> boolean
): { Point }
	local found: { Point } = {}
	for row = 0, rows - 1 do
		for _, line in lines do
			if #found >= n then
				return found
			end
			local p = { line[1] + out[1] * step * row, line[2] + out[2] * step * row }
			if isClear(p) then
				table.insert(found, p)
			end
		end
	end
	return found
end

return table.freeze(GuardExits)
