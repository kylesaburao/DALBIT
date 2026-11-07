--!strict
-- Bounded test-only loader: run the real session/core source with counted planner
-- dependencies. No production source or frozen module is changed. Main parity's
-- documented command supplies these four source strings through luau_bundle; a suite that also compiles through the
-- EclipseShow adapter (rave_show) supplies its source too.
-- A SceneMemo keeps each distinct scene context's first real family.prepareData result for one process, so repeated
-- oracle compiles still run every other compile step on the real sources. Sharing relies on prepareData being a pure
-- function of its SceneContext (SceneTypes): no comfort or session value enters it, and a hit needs an exact deep match
-- of the whole context against a copy taken at the first call, so a changed or mutated manifest, spec, analysis or
-- grouping misses. A kept result is deep-frozen, as the shipped numerics are, so a compile writing into one raises.
local _VenueShow = require("../../client/VenueShow")
local _VenueTrack = require("../../client/VenueTrack")
local _ShowCore = require("../../client/Show/ShowCore")
local _ShowCompile = require("../../client/Show/ShowCompile")
local _EclipseShow = require("../../client/EclipseShow")
local SceneTypes = require("../../client/Show/SceneTypes")
local Scenes = require("../../client/Show/Scenes")
local RoomShow = require("../../client/Show/RoomShow")
local Transitions = require("../../client/Show/Transitions")
local ScenePlan = require("../../client/Show/ScenePlan")
local Groupings = require("../../client/Show/Groupings")
local HeadOnsets = require("../../client/Show/HeadOnsets")
local Fixture = require("./prepared_parity_fixture")

export type Sources = { venue: string, track: string, core: string, compile: string, eclipse: string? }
export type Probe = {
	module: typeof(_VenueShow),
	track: typeof(_VenueTrack),
	-- the adapter over this probe's compile; nil when Sources gave no eclipse
	eclipse: typeof(_EclipseShow)?,
	calls: { [string]: number },
}
type MemoEntry = { context: unknown, data: SceneTypes.PreparedFamilyScene }
-- entries by scene id, then by the context's shortest beat, so a lookup only deep-compares likely matches
export type SceneMemo = { [string]: { [number]: { MemoEntry } } }
local Probe = {}

local FAMILY_SCENE_PREFIX = "family.prepareData."
Probe.FamilyScenePrefix = FAMILY_SCENE_PREFIX

local ENTRY_POINTS: { [string]: string } = table.freeze({
	Core = "ShowCore.new",
	Compile = "ShowCompile.compile",
	Forced = "ShowCompile.forced",
	Plan = "ScenePlan.compile",
	Transitions = "Transitions.compile",
	Family = "family.prepareData",
	Cue = "family.prepareCue",
	Room = "RoomShow.compile",
	Groups = "Groupings.form",
	Onsets = "HeadOnsets.fromCompiled",
})
Probe.EntryPoints = ENTRY_POINTS

local NATIVE: { [string]: unknown } = {
	["Show/Beat"] = require("../../client/Show/Beat"),
	["Show/BeatMap"] = require("../../client/Show/BeatMap"),
	["Show/EventCursor"] = require("../../client/Show/EventCursor"),
	["Show/RoomEvents"] = require("../../client/Show/RoomEvents"),
	["Show/RoomNames"] = require("../../client/Show/RoomNames"),
	["Show/RoomTypes"] = require("../../client/Show/RoomTypes"),
	["Show/ScenePlan"] = require("../../client/Show/ScenePlan"),
	["Show/Semantic"] = require("../../client/Show/Semantic"),
	["Show/ShowCore"] = require("../../client/Show/ShowCore"),
	["Show/ShowNames"] = require("../../client/Show/ShowNames"),
	["Show/ShowTypes"] = require("../../client/Show/ShowTypes"),
	["Show/TrackCues"] = require("../../client/Show/TrackCues"),
	["Show/Aim"] = require("../../client/Show/Aim"),
	["Show/KeyedRandom"] = require("../../client/Show/KeyedRandom"),
	["ClubWarn"] = require("../../client/ClubWarn"),
	["EclipseAnalysis"] = require("../../client/EclipseAnalysis"),
	["EclipseManifest"] = require("../../client/EclipseManifest"),
	["EclipseShowNames"] = require("../../client/EclipseShowNames"),
	["EclipseShow"] = require("../../client/EclipseShow"),
	["PreparedTrackTypes"] = require("../../client/PreparedTrackTypes"),
	["PreparedSceneData"] = require("../../client/PreparedSceneData"),
	["Show/PreparedShow"] = require("../../client/Show/PreparedShow"),
	["Show/Laser/LaserHost"] = require("../../client/Show/Laser/LaserHost"),
	["Show/Comfort"] = require("../../client/Show/Comfort"),
	["Show/Compositor"] = require("../../client/Show/Compositor"),
	["Show/Energy"] = require("../../client/Show/Energy"),
	["Show/Manifest"] = require("../../client/Show/Manifest"),
	["Show/ShowCompile"] = require("../../client/Show/ShowCompile"),
	["Show/CueFrame"] = require("../../client/Show/CueFrame"),
	["Show/Transitions"] = require("../../client/Show/Transitions"),
	["Show/HeadOnsets"] = require("../../client/Show/HeadOnsets"),
	["Show/Vec"] = require("../../client/Show/Vec"),
	["Show/SceneTypes"] = require("../../client/Show/SceneTypes"),
	["Show/BaselineScan"] = require("../../client/Show/BaselineScan"),
	["Show/Orbit"] = require("../../client/Show/Orbit"),
	["Show/Hammer"] = require("../../client/Show/Hammer"),
	["Show/Patterns"] = require("../../client/Show/Patterns"),
	["Show/Envelopes"] = require("../../client/Show/Envelopes"),
	["Show/Groupings"] = require("../../client/Show/Groupings"),
	["Show/Scenes"] = require("../../client/Show/Scenes"),
	["Show/FlashGuard"] = require("../../client/Show/FlashGuard"),
	["RoomBlasts"] = require("../../client/RoomBlasts"),
	["VenueShowNames"] = require("../../client/VenueShowNames"),
}

