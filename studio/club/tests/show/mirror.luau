--!strict
-- Offline tests for the show core's mirror pairing (studio/club/client/Show/Mirror.luau and Assignment.luau): every
-- row of the golden vectors from the archive's Python reference (fixtures/topology.luau), pairs and solos exact and
-- the same for the reversed site list, never a self-pair (A02), the Hungarian's optimum against a brute force on small
-- fixed matrices, and the explicit failures. Run from the repo root:
--     luau studio/club/tests/show/mirror.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowNames = require("../../client/Show/ShowNames")
local Vec = require("../../client/Show/Vec")
local Mirror = require("../../client/Show/Mirror")
local Assignment = require("../../client/Show/Assignment")
local Golden = require("./fixtures/topology")

type Site = Mirror.Site
type Pairing = Mirror.Pairing
type Row = typeof(Golden.mirrorPairs[1])

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function v3(t: { number })
	return Vec.new(t[1], t[2], t[3])
end

local function describe(p: Pairing): string
	local parts = {}
	for _, pair in p.pairs do
		table.insert(parts, pair.left .. "-" .. pair.right)
	end
	return "pairs {" .. table.concat(parts, ", ") .. "} solo {" .. table.concat(p.solo, ", ") .. "}"
end

local function expected(pairs: { { string } }, solo: { string }): string
	local parts = {}
	for _, pair in pairs do
		table.insert(parts, pair[1] .. "-" .. pair[2])
	end
	return "pairs {" .. table.concat(parts, ", ") .. "} solo {" .. table.concat(solo, ", ") .. "}"
end

local function pairing(sites: { Site }, row: Row): Pairing
	local got = Mirror.mirrorPairs(sites, v3(row.planePoint), v3(row.normal), row.centerTolerance, row.maximumMismatch)
	if not got.ok then
		error(row.name .. ": " .. got.reason, 2)
	end
	return got.value
end

test("mirrorPairs matches every golden row, in either site order", function()
	for _, row in Golden.mirrorPairs do
		local sites: { Site } = {}
		for _, s in row.sites do
			table.insert(sites, { id = s.id, position = v3(s.position), compatibility = s.compatibility })
		end
		local want = expected(row.pairs, row.solo)
		local got = pairing(sites, row)
		eq(describe(got), want, row.name)
		for _, pair in got.pairs do
			if pair.left == pair.right then
				error(row.name .. ": self-pair " .. pair.left)
			end
		end
		local reversed: { Site } = {}
		for i = #sites, 1, -1 do
			table.insert(reversed, sites[i])
		end
		if row.orderIndependent then
			eq(describe(pairing(reversed, row)), want, row.name .. " reversed")
		end
	end
end)

-- the least total cost over every assignment of n rows to distinct columns, by brute force
local function bruteForce(costs: { { number } }, columns: number): number
	local best = math.huge
	local used: { [number]: boolean } = {}
	local function walk(i: number, total: number)
		if i > #costs then
			best = math.min(best, total)
			return
		end
		for j = 1, columns do
			if used[j] == nil then
				used[j] = true
				walk(i + 1, total + costs[i][j])
				used[j] = nil
			end
		end
	end
	walk(1, 0)
	return best
end

test("the Hungarian reaches the brute-force optimum", function()
	local matrices: { { { number } } } = {
		{ { 4, 1, 3 }, { 2, 0, 5 }, { 3, 2, 2 } },
		{ { 7, 3, 9, 1 }, { 2, 8, 4, 6 } },
		{ { 1, 1 }, { 1, 1 } },
		{ { 0.5, 2.25, 9 }, { 3, 0.75, 1.5 }, { 8, 6, 0.25 } },
	}
	for k, costs in matrices do
		local columns = #costs[1]
		local got = Assignment.hungarian(costs, columns)
		if not got.ok then
			error("matrix " .. k .. ": " .. got.reason)
		end
		local total, seen = 0, {}
		for i, j in got.value do
			if seen[j] ~= nil then
				error("matrix " .. k .. ": column used twice")
			end
			seen[j] = true
			total += costs[i][j]
		end
		eq(total, bruteForce(costs, columns), "matrix " .. k .. " total")
	end
	-- an exact tie goes to the lower column
	local tie = Assignment.hungarian({ { 1, 1 }, { 1, 1 } }, 2)
	if tie.ok then
		eq(tie.value[1], 1, "tie row 1")
		eq(tie.value[2], 2, "tie row 2")
	end
end)

test("solveOptional leaves a row unassigned rather than take a forbidden or dear edge", function()
	local F = Assignment.FORBIDDEN
	local got = Assignment.solveOptional({ { F, F }, { 0.5, 3 } }, 2, 1)
	if not got.ok then
		error(got.reason)
	end
	eq(got.value[1], nil, "row 1 has only forbidden edges")
	eq(got.value[2], 1, "row 2 takes its cheap edge")
	local none = Assignment.solveOptional({ {}, {} }, 0, 1)
	if not none.ok then
		error(none.reason)
	end
	eq(next(none.value), nil, "no columns, no assignment")
end)

test("the explicit failures", function()
	local plane, normal = Vec.new(0, 0, 0), Vec.new(1, 0, 0)
	local twice: { Site } = {
		{ id = "a", position = Vec.new(-1, 0, 0), compatibility = "head" },
		{ id = "a", position = Vec.new(1, 0, 0), compatibility = "head" },
	}
	local dup = Mirror.mirrorPairs(twice, plane, normal, 1e-5, 2)
	if dup.ok then
		error("duplicate ids gave a pairing")
	end
	eq(dup.reason, ShowNames.Reason.InvalidInput, "duplicate reason")
	eq(Mirror.mirrorPairs({}, plane, Vec.new(0, 0, 0), 1e-5, 2).ok, false, "zero normal")
	eq(Mirror.mirrorPairs({}, plane, normal, -1, 2).ok, false, "negative center tolerance")
	eq(Mirror.mirrorPairs({}, plane, normal, 1e-5, 0).ok, false, "zero mismatch")
	eq(Assignment.hungarian({ { 1 }, { 2 } }, 1).ok, false, "more rows than columns")
	eq(Assignment.hungarian({ { 1, 2 }, { 3 } }, 2).ok, false, "ragged")
	eq(Assignment.solveOptional({ { -1 } }, 1, 1).ok, false, "negative cost")
end)

test("the modules are frozen", function()
	eq(table.isfrozen(Mirror), true, "Mirror frozen")
	eq(table.isfrozen(Assignment), true, "Assignment frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " show mirror test(s) failed: " .. table.concat(failed, "; "))
end
