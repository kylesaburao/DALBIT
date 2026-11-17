--!strict
-- The PlayKit's audio-level rules (brief 70 item 2; docs/ops/gates.md "Audio checks in Play mode"): the sampling window
-- and the summary of an AudioAnalyzer's RmsLevel samples, on plain numbers so the offline test drives it. PlayKitAudio
-- (the client glue) collects the samples and hands them here. One of the modules stageClient copies to the client.
--   PlayKitAudioRules.DEFAULT_SECONDS, MIN_SECONDS, MAX_SECONDS   the sampling window (gates.md reads 2 to 3 seconds; the
--                                  bounds keep a request a short detached sample)
--   PlayKitAudioRules.window(seconds?) -> number   the seconds to sample: the default for nil, else seconds held between
--                                  the bounds
--   PlayKitAudioRules.summarise(listener, source?) -> Summary   Summary { samples, mean, peak, sourceMean?, ratio? }: the
--                                  listener's samples' count, mean and highest; with the source's samples (an analyzer
--                                  wired off the track's own AudioPlayer) their mean and the listener's mean over it
--                                  (the level normalised by the track's own, gates.md), nil while the source is silent
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_audio_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitAudioRules. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitAudioRules.luau.

export type Summary = { samples: number, mean: number, peak: number, sourceMean: number?, ratio: number? }

local DEFAULT_SECONDS = 3
local MIN_SECONDS = 1
local MAX_SECONDS = 10

local PlayKitAudioRules = {}
PlayKitAudioRules.DEFAULT_SECONDS = DEFAULT_SECONDS
PlayKitAudioRules.MIN_SECONDS = MIN_SECONDS
PlayKitAudioRules.MAX_SECONDS = MAX_SECONDS

function PlayKitAudioRules.window(seconds: number?): number
	if seconds == nil then
		return DEFAULT_SECONDS
	end
	return math.clamp(seconds, MIN_SECONDS, MAX_SECONDS)
end

local function mean(samples: { number }): number
	if #samples == 0 then
		return 0
	end
	local sum = 0
	for _, v in samples do
		sum += v
	end
	return sum / #samples
end

local function peak(samples: { number }): number
	local hi = 0
	for _, v in samples do
		hi = math.max(hi, v)
	end
	return hi
end

function PlayKitAudioRules.summarise(listener: { number }, source: { number }?): Summary
	local out: Summary = { samples = #listener, mean = mean(listener), peak = peak(listener) }
	if source ~= nil then
		local sourceMean = mean(source)
		out.sourceMean = sourceMean
		out.ratio = if sourceMean > 0 then out.mean / sourceMean else nil
	end
	return out
end

return table.freeze(PlayKitAudioRules)
