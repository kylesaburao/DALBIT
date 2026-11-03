--!strict
-- The show core's linear assignment (brief 41 item 5): rectangular minimum-cost matching with explicit unassigned
-- rows, a port of the archive's reference/psc/assignment.py, which the mirror pairing uses. Not for per-frame use: a
-- manifest's pairing is solved once.
--
-- API:
--   Assignment.hungarian(costs, columns) -> Outcome<{ number }>
--       the dense O(n^2 m) Hungarian for n rows <= m columns: one column per row (1-based), at the minimum total cost.
--       Exact ties go to the lower column index, as the reference's iteration order gives. InvalidInput for a
--       ragged matrix, more rows than columns or a non-finite cost.
--   Assignment.solveOptional(costs, columns, unassignedCost) -> Outcome<{ [number]: number }>
--       each row gets a real column or its own unassigned option at unassignedCost; a cost of FORBIDDEN is an edge
--       that can't be used. The result maps a row to its column; a row left unassigned is absent. InvalidInput for a
--       negative or non-finite allowed cost or unassignedCost, or a ragged matrix.
-- Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames and Vec.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Assignment. Mirror of studio/club/client/Show/Assignment.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Vec = require("./Vec")

type Outcome<T> = ShowTypes.Outcome<T>

local REASON = ShowNames.Reason

local Assignment = {}

-- the cost of an edge that can't be used (the reference's None)
Assignment.FORBIDDEN = math.huge

local function rectangular(costs: { { number } }, columns: number): boolean
	for _, row in costs do
		if #row ~= columns then
			return false
		end
	end
	return true
end

-- the augmenting path search for row i (the reference's inner while loop): grows the tree from the free column 0 to a
-- free column, updating the potentials u and v, and leaves the path in way. p and way are 0-based by column.
local function augment(
	costs: { { number } },
	m: number,
	i: number,
	u: { number },
	v: { number },
	p: { number },
	way: { number }
)
	p[0] = i
	local minimum, used = table.create(m + 1, math.huge), table.create(m + 1, false)
	minimum[0], used[0] = math.huge, false
	local j0 = 0
	while true do
		used[j0] = true
		local i0, delta, j1 = p[j0], math.huge, 0
		for j = 1, m do
			if not used[j] then
				local current = costs[i0][j] - u[i0] - v[j]
				if current < minimum[j] then
					minimum[j], way[j] = current, j0
				end
				if minimum[j] < delta then
					delta, j1 = minimum[j], j
				end
			end
		end
		for j = 0, m do
			if used[j] then
				u[p[j]] += delta
				v[j] -= delta
			else
				minimum[j] -= delta
			end
		end
		j0 = j1
		if p[j0] == 0 then
			break
		end
	end
	while true do
		local j1 = way[j0]
		p[j0] = p[j1]
		j0 = j1
		if j0 == 0 then
			break
		end
	end
end

function Assignment.hungarian(costs: { { number } }, columns: number): Outcome<{ number }>
	local n = #costs
	if n == 0 then
		return { ok = true, value = {} }
	end
	local m = columns
	if m < n or not rectangular(costs, m) then
		return { ok = false, reason = REASON.InvalidInput }
	end
	for _, row in costs do
		for _, x in row do
			if not Vec.finite(x) then
				return { ok = false, reason = REASON.InvalidInput }
			end
		end
	end
	-- index 0 is the reference's sentinel row and column, so these hold 0 .. n and 0 .. m
	local u: { number } = table.create(n + 1, 0)
	local v: { number } = table.create(m + 1, 0)
	local p: { number } = table.create(m + 1, 0)
	local way: { number } = table.create(m + 1, 0)
	u[0], v[0], p[0], way[0] = 0, 0, 0, 0
	for i = 1, n do
		augment(costs, m, i, u, v, p, way)
	end
	local assignment: { number } = table.create(n, 0)
	for j = 1, m do
		if p[j] ~= 0 then
			assignment[p[j]] = j
		end
	end
	return { ok = true, value = assignment }
end

function Assignment.solveOptional(
	costs: { { number } },
	columns: number,
	unassignedCost: number
): Outcome<{ [number]: number }>
	if not Vec.finite(unassignedCost) or unassignedCost < 0 or not rectangular(costs, columns) then
		return { ok = false, reason = REASON.InvalidInput }
	end
	local n = #costs
	if n == 0 then
		return { ok = true, value = {} }
	end
	local largest = math.max(unassignedCost, 1)
	for _, row in costs do
		for _, x in row do
			if x ~= Assignment.FORBIDDEN then
				if not Vec.finite(x) or x < 0 then
					return { ok = false, reason = REASON.InvalidInput }
				end
				largest = math.max(largest, x)
			end
		end
	end
	local forbidden = (largest + 1) * (n + 1)
	local matrix: { { number } } = table.create(n)
	for i, row in costs do
		local full: { number } = table.create(columns + n, unassignedCost)
		for j, x in row do
			full[j] = if x == Assignment.FORBIDDEN then forbidden else x
		end
		matrix[i] = full
	end
	local result = Assignment.hungarian(matrix, columns + n)
	if not result.ok then
		return { ok = false, reason = result.reason }
	end
	local selected: { [number]: number } = {}
	for i, j in result.value do
		if j <= columns and costs[i][j] ~= Assignment.FORBIDDEN then
			selected[i] = j
		end
	end
	return { ok = true, value = selected }
end

return table.freeze(Assignment)
