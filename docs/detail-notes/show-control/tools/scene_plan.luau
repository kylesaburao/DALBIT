--!strict
-- The heads' scene plan per ECLIPSE track (brief 41 item 14): for every track ECLIPSE plays (Kit.Sound.Playlists.Eclipse,
-- then Kit.Sound.Party.Eclipse), the score the game compiles from the same ShowConfig (EclipseShow.config over the real
-- Plan, Kit and Show/TrackData), one line per score cue:
--     <start> s - <end> s  phrase <n>  <scene>  energy <e>
-- the cue's song-time span in seconds, its phrase (lead for the BASELINE cue before the first phrase), its scene and
-- the phrase's energy, the planner's feature (Show/Energy's mean over the span, as Show/ScenePlan reads it), then a line with each scene's count of cues (every scene Kit.ClubLife.Show.Scenes names) and one with the track's set
-- (EclipseShow.setOf). A track the score fell back on (ShowScore.fallback), whose score the scene rule downgraded
-- somewhere (ShowScore.notes, counted), or that has no config or show says so. Run from the repo root (scene_plan.py hands this file Kit's source and the stubs' host as `...`, as the
-- club's tests get them, beside a copy of studio/ so the relative requires resolve):
--     python3 docs/detail-notes/show-control/tools/scene_plan.py
local EclipseShow = require("../../../../studio/club/client/EclipseShow")
local EclipseManifest = require("../../../../studio/club/client/EclipseManifest")
local ShowCore = require("../../../../studio/club/client/Show/ShowCore")
local ShowTypes = require("../../../../studio/club/client/Show/ShowTypes")
local ShowNames = require("../../../../studio/club/client/Show/ShowNames")
local BeatMap = require("../../../../studio/club/client/Show/BeatMap")
local Energy = require("../../../../studio/club/client/Show/Energy")
local KeyedRandom = require("../../../../studio/club/client/Show/KeyedRandom")
local TrackData = require("../../../../studio/club/client/Show/TrackData")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../../../../studio/club/tests/KitShim")(kitSrc, stubsHostSrc)

type BaselineLight = ShowTypes.BaselineLight

-- a cue line: start and end in seconds, the phrase, the scene, the energy
local LINE = "  %7.2f s - %7.2f s  phrase %-4s  %-8s  energy %.2f"
local LEAD = "lead"
-- every scene, in Kit.ClubLife.Show.Scenes' order, for the count line
local SCENE_BY_NAME: { [string]: ShowTypes.SceneId } = table.clone(ShowNames.SceneId)
local SCENES: { string } = {}
for _, name in Kit.ClubLife.Show.Scenes do
	table.insert(SCENES, SCENE_BY_NAME[name])
end

local DARK: BaselineLight = table.freeze({ intensity = 0 })
local function dark(_id: string, _t: number, _b: number): BaselineLight
	return DARK
end

local function warn(message: string)
	print("WARN  " .. message)
end

local manifest = EclipseManifest.build(Plan, Kit)

local function report(key: string)
	local analysis = TrackData[key]
	if analysis == nil then
		print(key .. ": no logged analysis (Show/TrackData); the heads run the interim analysis at the track's length")
		return
	end
	local config = EclipseShow.config(manifest, Kit, TrackData, key, nil, dark, warn)
	if not config.ok then
		print(key .. ": no config (" .. config.reason .. ")")
		return
	end
	local built = if config.ok then ShowCore.new(config.value) else nil
	local map = BeatMap.fromAnalysis(analysis)
	if built == nil or not built.ok or not map.ok then
		print(key .. ": no show")
		return
	end
	local score = built.value.score
	local energy = Energy.build(analysis, map.value)
	print(string.format("%s (%.2f s, %d cues)", key, analysis.duration, #score.cues))
	if score.fallback ~= nil then
		print("  fallback: " .. score.fallback)
	end
	local notes = score.notes
	if notes ~= nil and #notes > 0 then
		print("  notes: " .. #notes .. " downgraded")
	end
	local counts: { [string]: number } = {}
	for _, cue in score.cues do
		local t0, t1 = BeatMap.timeAt(map.value, cue.startBeat), BeatMap.timeAt(map.value, cue.endBeat)
		local phrase = if cue.id == KeyedRandom.fromInt(0) then LEAD else cue.id
		local s0, s1 = if t0 ~= nil then t0 else 0, if t1 ~= nil then t1 else 0
		print(string.format(LINE, s0, s1, phrase, cue.sceneId, Energy.mean(energy, s0, s1)))
		counts[cue.sceneId] = (counts[cue.sceneId] or 0) + 1
	end
	local parts: { string } = {}
	for _, scene in SCENES do
		table.insert(parts, scene .. " " .. tostring(counts[scene] or 0))
	end
	print("  count: " .. table.concat(parts, ", "))
end

for _, list in { Kit.Sound.Playlists.Eclipse, Kit.Sound.Party.Eclipse } do
	for _, key in list do
		report(key)
		print("  set: " .. EclipseShow.setOf(Kit, key))
	end
end
