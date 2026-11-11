--!strict
-- WorkGearNames: the names of the work tools (brief 61 item 88, mech-design.md sections 2 and 7), each defined once
-- and frozen. Pure data, requires nothing. ReplicatedStorage.DalbitWork.WorkGearNames.
--
--   WorkGearNames.Tool      the tool keys, one per work Tool (a Tool's key attribute, WorkGearConfig.Tools' keys)
--   WorkGearNames.ToolOrder the tools in their one fixed order: a kit lists its tools in this order within each verb
--   WorkGearNames.Target    the kinds of world target a use press can hit (a pick box's kind attribute). Slice 1: Slip
--                           (a rail slip), Food (the dish at a station), Plate (a pass plate), Ticket (a pass ticket),
--                           Bell, PassTray (the carry-ready tray at the pass's hot end), LiftRack (the service car's
--                           rack), Table (a delivery table). Later slices: Bottle, Vessel, DripTray, Glass, Piece, Rest,
--                           Tablet, Guest, Tower, Fans, Coat
--   WorkGearNames.Attr      the attribute names: Tool (a work Tool's key), Gear (true on a Tool that is work gear),
--                           TargetKind and TargetId (a pick box's target, the id a string)
--   WorkGearNames.Folder    the Workspace folder WorkProps builds the shared props under
--   WorkGearNames.TargetSep the separator of a target key (WorkGearRules.targetKey): kind, then the id after the first
--   WorkGearNames.KitModel  a tool whose model is a Kit-owned one WorkGear reads: Tray (Kit.Food.Models.Tray, the
--                           walnut board) and Tongs (Kit.Food.Hand.Tools.Tongs)
--   WorkGearNames.Anim      the slots of the two new gestures' ids (WorkGearConfig.Anim)
--   WorkGearNames.Sound     the slots of the new sounds (WorkGearConfig.Sounds)
--   WorkGearNames.Any       the use word for a press any tool may make (WorkGearConfig.Uses)
local Tool = table.freeze({
	Knife = "Knife",
	Spatula = "Spatula",
	Ladle = "Ladle",
	Chopsticks = "Chopsticks",
	Tongs = "Tongs",
	Cloth = "Cloth",
	Tray = "Tray",
	Jigger = "Jigger",
	Shaker = "Shaker",
	BarSpoon = "BarSpoon",
	Menus = "Menus",
	GuestList = "GuestList",
	Bottle = "Bottle",
	Scanner = "Scanner",
	Torch = "Torch",
	Hanger = "Hanger",
})

local WorkGearNames = table.freeze({
	Tool = Tool,
	ToolOrder = table.freeze({
		Tool.Knife,
		Tool.Spatula,
		Tool.Ladle,
		Tool.Chopsticks,
		Tool.Tongs,
		Tool.Cloth,
		Tool.Tray,
		Tool.Jigger,
		Tool.Shaker,
		Tool.BarSpoon,
		Tool.Menus,
		Tool.GuestList,
		Tool.Bottle,
		Tool.Scanner,
		Tool.Torch,
		Tool.Hanger,
	}),
	Target = table.freeze({
		Slip = "Slip",
		Food = "Food",
		Plate = "Plate",
		Ticket = "Ticket",
		Bell = "Bell",
		PassTray = "PassTray",
		LiftRack = "LiftRack",
		Table = "Table",
		Bottle = "Bottle",
		Vessel = "Vessel",
		DripTray = "DripTray",
		Glass = "Glass",
		Piece = "Piece",
		Rest = "Rest",
		Tablet = "Tablet",
		Guest = "Guest",
		Tower = "Tower",
		Fans = "Fans",
		Coat = "Coat",
	}),
	Attr = table.freeze({
		Tool = "WorkTool",
		Gear = "WorkGear",
		TargetKind = "WorkTargetKind",
		TargetId = "WorkTargetId",
	}),
	Folder = "WorkProps",
	TargetSep = ":",
	KitModel = table.freeze({ Tray = "Tray", Tongs = "Tongs" }),
	Anim = table.freeze({ WorkShake = "WorkShake", WorkPoint = "WorkPoint" }),
	Sound = table.freeze({
		BoardKnock = "BoardKnock",
		LidRattle = "LidRattle",
		Glug = "Glug",
		Shaker = "Shaker",
		ScannerBeep = "ScannerBeep",
		PerfectChime = "PerfectChime",
	}),
	Any = "Any",
})

export type Names = typeof(WorkGearNames)

return WorkGearNames
