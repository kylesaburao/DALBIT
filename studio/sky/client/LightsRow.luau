--!strict
-- The STAFF panel's LIGHTS row, its pure half (README section 15; b4 features design section 1): the /lights chat
-- alias the sky keeps here, which cue chip the row lights and how long a momentary action (FOG BLAST, CONFETTI) stays
-- lit. Pure Luau, no Roblox API, so PanelLights and
-- ServerScriptService.DalbitSky.Sky read it and the offline test (studio/sky/tests/staff.luau) drives it.
--   LightsRow.Commands    -- the staff chat commands whose alias the sky keeps here, by SkyNames.Command key:
--                         -- "/lights <kind>" asks for one of ClubLightsNames.KINDS, in any case
--   LightsRow.lit(kind, untilAt, now, auto) -> (string, number?)
--     the chip to light from ReplicatedStorage.ClubLife's LIGHTS cue (ClubLightsNames.Attr's Kind and Until, as read,
--     and now, all server time): the cue's kind while it runs (a string kind, now before its Until), with the seconds
--     left until it ends; else auto (the AUTO kind: the show is the music's) and nil.
--   LightsRow.window(at, seconds, now) -> number?
--     a momentary action's lit window from its own channel's time stamp (ClubLightsNames.Attr's FogAt or ConfettiAt, as
--     read, and now, server time): the seconds left while now is before at + seconds, else nil (no stamp, or over)
--   LightsRow.soonest(a, b) -> number?   the smaller of two seconds-left, either nil: when the row next changes
-- ModuleScript at ReplicatedStorage.DalbitSky.LightsRow. Mirror of studio/sky/client/LightsRow.luau in the project
-- folder.
local LightsRow = {}

LightsRow.Commands = table.freeze({ lights = "/lights" }) -- "/lights strobe" asks for STROBE BURST

function LightsRow.lit(kind: unknown, untilAt: unknown, now: number, auto: string): (string, number?)
	if type(kind) == "string" and type(untilAt) == "number" and now < untilAt then
		return kind, untilAt - now
	end
	return auto, nil
end

function LightsRow.window(at: unknown, seconds: number, now: number): number?
	if type(at) ~= "number" then
		return nil
	end
	local left = at + seconds - now
	return if left > 0 then left else nil
end

function LightsRow.soonest(a: number?, b: number?): number?
	if a == nil then
		return b
	elseif b == nil then
		return a
	end
	return math.min(a, b)
end

return table.freeze(LightsRow)
