--!strict
-- MixStripPhase: the wave strip's phase meter, pure (values passed in, no Roblox API; requires MixNames, MixStripConfig and
-- MixWaveRules). The meter is one row of Phase.Cells cells, a centre cell and Phase.PerSide a side, each a Phase.BeatShare of
-- the faster deck's beat. The lit run grows from the centre toward the deck whose beat lands first, the readout names that
-- deck with its lead ("A +48 MS") or nothing for a lead that rounds to 0 ("0 MS"), and a lead past the meter keeps the run
-- full with an arrow at the open end and the readout's true value. With no phase to measure (a deck empty, paused or on a
-- cue preview) the meter rests and reads "--". It reads the judge's grid gap (MixWaveRules.phaseOffset), so the meter and the
-- judge agree; a deck B behind deck A by x is deck A ahead by x.
--   MixStripPhase.rest() -> Phase                                   the resting meter
--   MixStripPhase.read(a, b) -> Phase                               a, b: MixWaveRules.Side?, nil for a deck with no phase
--   MixStripPhase.fromOffset(offset) -> Phase                       the meter for a PhaseOffset (beats and ms, positive when
--                                                                   deck B's beat is behind deck A's)
--   MixStripPhase.cellInk(phase, index) -> string                   Ink.Lit, Ink.Centre or Ink.Off for one cell (1..Cells)
-- Types: Phase { rest, lead, cells, pegged, text }, Ink. Tested by tests/mix_strip_phase.luau.
local MixNames = require("./MixNames")
local MixStripConfig = require("./MixStripConfig")
local MixWaveRules = require("./MixWaveRules")

local Deck = MixNames.Deck
local Cfg, Words = MixStripConfig.Phase, MixStripConfig.Words
local CENTRE = Cfg.PerSide + 1

-- how a cell is inked: the lit run (full), the centre cell at rest, any other cell (the unavailable tier)
local Ink = table.freeze({ Lit = "Lit", Centre = "Centre", Off = "Off" })

export type Phase = {
	rest: boolean, -- no phase to measure: every cell off, the centre cell at rest
	lead: string?, -- the deck whose beat lands first (MixNames.Deck), nil at 0 or at rest
	cells: number, -- the cells lit beside the centre cell, toward lead (0..PerSide)
	pegged: boolean, -- the lead is past the meter: the run is full and an arrow marks its open end
	text: string, -- the readout's words
}

local MixStripPhase = { Ink = Ink }

function MixStripPhase.rest(): Phase
	return { rest = true, lead = nil, cells = 0, pegged = false, text = Words.Rest }
end

function MixStripPhase.fromOffset(offset: MixWaveRules.PhaseOffset): Phase
	local lead: string? = nil
	if offset.ms > 0 then
		lead = Deck.A
	elseif offset.ms < 0 then
		lead = Deck.B
	end
	local wanted = math.floor(math.abs(offset.beats) / Cfg.BeatShare + 0.5)
	local whole = math.floor(math.abs(offset.ms) + 0.5)
	local text = Words.Zero
	if whole > 0 and lead ~= nil then
		text = `{lead} {Words.Plus}{whole} {Words.Ms}`
	end
	return {
		rest = false,
		lead = if wanted > 0 then lead else nil,
		cells = math.min(wanted, Cfg.PerSide),
		pegged = wanted > Cfg.PerSide,
		text = text,
	}
end

function MixStripPhase.read(a: MixWaveRules.Side?, b: MixWaveRules.Side?): Phase
	if a == nil or b == nil then
		return MixStripPhase.rest()
	end
	return MixStripPhase.fromOffset(MixWaveRules.phaseOffset(b, a))
end

-- Deck A's end is the meter's left, deck B's its right.
function MixStripPhase.cellInk(phase: Phase, index: number): string
	if phase.rest then
		return if index == CENTRE then Ink.Centre else Ink.Off
	end
	if index == CENTRE then
		return Ink.Lit
	end
	local lead = phase.lead
	if lead == Deck.A and index < CENTRE and CENTRE - index <= phase.cells then
		return Ink.Lit
	end
	if lead == Deck.B and index > CENTRE and index - CENTRE <= phase.cells then
		return Ink.Lit
	end
	return Ink.Off
end

return table.freeze(MixStripPhase)
