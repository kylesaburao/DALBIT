--!strict
-- One cold offline pass through ORIGINAL VenueTrack.compile for all shipped Hanmadang tracks, sorted exactly as
-- RaveRigVenue's warm-up does. Loaded from an immutable git snapshot by profile_prepare.py; no production mutation.
-- os.clock intervals are elapsed seconds, not FPS or a claim about live Studio/client load. Coarse nested wrappers
-- subtract immediate child inclusive time to report exclusive time; the root's residual captures everything unowned.
local coldStarted = os.clock()
local SeoulManifest = require("../client/SeoulManifest")
local SeoulRoom = require("../client/SeoulRoom")
local SeoulPlan = require("../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowTypes = require("../client/Show/ShowTypes")
local TrackData = require("../client/Show/TrackData")
local TrackCues = require("../client/Show/TrackCues")
local VenueBeams = require("../client/VenueBeams")
local VenueLists = require("../client/VenueLists")
local VenueTrack = require("../client/VenueTrack")
local ClubWarn = require("../client/ClubWarn")
local Meter = require("../client/Show/ProfilePrepare")
local kitSrc, stubsHostSrc = ...
local Kit, _Plan = require("./KitShim")(kitSrc, stubsHostSrc)
local coldSeconds = os.clock() - coldStarted

local function quote(value: string): string
	return '"'
		.. string.gsub(value, '[%z\1-\31\\"]', function(character: string): string
			return string.format("\\u%04x", string.byte(character))
		end)
		.. '"'
end
local function json(value: unknown): string
	if type(value) == "string" then
		return quote(value)
	elseif type(value) == "boolean" then
		return tostring(value)
	elseif type(value) == "number" then
		assert(value == value and math.abs(value) ~= math.huge, "profile_prepare: non-finite measurement")
		return string.format("%.17g", value)
	end
	assert(type(value) == "table", "profile_prepare: unsupported JSON value")
	local record = value :: { [string | number]: unknown }
	local parts: { string } = {}
	if #record > 0 then
		for _, child in record do
			table.insert(parts, json(child))
		end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	local keys: { string } = {}
	for key in record do
		assert(type(key) == "string", "profile_prepare: unsupported JSON key")
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, key in keys do
		table.insert(parts, quote(key) .. ":" .. json(record[key]))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end
local function emit(value: unknown)
	print("PROFILE " .. json(value))
end
local function fail(message: string, detail: string?)
	error("profile_prepare: " .. message .. (if detail ~= nil then ": " .. detail else ""))
end
local function dark(_id: string, _time: number, _beat: number): ShowTypes.BaselineLight
	return { intensity = 0 }
end
local setupStarted = os.clock()
local venue = Kit.ShowVenues.hanmadang
local keys = VenueLists.keys({ [venue.Id] = venue }, Kit.Sound.Playlists, Kit.Sound.Party, venue.Id)
table.sort(keys)
assert(#keys == 34, "profile_prepare: original repertoire is not 34 Hanmadang tracks")
local beams = VenueBeams.of(venue, fail)
local manifest = VenueBeams.manifest(SeoulManifest.build(SeoulPlan, Kit), beams, fail)
assert(#manifest.fixtures == 168, "profile_prepare: original Hanmadang manifest is not 168 heads")
local room = SeoulRoom.build(SeoulPlan, Kit, fail)
local cues = venue.Show.Cues
local cueParams: TrackCues.CueParams = {
	peakMargin = cues.PeakMargin,
	peakMax = cues.PeakMax,
	burstRise = cues.BurstRise,
	burstWindow = cues.BurstWindow,
	burstGap = cues.BurstGap,
}
local deps: VenueTrack.Deps = {
	venueId = venue.Id,
	show = venue.Show,
	kit = VenueBeams.kit(Kit, beams),
	manifest = manifest,
	hardTracks = if venue.Lists.Hard ~= nil then Kit.Sound.Party[venue.Lists.Hard] else {},
	tracks = TrackData,
	baselineSource = dark,
	speedScale = 1,
	room = room,
	trackCues = function(_key: string, analysis: ShowTypes.TrackAnalysis): { TrackCues.Cue }?
		return TrackCues.fromAnalysis(analysis, cueParams)
	end,
	warn = fail,
}
local policy = { flashMaxRate = venue.Show.Flash.MaxRate, reduceMotion = false }
emit({
	kind = "setup",
	coldRequireAndKitSeconds = coldSeconds,
	venueSetupSeconds = os.clock() - setupStarted,
	fixtureCount = #manifest.fixtures,
	keys = keys,
	policy = policy,
	beams = beams,
	forceScene = venue.Show.ForceScene or "",
})
for ordinal, key in keys do
	local analysis = TrackData[key]
	assert(analysis ~= nil, "profile_prepare: no registered analysis for " .. key)
	Meter.reset()
	local started = os.clock()
	local track = VenueTrack.compile(deps, key, analysis.duration, policy, ClubWarn.new(venue.Id, fail))
	local elapsed = os.clock() - started
	assert(#Meter.stack == 0, "profile_prepare: unfinished timed interval")
	assert(track.heads ~= nil and track.room ~= nil, "profile_prepare: original compile lost heads or room")
	emit({
		kind = "track",
		ordinal = ordinal,
		key = key,
		elapsed = elapsed,
		stages = Meter.stats,
		cueCount = #track.heads.score.cues,
		duration = analysis.duration,
		analysisRevision = analysis.revision,
	})
end
print("DONE original Hanmadang profile 34 tracks")