-- context's result from memo, or family's real one, kept for the next equal context
local function remembered(
	memo: SceneMemo,
	family: SceneTypes.PatternFamily,
	context: SceneTypes.SceneContext
): SceneTypes.PreparedFamilyScene
	local byBeat = memo[context.sceneId]
	if byBeat == nil then
		byBeat = {}
		memo[context.sceneId] = byBeat
	end
	local entries = byBeat[context.shortestBeat]
	if entries == nil then
		entries = {}
		byBeat[context.shortestBeat] = entries
	end
	for _, entry in entries do
		if Fixture.difference(context, entry.context) == nil then
			return entry.data
		end
	end
	local data = family.prepareData(context)
	Fixture.freezeAll(data)
	table.insert(entries, { context = Fixture.copy(context), data = data })
	return data
end

function Probe.new(sources: Sources, memo: SceneMemo?): Probe
	local calls: { [string]: number } = {}
	local function hit(name: string)
		calls[name] = (calls[name] or 0) + 1
	end
	local scenes = table.clone(Scenes)
	scenes.family = function(pattern)
		local family = Scenes.family(pattern)
		if family == nil then
			return nil
		end
		local counted = table.clone(family)
		counted.prepareData = function(context)
			hit(ENTRY_POINTS.Family)
			hit(FAMILY_SCENE_PREFIX .. pattern)
			return if memo ~= nil then remembered(memo, family, context) else family.prepareData(context)
		end
		counted.bind = function(context, data)
			local bound = family.bind(context, data)
			local prepared = table.clone(bound)
			prepared.prepareCue = function(cue, scale)
				hit(ENTRY_POINTS.Cue)
				return bound.prepareCue(cue, scale)
			end
			return prepared
		end
		return counted
	end
	local room = table.clone(RoomShow)
	room.compile = function(config)
		hit(ENTRY_POINTS.Room)
		return RoomShow.compile(config)
	end
	local transitions = table.clone(Transitions)
	transitions.compile = function(compiled)
		hit(ENTRY_POINTS.Transitions)
		return Transitions.compile(compiled)
	end
	local scenePlan = table.clone(ScenePlan)
	scenePlan.compile = function(...)
		hit(ENTRY_POINTS.Plan)
		return ScenePlan.compile(...)
	end
	local groupings = table.clone(Groupings)
	groupings.form = function(...)
		hit(ENTRY_POINTS.Groups)
		return Groupings.form(...)
	end
	local headOnsets = table.clone(HeadOnsets)
	headOnsets.fromCompiled = function(...)
		hit(ENTRY_POINTS.Onsets)
		return HeadOnsets.fromCompiled(...)
	end
	local overrides: { [string]: unknown } = {
		["Show/Scenes"] = scenes,
		["Show/RoomShow"] = room,
		["Show/Transitions"] = transitions,
		["Show/ScenePlan"] = scenePlan,
		["Show/Groupings"] = groupings,
		["Show/HeadOnsets"] = headOnsets,
	}
	local function loadSource(source: string, moduleName: string): unknown
		local chunk, reason = loadstring(source, moduleName)
		assert(chunk ~= nil, reason)
		local env = table.clone(getfenv())
		env.require = function(path: string): unknown
			local key: string
			if string.sub(path, 1, 3) == "../" then
				key = string.sub(path, 4)
			else
				assert(string.sub(path, 1, 2) == "./", "probe requires explicit relative imports")
				key = string.sub(path, 3)
				if string.sub(moduleName, 1, 5) == "Show/" then
					key = "Show/" .. key
				end
			end
			local override = overrides[key]
			if override ~= nil then
				return override
			end
			local native = NATIVE[key]
			assert(native ~= nil, "probe missing explicit dependency: " .. key)
			return native
		end
		setfenv(chunk, env)
		return chunk()
	end
	local compile = loadSource(sources.compile, "Show/ShowCompile") :: typeof(_ShowCompile)
	local countedCompile = table.clone(compile)
	countedCompile.compile = function(...)
		hit(ENTRY_POINTS.Compile)
		return compile.compile(...)
	end
	countedCompile.forced = function(...)
		hit(ENTRY_POINTS.Forced)
		return compile.forced(...)
	end
	overrides["Show/ShowCompile"] = countedCompile
	local core = loadSource(sources.core, "Show/ShowCore") :: typeof(_ShowCore)
	local countedCore = table.clone(core)
	countedCore.new = function(...)
		hit(ENTRY_POINTS.Core)
		return core.new(...)
	end
	overrides["Show/ShowCore"] = countedCore
	local track = loadSource(sources.track, "VenueTrack") :: typeof(_VenueTrack)
	overrides["VenueTrack"] = track
	local eclipse = sources.eclipse
	return {
		module = loadSource(sources.venue, "VenueShow") :: typeof(_VenueShow),
		track = track,
		eclipse = if eclipse ~= nil then loadSource(eclipse, "EclipseShow") :: typeof(_EclipseShow) else nil,
		calls = calls,
	}
end

return table.freeze(Probe)
