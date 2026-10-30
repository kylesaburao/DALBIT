-- dawn_light_switch.luau (b3, phase 5d test tool; not shipped)
-- Datamodel: Edit. For watching the moon-to-sun directional switch near dawn (the moonset bracket, the mirror of
-- the moonrise's 19.20..19.23, and the sun's light returning near sunrise) with captures between calls.
-- MODE "set": sets Lighting.ClockTime to CLOCK and returns it with the sun's and the moon's altitude. The first
--   "set" records the place's ClockTime on ServerStorage.__b3DawnSwitch (a Configuration, attribute ClockTime) so
--   later calls and the restore know it; later "set" calls leave that record alone.
-- MODE "restore": puts ClockTime back from that record, destroys it and returns the restored value.
-- Run capture_camera.luau (Edit) once first for the view, then: set, wait ~2.5 s (the shadows), screen_capture
-- with the view's camera_position and look_at_position, next CLOCK, ... and restore at the end.
-- Parameters (edit here):
local MODE = "set" -- "set" | "restore"
local CLOCK = 4.78 -- ClockTime for "set"
local SETTLE = 0.5 -- seconds to wait after the write, so the engine's light has moved before the reply
-- --------------------------------------------------------------------------------------------------------------

local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")
local NAME = "__b3DawnSwitch"

local function alt(d)
	return math.deg(math.asin(math.clamp(d.Y, -1, 1)))
end

local rec = ServerStorage:FindFirstChild(NAME)
if MODE == "restore" then
	if not rec then
		return "restore: no " .. NAME .. " record; ClockTime is " .. tostring(Lighting.ClockTime)
	end
	local was = rec:GetAttribute("ClockTime")
	Lighting.ClockTime = was
	rec:Destroy()
	return ("restored ClockTime %s (now %s, exact %s)"):format(tostring(was), tostring(Lighting.ClockTime),
		tostring(Lighting.ClockTime == was))
end

if not rec then
	rec = Instance.new("Configuration")
	rec.Name = NAME
	rec:SetAttribute("ClockTime", Lighting.ClockTime)
	rec.Parent = ServerStorage
end
Lighting.ClockTime = CLOCK
task.wait(SETTLE)
return ("ClockTime %.4f sunAlt %.3f moonAlt %.3f (place's %s kept on %s)"):format(Lighting.ClockTime,
	alt(Lighting:GetSunDirection()), alt(Lighting:GetMoonDirection()), tostring(rec:GetAttribute("ClockTime")), NAME)
