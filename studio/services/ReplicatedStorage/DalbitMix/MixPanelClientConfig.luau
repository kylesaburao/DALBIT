--!strict
-- MixPanelClientConfig: the numbers the hall player DJ panel's client decides itself, frozen, each with its reason. Pure
-- Luau, requires nothing. The drag, key, hold and rate numbers are MixConfig's (Input, Keys, Press, Rate, HotCue); sizes
-- and colours are Kit.Display's.
--   Input   DoubleClickSeconds, StickDeadzone, JogMinDegrees, JogTopShare, JogDeadShare, CueEpsilonSeconds
--   Format  string.format patterns for the readouts (Tempo, Bpm)
--   Look    KnobSweepDegrees, FlashSeconds, HandleUnits, HandleTabsUnits, HandleRadiusUnits, LaneRadiusUnits
--           (multiples of Kit.Display.Unit), MarkWidth, MarkStart, KnobClickWidth, KnobClickHeight, KnobClickRise, PadRadius,
--           ClearLineRise, CrossHandleFull, CrossHandleTabsRadius, TempoMarkLength,
--           CrossMarkLength (px at scale 1; the tabs' crossfader handle is a MixConfig.Input.TouchTarget square); a
--           fader's rail is Kit.Display.RailHeight thick
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelClientConfig. Tested by tests/mix_panel_input.luau.
return table.freeze({
	Input = table.freeze({
		DoubleClickSeconds = 0.35, -- two presses on one control this close reset it to centre
		StickDeadzone = 0.15, -- a pad stick's travel under this share is rest (the house's photo mode uses the same)
		JogMinDegrees = 2, -- a drag round the jog's edge turns the nudge on (or reverses it) once this many degrees have accumulated
		JogTopShare = 0.6, -- the jog's top (the scrub) is this share of its radius; the rest, out to the corners, is the edge (the nudge)
		JogDeadShare = 0.1, -- inside this share of the jog's radius the hand's angle is noise and is ignored
		CueEpsilonSeconds = 0.05, -- a paused playhead this close to the cue point is at it (CUE then previews)
	}),
	Format = table.freeze({
		Tempo = "%+.1f%%", -- a tempo fraction as a signed percent to one decimal
		Bpm = "%.1f", -- a BPM to one decimal
	}),
	Look = table.freeze({
		KnobSweepDegrees = 270, -- a knob's mark sweeps this far, centred at the top
		FlashSeconds = 0.6, -- the BPM readout's flash after a refused SYNC
		HandleUnits = 4, -- a fader handle's thickness (the Main board's 16 px cap)
		HandleTabsUnits = 5, -- a vertical fader's handle on the tabs (the Tablet and Phone boards' 20 px cap)
		CrossHandleFull = 22, -- px along the full panel's crossfader of its handle, 44 across (the Main board)
		CrossHandleTabsRadius = 6, -- px of the tabs' square crossfader handle's corners (the Tablet board)
		TempoMarkLength = 26, -- px across a tempo fader of its centre mark, lit at 0.0% (the Main and Tablet boards)
		CrossMarkLength = 22, -- px across the full panel's crossfader of its centre mark (the Main board)
		HandleRadiusUnits = 1, -- a fader handle's corners: a cap, not a pill (the Main board's 4 px)
		LaneRadiusUnits = 2, -- a waveform lane's and the phase meter's corners (the Main board's 8 px)
		KnobClickWidth = 4, -- px of an EQ or filter knob's centre-click mark over its dial (the Main board)
		KnobClickHeight = 3,
		KnobClickRise = 7, -- px from the inner edge of the dial's ring up to the mark's top
		-- a knob's pointer: 2 px wide, from 2 px out from the dial's centre to Kit.Display.Unit inside the ring (the Main and
		-- Phone boards' 2 x 14 px pointer, pivoting 16 px down it at the centre of a 44 px dial with a 2 px ring)
		MarkWidth = 2,
		MarkStart = 2,
		ClearLineRise = 6, -- px from a pad's foot up to its clear line, which runs PadRadius in from each side (States board)
		PadRadius = 10, -- px of a hot cue pad's and LOOP 4's and LOOP 8's corners, so the deck reads as a player (the Main
		-- and Tablet boards; the other keys are fully round)
	}),
})
