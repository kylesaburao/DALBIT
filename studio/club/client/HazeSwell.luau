--!strict
-- HazeSwell: the haze's swell into each drop (brief 51 items 28, 71 and 73), in both venues. The haze swells over the
-- last bar of a build and eases back over params.EaseBars bars after the drop. The build and the drop are the track's
-- SectionMap's (the one owner of that answer), so item 73's lead-in builds swell as marked ones do.
--   HazeSwell.compile(analysis, sections, params) -> Outcome<Swell>
--     the track's swell windows from SectionMap.compile(analysis, sections) and BeatMap.fromAnalysis(analysis): one per
--     drop whose bar before its downbeat is a build's last bar (lastBuildBar, then dropStart), rising from that bar's
--     start to the drop's downbeat and falling to 0 by the start of the bar params.EaseBars bars after the drop's (the
--     track's end when that bar is past it). A drop with no build bar before it has no window. Reason.InvalidInput when
--     the section map or the beat map refuses the track, or EaseBars isn't a whole count of at least 1
--   HazeSwell.at(swell, songTime) -> number
--     the swell at songTime, 0..1: in a window's rise its share of the way from the rise's start to the downbeat, 1 at
--     the downbeat, then falling in a straight line to 0 at the window's end; 0 outside every window, before the first
--     beat or for a non-finite songTime; where two windows meet, the larger. Allocates nothing
--   HazeSwell.new(tracks, sections, params, warn) -> Host
--     a venue's holder over its logged analyses by Kit.Sound.Assets key (RaveRigVenue's handle.tracks), its section
--     values (Kit.LaserEngine.Sections), its swell values (Kit.HazeSwell) and a ClubWarn warner; one track held at a time
--   HazeSwell.level(host, trackKey, songTime) -> number
--     the playing track's swell (at above): compiled on the first ask for trackKey and held while it plays. 0 with no
--     track (nil), and 0, warned once per track, for a key tracks doesn't hold or a track compile refuses
-- Pure: no Roblox API and no Kit; every value is passed in. State: each host's own; the module holds none. ModuleScript
-- at ReplicatedStorage.DalbitClub.HazeSwell. Mirror of studio/club/client/HazeSwell.luau. Test:
-- studio/club/tests/show/haze_swell.luau.
local BeatMap = require("./Show/BeatMap")
local SectionMap = require("./Show/Laser/SectionMap")
local ShowNames = require("./Show/ShowNames")
local ShowTypes = require("./Show/ShowTypes")
local ClubWarn = require("./ClubWarn")

type Outcome<T> = ShowTypes.Outcome<T>
type TrackAnalysis = ShowTypes.TrackAnalysis

-- Kit.HazeSwell
export type Params = { EaseBars: number }

-- one drop's swell in beats: rising over [rise, peak), 1 at peak (the drop's downbeat), falling to 0 at fall
export type Window = { rise: number, peak: number, fall: number }

export type Swell = { beats: BeatMap.BeatMap, windows: { Window } }

export type Host = {
	tracks: { [string]: TrackAnalysis },
	sections: SectionMap.Params,
	params: Params,
	warn: ClubWarn.Warner,
	key: string?,
	swell: Swell?,
}

local FULL = 1 -- the swell at a drop's downbeat: the haze's own top

local HazeSwell = {}

-- each drop's window, from the bar before it when that bar ends a build
local function windowsOf(map: SectionMap.Map, easeBars: number): { Window }
	local bars, out = map.bars, {}
	for i = 2, #bars do
		local drop, before = bars[i], bars[i - 1]
		if drop.dropStart and before.lastBuildBar then
			local after = bars[i + easeBars]
			local fall = if after ~= nil then after.startBeat else map.endBeat
			table.insert(out, { rise = before.startBeat, peak = drop.startBeat, fall = fall })
		end
	end
	return out
end

function HazeSwell.compile(analysis: TrackAnalysis, sections: SectionMap.Params, params: Params): Outcome<Swell>
	local invalid: Outcome<Swell> = { ok = false, reason = ShowNames.Reason.InvalidInput }
	local ease = params.EaseBars
	if not (BeatMap.isFinite(ease) and ease >= 1 and ease == math.floor(ease)) then
		return invalid
	end
	local map = SectionMap.compile(analysis, sections)
	local beats = BeatMap.fromAnalysis(analysis)
	if not map.ok or not beats.ok then
		return invalid
	end
	return { ok = true, value = { beats = beats.value, windows = windowsOf(map.value, ease) } }
end

-- one window's swell at a beat
local function windowAt(w: Window, beat: number): number
	if beat < w.rise or beat >= w.fall then
		return 0
	end
	if beat < w.peak then
		return (beat - w.rise) / (w.peak - w.rise)
	end
	return FULL - (beat - w.peak) / (w.fall - w.peak)
end

function HazeSwell.at(swell: Swell, songTime: number): number
	if not BeatMap.isFinite(songTime) then
		return 0
	end
	local beat = BeatMap.beatAt(swell.beats, songTime)
	if beat == nil then
		return 0
	end
	local level = 0
	for _, w in swell.windows do
		level = math.max(level, windowAt(w, beat))
	end
	return math.clamp(level, 0, FULL)
end

function HazeSwell.new(
	tracks: { [string]: TrackAnalysis },
	sections: SectionMap.Params,
	params: Params,
	warn: ClubWarn.Warner
): Host
	return { tracks = tracks, sections = sections, params = params, warn = warn, key = nil, swell = nil }
end

-- the held track's swell, compiled when trackKey is new
local function swellOf(host: Host, trackKey: string): Swell?
	if host.key == trackKey then
		return host.swell
	end
	host.key, host.swell = trackKey, nil
	local analysis = host.tracks[trackKey]
	if analysis == nil then
		host.warn("the track has no logged analysis; its haze has no swell", trackKey)
		return nil
	end
	local made = HazeSwell.compile(analysis, host.sections, host.params)
	if not made.ok then
		host.warn("the section map refuses the track; its haze has no swell", trackKey .. ": " .. made.reason)
		return nil
	end
	host.swell = made.value
	return host.swell
end

function HazeSwell.level(host: Host, trackKey: string?, songTime: number): number
	if trackKey == nil then
		return 0
	end
	local swell = swellOf(host, trackKey)
	return if swell ~= nil then HazeSwell.at(swell, songTime) else 0
end

return table.freeze(HazeSwell)
