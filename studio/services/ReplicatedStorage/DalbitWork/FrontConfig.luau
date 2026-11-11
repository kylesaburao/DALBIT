--!strict
-- FrontConfig: the values of the front roles' jobs (brief 61 item 44): the coat check's rail, the security podium's wave in,
-- the VIP host's ledge, the ECLIPSE bar's orders and the DJ's DROP, each with its reason. These values are DalbitWork's own,
-- not Kit's; the places are Plan's rects by name. Pure data and one builder over Plan and Kit values, requiring nothing, so
-- the offline tests drive it. ModuleScript at ReplicatedStorage.DalbitWork.FrontConfig.
--
--   FrontConfig.build(kit, plan) -> Front   the frozen section WorkConfig.build puts at Config.Front. kit is the Palette
--       finishes it reads and plan the AVATAR_H and the places' rects { x0, y0, x1, y1 } (FrontKit and FrontPlan below)
--   FrontConfig.Gate    the kinds of job the gaps rate-limit (Coat, Wave, Hold, Welcome, Seat, Pour, Drop)
--   Front.GuestFloorSeconds, Front.Posts   the guest floor's window and the names of the posts it keeps
-- Types: Front, Places, FrontKit, FrontPlan.
export type Rect = { number }
export type Finish = unknown
export type Places = {
	Coat: string,
	Podium: string,
	Stand: string,
	Ledge: string,
	Bar: string,
	BarFront: string,
	Console: string,
}
export type Front = {
	Places: Places,
	Gap: { [string]: number },
	AutoSeconds: number,
	GuestFloorSeconds: number,
	Posts: { Coat: string, Wave: string, Bar: string },
	CoatOneIn: number,
	BarOneIn: number,
	BarPlace: string,
	BarClass: string,
	BarSkip: { string },
	BarChip: string,
	DropPad: string,
	PadSeparator: string,
	DropBeats: number,
	StandOff: number,
	HoldBack: { Back: number, Hold: number },
	Rail: {
		Slots: number,
		TicketWrap: number,
		Folder: string,
		Inset: number,
		Height: number,
		Bar: number,
		CoatWidth: number,
		CoatLength: number,
		CoatThick: number,
		Ticket: number,
		Reach: number,
		PromptAlong: number,
		RailFinish: Finish,
		CoatFinish: Finish,
		TicketMargin: number,
		Names: { Rail: string, Body: string, Coat: string, Ticket: string, Give: string, Return: string },
		Words: { Give: string, Return: string, Object: string },
		TicketFormat: string,
	},
	Lines: { Welcome: string, Colleague: string },
	Words: { [string]: string },
}
export type FrontKit = { Palette: { Brass: Finish, Hood: Finish } }
export type FrontPlan = { AVATAR_H: number }

local FrontConfig = {}

-- the kinds of job the gaps rate-limit, the keys of Front.Gap
FrontConfig.Gate = table.freeze({
	Coat = "Coat",
	Wave = "Wave",
	Hold = "Hold",
	Welcome = "Welcome",
	Seat = "Seat",
	Pour = "Pour",
	Drop = "Drop",
})
local Gate = FrontConfig.Gate

