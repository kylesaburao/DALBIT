--!strict
-- MixPanelConfig: the hall player DJ panel's own proportions, frozen, each with its reason (the approved boards in
-- docs/detail-notes/61/dj-ui/ and brief 61 items 89 to 93 and 114 to 118). Pure Luau, no Roblox API, requires nothing.
-- Every spacing, row height and text size comes from Kit.Display and MixConfig.Input; this file holds only what the
-- panel itself decides: its design width, the breakpoints it adds, counts, sizes as multiples of Kit.Display.Unit.
-- The hot cue count and the waveform colours are MixConfig's (HotCue.Count, Wave.Colors).
--   Design      Width, TabsBelowHeight, MaxHeightShare
--   Count       MeterCells, KnobColumns
--   Units       Waveform, Overview, Meter, Phase (multiples of Kit.Display.Unit)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelConfig. Tested by tests/mix_panel_layout.luau.
return table.freeze({
	Design = table.freeze({
		Width = 1152, -- px of the panel at scale 1: the user's 1152 x 432 answer (brief 61 item 117), width kept
		TabsBelowHeight = 500, -- under this screen height the panel splits into tabs (the user, brief 61 item 91)
		MaxHeightShare = 0.75, -- the open mixer covers about the bottom two thirds; a share of the screen height it may
		-- not pass, a little over two thirds so the hot cue row fits at 1280 x 720
	}),
	Count = table.freeze({
		MeterCells = 15, -- a channel's level meter has this many cells (the user's boards)
		KnobColumns = 2, -- a tall strip's knob grid: two columns of two (HIGH MID, LOW FILTER)
	}),
	Units = table.freeze({
		Waveform = 10, -- a deck waveform's height: tall enough to read 64 bars, short enough for the hot cue row
		Overview = 4, -- the 128 bar overview strip
		Meter = 3, -- a level meter's thickness
		Phase = 7, -- the phase meter: two beat bars and their readout
	}),
})
