--!strict
-- MixPanelConfig: the hall player DJ panel's own sizes, frozen, each with its reason: the final boards in
-- docs/detail-notes/61/dj-ui/ (Main, Tablet, PhoneCompact, Metrics) and brief 61 items 89 to 93 and 114 to 129. Pure Luau,
-- no Roblox API, requires nothing. Spacing, text sizes and the 44 px target come from Kit.Display and MixConfig.Input; the
-- hot cue count and the waveform colours are MixConfig's (HotCue.Count, Wave.Colors). This file holds what the panel itself
-- decides, in px at scale 1.
--   Full      Width, Height, Left, Pad, MixerWidth, TransportCell
--   Tabs      Width, Height, MinHeight, Top, Pad, Tablet and Compact (the cluster's sizes at 750 wide and under it), PlayWidth, MinWidth
--   List      Width, Rows (the LOAD list and the guest picker)
--   Chat      Width, Top (the hall chat window, top left under the topbar)
--   Units     Overview, Meter, Phase, Lane, LaneTag, KeyRow, KnobFader (multiples of Kit.Display.Unit)
--   Count     MeterCells, KnobColumns, PhaseCells
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelConfig. Tested by tests/mix_panel_layout.luau and
-- tests/mix_panel_knob.luau.
return table.freeze({
	Full = table.freeze({
		Width = 1152, -- the final Main board's panel width (item 117)
		Height = 484, -- the Main board's panel height at scale 1; the decks and the mixer take what their rows leave
		Left = 24, -- the Main board's panel left (and the Metrics board's (W - 48) / 1152 cap: 24 each side)
		Pad = 16, -- the board's side and bottom padding inside the panel
		MixerWidth = 368, -- the mixer column between the decks: two 110 px knob grids, faders and meters with room between
		-- a transport pad's width: two columns of three beside the jog, narrow enough that the jog is Kit.Display.JogSize
		-- (the Main board's: deck width less the two columns, the tempo column and two gaps)
		TransportCell = 75,
	}),
	Tabs = table.freeze({
		Width = 750, -- the tab layout's panel at scale 1 (Metrics board)
		Height = 325,
		MinHeight = 315, -- the shortest tabs panel: the PhoneCompact board's at 667 x 375, under the topbar's band
		Top = 44, -- px from the screen's top the tabs panel never passes: the Phone and PhoneCompact boards' topbar band
		Pad = 10, -- the phone and tablet boards' padding: the cluster of controls needs the width
		Tablet = table.freeze({ Cell = 96, Hot = 64, Jog = 100, Fine = 84, Gap = 12, Lane = 32 }),
		-- from 611 to 749 px of room: pads 78, hot cues 52, jog 86, TEMPO buttons 82, lanes 27 (Metrics board)
		Compact = table.freeze({ Cell = 78, Hot = 52, Jog = 86, Fine = 82, Gap = 8, Lane = 27 }),
		PlayWidth = 96, -- the pinned PLAY buttons' width
		MinWidth = 611, -- the narrowest room the compact cluster fits (Metrics board: "available width 611 to 749")
	}),
	List = table.freeze({
		Width = 358, -- the LOAD list and the guest picker: the deck column's width on the States board
		Rows = 4, -- rows showing before the list scrolls
	}),
	Chat = table.freeze({
		Width = 360, -- the hall chat window while the panel is open (Main board)
		Top = 58, -- under the topbar
	}),
	Units = table.freeze({
		Overview = 4, -- the 128 bar overview strip
		Meter = 2, -- a level meter's thickness
		Phase = 7, -- the phase meter: two beat bars
		Lane = 8, -- a full panel waveform lane's height
		LaneTag = 5, -- the A, B or A B tag at a lane's left
		KeyRow = 10, -- the key hint row above the panel
		-- from a channel knob's dial to its fader: the Main and Phone boards' 4 px inset of the 44 px dial in its 52 px
		-- grid cell plus the strip's 4 px gap
		KnobFader = 2,
	}),
	Count = table.freeze({
		MeterCells = 15, -- a channel's level meter has this many cells (the user's boards)
		KnobColumns = 2, -- a strip's knob grid: two columns of two (HIGH MID, LOW FILTER)
		PhaseCells = 16, -- a phase meter row's cells: a bar's 16ths (the Main board)
	}),
})
