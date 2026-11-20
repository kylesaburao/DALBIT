--!strict
-- Offline scene-numerics adapter for `numerics generate`/`check` (tools/rs/numerics), executed in the mirror of studio/ beside
-- studio/club/tests/PreparedExport.luau.
-- It extracts the existing family SceneData contract from authoritative preparation or the saved full oracle.
-- Inputs (...): Kit chunk, Roblox stubs host, mode (coverage/first/all/oracle/verify), read paths (newline-joined) and,
-- for a generating mode, optionally `only`: nil does every track the mode names; "venueId/trackKey" does that track alone
-- (no inventory record); "" does none (the inventory and the Kit reads alone). The generator runs one process per `only`
-- and joins their records, so the tracks compile side by side.
-- No planning in coverage/oracle mode. Coverage mode reports the given read paths' values on a plain Kit. A generating
-- mode traces Kit (KitReads) and reports what the compile read. Verify mode compiles all tracks on a Kit pruned to the
-- given read paths.
local EclipseManifest = require("../client/EclipseManifest")
local EclipseRoom = require("../client/EclipseRoom")
local SeoulManifest = require("../client/SeoulManifest")
local SeoulRoom = require("../client/SeoulRoom")
local SeoulPlan = require("../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local PreparedTypes = require("../client/PreparedSceneData")
local EclipseShow = require("../client/EclipseShow")
local ShowNames = require("../client/Show/ShowNames")
local FullTypes = require("../client/PreparedTrackTypes")
local ShowTypes = require("../client/Show/ShowTypes")
local TrackData = require("../client/Show/TrackData")
local TrackCues = require("../client/Show/TrackCues")
local VenueHeadLimits = require("../client/VenueHeadLimits")
local VenueLists = require("../client/VenueLists")
local VenueTrack = require("../client/VenueTrack")
local KitLoad = require("../../npc/tests/kitload")
local KitReads = require("./KitReads")
local Plan = require("../../build/Plan")
local kitSrc, stubsHostSrc, mode, readPathsText, only = ...

local RECORD = "PREPARED "
local FIRST_VENUE, FIRST_TRACK = "hanmadang", "StadiumBigRoomHouseD"
local MODE_COVERAGE, MODE_FIRST, MODE_ORACLE, MODE_VERIFY = "coverage", "first", "oracle", "verify"
local NUMBER_TAG = "__preparedNumber"
local POSITIVE_INFINITY, NEGATIVE_INFINITY = "positiveInfinity", "negativeInfinity"
local READ_PATH_SEPARATOR = "\n"
local ONLY_SEPARATOR = "/"
local ONLY_NONE = ""
local readPaths = if readPathsText ~= "" then string.split(readPathsText, READ_PATH_SEPARATOR) else {}

-- Kit for this mode, and the trace of a generating mode.
local function loadKit(): (any, KitReads.Trace?)
	if mode == MODE_COVERAGE then
		return KitLoad.load(kitSrc, stubsHostSrc, Plan), nil
	end
	local stand, frozen = KitReads.deferFreeze()
	local kit = KitLoad.load(kitSrc, stubsHostSrc, Plan, { table = stand })
	if mode == MODE_VERIFY then
		print("PHASE verify reads pruned keys=" .. KitReads.prune(kit, Plan, frozen, readPaths))
		return kit, nil
	end
	return kit, KitReads.trace(kit, Plan, frozen)
end

local Kit, kitTrace = loadKit()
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

-- The complete artifact is an explicit experiment-only input; ordinary/check modes never require it.
local function oracle(venue: string, key: string): FullTypes.PreparedTrack?
	local saved = require("../client/PreparedData/Index")
	return saved.get(venue, key)
end

local onlyVenue: string? = nil
local onlyKey: string? = nil
if only ~= nil and only ~= ONLY_NONE then
	local parts = string.split(only, ONLY_SEPARATOR)
	onlyVenue, onlyKey = parts[1], parts[2]
end

for _, venue in VENUES do
	if onlyVenue ~= nil and venue.Id ~= onlyVenue then
		continue
	end
	local keys = VenueLists.keys({ [venue.Id] = venue }, Kit.Sound.Playlists, Kit.Sound.Party, venue.Id)
	table.sort(keys)
	local policies: { ShowTypes.ComfortPolicy } = {
		{ flashMaxRate = venue.Show.Flash.MaxRate, reduceMotion = false },
		{ flashMaxRate = venue.Show.Flash.CalmRate, reduceMotion = true },
	}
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

	if onlyKey == nil then
		local inventory: { [string]: { duration: number, analysisRevision: number, scenes: { string } } } = {}
		for _, key in keys do
			local analysis = TrackData[key]
			assert(analysis ~= nil, "extract_numerics: shipped track has no analysis: " .. key)
			local config = EclipseShow.config(deps.manifest, deps.kit, TrackData, key, analysis.duration, dark, fail)
			assert(config.ok, "extract_numerics: no configuration: " .. key)
			local scenes: { string } = {}
			if config.ok then
				local specs = config.value.specs
				for _, id: ShowTypes.SceneId in config.value.scenes do
					if id ~= ShowNames.SceneId.Baseline and specs ~= nil and specs[id] ~= nil then
						table.insert(scenes, id)
					end
				end
			end
			table.sort(scenes)
			inventory[key] = { duration = analysis.duration, analysisRevision = analysis.revision, scenes = scenes }
		end
		print(RECORD .. json({
			venueId = venue.Id,
			keys = keys,
			tracks = inventory,
			kind = PreparedTypes.Kind,
			schemaVersion = PreparedTypes.SchemaVersion,
			inputVersion = PreparedTypes.InputVersion,
		}))
	end
	if
		mode == MODE_COVERAGE
		or only == ONLY_NONE
		or ((mode == MODE_FIRST or mode == MODE_ORACLE) and venue.Id ~= FIRST_VENUE)
	then
		continue
	end
	for _, key in keys do
		if onlyKey ~= nil and key ~= onlyKey then
			continue
		end
		if (mode == MODE_FIRST or mode == MODE_ORACLE) and key ~= FIRST_TRACK then
			continue
		end
		local analysis = TrackData[key]
		local started = os.clock()
		print("PHASE numerical source " .. venue.Id .. "/" .. key .. " start")
		local full = if mode == MODE_ORACLE then oracle(venue.Id, key) else nil
		if mode ~= MODE_ORACLE then
			local made = VenueTrack.prepare(deps, key, analysis.duration, policies)
			assert(made.ok, "extract_numerics: authoritative preparation failed: " .. key)
			if made.ok then
				full = made.value
			end
		end
		assert(full ~= nil, "extract_numerics: no complete oracle: " .. key)
		local data = VenueTrack.extractNumerics(full)
		print(string.format("PHASE numerical source %s/%s done seconds=%.6f", venue.Id, key, os.clock() - started))
		started = os.clock()
		local encoded = json({ data = data })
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

if mode ~= MODE_VERIFY then
	local paths = if kitTrace ~= nil then kitTrace.paths() else readPaths
	local plainKit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
	print(RECORD .. json({ kitReads = KitReads.evaluate(plainKit, Plan, paths) }))
end
