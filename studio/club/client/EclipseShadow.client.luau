--!strict
-- ECLIPSE's shadow run (brief 41 item 12), on each client: the show core runs beside today's rig and writes nothing
-- (no part, no attribute, nothing on the bus). Its output goes to diagnostics only. Off (Kit.ClubLife.Show.Shadow
-- false), it returns at once. It returns at once too while Kit.ClubLife.Show.Heads is on: the heads then run on the
-- show core itself (RaveRig's RaveRigCones, through RaveShow), so the shadow stands down.
-- Each RenderStepped frame while the club set plays it reads the set the way RaveRig does, through the music source
-- (ClubMusic): the ClubRig script's ObjectValue Music (an AudioPlayer) and its Track attribute (a Kit.Sound.Assets key,
-- SoundNames.Attr.Track), or while a player DJ holds ECLIPSE's music (Kit.ClubLife.SoundZone) the deck on air and its key
-- (PlayerOnAir.follow, made as the first rig streams in; a place without DalbitPlayer's MixOnAir warns once and follows the
-- house), and the player's TimePosition and TimeLength. Nothing runs while there is no rig, no player or no track, or
-- while the player carries PausedAt. It builds the comfort policy from the player's reduce motion (the attribute ClubLife's ReduceMotion names, as
-- RaveRig reads it) and Kit.ClubLife.Show.Flash (Comfort.flashRate), then calls
-- EclipseShow's step in pcall with a BASELINE light source that gives intensity 0. EclipseShadowStats counts the
-- frames, the failed steps (errors), the refused ones (skipped: a track with no show, which EclipseShow warns once),
-- the intents with aim, each world aim point that isn't finite or lies beyond Kit.ClubLife.Show.Throw of its head
-- (badAim), and the largest share of a head's pan or tilt rate cap one frame's step used (maxRate). A seek (the
-- position more than a beat off its run), a track change or a pause drops the poses steps are measured from.
-- At start it compiles every Show/TrackData track's Show (EclipseShow's prepare, in pcall, sorted by key, one track
-- per task.wait()) off the frame handler, so no compile lands in RenderStepped; until its track is prepared a frame
-- of a TrackData track steps nothing and counts nothing, and a track whose prepare raised (warned once) counts as
-- skipped. A track without TrackData compiles on its first frame with a known TimeLength.
-- Every Kit.ClubLife.Show.ShadowLogGap seconds of playing it prints one summary line, with the track's analysis
-- source (EclipseShow.Source), and it warns a failed step at most once per ShadowLogGap.
-- Its per-frame decisions (reduce motion, the beat gap, whether a track is ready) are EclipseShadowRules'.
-- Lifetime: its connections are in one Scope (DalbitShared.Scope), cleaned when the script is destroyed.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.EclipseShadow. Mirror of
-- studio/club/client/EclipseShadow.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Kit = require("../DalbitShared/Kit")
local Show = Kit.ClubLife.Show
local Comfort = require("./Show/Comfort")
if not Show.Shadow or Show.Heads then
	return
end
local Plan = require("../DalbitShared/Plan")
local Scope = require("../DalbitShared/Scope")
local ShowTypes = require("./Show/ShowTypes")
local TrackData = require("./Show/TrackData")
local BeatMap = require("./Show/BeatMap")
local EclipseManifest = require("./EclipseManifest")
local EclipseShow = require("./EclipseShow")
local Stats = require("./EclipseShadowStats")
local ShadowRules = require("./EclipseShadowRules")
local ClubFixtures = require("./ClubFixtures")
local ClubMusic = require("./ClubMusic")
local PlayerOnAir = require("./PlayerOnAir")
local N = require("./RaveRigNames")
-- the sound system's names, once its folder has replicated
ReplicatedStorage:WaitForChild(N.Module.SoundFolder):WaitForChild(N.Module.SoundNames)
local SoundNames = require("../DalbitSound/SoundNames")

type FixtureIntent = ShowTypes.FixtureIntent
type BaselineLight = ShowTypes.BaselineLight

local MODULE = "EclipseShadow"
local SECONDS_PER_MINUTE = 60
-- the summary line's scene when no score cue covers the time (the stub core compiles none)
local NO_SCENE = "none"
-- the warn key of a step that raised
local STEP_FAILED = "step"
local LOG_FORMAT =
	"%s: track=%s source=%s t=%.1f frames=%d errors=%d skipped=%d aimed=%d/%d badAim=%d scene=%s maxRate=%.2f"

local player = Players.LocalPlayer
local building = workspace:WaitForChild(N.Place.Root):WaitForChild(N.Place.Building)
local scope = Scope.new()

-- the shadow's BASELINE light: dark, so nothing it computes is a level today's rig shows
local DARK: BaselineLight = table.freeze({ intensity = 0 })
local function dark(_fixtureId: string, _songTime: number, _beat: number): BaselineLight
	return DARK
end

local function warnLine(message: string)
	warn(message)
end

local built = EclipseShow.new({
	manifest = EclipseManifest.build(Plan, Kit),
	kit = Kit,
	baselineSource = dark,
	tracks = TrackData,
	warn = warnLine,
})
if not built.ok then
	warn(MODULE .. ": no shadow run, the adapter failed (" .. built.reason .. ")")
	return
