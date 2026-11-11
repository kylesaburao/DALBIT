--!strict
-- MixRules: the pure rules of MIX, the DJ's timing game on the ECLIPSE deck and the hall deck (docs/detail-notes/61/
-- phase2-design.md, MIX). Both decks use these rules; only the beat source differs. No Roblox API, no Kit, no club
-- code: the beat comes in as a MixTrack, shaped like ClubBeat's (bpm, phrases in song seconds, and the grid as beatsAt
-- and timeAt, which a caller closes over ClubBeat.beats and ClubBeat.timeAt), and the deck's timings as Timing. Every
-- window is MixConfig's, as a share of the period. Nothing here keeps state: a caller holds the crowd level and each
-- player's last reported track start and passes them in.
--
--   MixRules.period(bpm) -> number                   P = 60 / bpm seconds
--   MixRules.target(track, timing) -> number?        the target phrase's song seconds: the last phrase start at least
--       BarsBeforeNext bars before the NEXT pick (length - nextLead) and with room before it for the riser and the tap
--       row; nil when the track has none (it has no MIX window)
--   MixRules.rowStart(track, target, timing) -> number   the song seconds the tap row opens (RowBeats before the riser)
--   MixRules.riserAt(target, timing) -> number       the song seconds the riser pad is pressed to land the drop
--   MixRules.tapOffset(track, tapTime) -> number?    seconds from the nearest grid beat, negative early; nil off the grid
--   MixRules.gradeTap(offset, period) -> TapGrade    On, Close or Miss
--   MixRules.gradeDrop(pressTime, target, timing, period) -> (DropGrade, number)   the grade and the signed error
--   MixRules.gradeDropError(err, period) -> DropGrade   the grade of a signed error in seconds (the client measures it on
--       its own copy of the music and reports it in ms; the server grades it here)
--   MixRules.rowGood(taps) -> boolean                RowGood or more taps CLOSE or better
--   MixRules.trackPoints(taps, drop) -> number       0 to Track.MaxPoints
--   MixRules.rateSet(points) -> Rating?              nil unless exactly Set.Tracks tracks, or under GoodAt
--   MixRules.crowdAfterTrack(level, drop, rowGood) -> number   the level after a track's drop and tap row
--   MixRules.crowdEase(level, seconds) -> number     the level after easing down for seconds, never under Min
--   MixRules.landed(phrases, pressAt, padSeconds, tolerance) -> boolean   whether a riser pressed at pressAt (song seconds)
--       lands its drop (pressAt + padSeconds) within tolerance of one of the phrase starts: the rule JobRules.dropLanded names
--   MixRules.reachesZone(rating) -> boolean          GREAT and LEGENDARY are announced to the deck's zone, GOOD to the DJ only
--   MixRules.countsGreat(rating) -> boolean          GREAT and LEGENDARY add to the greatSets stat
--   MixRules.words(name, rating) -> string          the set toast's words, the name upper case
--   MixRules.checkReport(report, lastTrackStart, period) -> (boolean, RejectReason?)   plausibility of a client report
--       (dropMs, when present, must be a finite number; any size grades, a far one is MISSED)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixRules. Mirror of studio/services/ReplicatedStorage/DalbitMix/MixRules.luau.
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix.luau.
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")

export type MixTrack = {
	bpm: number,
	-- the track's length in song seconds
	length: number,
	-- phrase starts in song seconds, ascending (ClubBeat.phrases)
	phrases: { number },
	-- beats since the grid's zero at song seconds (ClubBeat.beats), nil off the grid
	beatsAt: (seconds: number) -> number?,
	-- the song seconds of a grid beat (ClubBeat.timeAt)
	timeAt: (beats: number) -> number?,
}

export type Timing = {
	-- seconds before the track's end that the deck picks the NEXT track (DeckRules NextLead)
	nextLead: number,
	-- seconds the riser pad lasts (Decks.PadSeconds)
	padSeconds: number,
	-- beats in a bar (Kit.ClubLife.BarBeats)
	barBeats: number,
}

export type Report = {
	trackStart: number,
	-- each tap's offset from its grid beat, in milliseconds
	offsetsMs: { number },
	-- the riser press's error on the DJ's own clock, in milliseconds; nil when the DJ did not press it
	dropMs: number?,
}

local TapGrade = MixNames.Tap
local DropGrade = MixNames.Drop
local Reject = MixNames.Reject
local Field = MixNames.Field

local SECONDS_PER_MINUTE = 60 -- a beat per minute counted in seconds

local MixRules = {}

function MixRules.period(bpm: number): number
	return SECONDS_PER_MINUTE / bpm
end

function MixRules.riserAt(target: number, timing: Timing): number
	return target - timing.padSeconds
end

function MixRules.rowStart(track: MixTrack, target: number, timing: Timing): number
	return MixRules.riserAt(target, timing) - MixConfig.Tap.RowBeats * MixRules.period(track.bpm)
end

function MixRules.target(track: MixTrack, timing: Timing): number?
	local period = MixRules.period(track.bpm)
	local latest = track.length - timing.nextLead - MixConfig.Target.BarsBeforeNext * timing.barBeats * period
	local found: number? = nil
	for _, start in track.phrases do
		if start <= latest and MixRules.rowStart(track, start, timing) >= 0 then
			found = start
		end
	end
	return found