function FrontConfig.build(kit: FrontKit, plan: FrontPlan): Front
	local front: Front = {
		-- the places, by the Plan's names: the vestibule's coat counter, the security podium, the VIP host's stand, the VIP
		-- ledge, ECLIPSE's service bar and the club's console
		Places = {
			Coat = "COAT_CHECK",
			Podium = "SECURITY_PODIUM",
			Stand = "VIP_HOST_STAND",
			Ledge = "VIP_LEDGE",
			Bar = "SERVICE_BAR",
			BarFront = "SERVICE_FRONT", -- the plan x the bar's public side stands from
			Console = "DJ_CONSOLE",
		},
		-- at most one job of each kind per Gap seconds per player on the chip: a coat arrival, a wave in, a hold back, a welcome, a
		-- seat for a VIP, a tower poured, a drop.
		-- A minute keeps the front roles inside the pay band the floor roles set; a drop is a phrase's rarer act
		Gap = {
			[Gate.Coat] = 60,
			[Gate.Wave] = 60,
			[Gate.Hold] = 60,
			[Gate.Welcome] = 60,
			[Gate.Seat] = 60,
			[Gate.Pour] = 60,
			[Gate.Drop] = 120,
		},
		-- how long a guest waits at the counter or the podium before it walks on by itself, so nothing ever stalls (the
		-- brief's twenty seconds for WAVE IN; the coat counter's wait is the same)
		AutoSeconds = 20,
		-- a worked coat check, podium or ECLIPSE bar sees a guest at least this often (the user's rule, brief 61 item 58, two
		-- minutes) even at a Low crowd; a floor guest is sent when no natural job came within it
		GuestFloorSeconds = 120,
		-- the posts the floor keeps by name (the keys of FrontRules.floor)
		Posts = { Coat = "Coat", Wave = "Wave", Bar = "Bar" },
		-- of the arrivals asked while a gate is open: one in CoatOneIn stops at the coat counter ("some of them"), one in
		-- BarOneIn walks to the bar and orders (the brief's one in twenty)
		CoatOneIn = 3,
		BarOneIn = 20,
		-- the ECLIPSE list a club guest orders from: MenuData's drinks served at ECLIPSE, but the champagne tower, which is
		-- a booth's order
		BarPlace = "Eclipse",
		BarClass = "Drink",
		BarSkip = { "ChampagneTower" },
		BarChip = "EclipseBar", -- the ECLIPSE bar chip (a WorkConfig.Chips id): its player tends the club bar
		PadSeparator = "_", -- between the zone and the pad in the music's per-pad attribute (SoundSync's, as the decks write it)
		DropPad = "Riser", -- the DECKS pad (WorkConfig.Decks.Pads) whose landing on a phrase start is a drop
		-- a RISER lands on a phrase start when the pad's end is within this many beats of it
		DropBeats = 1,
		-- a guest's standing place in front of a counter or podium, studs off its rect's edge
		StandOff = 2,
		-- HOLD BACK: a fan steps this many studs back (a body and a half of room) and stands this many seconds before it walks
		-- to where it stood; the fans of a visit are held back once, so a short step reads as the guard's doing
		HoldBack = { Back = 3, Hold = 4 },
		Rail = {
			Slots = 10, -- coats the rail holds; a full rail takes no more
			TicketWrap = 99, -- the ticket numbers run 1 to this, then start again
			Folder = "DalbitCoatRail", -- the Model under Workspace the rail and its coats are made in
			Inset = 0.5, -- the rail's distance in from the rect's back edge, studs
			Height = plan.AVATAR_H, -- the rail bar's height over the floor
			Bar = 0.2, -- the rail bar's thickness
			CoatWidth = 0.7, -- a coat's width, a share of the slot spacing
			CoatLength = 3.4, -- a coat's hang, studs
			CoatThick = 0.6,
			Ticket = 0.8, -- the ticket tag's side
			Reach = 8, -- the GIVE and RETURN prompts' reach, a station's
			PromptAlong = 0.25, -- each prompt's place along the bar from its middle, a share of its length
			RailFinish = kit.Palette.Brass,
			CoatFinish = kit.Palette.Hood,
			TicketMargin = 0.1, -- the number's margin inside its tag, a share of the tag
			Names = {
				Rail = "Rail",
				Body = "Body",
				Coat = "Coat_%d",
				Ticket = "Ticket_%d",
				Give = "GiveCoatPrompt",
				Return = "ReturnCoatPrompt",
			},
			Words = { Give = "GIVE COAT", Return = "RETURN COAT", Object = "COAT CHECK" },
			TicketFormat = "%d",
		},
		-- a line is sentence case (NPC chat bubbles)
		Lines = { Welcome = "Welcome to the VIP floor.", Colleague = "Welcome aboard, we have got this shift." },
		-- the offers' words by WorkNames.Offer
		Words = {
			TakeCoat = "TAKE COAT",
			ReturnCoat = "RETURN COAT",
			GiveCoat = "GIVE COAT",
			WaveIn = "WAVE IN",
			HoldBack = "HOLD BACK",
			Welcome = "WELCOME",
			SeatVip = "SEAT VIP",
			PourTower = "POUR TOWER",
			Drop = "DROP",
		},
	}
	return front
end

return FrontConfig
