--!strict
-- MixStripState: what each lane of the wave strip shows for its deck, pure (values passed in, no Roblox API; requires
-- MixBeat, MixGridRules and MixStripConfig). A lane is empty (no track), paused (a track the deck is not playing: its
-- waveform fades and a PAUSED tag shows) or playing; its ring mirrors the deck screen's ON AIR (100%) and IN MIX (40%)
-- tags and is the unavailable tier while empty; a loop adds the loop region. The count is the beats to the next phrase
-- (MixGridRules.beatsToPhrase on the first MixConfig.Judge.Phrase.Units unit), "--" without a grid, ringed from
-- Phase.RingAt beats out and frozen while the deck is paused.
--   MixStripState.lane(input) -> Lane          input: { loaded, audible, onAir, looping }; audible is the deck playing or
--                                              winding down (DeckMath.audible), onAir the air rule (MixAirRule.onAir)
--   MixStripState.headShown(lane) -> boolean   the playhead shows unless the lane is empty (the EMPTY plate's predicate)
--   MixStripState.count(grid, pos, audible) -> Count   grid nil: no track
--   MixStripState.Ring, MixStripState.RingRole   the ring names and the Kit.Display ring role each is drawn in
-- Types: LaneInput, Lane, Count, Ring. Tested by tests/mix_strip_state.luau.
local MixBeat = require("./MixBeat")
local MixGridRules = require("./MixGridRules")
local MixStripConfig = require("./MixStripConfig")

local Words, Phase, Line = MixStripConfig.Words, MixStripConfig.Phase, MixStripConfig.Line

-- the ring a lane wears: lit (on air), at rest (in the mix) or the unavailable tier (empty)
local Ring = table.freeze({ Air = "Air", Mix = "Mix", Empty = "Empty" })

-- the Kit.Display ring role (Ring<Role>, Ring<Role>Transparency) each ring is drawn in: the lit tier (100%), the rest tier (40%)
-- and the disabled tier (20%)
local RingRole = table.freeze({ [Ring.Air] = "Lit", [Ring.Mix] = "Rest", [Ring.Empty] = "Disabled" })

export type LaneInput = { loaded: boolean, audible: boolean, onAir: boolean, looping: boolean }
export type Lane = { empty: boolean, paused: boolean, looping: boolean, ring: string }
export type Count = { text: string, ringed: boolean, frozen: boolean }

local MixStripState = { Ring = Ring, RingRole = RingRole }

function MixStripState.lane(input: LaneInput): Lane
	if not input.loaded then
		return { empty = true, paused = false, looping = false, ring = Ring.Empty }
	end
	return {
		empty = false,
		paused = not input.audible,
		looping = input.looping,
		ring = if input.onAir then Ring.Air else Ring.Mix,
	}
end

function MixStripState.headShown(lane: Lane): boolean
	return not lane.empty
end

function MixStripState.count(grid: MixBeat.Grid?, pos: number, audible: boolean): Count
	if grid == nil then
		return { text = Words.Rest, ringed = false, frozen = false }
	end
	local left = MixGridRules.beatsToPhrase(grid, pos, Line.PhraseBeats)
	return { text = tostring(left), ringed = left <= Phase.RingAt, frozen = not audible }
end

return table.freeze(MixStripState)
