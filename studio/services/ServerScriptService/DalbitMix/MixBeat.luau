--!strict
-- MixBeat: a track's MixRules.MixTrack from a club beat source, kept per key. Pure Luau with no Roblox API: the club's
-- beat (ClubBeat's functions over a Track, and the analysis's length) comes in as a Club, so the offline tests drive it.
-- ModuleScript at ServerScriptService.DalbitMix.MixBeat.
--
--   MixBeat.new(club) -> Beat<T>
--   beat.trackOf(key) -> MixTrack?   the key's MixTrack, built once (phrases listed once) and kept; nil when the club has
--       no track for the key or no length yet (asked again at the next call: the club's source may still be loading)
-- Club<T>: track(key) the club's track or nil; bpm, beats, timeAt, phrases the club's functions over a track (ClubBeat's
-- bpm field, beats, timeAt and phrases); lengthOf(key) the analysis's duration in song seconds.
-- Types: Club, Beat. Offline test: tests/mix_beat.luau.
local MixRules = require("../../ReplicatedStorage/DalbitMix/MixRules")

export type Club<T> = {
	track: (key: string) -> T?,
	bpm: (track: T) -> number,
	beats: (track: T, seconds: number) -> number?,
	timeAt: (track: T, beats: number) -> number?,
	phrases: (track: T) -> { number },
	lengthOf: (key: string) -> number?,
}

export type Beat = { trackOf: (key: string) -> MixRules.MixTrack? }

local MixBeat = {}

function MixBeat.new<T>(club: Club<T>): Beat
	local built: { [string]: MixRules.MixTrack } = {}

	local function trackOf(key: string): MixRules.MixTrack?
		local kept = built[key]
		if kept ~= nil then
			return kept
		end
		local t = club.track(key)
		local length = club.lengthOf(key)
		if t == nil or length == nil then
			return nil
		end
		local made: MixRules.MixTrack = {
			bpm = club.bpm(t),
			length = length,
			phrases = club.phrases(t),
			beatsAt = function(seconds: number): number?
				return club.beats(t, seconds)
			end,
			timeAt = function(beats: number): number?
				return club.timeAt(t, beats)
			end,
		}
		built[key] = made
		return made
	end

	return { trackOf = trackOf }
end

return table.freeze(MixBeat)
