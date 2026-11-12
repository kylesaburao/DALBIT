--!strict
-- WorkNames: the names the shift rules (WorkRules, JobRules, DeckRules) and WorkConfig share, each defined once and
-- frozen. Pure data, requires nothing. ReplicatedStorage.DalbitWork.WorkNames.
--
--   WorkNames.ShiftEvent the Shift event's kinds (the profile's seam): ClockIn, Job, ClockOut
--   WorkNames.ClockOutWhy a ClockOut event's argument: nil for a plain clock-out, Completed (a player DJ's completed turn:
--                      SHIFT whatever its length and jobs) or Forfeit (a turn voted off or removed: no SHIFT)
--   WorkNames.SeatName a string.format pattern of a DJ seat booked with no NPC stepping aside: the chip's id, the UserId
--   WorkNames.Request, Panel, DeckVerb, DeckRefusal the Request remote's verbs, its panels, the DECKS verbs and why a
--                      DECKS verb is refused
--   WorkNames.State    a chip's state as WorkRules.state returns it (WorkConfig.Open, Full and JoinLine are its words)
--   WorkNames.Role     the roster role a seat chip works as (ECLIPSE's deck: Dj)
--   WorkNames.Refusal  why WorkRules.clockIn refuses: already on a shift, the entry not free, a chip with no role
--   WorkNames.Kind     the job kinds of the NPC job queue (Service.KINDS; Kit.Npc.JobRoles has a key for each)
--   WorkNames.Verb     the prompts a chip's player is offered (WorkConfig.Verbs has an entry for each)
--   WorkNames.Offer    the verbs of an offered prompt (JobRules.offers): the Verb names, plus Step (a cook step) and
--                      Deliver (the tray at its table), and TABLESIDE GRILL's Grill, Turn, Take and GrillDone (the job
--                      card's DONE, sent as a Do press)
--   WorkNames.DeckChange why the zone's track changed (JobRules.djPays)
--   WorkNames.OfferId  string.format patterns of the prompts' ids that carry the ticket (and the step), or a grill table's key
--   WorkNames.Look     how a mixed drink came out
--   WorkNames.Prefix   the prefixes of WorkConfig.Client's per-name keys the HUDs read as attributes
local WorkNames = table.freeze({
	-- the Shift event's first argument after the player (WorkConfig.Client.Event, the profile's seam)
	ShiftEvent = table.freeze({ ClockIn = "ClockIn", Job = "Job", ClockOut = "ClockOut" }),
	ClockOutWhy = table.freeze({ Completed = "Completed", Forfeit = "Forfeit" }),
	-- a seat's shift name, never a roster name, so a second player DJ books beside the one the NPC stepped aside for
	SeatName = "%s:%d",
	-- Line: the hall's DJ chip while another system runs its DJ line (DeckHooks.claimHall): a press joins the line
	State = table.freeze({ Open = "Open", Full = "Full", Line = "Line" }),
	-- the Request remote's first argument (client to server), and its second for Close and Deck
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
		Deck = "Deck",
	}),
	Panel = table.freeze({ Work = "Work", Host = "Host", Mix = "Mix" }),
	DeckVerb = table.freeze({ Next = "Next", Skip = "Skip", Pad = "Pad", Hype = "Hype", Fade = "Fade" }),
	DeckRefusal = table.freeze({
		Bad = "Bad",
		Busy = "Busy",
		NoMusic = "NoMusic",
		NotListed = "NotListed",
		NotOn = "NotOn",
		Closed = "Closed",
		NoFade = "NoFade",
		Handed = "Handed",
	}),
	-- the roster role a seat chip (a chip no NPC entry stands behind) works as, the profile's Dj ladder
	Role = table.freeze({ Dj = "Dj" }),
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
		Drop = "Drop",
		Grill = "Grill",
	}),
	-- why the zone's track changed, as the decks tell JobRules.djPays: only a NEXT that played pays
	DeckChange = table.freeze({ Next = "Next", Skip = "Skip", Natural = "Natural", Staff = "Staff" }),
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
		Turn = "Turn",
		Take = "Take",
		GrillDone = "GrillDone",
	}),
	OfferId = table.freeze({
		Step = "Step:%s:%d",
		Deliver = "Deliver:%s",
		Grill = "Grill:%s",
		Turn = "Turn:%s",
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
		Pad = "Pad_",
		Deck = "Deck_",
		Fx = "Fx_",
		Player = "Player_",
		Class = "Class_",
		Look = "Look_",
		Lock = "Lock_",
	}),
})

export type Names = typeof(WorkNames)

return WorkNames
