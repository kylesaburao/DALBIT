--!strict
-- MixClub: the ECLIPSE club's beat as a MixBeat.Club, found from the club's modules (ClubBeat, ClubBeatPlace, TrackData)
-- as they appear. Thin runtime glue over MixBeat; a module that never appears leaves the club without tracks, warned once.
-- ModuleScript at ServerScriptService.DalbitMix.MixClub.
--
--   MixClub.watch(scope, say, venue) -> MixBeat.Club<unknown>   venue: the Kit.ShowVenues id whose source is used. track
--       gives nil until the three modules are found and the venue's source is built (ClubBeatPlace.source waits for the
--       venue's Configuration, so it is built on a task of its own)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local MixBeat = require("./MixBeat")
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkWatch = require("../DalbitWork/WorkWatch")

type Api = {
	beats: (track: unknown, seconds: number) -> number?,
	timeAt: (track: unknown, beats: number) -> number?,
	phrases: (track: unknown) -> { number },
}
type Source = { track: (self: Source, key: string?) -> (unknown?, string?) }
type Place = { source: (venue: string) -> Source }
type Analysis = { duration: number }

local MixClub = {}

function MixClub.watch(scope: Scope.Scope, say: SayOnce.Say, venue: string): MixBeat.Club<unknown>
	local api: Api? = nil
	local place: Place? = nil
	local data: { [string]: Analysis }? = nil
	local source: Source? = nil

	local function ready()
		if source == nil and place ~= nil and api ~= nil and data ~= nil then
			local p = place
			task.spawn(function()
				source = p.source(venue)
			end)
		end
	end
	WorkWatch.at(scope, MixNames.Path.ClubBeat, function(m)
		api = WorkWatch.module(m, { "beats", "timeAt", "phrases" }, say)
		ready()
	end)
	WorkWatch.at(scope, MixNames.Path.ClubBeatPlace, function(m)
		place = WorkWatch.module(m, { "source" }, say)
		ready()
	end)
	WorkWatch.at(scope, MixNames.Path.TrackData, function(m)
		data = WorkWatch.module(m, {}, say)
		ready()
	end)

	local function track(key: string): unknown?
		if source == nil then
			return nil
		end
		local t, reason = source:track(key)
		if t == nil then
			say("club:" .. key, "DalbitMix.MixClub: no club track for " .. key .. ": " .. tostring(reason))
		end
		return t
	end
	return {
		track = track,
		bpm = function(t: unknown): number
			return (t :: { bpm: number }).bpm
		end,
		beats = function(t: unknown, seconds: number): number?
			return if api ~= nil then api.beats(t, seconds) else nil
		end,
		timeAt = function(t: unknown, beats: number): number?
			return if api ~= nil then api.timeAt(t, beats) else nil
		end,
		phrases = function(t: unknown): { number }
			return if api ~= nil then api.phrases(t) else {}
		end,
		lengthOf = function(key: string): number?
			local analysis = if data ~= nil then data[key] else nil
			return if analysis ~= nil then analysis.duration else nil
		end,
	}
end

return table.freeze(MixClub)
