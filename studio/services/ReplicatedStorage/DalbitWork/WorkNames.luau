--!strict
-- WorkNames: the names the shift rules (WorkRules, JobRules, DeckRules) and WorkConfig share, each defined once and
-- frozen. Pure data, requires nothing. ReplicatedStorage.DalbitWork.WorkNames.
--
--   WorkNames.ShiftEvent the Shift event's kinds (the profile's seam): ClockIn, Job, ClockOut
--   WorkNames.ClockOutWhy a ClockOut event's argument: nil for a plain clock-out, Completed (a player DJ's completed turn:
--                      SHIFT whatever its length and jobs) or Forfeit (a turn voted off or removed: no SHIFT)
--   WorkNames.SeatName a string.format pattern of a DJ seat booked with no NPC stepping aside: the chip's id, the UserId
--   WorkNames.Request, Panel the Request remote's verbs and its panels
--   WorkNames.State    a chip's state from WorkRules, or Loading until the profile accepts new shifts
--   WorkNames.Role     roster roles whose station chips have distinct ids
--   WorkNames.JobStat  job counters shared with the goal matcher
--   WorkNames.Refusal  why WorkRules.clockIn refuses: already on a shift, the entry not free, a chip with no role
--   WorkNames.Kind     the job kinds of the NPC job queue (Service.KINDS; Kit.Npc.JobRoles has a key for each)
--   WorkNames.Verb     the prompts a chip's player is offered (WorkConfig.Verbs has an entry for each)
--   WorkNames.Offer    the verbs of an offered prompt (JobRules.offers): the Verb names, plus Step (a cook step) and
--                      Deliver (the tray at its table), and TABLESIDE GRILL's Grill, Take and GrillDone (the job
--                      card's DONE, sent as a Do press)
--   WorkNames.OfferId  string.format patterns of the prompts' ids that carry the ticket (and the step), or a grill table's key
--   WorkNames.Look     how a mixed drink came out
--   WorkNames.Prefix   the prefixes of WorkConfig.Client's per-name keys the HUDs read as attributes
local WorkNames = table.freeze({
	-- the Shift event's first argument after the player (WorkConfig.Client.Event, the profile's seam)
	JobStat = table.freeze({ Carry = "traysCarried", Mix = "drinksMixed", Decks = "tracksPlayed" }),
	ShiftEvent = table.freeze({ ClockIn = "ClockIn", Job = "Job", ClockOut = "ClockOut" }),
	ClockOutWhy = table.freeze({ Completed = "Completed", Forfeit = "Forfeit" }),
	-- a seat's shift name, never a roster name, so a second player DJ books beside the one the NPC stepped aside for
	SeatName = "%s:%d",
	-- Line: the hall's DJ chip while another system runs its DJ line (DeckHooks.claimHall): a press joins the line
	State = table.freeze({ Open = "Open", Full = "Full", Line = "Line", Loading = "Loading" }),
	-- the Request remote's first argument (client to server), and its second for Close
	Request = table.freeze({
		ClockIn = "ClockIn",
		ClockOut = "ClockOut",
		Close = "Close",
		Ready = "Ready",
		Do = "Do",
		Hold = "Hold",
		Match = "Match",
		Call = "Call",
		Mix = "Mix",
		Assign = "Assign",
	}),
	Panel = table.freeze({ Work = "Work", Host = "Host", Mix = "Mix" }),
	-- the roster role of the DJ chip's entries, the profile's Dj ladder
	Role = table.freeze({ Dj = "Dj", Bartender = "Bartender" }),
	Refusal = table.freeze({ Shift = "shift", Full = "full", Role = "role" }),
	Kind = table.freeze({
		Order = "Order",
		Cook = "Cook",
		Plate = "Plate",
		Lift = "Lift",
		Carry = "Carry",
		GrillFor = "GrillFor",
	}),
	Verb = table.freeze({
		Cook = "Cook",
		Plate = "Plate",
		Run = "Run",
		Carry = "Carry",
		Mix = "Mix",
		Greet = "Greet",
		Seat = "Seat",
		Decks = "Decks",
		TakeCoat = "TakeCoat",
		ReturnCoat = "ReturnCoat",
		GiveCoat = "GiveCoat",
		WaveIn = "WaveIn",
		HoldBack = "HoldBack",
		Welcome = "Welcome",
		SeatVip = "SeatVip",
		PourTower = "PourTower",
		Grill = "Grill",
	}),
	Offer = table.freeze({
		Cook = "Cook",
		Run = "Run",
		Carry = "Carry",
		Mix = "Mix",
		Greet = "Greet",
		Step = "Step",
		Deliver = "Deliver",
		TakeCoat = "TakeCoat",
		ReturnCoat = "ReturnCoat",
		WaveIn = "WaveIn",
		HoldBack = "HoldBack",
		Welcome = "Welcome",
		SeatVip = "SeatVip",
		PourTower = "PourTower",
		Grill = "Grill",
		Take = "Take",
		GrillDone = "GrillDone",
	}),
	OfferId = table.freeze({
		Step = "Step:%s:%d",
		Deliver = "Deliver:%s",
		Grill = "Grill:%s",
		Take = "Take:%s",
		GrillDone = "GrillDone:%s",
	}),
	Look = table.freeze({ Right = "Right", Off = "Off", Cloudy = "Cloudy" }),
	Prefix = table.freeze({
		Group = "Group_",
		Verb = "Verb_",
		Step = "Step_",
		Hold = "Hold_",
		Bar = "Bar_",
		Player = "Player_",
		Class = "Class_",
		Look = "Look_",
		Lock = "Lock_",
	}),
})

export type Names = typeof(WorkNames)

return WorkNames
