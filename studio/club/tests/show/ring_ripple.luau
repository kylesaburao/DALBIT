--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/ring_ripple.luau kit studio/npc/tests/kit.luau
-- The rings' ripple's maths (RingRipple, brief 46 item 77), on Kit's Ripple, the real plan's rings and the real tracks: a bar's rate
-- at the two ends; the phase continuous at every bar boundary of every stadium track, across its energy changes; the same
-- drops on a seek, in any order and on a curve built apart (a late join); the envelope 0 before the first downbeat and at
-- the grid's end, 1 mid-song; a nil curve (reduce motion, no track) all 0; the rings' order by radius and the lag; the drop's
-- range; the slew, and the wave never meeting its cap; the head's tilt holding its floor crossing; the laser's pitch holding
-- its wall crossing; a member's ends landing at sampled drops.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local ClubBeat = require("../../client/ClubBeat")
local RingRipple = require("../../client/RingRipple")
local TrackData = require("../../client/Show/TrackData")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

local EPS = 1e-6
local passed, failed = 0, 0

local function test(name: string, f: () -> ())
	local ok, err = pcall(function(): unknown
		f()
		return nil
	end)
	print((if ok then "PASS " else "FAIL ") .. name .. (if ok then "" else ": " .. tostring(err)))
	if ok then
		passed += 1
	else
		failed += 1
	end
end

local function must(ok: boolean)
	assert(ok, "a check failed")
end

local venue = Kit.ShowVenues.hanmadang
local V: RingRipple.Values = venue.Ripple
local RINGS: { RingRipple.Ring } = {}
for _, row in SeoulPlan.Production.Rings do
	table.insert(RINGS, { Id = row.Id, InnerR = row.InnerR, OuterR = row.OuterR })
end
local source = ClubBeat.new({
	venue = venue.Id,
	tracks = TrackData,
	tempo = {},
	beatsPerBar = Kit.ClubLife.BarBeats,
	params = { energyStep = venue.Beat.EnergyStep, maxLate = venue.Beat.MaxLate, accent = nil },
	cuesOf = function(_: string): { ClubBeat.Cue }?
		return {}
	end,
})

local function trackOf(key: string): ClubBeat.Track
	local track = source:track(key)
	assert(track ~= nil, key)
	return track
end

local function curveOf(key: string): RingRipple.Curve
	local curve, why = RingRipple.curveOf(trackOf(key), V)
	assert(curve ~= nil, why)
	return curve
end

-- every track with an analysis: the stadium's list and ECLIPSE's set it also plays
local TRACKS: { string } = {}
for key in TrackData do
	table.insert(TRACKS, key)
end
table.sort(TRACKS)
local ORDER = RingRipple.order(RINGS)

test("a bar's rate runs from the calm end to the high end with the energy", function()
	must(RingRipple.rate(V, V.EnergyCalm) == 1 / V.CalmBarsPerCycle)
	must(RingRipple.rate(V, V.EnergyHigh) == 1 / V.HighBarsPerCycle)
	must(RingRipple.rate(V, V.EnergyCalm - 1) == 1 / V.CalmBarsPerCycle)
	must(RingRipple.rate(V, 1) == 1 / V.HighBarsPerCycle)
	local mid = RingRipple.rate(V, (V.EnergyCalm + V.EnergyHigh) / 2)
	must(math.abs(mid - (1 / V.CalmBarsPerCycle + 1 / V.HighBarsPerCycle) / 2) < EPS)
end)

test("the phase is continuous at every bar boundary of every stadium track, across its energy changes", function()
	local changes = 0
	for _, key in TRACKS do
		local curve = curveOf(key)
		for bar = 1, #curve.cycles - 1 do
			local before = RingRipple.phase(curve, bar, 1)
			local after = RingRipple.phase(curve, bar + 1, 0)
			assert(math.abs(before - after) < EPS, key .. " bar " .. bar)
			must(curve.rates[bar] > 0)
			changes += if curve.rates[bar] ~= curve.rates[bar + 1] then 1 else 0
		end
	end
	assert(changes > 0, "no track changes speed, so the check above says nothing")
	print(`  {#TRACKS} tracks, {changes} speed changes`)
end)

