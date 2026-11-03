--!strict
-- Offline tests for ECLIPSE's blasts' pure modules: ClubPeaks (which peak drops a frame reaches), ClubBlastsLayout
-- (the nozzles, their ids and the confetti box), ClubBlastsJets (each nozzle's blast, on a fake clock) and
-- ClubBlastsConfig (its shape). Run from the repo root:
--     luau studio/club/tests/blasts.luau
-- The maps, frames and plan rects are the tests' own (Plan's shape, not its numbers), so the expectations don't move
-- when Plan or the Config is tuned. It prints one line per test and the totals, and exits with an error when one fails.
local ClubPeaks = require("../client/ClubPeaks")
local Layout = require("../client/ClubBlastsLayout")
local Config = require("../client/ClubBlastsConfig")
local Jets = require("../client/ClubBlastsJets")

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

test("the nozzle ids run left to right as the pit sees them: from the north end (the last nozzle) south", function()
	local co2 = { Nozzles = 3, EndInset = 2, FrontGap = 0.5, Height = 0 }
	local ids = Layout.nozzleIds("N", co2)
	assert(#ids == 3, "one id a nozzle")
	local n = Layout.nozzles(CONSOLE, 0, co2)
	for k, id in ids do
		local i = #n + 1 - k
		assert(id == Layout.nozzleId("N", i), "id " .. k .. " is nozzle " .. i .. "'s")
	end
	assert(n[#n].y > n[1].y, "the last nozzle is the north one, on the left facing the console's west face")
end)

-- a fake clock for ClubBlastsJets: after() queues fn at now + seconds, run() plays every pending end up to a time in
-- time order, and offs records each nozzle as it goes off
type Pending = { at: number, fn: () -> (), handle: thread }
type Clock = { now: number, pending: { Pending }, offs: { number }, io: Jets.Io, run: (to: number) -> () }

local function clock(): Clock
	local c: Clock = nil :: never
	c = {
		now = 0,
		pending = {},
		offs = {},
		io = {
			off = function(index: number)
				table.insert(c.offs, index)
			end,
			after = function(seconds: number, fn: () -> ()): thread
				local handle = coroutine.create(function() end)
				table.insert(c.pending, { at = c.now + seconds, fn = fn, handle = handle })
				return handle
			end,
			cancel = function(handle: thread)
				for i, p in c.pending do
					if p.handle == handle then
						table.remove(c.pending, i)
						return
					end
				end
			end,
		},
		run = function(to: number)
			while true do
				local due: number? = nil
				for i, p in c.pending do
					if p.at <= to and (due == nil or p.at < c.pending[due].at) then
						due = i
					end
				end
				if due == nil then
					break
				end
				local p = c.pending[due]
				table.remove(c.pending, due)
				c.now = p.at
				p.fn()
			end
			c.now = to
		end,
	}
	return c
end

local IDS = { "a", "b", "c", "d" }
local SECONDS = 1

local function joined(t: { number }): string
	local out: { string } = {}
	for _, v in t do
		table.insert(out, tostring(v))
	end
	return table.concat(out, " ")
end

test("a per-nozzle blast never restarts or cuts off another nozzle", function()
	local c = clock()
	local j = Jets.new(IDS, c.io)
	assert(joined(j.blast({ "a" }, SECONDS).indices) == "1", "a starts")
	c.run(0.4)
	assert(joined(j.blast({ "b" }, SECONDS).indices) == "2", "only b starts")
	assert(j.blasting(1), "a still blasting")
	c.run(1)
	assert(joined(c.offs) == "1", "a ends on its own time, got " .. joined(c.offs))
	assert(j.blasting(2) and not j.blasting(1), "b still blasting after a")
	c.run(1.4)
	assert(joined(c.offs) == "1 2", "b ends on its own time")
	c.run(2)
	j.blast({ "c" }, SECONDS)
	c.run(2.5)
	j.blast({ "c" }, SECONDS)
	c.run(3.2)
	assert(joined(c.offs) == "1 2", "a repeat on c restarts c's own blast")
	c.run(3.5)
	assert(joined(c.offs) == "1 2 3", "c ends once, from its restart")
end)

test("a left_right sequence lights the nozzles in order, each blast overlapping the next", function()
	local c = clock()
	local j = Jets.new(IDS, c.io)
	local on: { number } = {}
	local stagger = SECONDS / 4
	for k, id in IDS do
		c.run((k - 1) * stagger)
		for _, index in j.blast({ id }, SECONDS).indices do
			table.insert(on, index)
		end
		for i = 1, k do
			assert(j.blasting(i), "nozzle " .. i .. " still blasting at step " .. k)
		end
	end
	assert(joined(on) == "1 2 3 4", "lit in order, got " .. joined(on))
	c.run(10)
	assert(joined(c.offs) == "1 2 3 4", "off in order, got " .. joined(c.offs))
end)

test("all (co2) blasts every nozzle and a call during a blast restarts it, as one blast", function()
	local c = clock()
	local j = Jets.new(IDS, c.io)
	assert(joined(j.all(SECONDS).indices) == "1 2 3 4", "every nozzle")
	c.run(0.5)
	j.all(SECONDS)
	c.run(1.2)
	assert(#c.offs == 0, "the second call restarted every nozzle")
	c.run(1.5)
	assert(joined(c.offs) == "1 2 3 4", "each off once, from the restart")
	assert(#c.pending == 0, "nothing left pending")
end)

test("unknown ids are reported and skipped, a repeated id starts once, stop cancels without an off", function()
	local c = clock()
	local j = Jets.new(IDS, c.io)
	local s = j.blast({ "b", "x", "b", "d" }, SECONDS)
	assert(joined(s.indices) == "2 4", "b and d once each")
	assert(#s.unknown == 1 and s.unknown[1] == "x", "x reported")
	j.stop()
	assert(#c.pending == 0 and not j.blasting(2), "every end cancelled")
	c.run(5)
	assert(#c.offs == 0, "stop calls no off")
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
