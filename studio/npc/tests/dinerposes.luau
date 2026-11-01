--!strict
-- Offline tests for a seated NPC diner's poses between bites (studio/npc/DinerPoses.luau, brief 34 item 1.2). Run from
-- the repo root:
--     luau studio/npc/tests/dinerposes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The pose keys come
-- from b3's SeatPoseNames; the chance, hold and fade values below are the tests' own (not Kit's).
local DinerPoses = require("../DinerPoses")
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

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("dinerposes: " .. table.concat(failed, ", "))
end
