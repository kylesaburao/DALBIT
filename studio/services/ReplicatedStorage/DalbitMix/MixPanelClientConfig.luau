--!strict
-- MixPanelClientConfig: the numbers the hall player DJ panel's client decides itself, frozen, each with its reason. Pure
-- Luau, requires nothing. The drag, key, hold and rate numbers are MixConfig's (Input, Keys, Press, Rate, HotCue); sizes
-- and colours are Kit.Display's.
--   Input   DoubleClickSeconds, StickDeadzone, JogMinDegrees, CueEpsilonSeconds
--   Format  string.format patterns for the readouts (Tempo, Bpm)
--   Look    KnobSweepDegrees, FlashSeconds, TrackUnits, HandleUnits, MarkUnits (multiples of Kit.Display.Unit)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelClientConfig. Tested by tests/mix_panel_input.luau.
return table.freeze({
	Input = table.freeze({
		DoubleClickSeconds = 0.35, -- two presses on one control this close reset it to centre
		StickDeadzone = 0.15, -- a pad stick's travel under this share is rest (the house's photo mode uses the same)
		JogMinDegrees = 2, -- a drag round the jog turns the nudge on past this angle between two moves
		CueEpsilonSeconds = 0.05, -- a paused playhead this close to the cue point is at it (CUE then previews)
	}),
	Format = table.freeze({
		Tempo = "%+.1f%%", -- a tempo fraction as a signed percent to one decimal
		Bpm = "%.1f", -- a BPM to one decimal
	}),
	Look = table.freeze({
		KnobSweepDegrees = 270, -- a knob's mark sweeps this far, centred at the top
		FlashSeconds = 0.6, -- the BPM readout's flash after a refused SYNC
		TrackUnits = 1, -- a fader's rail thickness
		HandleUnits = 4, -- a fader handle's thickness
		MarkUnits = 1, -- a knob mark's width
	}),
})
