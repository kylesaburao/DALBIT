--!strict
-- ECLIPSE's blasts on each client (README "ECLIPSE blasts", b4 features item 2; brief 41 item 20). Today's path: on
-- every peak drop of the club set's cue map ("76.10 drop peak", ClubPeaks over ClubLife's CueMap_<key>, against the
-- set's TimePosition) the CO2 jets blast from the DJ console's pit face, every night; on an event night's peak drop
-- (SkySync's event flag, through DancePlay.eventOf) the confetti falls over the pit too, a frame later, so it takes the
-- wash ClubRig turns red on a red peak. A track with no map has no peaks here (the loudness detector's are ClubRig's
-- alone). The show path (Kit.ClubLife.Show.Families.Blasts on, RoomBlasts): outside BASELINE phrases and with the
-- player's reduce motion off, the room's events replace those peak triggers, RoomBlasts firing
-- ClubBlasts.co2Nozzles and ClubBlasts.confetti (deferred a frame, as today) itself; every other frame takes today's
-- path exactly. ClubPeaks steps on every frame either way, so today's path never fires a peak it passed while the show
-- drove the blasts. The
-- room's event source is ECLIPSE's venue show session (VenueShows.of(VenueNames.Default), which its rig session sets
-- and clears): its blastsSource (the session's compiled rooms' events, its heads' scenes and the room flash guard).
-- The wire takes it as the session comes and goes (a new RoomBlasts on each change, never per frame); with no
-- session (the rig not streamed in, or a venue running none) every frame takes today's path, warned once while
-- Families.Blasts is on. The set's player is DancePlay.musicOf's (ClubRig's Music value);
-- while it is not streamed in nothing fires, and the frame after it returns starts afresh (a cue or event it passed
-- never fires). The emitters and the staff's on-demand confetti (ClubLightsRig, an override on either path) are
-- ClubBlasts'; this script starts it and stops it when the script goes. Every name is ClubBlastsNames',
-- ClubClientNames', RaveRigNames' or another system's own table.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.ClubBlastsWire. Mirror of
-- studio/club/client/ClubBlastsWire.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClubBlasts = require("./ClubBlasts")
local ClubPeaks = require("./ClubPeaks")
local ClubWarn = require("./ClubWarn")
local RoomBlasts = require("./RoomBlasts")
local VenueNames = require("./VenueNames")
local VenueShows = require("./VenueShows")
local N = require("./ClubBlastsNames")
local CN = require("./ClubClientNames")
local R = require("./RaveRigNames")
-- the player system's and the sound system's modules, once their folders have replicated
local playerFolder = ReplicatedStorage:WaitForChild(N.Module.PlayerFolder)
playerFolder:WaitForChild(N.Module.EmoteNames)
local EmoteNames = require("../DalbitPlayer/EmoteNames")
playerFolder:WaitForChild(EmoteNames.Module.DancePlay)
local DancePlay = require("../DalbitPlayer/DancePlay")
ReplicatedStorage:WaitForChild(R.Module.SoundFolder):WaitForChild(R.Module.SoundNames)
local SoundNames = require("../DalbitSound/SoundNames")

local warnOnce = ClubWarn.new(script.Name, warn)
local life = ReplicatedStorage:WaitForChild(CN.Inst.ClubLife)
local music = DancePlay.musicOf()
local eventOn = DancePlay.eventOf(life)

ClubBlasts.start()

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
-- ECLIPSE's venue Show values (Kit.ShowVenues.eclipse.Show, docs/detail-notes/show-control/venues.md)
local show = Kit.ClubLife.Show
local fire: RoomBlasts.Fire = {
	co2Nozzles = ClubBlasts.co2Nozzles,
	confetti = function()
		task.defer(ClubBlasts.confetti)
	end,
}
local function warnLine(message: string)
	warn(message)
end
-- the blasts over a venue session's event source (nil: none, today's path)
local function blastsOf(session: VenueShows.Session?): RoomBlasts.RoomBlasts
	return RoomBlasts.new({
		show = show,
		source = if session ~= nil then session.blastsSource() else nil,
		fire = fire,
		warn = warnLine,
	})
end
-- the session the script starts with (the rig's, when it is already set), so a running show isn't warned as unwired
local session: VenueShows.Session? = VenueShows.of(VenueNames.Default)
local blasts = blastsOf(session)
-- the venue's session this frame: the blasts made again when it changes; none warned once while the switch is on
local function follow()
	local now = VenueShows.of(VenueNames.Default)
	if now == session then
		return
	end
	session, blasts = now, blastsOf(now)
end
local enabled = RoomBlasts.enabledOf(show)
-- the one frame record RoomBlasts reads, filled in place each Heartbeat
local frame: RoomBlasts.Frame =
	{ trackKey = nil, songTime = 0, discontinuity = true, reduceMotion = false, eventNight = false }

-- whether the player's reduce motion is on (the player attribute ClubLife's ReduceMotion names)
local function calm(): boolean
	local name = life:GetAttribute(CN.Config.ReduceMotion)
	return type(name) == "string" and Players.LocalPlayer:GetAttribute(name) == true
end

local reader = ClubPeaks.new(function(message: string)
	warn(message)
end)
local prev: number? = nil
-- the playing track's cue map attribute's name, made again only when the track changes
local mapTrack: string?, mapName: string? = nil, nil

local function onHeartbeat(dt: number)
	follow()
	if session == nil and enabled then
		warnOnce("no venue show session runs for ECLIPSE", "today's peak blasts")
	end
	local audio = music()
	if audio == nil or not audio:IsA(N.Class.AudioPlayer) then
		prev = nil
		frame.trackKey = nil
		blasts.step(frame)
		return
	end
	local player = audio :: AudioPlayer
	local key = player:GetAttribute(SoundNames.Attr.Track)
	local track = if type(key) == "string" then key else nil
	if track ~= mapTrack then
		mapTrack, mapName = track, if track ~= nil then R.Life.CueMapPrefix .. track else nil
	end
	local map = if mapName ~= nil then life:GetAttribute(mapName) else nil
	local seekJump = life:GetAttribute(N.Life.SeekJump)
	if type(seekJump) ~= "number" then
		warnOnce("ClubLife has no SeekJump", "no peak blasts")
		return
	end
	local pos = player.TimePosition
	local ran = if player.IsPlaying then dt * player.PlaybackSpeed else 0
	local peaks = ClubPeaks.step(reader, track, if type(map) == "string" then map else nil, pos, prev, ran, seekJump)
	frame.trackKey, frame.songTime = track, pos
	frame.discontinuity = RoomBlasts.jumped(pos, prev, ran, seekJump)
	frame.reduceMotion, frame.eventNight = calm(), eventOn()
	prev = pos
	if blasts.step(frame) == RoomBlasts.Mode.Today and peaks > 0 then
		ClubBlasts.co2()
		if eventOn() then
			task.defer(ClubBlasts.confetti)
		end
	end
end
local heartbeat = RunService.Heartbeat:Connect(onHeartbeat)

-- destroyed (a script sync): the frame's work off and the blasts' parts gone
local stopping: RBXScriptConnection
stopping = script.Destroying:Connect(function()
	stopping:Disconnect()
	heartbeat:Disconnect()
	ClubBlasts.stop()
end)
