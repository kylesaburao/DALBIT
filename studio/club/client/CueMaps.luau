--!strict
-- ECLIPSE's published cue maps (brief 41 answer 13, item 18): a track's cues come from its hand map
-- (Kit.ClubLife.Cues), else from its analysis (Show/TrackData through Show/TrackCues, encoded by ClubCues.encode into
-- the same map string), else it has none (""). Hand maps always win. ClubLife publishes the result as
-- ReplicatedStorage.ClubLife's CueMap_<key>, so ClubRig, ClubCues and every other reader of the attribute take the
-- analysis cues of a track without a hand map unchanged. Pure Luau: no Roblox API and no Kit, the values passed in.
--
--   CueMaps.params(cueKit) -> TrackCues.CueParams
--       Kit.ClubLife.Show.Cues (by Kit's names) as TrackCues' CueParams
--   CueMaps.resolve(lists, hand, tracks, params) -> ({ [key]: map }, { string })
--       every key on lists (Kit.Sound.Playlists.Eclipse and Kit.Sound.Party.Eclipse; a key on both counted once): its
--       hand map when hand[key] is a non-empty string, else the encoded TrackCues.fromAnalysis(tracks[key], params)
--       list when tracks holds the key, else "". Also the warning lines, at most one per key and reason, sorted by key,
--       each "CueMaps: <key> ...": a key with neither a hand map nor an analysis (no cues at all), an analysis that
--       gives no cues (TrackCues' report reason), one with no bursts (its bursts reason), sections TrackCues skipped,
--       and cues the map string can't hold (ClubCues.encode's count). The caller warns each line once, at publish.
-- Tested by studio/club/tests/cuemaps.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.CueMaps. Mirror of studio/club/client/CueMaps.luau in the project folder.
local ClubCues = require("./ClubCues")
local ShowTypes = require("./Show/ShowTypes")
local TrackCues = require("./Show/TrackCues")

type TrackAnalysis = ShowTypes.TrackAnalysis

-- Kit.ClubLife.Show.Cues: TrackCues.CueParams' values by Kit's names
export type CueKit = { PeakMargin: number, PeakMax: number, BurstRise: number, BurstWindow: number, BurstGap: number }

local PREFIX = "CueMaps: "
local NO_MAP = ""
local NO_SOURCE = " has no hand cue map and no track data, so it runs without cues"
local NO_CUES = " analysis gives no cues: "
local NO_BURSTS = " analysis gives no bursts: "
local SKIPPED_SECTIONS = " analysis sections skipped for a beat that isn't finite: "
local SKIPPED_CUES = " analysis cues left out, their time or kind not one a cue map holds: "

local CueMaps = {}

function CueMaps.params(cueKit: CueKit): TrackCues.CueParams
	return {
		peakMargin = cueKit.PeakMargin,
		peakMax = cueKit.PeakMax,
		burstRise = cueKit.BurstRise,
		burstWindow = cueKit.BurstWindow,
		burstGap = cueKit.BurstGap,
	}
end

-- the analysis's cues as a map string, with its warnings appended to lines
local function fromAnalysis(
	key: string,
	analysis: TrackAnalysis,
	params: TrackCues.CueParams,
	lines: { string }
): string
	local made, report = TrackCues.fromAnalysis(analysis, params)
	if report.reason ~= nil then
		table.insert(lines, PREFIX .. key .. NO_CUES .. report.reason)
		return NO_MAP
	end
	if report.bursts ~= nil then
		table.insert(lines, PREFIX .. key .. NO_BURSTS .. report.bursts)
	end
	if report.skipped > 0 then
		table.insert(lines, PREFIX .. key .. SKIPPED_SECTIONS .. tostring(report.skipped))
	end
	local cues: { ClubCues.Cue } = table.create(#made)
	for i, cue in made do
		cues[i] = { t = cue.t, kind = cue.kind, peak = cue.peak }
	end
	local map, left = ClubCues.encode(cues)
	if left > 0 then
		table.insert(lines, PREFIX .. key .. SKIPPED_CUES .. tostring(left))
	end
	return map
end

function CueMaps.resolve(
	lists: { { string } },
	hand: { [string]: string },
	tracks: { [string]: TrackAnalysis },
	params: TrackCues.CueParams
): ({ [string]: string }, { string })
	local keys: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, list in lists do
		for _, key in list do
			if seen[key] == nil then
				seen[key] = true
				table.insert(keys, key)
			end
		end
	end
	table.sort(keys)
	local maps: { [string]: string } = {}
	local lines: { string } = {}
	for _, key in keys do
		local own = hand[key]
		local analysis = tracks[key]
		if own ~= nil and own ~= NO_MAP then
			maps[key] = own
		elseif analysis ~= nil then
			maps[key] = fromAnalysis(key, analysis, params, lines)
		else
			maps[key] = NO_MAP
			table.insert(lines, PREFIX .. key .. NO_SOURCE)
		end
	end
	return maps, lines
end

return table.freeze(CueMaps)
