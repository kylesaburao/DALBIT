--!strict
-- The names the player shift HUDs (WorkHud, BarHud, HostHud, DecksHud and their modules) own, so no HUD writes one as a
-- literal: its ScreenGuis, the kinds of its taps, the places a prompt's parts are found and the module warning prefixes.
-- Names the shift rules share (the Request verbs and Panel names, the states, WorkConfig.Client's per-name prefixes) are
-- WorkNames', not repeated here. Pure Luau, no Roblox API and no
-- requires, so the offline tests read it (studio/player/tests/work.luau).
--   WorkClientNames.Gui.<g>      a HUD's ScreenGui: Work (WorkHud), Bar (BarHud), Host (HostHud)
--   WorkClientNames.Panel.<p>    the panels' and cards' Instance names: Work, Job, Mixer, Host
--   WorkClientNames.Side.<s>     where a panel stands: Centre (the screen's) or Left (its left edge's middle)
--   WorkClientNames.Pill.<p>     the top centre pills' names: OnShift, Goal and Line
--   WorkClientNames.Pick.<k>     what a tap on the PASS card picks: Plate or Ticket
--   WorkClientNames.Tap.<t>      what a tap on a WORK chip does: ClockIn (an OPEN chip off shift, or JOIN DJ LINE) or
--                                Switch (an OPEN chip on another shift: clock out, then in)
--   WorkClientNames.Class.<c>    the Roblox classes checked by name: ProximityPrompt, RemoteEvent
--   WorkClientNames.Warn         the prefix of every warning a shift HUD module says
--   WorkClientNames.Needs        the WorkConfig.Client names the HUDs read by name (the offline test checks each is there)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkClientNames. Mirror of studio/player/client/WorkClientNames.luau in
-- the project folder.
local WorkClientNames = table.freeze({
	Gui = table.freeze({
		Work = "DalbitWork",
		Bar = "DalbitBar",
		Host = "DalbitHost",
	}),
	Panel = table.freeze({ Work = "Work", Job = "Job", Mixer = "Mixer", Host = "Host" }),
	Side = table.freeze({ Centre = "Centre", Left = "Left" }),
	Pill = table.freeze({ OnShift = "OnShift", Goal = "Goal", Line = "Line" }),
	Pick = table.freeze({ Plate = "Plate", Ticket = "Ticket" }),
	Tap = table.freeze({ ClockIn = "ClockIn", Switch = "Switch" }),
	-- the Roblox classes the HUDs check by name
	Class = table.freeze({ ProximityPrompt = "ProximityPrompt", RemoteEvent = "RemoteEvent" }),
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
		"HypeAttribute",
		"HypeGap",
	}),
})

export type Names = typeof(WorkClientNames)

return WorkClientNames
