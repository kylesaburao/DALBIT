--!strict
-- MixConfig: every window, threshold and score of MIX, frozen. Windows are fractions of the track's period
-- P = 60 / bpm, so they follow the tempo; counts and points are whole numbers. Values the game already names are not
-- here: the phrase and bar beats are Kit.ClubLife's, the NEXT lead and the riser's seconds are the decks'
-- (DeckRules, Decks.PadSeconds), and MixRules takes them as arguments. Pure Luau, no Roblox API.
--   Tap          OnFraction, CloseFraction (a tap within this share of P of the nearest grid beat is ON, CLOSE, else MISS),
--                RowBeats (the beats before the drop's riser in which taps count), RowTaps (taps a row has at most),
--                RowGood (CLOSE-or-better taps that make a good row), RowPoints
--   Drop         CleanFraction, NearFraction (the press against the riser's moment, as shares of P), CleanPoints, NearPoints
--   Track        MaxPoints (a track's most)
--   Set          Tracks (a rated set's length), GoodAt, GreatAt, LegendaryAt (set points)
--   Crowd        Min, Max, CleanGain, NearGain, RowGain (added per drop and good row), EasePerSecond
--   Report       MaxOffsets (a report's most), OffsetFraction (each offset's limit as a share of P), MsPerSecond,
--                GapSeconds (a player's reports at least this far apart), PressWindow (seconds a report's drop may be from
--                the riser pad's press reaching the server: network latency, no Kit value fits), LateSeconds (seconds a
--                finished track still takes its report: the one sent at the track change)
--   Words        Rated (the set toast's format: the DJ's name, the rating)
--   Target       BarsBeforeNext (the target phrase starts at least this many bars before the NEXT pick)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixConfig. Mirror of studio/services/ReplicatedStorage/DalbitMix/MixConfig.luau.
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix.luau.

export type MixConfig = {
	Tap: {
		OnFraction: number,
		CloseFraction: number,
		RowBeats: number,
		RowTaps: number,
		RowGood: number,
		RowPoints: number,
	},
	Drop: { CleanFraction: number, NearFraction: number, CleanPoints: number, NearPoints: number },
	Track: { MaxPoints: number },
	Set: { Tracks: number, GoodAt: number, GreatAt: number, LegendaryAt: number },
	Crowd: {
		Min: number,
		Max: number,
		CleanGain: number,
		NearGain: number,
		RowGain: number,
		EasePerSecond: number,
	},
	Report: {
		MaxOffsets: number,
		OffsetFraction: number,
		MsPerSecond: number,
		GapSeconds: number,
		PressWindow: number,
		LateSeconds: number,
	},
	Words: { Rated: string },
	Target: { BarsBeforeNext: number },
}

local TRACK_MAX_POINTS = 3
local SET_TRACKS = 4

local MixConfig: MixConfig = {
	Tap = table.freeze({
		OnFraction = 0.12,
		CloseFraction = 0.25,
		RowBeats = 8,
		RowTaps = 8,
		RowGood = 6,
		RowPoints = 1,
	}),
	Drop = table.freeze({ CleanFraction = 0.25, NearFraction = 0.5, CleanPoints = 2, NearPoints = 1 }),
	Track = table.freeze({ MaxPoints = TRACK_MAX_POINTS }),
	Set = table.freeze({
		Tracks = SET_TRACKS,
		GoodAt = 5,
		GreatAt = 8,
		LegendaryAt = SET_TRACKS * TRACK_MAX_POINTS,
	}),
	Crowd = table.freeze({
		Min = 0,
		Max = 1,
		CleanGain = 0.34,
		NearGain = 0.17,
		RowGain = 0.17,
		EasePerSecond = 0.05,
	}),
	Report = table.freeze({
		MaxOffsets = 8,
		OffsetFraction = 1,
		MsPerSecond = 1000,
		GapSeconds = 1,
		PressWindow = 1,
		LateSeconds = 2,
	}),
	Words = table.freeze({ Rated = "%s PLAYED A %s SET" }),
	Target = table.freeze({ BarsBeforeNext = 1 }),
}

return table.freeze(MixConfig)
