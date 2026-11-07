--!strict
-- Offline tests for the Seoul 2100 stadium's blasts plan (studio/club/client/StadiumBlastsPlan.luau, brief 46 item 37) on
-- the real generated data, studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau, and the house Kit's
-- Kit.ShowVenues.hanmadang.Blasts. It checks: a jet per Reveal and Haze row, ids in Azimuth order round the bowl; a stage
-- jet on the parapet at its row's azimuth, a pylon jet over its cabinet, in the world's mapping, and each clear of every
-- DJ counter; the three rings' radii from the Head rows; a column about 30 studs high; the confetti's wedges under the
-- rings, its speed landing in Land seconds, its rates summing to Density times the bands; the fog at about three times
-- ECLIPSE's puff size; ECLIPSE's values untouched by the merges; and the puff counts. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/stadium_blasts.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local ClubBlastsConfig = require("../../client/ClubBlastsConfig")
local RoomNames = require("../../client/Show/RoomNames")
local StadiumBlastsPlan = require("../../client/StadiumBlastsPlan")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

local TOL = 1e-6
local STAGE_JETS, PYLON_JETS, RING_COUNT = 10, 8, 3
-- the briefed look (brief 46 item 37's answers), each as a range: "about"
local COLUMN_MIN, COLUMN_MAX = 25, 35
local FOG_TIMES_MIN, FOG_TIMES_MAX = 2.5, 3.5
local B = Kit.ShowVenues.hanmadang.Blasts
local P = SeoulPlan.Production
local C = P.Spots.Floor.Centre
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

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(string.format("%s: expected %.9g, got %.9g", what, b, a), 2)
	end
end

local function rowsOf(family: string): { [string]: typeof(P.Fixtures[1]) }
	local out = {}
	for _, row in P.Fixtures do
		if row.Family == family then
			out[row.BindingKey] = row
		end
	end
	return out
end

local LIFT = ClubBlastsConfig.Co2.Height
local JETS = StadiumBlastsPlan.jets(SeoulPlan, B, LIFT)

test("a jet per Reveal and Haze row, ids in Azimuth order, and SeoulRoom's event rows", function()
	eq(#JETS, STAGE_JETS + PYLON_JETS, "jets")
	local ids = StadiumBlastsPlan.jetIds(SeoulPlan)
	eq(#ids, #JETS, "ids")
	local byId = {}
	for _, row in P.Fixtures do
		byId[row.BindingKey] = row
	end
	local last = -1
	for i, id in ids do
		eq(JETS[i].id, id, "jet " .. i)
		local row = byId[id]
		assert(row.Family == P.Names.Family.Reveal or row.Family == P.Names.Family.Haze, id .. " family")
		assert(row.Azimuth >= last, id .. " out of azimuth order")
		last = row.Azimuth
	end
	local emitters = StadiumBlastsPlan.emitters(SeoulPlan)
	local F = RoomNames.EventFamily
	eq(#emitters[F.Jets], #ids, "jets row")
	eq(#emitters[F.Confetti], 1, "confetti row")
	eq(emitters[F.Sparks], nil, "no sparks")
end)

test("a stage jet stands on the parapet at its row's azimuth; a pylon jet over its cabinet", function()
	local reveal, haze = rowsOf(P.Names.Family.Reveal), rowsOf(P.Names.Family.Haze)
	local stage, pylon = 0, 0
	for _, jet in JETS do
		local x, y, z = jet.at.x, -jet.at.z, jet.at.y - SeoulPlan.Root.z
		local row = reveal[jet.id]
		if row ~= nil then
			stage += 1
			near(math.sqrt((x - C.x) ^ 2 + (y - C.y) ^ 2), B.ParapetR, jet.id .. " radius")
			near(z, B.ParapetTop + LIFT, jet.id .. " height")
			-- beside its reveal row, on the same bearing from the centre
			local gap = math.sqrt((x - row.Position.x) ^ 2 + (y - row.Position.y) ^ 2)
			assert(gap < P.Spots.Floor.InnerR - B.ParapetR + 1, jet.id .. " is off its row's azimuth")
		else
			local cabinet = haze[jet.id]
			assert(cabinet ~= nil, jet.id .. " has no row")
			pylon += 1
			near(x, cabinet.Position.x, jet.id .. " x")
			near(y, cabinet.Position.y, jet.id .. " y")
			near(z, cabinet.Position.z + LIFT, jet.id .. " height")
		end
	end
	eq(stage, STAGE_JETS, "stage jets")
	eq(pylon, PYLON_JETS, "pylon jets")
	assert(B.ParapetR < P.Spots.Floor.InnerR, "the parapet stands inside the stage's rim")
end)

test("every jet stands clear of every DJ counter's stand, by more than the jet is wide at its nozzle", function()
	for _, jet in JETS do
		for _, counter in P.Spots.Counters do
			local s = counter.Stand
			local gap = math.sqrt((jet.at.x - s.x) ^ 2 + (-jet.at.z - s.y) ^ 2)
			assert(gap > B.Co2.Size[1], jet.id .. " against " .. counter.Id .. ": " .. gap)
		end
	end
end)

test("the three rings' radii come from their Head rows, inside out", function()
	local rings = StadiumBlastsPlan.rings(SeoulPlan)
	eq(#rings, RING_COUNT, "rings")
	for i = 2, #rings do
		assert(rings[i].radius > rings[i - 1].radius, "ring " .. i .. " order")
	end
end)

test("the jets' merge takes Speed, Size, Rate and Brightness from Kit; the column is about 30 studs high", function()
	local co2 = StadiumBlastsPlan.co2(ClubBlastsConfig.Co2, B)
	eq(co2.Speed, B.Co2.Speed, "speed")
	eq(co2.Size, B.Co2.Size, "size")
	eq(co2.Rate, B.Co2.Rate, "rate")
	eq(co2.Brightness, B.Co2.Brightness, "brightness")
	eq(co2.Drag, ClubBlastsConfig.Co2.Drag, "drag")
	eq(ClubBlastsConfig.Co2.Speed[1] ~= co2.Speed[1], true, "ECLIPSE's speed is its own")
	eq(ClubBlastsConfig.Co2.Rate ~= co2.Rate, true, "ECLIPSE's rate is its own")
	eq(ClubBlastsConfig.Co2.Brightness ~= co2.Brightness, true, "ECLIPSE's brightness is its own")
	-- under Drag a puff rises speed / Drag * (1 - exp(-Drag * life))
	local middle = (co2.Speed[1] + co2.Speed[2]) / 2
	local life = (co2.Life[1] + co2.Life[2]) / 2
	local column = middle / co2.Drag * (1 - math.exp(-co2.Drag * life))
	assert(column >= COLUMN_MIN and column <= COLUMN_MAX, "column " .. column)
end)

test("the confetti: wedges under the rings, Land seconds at the middle speed, rates of Density", function()
	local cfg = ClubBlastsConfig.Confetti
	local confetti = StadiumBlastsPlan.confetti(SeoulPlan, cfg, B)
	local rings = StadiumBlastsPlan.rings(SeoulPlan)
	local falls = StadiumBlastsPlan.falls(SeoulPlan, cfg, B)
	local W = B.Confetti
	eq(#falls, #rings * W.Wedges, "wedges")
	eq(confetti.Size, W.Size, "size")
	eq(confetti.Rate, cfg.Rate, "ECLIPSE's other values")
	assert(cfg.Size ~= W.Size, "ECLIPSE's size is its own")
	local middle = (confetti.Speed[1] + confetti.Speed[2]) / 2
	local lowest = rings[1].z - W.BelowRing - P.Spots.Floor.Z
	for _, ring in rings do
		lowest = math.min(lowest, ring.z - W.BelowRing - P.Spots.Floor.Z)
	end
	near(middle * W.Land, lowest, "falls the height in Land")
	local total = 0
	for k, f in falls do
		eq(f.life, W.Land, "life")
		total += f.rate
		local ring = rings[math.floor((k - 1) / W.Wedges) + 1]
		local r = math.sqrt((f.centre.x - C.x) ^ 2 + (-f.centre.z - C.y) ^ 2)
		near(r, ring.radius, "wedge " .. k .. " radius")
		near(f.centre.y, SeoulPlan.Root.z + ring.z - W.BelowRing + cfg.Depth / 2, "wedge " .. k .. " height")
		near(f.size.y, cfg.Depth, "wedge " .. k .. " depth")
		near(f.size.x, W.BandWidth, "wedge " .. k .. " width")
	end
	local band = 0
	for _, ring in rings do
		band += 2 * math.pi * ring.radius * W.BandWidth
	end
	near(total, W.Density * band, "rates")
end)

test("the fog is about three times ECLIPSE's puff; puff counts", function()
	local times = B.Fog.Size / Kit.Detail.HAZE_SIZE
	assert(times >= FOG_TIMES_MIN and times <= FOG_TIMES_MAX, "fog size " .. times)
	eq(StadiumBlastsPlan.puffCount(24, 2, false, 1), 24, "a puff")
	eq(StadiumBlastsPlan.puffCount(24, 2, true, 1), 48, "a peak's")
	eq(StadiumBlastsPlan.puffCount(24, 2, false, 0.5), 12, "at a share")
	eq(StadiumBlastsPlan.puffCount(1, 1, false, 0.01), 1, "at least one")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("stadium_blasts: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
