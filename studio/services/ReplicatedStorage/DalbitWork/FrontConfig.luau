--!strict
-- FrontConfig: the values of the front roles' jobs (brief 61 item 44): the coat check's rail, the security podium's wave in,
-- the VIP host's ledge, the ECLIPSE bar's orders and the DJ's DROP, each with its reason. These values are DalbitWork's own,
-- not Kit's; the places are Plan's rects by name. Pure data and one builder over Plan and Kit values, requiring nothing, so
-- the offline tests drive it. ModuleScript at ReplicatedStorage.DalbitWork.FrontConfig.
--
--   FrontConfig.build(kit, plan) -> Front   the frozen section WorkConfig.build puts at Config.Front. kit is the Palette
--       finishes it reads and plan the AVATAR_H and the places' rects { x0, y0, x1, y1 } (FrontKit and FrontPlan below)
-- Types: Front, Places, FrontKit, FrontPlan.
export type Rect = { number }
export type Finish = unknown
export type Places = {
	Coat: string,
	Podium: string,
	Stand: string,
	Ledge: string,
	Bar: string,
	Console: string,
}
export type Front = {
	Places: Places,
	Gap: { Coat: number, Wave: number, Welcome: number, Drop: number },
	AutoSeconds: number,
	CoatOneIn: number,
	BarOneIn: number,
	DropBeats: number,
	StandOff: number,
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
		RailFinish: Finish,
		CoatFinish: Finish,
		TicketFinish: Finish,
		Names: { Rail: string, Coat: string, Ticket: string, Give: string, Return: string },
		Words: { Give: string, Return: string, Object: string },
		TicketFormat: string,
	},
	Lines: { Welcome: string, Colleague: string },
	Words: { [string]: string },
}
export type FrontKit = { Palette: { Brass: Finish, Ceramic: Finish, Hood: Finish } }
export type FrontPlan = { AVATAR_H: number }

local FrontConfig = {}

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
			Console = "DJ_CONSOLE",
		},
		-- at most one job of each kind per Gap seconds per player on the chip: a coat arrival, a wave in, a welcome, a drop.
		-- A minute keeps the front roles inside the pay band the floor roles set; a drop is a phrase's rarer act
		Gap = { Coat = 60, Wave = 60, Welcome = 60, Drop = 120 },
		-- how long a guest waits at the counter or the podium before it walks on by itself, so nothing ever stalls (the
		-- brief's twenty seconds for WAVE IN; the coat counter's wait is the same)
		AutoSeconds = 20,
		-- of the arrivals asked while a gate is open: one in CoatOneIn stops at the coat counter ("some of them"), one in
		-- BarOneIn walks to the bar and orders (the brief's one in twenty)
		CoatOneIn = 3,
		BarOneIn = 20,
		-- a RISER lands on a phrase start when the pad's end is within this many beats of it
		DropBeats = 1,
		-- a guest's standing place in front of a counter or podium, studs off its rect's edge
		StandOff = 2,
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
			RailFinish = kit.Palette.Brass,
			CoatFinish = kit.Palette.Hood,
			TicketFinish = kit.Palette.Ceramic,
			Names = {
				Rail = "Rail",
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