end

function MixRules.tapOffset(track: MixTrack, tapTime: number): number?
	local beats = track.beatsAt(tapTime)
	if beats == nil then
		return nil
	end
	local nearest = track.timeAt(math.round(beats))
	if nearest == nil then
		return nil
	end
	return tapTime - nearest
end

function MixRules.gradeTap(offset: number, period: number): MixNames.TapGrade
	local share = math.abs(offset) / period
	if share <= MixConfig.Tap.OnFraction then
		return TapGrade.On
	elseif share <= MixConfig.Tap.CloseFraction then
		return TapGrade.Close
	end
	return TapGrade.Miss
end

function MixRules.gradeDropError(err: number, period: number): MixNames.DropGrade
	local share = math.abs(err) / period
	if share <= MixConfig.Drop.CleanFraction then
		return DropGrade.Clean
	elseif share <= MixConfig.Drop.NearFraction then
		return DropGrade.Near
	end
	return DropGrade.Missed
end

function MixRules.gradeDrop(
	pressTime: number,
	target: number,
	timing: Timing,
	period: number
): (MixNames.DropGrade, number)
	local err = pressTime - MixRules.riserAt(target, timing)
	return MixRules.gradeDropError(err, period), err
end

function MixRules.rowGood(taps: { MixNames.TapGrade }): boolean
	local good = 0
	for _, grade in taps do
		if grade ~= TapGrade.Miss then
			good += 1
		end
	end
	return good >= MixConfig.Tap.RowGood
end

function MixRules.trackPoints(taps: { MixNames.TapGrade }, drop: string?): number
	local points = 0
	if MixRules.rowGood(taps) then
		points += MixConfig.Tap.RowPoints
	end
	if drop == DropGrade.Clean then
		points += MixConfig.Drop.CleanPoints
	elseif drop == DropGrade.Near then
		points += MixConfig.Drop.NearPoints
	end
	return points
end

function MixRules.rateSet(points: { number }): MixNames.Rating?
	if #points ~= MixConfig.Set.Tracks then
		return nil
	end
	local total = 0
	for _, p in points do
		total += p
	end
	if total >= MixConfig.Set.LegendaryAt then
		return MixNames.Rating.Legendary
	elseif total >= MixConfig.Set.GreatAt then
		return MixNames.Rating.Great
	elseif total >= MixConfig.Set.GoodAt then
		return MixNames.Rating.Good
	end
	return nil
end

local function clampCrowd(level: number): number
	return math.clamp(level, MixConfig.Crowd.Min, MixConfig.Crowd.Max)
end

function MixRules.crowdAfterTrack(level: number, drop: MixNames.DropGrade?, rowGood: boolean): number
	local gain = 0
	if drop == DropGrade.Clean then
		gain += MixConfig.Crowd.CleanGain
	elseif drop == DropGrade.Near then
		gain += MixConfig.Crowd.NearGain
	end
	if rowGood then
		gain += MixConfig.Crowd.RowGain
	end
	return clampCrowd(level + gain)
end

function MixRules.crowdEase(level: number, seconds: number): number
	return clampCrowd(level - MixConfig.Crowd.EasePerSecond * math.max(seconds, 0))
end

function MixRules.landed(phrases: { number }, pressAt: number, padSeconds: number, tolerance: number): boolean
	local lands = pressAt + padSeconds
	for _, start in phrases do
		if math.abs(start - lands) <= tolerance then
			return true
		end
	end
	return false
end

function MixRules.reachesZone(rating: string): boolean
	return rating ~= MixNames.Rating.Good
end

function MixRules.countsGreat(rating: string): boolean
	return rating ~= MixNames.Rating.Good
end

function MixRules.words(name: string, rating: string): string
	return string.format(MixConfig.Words.Rated, string.upper(name), rating)
end

local function isFinite(v: unknown): boolean
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

function MixRules.checkReport(
	report: unknown,
	lastTrackStart: number?,
	period: number
): (boolean, MixNames.RejectReason?)
	if type(report) ~= "table" then
		return false, Reject.Shape
	end
	local r = report :: { [string]: unknown }
	local offsets = r[Field.OffsetsMs]
	local trackStart = r[Field.TrackStart]
	if not isFinite(trackStart) or type(offsets) ~= "table" then
		return false, Reject.Shape
	end
	if lastTrackStart ~= nil and trackStart == lastTrackStart then
		return false, Reject.Duplicate
	end
	local list = offsets :: { unknown }
	if #list > MixConfig.Report.MaxOffsets then
		return false, Reject.TooMany
	end
	local limitMs = MixConfig.Report.OffsetFraction * period * MixConfig.Report.MsPerSecond
	local dropMs = r[Field.DropMs]
	if dropMs ~= nil and not isFinite(dropMs) then
		return false, Reject.Shape
	end
	for _, ms in list do
		if not isFinite(ms) then
			return false, Reject.Shape
		end
		if math.abs(ms :: number) > limitMs then
			return false, Reject.OutOfRange
		end
	end
	return true, nil
end

return table.freeze(MixRules)
