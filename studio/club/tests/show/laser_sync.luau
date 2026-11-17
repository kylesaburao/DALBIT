--!strict
-- Offline tests for the laser engine's sync modes (studio/club/client/Show/Laser/LaserSync.luau, brief 76 items 1, 14
-- and 20), each emitter's place for them (LaserFieldLayout's syncPlace) and the fan moves drawn under them
-- (LaserFanMoves), on both venues' layouts as the other laser tests build them (studio/club/tests/show/fixtures/
-- lasershapes.luau). Each check names the failure it catches: a laser on no side or both sides of a pair; mirrored
-- lasers whose fans aren't mirror images; a wave whose lag doesn't rise round the room, or a lagging laser that doesn't
-- draw the move at its own time; kaleidoscope quarters that don't match, a laser with no counterpart left lit; a synced
-- draw that leaves the frame changed, or a together draw that differs from today's. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_sync.luau kit studio/npc/tests/kit.luau studio/club/client/Show/Laser/LaserSync.luau studio/club/client/Show/Laser/LaserFieldLayout.luau studio/club/client/Show/Laser/LaserFanMoves.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LaserFanMoves = require("../../client/Show/Laser/LaserFanMoves")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserSync = require("../../client/Show/Laser/LaserSync")
local Shapes = require("./fixtures/lasershapes")
local kitSrc, stubsSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type Layout = LaserField.Layout
type Frame = LaserField.Frame

local SYNC = LaserNames.Sync
local SHAPE = LaserNames.Shape
local TURN = 2 * math.pi
local QUARTER = TURN / 4
-- a mirror image's tolerance as a share of the venue's halo radius: floating-point rounding, far under a beam's width
local ROUNDING = 1e-9
-- the fan move the draws are checked on: it swings, so a lag or a mirrored turn shows in every beam
local MOVE: LaserNames.Shape = SHAPE.Sweep

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local cases = Shapes.cases(Kit, Plan, function(reason: string, detail: string?)
	print(`INFO warned: {reason} {detail or ""}`)
end)

-- the way the audience faces the stage from its front, worked out here from the anchors: the stage point's bearing
-- from the floor's centre, else the stage front turned half a turn
local function axisOf(layout: Layout): (number, number)
	local stage, centre = layout.anchors.stage, layout.anchors.floorCentre
	local dx, dy = stage.x - centre.x, stage.y - centre.y
	local len = math.sqrt(dx * dx + dy * dy)
	if len > 0 then
		return dx / len, dy / len
	end
	local front = layout.anchors.front
	assert(front ~= nil, "laser_sync: a centre stage with no front")
	return -math.cos(front), -math.sin(front)
end

-- emitter i's azimuth about the floor's centre from the axis, 0 to a turn
local function fromAxis(layout: Layout, i: number): number
	local ax, ay = axisOf(layout)
	return (layout.azimuth[i] - math.atan2(ay, ax)) % TURN
end

local function tolerance(layout: Layout): number
	return ROUNDING * math.max(layout.anchors.halo.rx, layout.anchors.halo.ry)
end

-- a plan point reflected across the axis through the floor's centre
local function reflect(layout: Layout, x: number, y: number): (number, number)
	local ax, ay = axisOf(layout)
	local c = layout.anchors.floorCentre
	local dx, dy = x - c.x, y - c.y
	local along = dx * ax + dy * ay
	return c.x + 2 * along * ax - dx, c.y + 2 * along * ay - dy
end

-- the frames on the axis (the meeting point on it, so a mirror image meets at the same point), every fourth
local function axisFrames(layout: Layout): { Frame }
	local ax, ay = axisOf(layout)
	local c = layout.anchors.floorCentre
	local out: { Frame } = {}
	for k, frame in Shapes.frames(Kit, layout) do
		local dx, dy = frame.meet.x - c.x, frame.meet.y - c.y
		if k % 4 == 1 and math.abs(ax * dy - ay * dx) <= tolerance(layout) then
			table.insert(out, frame)
		end
	end
	return out
end

local function synced(frame: Frame, sync: LaserNames.Sync?): Frame
	local out = table.clone(frame)
	out.sync = sync
	return out
end

