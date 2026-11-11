--!strict
-- MixHudRules: the pure rules of MIX's strip on the DJ's screen: what each row shows and when, and the round that
-- becomes the one report. No Roblox API; every value is passed in or MixConfig's and MixHudConfig's. Song seconds are
-- the DJ's own copy of the music's TimePosition.
--
--   MixHudRules.Pip.<p>                 a pip's states: On, Close, Miss (MixNames.Tap's spellings) and Empty
--   MixHudRules.shows(target) -> boolean   the strip shows only while the playing track has a target phrase
--   MixHudRules.pips(grades, count) -> { PipState }   count pips: each grade in order, then Empty
--   MixHudRules.offsetWords(ms) -> string   the last tap's whole milliseconds and EARLY (before the beat) or LATE
--   MixHudRules.beatPulse(beats) -> number  1 on a beat, easing to 0 by the next
--   MixHudRules.cueShare(seconds, riserAt) -> number?   the drop ring's open share: 1 when the riser is
--       Cue.LeadSeconds away, 0 at its moment and for Cue.HoldSeconds after; nil outside that
--   MixHudRules.tapCounts(seconds, rowStart, riserAt, taken) -> boolean   whether a tap at seconds goes in the report: in
--       the tap row [rowStart, riserAt) with fewer than Report.MaxOffsets already
--   MixHudRules.crowdShare(level, levels, default) -> number   the club's crowd level (nil reads as default) as 0 to 1 over
--       the levels in order, lowest first
--   MixHudRules.setNumber(tracksDone) -> number   the track of the set the DJ is on, 1 to Set.Tracks
--   MixHudRules.newRound(trackStart) -> Round     a track's taps and drop, before they are sent
--   MixHudRules.addTap(round, offsetSeconds) -> boolean   the tap's milliseconds kept (false once sent or full)
--   MixHudRules.finish(round, dropMs) -> { [string]: unknown }?   the report (MixNames.Field's keys), once; nil after
-- Types: PipState, Round. ModuleScript at ReplicatedStorage.DalbitMix.MixHudRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitMix/MixHudRules.luau. Tested by tests/mix_hud.luau.
local MixConfig = require("./MixConfig")
local MixHudConfig = require("./MixHudConfig")
local MixNames = require("./MixNames")

export type PipState = "ON" | "CLOSE" | "MISS" | "EMPTY"

export type Round = {
	trackStart: number,
	offsetsMs: { number },
	sent: boolean,
}

local Pip: { On: "ON", Close: "CLOSE", Miss: "MISS", Empty: "EMPTY" } =
	{ On = "ON", Close = "CLOSE", Miss = "MISS", Empty = "EMPTY" }

local MixHudRules = {}

MixHudRules.Pip = table.freeze(Pip)

function MixHudRules.shows(target: number?): boolean
	return target ~= nil
end

function MixHudRules.pips(grades: { MixNames.TapGrade }, count: number): { PipState }
	local out: { PipState } = {}
	for i = 1, count do
		local grade = grades[i]
		if grade == MixNames.Tap.On then
			out[i] = Pip.On
		elseif grade == MixNames.Tap.Close then
			out[i] = Pip.Close
		elseif grade == MixNames.Tap.Miss then
			out[i] = Pip.Miss
		else
			out[i] = Pip.Empty
		end
	end
	return out
end

function MixHudRules.offsetWords(ms: number): string
	local whole = math.round(ms)
	local side = if whole < 0 then MixHudConfig.Words.Early else MixHudConfig.Words.Late
	return string.format(MixHudConfig.Words.Offset, math.abs(whole), side)
end

function MixHudRules.beatPulse(beats: number): number
	return 1 - (beats % 1)
end

function MixHudRules.cueShare(seconds: number, riserAt: number): number?
	local until_ = riserAt - seconds
	if until_ > MixHudConfig.Cue.LeadSeconds or until_ < -MixHudConfig.Cue.HoldSeconds then
		return nil
	end
	return math.max(until_, 0) / MixHudConfig.Cue.LeadSeconds
end

function MixHudRules.tapCounts(seconds: number, rowStart: number, riserAt: number, taken: number): boolean
	return seconds >= rowStart and seconds < riserAt and taken < MixConfig.Report.MaxOffsets
end

function MixHudRules.crowdShare(level: string?, levels: { string }, default: string): number
	local at = table.find(levels, if level ~= nil then level else default)
	if at == nil then
		at = table.find(levels, default)
	end
	if at == nil or #levels < 2 then
		return 0
	end
	return (at - 1) / (#levels - 1)
end

function MixHudRules.setNumber(tracksDone: number): number
	return tracksDone % MixConfig.Set.Tracks + 1
end

function MixHudRules.newRound(trackStart: number): Round
	return { trackStart = trackStart, offsetsMs = {}, sent = false }
end

function MixHudRules.addTap(round: Round, offsetSeconds: number): boolean
	if round.sent or #round.offsetsMs >= MixConfig.Report.MaxOffsets then
		return false
	end
	table.insert(round.offsetsMs, offsetSeconds * MixConfig.Report.MsPerSecond)
	return true
end

function MixHudRules.finish(round: Round, dropMs: number?): { [string]: unknown }?
	if round.sent then
		return nil
	end
	round.sent = true
	local report: { [string]: unknown } = {
		[MixNames.Field.TrackStart] = round.trackStart,
		[MixNames.Field.OffsetsMs] = round.offsetsMs,
	}
	if dropMs ~= nil then
		report[MixNames.Field.DropMs] = dropMs
	end
	return report
end

return table.freeze(MixHudRules)
