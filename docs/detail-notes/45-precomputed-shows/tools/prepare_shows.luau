--!strict
-- Offline adapter for generate.py, executed at studio/club/tests/PreparedExport.luau by luau_bundle's mirror.
-- It calls the authoritative VenueTrack.prepare over the same venue adapters as RaveRigVenue.
-- Inputs (...): Kit chunk, Roblox stubs host, mode (coverage/first/all). Output is canonical JSON records.
local EclipseManifest = require("../client/EclipseManifest")
local EclipseRoom = require("../client/EclipseRoom")
local SeoulManifest = require("../client/SeoulManifest")
local SeoulRoom = require("../client/SeoulRoom")
local SeoulPlan = require("../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local PreparedTypes = require("../client/PreparedTrackTypes")
local ShowTypes = require("../client/Show/ShowTypes")
local TrackData = require("../client/Show/TrackData")
local TrackCues = require("../client/Show/TrackCues")
local VenueHeadLimits = require("../client/VenueHeadLimits")
local VenueLists = require("../client/VenueLists")
local VenueTrack = require("../client/VenueTrack")
local kitSrc, stubsHostSrc, mode = ...
local Kit, Plan = require("./KitShim")(kitSrc, stubsHostSrc)

local RECORD = "PREPARED "
local FIRST_VENUE, FIRST_TRACK = "hanmadang", "StadiumBigRoomHouseD"
local MODE_COVERAGE, MODE_FIRST = "coverage", "first"
local NUMBER_TAG = "__preparedNumber"
local POSITIVE_INFINITY, NEGATIVE_INFINITY = "positiveInfinity", "negativeInfinity"
local VENUES = { Kit.ShowVenues.eclipse, Kit.ShowVenues.hanmadang }

local function quote(value: string): string
	local escaped = string.gsub(value, '[%z\1-\31\\"]', function(character: string): string
		return string.format("\\u%04x", string.byte(character))
	end)
	return '"' .. escaped .. '"'
end

local function json(value: unknown, path: string?): string
	local here = if path ~= nil then path else "root"
	if type(value) == "string" then
		return quote(value)
	elseif type(value) == "boolean" then
		return tostring(value)
	elseif type(value) == "number" then
		assert(value == value, "prepare_shows: NaN cannot be saved")
		if math.abs(value) == math.huge then
			return "{"
				.. quote(NUMBER_TAG)
				.. ":"
				.. quote(if value > 0 then POSITIVE_INFINITY else NEGATIVE_INFINITY)
				.. "}"
		end
		return string.format("%.17g", value)
	end
	assert(type(value) == "table", "prepare_shows: non-data value " .. type(value) .. " at " .. here)
	local record = value :: { [string | number]: unknown }
	local keys: { string | number } = {}
	local numeric = true
	for key in record do
		assert(type(key) == "string" or type(key) == "number", "prepare_shows: unsupported table key")
		numeric = numeric and type(key) == "number"
		table.insert(keys, key)
	end
	table.sort(keys, function(a: string | number, b: string | number): boolean
		if type(a) == "number" and type(b) == "number" then
			return a < b
		end
		return tostring(a) < tostring(b)
	end)
	local parts: { string } = {}
	if numeric and #keys > 0 then
		for i, key in keys do
			assert(key == i, "prepare_shows: sparse or mixed numeric table")
			table.insert(parts, json(record[key], here .. "." .. tostring(key)))
		end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	for _, key in keys do
		assert(type(key) == "string", "prepare_shows: mixed table")
		table.insert(parts, quote(key) .. ":" .. json(record[key], here .. "." .. tostring(key)))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function fail(message: string, detail: string?)
	error("prepare_shows: " .. message .. (if detail ~= nil then ": " .. detail else ""))
end

local function dark(_id: string, _time: number, _beat: number): ShowTypes.BaselineLight
	return { intensity = 0 }
end

for _, venue in VENUES do
	local keys = VenueLists.keys({ [venue.Id] = venue }, Kit.Sound.Playlists, Kit.Sound.Party, venue.Id)
	table.sort(keys)
	local policies: { ShowTypes.ComfortPolicy } = {
		{ flashMaxRate = venue.Show.Flash.MaxRate, reduceMotion = false },
		{ flashMaxRate = venue.Show.Flash.CalmRate, reduceMotion = true },
	}
	print(RECORD .. json({
		venueId = venue.Id,
		keys = keys,
		policies = policies,
		schemaVersion = PreparedTypes.SchemaVersion,
		inputVersion = PreparedTypes.InputVersion,
	}))
	if mode == MODE_COVERAGE then
		continue
	end
	if mode == MODE_FIRST and venue.Id ~= FIRST_VENUE then
		continue
	end
	local limits = VenueHeadLimits.of(venue, fail)
	local manifest = if venue.Id == FIRST_VENUE
		then SeoulManifest.build(SeoulPlan, Kit)
		else EclipseManifest.build(Plan, Kit)
	local room = if venue.Id == FIRST_VENUE
		then SeoulRoom.build(SeoulPlan, Kit, fail)
		else EclipseRoom.build(Plan, Kit, fail)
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
		kit = VenueHeadLimits.kit(Kit, limits),
		manifest = VenueHeadLimits.manifest(manifest, limits, fail),
		hardTracks = if venue.Lists.Hard ~= nil then Kit.Sound.Party[venue.Lists.Hard] else {},
		tracks = TrackData,
		baselineSource = dark,
		speedScale = if venue.Id == FIRST_VENUE then 1 else EclipseManifest.speedScale(Kit.ClubLife.Rave.Cones),
		room = room,
		trackCues = function(_key: string, analysis: ShowTypes.TrackAnalysis): { TrackCues.Cue }?
			return TrackCues.fromAnalysis(analysis, cueParams)
		end,
		warn = fail,
	}
	for _, key in keys do
		if mode == MODE_FIRST and key ~= FIRST_TRACK then
			continue
		end
		local analysis = TrackData[key]
		assert(analysis ~= nil, "prepare_shows: shipped track has no analysis: " .. key)
		local started = os.clock()
		print("PHASE prepare " .. venue.Id .. "/" .. key .. " start")
		local made = VenueTrack.prepare(deps, key, analysis.duration, policies)
		assert(made.ok, "prepare_shows: preparation failed for " .. venue.Id .. "/" .. key)
		print(string.format("PHASE prepare %s/%s done seconds=%.6f", venue.Id, key, os.clock() - started))
		if made.ok then
			started = os.clock()
			print("PHASE encode " .. venue.Id .. "/" .. key .. " start")
			local encoded = json({ data = made.value, analysisRevision = analysis.revision })
			print(
				string.format(
					"PHASE encode %s/%s done transport_bytes=%d seconds=%.6f",
					venue.Id,
					key,
					#encoded,
					os.clock() - started
				)
			)
			print(RECORD .. encoded)
		end
	end
end
