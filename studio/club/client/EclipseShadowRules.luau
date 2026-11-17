--!strict
-- The shadow run's per-frame decisions (EclipseShadow), pure so the offline test (studio/club/tests/eclipseshadowrules.luau)
-- drives them. Values in, values out; no Roblox API.
--   EclipseShadowRules.reduceMotion(calmName, flag) -> boolean
--       true when calmName (the attribute name ClubLife publishes) is a string and flag (the player's attribute of
--       that name) is true
--   EclipseShadowRules.beatGap(given, logged, secondsPerMinute) -> number
--       the seconds of one beat: secondsPerMinute over the tempo Kit gives, else over the logged analysis's mean
--       tempo, else 0 (no tempo known)
--   EclipseShadowRules.ready(fromTrackData, warmed) -> boolean?
--       whether a frame steps: true for a track without TrackData; for a TrackData track its warm-up result (true
--       prepared, false its prepare raised), or nil while it is not yet warmed, so the frame counts nothing
-- ModuleScript at ReplicatedStorage.DalbitClub.EclipseShadowRules. Mirror of studio/club/client/EclipseShadowRules.luau
-- in the project folder.
local EclipseShadowRules = {}

function EclipseShadowRules.reduceMotion(calmName: any, flag: any): boolean
	return type(calmName) == "string" and flag == true
end

function EclipseShadowRules.beatGap(given: number?, logged: number?, secondsPerMinute: number): number
	local bpm = if given ~= nil then given else logged
	return if bpm ~= nil then secondsPerMinute / bpm else 0
end

function EclipseShadowRules.ready(fromTrackData: boolean, warmed: boolean?): boolean?
	return if fromTrackData then warmed else true
end

return table.freeze(EclipseShadowRules)