end
local adapter = built.value
local fixtures = adapter.manifest.fixtures
local stats = Stats.new(fixtures)
local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = 0, reduceMotion = false }

-- the rig, found as its ClubRig script streams in (the rig streams whole)
local rig: Model? = nil
-- the set's music: the house set (ClubRig's ObjectValue Music under the rig's script), and once a rig streams in the
-- player DJ's deck on air through it; this script compiles ahead at start, so it prepares nothing for the source
local house = ClubMusic.house(function(): Instance?
	local r = rig
	return if r ~= nil then r:FindFirstChild(N.Rig.Script) else nil
end, SoundNames.Attr.Track)
local source: ClubMusic.Source = house
local following = false
local function take(inst: Instance)
	local found = ClubFixtures.rigOf(inst)
	if found ~= nil then
		rig = found
		if not following then
			following = true
			source = PlayerOnAir.follow(Kit.ClubLife.SoundZone, scope, house, ClubMusic.prepared, warn)
		end
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
scope:add(building.DescendantAdded:Connect(take))

-- a warning at most once per ShadowLogGap per key
local warnedAt: { [string]: number } = {}
local clock = 0
local function warnEvery(key: string, message: string)
	local last = warnedAt[key]
	if last == nil or clock - last >= Show.ShadowLogGap then
		warnedAt[key] = clock
		warn(MODULE .. ": " .. message)
	end
end

-- this frame's comfort policy
local function readComfort()
	local life = ReplicatedStorage:FindFirstChild(N.Life.Folder)
	local calmName = if life ~= nil then life:GetAttribute(N.Life.ReduceMotion) else nil
	comfort.reduceMotion =
		ShadowRules.reduceMotion(calmName, if type(calmName) == "string" then player:GetAttribute(calmName) else nil)
	comfort.flashMaxRate = Comfort.flashRate(Show.Flash, comfort.reduceMotion)
end

-- the frame's intents into the counts, and each aim point checked
local function tally(out: { FixtureIntent }, count: number, dt: number)
	Stats.observe(stats, out, count, dt)
	for i = 1, count do
		local point = adapter:worldAim(i, out[i])
		if point ~= nil then
			Stats.aimFits(stats, fixtures[i].position, point, Show.Throw)
		end
	end
end

-- each TrackData track's warm-up: true once prepared (its Show or its refusal cached), false when prepare raised
local warmed: { [string]: boolean } = {}

local function warmUp()
	local keys: { string } = {}
	for key in TrackData do
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, key in keys do
		local ok, err = pcall(adapter.prepare, adapter, key)
		warmed[key] = ok
		if not ok then
			warn(MODULE .. ": " .. key .. "'s show failed to compile, its frames are skipped: " .. tostring(err))
		end
		task.wait()
	end
end

local lastTrack: string? = nil
local lastPos = 0
local sinceLog = 0

local function log(track: string, pos: number)
	local scene = adapter:sceneAt(track, pos)
	local line = string.format(
		LOG_FORMAT,
		MODULE,
		track,
		adapter:sourceOf(track),
		pos,
		stats.frames,
		stats.errors,
		stats.skipped,
		stats.aimed,
		#fixtures,
		stats.badAim,
		if scene ~= nil then scene else NO_SCENE,
		Stats.take(stats)
	)
	print(line)
end

-- the playing set's player and track, or nil while there is none or it is paused
local function playing(): (AudioPlayer?, string?)
	local r = rig
	if r == nil or r.Parent == nil then
		return nil, nil
	end
	local music, track = source()
	if music == nil or track == nil then
		return nil, nil
	end
	if type(music:GetAttribute(SoundNames.Attr.PausedAt)) == "number" then
		return nil, nil
	end
	return music, track
end

local function onRender(dt: number)
	clock += dt
	local music, track = playing()
	if music == nil or track == nil then
		Stats.forget(stats)
		lastTrack = nil
		return
	end
	readComfort()
	local ready = ShadowRules.ready(adapter:sourceOf(track) == EclipseShow.Source.TrackData, warmed[track])
	if ready == nil then
		Stats.forget(stats)
		lastTrack = nil
		return
	end
	local pos = music.TimePosition
	local given = Kit.ClubLife.Tempo[track]
	local logged = TrackData[track]
	local gap = ShadowRules.beatGap(given, if logged ~= nil then BeatMap.meanBpm(logged) else nil, SECONDS_PER_MINUTE)
	if track ~= lastTrack or Stats.jumped(pos, lastPos, dt, music.PlaybackSpeed, gap) then
		Stats.forget(stats)
	end
	lastTrack, lastPos = track, pos
	if ready then
		local ok, out, count, reason = pcall(adapter.step, adapter, track, pos, music.TimeLength, comfort)
		if not ok then
			stats.errors += 1
			warnEvery(STEP_FAILED, "the core's step failed: " .. tostring(out))
		elseif reason ~= nil then
			stats.skipped += 1
		else
			tally(out, count, dt)
		end
	else
		stats.skipped += 1
	end
	sinceLog += dt
	if sinceLog >= Show.ShadowLogGap then
		sinceLog = 0
		log(track, pos)
	end
end
task.defer(warmUp)
scope:add(RunService.RenderStepped:Connect(onRender))

-- destroyed (a script sync): its connections off
local stopping: RBXScriptConnection
stopping = script.Destroying:Connect(function()
	stopping:Disconnect()
	scope:clean()
end)
