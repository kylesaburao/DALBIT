--!strict
-- MixHudConfig: every word, key, size and time of MIX's strip on the DJ's screen, frozen. Pure Luau, no Roblox API. The
-- strip's look is Kit.Display's (through HudText, HudChips and the DECKS HUD's look); this holds only what MIX adds:
--   Words   Tap, Early, Late, Drop, Crowd (the rows' words); Set (a format: the set's track number and its length);
--           Offset (a format: the last tap's whole milliseconds and Early or Late)
--   Key     the keyboard key's Enum.KeyCode name for TAP
--   Gui     the name of the ScreenGui the set toast is drawn in
--   Size    RingUnits (the beat ring's and the drop ring's diameter), PipUnits (a pip's), BarUnits (the crowd bar's
--           height): each a number of the HUD's RowGap
--   Beat    Grow (the beat ring's largest growth, a share of its size, on the beat)
--   Cue     LeadSeconds (the drop ring closes over this long before the riser is due), HoldSeconds (it stays shut this long
--           after), MinShare (the ring's size when shut, a share of its open size)
--   Toast   Seconds (the set toast stays this long), Gap (RowGap multiples of room under the top of the screen)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixHudConfig. Mirror of
-- studio/services/ReplicatedStorage/DalbitMix/MixHudConfig.luau. Tested by tests/mix_hud.luau.

export type MixHudConfig = {
	Words: {
		Tap: string,
		Early: string,
		Late: string,
		Drop: string,
		Crowd: string,
		Set: string,
		Offset: string,
	},
	Key: string,
	Gui: string,
	Size: { RingUnits: number, PipUnits: number, BarUnits: number },
	Beat: { Grow: number },
	Cue: { LeadSeconds: number, HoldSeconds: number, MinShare: number },
	Toast: { Seconds: number, Gap: number },
}

local MixHudConfig: MixHudConfig = {
	Words = table.freeze({
		Tap = "TAP",
		Early = "EARLY",
		Late = "LATE",
		Drop = "DROP",
		Crowd = "CROWD",
		Set = "SET %d/%d",
		Offset = "%d MS %s",
	}),
	Key = "T",
	Gui = "DalbitMix",
	Size = table.freeze({ RingUnits = 4, PipUnits = 2, BarUnits = 1 }),
	Beat = table.freeze({ Grow = 0.25 }),
	Cue = table.freeze({ LeadSeconds = 2, HoldSeconds = 0.5, MinShare = 0.4 }),
	Toast = table.freeze({ Seconds = 4, Gap = 2 }),
}

return table.freeze(MixHudConfig)