-- every live emitter has a place in every mode; partners stand on opposite sides
for _, case in cases do
	local layout = case.build()
	local place = layout.syncPlace
	local ranks: { [number]: boolean } = {}
	local placed, paired = true, true
	for _, i in layout.order do
		local side, quarter, rank = place.side[i], place.quarter[i], place.waveRank[i]
		placed = placed
			and (side == 1 or side == -1)
			and (quarter == 1 or quarter == -1 or quarter == 0)
			and rank ~= nil
			and not ranks[rank]
		ranks[rank] = true
		local j = layout.partner[i]
		if j ~= nil then
			paired = paired and place.side[j] == -side
		end
	end
	for r = 0, #layout.order - 1 do
		placed = placed and ranks[r] == true
	end
	check(placed, `{case.name}: every live laser has a side, a quarter sign and its own wave rank 0 .. n - 1`)
	check(paired, `{case.name}: every mirror pair's lasers stand on opposite sides`)
end

-- mirrored: lasers that stand as each other's mirror image across the axis draw mirror-image fans
for _, case in cases do
	local layout = case.build()
	local tol = tolerance(layout)
	local ax, ay = axisOf(layout)
	local axisYaw = math.atan2(ay, ax)
	local pairs: { { number } } = {}
	for _, i in layout.order do
		local p = layout.emitters[i].position
		local mx, my = reflect(layout, p.x, p.y)
		for _, j in layout.order do
			local q = layout.emitters[j].position
			local facing = LaserField.wrap(2 * axisYaw - layout.facing[i] - layout.facing[j])
			local mirrors = math.abs(q.x - mx) <= tol and math.abs(q.y - my) <= tol and math.abs(q.z - p.z) <= tol
			if j > i and mirrors and math.abs(facing) <= ROUNDING then
				table.insert(pairs, { i, j })
			end
		end
	end
	local worst, opposite = 0, true
	for _, frame in axisFrames(layout) do
		LaserField.clear(layout)
		LaserFanMoves.evaluate(MOVE, layout, synced(frame, SYNC.Mirrored), nil)
		for _, pair in pairs do
			local i, j = pair[1], pair[2]
			local _, si = LaserSync.offset(layout.tuning.Sync, SYNC.Mirrored, layout, i)
			local _, sj = LaserSync.offset(layout.tuning.Sync, SYNC.Mirrored, layout, j)
			opposite = opposite and si == -sj
			for k, b in layout.beams[i] do
				local o = layout.beams[j][k]
				local mx, my = reflect(layout, b.x, b.y)
				local d = if b.lit == o.lit
					then math.sqrt((o.x - mx) ^ 2 + (o.y - my) ^ 2 + (o.z - b.z) ^ 2)
					else math.huge
				worst = math.max(worst, d)
			end
		end
	end
	check(#pairs > 0, `{case.name}: some lasers stand as mirror images across the axis ({#pairs} pairs)`)
	check(
		opposite and worst <= tol,
		`{case.name}: mirrored, each such pair takes opposite signs and draws mirror-image fans (worst {worst} studs)`
	)
end

-- wave: the lag rises with the rank round the room from the axis, and a lagging laser draws the move at its own time
for _, case in cases do
	local layout = case.build()
	local byRank = table.clone(layout.order)
	table.sort(byRank, function(a: number, b: number): boolean
		return layout.syncPlace.waveRank[a] < layout.syncPlace.waveRank[b]
	end)
	local rises, round = true, true
	for r = 2, #byRank do
		local before, now = byRank[r - 1], byRank[r]
		local lagBefore = LaserSync.offset(layout.tuning.Sync, SYNC.Wave, layout, before)
		local lagNow = LaserSync.offset(layout.tuning.Sync, SYNC.Wave, layout, now)
		rises = rises and lagNow > lagBefore
		round = round and fromAxis(layout, now) >= fromAxis(layout, before)
	end
	check(rises and round, `{case.name}: wave, the lag rises laser by laser round the room from the axis`)
	local other = case.build()
	local same, kept = true, true
	for _, frame in axisFrames(layout) do
		local wave = synced(frame, SYNC.Wave)
		local bar, beat = wave.bar, wave.beat
		LaserField.clear(layout)
		LaserFanMoves.evaluate(MOVE, layout, wave, nil)
		kept = kept and wave.bar == bar and wave.beat == beat
		for _, i in layout.order do
			local lag = LaserSync.offset(layout.tuning.Sync, SYNC.Wave, layout, i)
			local own = table.clone(frame)
			own.bar, own.beat = frame.bar - lag / frame.barBeats, (frame.beat - lag) % frame.barBeats
			LaserField.clear(other)
			LaserFanMoves.evaluate(MOVE, other, own, { i })
			for k, b in layout.beams[i] do
				local o = other.beams[i][k]
				same = same and b.x == o.x and b.y == o.y and b.z == o.z and b.lit == o.lit and b.hit == o.hit
			end
		end
	end
	check(same, `{case.name}: wave, each laser draws the move at the frame's time less its lag`)
	check(kept, `{case.name}: wave, a synced draw gives the frame back as it was`)
end

-- kaleidoscope: the four quarters light alike, neighbours mirrored and opposites alike, the rest dark; checked on each
-- layout and on it less one laser, so some laser has no counterpart
local function quarters(layout: Layout): ({ number }, { { [number]: boolean } }, number)
	local lit: { number } = { 0, 0, 0, 0 }
	local signs: { { [number]: boolean } } = { {}, {}, {}, {} }
	local darkCount = 0
	for _, i in layout.order do
		local q = math.min(math.floor(fromAxis(layout, i) / QUARTER), 3) + 1
		local _, sign = LaserSync.offset(layout.tuning.Sync, SYNC.Kaleidoscope, layout, i)
		if sign == 0 then
			darkCount += 1
		else
			lit[q] += 1
			signs[q][sign] = true
		end
	end
	return lit, signs, darkCount
end

local function only(set: { [number]: boolean }): number?
	local found: number? = nil
	for sign in set do
		if found ~= nil then
			return nil
		end
		found = sign
	end
	return found
end

for _, case in cases do
	local full = case.build()
	local less = table.clone(full.emitters)
	table.remove(less, full.order[1])
	local warn = function() end
	local reduced = LaserField.layout(less, full.anchors, full.rig, full.names, full.tuning, warn)
	for _, entry in { { name = case.name, layout = full }, { name = `{case.name} less one laser`, layout = reduced } } do
		local layout = entry.layout
		local lit, signs, darkCount = quarters(layout)
		local s1, s2, s3, s4 = only(signs[1]), only(signs[2]), only(signs[3]), only(signs[4])
		local alike = lit[1] == lit[2] and lit[2] == lit[3] and lit[3] == lit[4]
		local mirrored = s1 ~= nil and s2 == -s1 and s3 == s1 and s4 == s2
		check(
			alike and mirrored,
			`{entry.name}: kaleidoscope, the four quarters light alike, neighbours mirrored ({table.concat(lit, "/")} lit, {darkCount} dark)`
		)
		local darkDrawn = true
		for _, frame in axisFrames(layout) do
			LaserField.clear(layout)
			for _, beams in layout.beams do
				for _, b in beams do
					b.lit = true
				end
			end
			LaserFanMoves.evaluate(MOVE, layout, synced(frame, SYNC.Kaleidoscope), nil)
			for _, i in layout.order do
				local _, sign = LaserSync.offset(layout.tuning.Sync, SYNC.Kaleidoscope, layout, i)
				for _, b in layout.beams[i] do
					darkDrawn = darkDrawn and (sign ~= 0 or not b.lit)
				end
			end
		end
		check(darkDrawn, `{entry.name}: kaleidoscope, a laser with no counterpart draws every beam dark`)
		if layout == reduced then
			check(darkCount > 0, `{entry.name}: a laser left without a counterpart is dark`)
		end
	end
end

-- together, set or not, draws today's fans
for _, case in cases do
	local a, b = case.build(), case.build()
	local same = true
	for _, frame in axisFrames(a) do
		LaserField.clear(a)
		LaserField.clear(b)
		LaserFanMoves.evaluate(MOVE, a, synced(frame, nil), nil)
		LaserFanMoves.evaluate(MOVE, b, synced(frame, SYNC.Together), nil)
		same = same and Shapes.same(a, b)
	end
	check(same, `{case.name}: together draws the same fans as no sync`)
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
