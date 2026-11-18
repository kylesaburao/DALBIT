--!strict
-- The sky cue's pure rules (brief 70 item 2, PlayKitSky): which cues are valid and whether a cue's ease is over. Pure
-- Luau, no Roblox API; PlayKitSky reads SkySync and passes the values in.
--   PlayKitSkyRules.cues(keyNames, cycle) -> { string }   the valid cues: the key names sorted, then the cycle cue
--   PlayKitSkyRules.check(cue, cues) -> string?           nil when `cue` is one of `cues`, else why not (the valid ones
--                                  in the message)
--   PlayKitSkyRules.ready(now, cueAt, ease) -> boolean    whether `ease` seconds have passed since `cueAt` (the same
--                                  clock, GetServerTimeNow); a cue never applied (cueAt nil) is ready
--   PlayKitSkyRules.applied(cueAt, setAt) -> boolean      whether the server has applied a cue set at `setAt`: its
--                                  CueAt is a number at or after `setAt` (the same clock, GetServerTimeNow)
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sky_go_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitSkyRules. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitSkyRules.luau.

local PlayKitSkyRules = {}

function PlayKitSkyRules.cues(keyNames: { string }, cycle: string): { string }
	local out = table.clone(keyNames)
	table.sort(out)
	table.insert(out, cycle)
	return out
end

function PlayKitSkyRules.check(cue: string, cues: { string }): string?
	if table.find(cues, cue) ~= nil then
		return nil
	end
	return "no sky cue named " .. cue .. "; valid: " .. table.concat(cues, " ")
end

function PlayKitSkyRules.ready(now: number, cueAt: number?, ease: number): boolean
	return cueAt == nil or now - cueAt >= ease
end

function PlayKitSkyRules.applied(cueAt: number?, setAt: number): boolean
	return cueAt ~= nil and cueAt >= setAt
end

return table.freeze(PlayKitSkyRules)
