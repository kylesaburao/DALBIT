--!strict
-- MixHudTrack: the DJ's own copy of a track's MIX plan, built from the club's beat the way the server builds it (MixBeat
-- over MixClub: ClubBeat's track and phrases, the analysis's duration), so the client's target and riser moment are the
-- server's. Thin runtime glue over MixRules.
--   MixHudTrack.new(venue, timing, say) -> Provider   venue a Kit.ShowVenues id; timing the deck's (MixRules.Timing);
--       its source is built on a task of its own (ClubBeatPlace.source waits for the venue's Configuration, so a plan is
--       nil until it is there; a failure is warned once)
--   provider.of(key) -> Plan?   the key's plan, built once and kept; nil while the source is loading or the club has no
--       track for the key (the latter warned once). target is nil for a track with no MIX window
-- Types: Plan, Provider. ModuleScript at ReplicatedStorage.DalbitPlayer.MixHudTrack. Mirror of
-- studio/player/client/MixHudTrack.luau in the project folder.
local ClubBeat = require("../DalbitClub/ClubBeat")
local ClubBeatPlace = require("../DalbitClub/ClubBeatPlace")
local TrackData = require("../DalbitClub/Show/TrackData")
local MixRules = require("../DalbitMix/MixRules")
local SayOnce = require("../DalbitShared/SayOnce")

export type Plan = {
	track: MixRules.MixTrack,
	period: number,
	target: number?,
	rowStart: number,
	riserAt: number,
}

export type Provider = { of: (key: string) -> Plan? }

local MODULE = "DalbitMix.MixHudTrack: "

local MixHudTrack = {}

local function planOf(track: ClubBeat.Track, length: number, timing: MixRules.Timing): Plan
	local mix: MixRules.MixTrack = {
		bpm = track.bpm,
		length = length,
		phrases = ClubBeat.phrases(track),
		beatsAt = function(seconds: number): number?
			return ClubBeat.beats(track, seconds)
		end,
		timeAt = function(beats: number): number?
			return ClubBeat.timeAt(track, beats)
		end,
	}
	local target = MixRules.target(mix, timing)
	return {
		track = mix,
		period = MixRules.period(mix.bpm),
		target = target,
		rowStart = if target ~= nil then MixRules.rowStart(mix, target, timing) else 0,
		riserAt = if target ~= nil then MixRules.riserAt(target, timing) else 0,
	}
end

function MixHudTrack.new(venue: string, timing: MixRules.Timing, say: SayOnce.Say): Provider
	local source: ClubBeat.Source? = nil
	local built: { [string]: Plan } = {}
	task.spawn(function()
		local ok, result = pcall(ClubBeatPlace.source, venue)
		if ok then
			source = result
		else
			say("source", MODULE .. "no beat source for " .. venue .. ": " .. tostring(result))
		end
	end)

	local function of(key: string): Plan?
		local kept = built[key]
		if kept ~= nil then
			return kept
		end
		local src = source
		if src == nil then
			return nil
		end
		local track, reason = src:track(key)
		local data = TrackData[key]
		if track == nil or data == nil then
			say("track:" .. key, MODULE .. "no club track for " .. key .. ": " .. tostring(reason))
			return nil
		end
		local plan = planOf(track, data.duration, timing)
		built[key] = plan
		return plan
	end
	return { of = of }
end

return table.freeze(MixHudTrack)