test("through the song's seconds too: a phase just either side of each downbeat", function()
	local gap = 1e-3
	local sample = ClubBeat.newSample()
	for _, key in TRACKS do
		local track = trackOf(key)
		local curve = curveOf(key)
		for _, beat in track.clock.downbeats do
			local at = ClubBeat.timeAt(track, beat - track.zero) :: number
			must(ClubBeat.sample(track, at - gap, sample))
			local before = RingRipple.phase(curve, sample.bar, sample.barPhase)
			must(ClubBeat.sample(track, at + gap, sample))
			local after = RingRipple.phase(curve, sample.bar, sample.barPhase)
			-- a bar is never under a second, so this gap moves the phase at most a rate's share of it
			assert(math.abs(after - before) < 2 * gap / V.HighBarsPerCycle, key .. " beat " .. beat)
		end
	end
end)

test("the same drops on a seek, in any order, and on a curve built apart (a late join)", function()
	local key = TRACKS[1]
	local one, other = curveOf(key), curveOf(key)
	local sample = ClubBeat.newSample()
	local forward: { { number } } = {}
	local TIMES = { 0, 5, 40.5, 90.25, 120, 170.125 }
	for i, t in TIMES do
		local out = table.create(#RINGS, 0)
		RingRipple.drops(one, t, sample, ORDER, V, out)
		forward[i] = out
	end
	for i = #TIMES, 1, -1 do
		local out = table.create(#RINGS, 0)
		RingRipple.drops(other, TIMES[i], sample, ORDER, V, out)
		for p, d in out do
			assert(d == forward[i][p], `time {TIMES[i]} ring {p}`)
		end
	end
end)

test("the envelope is 0 before the first downbeat and at the grid's end, 1 mid-song", function()
	local sample = ClubBeat.newSample()
	for _, key in TRACKS do
		local track = trackOf(key)
		local curve = curveOf(key)
		assert(RingRipple.envelope(curve, 0, 0.5, V.EaseBars) == 0, key)
		local times = track.clock.map.times
		must(ClubBeat.sample(track, times[#times], sample))
		assert(RingRipple.envelope(curve, sample.bar, sample.barPhase, V.EaseBars) < EPS, key .. " end")
		local out = table.create(#RINGS, 0)
		RingRipple.drops(curve, times[#times], sample, ORDER, V, out)
		for _, d in out do
			assert(d < EPS, key .. " end drop")
		end
		assert(RingRipple.envelope(curve, 1, 0, V.EaseBars) == 0, key .. " first downbeat")
		assert(RingRipple.envelope(curve, V.EaseBars + 1, 0, V.EaseBars) == 1, key .. " eased in")
		local half = #curve.cycles // 2
		assert(RingRipple.envelope(curve, half, 0.5, V.EaseBars) == 1, key .. " mid")
	end
end)

test("a nil curve (reduce motion, no track) and a position that isn't finite give 0 on every ring", function()
	local sample = ClubBeat.newSample()
	local out = table.create(#RINGS, 1)
	RingRipple.drops(nil, 50, sample, ORDER, V, out)
	for _, d in out do
		must(d == 0)
	end
	out = table.create(#RINGS, 1)
	RingRipple.drops(curveOf(TRACKS[1]), math.huge, sample, ORDER, V, out)
	for _, d in out do
		must(d == 0)
	end
end)

test("the rings go inner to outer by radius, whatever the plan's order", function()
	local seen = {}
	for p, index in ORDER do
		seen[index + 1] = RINGS[p].Id
	end
	must(#seen == 5)
	assert(seen[1] == "rigging.tertiary_annulus.001", seen[1])
	assert(seen[2] == "rigging.secondary_annulus.001", seen[2])
	assert(seen[3] == "rigging.production_annulus.001", seen[3])
	assert(seen[4] == "house.rigging.outer_annulus.001", seen[4])
	assert(seen[5] == "house.rigging.outer_annulus.002", seen[5])
end)

test("each ring runs LagCycles behind the next ring in, and stays in 0..Travel", function()
	for step = 0, 40 do
		local phase = step / 40
		for index = 1, 4 do
			local d = RingRipple.drop(phase, index, 1, V)
			local inner = RingRipple.drop(phase - V.LagCycles, index - 1, 1, V)
			must(math.abs(d - inner) < EPS)
			must(d >= 0 and d <= V.Travel + EPS)
		end
	end
	assert(RingRipple.drop(0, 0, 1, V) == 0, "the inner ring at the top at phase 0")
	assert(math.abs(RingRipple.drop(0.5, 0, 1, V) - V.Travel) < EPS, "the inner ring at the bottom half a cycle on")
	assert(RingRipple.drop(0.5, 0, 0, V) == 0, "no envelope, no drop")
end)

test(
	"the slew moves at most its cap, holds under the step, lands exactly on 0, and the wave never meets the cap",
	function()
		must(RingRipple.slew(0, 6, 0.5, V.DropStep) == 0.5)
		must(RingRipple.slew(6, 0, 0.5, V.DropStep) == 5.5)
		must(RingRipple.slew(1, 1 + V.DropStep / 2, 0.5, V.DropStep) == 1)
		must(RingRipple.slew(V.DropStep / 2, 0, 0.5, V.DropStep) == 0)
		must(RingRipple.slew(2, 3, 5, V.DropStep) == 3)
		-- the wave's fastest: pi * Travel a cycle at the high rate, at the fastest tempo of the venue's tracks
		local fastest = 0
		for _, key in TRACKS do
			fastest = math.max(fastest, trackOf(key).bpm)
		end
		local barsPerSecond = fastest / 60 / Kit.ClubLife.BarBeats
		local most = math.pi * V.Travel * barsPerSecond / V.HighBarsPerCycle
		assert(most < V.SlewMax, `the wave's {most} studs a second`)
		print(`  the wave's fastest {most} studs a second at {fastest} BPM`)
	end
)

test("a head's tilt holds its floor crossing; level and above don't change", function()
	local H = 99.375
	for _, drop in { 0.5, 3, 6 } do
		for deg = 5, 90, 5 do
			local tilt = -math.rad(deg)
			local after = RingRipple.headTilt(tilt, drop, H)
			-- the run to the floor from the built height and from the lowered one
			local run = H / math.tan(-tilt)
			local lowered = (H - drop) / math.tan(-after)
			assert(math.abs(run - lowered) < 1e-5, `{deg} degrees at {drop}`)
		end
		must(RingRipple.headTilt(0, drop, H) == 0)
		must(RingRipple.headTilt(0.3, drop, H) == 0.3)
		assert(math.abs(RingRipple.headTilt(-math.pi / 2, drop, H) + math.pi / 2) < EPS, "straight down stays")
	end
	must(RingRipple.headTilt(-0.5, 0, H) == -0.5)
end)

test("a laser's pitch holds its wall crossing; a lens at the wall or no drop doesn't change", function()
	local D, rise = 150, -60
	local low = math.atan2(rise, D)
	for _, drop in { 0.5, 3, 6 } do
		for deg = -20, 60, 5 do
			local pitch = math.rad(deg)
			local after = RingRipple.laserPitch(pitch, low, drop, rise)
			assert(math.abs((D * math.tan(pitch)) - (-drop + D * math.tan(after))) < 1e-6, `{deg} at {drop}`)
		end
	end
	must(RingRipple.laserPitch(0.2, low, 0, rise) == 0.2)
	must(RingRipple.laserPitch(0.2, 0, 3, rise) == 0.2)
end)

test("a member's new length and turns land both its ends", function()
	-- a member along X, its up on Z (a flat cross member, as built) and on X (a plumb hanger), then one leaning
	local cases = { { 0, 0, 1 }, { -1, 0, 0 }, { 1, 0, 0 }, { 0.6, 0, 0.8 }, { 0, 1, 0 } }
	for _, up in cases do
		for _, drops in { { 0, 6 }, { 6, 0 }, { 3, 3 }, { 2, 5.5 } } do
			local L = 20
			local a, b = drops[1], drops[2]
			local length, turnZ, turnY = RingRipple.member(L, up[1], up[2], up[3], a, b)
			-- the turned axis, in the member's own space: Rz(turnZ) * Ry(turnY) on +X
			local cy = math.cos(turnY)
			local x, y, z = cy * math.cos(turnZ), cy * math.sin(turnZ), -math.sin(turnY)
			-- B less A wanted: L along X, plus (a - b) along up
			local wx, wy, wz = L + up[1] * (a - b), up[2] * (a - b), up[3] * (a - b)
			must(
				math.abs(x * length - wx) < EPS and math.abs(y * length - wy) < EPS and math.abs(z * length - wz) < EPS
			)
		end
	end
end)

test("a plan radius finds its ring's band; a radius between bands none", function()
	local function idOf(radius: number): string?
		local p = RingRipple.ringAt(RINGS, radius)
		return if p ~= nil then RINGS[p].Id else nil
	end
	must(idOf(92) == "rigging.production_annulus.001")
	must(idOf(68) == "rigging.secondary_annulus.001")
	must(idOf(87.5) == "rigging.production_annulus.001")
	must(idOf(72.33) == nil)
	must(idOf(10) == nil)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} test(s) failed`)
end
print("DONE ALL PASS")
