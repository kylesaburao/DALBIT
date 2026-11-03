--!strict
-- The show core's mirror pairing (brief 41 item 5): pairs each fixture with its mirror image across an authored
-- plane, a port of the archive's reference/psc/topology.py mirror_pairs (docs/07-moving-head-solvers.md, the Mirror
-- generator; invariant A02).
--
-- Sites are taken in stable id order and split by signed distance to the plane: beyond -centerTolerance one side,
-- beyond +centerTolerance the other, and in between solo (a center fixture never pairs, so an odd count leaves one
-- solo). Each side-one site's reflection is matched against the side-two sites by the exact minimum-cost assignment
-- (Assignment.solveOptional), where a pair costs the distance between the reflection and its partner and is allowed
-- only for equal compatibility within maximumMismatch; a site with no allowed partner stays solo. Exact ties go to
-- the partner earlier in id order. The two sides never share a site, so a fixture never pairs with itself.
-- Geometry comes from the whole manifest, never the streamed subset.
--
-- API:
--   Mirror.mirrorPairs(sites, planePoint, normal, centerTolerance, maximumMismatch) -> Outcome<Pairing>
--       pairs sorted by (left, right), solo ids sorted; InvalidInput for duplicate ids, a zero or non-finite normal,
--       a negative centerTolerance or a non-positive maximumMismatch.
-- Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames, Vec, Aim and Assignment.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Mirror. Mirror of studio/club/client/Show/Mirror.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Vec = require("./Vec")
local Aim = require("./Aim")
local Assignment = require("./Assignment")

type Vec3 = ShowTypes.Vec3
type Outcome<T> = ShowTypes.Outcome<T>

-- a fixture to pair: its stable id, its position, and its compatibility class (only equal classes pair)
export type Site = { id: string, position: Vec3, compatibility: string }

-- left is the site on the normal's negative side, right its partner on the positive side
export type Pair = { left: string, right: string }

export type Pairing = { pairs: { Pair }, solo: { string } }

local REASON = ShowNames.Reason

local Mirror = {}

-- the margin a pair's distance may exceed maximumMismatch by and still be preferred to staying solo (the reference's
-- unassigned cost is maximumMismatch plus this)
Mirror.UNASSIGNED_MARGIN = 1e-6

local function sortedById(sites: { Site }): { Site }?
	local seen: { [string]: boolean } = {}
	local out: { Site } = table.create(#sites)
	for _, site in sites do
		if seen[site.id] ~= nil then
			return nil
		end
		seen[site.id] = true
		table.insert(out, site)
	end
	table.sort(out, function(a: Site, b: Site): boolean
		return a.id < b.id
	end)
	return out
end

-- the allowed cost of pairing each left site with each right site, FORBIDDEN where not allowed
local function costMatrix(left: { Site }, right: { Site }, planePoint: Vec3, n: Vec3, maximumMismatch: number)
	local costs: { { number } } = table.create(#left)
	for i, a in left do
		local reflected = Aim.reflect(a.position, planePoint, n)
		local row: { number } = table.create(#right, Assignment.FORBIDDEN)
		if reflected.ok then
			for j, b in right do
				local d = Vec.norm(Vec.sub(reflected.value, b.position))
				if a.compatibility == b.compatibility and d <= maximumMismatch then
					row[j] = d
				end
			end
		end
		costs[i] = row
	end
	return costs
end

function Mirror.mirrorPairs(
	sites: { Site },
	planePoint: Vec3,
	normal: Vec3,
	centerTolerance: number,
	maximumMismatch: number
): Outcome<Pairing>
	local ordered = sortedById(sites)
	local n = Vec.unit(normal)
	local valid = Vec.finite(centerTolerance) and centerTolerance >= 0 and Vec.finite(maximumMismatch)
	if ordered == nil or n == nil or not valid or maximumMismatch <= 0 or not Vec.isFinite(planePoint) then
		return { ok = false, reason = REASON.InvalidInput }
	end
	local left: { Site }, right: { Site }, solo: { string } = {}, {}, {}
	for _, site in ordered do
		if not Vec.isFinite(site.position) then
			return { ok = false, reason = REASON.InvalidInput }
		end
		local d = Vec.dot(Vec.sub(site.position, planePoint), n)
		if d < -centerTolerance then
			table.insert(left, site)
		elseif d > centerTolerance then
			table.insert(right, site)
		else
			table.insert(solo, site.id)
		end
	end
	local selected = Assignment.solveOptional(
		costMatrix(left, right, planePoint, n, maximumMismatch),
		#right,
		maximumMismatch + Mirror.UNASSIGNED_MARGIN
	)
	if not selected.ok then
		return { ok = false, reason = selected.reason }
	end
	local used: { [number]: boolean } = {}
	local matched: { Pair } = {}
	for i, a in left do
		local j = selected.value[i]
		if j == nil then
			table.insert(solo, a.id)
		else
			used[j] = true
			table.insert(matched, { left = a.id, right = right[j].id })
		end
	end
	for j, b in right do
		if used[j] == nil then
			table.insert(solo, b.id)
		end
	end
	table.sort(matched, function(a: Pair, b: Pair): boolean
		return a.left < b.left or (a.left == b.left and a.right < b.right)
	end)
	table.sort(solo)
	return { ok = true, value = { pairs = matched, solo = solo } }
end

return table.freeze(Mirror)
