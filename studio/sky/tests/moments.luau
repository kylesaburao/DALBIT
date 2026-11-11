-- Offline test for SkyMoments (studio/sky/SkyMoments.luau): the sky's moments for other server systems, driven with
-- plain functions as its handle: a start before registering, a start while a show is live and when none is, the end
-- signal on a natural end and a stop (and never on a replaced show), the length and the banner. Run from the repo root:
--     luau studio/sky/tests/moments.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyMoments = require("../SkyMoments")

local passed, failed = 0, {}
local function check(name: string, ok: boolean)
	if ok then
		passed += 1
	else
		table.insert(failed, name)
	end
	print((if ok then "PASS " else "FAIL ") .. name)
end

check("startDrones before register refuses", select(2, SkyMoments.startDrones()) == SkyMoments.Refusal.NotReady)
check("banner before register refuses", select(2, SkyMoments.banner("x")) == SkyMoments.Refusal.NotReady)
check("length before register is nil", SkyMoments.length() == nil)

local clock = 100
local finish: number? = nil
local began = 0
local banners: { string } = {}
local timers: { { at: number, fn: () -> () } } = {}
SkyMoments.register({
	now = function()
		return clock
	end,
	isLive = function(now)
		return finish ~= nil and now < finish
	end,
	begin = function(now)
		began += 1
		finish = now + 60
	end,
	length = 60,
	dronesEnd = function()
		return finish
	end,
	publishBanner = function(text)
		table.insert(banners, text)
	end,
	delay = function(seconds, fn)
		table.insert(timers, { at = clock + seconds, fn = fn })
	end,
})

local ended = 0
local off = SkyMoments.onDronesEnded(function()
	ended += 1
end)
local function advance(to: number)
	clock = to
	local due = timers
	timers = {}
	for _, timer in due do
		if timer.at <= clock then
			timer.fn()
		else
			table.insert(timers, timer)
		end
	end
end

local ok1 = SkyMoments.startDrones()
check("startDrones starts one", ok1 == true and began == 1)
SkyMoments.noteEnd()
local ok2, why = SkyMoments.startDrones()
check("startDrones refuses while live", ok2 == false and why == SkyMoments.Refusal.Live and began == 1)
advance(150)
check("no end signal before the end", ended == 0)
advance(160)
check("end signal at the natural end", ended == 1)
check("length is the show's", SkyMoments.length() == 60)

-- a stop: the end moves to now and the signal fires once, the old end's timer stays quiet
SkyMoments.startDrones()
SkyMoments.noteEnd()
finish = clock
SkyMoments.noteEnd()
advance(clock)
check("a stop fires the signal", ended == 2)
advance(clock + 100)
check("the stopped show's old timer stays quiet", ended == 2)

off()
SkyMoments.startDrones()
SkyMoments.noteEnd()
advance(clock + 100)
check("a removed listener stays quiet", ended == 2)

check("banner is published", SkyMoments.banner("HELLO") == true and banners[1] == "HELLO")

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
