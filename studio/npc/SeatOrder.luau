--!strict
-- The pure ordering SeatGroups and SeatBench share (phase 6a), on plain numbers (a point is { x, y }); no Roblox API,
-- no cfg. SeatGroups re-exports the grouping names, so callers keep reaching them there.
--   SeatOrder.pick(list, idx)          -- the items of list at idx, in idx's order
--   SeatOrder.middleOf(points)         -- the mean of points
--   SeatOrder.pointOf(p)               -- a position's { x, z } on the floor plane
--   SeatOrder.chunk(n, size)           -- 1..n in contiguous runs of size; the last run holds the remainder
--   SeatOrder.order(values)            -- the indices of values, smallest value first (ties by index)
--   SeatOrder.axis(points)             -- 1 or 2: the coordinate the points spread furthest along
--   SeatOrder.around(points, centre)   -- the indices round centre by angle, from the one after the widest gap
--   SeatOrder.nearest(points, centres) -- per centre, the indices of the points nearest it (a tie: the first centre)
--   SeatOrder.rows(rows, size)         -- facing rows (each a list of positions along them) ordered along, size
--                                      -- columns a group: each group a list of { row, index }, column by column
--   SeatOrder.split(points, size)      -- a table's seats as scan splits it: in order round their middle from the
--                                      -- widest gap (around), in contiguous runs of size (chunk)
--   SeatOrder.groups(points, size)     -- per point, the number of its run in split
local SeatOrder = {}

local TURN = 2 * math.pi

-- the items of list at idx, in idx's order
function SeatOrder.pick(list, idx)
	local out = {}
	for _, i in idx do
		table.insert(out, list[i])
	end
	return out
end

function SeatOrder.middleOf(points: { { number } }): { number }
	local x, y = 0, 0
	for _, p in points do
		x += p[1]
		y += p[2]
	end
	return { x / #points, y / #points }
end

function SeatOrder.chunk(n: number, size: number): { { number } }
	local out = {}
	for i = 1, n, size do
		local run = {}
		for j = i, math.min(n, i + size - 1) do
			table.insert(run, j)
		end
		table.insert(out, run)
	end
	return out
end

function SeatOrder.order(values: { number }): { number }
	local idx = {}
	for i = 1, #values do
		idx[i] = i
	end
	table.sort(idx, function(a, b)
		if values[a] ~= values[b] then
			return values[a] < values[b]
		end
		return a < b
	end)
	return idx
end

function SeatOrder.axis(points: { { number } }): number
	local lo, hi = { math.huge, math.huge }, { -math.huge, -math.huge }
	for _, p in points do
		for k = 1, 2 do
			lo[k] = math.min(lo[k], p[k])
			hi[k] = math.max(hi[k], p[k])
		end
	end
	return if hi[1] - lo[1] >= hi[2] - lo[2] then 1 else 2
end

function SeatOrder.around(points: { { number } }, centre: { number }): { number }
	local n = #points
	local angles = {}
	for i, p in points do
		angles[i] = math.atan2(p[2] - centre[2], p[1] - centre[1]) % TURN
	end
	local sorted = SeatOrder.order(angles)
	-- the widest gap between neighbours round the turn (the last one's gap wraps to the first)
	local start, widest = 1, -1
	for k = 1, n do
		local gap = if k < n
			then angles[sorted[k + 1]] - angles[sorted[k]]
			else angles[sorted[1]] + TURN - angles[sorted[n]]
		if gap > widest then
			widest, start = gap, k % n + 1
		end
	end
	local out = {}
	for k = 0, n - 1 do
		table.insert(out, sorted[(start - 1 + k) % n + 1])
	end
	return out
end

function SeatOrder.nearest(points: { { number } }, centres: { { number } }): { { number } }
	local out = {}
	for c = 1, #centres do
		out[c] = {}
	end
	for i, p in points do
		local best, bestD = nil, math.huge
		for c, q in centres do
			local d = (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2
			if d < bestD then
				best, bestD = c, d
			end
		end
		if best then
			table.insert(out[best], i)
		end
	end
	return out
end

function SeatOrder.rows(rows: { { number } }, size: number): { { { number } } }
	local orders, n = {}, 0
	for r, row in rows do
		orders[r] = SeatOrder.order(row)
		n = math.max(n, #row)
	end
	local out = {}
	for _, run in SeatOrder.chunk(n, size) do
		local group = {}
		for _, j in run do
			for r, ord in orders do
				if ord[j] then
					table.insert(group, { r, ord[j] })
				end
			end
		end
		table.insert(out, group)
	end
	return out
end
function SeatOrder.split(points: { { number } }, size: number): { { number } }
	local order = SeatOrder.around(points, SeatOrder.middleOf(points))
	local out = {}
	for _, run in SeatOrder.chunk(#order, size) do
		table.insert(out, SeatOrder.pick(order, run))
	end
	return out
end

function SeatOrder.groups(points: { { number } }, size: number): { number }
	local out = {}
	for g, run in SeatOrder.split(points, size) do
		for _, i in run do
			out[i] = g
		end
	end
	return out
end
-- a plain point on the floor plane (world x and z)
function SeatOrder.pointOf(p): { number }
	return { p.X, p.Z }
end

return SeatOrder
