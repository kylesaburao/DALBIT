--!strict
-- Offline tests for the Seoul 2100 stadium's haze plan (studio/club/client/StadiumHazePlan.luau, brief 44 answers 6 and
-- 8) on the real generated data, studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau, and the house Kit's
-- Kit.ShowVenues.hanmadang.Haze. It checks: the Kit entry carries every value StadiumHaze reads, thin under thick; the
-- cells tile the floor annulus (Cells times Bands boxes, their areas summing to the annulus's, each centre inside it at
-- half Height over the floor in world studs, each band's chords meeting at its outer radius, a wedge at plan azimuth 90
-- degrees on world -Z); the rates sum to density times the floor and keep the live puffs in ECLIPSE's order; the level's
-- target holds energy to 0..1 (nil and NaN 0); advance eases toward it without passing it, steps only when the step
-- changes, holds at dt 0 and jumps at Fade 0; a drop's swell (brief 51 items 28 and 71) shows at once over the eased
-- level and never past the thick haze (brief 50's half density, Steps); density and transparency run thin to thick over the steps; a floor that
-- isn't an annulus, or no bands, gives no cells; the tone runs from the base toward the wash in steps, says when it moved
-- and goes back with no wash. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/stadium_haze.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local StadiumHazePlan = require("../../client/StadiumHazePlan")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

local TOL = 1e-6
local TURN = 2 * math.pi
local HALF = 1 / 2
-- ECLIPSE's white mist's live puffs (Kit.Detail.HAZE_MIST_DENSITY's comment: about 150 over its ~11,000 square studs):
-- the stadium's live puffs stay within an order of magnitude of it either way
local ECLIPSE_ALIVE = 150
local ORDER = 10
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

local function near(a: number, b: number, what: string, tol: number?)
	if math.abs(a - b) > (if tol ~= nil then tol else TOL) then
		error(string.format("%s: expected %.12g, got %.12g", what, b, a), 2)
	end
end

local H = Kit.ShowVenues.hanmadang.Haze
local F = SeoulPlan.Production.Spots.Floor
local ANNULUS = math.pi * (F.OuterR * F.OuterR - F.InnerR * F.InnerR)

-- a copy of the Haze values with some replaced
local function with(over: { [string]: number }): StadiumHazePlan.Input
	local out = table.clone(H)
	for k, v in over do
		out[k] = v
	end
	return out
end

-- the real plan with its floor's radii replaced (the rest of the plan shared, read-only)
local function floorOf(inner: number, outer: number): StadiumHazePlan.PlanInput
	local floor = table.clone(F)
	floor.InnerR, floor.OuterR = inner, outer
	local spots = table.clone(SeoulPlan.Production.Spots)
	spots.Floor = floor
	local production = table.clone(SeoulPlan.Production)
	production.Spots = spots
	local plan = table.clone(SeoulPlan)
	plan.Production = production
	return plan
end

test("the Kit entry carries every value, thin under thick", function()
	for _, key in
		{
			"Height",
			"Cells",
			"Bands",
			"ThinDensity",
			"ThickDensity",
			"ThinT",
			"ThickT",
			"Size",
			"LifeMin",
			"LifeMax",
			"Drift",
			"Spin",
			"PuffFade",
			"Brightness",
			"Emission",
			"Influence",
			"Fade",
			"Steps",
		}
	do
		eq(type(H[key]), "number", key)
	end
	eq(type(H.Texture), "string", "Texture")
	eq(H.Texture, Kit.Detail.HAZE_TEXTURE, "Texture is ECLIPSE's haze's")
	eq(H.Color, Kit.LightColorLed, "Color is ECLIPSE's mist's")
	assert(H.ThickDensity > H.ThinDensity, "thick denser than thin")
	assert(H.ThickT < H.ThinT, "thick less transparent than thin")
	assert(H.LifeMax >= H.LifeMin and H.LifeMin > 0, "life range")
	assert(H.Fade > 0 and H.Steps >= 1, "eases in steps")
end)

test("the cells tile the floor annulus", function()
	local cells = StadiumHazePlan.cells(SeoulPlan, H)
	eq(#cells, H.Cells * H.Bands, "cells")
	local sum, floorY = 0, SeoulPlan.Root.z + F.Z
	local depth = (F.OuterR - F.InnerR) / H.Bands
	for i, cell in cells do
		sum += cell.area
		local dx, dy = cell.centre.x - F.Centre.x, -cell.centre.z - F.Centre.y
		local r = math.sqrt(dx * dx + dy * dy)
		assert(r > F.InnerR and r < F.OuterR, "cell " .. i .. " centre inside the annulus")
		near(cell.centre.y, floorY + H.Height * HALF, "cell " .. i .. " height")
		near(cell.size.y, H.Height, "cell " .. i .. " box height")
		near(cell.size.x, depth, "cell " .. i .. " band depth")
		near(math.atan2(dy, dx) % TURN, cell.yaw % TURN, "cell " .. i .. " faces out along its yaw")
		-- its band's outer radius: neighbouring chords meet there
		local b = math.floor((i - 1) / H.Cells) + 1
		local outer = F.InnerR + b * depth
		near(cell.size.z, 2 * outer * math.sin(TURN / H.Cells * HALF), "cell " .. i .. " chord")
	end
	near(sum, ANNULUS, "areas sum to the annulus", 1e-3)
end)

test("a wedge at plan azimuth 90 degrees lies on world -Z", function()
	local cells = StadiumHazePlan.cells(SeoulPlan, with({ Cells = 4, Bands = 1 }))
	-- 4 wedges: their middles at 45, 135, 225 and 315 degrees; the first two are on plan +y, world -Z
	assert(cells[1].centre.z < -F.Centre.y and cells[2].centre.z < -F.Centre.y, "plan +y is world -Z")
	assert(cells[1].centre.x > F.Centre.x and cells[2].centre.x < F.Centre.x, "plan x is world X")
	near(cells[1].yaw, TURN / 8, "first yaw")
end)

test("rates sum to density times the floor, live puffs in ECLIPSE's order", function()
	local cells = StadiumHazePlan.cells(SeoulPlan, H)
	local meanLife = (H.LifeMin + H.LifeMax) * HALF
	for _, step in { 0, H.Steps } do
		local d, rate = StadiumHazePlan.density(H, step), 0
		for _, cell in cells do
			rate += d * cell.area
		end
		near(rate, d * ANNULUS, "rate at step " .. step, 1e-6)
		local alive = rate * meanLife
		assert(
			alive > ECLIPSE_ALIVE / ORDER and alive < ECLIPSE_ALIVE * ORDER,
			string.format("live puffs at step %d: %.0f", step, alive)
		)
	end
end)

test("the target holds energy to 0..1, nil and NaN at 0", function()
	eq(StadiumHazePlan.target(nil), 0, "nil")
	eq(StadiumHazePlan.target(0 / 0), 0, "NaN")
	eq(StadiumHazePlan.target(-1), 0, "below")
	eq(StadiumHazePlan.target(2), 1, "above")
	eq(StadiumHazePlan.target(0.25), 0.25, "inside")
end)

test("advance eases toward the target, never past it, stepping only on a change", function()
	local s = StadiumHazePlan.newLevel()
	eq(s.level, 0, "starts thin")
	eq(s.step, 0, "starts at step 0")
	eq(StadiumHazePlan.advance(s, H, 1, 0), false, "dt 0 holds")
	eq(s.level, 0, "dt 0 level")
	local tiny = H.Fade / (H.Steps * ORDER * ORDER)
	eq(StadiumHazePlan.advance(s, H, 1, tiny), false, "a sliver of a step keeps the step")
	local last, changes = s.level, 0
	for _ = 1, 600 do
		if StadiumHazePlan.advance(s, H, 1, H.Fade / ORDER) then
			changes += 1
		end
		assert(s.level >= last and s.level <= 1, "rises without passing the target")
		last = s.level
	end
	eq(s.step, H.Steps, "reaches thick")
	assert(changes <= H.Steps, "one change a step at most")
	-- a huge dt lands on the target, never past it
	StadiumHazePlan.advance(s, H, 0.5, 1e9)
	near(s.level, 0.5, "huge dt lands")
	-- no music: back toward thin
	StadiumHazePlan.advance(s, H, nil, H.Fade)
	assert(s.level < 0.5 and s.level > 0, "nil eases toward thin")
	-- Fade 0 jumps
	StadiumHazePlan.advance(s, with({ Fade = 0 }), 1, 0)
	eq(s.level, 1, "Fade 0 jumps")
	eq(s.step, H.Steps, "Fade 0 step")
end)

test("the swell shows over the eased level, never past the thick haze", function()
	local s = StadiumHazePlan.newLevel()
	StadiumHazePlan.advance(s, H, 0, 0, 1)
	eq(s.step, H.Steps, "a full swell is the thick haze at once")
	eq(s.level, 0, "the eased level stays the energy's")
	StadiumHazePlan.advance(s, H, 0, 0, 2)
	eq(s.step, H.Steps, "a swell over 1 stays at the thick haze")
	StadiumHazePlan.advance(s, H, 0, 0, 0)
	eq(s.step, 0, "the swell gone, the energy's level shows")
	StadiumHazePlan.advance(s, with({ Fade = 0 }), 1, 0, 0.25)
	eq(s.step, H.Steps, "the energy over the swell wins")
	StadiumHazePlan.advance(s, with({ Fade = 0 }), 0, 0, nil)
	eq(s.step, 0, "nil swell is none")
end)

test("density and transparency run thin to thick over the steps", function()
	near(StadiumHazePlan.density(H, 0), H.ThinDensity, "thin density")
	near(StadiumHazePlan.density(H, H.Steps), H.ThickDensity, "thick density")
	near(StadiumHazePlan.density(H, H.Steps / 2), (H.ThinDensity + H.ThickDensity) * HALF, "middle density")
	near(StadiumHazePlan.transparency(H, 0), H.ThinT, "thin transparency")
	near(StadiumHazePlan.transparency(H, H.Steps), H.ThickT, "thick transparency")
	near(StadiumHazePlan.transparency(H, H.Steps * 2), H.ThickT, "held at thick")
end)

test("a floor that isn't an annulus, or no bands, gives no cells", function()
	eq(#StadiumHazePlan.cells(floorOf(F.OuterR, F.InnerR), H), 0, "outer under inner")
	eq(#StadiumHazePlan.cells(floorOf(-1, F.OuterR), H), 0, "inner below 0")
	eq(#StadiumHazePlan.cells(SeoulPlan, with({ Bands = 0 })), 0, "no bands")
	eq(#StadiumHazePlan.cells(SeoulPlan, with({ Cells = 0 })), 0, "no cells")
	eq(#StadiumHazePlan.cells(SeoulPlan, with({ Height = 0 })), 0, "no height")
end)

test("the tone runs from the base toward the wash in steps, and back with no wash", function()
	local STEPS, SHARE = 10, 0.9
	local base = { x = 1, y = 1, z = 1 }
	local wash = { x = 0, y = 0.5, z = 1 }
	local out = { x = -1, y = -1, z = -1 }
	eq(StadiumHazePlan.tone(out, base, nil, SHARE, STEPS), true, "the first tone lands")
	eq(out.x, 1, "no wash: the base")
	eq(StadiumHazePlan.tone(out, base, nil, SHARE, STEPS), false, "the same tone isn't a change")
	eq(StadiumHazePlan.tone(out, base, wash, SHARE, STEPS), true, "a wash moves it")
	eq(out.x, 0.1, "toned by the share, in steps")
	eq(out.y, 0.6, "each channel its own")
	eq(out.z, 1, "a channel the wash shares stays")
	eq(
		StadiumHazePlan.tone(out, base, { x = 0.01, y = 0.5, z = 1 }, SHARE, STEPS),
		false,
		"under a step isn't a change"
	)
	eq(StadiumHazePlan.tone(out, base, nil, SHARE, STEPS), true, "the wash gone moves it back")
	eq(out.x, 1, "to the base")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("stadium_haze: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
