--!strict
-- The house's NPCs (phase 6a, docs/detail-notes/6a/README.md): customer parties and staff, run by
-- ServerScriptService.DalbitNpcs from the pure modules Machine, Seating, Service and Population, which read these
-- values (passed in, never required).
-- Kit.Npc's statements, as the function Kit calls where they stand in Kit's order (studio/build/Kit.luau), with
-- Kit itself, Plan and the top-level values of Kit that they read (Outer): they set Kit.Npc and read the sections
-- before them as they did inline. Read the values through Kit.
-- The one copy. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that copy's
-- `require(script.Parent.KitNpc)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach it
-- through the forwarder ServerStorage.DalbitBuild.KitNpc (studio/build/KitNpc.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitNpc. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau in the project folder.

-- Kit, which is nonstrict and built field by field: every section is read as it stands when this runs
type Kit = { [string]: any }
-- the layout data (studio/build/Plan.luau, generated and nonstrict)
type Plan = { [string]: any }
-- Kit's top-level values these statements read, by name
export type Outer = {
	-- SKY GATE's park's site key
	ParkSite: string,
	-- the sky car bar's place, key, bay and name
	SkyCarBar: { Place: string, Key: string, Bay: string, Name: string },
	-- the sky car bay's staff post
	SkyCarPost: string,
}

return function(Kit: Kit, Plan: Plan, outer: Outer)
	local PARK_SITE = outer.ParkSite
	local SKY_CAR_BAR = outer.SkyCarBar
	local SKY_CAR_POST = outer.SkyCarPost
	local M = Enum.Material
	Kit.Npc = {
		-- parties (the user's round 1: parties of 1 to 6, seated together)
		PartyMax = 6, -- the largest party: one grill table's six seats
		PartySizes = { [1] = 1, [2] = 4, [3] = 2, [4] = 3, [5] = 1, [6] = 1 }, -- weights: couples and fours most, as a
		-- KBBQ evening; singles and big tables now and then
		-- itineraries, weighted: venues joined by ">" in order (the brand's Fire, Shadow, Darkness evening); most
		-- parties come for the BBQ, some go on, a few come for UMBRA or ECLIPSE alone (each venue can be visited alone)
		Itineraries = {
			Hwa = 6,
			["Hwa>Umbra"] = 2,
			["Hwa>Eclipse"] = 2,
			["Hwa>Umbra>Eclipse"] = 1,
			Umbra = 1,
			Eclipse = 1,
		},
		-- per venue: host greets on arrival, servers take orders and bills, seconds at the seats, the club's dance
		Venues = {
			-- a meal of 6 to 12 minutes: long enough to read as dining, short enough to keep turning
			Hwa = { host = true, order = true, stay = { 360, 720 }, arrive = Kit.Lifts.MAIN },
			-- a drink or two
			Umbra = { host = false, order = true, stay = { 240, 480 }, arrive = Kit.Lifts.LOWER },
			-- dancing and sitting with the crowd
			Eclipse = { host = false, order = false, stay = { 180, 420 }, club = true, arrive = Kit.Lifts.LOWER },
		},
		-- (arrive: the floor whose lift a party starting at the venue comes up by: HWA's guests at the main floor's host
		-- desk, UMBRA's and ECLIPSE's on the lower floor; a key of Kit.Lifts.Floors)
		-- a seated guest's animations, weighted per venue and state (the 6a animation names); Default where a
		-- state has none
		Activities = {
			Hwa = {
				Stay = { Eat = 4, Grill = 3, Chat = 3, Drink = 2, Laugh = 1, Toast = 1 },
				Default = { Chat = 3, Drink = 1, Laugh = 1 },
			},
			Umbra = { Default = { Drink = 3, Chat = 3, Laugh = 1, Toast = 1 } },
		},
		ActivityGap = { 4, 10 }, -- seconds between a guest's animation picks: lively without twitching
		-- waits stand in for a server that does not come, so no party is ever stranded
		GreetWait = 6, -- seconds at the host desk at most
		OrderWait = 40, -- seconds for a server to take the order
		FoodWait = 300, -- seconds in Wait at most, standing in for a kitchen that never delivers: longer than the
		-- slowest normal order (Food.Kitchen: a stew's cook, the pass, the lamps, a lift ride,
		-- the walks, a queue at the cap), so only a broken kitchen trips it
		PayWait = 40, -- seconds for the bill
		SeekTries = 3, -- failed walks to seats before the party moves on
		-- the staff (Staff): seconds a server spends at a table per job, and the host per greeting
		ActTime = { Order = 8, Carry = 4, Bill = 5, Visit = 6, Lift = 5 }, -- an order on the tablet takes longest; a tray
		-- is set down quickly; a player's visit (the user's round 3, a look only) about an
		-- order's; the pass slides a tray into the service lift's car and closes it. A
		-- ticket's Cook and Plate take its classes' times (Food.Kitchen.Classes), not these
		-- which role may take which job (Service.takeAs; a Kit.Npc.Staff role): the servers wait tables and carry
		-- trays, the cooks cook, the pass plates, and the pass or a runner (a server flagged runner in the roster, who
		-- also covers Food.Kitchen.Zone) loads the service lift, so the pass does not hold up the plating with every
		-- lower-floor tray. A bartender whose roster entry covers a bar's lane (Food.Kitchen.Bar) makes that bar's drinks
		-- at its post (Plate) and carries them to the seat (Carry); one with no zones keeps its post's work loop. A
		-- bartender also brings a CHECK (Bill) and tidies (below: CollectEmpties, WipeSpill, ClearOpenTable) where its
		-- roster zones cover the place, as the park's tea attendant does at the jeongja; the house's bartenders cover only
		-- their lanes, where no such job is posted. A clocked-in player (6c) takes a job by the role they work
		JobRoles = {
			Order = { Server = true },
			Bill = { Server = true, Bartender = true },
			Visit = { Server = true },
			Carry = { Server = true, Bartender = true },
			Cook = { Cook = true },
			Plate = { Pass = true, Bartender = true },
			Lift = { Pass = true, Server = true },
		},
		-- job priorities (Service: the higher is taken first, then the oldest): an NPC party's jobs and tickets; a player's
		-- tickets, always ahead of the NPCs' (decisions 13 and 45); a player's check (FoodBus.bill) above every other job
		-- (the director, brief 22: a guest's bill beats clearing and carrying). A worker with nothing in hand, walking to a
		-- job (to a pickup, waiting at one, or to a table) or back to its post, turns for a waiting job above Player's and
		-- above its own (the bill), dropping its job back open (Staff.update); a player's ticket turns nobody, so the NPCs'
		-- trays keep moving at a full house
		Priority = { Party = 0, Player = 1, Bill = 2 }, -- Party stays 0: Service.post's default for a job with none given
		GreetTime = 3, -- the host's bow and line, one arrival at a time
		-- the seat reserve (the user's round 1: players always get seats) and the thinning (round 3)
		Cap = 47, -- NPC customers at most (brief 14 §5 item 8)
		ThinPerPlayer = 1, -- customers fewer per player (the user's round 3): the crowd stays about as busy
		ThinFloor = 16, -- the thinning stops here (the user's round 3; brief 14 §5 item 8)
		SeatsPerPlayer = 6, -- seats each player takes off the NPC ceiling: one table's worth
		-- the crowd level (phase 5q, brief 18 §1 item 3): ReplicatedStorage.<folder>.<name> (a Configuration) carries the
		-- string attribute `attribute`, one of CrowdScale's keys, written by the server only (the staff's Crowd verb and
		-- event mode, b3's); missing or unknown, it reads as `default`. Cap and ThinFloor are scaled by the level's
		-- factor (rounded); the seat reserve (SeatsPerPlayer) and the thinning per player are not, so players keep their
		-- seats at every level. A lower level only slows arrivals until the house has thinned to it; nobody is sent home
		Crowd = { folder = "DalbitNpcs", name = "Crowd", attribute = "Level", default = "Normal" },
		CrowdScale = {
			Low = 0.5, -- a quiet evening: half the house
			Normal = 1, -- Cap as tuned
			Busy = 1.4, -- packed; with many players the seat reserve still bites first
		},
		FreeTablesFloor = 2, -- tables every zone keeps free for players (all of a smaller zone's)
		SeatSlack = 2, -- spare seats still counted a fit, so parties spread rather than pack two-tops
		-- arrivals
		ArrivalGap = { 15, 35 }, -- seconds between parties: the house refills about as fast as parties finish
		RetryGap = 5, -- seconds before a party that could not be seated is tried again
		-- seat groups (SeatGroups, docs/detail-notes/6a/seat-groups.md): the zones whose seats take customers, each
		-- with its venue; a zone left out takes none (Main.Lounge is the waiting lounge, Main.Hall has standing tables
		-- only, Portal.Garden's loungers and benches are the garden's)
		Zones = {
			["Main.Dining"] = "Hwa",
			["EastWing.Dining"] = "Hwa",
			["Portal.Terrace"] = "Hwa",
			["Lower.Bar"] = "Hwa",
			["Lower.Communal"] = "Hwa",
			["Lower.BarLounge"] = "Hwa",
			["Lower.Rooms"] = "Hwa",
			["Lower.HwaOpen"] = "Hwa",
			["Lower.Umbra"] = "Umbra",
			["Lower.Eclipse"] = "Eclipse",
		},
		-- tables built outside any zone (the vertical slice's), each counted in its neighbours' zone: the children of
		-- folder (a path under the Building) whose names match name
		Strays = {
			{ folder = "Main.Furniture", name = "^GrillTable_", zone = "Main.Dining" },
			{ folder = "Portal", name = "^TerraceGrill_", zone = "Portal.Terrace" },
		},
		-- holders (by name) in a seat zone whose seats take no customers: the terrace drinks cart's stools are the players'
		-- (and its bartender's guests'), not an NPC party's table (SeatGroups.unseated)
		Unseated = { "^" .. Kit.Cart.Model .. "$" },
		BarRun = 2, -- stools per bar group: couples at a bar; a run's odd stool is a single's
		CommunalRun = 2, -- stool pairs (one each side, facing) per communal counter group: two facing two
		PlayerNear = 6, -- studs (flat) from a table's centre where a standing player holds it: about a six-seat
		-- grill table's corner chair, so a player stepping up to sit counts, the next table not
		SeatFloorProbe = Plan.Z_MAIN - Plan.Z_LOWER, -- how far under a seat its floor is looked for: a storey, more
		-- than any seat stands above its floor
		FloorBand = Plan.Z_MAIN - Plan.Z_LOWER, -- how far a body's height may lie from a floor's and still count as on it
		-- (Life: a party's floor, and a guest fallen out of the house): a storey
		-- the house life (ServerScriptService.DalbitNpcs.Life)
		ControlTick = 1, -- seconds between the house's controller passes (arrivals, seating, service, the host,
		-- walla): the machines' timers run in seconds, as the offline evening's 1 s step
		RegroupWait = 4, -- seconds a party waits after its first guest gets there before it moves on without the
		-- stragglers (they follow); a party leaving by lift waits for everyone
		SpawnGap = 0.2, -- seconds between starting characters at server start: the house's builds (its guests
		-- and staff) are spread out rather than asked of the engine at once
		-- a body whose build fails (a look's asset not loaded yet in the burst of builds at server start) is built again
		-- Tries more times, Gap seconds apart, then plain (BuildRetry)
		BuildRetry = { Tries = 2, Gap = 1 },
		AgentRadiusUmbra = 1.5, -- the path agent into and out of UMBRA's seat groups: its aisles are 3 wide (U10)
		StatsFolder = "DalbitNpcStats", -- ServerStorage folder whose attributes carry the walking counts (NpcWalk.stats)
		StatsTick = 5, -- seconds between writes of those counts
		NarrowVenues = { Umbra = true }, -- the venues whose walks use AgentRadiusUmbra
		-- the swing doors (by their Build names) a walk into or out of a venue holds open through their HoldOpen
		-- attribute, as the pathfinding gate does: DoorSwing closes them at run start and opens them only for a player's
		-- prompt (ECLIPSE's flush door, UMBRA's two bookcases)
		Doors = { FlushDoorLeaf = "Eclipse", Bookcase_Hwa = "Umbra", Bookcase_Eclipse = "Umbra" },
		DoorSettle = 1, -- seconds more, after a held door's swing, before the walk through it: the margin the
		-- pathfinding gate gives the navmesh to take the opened doorway (docs/TOOLING.md)
		Tag = "DalbitNpc", -- the CollectionService tag on every house NPC (agreed with b3 for 5d's NPC footsteps)
		BusyAttribute = "NpcBusy", -- true on a house NPC while it works in place (a server acting at a table, a cook at
		-- the line, a posted worker): the walkers' manners treat it as a standing obstacle
		CarryAttribute = "NpcCarry", -- true on a server or runner while a tray is in hand: the others give it way
		-- the 6a animations (studio/anim/README.md, uploaded by the user, group-owned); an id of 0 is skipped. The club's
		-- (ECLIPSE's dances and Hina's DJ loops) join them below from Kit.ClubLife.Anim, one source.
		Anim = {
			-- seated guests, upper body
			Eat = 102599872092043,
			Drink = 84572686752531,
			Chat = 135208064383078,
			Laugh = 137374154072698,
			Toast = 112401969942810,
			Grill = 101965491750016,
			-- standing staff, upper body
			Bow = 78349681920174,
			Cook = 101438519356118,
			Pour = 82387367341404,
			CarryTray = 117850508179177,
			Tablet = 79683645655407,
			-- the food loop's one-shots (studio/anim/out/Food, Priority Action)
			TongsPlace = 102197392917403,
			TongsFlip = 72955565669869,
			ScissorsCut = 101399880492447,
			SsamWrap = 106194180692760,
			ChopsticksPick = 82079465025653,
			TraySetDown = 73105878603197,
			PlateClear = 113797816580422,
			GrateSwap = 140708644501200,
			CheckPresent = 133421120452527,
			PourTwoHanded = 124778643591311,
			LiftLoad = 76729743175625,
			LiftUnload = 90056434213127,
			BurnLaugh = 97728678585902,
			FanSmoke = 80964402853649,
			FirstBiteNod = 116969496419219,
			-- the 6b3 Dining set (studio/anim/out/Dining, Priority Action; TipsySway's uploaded asset is named
			-- "CannotWalk" for Roblox's naming rules). The tipsy looks key only the UpperTorso and Head (HiccupHop, ChaserRelief once; TipsySway loops);
			-- WobblyWalk is a whole-body walk loop at the default walk's stride (Kit.ClubLife.WalkStride at rate 1);
			-- ToastRaise and Swig key the waist, neck and right arm (the L ones the left arm, for LEFT-HANDED) and play
			-- with the hand's IK paused; FeedTablemate and SpoonStew are NPC diners' (both arms). All but TipsySway and
			-- WobblyWalk are once-offs (Once)
			HiccupHop = 103692844181269,
			ChaserRelief = 87552319929275,
			TipsySway = 128200430794859,
			WobblyWalk = 86981688120780,
			ToastRaise = 85855322625689,
			ToastRaiseL = 76691295909864,
			Swig = 82720210183985,
			SwigL = 99823929163811,
			FeedTablemate = 127220326653335,
			SpoonStew = 76536132034789,
			-- the tools set (studio/anim/out/tools): the held food or drink's relaxed chest hold (brief 37 answer 94), the
			-- Left one for LEFT-HANDED; both loop while a tool is out (Kit.Food.Tools.Anims)
			HoldFoodChest = 107351782225926,
			HoldFoodChestLeft = 89440505933468,
			-- the brief 74 eating set (studio/anim/out/eating, Priority Action; docs/detail-notes/74/eating-depth-design.md
			-- section 3): seated diners' upper-body once-offs (listed in Once), except the loops PourAssist and PourAssistL
			-- (the free hand's hold on a pour)
			CrispBite = 120335163741048,
			ChewNod = 89512981741800,
			SpoonSlurp = 131058596598461,
			SipExhale = 105846004458352,
			WinceShake = 86714139294221,
			SlowSigh = 80262218712434,
			SlowPat = 108183027369124,
			SlowPatL = 119587389018792,
			PourAssist = 112134328253846,
			PourAssistL = 101793061570003,
			TurnAsideSip = 92925427486508,
			SkepticTilt = 86579207660449,
		},
		-- the once-off animations (studio/anim/README.md): played once per pick, from and back to the rest pose; the others
		-- loop until the next pick
		Once = {
			Drink = true,
			Laugh = true,
			Toast = true,
			Bow = true,
			TongsPlace = true,
			TongsFlip = true,
			ScissorsCut = true,
			SsamWrap = true,
			ChopsticksPick = true,
			TraySetDown = true,
			PlateClear = true,
			GrateSwap = true,
			CheckPresent = true,
			PourTwoHanded = true,
			LiftLoad = true,
			LiftUnload = true,
			BurnLaugh = true,
			FanSmoke = true,
			FirstBiteNod = true,
			HiccupHop = true,
			ChaserRelief = true,
			ToastRaise = true,
			ToastRaiseL = true,
			Swig = true,
			SwigL = true,
			FeedTablemate = true,
			SpoonStew = true,
			CrispBite = true,
			ChewNod = true,
			SpoonSlurp = true,
			SipExhale = true,
			WinceShake = true,
			SlowSigh = true,
			SlowPat = true,
			SlowPatL = true,
			TurnAsideSip = true,
			SkepticTilt = true,
		},
		-- a group standing together (a party at the host desk, the club's regroup at its door): spaced as at the lifts
		PartyGap = Kit.Lifts.SpotGap,
		PartyRow = Kit.Lifts.SpotRow,
		-- calling a lift (Lifts.arrive, Lifts.depart): the party's patience, so no lift strands it
		LiftWait = 30, -- seconds a party waits on one call before giving up on it
		LiftTries = 3, -- calls a leaving party makes before it is taken out of the house where it stands
		-- the street floor parties ride up from and down to (Lifts.arrive's from, Lifts.depart's to), set below from
		-- Kit.Lifts.STREET: none where the lifts have no street floor, and the car is then summoned at the party's floor
		-- the host (the user's round 1: greet only; round 3: players too)
		GreetGap = 5, -- studs south of the core's face where an arriving party's first row stops for its
		-- bow, clear of the core door and the host desk
		GreetReach = 24, -- a player is still greeted within this of the host: the hall in front of the desk
		-- where staff stand, in studs out from an edge to the root
		CounterGap = 0.3 + 0.5 * Kit.House.NpcScale, -- at a work top or desk: the animations' stand
		-- (studio/anim/build_anims.py: COUNTER_STAND_GAP 0.3 from the torso's front, which is
		-- half a rig stud ahead of the root, at NpcScale); tuned in Play
		AisleGap = Plan.CLEAR_AISLE / 2, -- at a pickup or a server's station: half an aisle out, where the plan's
		-- walkability targets stand
		ServeGap = 2.5, -- where a server stands at a table: this far past the back of a seat's chair (the
		-- furthest of its furniture behind the seat, ServeSpot.backOf), into the aisle
		-- the service areas: Main.Dining split at the core's north face into the south and core-side tables and the north
		-- ones (the user's round 2 roster); every other zone is its own area
		Areas = { ["Main.Dining"] = { y = Plan.CORE[4], south = "DiningSouth", north = "DiningNorth" } },
		-- the staff (the user's round 2 roster and brief 14 §5 item 8's: two more main-floor servers, a third lower
		-- server, a second bartender at the glass bar and at ECLIPSE's service bar). name; role: Host, Server or a post's
		-- worker; post: a key of the Life script's posts (from Plan), staff sharing one spread along it in this order;
		-- zones (servers): the service areas covered, and for a bartender its bar's lane (Food.Kitchen.Bar); pickup (servers
		-- and lane bartenders): where a tray is fetched (Pass: the kitchen pass's dining side; ServiceLift: in front of the
		-- lower service lift door; Cart: the terrace cart's, where Plan has it); work (posted staff): a key of Work; look: the
		-- uniform, a key of HouseLooks.STAFF, its looks worn in roster order and again by the staff furthest from their
		-- wearers (HouseRules.staffLooks); runner (servers): also loads the service lift (JobRoles)
		-- (the user's round 2: HWA front of house in black with a long charcoal apron, the host in a black suit, the
		-- kitchen in white chef coats, UMBRA's bartender in a black waistcoat over a white shirt, ECLIPSE's staff in black,
		-- security in a black suit; the hall DJ's is its own)
		Staff = {
			{ name = "Host", role = "Host", post = "HostDesk", look = "HwaHost" },
			{
				name = "ServerSouth",
				role = "Server",
				post = "Station",
				zones = { "DiningSouth" },
				pickup = "Pass",
				look = "HwaFront",
			},
			{
				name = "ServerNorth",
				role = "Server",
				post = "Station",
				zones = { "DiningNorth" },
				pickup = "Pass",
				look = "HwaFront",
			},
			{
				name = "ServerTerrace",
				role = "Server",
				post = "Station",
				zones = { "Portal.Terrace", "EastWing.Dining" },
				pickup = "Pass",
				look = "HwaFront",
			},
			-- the floater also brings the check at the drinks cart's places (Kit.Cart.Place: its stools, the wind portal's
			-- loungers and the hall lounge's sofas, seats in no seat group, so their area is their place: Life's
			-- Food.orderAt); the cart's bartender carries their drinks
			{
				name = "ServerFloater",
				role = "Server",
				post = "Station",
				zones = { "DiningSouth", "DiningNorth", "Portal.Terrace", "EastWing.Dining", Kit.Cart.Place },
				pickup = "Pass",
				runner = true,
				look = "HwaFront",
			},
			-- the lower servers also serve UMBRA's tables, through its bookcase doors; its bartender keeps the bar
			{
				name = "ServerLowerA",
				role = "Server",
				post = "ServiceLift",
				zones = {
					"Lower.Bar",
					"Lower.Communal",
					"Lower.BarLounge",
					"Lower.Rooms",
					"Lower.HwaOpen",
					"Lower.Umbra",
				},
				pickup = "ServiceLift",
				look = "HwaFront",
			},
			{
				name = "ServerLowerB",
				role = "Server",
				post = "ServiceLift",
				zones = {
					"Lower.Bar",
					"Lower.Communal",
					"Lower.BarLounge",
					"Lower.Rooms",
					"Lower.HwaOpen",
					"Lower.Umbra",
				},
				pickup = "ServiceLift",
				look = "HwaFront",
			},
			{ name = "CookA", role = "Cook", post = "KitchenLine", work = "Cook", look = "Kitchen" },
			{ name = "CookB", role = "Cook", post = "KitchenLine", work = "Cook", look = "Kitchen" },
			{ name = "PassCook", role = "Pass", post = "Pass", work = "Pass", look = "Kitchen" },
			-- the lower bars' bartenders (6a) make and carry their bar's lane (decision 24; zones set after Kit.Food below,
			-- from Kit.Bars.Places) from their pickup at the counter's end (Life's PICKUPS)
			{
				name = "GlassBartender",
				role = "Bartender",
				post = "GlassBar",
				pickup = "GlassBar",
				work = "Bar",
				look = "HwaFront",
			},
			-- HWA front of house's second staff, after the first seven so those keep their looks: a server each for the
			-- main dining room and the east wing (the main floor's most seats), a third lower server and a second glass
			-- bartender, each wearing a look from the other floor (HouseRules.staffLooks)
			{
				name = "ServerDining",
				role = "Server",
				post = "Station",
				zones = { "DiningSouth", "DiningNorth" },
				pickup = "Pass",
				runner = true,
				look = "HwaFront",
			},
			{
				name = "ServerEastWing",
				role = "Server",
				post = "Station",
				zones = { "EastWing.Dining" },
				pickup = "Pass",
				look = "HwaFront",
			},
			{
				name = "ServerLowerC",
				role = "Server",
				post = "ServiceLift",
				zones = {
					"Lower.Bar",
					"Lower.Communal",
					"Lower.BarLounge",
					"Lower.Rooms",
					"Lower.HwaOpen",
					"Lower.Umbra",
				},
				pickup = "ServiceLift",
				look = "HwaFront",
			},
			{
				name = "GlassBartenderB",
				role = "Bartender",
				post = "GlassBar",
				pickup = "GlassBar",
				work = "Bar",
				look = "HwaFront",
			},
			{
				name = "UmbraBartender",
				role = "Bartender",
				post = "UmbraBar",
				pickup = "UmbraBar",
				work = "Bar",
				look = "UmbraBar",
			},
			{
				name = "ClubBartender",
				role = "Bartender",
				post = "ServiceBar",
				pickup = "ServiceBar",
				work = "Bar",
				look = "EclipseStaff",
			},
			{ name = "HallDj", role = "Dj", post = "HallDj", work = "Dj", look = "HallDj" },
			{ name = "CoatCheck", role = "CoatCheck", post = "CoatCheck", work = "Watch", look = "EclipseStaff" },
			{ name = "Security", role = "Security", post = "Podium", work = "Watch", look = "EclipseSecurity" },
			{ name = "VipHost", role = "VipHost", post = "VipStand", work = "Watch", look = "EclipseStaff" },
			-- ECLIPSE's second bartender, after its first three staff so those keep their looks; it wears the look of one
			-- who stands at another post (HouseRules.staffLooks)
			{
				name = "ClubBartenderB",
				role = "Bartender",
				post = "ServiceBar",
				pickup = "ServiceBar",
				work = "Bar",
				look = "EclipseStaff",
			},
			-- the fourth lower-floor server (the user, brief 22 item 12), last so every earlier look is kept; it wears the
			-- HwaFront look that staff furthest from the service lift wear (HouseRules.staffLooks). It alone covers ECLIPSE's
			-- tables (Lower.Eclipse: a player's check there, a player's kitchen plates, a seated player's visit; ECLIPSE's
			-- drinks are its bartenders' lane, and its NPCs order nothing)
			{
				name = "ServerLowerD",
				role = "Server",
				post = "ServiceLift",
				zones = {
					"Lower.Bar",
					"Lower.Communal",
					"Lower.BarLounge",
					"Lower.Rooms",
					"Lower.HwaOpen",
					"Lower.Umbra",
					"Lower.Eclipse",
				},
				pickup = "ServiceLift",
				look = "HwaFront",
			},
			-- the terrace drinks cart's bartender (phase 6b2, decision 68), behind the cart: HWA front of house's black with
			-- a short charcoal apron, a white towel over one shoulder and a headband. It makes and carries its bar's lane's
			-- tickets (zones: the cart's bar lane, set after Kit.Food below) from the cart's pickup
			{
				name = "CartBartender",
				role = "Bartender",
				post = "Cart",
				pickup = "Cart",
				work = "Cart",
				look = "CartBar",
			},
			-- the park's tea attendant (brief 67, the user's answer 1), last so every earlier look is kept: at its post on the
			-- park's staff site (post and pickup ParkSite: LifePlaces takes both from the park's page), it makes the
			-- jeongja's orders and carries them over the stepping stones, and brings the CHECK and tidies there (zones: the
			-- jeongja's bar lane and its place, set after Kit.Food below). It wears the cart bartender's look and pours as
			-- the bars' bartenders do (Work.Bar)
			{
				name = "TeaAttendant",
				role = "Bartender",
				post = PARK_SITE,
				pickup = PARK_SITE,
				work = "Bar",
				look = "CartBar",
			},
			-- the sky car bay's host and bartender (brief 68 (b)), after the tea attendant so every earlier look is kept:
			-- each stands at the bay's post Attachment of its role (post and pickup SKY_CAR_POST: LifeSkyCar finds the posts
			-- by Kit.SkyCar.Names.PostTag, Bay and Role; with none, neither is posted). The host greets the car's parties at
			-- desk Kit.Party.Desks.SkyCar and leads its players; the bartender makes and carries the bay bar's lane (zones
			-- set after Kit.Food below, for bay = Kit.SkyCar.Bar.Bay alone). Another bay's posts take these entries' uniforms
			{ name = "SkyCarHost", role = "Host", post = SKY_CAR_POST, bay = SKY_CAR_BAR.Bay, look = "HwaHost" },
			{
				name = "SkyCarBartender",
				role = "Bartender",
				post = SKY_CAR_POST,
				pickup = SKY_CAR_POST,
				bay = SKY_CAR_BAR.Bay,
				work = "Bar",
				look = "HwaFront",
			},
		},
		-- the staff site of SKY GATE's park (LifePlaces' site): a key that is no Kit.Lifts floor, read where a floor's key
		-- is (LifeGeo.floorAt inside its box, FoodBus.setRoute), and the tea attendant's post and pickup key
		ParkSite = PARK_SITE,
		-- posted staff's work: weighted animations (a name with no id, such as Idle, is standing still) and seconds between
		-- picks; rotate: never the same twice running; whole: played whole-body as the action (Hina's DJ loops, as ClubLife)
		Work = {
			Cook = { anims = { Cook = 1 }, gap = { 20, 40 } }, -- the line cooks work all evening
			Bar = { anims = { Pour = 1 }, gap = { 20, 40 } }, -- the bartenders mix all evening
			Pass = { anims = { CarryTray = 1, Idle = 1 }, gap = { 6, 15 } }, -- plates up, then waits on the next
			Watch = { anims = { Idle = 3, Tablet = 1 }, gap = { 6, 15 } }, -- the door staff stand, with a tablet now and then
			Dj = {
				anims = { DjDecks = 1, DjHeadphone = 1, DjHandsUp = 1 },
				gap = Kit.ClubLife.DjLoopTime,
				rotate = true,
				whole = true,
			},
			-- the cart's bartender (decision 44's set): pours most, ladles the broth and wipes the counter, never the same
			-- twice running, a little brisker than the bars; its errand (Errands.CartDrinks) is off
			Cart = {
				anims = { CartPour = 2, CartLadle = 1, CartWipe = 1 },
				gap = { 10, 20 },
				rotate = true,
				errand = "CartDrinks",
			},
		},
		-- the club's customers (ECLIPSE, with ClubLife's dancers): a stay of Venues.Eclipse dances and sits by turns
		ClubDanceTime = { 60, 150 }, -- seconds a guest dances before it may sit: a stay holds one to three stints
		ClubSitTime = { 30, 90 }, -- seconds a guest sits
		ClubSitChance = 0.4, -- the chance a guest sits between dances: now and then
		-- walla (5d's beds, agreed with b3): each walla zone's Sound_<zone> model gets WallaAttribute, 0 to 1, from its seat
		-- zones' seated count (customers and players)
		Walla = {
			Dining = { "Main.Dining", "EastWing.Dining" }, -- the main floor's dining with the east wing
			Hwa = { "Lower.Bar", "Lower.Communal", "Lower.BarLounge", "Lower.Rooms", "Lower.HwaOpen" }, -- lower HWA
			Umbra = { "Lower.Umbra" },
		},
		WallaFull = 0.5, -- the share of a zone's seats taken at which its walla is full: a busy room, not packed
		WallaModel = "Sound.Sound_%s", -- a walla zone's model under the Building (Build's Systems.Sound names)
		WallaAttribute = "WallaLevel", -- the attribute 5d's walla reads
		-- the Part garments (studio/npc/Garments.luau: the uniforms' apron, chef coat front and waistcoat, the user's round
		-- 4, Q14; the club looks' harness and the experienced clubbers' chain, 5q; the dark techno looks' light lines,
		-- brief 58), dressed by HouseLooks.build and ClubLooks.build: the cloth's material, then each piece's colour as a
		-- Palette entry (a cloth piece takes the entry's colour in Cloth; a button, a harness strap and its ring, the chain's
		-- links and pendant, and a light line the entry's material and colour). Their sizes are Garments' fractions of the
		-- rig's own parts.
		Garments = {
			Cloth = M.Fabric, -- cloth reads as cloth, whatever finish the colour's Palette entry has
			Apron = Kit.Palette.Charcoal, -- HWA front of house's long apron (round 2): charcoal over the black uniform
			ChefWhite = Kit.Palette.Ceramic, -- the kitchen's chef coat front and apron: the Palette's white
			ChefButton = Kit.Palette.Hood, -- the chef coat's buttons: matte black on the white
			Waistcoat = Kit.Palette.Black, -- UMBRA's bartender's black waistcoat (round 2)
			WaistcoatButton = Kit.Palette.Gold, -- its buttons: UMBRA's gold detailing
			Harness = Kit.Palette.Hood, -- the club looks' harness straps: matte black
			HarnessRing = Kit.Palette.Stainless, -- the harness's chest ring: brushed steel
			-- the harness's fit, as fractions of UpperTorso (Garments.harness): heights from its bottom, widths of its width,
			-- depths of its depth
			HarnessFit = {
				Strap = 0.06, -- every strap's width
				Standoff = 0.03, -- each piece off the body it lies on: tight to the top under it
				Band = 0.3, -- the band's centre, under the chest
				BandWidth = 0.86, -- the band round the waist: narrower than the shoulders' box
				BandDepth = 0.86, -- and shallower than the chest's
				StrapX = 0.3, -- the shoulder straps each side of the centre: on the trapezius, out from the neck
				Shoulder = 0.86, -- where the straps cross the shoulder's top, below the part's top (the neck's base)
				Chest = 0.66, -- the chest strap's centre
				Ring = 0.12, -- the ring's width
			},
			Chain = Kit.Palette.Stainless, -- the experienced clubbers' neck chain and its pendant: brushed steel
			-- the cart bartender's pieces (phase 6b2, decision 68): the short apron (the long apron's charcoal, cut at
			-- ShortApronFit.Length of the waist-to-knee drop: mid-thigh), the towel over the left shoulder and the headband,
			-- both the Palette's white
			Towel = Kit.Palette.Ceramic,
			Headband = Kit.Palette.Ceramic,
			ShortApronFit = { Length = 0.5 },
			-- the towel on UpperTorso: widths of its width, lengths of its height
			TowelFit = {
				X = 0.28, -- its centre left of the middle: on the shoulder's top, off the neck
				Width = 0.24, -- a folded hand towel's width
				Front = 0.5, -- hanging down the chest
				Back = 0.4, -- and a little shorter down the back
				Thick = 2, -- in cloth thicknesses: a folded towel, thicker than a garment
			},
			-- the headband round Head: its centre height off Head's centre, of its height; its band's height of Head's
			-- height; its ring's radius past Head's half-width, of that half-width; the ring's sides
			HeadbandFit = {
				Y = 0.18, -- across the forehead, over the brows
				Height = 0.14,
				Radius = 1.04, -- just round the head's widest point
				Sides = 10, -- a ring of flat segments: reads round at a glance
			},
			-- the chain's fit (Garments.chain), as fractions of UpperTorso: heights from its bottom, widths of its width,
			-- depths of its depth
			ChainFit = {
				Link = 0.035, -- a link's width: a fine chain, subtle at a distance
				Thick = 0.5, -- a link's thickness, of its own width
				Standoff = 0.04, -- off the top under it, a little further than the harness, so it clears a knit too
				NeckX = 0.2, -- the collar points each side of the centre: round the neck's base
				Collar = 0.95, -- where the chain crosses the shoulders' top, just under the part's top
				Point = 0.62, -- the V's point on the sternum, where the pendant hangs
				Links = 3, -- links each side of the V, alternately flat and on edge
				Pendant = 0.07, -- the pendant disc's width
			},
			-- the celebrity visits' garments (phase 6b2, decisions 48, 49, 56, 63, 71; CelebLookData's looks): each kind's
			-- colours as Palette entries, then its fit as fractions of the rig part it hangs from (widths of its width (X),
			-- heights of its height (Y), depths of its depth (Z); angles in radians). The lightstick's glow is set below
			-- Kit.Celeb, from its signal red
			Earpiece = Kit.Palette.Hood, -- the bodyguards' earpiece bud: matte black
			EarpieceCoil = Kit.Palette.Glass, -- its coiled tube to the collar: clear
			-- on Head (the bud) and from it to UpperTorso's collar (the tube)
			EarpieceFit = {
				Bud = 0.16, -- the bud's size, of Head's width: a small ball in the ear
				EarY = -0.05, -- the ear's height off Head's centre, of its height: a little below the middle
				Coil = 0.035, -- the tube's thickness, of Head's width
				Segments = 5, -- the tube's segments, alternately off the straight run so it reads as a coil
				Wiggle = 0.04, -- each segment's end off the straight run, of Head's width
				CollarX = 0.32, -- where the tube meets the collar, right of the centre, of UpperTorso's width
				CollarZ = 0.2, -- behind the centre, of UpperTorso's depth: down the back of the neck
			},
			Hood = Kit.Palette.Hood, -- the gamer's hood and pocket: matte black (the look's knit is black)
			HoodString = Kit.Palette.Ceramic, -- the drawstrings: white, so they read on the black
			HoodAglet = Kit.Palette.Stainless, -- the strings' metal tips
			-- the folded hood behind the neck and the kangaroo pocket, on UpperTorso
			HoodFit = {
				Width = 0.66, -- the folded hood across the shoulders
				Drop = 0.42, -- down the back from the collar
				Bulk = 0.26, -- how far its fold stands off the back
				Lean = math.rad(14), -- its top leans out from the back, as a hood's fold falls
				Rim = 0.1, -- the rim round the neck: its thickness, of the width
				RimX = 0.26, -- the rim's sides each side of the centre: round the neck's base
				Standoff = 0.08, -- every piece off the knit under it, of the depth
				String = 0.03, -- the drawstrings' thickness, of the width
				StringX = 0.1, -- each side of the centre
				StringDrop = 0.32, -- down the chest from the collar
				Aglet = 1.6, -- a tip's thickness, of the string's; its length twice that
				PocketWidth = 0.66, -- the pocket's width
				PocketTop = 0.34, -- its top's height from UpperTorso's bottom: over the belly
				PocketLip = 0.14, -- each slanted opening's width at the pocket's sides
			},
			Headphones = Kit.Palette.Hood, -- the over-ear gaming headphones: matte black band and cups
			HeadphoneCushion = Kit.Palette.CharcoalWool, -- the ear cushions: dark fabric
			HeadphoneRing = Kit.Palette.Stainless, -- the cups' outer rings: brushed steel
			-- round the neck on UpperTorso: the band behind the neck, the cups resting on the collarbones, facing out
			HeadphonesFit = {
				Band = 0.07, -- the band's width and thickness, of the width
				Collar = 0.96, -- the band's height from the bottom: on the shoulders' top
				NeckX = 0.25, -- the band's sides each side of the centre: round the neck
				Standoff = 0.05, -- off the knit, of the depth
				Cup = 0.26, -- a cup's diameter, of the width
				CupDepth = 0.45, -- its depth, of its diameter
				CupX = 0.24, -- each cup's centre each side of the centre
				CupY = 0.84, -- its height from the bottom: on the collarbone
				Cushion = 1.06, -- the cushion's diameter, of the cup's: a soft ring proud of it
				CushionDepth = 0.3, -- of the cup's diameter
				Ring = 0.7, -- the outer ring's diameter, of the cup's
			},
			TeamJacket = Kit.Palette.Hood, -- the racing team jacket: matte black
			TeamStripe = Kit.Palette.Ceramic, -- its shoulder and sleeve stripes: white
			TeamZip = Kit.Palette.Stainless, -- the open zip's teeth
			-- on UpperTorso (the body, the collar, the shoulder stripes) and each arm part (the sleeves and their stripes)
			TeamJacketFit = {
				Opening = 0.3, -- the open front's width, of the width: the white tank shows between the panels, the
				-- collar's front ends beside the chin, not under it
				Standoff = 0.08, -- off the body or the arm, of its depth
				Drop = 0.6, -- the hem below UpperTorso's bottom, of LowerTorso's height: a short jacket
				Collar = 0.05, -- the stand collar's height, of the height: a low band round the neck's base, its top
				-- under the lip line (the chin sits just under UpperTorso's top)
				CollarX = 0.28, -- the collar's sides each side of the centre
				Stripe = 0.16, -- a stripe's width, of the width (on an arm, of the arm's)
				StripeX = 0.38, -- the shoulder stripes each side of the centre, along the shoulder's top
				Zip = 0.025, -- a zip's width
			},
			HexMask = Kit.Palette.Hood, -- HEXA's six-sided mask (56, 63): matte black facets
			HexEdge = Kit.Palette.Kimchi, -- its edge: the Palette's red outside ECLIPSE (LaserRed is ECLIPSE's, and
			-- UNBROKEN's signal red only)
			-- on Head, over the face: six facets from a raised centre to the hexagon's corners, and the edge round them
			HexMaskFit = {
				Radius = 0.5, -- the hexagon's corner radius, of Head's width: the whole face
				Rise = 0.14, -- the centre's rise off the corners' plane, of the width: the facets' slope
				Standoff = 0.05, -- the corners' plane in front of Head's front, of its depth
				Thick = 0.03, -- a facet's thickness, of the width
				Edge = 0.05, -- the edge's width, of the width
				Y = 0.08, -- the centre above Head's centre, of its height: over the eyes
			},
			Tablet = Kit.Palette.Hood, -- the manager's tablet: a matte black case
			TabletScreen = Kit.Palette.EclipseGlass, -- its screen: dark tinted glass
			-- in LeftHand: up along the forearm on the hand's outer side, the screen facing out; sizes of UpperTorso's
			-- width, so it reads the same on any hand
			TabletFit = {
				Width = 0.55, -- across (along the hand's depth)
				Height = 0.75, -- tall (up the forearm)
				Thick = 0.04,
				Bezel = 0.05, -- the screen's inset from the case's edge
				Grip = 0.3, -- how much of its height is below the hand's centre: the bottom edge in the grip
			},
			GarmentBag = Kit.Palette.Hood, -- the stylist's garment bag: matte black
			GarmentHook = Kit.Palette.Stainless, -- its hanger hook and zip
			-- on UpperTorso: hung from the right shoulder down the back, its strap over the shoulder to the chest
			GarmentBagFit = {
				Width = 0.72, -- across the back
				Length = 2.1, -- of the height: from the shoulder to the knee
				Bulk = 0.16, -- its thickness (the clothes in it), of the depth
				Standoff = 0.1, -- off the back, of the depth
				Lean = math.rad(6), -- the hem out from the back, as a bag hangs off the shoulder blades
				X = 0.12, -- right of the centre
				Top = 1.04, -- its top's height from the bottom: just over the shoulder
				Hook = 0.035, -- the hanger hook's thickness, of the width
				HookRise = 0.12, -- its rise over the bag's top, of the height
				Zip = 0.03, -- the zip down the middle, of the width
				Strap = 0.07, -- the shoulder strap's width, of the width
				Fold = 0.45, -- the fold across the bag, of its length from the top
			},
			Camera = Kit.Palette.Hood, -- the photographer's camera body: matte black
			CameraLens = Kit.Palette.Black, -- the lens barrel
			CameraGlass = Kit.Palette.Glass, -- the lens's front element
			CameraFlash = Kit.Palette.Ceramic, -- the flash's diffuser: white
			-- at the chest on UpperTorso, the lens facing out, the flash on top, a strap round the neck
			CameraFit = {
				Width = 0.46, -- the body across
				Height = 0.26, -- of the height
				Depth = 0.32, -- of the depth
				Y = 0.55, -- its centre's height from the bottom: mid-chest
				Standoff = 0.1, -- its back off the chest, of the depth
				Lens = 0.22, -- the lens's diameter, of the width
				LensLength = 0.5, -- of the depth
				LensX = 0.08, -- right of the body's centre, of the width
				FlashWidth = 0.18, -- of the width
				FlashHeight = 0.12, -- of the height
				Strap = 0.05, -- the neck strap's width, of the width
				StrapX = 0.22, -- its ends each side of the centre, of the width
			},
			LightstickHandle = Kit.Palette.Hood, -- the fans' lightstick handle: matte black
			LightstickCap = Kit.Palette.Stainless, -- the collar between the handle and the glow
			-- in RightHand: the handle in the fist, the glowing head beyond it; sizes of the hand's height
			LightstickFit = {
				Handle = 0.45, -- the handle's diameter
				HandleLength = 2.2,
				Head = 1.3, -- the glowing head's diameter
				HeadLength = 1.6,
				Cap = 0.65, -- the collar's diameter
				CapLength = 0.25,
				Tilt = math.rad(65), -- the stick forward of straight down, out of the fist: up when the arm is raised
			},
			-- the dark techno looks' light lines (brief 58 answers 8 and 9: a thin cool-white line carries the 2100 feel):
			-- the user's cool white, Neon (no light object), one line per LightLine kind
			LightLine = Kit.Palette.LedWhite,
			-- each line's placement, welded to Part (an R15 rig part): Points, the corners of its run in order, each
			-- { X, Y, Z } a fraction of the part's half-size from its centre (1 is a face; the rig faces -Z, its right is
			-- +X); a closed line repeats its first corner last. Thick: every line's thickness, of UpperTorso's width, the
			-- same on any part
			LightLineFit = {
				Thick = 0.02, -- a thin line, never a band
				-- across the front edge of a forward cap's brim (Operator Cap), over the brows and out past the face
				Cap = {
					Part = "Head",
					Points = {
						{ -0.8, 0.63, -1.65 },
						{ -0.55, 0.63, -1.76 },
						{ -0.2, 0.63, -1.84 },
						{ 0.2, 0.63, -1.84 },
						{ 0.55, 0.63, -1.76 },
						{ 0.8, 0.63, -1.65 },
					},
				},
				-- down the left of the chest, a jacket's front seam, from under the collar to the waist, off the jacket
				Seam = {
					Part = "UpperTorso",
					Points = {
						{ -0.62, 0.45, -1.23 },
						{ -0.62, 0, -1.28 },
						{ -0.62, -0.45, -1.28 },
						{ -0.62, -0.75, -1.31 },
					},
				},
				-- along the top of the right shoulder, on the upper arm: from the neck's side out over the arm
				Shoulder = {
					Part = "RightUpperArm",
					Points = {
						{ -0.5, 1.19, -0.7 },
						{ -0.15, 1.12, -0.7 },
						{ 0.15, 1.06, -0.7 },
					},
				},
				-- round the left sleeve's end, a cuff: a closed ring off the arm's centre, clear of the sleeve
				Cuff = {
					Part = "LeftLowerArm",
					Points = {
						{ -0.4, -0.58, -1.65 },
						{ 0.02, -0.58, -1.51 },
						{ 0.33, -0.58, -1.12 },
						{ 0.44, -0.58, -0.6 },
						{ 0.33, -0.58, -0.08 },
						{ 0.02, -0.58, 0.31 },
						{ -0.4, -0.58, 0.45 },
						{ -0.82, -0.58, 0.31 },
						{ -1.13, -0.58, -0.07 },
						{ -1.24, -0.58, -0.6 },
						{ -1.13, -0.58, -1.12 },
						{ -0.82, -0.58, -1.51 },
						{ -0.4, -0.58, -1.65 },
					},
				},
				-- for a fitted garment: along the top of the right shoulder, on the torso, from the neck's side out over the
				-- shoulder's edge (Shoulder stays for a boxy jacket)
				ShoulderSlim = {
					Part = "UpperTorso",
					Points = {
						{ 0.72, 0.55, -1.06 },
						{ 1.0, 0.46, -1.02 },
						{ 1.22, 0.34, -0.98 },
					},
				},
				-- for a fitted sleeve: round the left sleeve's end, a closed ring off the arm's centre, closer in than Cuff
				-- (Cuff stays for a loose sleeve)
				CuffSlim = {
					Part = "LeftLowerArm",
					Points = {
						{ -0.35, -0.65, -1.51 },
						{ 0, -0.65, -1.38 },
						{ 0.26, -0.65, -1.01 },
						{ 0.35, -0.65, -0.51 },
						{ 0.26, -0.65, -0.07 },
						{ 0, -0.65, 0.25 },
						{ -0.35, -0.65, 0.37 },
						{ -0.75, -0.65, 0.25 },
						{ -1.04, -0.65, -0.07 },
						{ -1.25, -0.65, -0.51 },
						{ -1.13, -0.65, -1.01 },
						{ -0.8, -0.65, -1.38 },
						{ -0.35, -0.65, -1.51 },
					},
				},
			},
		},
		-- published to every client (ReplicatedStorage.DalbitHouse's attributes)
		Client = {
			HostLine = "어서 오세요\nWelcome to MOONLIGHT", -- the host's greeting (the user's round 3), two lines
		},
	}
	-- the drinks cart's bartender's post (Plan.CART_BAR_POST) stands CART_BAR_STAND off the counter: the work top stand
	assert(
		math.abs(Plan.CART_BAR_STAND - Kit.Npc.CounterGap) < 1e-9,
		"Plan.CART_BAR_STAND: not Kit.Npc.CounterGap (render_plan.py has no Kit: keep the two the same)"
	)

	-- What the staff say in chat bubbles (brief 22 item 45; StaffLines, StaffSpeech, LifeSpeech): one line per service
	-- action, rate-limited per speaker and per floor (the main floor, the lower floor) so a busy floor isn't spam.
	Kit.Npc.Speech = {
		Gap = 6, -- seconds between one staff member's lines: "at most one every few seconds per server"
		Window = 10, -- seconds over which one floor's lines are counted
		Max = 5, -- lines one floor's staff say in one Window at most
		MaxItems = 3, -- items a delivery names at most; a bigger tray gets a plain line
		WarnGap = 30, -- seconds between two of StaffSpeech's warnings for one reason
		FarewellReach = Kit.Npc.GreetReach, -- a leaving party is said goodbye to by staff within the host's greeting reach
		PostReach = 10, -- studs from a posted worker's post within which a guest arriving is greeted (once per visit)
		-- the roster roles (Kit.Npc.Staff's role) greeting guests at their posts, and the StaffLines action each says
		Greeters = {
			CoatCheck = "CoatCheck",
			Security = "Security",
			VipHost = "VipHost",
			Dj = "HallDj",
			Bartender = "BarGreet",
		},
	}

	-- Waiting for a lift (brief 24 item 6, the user: "They should wait spread out in the hallway, rather than all
	-- clustering at the very end of the hall"): HouseRules.lobbySpots lays each lift hall's waiting spots out from its
	-- built geometry (the doors, the signs on their walls, the hall's pieces, its entry), grouped by the door they face.
	Kit.Npc.Waiting = {
		-- each lift door's two waiting spots stand at least this far back from its wall, flanking its opening (the user's
		-- choice, brief 24 item 8; HouseRules.lobbySpots): where a party's first row stands in front of a door
		-- (Lifts.front), so a path can start there; further out on a wall with a bench between its doors, by the bench's
		-- depth plus Clear
		Back = Kit.Lifts.FrontStep,
		-- a waiting body's half-width (StandRoom is a 1.2x body's width, as Kit.Npc.Manners.Body): a spot's body is
		-- kept off a sign's span (a call panel, the directory board), and the riders' lane between a door's two waiters is
		-- its opening less two of these
		Body = Kit.ClubLife.StandRoom / 2,
		-- a spot's centre stays this far from the hall's end walls and from every piece standing in the hall: the path
		-- agent's radius (Kit.House.AgentRadius), so the body is clear
		Clear = Kit.House.AgentRadius,
		-- the attribute on ServerStorage.<Kit.Npc.StatsFolder> that, when true, has Life print each leaving party's waiting
		-- spots (plan x and y, door) and where a halted Board walk stopped: off unless a Play run sets it
		Trace = "WaitTrace",
		-- a visit's bodyguards walking out of an arriving car (GuardExits): this many of the door's front points
		-- (Lifts.front), which clear every lobby piece on 150 and 151 (b4's measure), then rows a FrontStep further out on
		-- the same lines
		ExitLines = 2,
		-- seconds a leaving party stays where it is (at its table) while its floor's lift hall has too few free waiting
		-- spots for it (WaitHold), before it gathers on what is free: a party ahead holds its spots until its lift comes,
		-- LiftWait at most a call
		Hold = Kit.Npc.LiftWait,
	}
	-- The waiting zones the walking manners treat as a crowd (Kit.Npc.Manners' crowd mode): on each side wall of the lift
	-- hall, the strip from the door wall's face out to the spots' row at its deepest (Back, or past the lobby's benches
	-- between the doors: Plan.LOBBY_BENCH_D plus Clear) and their clearance (Clear), the hall's whole length. Plan rects
	-- { x0, y0, x1, y1 }, the same on every floor (the halls stack over one another, Lifts.doors).
	do
		local l, w = Plan.LOBBY, Kit.Npc.Waiting
		local depth = math.max(w.Back, Plan.LOBBY_BENCH_D + w.Clear) + w.Clear
		w.Zones = {
			{ l[1], l[2], l[1] + depth, l[4] },
			{ l[3] - depth, l[2], l[3], l[4] },
		}
	end
	-- ======== brief 24 items 5 and 7: NPC walking manners and party formations (NpcWalk, NpcManners, NpcFormation) ========
	-- Read from cfg.Manners by NpcWalk (Life's and Streets' cfg clone Kit.Npc, so they carry it; a cfg without it walks
	-- plainly). The body and walking values come from Kit.ClubLife, their one source (Kit.Npc's copies are set after this
	-- block). Lateral studs are across a walker's heading.
	Kit.Npc.Manners = {
		-- the attributes on an NPC's model that other walkers read are Kit.Npc.BusyAttribute (a still body, avoided like
		-- furniture) and CarryAttribute (right of way, never slowed: the food loop has ~5 s of slack at full load), which
		-- Life sets
		Body = Kit.ClubLife.StandRoom / 2, -- a standing body's half-width (StandRoom is a 1.2x body's width)
		WallBuffer = 2, -- studs between a walker's side and a wall, furniture or railing (the user: "buffer
		-- against walls"); shrinks to what the way's width leaves, so no route closes
		PassGap = 1, -- studs between two passing walkers' shoulders: they pass close, never touching
		CrowdGap = 0.25, -- studs between bodies in crowd mode: packed, brushing past (the user's club crowd)
		Probe = 6, -- studs a clearance probe looks to each side: half a primary route (12, README section
		-- 4); past it the side is open
		ProbeWidth = 0.2, -- studs across a probe's swept column: thin, so it starts clear of what stands by the
		-- walker
		LookTime = 1, -- seconds of a stroll ahead in which another body is given way to
		Cone = 0.5, -- the share of a body's speed along the heading past which it counts as coming the
		-- other way or going the same way (60 degrees); between, it is crossing
		YieldSlow = 0.5, -- the share of its pace a walker keeps while it yields to a carrier
		Rays = 6, -- casts (and clearance queries) a walker may make in one update: the two side probes,
		-- its waypoint's floor, a steered target's floor, room and way (a member's: its aim's
		-- floor, room and way, and the way to its trail point); past it a check fails safe (the
		-- plain path)
		ZoneRefresh = 10, -- seconds between re-reads of the crowd zones' boxes (a swapped Building moves them)
		TrailStep = 0.5, -- studs a party leader walks between the points of the trail its members follow
		-- crowd mode (the user: "Obvious walking exception for crowded locations like clubbing (ECLIPSE)"): inside these
		-- no keep-right, no wide buffer and no formation; avoidance only keeps bodies apart. Each is a name and how its
		-- box comes from Plan or Kit: box, a function giving the plate box (min, max) on frame (a BuildingFrame.Frame: a
		-- point is tested against it in that frame's plate terms, BuildingFrame.toPlate), as clubPlate on Kit.Building; or
		-- lobby, a lift lobby's path as Kit.Lifts.Floors gives it, whose model's world bounding box it is, found at run time
		-- as Lifts finds it (under Workspace.Dalbit.Building, else under Workspace)
		Crowd = {
			{
				name = "Eclipse",
				frame = Kit.Building,
				box = function()
					return Kit.clubPlate()
				end,
			},
		},
		-- a walking party (NpcFormation; slots across and behind the leader)
		Formation = {
			Cols = 3, -- at most this many abreast (the user: "3: abreast in open space")
			Pair = 2.5, -- studs between the centres of two side by side (the user: "about 2.5")
			RowGap = 3, -- studs between rows (the user: "two pairs ... about 3 studs apart")
			Step = 2.5, -- studs between members of a file: a step behind the last, past a body's width
			Margin = 0.5, -- studs a formation keeps inside the free width each side
			StaggerMin = 1, -- studs of shift under which a file is single file rather than staggered
			Staggered = 5, -- parties this large stagger their full rows (the user: "5 and more: ... staggered")
			Jitter = { 0.3, 0.5 }, -- studs a member strays from its slot (the user: "about 0.3-0.5"), so it is not drilled
			LagMax = 0.4, -- seconds at most a member's moves trail the leader's: a slight, seeded lag
			CatchUp = 8, -- studs off its slot past which a member leaves the formation and walks its own path
			StartWait = 2, -- seconds a member waits for its leader to start before it walks alone
			LeaderPace = 0.9, -- the leader's share of the party's pace, so members behind can close up
			LeaderWait = 0.5, -- the leader's share while a member is more than SlotSlack behind its slot
			SlotSlack = 1.5, -- studs a member may be off its slot along the way before it hurries or slows
			AheadSlow = 0.5, -- the share of the pace a member ahead of its slot walks at, so it drops back
		},
	}
	do
		local Manners, C = Kit.Npc.Manners, Kit.ClubLife
		-- two passing bodies' centres: their half-widths and the gap
		Manners.Pass = 2 * Manners.Body + Manners.PassGap
		-- the room a steered target needs: a body's width and half a passing gap, so the 2-stud gaps between the hall's
		-- vase plinths (Plan.VASE_PLINTHS) and the 1.4 strip behind them stay refused with a margin
		Manners.Room = 2 * Manners.Body + Manners.PassGap / 2
		-- the height over the feet at which a steered body's straight way is checked: a table top's middle, so it meets
		-- table tops, every vase plinth (under the lowest top, Kit.Detail.VASE_PLINTH_H) and benches' backs, which a ray at
		-- a root's height passes over, and clears a stair's nosings (half a riser over the line between two treads)
		Manners.Low = Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T / 2
		-- the keep-right lane's centre, right of the way's centre: half a pass, so two opposing lanes pass clear
		Manners.KeepRight = Manners.Pass / 2
		-- in crowd mode bodies keep only their own widths and CrowdGap apart
		Manners.Contact = 2 * Manners.Body + Manners.CrowdGap
		-- a still body's speed: under the walk's own threshold
		Manners.Moving = C.MovingSpeed
		-- studs ahead given way to: a stroll's LookTime
		Manners.Look = C.WalkSpeed * Manners.LookTime
		-- the nearby bodies' buckets: a cell and the eight round it hold everything within Look
		Manners.Cell = Manners.Look
		-- a walker senses (clearance rays, nearby bodies) every other walk update
		Manners.SenseTick = 2 * C.Tick
		-- within a waypoint's lookahead of its goal a walker heads straight for it, so it arrives within its reach
		Manners.FadeNear = C.WaypointLookahead
		-- a steered walker with no progress for half the re-plan time drops its steering and follows its plain path, so
		-- the path has its own chance before a re-plan
		Manners.PlainTime = C.BlockedTime / 2
		-- a party's members keep a body's width apart; within two waypoints' gap of its goal a member walks its own last
		-- leg (round its table, to its spot)
		Manners.Formation.Body = C.StandRoom
		Manners.Formation.Release = 2 * C.WaypointSpacing
		-- the lift halls' waiting strips (Kit.Npc.Waiting.Zones: the door walls' strips out to the waiting row and its
		-- clearance), on every floor of Kit.Lifts.Floors (G and 181 exist only with the context, in Studio), floor to the
		-- hall's ceiling; the hall's middle walking line keeps its manners. Each is a plate box on its floor's landing
		-- frame (Kit.Lifts.Floors' frame, a Kit.Frames name), from its finished floor's level on that frame (level): the
		-- Building's floors on Kit.Building, G on the G hall's frame or the site's by Kit.Arrival, 181 on the site's
		for key, floor in Kit.Lifts.Floors do
			for i, r in Kit.Npc.Waiting.Zones do
				table.insert(Manners.Crowd, {
					name = "Lobby" .. key .. "_" .. i,
					frame = Kit.Frames[floor.frame],
					box = function()
						local lo = { X = math.min(r[1], r[3]), Y = math.min(r[2], r[4]), Z = floor.level }
						local hi =
							{ X = math.max(r[1], r[3]), Y = math.max(r[2], r[4]), Z = floor.level + Plan.LOBBY_H }
						return lo, hi
					end,
				})
			end
		end
		-- the bar queues on the lower floor: each counter with its stools' row (BAR_STOOL_SET out) and a standing body
		-- behind them (StandRoom), on both sides (the bartenders' too, so no front needs naming), floor to ceiling (plates)
		local reach = Plan.BAR_STOOL_SET + C.StandRoom
		for name, r in { BarHwa = Plan.BAR_COUNTER, BarUmbra = Plan.UMBRA_BAR } :: { [string]: { number } } do
			table.insert(Manners.Crowd, {
				name = name,
				frame = Kit.Building,
				box = function()
					local lo = { X = math.min(r[1], r[3]) - reach, Y = math.min(r[2], r[4]) - reach, Z = Plan.Z_LOWER }
					local hi =
						{ X = math.max(r[1], r[3]) + reach, Y = math.max(r[2], r[4]) + reach, Z = Plan.Z_LOWER_CEIL }
					return lo, hi
				end,
			})
		end
	end
	-- (section end: NPC walking manners and party formations)
	-- ======================================================================================================
	-- the body, walking, seating and dancing values are ECLIPSE's (Kit.ClubLife): one source for every NPC on the server
	Kit.Npc.NpcScale = Kit.House.NpcScale
	Kit.Npc.Default = Kit.ClubLife.Default
	Kit.Npc.NpcHeft = Kit.ClubLife.NpcHeft
	Kit.Npc.FaceResponsiveness = Kit.ClubLife.FaceResponsiveness
	Kit.Npc.Fade = Kit.ClubLife.Fade
	Kit.Npc.AgentRadius = Kit.House.AgentRadius
	Kit.Npc.AgentHeight = Kit.ClubLife.AgentHeight
	Kit.Npc.CrowdFolder = Kit.ClubLife.CrowdFolder
	Kit.Npc.VipLookAttribute = Kit.ClubLife.VipLookAttribute
	Kit.Npc.ClubberShare = Kit.ClubLife.ClubberShare
	Kit.Npc.ClubberBooth = Kit.ClubLife.ClubberBooth
	-- UMBRA's clubber chance: the designed chance times the weight of the itineraries that take in its venue over the
	-- weight of those that start there (a party draws its itinerary by weight, so the expected clubber guests match)
	do
		local umbra, takesIn, startsAt = Kit.ClubLife.ClubberUmbra, 0, 0
		for key, weight in Kit.Npc.Itineraries do
			local route = string.split(key, ">")
			if table.find(route, umbra.venue) then
				takesIn += weight
			end
			if route[1] == umbra.venue then
				startsAt += weight
			end
		end
		umbra.chance = umbra.design * takesIn / startsAt
	end
	Kit.Npc.ClubberUmbra = Kit.ClubLife.ClubberUmbra
	Kit.Npc.ClubberDancerLooks = Kit.ClubLife.ClubberDancerLooks
	Kit.Npc.WalkSpeed = Kit.ClubLife.WalkSpeed
	Kit.Npc.MovingSpeed = Kit.ClubLife.MovingSpeed
	Kit.Npc.WalkStride = Kit.ClubLife.WalkStride
	Kit.Npc.RunStride = Kit.ClubLife.RunStride
	Kit.Npc.StrideHipHeight = Kit.ClubLife.StrideHipHeight
	Kit.Npc.RunSpeed = Kit.ClubLife.RunSpeed
	Kit.Npc.Drive = Kit.ClubLife.Drive
	Kit.Npc.Tick = Kit.ClubLife.Tick
	Kit.Npc.WaypointReach = Kit.ClubLife.WaypointReach
	Kit.Npc.WaypointSpacing = Kit.ClubLife.WaypointSpacing
	Kit.Npc.WaypointLookahead = Kit.ClubLife.WaypointLookahead
	Kit.Npc.ProgressMin = Kit.ClubLife.ProgressMin
	Kit.Npc.BlockedTime = Kit.ClubLife.BlockedTime
	Kit.Npc.StuckTime = Kit.ClubLife.StuckTime
	Kit.Npc.TargetTries = Kit.ClubLife.TargetTries
	Kit.Npc.AvoidRadius = Kit.ClubLife.AvoidRadius
	Kit.Npc.AvoidCone = Kit.ClubLife.AvoidCone
	Kit.Npc.AvoidStep = Kit.ClubLife.AvoidStep
	Kit.Npc.ApproachGap = Kit.ClubLife.ApproachGap
	Kit.Npc.SitReach = Kit.ClubLife.SitReach
	Kit.Npc.StandTime = Kit.ClubLife.StandTime
	Kit.Npc.StandRoom = Kit.ClubLife.StandRoom
	Kit.Npc.StandStep = Kit.ClubLife.StandStep
	Kit.Npc.StandRings = Kit.ClubLife.StandRings
	Kit.Npc.StandDirs = Kit.ClubLife.StandDirs
	Kit.Npc.VoxelSize = Kit.ClubLife.VoxelSize
	Kit.Npc.SlideTime = Kit.ClubLife.SlideTime
	Kit.Npc.SlidingAttribute = Kit.ClubLife.SlidingAttribute
	Kit.Npc.FloorProbe = Kit.ClubLife.FloorProbe
	Kit.Npc.SeatChoice = Kit.ClubLife.SeatChoice
	Kit.Npc.StartMin = Kit.ClubLife.StartMin
	Kit.Npc.SpotInset = Kit.ClubLife.SpotInset
	Kit.Npc.SpotSpacing = Kit.ClubLife.SpotSpacing
	Kit.Npc.SpotReach = Kit.ClubLife.SpotReach
	Kit.Npc.WalkBackReach = Kit.ClubLife.WalkBackReach
	Kit.Npc.DriftTimeout = Kit.ClubLife.DriftTimeout
	Kit.Npc.SettleTime = Kit.ClubLife.SettleTime
	Kit.Npc.FaceJitter = Kit.ClubLife.FaceJitter
	-- each of Kit.Lifts.Floors' world height, { z = height }: its landing's height (studio/build/FloorLanding.luau's
	-- height, the landing frame's y0 plus the floor's level on it, from Kit.Lifts.Floors' frame and level: Kit requires no
	-- sibling but Plan and KitPalette). A world height is matched to a floor against these (HouseRules.floorAt and
	-- floorNear), so no floor's level is read through another floor's frame
	Kit.Npc.FloorLevels = {}
	for key, f in Kit.Lifts.Floors do
		Kit.Npc.FloorLevels[key] = { z = Kit.Frames[f.frame].y0 + f.level }
	end
	-- a walk that finally gives up Stuck or NoPath (NpcWalk.walkTo, or LifeWalk.go after its tries; WalkFail) warns one
	-- line for the Play run: the bodies counted within Near of the waypoint it headed for (two standing bodies' widths), at
	-- most one line per walker a Gap (a walk gives up no sooner than StuckTime), its points in plan through Frame (the
	-- building frame, Kit.Building), and the floor it stood on: the Levels key (Kit.Npc.FloorLevels, world heights) within
	-- Band of its feet's world height (FloorBand)
	Kit.Npc.WalkFail = {
		Near = 2 * Kit.Npc.StandRoom,
		Gap = Kit.Npc.StuckTime,
		Frame = Kit.Building,
		Levels = Kit.Npc.FloorLevels,
		Band = Kit.Npc.FloorBand,
	}
	-- the same line for a walker on the site (the Seoul stadium's crowd, VenueStageSetup): its points in the site's plan
	-- terms (Frame Kit.Site, Kit.world's mapping)
	Kit.Npc.WalkFailSite = table.clone(Kit.Npc.WalkFail)
	Kit.Npc.WalkFailSite.Frame = Kit.Site
	-- the frames a standing body's clearance box and the rings round a seat stand square to (NpcCast.turnAt), one per lift
	-- floor frame other than the site's: its frame (Kit.Frames, by Kit.Lifts.Floors' frame), the world heights within
	-- FloorBand of its floors' (FloorLevels: the frame's y0 plus each floor's level, FloorLanding.height's) and its plate
	-- box: the Building's plate (plan 0 to Plan.PLATE each way) on Kit.Building, the G hall's (GroundHallRect) on
	-- Kit.GroundHall under Kit.ARRIVAL.Gust and the house landing on the residence's upper grid.
	-- The house's walkers (Kit.Npc), the club's (Kit.ClubLife) and the street's read the same
	do
		local boxes = {
			[Kit.FRAME.Building] = table.freeze({ 0, 0, Plan.PLATE, Plan.PLATE }),
			[Kit.FRAME.GroundHall] = Kit.GroundHallRect,
			[Kit.FRAME.Residence] = table.freeze(table.clone(Plan.LOBBY)),
		}
		local bands: { [string]: { number } } = {}
		for key, f in Kit.Lifts.Floors do
			local z = Kit.Npc.FloorLevels[key].z
			local band = bands[f.frame]
			if f.frame ~= Kit.FRAME.Site then
				bands[f.frame] = if band == nil then { z, z } else { math.min(band[1], z), math.max(band[2], z) }
			end
		end
		local list = {}
		for name, band in bands do
			local box = boxes[name]
			assert(box ~= nil, "Kit: no StandFrames box for the lift floors' frame " .. name)
			table.insert(
				list,
				table.freeze({
					Frame = Kit.Frames[name],
					Low = band[1] - Kit.Npc.FloorBand,
					High = band[2] + Kit.Npc.FloorBand,
					Plate = box,
				})
			)
		end
		table.sort(list, function(a, b)
			return a.High > b.High
		end)
		Kit.Npc.StandFrames = table.freeze(list)
	end
	-- the house's club guests dance every move but the crowd's own (Kit.ClubLife.ClubOnly)
	Kit.Npc.Dances = {}
	for _, name in Kit.ClubLife.Dances do
		if not table.find(Kit.ClubLife.ClubOnly, name) then
			table.insert(Kit.Npc.Dances, name)
		end
	end
	Kit.Npc.MoveChange = Kit.ClubLife.MoveChange
	Kit.Npc.DanceSpeed = Kit.ClubLife.DanceSpeed
	-- the club event: its attributes and its event-only dancers, which the Life script brings in as house parties
	Kit.Npc.Event = Kit.ClubLife.Event
	Kit.Npc.EventDancers = Kit.ClubLife.EventDancers
	-- ECLIPSE's crowd runner brings the pit's event dancers (Kit.ShowVenues.eclipse.Crowd.Runner): while it is on the Life
	-- script brings none (LifeController), the VIP floor's VipEventDancers still its own
	Kit.Npc.ClubExtrasRunner = Kit.ShowVenues.eclipse.Crowd.Runner
	Kit.Npc.EventGap = Kit.ClubLife.EventGap
	Kit.Npc.EventItinerary = Kit.ClubLife.EventItinerary
	Kit.Npc.VipEventDancers = Kit.ClubLife.VipEventDancers
	-- the club's animations (the dances, Hina's DJ loops) by reference, beside the 6a set
	for name, id in Kit.ClubLife.Anim do
		if Kit.Npc.Anim[name] == nil then
			Kit.Npc.Anim[name] = id
		end
	end
	-- a posted worker's errands (Kit.Npc.Work's errand): after a pick of its work, at chance, it walks from its pickup
	-- (a key of the Life script's pickups) with its carry animation over the walk to a seat in one of targets (picked
	-- evenly, then a seat in it at random: zone, a path under the Building, and holder, a pattern its outermost Model
	-- under the zone must match), stands stay seconds there and walks back to its post.
	-- CartDrinks (decision 68): a walk with a tray from the cart's pickup to a seat it serves (Kit.Cart.Serves) and back,
	-- not tied to any order. Off: the cart's bar lane (Kit.Food.Kitchen.Bar, the CartBartender's zone) carries every
	-- order from the cart's seats to the seat it came from, so an errand would only be a second, empty tray
	Kit.Npc.Errands = {
		CartDrinks = {
			on = false,
			chance = 0.25, -- about one pick in four: a walk out every minute or so, the cart never long empty
			pickup = "Cart",
			carry = "CarryTray",
			stay = Kit.Npc.ActTime.Carry, -- a tray set down, as a server's
			targets = Kit.Cart.Serves,
		},
	}
	-- a server passes over a job it could not reach for this long, leaving it to the others, so one unreachable table
	-- does not hold the newer jobs back (seconds)
	Kit.Npc.JobCooldown = 30
	-- the failed walks a job may have, by any servers, before it must be reached (Staff.mustReach): its next taker's walk
	-- that gives up too sets the server onto the place, as a rider off its post's floor is, so a table no walk reaches is
	-- still served (a few tries, each passed over for JobCooldown by the server that failed it)
	Kit.Npc.JobGiveUp = 3
	-- the time an arriving party's deadline allows for its walk from the lift (ArriveLimit; Lifts.OpenHold outlasts it),
	-- seconds: the lobby to the host desk is a short walk, so this leaves room for a crowd. A walk is never cut short for
	-- it; only the party's deadline counts it
	Kit.Npc.WalkPatience = 45
	Kit.Npc.StreetFloor = Kit.Lifts.STREET
	-- the ServerScriptService folder of the street's scripts (5o's ground pedestrians), whose StreetGuests takes the
	-- leaving guests at the street floor; where it is absent, a party is removed in its shut car
	Kit.Npc.StreetScripts = "DalbitStreets"
	-- the longest an arrival's shut car waits for its guests to enter before Life opens it (seconds): an entry is a parent,
	-- one frame and the base tracks' load, so this covers a busy server with room to spare
	Kit.Npc.ArriveEntryWait = 5
	-- the longest a visit's star holds by the door at its greeting while the rest of its party walks to their places
	-- (seconds; LifeArrive, FillOrder.starGoes): it walks to the front centre last, so nobody walks past it. A guest stuck
	-- on its way gives up after StuckTime and is set onto its place, and a party waits RegroupWait past its first arrival,
	-- so this covers the slowest of them; past it the star walks anyway
	Kit.Npc.StarHold = Kit.Npc.StuckTime + Kit.Npc.RegroupWait
	-- the cars an arrival may call one after another (LifeArrive.callCars): a party bigger than one car calls again once
	-- the first car is summoned, each call waiting up to LiftWait
	Kit.Npc.ArriveCars = 3
	-- the longest an arriving party's bodies take to build before its lift is called (seconds; LifeArrive waits on every
	-- guest's build, which Life's guest thread bounds only by the server's load)
	Kit.Npc.ArriveBuildWait = 15
	-- an arriving party still in the lift stage by now is failed and removed (seconds; ArriveRules): the bodies' build, one
	-- summon wait per car (ArriveCars, each LiftWait), the cars' ready wait (one more LiftWait, the cars run together),
	-- the guests' entry (ArriveEntryWait) and the doors' settle (SettleHold), each at its longest
	Kit.Npc.ArriveLiftLimit = Kit.Npc.ArriveBuildWait
		+ (Kit.Npc.ArriveCars + 1) * Kit.Npc.LiftWait
		+ Kit.Npc.ArriveEntryWait
		+ Kit.Lifts.SettleHold
	-- an arriving party out of the lift (its doors open) and not at the host desk's greeting by now is failed and removed
	-- (seconds; ArriveRules): a star's hold and the walk (WalkPatience), each at its longest
	Kit.Npc.ArriveWalkLimit = Kit.Npc.StarHold + Kit.Npc.WalkPatience
	-- the sky car's arrival deadline builds on this (Kit.Npc.SkyCar.ArriveLimit); the house's lift arrival uses
	-- ArriveLiftLimit and ArriveWalkLimit, one per stage (seconds)
	Kit.Npc.ArriveLimit = Kit.Npc.LiftWait
		+ Kit.Npc.ArriveEntryWait
		+ Kit.Lifts.SettleHold
		+ Kit.Npc.StarHold
		+ Kit.Npc.WalkPatience
	-- the longest a leaving party gathers in its floor's lift hall before it calls a lift without the guests still on
	-- their way (seconds; LifeLeave, HouseRules.lateGuests): two walks' patience, from a table across the floor and through
	-- a crowd. The guests still walking at it stay where they are and are removed with the party
	Kit.Npc.LeaveGatherLimit = 2 * Kit.Npc.WalkPatience
	-- the food loop's hooks in Life (phase 6b1): a seated guest whose table has no food on it chats where it would eat; a
	-- diner's grill gesture holds this many seconds before the next pick
	Kit.Npc.NoFoodAnim = "Chat"
	Kit.Npc.GrillActTime = 3
	-- the food's one-shots (Kit.Npc.Anim): a diner's gesture per grill action (Grill.npcStep's kinds: place, take, burn), a burn's either
	-- way (a laugh or fanning the smoke); a fed guest's Eat as one of FedEat, the first one after the food lands FirstBite;
	-- a server's or runner's act by its job's kind (Unload: taking a tray off the service car at the pickup)
	Kit.Npc.GrillAnim = { place = "ChopsticksPick", take = "ScissorsCut", burn = { "BurnLaugh", "FanSmoke" } }
	Kit.Npc.FedEat = { "Eat", "SsamWrap", "ChopsticksPick" }
	Kit.Npc.FirstBite = "FirstBiteNod"
	-- a seated diner's poses between bites (brief 34, b3's SeatPoses; DinerPoses, LifePoses): at an activity pick the
	-- chance (0..1) it falls into a pose instead, and the seconds { min, max } it holds one before the next pick
	Kit.Npc.SeatPose = { Chance = 0.3, Hold = { 8, 16 } }
	Kit.Npc.StaffAct = {
		Order = "Tablet",
		Visit = "Tablet",
		Bill = "CheckPresent",
		Carry = "TraySetDown",
		Lift = "LiftLoad",
		Unload = "LiftUnload",
	}
	-- the table's own jobs (6b3 contract C6; Service.TABLE_KINDS, posted through FoodBus.postJob): servers take them at the
	-- party tier. Seconds acting at the spot: a spill wiped, a grate swapped on the grill, a water bottle set down, the
	-- scrap dish emptied, a scorched pot lifted off, a left Open table cleared of everything on it
	Kit.Npc.ActTime.WipeSpill = 4
	Kit.Npc.ActTime.SwapGrate = 5
	Kit.Npc.ActTime.ReplaceWater = 3
	Kit.Npc.ActTime.EmptyScrap = 4
	Kit.Npc.ActTime.ClearPot = 4
	Kit.Npc.ActTime.ClearOpenTable = 6
	Kit.Npc.ActTime.GrillFor = Kit.Npc.ActTime.SwapGrate -- a visit at a grill table (TABLESIDE GRILL): a grate swap's time
	Kit.Npc.JobRoles.WipeSpill = { Server = true, Bartender = true }
	Kit.Npc.JobRoles.SwapGrate = { Server = true }
	Kit.Npc.JobRoles.ReplaceWater = { Server = true }
	Kit.Npc.JobRoles.EmptyScrap = { Server = true }
	Kit.Npc.JobRoles.ClearPot = { Server = true }
	Kit.Npc.JobRoles.ClearOpenTable = { Server = true, Bartender = true }
	Kit.Npc.JobRoles.GrillFor = { Server = true } -- a player cook's role comes with the shift's port
	Kit.Npc.StaffAct.WipeSpill = "PlateClear"
	Kit.Npc.StaffAct.SwapGrate = "GrateSwap"
	Kit.Npc.StaffAct.ReplaceWater = "TraySetDown"
	Kit.Npc.StaffAct.EmptyScrap = "PlateClear"
	Kit.Npc.StaffAct.ClearPot = "PlateClear"
	Kit.Npc.StaffAct.ClearOpenTable = "PlateClear"
	Kit.Npc.StaffAct.GrillFor = "PlateClear" -- the visit takes done pieces onto the plates
	-- the servers' tidy (brief 37 answers 29 and 81; LifeTidy): an idle server posts a CollectEmpties job at the nearest
	-- table or place with empty glasses or cups on it (Kit.Food.Tools.EmptyTag) and collects them all there. Seconds acting
	-- (the same clearing gesture as a scrap dish's), and its tier: below a party's own jobs, so servers tidy only when no
	-- other job waits for them (Party stays 0, Service.post's default)
	Kit.Npc.ActTime.CollectEmpties = 3
	Kit.Npc.JobRoles.CollectEmpties = { Server = true, Bartender = true }
	Kit.Npc.StaffAct.CollectEmpties = "PlateClear"
	Kit.Npc.Priority.Tidy = -1
	-- what a server holds on a table job (Staff.held; LifeJobs builds it in the grip hand, Kit.Food.Eat.GripPart): Fresh,
	-- from its pickup to the table (the clean grate, the full steel bottle); Used, back to its post (the sooty grate, the
	-- empty bottle, the scrap dish, the scorched pot). Each piece is a block: size and at (its centre in the hand's frame:
	-- +x the hand's right, +y up, -z ahead) in studs, look a Kit.Palette entry
	Kit.Npc.JobProps = {
		SwapGrate = {
			Fresh = { { size = { 1.3, 0.08, 1.3 }, at = { 0, -0.15, -0.75 }, look = Kit.Palette.Stainless } },
			Used = { { size = { 1.3, 0.08, 1.3 }, at = { 0, -0.15, -0.75 }, look = Kit.Palette.Grate } },
		},
		ReplaceWater = {
			Fresh = { { size = { 0.32, 0.95, 0.32 }, at = { 0, 0.1, -0.2 }, look = Kit.Palette.Stainless } },
			Used = { { size = { 0.32, 0.95, 0.32 }, at = { 0, 0.1, -0.2 }, look = Kit.Palette.Stainless } },
		},
		EmptyScrap = {
			Used = {
				{ size = { 0.8, 0.12, 0.8 }, at = { 0, -0.15, -0.5 }, look = Kit.Palette.Ceramic },
				{ size = { 0.6, 0.08, 0.6 }, at = { 0, -0.05, -0.5 }, look = Kit.Palette.Hood },
			},
		},
		ClearPot = {
			Used = { { size = { 0.85, 0.55, 0.85 }, at = { 0, -0.1, -0.5 }, look = Kit.Palette.Hood } },
		},
	}
	-- seconds between two warnings of one kind about one table job (LifeJobs: a table with no seat, a spot not found)
	Kit.Npc.JobWarnGap = 30
	-- the visible tray a server carries (item 42; LifeJobs, TrayCarry): its bottom board's centre in the grip hand's frame
	-- (+x the hand's right, +y up, -z ahead) in studs, under the one-handed CarryTray animation; and the gap between a
	-- stacked tray's board and the top of the tray below it (its tallest piece still on it)
	Kit.Npc.TrayHold = { 0, 0.2, -0.3 }
	Kit.Npc.TrayStackGap = 0.05
	-- the most a stacked tray's board stands above the board below it, in studs (TrayCarry.rise holds it there, warned): the
	-- tallest piece a tray carries (a bottle, Kit.Food.Models' BrownBottle) with the gap and both boards' halves fits
	-- under it with room to spare, so a higher reading is a mis-measure, and a board welded that high swings wide as the
	-- server walks
	Kit.Npc.TrayRiseMax = 1.5
end
