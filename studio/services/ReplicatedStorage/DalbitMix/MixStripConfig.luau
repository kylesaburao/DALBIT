--!strict
-- MixStripConfig: the numbers and words of the hall DJ panel's centre wave strip, frozen, each with its reason: the strip's
-- boards (docs/detail-notes/61/dj-ui/WaveStrip.dc.html, "Parts and rules" and the metrics frames; Components.dc.html section
-- 8), brief 61 items 217, 222, 225 and 226. Pure Luau, no Roblox API; requires MixConfig. The window (16 s, a third of it
-- before the playhead), the hot cue count and the phrase unit are MixConfig's (Wave, HotCue, Judge.Phrase.Units); spacing and
-- text sizes are Kit.Display's. Lengths are px at the panel's scale 1; the glue multiplies by the layout's scale.
--   Profile.Desktop, Profile.Phone   a strip's own sizes by layout (the full panel; the tabs, tablet and compact alike)
--   Profile.For(full)                the profile of a layout
--   OverviewH, Seam, Columns                    the rows' gap and the columns' gaps, the gutter and its boxes
--   Phase                            the 21-cell meter: cells, the cells a side, the zone, the gap, the beat a cell is
--   Line                             the beat, bar, phrase and playhead lines, the cue and hot cue marks
--   Chip                             the flag, the edge chip, the loop chip, the status tag and the arrows' size
--   Words                            the strip's own words (upper case, no middle dot)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixStripConfig. Tested by tests/mix_strip_layout.luau.
local MixConfig = require("./MixConfig")

export type Profile = {
	Lane: number, -- a lane's outer height (its 2 px ring included)
	Tag: number, -- the deck tag chip's side
	Phase: number, -- the phase row's height
	BeatLine: number, -- a beat line's length from its seam edge
	BarLine: number, -- a bar line's
	CueNotch: number, -- the cue point's notch, from the lane's outer edge
	EmptyH: number, -- the EMPTY plate's height
	LoopChip: boolean, -- the LOOP chip is drawn in the looping lane
}

local Desktop: Profile = table.freeze({
	Lane = 38, -- the full panel's lanes: 2 x 38 + 2 x 3 + 20 = the 102 px slot
	Tag = 28,
	Phase = 20,
	BeatLine = 8,
	BarLine = 14,
	CueNotch = 10,
	EmptyH = 30,
	LoopChip = true,
})
local Phone: Profile = table.freeze({
	Lane = 24, -- the tabs' lanes: 2 x 24 + 2 x 3 + 16 = the 70 px slot
	Tag = 24,
	Phase = 16,
	BeatLine = 5,
	BarLine = 9,
	CueNotch = 7,
	EmptyH = 16,
	LoopChip = false, -- a 24 px lane has no room for it; the lit LOOP pad names the loop
})

local Words = table.freeze({
	Hint = "TO PHRASE", -- the beats-to-next-phrase count's label
	Count = "00", -- the count's widest: two digits (a phrase is 32 beats)
	Rest = "--", -- no grid, no phase
	Paused = "PAUSED",
	Empty = "EMPTY",
	Loop = "LOOP",
	Zero = "0 MS", -- a phase of nothing names no deck
	Ms = "MS",
	Plus = "+",
})

return table.freeze({
	Profile = table.freeze({
		Desktop = Desktop,
		Phone = Phone,
		For = function(full: boolean): Profile
			return if full then Desktop else Phone
		end,
	}),
	OverviewH = 14, -- each deck's slim whole-track overview row (item 222): the deck screen's last row
	Seam = 3, -- px between lane A, lane B and the phase row; the phase cells' gap too
	Columns = table.freeze({
		Gap = 8, -- between the tag, the lane and the gutter
		Gutter = 112, -- the right column: TO PHRASE and the count, the phase readout
		Hint = 76, -- the TO PHRASE box's width
		HintGap = 4, -- between it and the count's box
		CountW = 28, -- the count's box: two digits ringed
		CountH = 20,
	}),
	Phase = table.freeze({
		Cells = 21, -- the meter: a centre cell and ten a side
		PerSide = 10,
		Zone = 24, -- the A and B letters' zones at the lane's ends
		BeatShare = 1 / 40, -- a cell is this share of the faster deck's beat (12 ms at 122 BPM)
		RingAt = 4, -- the phrase count sits in a ring from this many beats out
	}),
	Line = table.freeze({
		Width = 1, -- a beat or bar line, and a loop edge's halo
		Halo = 1, -- the dark halo each side of a beat, bar or phrase line, and of the playhead's seam bridge
		Phrase = 3, -- a phrase line's width: the full lane height
		Playhead = 2,
		Outline = 1, -- the playhead's dark outline
		Hot = 2, -- a hot cue's line and the cue notch's width
		LoopEdge = 2,
		LoopCap = 7, -- a loop's bracket caps: a shape no phrase line has
		LoopFill = 0.22, -- the loop region's Led share
		PausedFade = 0.55, -- a paused waveform's and its count's share
		FadeSeconds = 0.15, -- the waveform's fade to and from it (the board's motion table); at once under reduce motion
		BarBeats = MixConfig.Takeback.BeatsPerBar, -- a bar line every this many beats from the phrase grid
		PhraseBeats = MixConfig.Judge.Phrase.Units[1], -- a phrase line every this many beats
	}),
	Chip = table.freeze({
		FlagW = 18,
		FlagH = 16,
		FlagOffset = 3, -- a flag's left from its line's left
		EdgeH = 16, -- the edge chip and the loop chip
		EmptyPad = 10, -- the EMPTY plate's side padding, an opaque dark plate with square corners
		EmptyGap = 8, -- between its crescent and its word
		Crescent = 12, -- the crescent's side
		FlagRadius = 4, -- the flags' and edge chips' corners (a flag's two outer-edge corners are square)
		StatusH = 20, -- the PAUSED tag: a full-round ring tag, centred in the lane
		StatusPad = 8, -- its side padding inside its ring
		ArrowDepth = 6, -- the drawn arrows' length (an edge chip's, a pegged meter's), tip to base
		ArrowBase = 8, -- and their width across the base
		EdgeInset = 2, -- a chip's gap to the lane's inner edge
		EdgePad = 4, -- a chip's side padding round its words
		Radius = 6, -- the deck tag's and the ringed count's corners
		StatusInset = 8, -- the PAUSED tag's gap to the lane's inner left
		Gap = 4, -- between chips, flags and the status tag
	}),
	Words = Words,
})
