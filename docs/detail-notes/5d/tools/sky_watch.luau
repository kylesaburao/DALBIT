-- sky_watch.luau (b3, phase 5d test tool; not shipped)
-- Datamodel: Client (Play). Reads what SkyCycle sets on this client, nothing written.
-- MODE "every": a sample every EVERY seconds, SAMPLES of them.
-- MODE "bracket": for the moonrise (Moonrise early..late, 19.20..19.23) or the moonset (its mirror about noon,
--   about 4.77..4.80; read the published values from SkySync.Moonrise / SkySync.Moonset, printed in the first
--   line): waits up to MAX_WAIT s for ClockTime to enter LO..HI widened by MARGIN, then samples every 0.25 s while
--   it stays inside (at most MAX_SAMPLES). If it doesn't get there, it returns the ClockTime, the clock's rate
--   measured over the wait and the real seconds left at that rate, so the next call can be timed.
-- A sample: real seconds since the start, ClockTime, Brightness, ExposureCompensation, Sky.StarCount,
--   Sky.SunAngularSize, Atmosphere.Density, and the sun's and moon's altitude (degrees).
-- Parameters (edit here):
local MODE = "every" -- "every" | "bracket"
local EVERY, SAMPLES = 2, 10
local LO, HI = 19.20, 19.23 -- ClockTime bracket for "bracket" (wrapping past midnight works: LO > HI)
local MARGIN = 0.02 -- hours either side of LO..HI also sampled (covers SkyCycle's fade, about 0.01 h)
local STEP = 0.25 -- seconds between bracket samples
local MAX_WAIT = 25 -- seconds to wait for the bracket
local MAX_SAMPLES = 160
-- --------------------------------------------------------------------------------------------------------------

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sky = Lighting:FindFirstChildOfClass("Sky")
local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
local function alt(d)
	return math.deg(math.asin(math.clamp(d.Y, -1, 1)))
end
local t0 = os.clock()
local function sample()
	return ("%.2f %.4f %.3f %.3f %s %s %s %.2f %.2f"):format(os.clock() - t0, Lighting.ClockTime, Lighting.Brightness,
		Lighting.ExposureCompensation, sky and tostring(sky.StarCount) or "-",
		sky and ("%.2f"):format(sky.SunAngularSize) or "-", atmo and ("%.3f"):format(atmo.Density) or "-",
		alt(Lighting:GetSunDirection()), alt(Lighting:GetMoonDirection()))
end

local sync = ReplicatedStorage:FindFirstChild("SkySync")
local function bracketOf(name)
	local c = sync and sync:FindFirstChild(name)
	return c and ("%s %.4f..%.4f fade %.4f"):format(name, c:GetAttribute("early") or -1, c:GetAttribute("late") or -1,
		c:GetAttribute("fade") or -1) or (name .. " ?")
end
local out = {
	("SkySync: Cue %s HoldAt %s; %s; %s"):format(tostring(sync and sync:GetAttribute("Cue")),
		tostring(sync and sync:GetAttribute("HoldAt")), bracketOf("Moonrise"), bracketOf("Moonset")),
	"s clock bright expo stars sunSize density sunAlt moonAlt",
}

if MODE == "every" then
	for i = 1, SAMPLES do
		table.insert(out, sample())
		if i < SAMPLES then
			task.wait(EVERY)
		end
	end
	return table.concat(out, "\n")
end

-- "bracket"
local DAY = 24
local function inside(c)
	local lo, hi = (LO - MARGIN) % DAY, (HI + MARGIN) % DAY
	if lo <= hi then
		return c >= lo and c <= hi
	end
	return c >= lo or c <= hi
end
local c0, w0 = Lighting.ClockTime, os.clock()
while not inside(Lighting.ClockTime) and os.clock() - w0 < MAX_WAIT do
	task.wait(STEP)
end
if not inside(Lighting.ClockTime) then
	local c1, dt = Lighting.ClockTime, os.clock() - w0
	local rate = ((c1 - c0) % DAY) / dt -- hours of ClockTime a real second
	local left = if rate > 0 then ((LO - MARGIN - c1) % DAY) / rate else math.huge
	table.insert(out, ("not reached: ClockTime %.4f, rate %.6f h/s, about %.0f s to %.4f"):format(c1, rate, left,
		LO - MARGIN))
	return table.concat(out, "\n")
end
local n = 0
while inside(Lighting.ClockTime) and n < MAX_SAMPLES do
	table.insert(out, sample())
	n += 1
	task.wait(STEP)
end
table.insert(out, n >= MAX_SAMPLES and "stopped at MAX_SAMPLES" or "left the bracket")
return table.concat(out, "\n")
