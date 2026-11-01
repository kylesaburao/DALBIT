--!strict
-- Offline tests for ECLIPSE's blasts' pure modules: ClubPeaks (which peak drops a frame reaches), ClubBlastsLayout
-- (the nozzles and the confetti box) and ClubBlastsConfig (its shape). Run from the repo root:
--     luau studio/club/tests/blasts.luau
-- The maps, frames and plan rects are the tests' own (Plan's shape, not its numbers), so the expectations don't move
-- when Plan or the Config is tuned. It prints one line per test and the totals, and exits with an error when one fails.
local ClubPeaks = require("../client/ClubPeaks")
local Layout = require("../client/ClubBlastsLayout")
local Config = require("../client/ClubBlastsConfig")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function near(a: number, b: number, what: string)
	assert(math.abs(a - b) < 1e-9, what .. ": " .. a .. " is not " .. b)
end

local MAP = "10 drop, 20 drop peak, 30 break, 40 burst, 50 drop peak, 50.5 drop"
local FRAME, SEEK = 0.25, 0.25

local function silent(_: string) end

-- plays a reader from `from` to `to` in FRAME steps with no jump, the peaks counted on each frame's time
local function play(r: ClubPeaks.Reader, track: string?, map: string?, from: number, to: number): { number }
	local at: { number } = {}
	local prev: number? = nil
	local pos = from
	while pos <= to do
		local n = ClubPeaks.step(r, track, map, pos, prev, if prev ~= nil then FRAME else 0, SEEK)
		for _ = 1, n do
			table.insert(at, pos)
		end
		prev = pos
		pos += FRAME
	end
	return at
end

test("each peak drop fires once, on its time, and no other cue does", function()
	local at = play(ClubPeaks.new(silent), "a", MAP, 0, 60)
	assert(#at == 2, "two peaks, got " .. #at)
	near(at[1], 20, "first peak")
	near(at[2], 50, "second peak")
end)

test("the first frame skips what the music has passed", function()
	local at = play(ClubPeaks.new(silent), "a", MAP, 25, 60)
	assert(#at == 1, "one peak after joining at 25, got " .. #at)
	near(at[1], 50, "the peak ahead")
end)

test("a seek past a peak never fires it; one ahead of the seek still does", function()
	local r = ClubPeaks.new(silent)
	assert(ClubPeaks.step(r, "a", MAP, 19, nil, 0, SEEK) == 0, "first frame")
	assert(ClubPeaks.step(r, "a", MAP, 45, 19, FRAME, SEEK) == 0, "the seek jumps the 20 s peak")
	assert(ClubPeaks.step(r, "a", MAP, 49.9, 45, 4.9, SEEK) == 0, "before the next peak")
	assert(ClubPeaks.step(r, "a", MAP, 50.1, 49.9, 0.2, SEEK) == 1, "the next peak fires")
end)

test("a paused track fires nothing while it holds", function()
	local r = ClubPeaks.new(silent)
	ClubPeaks.step(r, "a", MAP, 19.9, nil, 0, SEEK)
	for _ = 1, 10 do
		assert(ClubPeaks.step(r, "a", MAP, 19.9, 19.9, 0, SEEK) == 0, "held")
	end
	assert(ClubPeaks.step(r, "a", MAP, 20.1, 19.9, 0.2, SEEK) == 1, "playing on reaches the peak")
end)

test("a new track starts afresh; no map, no peaks", function()
	local r = ClubPeaks.new(silent)
	ClubPeaks.step(r, "a", MAP, 19.9, nil, 0, SEEK)
	assert(ClubPeaks.step(r, "b", nil, 20.1, 19.9, 0.2, SEEK) == 0, "track b has no map")
	assert(#play(ClubPeaks.new(silent), "c", "", 0, 60) == 0, "an empty map")
	assert(#play(ClubPeaks.new(silent), "d", "10 drop, 20 burst", 0, 60) == 0, "a map with no peak")
end)

test("two peaks in one frame count two", function()
	local r = ClubPeaks.new(silent)
	ClubPeaks.step(r, "a", "5 drop peak, 5.1 drop peak", 4.9, nil, 0, SEEK)
	assert(ClubPeaks.step(r, "a", "5 drop peak, 5.1 drop peak", 5.15, 4.9, FRAME, SEEK) == 2, "both")
end)

local CONSOLE = { 100, 40, 104, 64 }

test("the nozzles stand evenly in front of the console's pit face", function()
	local co2 = { Nozzles = 4, EndInset = 2, FrontGap = 0.5, Height = 0.25 }
	local n = Layout.nozzles(CONSOLE, 3, co2)
	assert(#n == 4, "four nozzles")
	for i, p in n do
		near(p.x, 99.5, "x of " .. i)
		near(p.z, 3.25, "z of " .. i)
	end
	near(n[1].y, 42, "first y")
	near(n[4].y, 62, "last y")
	near(n[2].y - n[1].y, n[3].y - n[2].y, "even spacing")
	local one = Layout.nozzles(CONSOLE, 0, { Nozzles = 1, EndInset = 2, FrontGap = 0.5, Height = 0 })
	near(one[1].y, 52, "a single nozzle at the middle")
end)

test("the confetti box covers the pit less its inset and every piece vanishes by the floor", function()
	local pit = { 10, 20, 50, 100 }
	local c = { Inset = 2, BelowRig = 1, Depth = 0.2, Speed = { 4, 5 } }
	local box = Layout.confetti(pit, 11, -2, c)
	near(box.x, 30, "x")
	near(box.y, 60, "y")
	near(box.sizeX, 36, "size x")
	near(box.sizeY, 76, "size y")
	near(box.z - box.sizeZ / 2, 10, "underside")
	near(box.life, 12 / 5, "life: the fall at the fastest speed")
	assert(box.life * c.Speed[2] <= box.z - box.sizeZ / 2 - -2 + 1e-9, "the fastest piece stops at the floor")
	near(Layout.confetti(pit, 0, 5, c).life, 0, "no fall room, no life")
end)

test("the config has positive values, ordered ranges and a share in 0..1", function()
	local C, F = Config.Co2, Config.Confetti
	for _, v in { C.Nozzles, C.Seconds, C.Rate, C.PartSize, F.Seconds, F.Rate, F.Size, F.Depth } do
		assert(v > 0, "a positive value")
	end
	for _, r in { C.Speed, C.Life, F.Speed } do
		assert(r[1] > 0 and r[1] <= r[2], "an ordered range")
	end
	assert(F.Fade > 0 and F.Fade < 1, "Fade inside a life")
	assert(Config.ReduceShare > 0 and Config.ReduceShare < 1, "ReduceShare lowers")
	assert(table.isfrozen(Config) and table.isfrozen(C) and table.isfrozen(F), "frozen")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("blasts: " .. table.concat(failed, ", "))
end
