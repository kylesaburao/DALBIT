--!strict
-- Offline tests for a seated NPC diner's poses between bites (studio/npc/DinerPoses.luau, brief 34 item 1.2). Run from
-- the repo root:
--     luau studio/npc/tests/dinerposes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The pose keys come
-- from b3's SeatPoseNames; the chance, hold and fade values below are the tests' own (not Kit's).
local DinerPoses = require("../DinerPoses")
local NpcAnimNames = require("../NpcAnimNames")
local SeatPoseNames = require("../../player/client/SeatPoseNames")

local P = SeatPoseNames.Pose
local D = DinerPoses.Decision
local ORDER = { P.LeanBack, P.CrossLegs, P.ChinRest, P.ArmOverBack }
local ALL = { [P.LeanBack] = 1, [P.CrossLegs] = 2, [P.ChinRest] = 3, [P.ArmOverBack] = 4 }
local FADE = 0.5
local CFG: DinerPoses.Cfg = { Chance = 0.5, Hold = { 10, 20 } }

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- a scripted rng: NextNumber() returns the next of numbers (a share of [min, max] when given a range), NextInteger the
-- next of ints (clamped into its range); draws counts both
local function scripted(numbers: { number }, ints: { number })
	local r = { draws = 0, n = 0, i = 0 }
	function r.NextNumber(self: any, lo: number?, hi: number?): number
		self.draws += 1
		self.n += 1
		local x = numbers[self.n] or 0
		if lo ~= nil and hi ~= nil then
			return lo + x * (hi - lo)
		end
		return x
	end
	function r.NextInteger(self: any, lo: number, hi: number): number
		self.draws += 1
		self.i += 1
		return math.clamp(ints[self.i] or lo, lo, hi)
	end
	return r
end

type Over = {
	ready: { string }?,
	posing: string?,
	busy: boolean?,
	left: boolean?,
	taken: { [string]: boolean }?,
	last: string?,
}

-- a diner's input: all four ready, not posing, not busy, no tablemate posing, no last pose, but for over's fields
local function input(over: Over): DinerPoses.Input
	return {
		ready = if over.ready ~= nil then over.ready else ORDER,
		posing = over.posing,
		busy = over.busy == true,
		left = over.left == true,
		taken = if over.taken ~= nil then over.taken else {},
		last = over.last,
	}
end

-- ---------------------------------------------------------------- ready
test("ready: an id of 0 or none is unready, in order", function()
	local ready, unready = DinerPoses.ready(ORDER, { [P.LeanBack] = 5, [P.CrossLegs] = 0, [P.ArmOverBack] = 7 })
	eq(#ready, 2, "ready")
	eq(ready[1], P.LeanBack)
	eq(ready[2], P.ArmOverBack)
	eq(#unready, 2, "unready")
	eq(unready[1], P.CrossLegs)
	eq(unready[2], P.ChinRest)
end)

test("ready: b3's ids (all 0 until the uploads) give none", function()
	local ready =
		DinerPoses.ready(ORDER, { [P.LeanBack] = 0, [P.CrossLegs] = 0, [P.ChinRest] = 0, [P.ArmOverBack] = 0 })
	eq(#ready, 0)
end)

-- ---------------------------------------------------------------- decide
test("decide: a diner posing leaves it, waiting the fade, with no draw", function()
	local rng = scripted({ 0 }, { 1 })
	local res = DinerPoses.decide(input({ posing = P.ChinRest }), CFG, FADE, rng)
	eq(res.kind, D.Leave)
	eq(res.pose, P.ChinRest)
	eq(res.seconds, FADE)
	eq(rng.draws, 0, "draws")
end)

test("decide: a pose never follows a pose (leave, then an activity with no draw, then a hit poses)", function()
	local rng = scripted({ 0, 0 }, { 1 })
	eq(DinerPoses.decide(input({ posing = P.LeanBack }), CFG, FADE, rng).kind, D.Leave)
	eq(DinerPoses.decide(input({ left = true, last = P.LeanBack }), CFG, FADE, rng).kind, D.Skip)
	eq(rng.draws, 0, "draws")
	eq(DinerPoses.decide(input({ last = P.LeanBack }), CFG, FADE, rng).kind, D.Pose)
end)

test("decide: busy (a once-off still playing) skips with no draw", function()
	local rng = scripted({ 0 }, { 1 })
	eq(DinerPoses.decide(input({ busy = true }), CFG, FADE, rng).kind, D.Skip)
	eq(rng.draws, 0, "draws")
end)

test("decide: no pose uploaded skips with no draw", function()
	local rng = scripted({ 0 }, { 1 })
	eq(DinerPoses.decide(input({ ready = {} }), CFG, FADE, rng).kind, D.Skip)
	eq(rng.draws, 0, "draws")
end)

test("decide: chance 0 never poses, chance 1 always does", function()
	local never: DinerPoses.Cfg = { Chance = 0, Hold = CFG.Hold }
	local always: DinerPoses.Cfg = { Chance = 1, Hold = CFG.Hold }
	for _, x in { 0, 0.5, 0.999 } do
		eq(DinerPoses.decide(input({}), never, FADE, scripted({ x }, { 1 })).kind, D.Skip, "chance 0 at " .. x)
		eq(DinerPoses.decide(input({}), always, FADE, scripted({ x, 0 }, { 1 })).kind, D.Pose, "chance 1 at " .. x)
	end
end)

test("decide: a roll under the chance poses, at or over it skips", function()
	eq(DinerPoses.decide(input({}), CFG, FADE, scripted({ 0.49, 0 }, { 1 })).kind, D.Pose)
	eq(DinerPoses.decide(input({}), CFG, FADE, scripted({ 0.5 }, { 1 })).kind, D.Skip)
end)

test("decide: the hold is within cfg.Hold", function()
	for _, x in { 0, 0.25, 1 } do
		local res = DinerPoses.decide(input({}), CFG, FADE, scripted({ 0, x }, { 1 }))
		eq(res.kind, D.Pose)
		assert(res.seconds >= CFG.Hold[1] and res.seconds <= CFG.Hold[2], "hold " .. res.seconds)
	end
end)

-- ---------------------------------------------------------------- variety
test("choose: never a tablemate's pose nor its own last one", function()
	local taken = { [P.LeanBack] = true, [P.ChinRest] = true }
	for i = 1, 4 do
		local pose = DinerPoses.choose(ORDER, taken, P.CrossLegs, scripted({}, { i }))
		eq(pose, P.ArmOverBack, "draw " .. i)
	end
end)

test("choose: the free poses in order, by the draw", function()
	local taken = { [P.CrossLegs] = true }
	eq(DinerPoses.choose(ORDER, taken, nil, scripted({}, { 1 })), P.LeanBack)
	eq(DinerPoses.choose(ORDER, taken, nil, scripted({}, { 2 })), P.ChinRest)
	eq(DinerPoses.choose(ORDER, taken, nil, scripted({}, { 3 })), P.ArmOverBack)
end)

test("decide: every ready pose taken skips (no two alike at a table)", function()
	local taken = { [P.LeanBack] = true, [P.CrossLegs] = true, [P.ChinRest] = true }
	local res = DinerPoses.decide(input({ taken = taken, last = P.ArmOverBack }), CFG, FADE, scripted({ 0 }, { 1 }))
	eq(res.kind, D.Skip)
	eq(res.pose, nil)
end)

test("decide: four diners in turn hold four different poses", function()
	local taken: { [string]: boolean } = {}
	for i = 1, 4 do
		local res = DinerPoses.decide(input({ taken = taken }), CFG, FADE, scripted({ 0, 0 }, { 1 }))
		eq(res.kind, D.Pose, "diner " .. i)
		local pose = res.pose :: string
		eq(taken[pose], nil, "diner " .. i .. "'s pose free")
		taken[pose] = true
	end
	eq(DinerPoses.decide(input({ taken = taken }), CFG, FADE, scripted({ 0 }, { 1 })).kind, D.Skip, "a fifth")
end)

test("ids: ALL's four are ready", function()
	eq(#(DinerPoses.ready(ORDER, ALL)), 4)
end)

-- ---------------------------------------------------------------- one pose track (Play run: up to 3 at once, 449 s)
local T, R = DinerPoses.Track, DinerPoses.Reaction

test("played: a second pose track started outside the slot stops at once, posing or not", function()
	eq(DinerPoses.played(T.Pose, true), R.StopTrack, "posing")
	eq(DinerPoses.played(T.Pose, false), R.StopTrack, "not posing")
end)

test("played: the slot's own start and a base track do nothing", function()
	for _, posing in { true, false } do
		eq(DinerPoses.played(T.Own, posing), R.None, "own")
		eq(DinerPoses.played(T.Base, posing), R.None, "base")
	end
end)

-- ---------------------------------------------------------------- stray pose tracks (Play run: 2 of 189 ran 38.6 s
-- and 68.4 s, past any hold, with the slot cleared)
local NOW = 100

test("stray: the slot's own pose is never a stray, playing or stopped", function()
	eq(DinerPoses.stray({ slot = true, playing = true, stopUntil = nil }, NOW), false, "playing")
	eq(DinerPoses.stray({ slot = true, playing = true, stopUntil = NOW - 1 }, NOW), false, "stopped before")
end)

test("stray: a pose track playing outside the slot and never stopped is a stray", function()
	eq(DinerPoses.stray({ slot = false, playing = true, stopUntil = nil }, NOW), true)
end)

test("stray: a stopped pose still playing within its fade is left to fade; past it, it is a stray", function()
	eq(DinerPoses.stray({ slot = false, playing = true, stopUntil = NOW + FADE }, NOW), false, "fading")
	eq(DinerPoses.stray({ slot = false, playing = true, stopUntil = NOW }, NOW), true, "fade just over")
	eq(
		DinerPoses.stray({ slot = false, playing = true, stopUntil = NOW - FADE }, NOW),
		true,
		"a stop that did not take"
	)
end)

test("stray: a pose track not playing is no stray", function()
	eq(DinerPoses.stray({ slot = false, playing = false, stopUntil = nil }, NOW), false, "never stopped")
	eq(DinerPoses.stray({ slot = false, playing = false, stopUntil = NOW - 1 }, NOW), false, "stopped")
end)

test("stray: a body's pose tracks sweep to just the ones to stop (mock tracks)", function()
	local tracks: { [string]: DinerPoses.PoseTrack } = {
		slot = { slot = true, playing = true, stopUntil = nil },
		fading = { slot = false, playing = true, stopUntil = NOW + FADE },
		runaway = { slot = false, playing = true, stopUntil = NOW - 30 },
		idle = { slot = false, playing = false, stopUntil = NOW - 30 },
	}
	local stopped = {}
	for name, track in tracks do
		if DinerPoses.stray(track, NOW) then
			table.insert(stopped, name)
		end
	end
	eq(#stopped, 1, "count")
	eq(stopped[1], "runaway", "which")
end)

test("backstop: a pose no pick ended stops after its hold, its fade and one tick, never before its hold", function()
	eq(DinerPoses.backstop(12, FADE, 0.2), 12 + FADE + 0.2)
	for _, hold in CFG.Hold do
		assert(DinerPoses.backstop(hold, FADE, 0.2) > hold, "backstop after hold " .. hold)
		assert(DinerPoses.backstop(hold, FADE, 0.2) < CFG.Hold[2] * 2, "backstop bounded for hold " .. hold)
	end
end)

test("decide: a pose ended outside a pick (left) is followed by an activity, with no draw", function()
	local rng = scripted({ 0 }, { 1 })
	eq(DinerPoses.decide(input({ left = true }), CFG, FADE, rng).kind, D.Skip)
	eq(rng.draws, 0, "draws")
end)

-- ---------------------------------------------------------------- other actions (Play run: 21 overlaps)
test("played: any other action started while posing stops the pose (a sip, a toast, a hand action)", function()
	eq(DinerPoses.played(T.Action, true), R.StopPose)
end)

test("played: an action started with no pose held does nothing", function()
	eq(DinerPoses.played(T.Action, false), R.None)
end)

test("slotKind: a record on a body's slot sorts as its track did (the NPC animation switch on)", function()
	local S = NpcAnimNames.Slot
	eq(DinerPoses.slotKind(S.Walk, false, false), T.Base, "the walk loop")
	eq(DinerPoses.slotKind(S.Over, true, true), T.Own, "the overlay's own pose")
	eq(DinerPoses.slotKind(S.Over, true, false), T.Own, "the overlay's own once-off")
	eq(DinerPoses.slotKind(S.Over, false, true), T.Pose, "a pose replaced since it started")
	eq(DinerPoses.slotKind(S.Over, false, false), T.Action, "an overlay replaced since it started")
	for _, slot in { S.Act, S.Shot, S.Pose } do
		eq(DinerPoses.slotKind(slot, false, false), T.Action, slot)
	end
	eq(DinerPoses.played(DinerPoses.slotKind(S.Shot, false, false), true), R.StopPose, "a sip stops the pose")
end)

test("busy: the slot's once-off, or any action outside the slot, is busy", function()
	eq(DinerPoses.busy(true, {}), true, "slot once-off")
	eq(DinerPoses.busy(false, { T.Base, T.Action }), true, "an outside sip")
end)

test("busy: base tracks, the slot's own loop and a fading pose are not busy", function()
	eq(DinerPoses.busy(false, {}), false, "nothing")
	eq(DinerPoses.busy(false, { T.Base, T.Own, T.Pose }), false, "base, own, pose")
end)

test("decide: busy with an outside action never draws a pose", function()
	local rng = scripted({ 0, 0 }, { 1 })
	local busy = DinerPoses.busy(false, { T.Base, T.Action })
	eq(DinerPoses.decide(input({ busy = busy }), CFG, FADE, rng).kind, D.Skip)
	eq(rng.draws, 0, "draws")
end)

-- ---------------------------------------------------------------- tablemates (Play run: 7 of 155 pairs alike)
local groupA, groupB = {}, {}

test("sameTable: one seat group is one table, whatever the party", function()
	eq(DinerPoses.sameTable({ group = groupA, key = nil }, { group = groupA, key = nil }), true)
end)

test("sameTable: two seat groups at one table key (a booth's two sides, a pair) are one table", function()
	eq(DinerPoses.sameTable({ group = groupA, key = "G1" }, { group = groupB, key = "G1" }), true)
end)

test("sameTable: different groups and keys, or none known, are not one table", function()
	eq(DinerPoses.sameTable({ group = groupA, key = "G1" }, { group = groupB, key = "G2" }), false, "two tables")
	eq(DinerPoses.sameTable({ group = groupA, key = nil }, { group = groupB, key = nil }), false, "no keys")
	eq(DinerPoses.sameTable({ group = nil, key = nil }, { group = nil, key = nil }), false, "nothing known")
end)

test("taken: mates' held poses and poses still fading count; a finished fade does not", function()
	local mates: { DinerPoses.Mate } = {
		{ pose = P.LeanBack, fading = nil, fadeUntil = 0 },
		{ pose = nil, fading = P.ChinRest, fadeUntil = 10.4 },
		{ pose = nil, fading = P.CrossLegs, fadeUntil = 9 },
	}
	local taken = DinerPoses.taken(mates, 10)
	eq(taken[P.LeanBack], true, "held")
	eq(taken[P.ChinRest], true, "fading")
	eq(taken[P.CrossLegs], nil, "faded")
end)

test("taken + decide: a diner never picks a pose another party at its table holds or is fading out of", function()
	local mates: { DinerPoses.Mate } = {
		{ pose = P.LeanBack, fading = nil, fadeUntil = 0 },
		{ pose = nil, fading = P.CrossLegs, fadeUntil = 10.4 },
		{ pose = P.ChinRest, fading = nil, fadeUntil = 0 },
	}
	local taken = DinerPoses.taken(mates, 10)
	for i = 1, 4 do
		local res = DinerPoses.decide(input({ taken = taken }), CFG, FADE, scripted({ 0, 0 }, { i }))
		eq(res.pose, P.ArmOverBack, "draw " .. i)
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("dinerposes: " .. table.concat(failed, ", "))
end
