--!strict
-- The names the player shift HUDs (WorkHud, BarHud, HostHud, DecksHud and their modules) own, so no HUD writes one as a
-- literal: its ScreenGuis, the kinds of its taps, the places a prompt's parts and a deck's audio instances are found and
-- the module warning prefixes. Names the shift rules share (the Request verbs and Panel names, the states, the deck
-- verbs, WorkConfig.Client's per-name prefixes) are WorkNames', not repeated here. Pure Luau, no Roblox API and no
-- requires, so the offline tests read it (studio/player/tests/work.luau).
--   WorkClientNames.Gui.<g>      a HUD's ScreenGui: Work (WorkHud), Bar (BarHud), Host (HostHud), Decks (DecksHud);
--                                MixSlot the empty row under the DECKS plate's sections where the MIX minigame's client builds
--   WorkClientNames.Panel.<p>    the panels' and cards' Instance names: Work, Job, Mixer, Host, Decks
--   WorkClientNames.Side.<s>     where a panel stands: Centre (the screen's) or Left (its left edge's middle)
--   WorkClientNames.Pill.<p>     the top centre pills' names: OnShift, Goal and Line
--   WorkClientNames.Pick.<k>     what a tap on the PASS card picks: Plate or Ticket
--   WorkClientNames.Tap.<t>      what a tap on a WORK chip does: ClockIn (an OPEN chip off shift, or JOIN DJ LINE) or
--                                Switch (an OPEN chip on another shift: clock out, then in)
--   WorkClientNames.Audio.<a>    the instances DecksFx makes beside a zone's music player: Filter, Echo
--   WorkClientNames.Pad.<p>      the pads DecksFx gives a sound (Filter, Echo); WorkClientNames.Fx.<f> the names of its sound
--                                values after WorkNames.Prefix.Fx (FilterType, FilterHigh, FilterLow, EchoDelay,
--                                EchoFeedback, EchoWet)
--   WorkClientNames.Deck.<d>     the DECKS panel's words after WorkNames.Prefix.Deck (NowPlaying, Next, Skip, Hype, Crossfade, Seconds, None);
--                                WorkClientNames.PadSeparator the "_" between a zone and its pad in SoundSync's attribute
--   WorkClientNames.Class.<c>    the Roblox classes checked by name: Wire, ProximityPrompt, RemoteEvent
--   WorkClientNames.Warn         the prefix of every warning a shift HUD module says
--   WorkClientNames.Needs        the WorkConfig.Client names the HUDs read by name (the offline test checks each is there)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkClientNames. Mirror of studio/player/client/WorkClientNames.luau in
-- the project folder.
local WorkClientNames = table.freeze({
	Gui = table.freeze({
		Work = "DalbitWork",
		Bar = "DalbitBar",
		Host = "DalbitHost",
		Decks = "DalbitDecks",
		MixSlot = "MixSlot",
	}),
	Panel = table.freeze({ Work = "Work", Job = "Job", Mixer = "Mixer", Host = "Host", Decks = "Decks" }),
	Side = table.freeze({ Centre = "Centre", Left = "Left" }),
	Pill = table.freeze({ OnShift = "OnShift", Goal = "Goal", Line = "Line" }),
	Pick = table.freeze({ Plate = "Plate", Ticket = "Ticket" }),
	Tap = table.freeze({ ClockIn = "ClockIn", Switch = "Switch" }),
	Audio = table.freeze({ Filter = "DeckFilter", Echo = "DeckEcho" }),
	-- the pads that have a sound (WorkConfig.Decks.Pads names three; RISER has none), and the names of the pads' sound
	-- values after WorkNames.Prefix.Fx in WorkConfig.Client
	Pad = table.freeze({ Filter = "Filter", Echo = "Echo" }),
	Fx = table.freeze({
		FilterType = "FilterType",
		FilterHigh = "FilterHigh",
		FilterLow = "FilterLow",
		EchoDelay = "EchoDelay",
		EchoFeedback = "EchoFeedback",
		EchoWet = "EchoWet",
	}),
	-- the names of the DECKS panel's words after WorkNames.Prefix.Deck in WorkConfig.Client, and the separator between a
	-- zone and its pad in SoundSync's pad attribute (WorkConfig.Decks.PadAttribute .. zone .. separator .. pad)
	Deck = table.freeze({
		NowPlaying = "NowPlaying",
		Next = "Next",
		Skip = "Skip",
		Hype = "Hype",
		Crossfade = "Crossfade",
		Seconds = "Seconds",
		None = "None",
	}),
	PadSeparator = "_",
	-- the Roblox classes the HUDs check by name
	Class = table.freeze({ Wire = "Wire", ProximityPrompt = "ProximityPrompt", RemoteEvent = "RemoteEvent" }),
	Warn = "DalbitPlayer.Work: ",
	Needs = table.freeze({
		"Folder",
		"Request",
		"State",
		"RequestGap",
		"DisplayOrder",
		"ChipHeight",
		"ChipPaddingX",
		"PanelPadding",
		"SectionGap",
		"RowGap",
		"LabelHeight",
		"RingWidth",
		"LineHeight",
		"ScreenMargin",
		"Unit",
		"CornerRadius",
		"MessageTextSize",
		"ReferenceHeight",
		"MinScale",
		"MaxScale",
		"WorkColumns",
		"BarColumns",
		"TableColumns",
		"Open",
		"Full",
		"JoinLine",
		"Groups",
		"OnShift",
		"RankFormat",
		"Locked",
		"Unlock",
		"PassUnavailable",
		"UnlockQuestion",
		"Price",
		"Balance",
		"NeedMore",
		"BackIn",
		"ClockOut",
		"Title",
		"Close",
		"Call",
		"Plates",
		"Tickets",
		"PassEmpty",
		"FreeMix",
		"NoTaps",
		"TableFormat",
		"TableSample",
		"SizeFormat",
		"NoParties",
		"NoTables",
		"Deliver",
		"BackBar",
		"Methods",
		"MaxTaps",
		"StationReach",
		"PromptFolder",
		"PromptPart",
		"Flash",
		"LineSeconds",
		"LineFade",
		"ClockFolder",
		"ClockPrompt",
		"ClockPromptOnShift",
		"DeckWidth",
		"Pads",
		"PadSeconds",
		"PadAttribute",
		"HypeAttribute",
		"HypeGap",
		"FadeLeast",
		"FadeMost",
	}),
})

export type Names = typeof(WorkClientNames)

return WorkClientNames
