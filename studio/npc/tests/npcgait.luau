-- Offline tests for NpcGait, the gait servers and clients share: across a grid of speeds, rig heights and run or no
-- run it gives the track and rate of the rule NpcBody.gait states (the reference below) and exactly NpcBody.gait's,
-- with NpcBody.Track's names. Run from the repo root:
--     luau studio/npc/tests/npcgait.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (not Kit's), so the expectations don't move when Kit is tuned.
local NpcGait = require("../NpcGait")
local NpcBody = require("../NpcBody")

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

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local CFG = { MovingSpeed = 0.5, WalkStride = 6, RunStride = 12, RunSpeed = 9 }

-- the rule as NpcBody.gait states it: Idle at rate 1 at MovingSpeed or under; the run above RunSpeed times the
-- height scale when the rig has one; else the walk; each at speed over its stride times the height scale
local function reference(speed: number, scale: number, hasRun: boolean): (string, number)
	if speed <= CFG.MovingSpeed then
		return "Idle", 1
	elseif hasRun and speed > CFG.RunSpeed * scale then
		return "Run", speed / (CFG.RunStride * scale)
	end
	return "Walk", speed / (CFG.WalkStride * scale)
end

local SPEEDS = { 0, 0.3, 0.5, 0.51, 3, 6, 7.2, 9, 9.01, 10, 12, 14.4, 20 }
local SCALES = { 0.8, 1, 1.2 }

test("NpcGait.gait gives the reference rule's track and rate across speeds, heights and run or none", function()
	for _, speed in SPEEDS do
		for _, scale in SCALES do
			for _, hasRun in { true, false } do
				local what =
					string.format("speed %s scale %s run %s", tostring(speed), tostring(scale), tostring(hasRun))
				local name, rate = NpcGait.gait(speed, scale, hasRun, CFG)
				local wantName, wantRate = reference(speed, scale, hasRun)
				eq(name, wantName, what .. " track")
				eq(rate, wantRate, what .. " rate")
			end
		end
	end
end)

test("NpcGait.gait gives NpcBody.gait's numbers, and NpcGait.Track NpcBody.Track's names", function()
	for _, speed in SPEEDS do
		for _, scale in SCALES do
			for _, hasRun in { true, false } do
				local a, ra = NpcBody.gait(speed, scale, hasRun, CFG)
				local b, rb = NpcGait.gait(speed, scale, hasRun, CFG)
				eq(b, a, "track at " .. speed)
				eq(rb, ra, "rate at " .. speed)
			end
		end
	end
	for key, name in NpcBody.Track do
		eq(NpcGait.Track[key], name, "Track." .. key)
	end
	eq(table.isfrozen(NpcGait.Track), true, "Track frozen")
	for key, name in NpcGait.Track do
		eq(name, key, "Track." .. key)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
