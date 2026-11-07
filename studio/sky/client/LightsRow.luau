--!strict
-- The STAFF panel's LIGHTS row, its pure half (README section 15; b4 features design section 1): the /lights chat
-- alias the sky keeps here, which cue chip the row lights, how long a momentary action (FOG BLAST, CONFETTI) stays
-- lit, and which Configuration a press waits on. Pure
-- Luau, no Roblox API, so PanelLights and ServerScriptService.DalbitSky.Sky read it and the offline tests
-- (studio/sky/tests/staff.luau, and studio/sky/tests/pendingrules.luau for target and read) drive it.
--   LightsRow.Commands    -- the staff chat commands whose alias the sky keeps here, by SkyNames.Command key:
--                         -- "/lights <kind>" asks for one of ClubLightsNames.KINDS, in any case
--   LightsRow.lit(running, auto) -> string
--     the cue chip to light from the cue this client shows, ECLIPSE's or the stadium's (the local player's
--     ClubLightsNames.Player.Running, as read): its kind while one runs (a string), else auto (the AUTO kind: the show
--     is the music's). The rig's own end, so BLACKOUT DROP goes dark at its drop and LASER SWEEP after its bars.
--   LightsRow.window(at, seconds, now) -> number?
--     a momentary action's lit window from its own channel's time stamp (ClubLightsNames.Attr's FogAt or ConfettiAt, as
--     read, and now, server time): the seconds left while now is before at + seconds, else nil (no stamp, or over)
--   LightsRow.pends(kind, lit, auto) -> boolean
--     whether a press on `kind` starts its pending outline, with `lit` the cue chip lit now (LightsRow.lit): not AUTO
--     while AUTO is lit, which asks for the state in force; a lit cue or a momentary action does, since the server stamps
--     it again and something comes back.
--   LightsRow.target(venueId, default, configFor) -> string?
--     the Configuration a press acts on, so its wait reads that venue's alone: the server's rule (ClubLights.venueOf,
--     then its Configuration) with venueId the venue the press is made in (VenueAt.find on the local root part, nil
--     outside every venue's plan), default ClubLife's name, configFor VenueAt.configFor over Kit.ShowVenues: default with
--     no venue, else configFor(venueId), nil when no show venue has that id (the server shows nothing then)
--   LightsRow.read(target, attr, get, token) -> () -> string
--     a press's wait: the token (PendingRules.token, passed in) of attr on the target Configuration only, get(target,
--     attr) reading it (nil while that Configuration isn't here), so another venue's change leaves the token as it is
-- ModuleScript at ReplicatedStorage.DalbitSky.LightsRow. Mirror of studio/sky/client/LightsRow.luau in the project
-- folder.
local LightsRow = {}

LightsRow.Commands = table.freeze({ lights = "/lights" }) -- "/lights strobe" asks for STROBE BURST

function LightsRow.lit(running: unknown, auto: string): string
	return if type(running) == "string" then running else auto
end

function LightsRow.window(at: unknown, seconds: number, now: number): number?
	if type(at) ~= "number" then
		return nil
	end
	local left = at + seconds - now
	return if left > 0 then left else nil
end

function LightsRow.pends(kind: string, lit: string, auto: string): boolean
	return kind ~= auto or lit ~= auto
end

function LightsRow.target(venueId: string?, default: string, configFor: (id: string) -> string?): string?
	if venueId == nil then
		return default
	end
	return configFor(venueId)
end

function LightsRow.read(
	target: string,
	attr: string,
	get: (config: string, attr: string) -> unknown,
	token: (...any) -> string
): () -> string
	return function(): string
		return token(get(target, attr))
	end
end

return table.freeze(LightsRow)
