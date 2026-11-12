--!strict
-- Offline tests for the stadium's DJ front lights' stands (the pure module studio/club/client/StadiumDjStands.luau) on the
-- real plan (ReplicatedStorage.DalbitShared.SeoulShowPlan's Production.Spots) and the stage's facet count
-- (studio/context/seoul_stadium_dims.py's STAGE_FACETS, read from its text). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_dj_stands.luau studio/context/seoul_stadium_dims.py
-- It checks: every stand's front light, on the counter facet whose middle is nearest the stand's bearing (as
-- seoul_stadium_djgear's _counter places it), maps back to that stand at any radius; no two stands of the plan share a
-- facet; a world point's plan x and y; the part each light takes for a stage; spotsOf's checks.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local dimsSrc = ...
local SeoulShowPlan = require("../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local StadiumDjStands = require("../client/StadiumDjStands")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local success, err = pcall(fn)
	if success then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local SPOTS = SeoulShowPlan.Production.Spots
local FACETS = assert(tonumber(string.match(dimsSrc, "\nSTAGE_FACETS%s*=%s*(%d+)")), "STAGE_FACETS in the dims")
local FACET = 2 * math.pi / FACETS
-- radii, as shares of a stand's own, the light's part may stand at: the counter's cabinet is outside the stands
local RADII = { 1, 1.25, 1.5 }

local spots = assert(StadiumDjStands.spotsOf(SeoulShowPlan), "the plan's spots")
local centre = SPOTS.Floor.Centre

-- the facet holding a bearing: the set's Facing (plan degrees) is a facet vertex
local function facetOf(bearing: number, facing: number): number
	return math.floor((bearing - math.rad(facing)) / FACET)
end

test("each stand's light, on the facet nearest its bearing, maps back to its stand at any radius", function()
	for _, set in SPOTS.Sets do
		for i, p in set.Stands do
			local dx, dy = p.x - centre.x, p.y - centre.y
			local bearing, r = math.atan2(dy, dx), math.sqrt(dx * dx + dy * dy)
			local mid = math.rad(set.Facing) + (facetOf(bearing, set.Facing) + 0.5) * FACET
			for _, share in RADII do
				local s, stand = StadiumDjStands.standAt(
					centre.x + share * r * math.cos(mid),
					centre.y + share * r * math.sin(mid),
					spots
				)
				eq(s, set.Set, `set {set.Set} stand {i}'s light: its set`)
				eq(stand, i, `set {set.Set} stand {i}'s light: its stand`)
			end
		end
	end
end)

test("no two stands share a facet, so each light has one stand", function()
	local seen: { [number]: boolean } = {}
	local count = 0
	for _, set in SPOTS.Sets do
		for _, p in set.Stands do
			local bearing = math.atan2(p.y - centre.y, p.x - centre.x)
			local facet = (facetOf(bearing, 0)) % FACETS
			eq(seen[facet], nil, `facet {facet} holds one stand`)
			seen[facet] = true
			count += 1
		end
	end
	eq(count > 0, true, "the plan has stands")
end)

test("a world point's plan x and y: x across, y the world's -Z", function()
	local x, y = StadiumDjStands.planXY(12, 34)
	eq(x, 12, "x")
	eq(y, -34, "y")
end)

test("a light's part: Play at the stage's stand, Dark at another stand there, Idle at the other set", function()
	local ROLE = StadiumDjStands.ROLE
	eq(StadiumDjStands.role(1, 2, 1, 2), ROLE.Play, "the stand playing")
	eq(StadiumDjStands.role(1, 3, 1, 2), ROLE.Dark, "another stand at the set")
	eq(StadiumDjStands.role(2, 2, 1, 2), ROLE.Idle, "the same stand at the other set")
	eq(StadiumDjStands.role(2, 1, 1, 2), ROLE.Idle, "another stand at the other set")
	-- a player DJ between stands 2 and 3 (brief 61 item 148): both play, the set's others are dark, the other set idles
	local held = { 2, 3 }
	eq(StadiumDjStands.roleAmong(1, 2, 1, held), ROLE.Play, "the first stand held")
	eq(StadiumDjStands.roleAmong(1, 3, 1, held), ROLE.Play, "the second stand held")
	eq(StadiumDjStands.roleAmong(1, 1, 1, held), ROLE.Dark, "a stand beside them")
	eq(StadiumDjStands.roleAmong(2, 2, 1, held), ROLE.Idle, "the other set")
	eq(StadiumDjStands.roleAmong(1, 2, 1, { 2 }), StadiumDjStands.role(1, 2, 1, 2), "one stand: role's part")
end)

test("spotsOf: nil without a plan, its Spots, Sets or Floor's Centre; no stand with no set", function()
	eq(StadiumDjStands.spotsOf(nil), nil, "no plan")
	eq(StadiumDjStands.spotsOf({ Production = nil }), nil, "no Production")
	eq(StadiumDjStands.spotsOf({ Production = { Spots = nil } }), nil, "no Spots")
	eq(StadiumDjStands.spotsOf({ Production = { Spots = { Sets = {}, Floor = nil } } }), nil, "no Floor")
	eq(
		StadiumDjStands.spotsOf({ Production = { Spots = { Sets = nil, Floor = { Centre = centre } } } }),
		nil,
		"no Sets"
	)
	local empty =
		assert(StadiumDjStands.spotsOf({ Production = { Spots = { Sets = {}, Floor = { Centre = centre } } } }))
	local s, stand = StadiumDjStands.standAt(centre.x + 1, centre.y, empty)
	eq(s, nil, "no set")
	eq(stand, nil, "no stand")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("stadium_dj_stands: " .. table.concat(failed, ", "))
end
print("DONE ALL PASS")
