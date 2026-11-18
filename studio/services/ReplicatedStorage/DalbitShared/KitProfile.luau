--!strict
-- ======== phase 6c1, the player profile: Kit.Profile (docs/detail-notes/6c-design.md decisions 17-22, 25, 29-30) ========
-- Each player's MOON points, cosmetics, stats, album and UMBRA discovery, kept by the profile server in the DataStore
-- Store (key KeyPrefix .. UserId). The server holds the value stored at load plus this session's ledger of deltas and
-- saves by merging the ledger onto whatever UpdateAsync hands it (ReplicatedStorage.DalbitProfile.ProfileRules, which
-- is passed this table, never requires it). The catalogue is its own module, ServerStorage.DalbitBuild.Catalogue.
-- Kit.Profile's statements, as the function Kit calls where they stand in Kit's order (studio/build/Kit.luau), with
-- Kit itself: they set Kit.Profile and read the sections
-- before them as they did inline. Read the values through Kit.
-- The one copy. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that copy's
-- `require(script.Parent.KitProfile)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach it
-- through the forwarder ServerStorage.DalbitBuild.KitProfile (studio/build/KitProfile.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitProfile. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau in the project folder.

-- Kit, which is nonstrict and built field by field: every section is read as it stands when this runs
type Kit = { [string]: any }

return function(Kit: Kit)
	Kit.Profile = {
		Store = "DalbitProfile", -- its own store: settings are values the player sets, the profile values the server
		-- grants; a bad write to one can't take the other with it
		KeyPrefix = Kit.Settings.KeyPrefix, -- the same per-player key as the settings
		Version = 1, -- the stored table's v: this format
		LoadTries = Kit.Settings.LoadTries, -- as the settings' load: a DataStore hiccup has usually passed by the retry
		LoadRetry = Kit.Settings.LoadRetry,
		SaveDelay = 8, -- seconds from the first unsaved change to its save: a burst (a meal's end, its toast,
		-- a title it unlocks) makes one write, and a key is written at most once each 8 s,
		-- clear of the DataStore's limit of one write to a key each 6 s
		AutosaveEvery = 120, -- seconds between saves at most while anything is unsaved: a failed write is tried
		-- again within two minutes, one write per player each two minutes, a small share of a
		-- server's budget (60 plus 10 per player a minute)
		RetryEvery = 60, -- seconds between background loads after a failed load (decision 22): an outage passes
		-- in minutes, and one read a minute is a tenth of a player's share of the read budget
		SaveTries = 1, -- tries of a scheduled save (StoreRetry): a failed one is tried again by the next
		-- scheduled save, within AutosaveEvery
		LeaveGrace = 1, -- the leave and shutdown saves (ProfileLeave, review F3-01 and X17-01), which nothing
		-- schedules after them: a leaver's state takes grants this long first (a meal ended by
		-- the leave fires its MOON in the same frames)
		LeaveTries = 3, -- each leave write's tries, LeaveGap seconds apart: a DataStore hiccup has usually
		LeaveGap = 5, -- passed by then, and the gap is clear of the one write per key each 6 s
		LeaveRounds = 2, -- leave writes at most, the second for grants that land during the first; the grace
		-- and every round's gaps together stay well inside BindToClose's 30 s
		DaySeconds = 86400, -- a UTC day: os.time counts seconds from 00:00 UTC, so floor(os.time() / DaySeconds) is
		-- the UTC day number and turns at 00:00 UTC (DAILY, decision 18)
		GrantMemory = 1000, -- one-time grant ids the stored value remembers, newest kept: far more than a long
		-- session's grants merged at once after a failed load, about 60 KB of a key's 4 MB
		-- MOON earned per grant (decision 17); Welcome once, on a first-ever profile
		Earn = {
			Welcome = 100,
			Meal = 20,
			Toast = 5,
			Job = 5,
			Shift = 50,
			Visit = 25,
			Daily = 10,
			Celeb = 15,
			Umbra = 100,
			Chef = 10,
			Perfect = 1, -- brief 74: one PERFECT meat piece, on its first bite (a grant id each, up to Perfect.Cap a meal)
			Wrap = 5, -- brief 74: the first time a player makes each classic wrap (the saved book gates it)
		},
		-- PERFECT (brief 74 item 3): the most PERFECT pieces one meal pays; the rule is MealMoon.perfectBite
		Perfect = { Cap = 10 },
		-- the table bond (brief 74 items 9 and 10): a polite act adds Polite, a breach takes Breach, and each player's own
		-- CHECK pays the bond as it stands, clamped to 0..Cap MOON (BondRules.moonFor); the MOON is the bond, so it has no
		-- Earn row
		Bond = { Cap = 10, Polite = 1, Breach = 1 },
		-- MOON a rule takes back (brief 22 item 43): Spill once per meal, never below 0
		Spend = { Spill = 5 },
		-- CHEF (brief 22 item 43): at CHECK, MinPieces pieces grilled at least and none burnt, once per meal
		Chef = { MinPieces = 3 },
		-- SPILL (brief 22 item 43): Free spills in a meal cost nothing; the next one costs Spend.Spill, once per meal
		Spill = { Free = 2 },
		-- MEAL (decision 18): MinBites bites or sips at least; one per seating, and a new seating at the same seat only
		-- after AwaySeconds away from it
		Meal = { MinBites = 3, AwaySeconds = 120 },
		-- SHIFT (decision 18): clocked in MinMinutes with MinJobs jobs done at least
		Shift = { MinMinutes = 15, MinJobs = 3 },
		-- FIRST SHIFT (brief 61 item 44): the first shift a profile ever saves pays SHIFT after MinMinutes with MinJobs jobs
		FirstShift = { MinMinutes = 5, MinJobs = 3 },
		-- RANKS (brief 61 items 34 and 49): one ladder per roster role, by the shifts saved in that role. Steps in order, each
		-- reached at At shifts; UpMoon fixed MOON once at each rank-up with UpWord on its toast; Piping the Kit.Profile.Finish
		-- name of the uniform piece's piping at a rank
		Ranks = {
			Roles = { "Host", "Server", "Cook", "Pass", "Bartender", "Dj", "CoatCheck", "Security", "VipHost" },
			Steps = {
				{ Name = "NEW", At = 0 },
				{ Name = "CREW", At = 5 },
				{ Name = "SENIOR", At = 15 },
				{ Name = "LEAD", At = 30 },
			},
			UpMoon = 25,
			UpWord = "RANK UP",
			Piping = { SENIOR = "Brass", LEAD = "Gold" },
		},
		-- TEAM (brief 61 item 43): Moon (played, so multiplied) with Word on its toast, to each player in a dish's chain of at
		-- least MinPlayers, at most one each Gap seconds per player; a chain whose tray is never delivered is dropped after
		-- KeepSeconds (far longer than a dish's life)
		Team = { Moon = 5, Word = "TEAM", MinPlayers = 2, Gap = 60, KeepSeconds = 1800 },
		-- ROLE LOCKS (brief 61 item 35, no trial): a lock key is the Kit.Store.Passes key that opens it; Moon the price, Roles the
		-- roster roles it opens. The other roles are free
		RoleLocks = {
			Bartender = { Moon = 1000, Roles = { "Bartender" } },
			Chef = { Moon = 1500, Roles = { "Cook", "Pass" } },
			Dj = { Moon = 2500, Roles = { "Dj" } },
		},
		-- VISIT (decision 18): each area once ever, as the area tests name them
		VisitAreas = { "HwaMain", "HwaLower", "Umbra", "Eclipse", "Terrace", "SkyGarden", "Stadium", "Street" },
		-- the STATS tab's three groups in its order (decision 21). shifts sums the per-role counts; venues, celebsMet,
		-- photocards and umbraFound are read from the visits, the stars met, the album and the UMBRA discovery; the rest
		-- are Counters
		Stats = {
			Table = { "meals", "perfectPieces", "burntPieces", "toasts", "refills" },
			Work = { "shifts", "traysCarried", "drinksMixed", "guestsSeated", "tracksPlayed", "greatSets" },
			Night = { "venues", "celebsMet", "photocards", "umbraFound", "nightsOut" },
		},
		StatGroups = { "Table", "Work", "Night" },
		-- the counted stats a session adds to; skyGardenNights (server nights with a Sky Garden visit) is CLOUD WATCHER's,
		-- not shown
		Counters = {
			"meals",
			"perfectPieces",
			"burntPieces",
			"toasts",
			"refills",
			"traysCarried",
			"drinksMixed",
			"guestsSeated",
			"tracksPlayed",
			"greatSets",
			"nightsOut",
			"skyGardenNights",
			"perfectDishes",
			"wrapsFound",
		},
		-- the best-ever stats, which a merge keeps the highest of: toastTable, the most at one table in a toast (FULL TABLE)
		Best = { "toastTable" },
		-- the shop's emotes (6c, brief 25 item 3; studio/anim/out/Shop, uploaded by the user), played whole-body from the
		-- emote wheel once owned; the shop's dances are Kit.ClubLife.Anim's, where DanceTempo reads their beats
		Emotes = {
			FingerHeart = 87586670568866,
			CapFlick = 81533317656630,
			DeepBow = 73706683992360,
			CheersToAll = 136276114883198,
		},
		-- the server and the MOON panel's contract (ServerScriptService.DalbitProfile.Profile publishes these on the
		-- Configuration ReplicatedStorage.<Folder>.<Config>, one attribute each, with the catalogue as JSON)
		Client = {
			Folder = "DalbitProfile", -- ReplicatedStorage's feature folder (Rojo maps it; the server adds the rest)
			Config = "Config", -- the published values
			Request = "Request", -- RemoteEvent, client to server: ("Buy", id), ("Gift", id, userId),
			-- ("Equip", slot, id or nil), ("Hold", starId or nil)
			State = "State", -- RemoteEvent, server to its own player only: the player's view as JSON (points
			-- and stats stay private, decision 23, so never player attributes)
			Toast = "Toast", -- RemoteEvent, server to its own player: one toast's words
			RequestGap = Kit.Settings.Client.ChangeGap, -- seconds between the MOON panel's requests at least, as the
			-- settings' changes: MoonRequests sends its queue one each gap
			ServerGapShare = 0.8, -- the server's limit (ServerGap, below) as a share of RequestGap: requests sent one
			-- each RequestGap can arrive closer after network jitter, so the server's gap is a
			-- little shorter and the panel's queue is never cut
			ToastSeconds = 3, -- the points toast's time on screen (decision 20)
			PulseBreaths = 2, -- the MOON disc's welcome pulse (decision 17: "briefly"), in breaths of the event
			-- ring's Kit.Events.PulsePeriod, so it reads as the same breathing
			TitleAttribute = "Profile_Title", -- public: the equipped title's id, "" for none (decision 23)
			UmbraAttribute = "Profile_UmbraFound", -- public: UMBRA FOUND held; builder2's MENU unlocks AFTER DARK on it
			-- Config's JSON attributes: the catalogue { slots, title, played, items = [{ id, name, slot, price (absent for
			-- an earned title), earned }] } in the panel's order; the stats { groups, stats = { [group] = names } }; the
			-- star roster [{ id, name, group (absent outside a group) }] (Kit.Celeb.Stars, empty until it lands)
			CatalogueAttribute = "Catalogue",
			StatsAttribute = "Stats",
			StarsAttribute = "Stars",
			EdgeName = "Moon", -- the disc's name in Kit.Display.EdgeButtons
			Tabs = { "Shop", "Store", "Owned", "Album", "Stats", "Goals", "Events", "Wraps", "Vip" }, -- the panel's tabs in order; EVENTS
			-- folded in (brief 25 Answers 1). A tab shows only once a module has registered it
			-- (MoonTabs): GOALS is registered by the goals' own client, WRAPS by the food client's (brief 74), VIP by the
			-- sky car's (brief 69)
		},
		-- the server's area test (ProfileAreas: VISIT, UMBRA found, Sky Garden nights): seconds between reads of each
		-- player's position. A walk through a doorway counts within a second, and one position read per player a second
		-- is negligible beside a frame's work
		AreaTick = 1,
		-- the Roblox badge UMBRA FOUND (decision 30), awarded on first entry to UMBRA: the badge the user created in the
		-- Creator Hub (USER_REQUIRED_ACTIONS.md)
		UmbraBadgeId = 272749317585306,
		-- the points toast's words (decision 20, "+20 MOON MEAL"): PointsToast's %d the MOON, %s the grant's word below
		-- by its ledger kind; a gift's toast is GiftToast's %s the giver's display name in its own case (user-typed text)
		PointsToast = "+%d MOON %s",
		DebitToast = "-%d MOON %s", -- a rule's debit (SPILL): %d the MOON taken, %s the rule's word
		ToastWords = {
			Welcome = "WELCOME",
			Meal = "MEAL",
			Toast = "TOAST",
			Job = "JOB",
			Shift = "SHIFT",
			Visit = "VISIT",
			Daily = "DAILY",
			Celeb = "STAR MET",
			Umbra = "UMBRA FOUND",
			Chef = "CHEF",
			Spill = "SPILL",
			Pack = "PACK",
			Unlock = "UNLOCK",
			Wrap = "NEW WRAP",
			Bond = "TABLE BOND",
		}, -- Pack: MOON bought with Robux, or a premium gift item turned into MOON at the pack rate
		GiftToast = "GIFT FROM %s",
		RefusedToast = "NOT ENOUGH MOON", -- a purchase or gift the stored balance refused at the save (review F3-03)
		-- the table flair slots (Catalogue) by builder1's Setting.equip keys, which are TableDetail.flair's slots: the four
		-- sent to the table setting
		Flair = { CHOPSTICKS = "Chopsticks", CUP = "Cup", PLATE = "Plate", TONGS = "Tongs" },
		-- the equipped title under the player's name (decision 23), a BillboardGui on the character's head that everyone
		-- sees: in the house's LabelFont in Led over a stroke of the panels' black glass, so it reads on a bright floor as
		-- on the night sky. Sizes in studs: Width fits the longest title (UMBRA INITIATE) at a size read across a table;
		-- Height a line of it, about a sixth of an avatar's height (Plan.AVATAR_H); Offset above the head's centre puts it
		-- just over the head, under the name Roblox draws higher still; MaxDistance Roblox's default NameDisplayDistance,
		-- so the title shows as far as the name does; HeadWait the seconds a new character's head is waited for at most (a
		-- character is whole within a few seconds; one without a head shows no title rather than holding a thread)
		Title = { Name = "ProfileTitle", Width = 8, Height = 0.9, Offset = 1.6, MaxDistance = 100, HeadWait = 10 },
		-- 6b's events and modules the profile hooks (builder2's docs/detail-notes/6b/interfaces.md, builder4's
		-- docs/detail-notes/6b2/interfaces.md items 9-11), each a dotted path from its service; the server watches for each
		-- to appear and hooks it then, so none needs to be there. ReplicatedStorage.SkySync is the sky server's
		-- Configuration (its night count, Kit.Atmosphere.EventNights)
		Hooks = {
			MealComplete = "ServerStorage.DalbitFood.MealComplete", -- (player, mealId, { items, bites, checked, chef })
			Spill = "ServerStorage.DalbitFood.Spill", -- (player, mealId, count): each spill in a meal
			ToastDone = "ServerStorage.DalbitFood.ToastDone", -- (tableKey or nil, players, count, kind, meals:
			-- each player's served meal id, or false)
			FoodBus = "ServerScriptService.DalbitNpcs.FoodBus", -- ModuleScript: setGiftRule
			Setting = "ServerScriptService.DalbitFood.Setting", -- ModuleScript: equip
			TableDetail = "ReplicatedStorage.DalbitFood.TableDetail", -- ModuleScript: flair (the server's and each client's)
			CardGranted = "ServerStorage.DalbitCeleb.CardGranted", -- (player, starId)
			ToastedWith = "ServerStorage.DalbitCeleb.ToastedWith", -- (player, starId)
			Celeb = "ServerScriptService.DalbitCeleb.Celeb", -- ModuleScript: hold
			Shift = "ServerStorage.DalbitWork.Shift", -- (player, kind, arg): the shift server's ClockIn, Job, ClockOut
			Sky = "ReplicatedStorage.SkySync",
		},
		-- the held photocard (builder4's 6b2 interfaces): the character's attributes HeldItem (the star's id) and HeldKind
		-- (Card for a photocard), which the MOON panel's HOLD lights on. These are Kit.Celeb.Held's names, to be read from
		-- Kit.Celeb.Held once 6b2 is on main, as Hooks' paths are
		Held = { item = "HeldItem", kind = "HeldKind", card = "Card" },
		-- the wearables' and the table flair's parts (Catalogue.Parts, built by ReplicatedStorage.DalbitProfile's
		-- ProfileParts; decision 25 and 6a-14: part-built, welded on, the flair at the owner's seat)
		-- the moving looks of worn pieces (script-only: ProfileFxClient and ProfileFxRules read it; no Build constructor
		-- does), keyed by Catalogue.Fx's names. A piece carries its effect as the attribute Attr (a Drift piece's target
		-- finish as ToAttr) and a worn one the tag Tag. A glow's level runs 1 (as built) down to 1 - Depth, shown by
		-- raising the part's transparency that far toward clear
		Effects = {
			Tag = "ProfileFx",
			Attr = "Fx",
			ToAttr = "FxTo",
			Pulse = { Depth = 0.55 }, -- the beat's dip: a glow falls this far and returns with each beat
			Shimmer = {
				PeriodA = 1.7,
				PeriodB = 2.9, -- seconds: two slow sparkles that drift in and out of step
				Depth = 0.35, -- their dip
				BeatDepth = 0.4,
			}, -- the beat's dip over them in ECLIPSE
			Breathe = { Period = 5, Depth = 0.5 }, -- seconds a swell and fade of the glow takes
			Drift = { Period = 18 }, -- seconds the colour takes to travel to its target and back
		},
		Parts = {
			Model = "Profile_%s", -- a worn slot's Model under the character, and a flair piece's, by Catalogue slot
			Liquid = "Liquid", -- a cup's liquid: the name FoodModels.setFill looks for, so the house's sip and pour
			-- drive a flair cup as they drive the place's glass
			-- the offline test's bounds (tests/parts.luau): a wearable's parts stay within its body's box grown by Reach
			-- studs (a cap's brim, the fan's leaf and the umbrella's crook stand off the body, nothing further) and above
			-- the floor; a flair piece's footprint stays within its house piece's grown by FlairReach studs, the clearance
			-- the live setting keeps round each piece (builder1's Kit.Food.Setting.Gap), so a larger cup may take its own
			-- clearance but never reaches a neighbour
			Reach = 0.6,
			FlairReach = 0.06,
		},
		-- the house pieces the flair replaces at the diner's place (builder1's live setting on a5-b1: Kit.Food.Setting's
		-- Chopsticks, Cup, Plate and Tongs; Setting pivots the flair Model onto the house piece's pivot): size, X along the
		-- piece, Y up, Z across, the pivot the foot's centre. Plate and Cup from the house's tableware details (the plate's
		-- radius out to FoodModels' rolled bead, 0.022 wide; the shot glass's foot flaring a tenth wider than its radius).
		-- Chopsticks and Tongs are Kit.Food.Setting.Pieces' (a pair 0.95 long of two 0.045 grips 0.025 apart; tongs 1 long
		-- with a 0.035 hinge and 0.09 heads); the chopsticks lean up from their handles' end over the house rest (0.03 high,
		-- a fifth of their length back from the tips), as SettingModels.utensils lays them. To be read from
		-- Kit.Food.Setting once 6b1 is on main, as Hooks' paths are
		FlairBase = {
			Plate = {
				size = Vector3.new(
					2 * (Kit.Detail.PLATE_R + 0.022),
					Kit.Detail.PLATE_T,
					2 * (Kit.Detail.PLATE_R + 0.022)
				),
			},
			Cup = { size = Vector3.new(2.2 * Kit.Detail.SHOT_R, Kit.Detail.SHOT_H, 2.2 * Kit.Detail.SHOT_R) },
			Chopsticks = { size = Vector3.new(0.95, 0.018, 2 * 0.045 + 0.025), lean = math.atan2(0.03, 0.8 * 0.95) },
			Tongs = { size = Vector3.new(1, 2 * 0.035, 2 * 0.09) },
		},
	}
	-- The Request remote's actions (Client.Request's contract; ProfileRequests admits only these) and the server's limit:
	-- one applied request of an action per ServerGap per player (review F3-02), so flipping an equip or a held card can't
	-- rebuild the wearables, the table flair or the photocard faster. Runtime only: no Build or context constructor reads them
	Kit.Profile.Actions = table.freeze({
		Buy = "Buy",
		Gift = "Gift",
		Equip = "Equip",
		Hold = "Hold",
		BuyRobux = "BuyRobux",
		FreeMoment = "FreeMoment", -- no arguments: the VIP daily confetti
		UnlockRole = "UnlockRole", -- (lock key): spends the lock's MOON to open its roles
	})
	Kit.Profile.Client.ServerGap = Kit.Profile.Client.RequestGap * Kit.Profile.Client.ServerGapShare
	-- the sky car's one-time goal stats (DalbitGoals pays each goal once on the stat's first count), keyed by the sky car's
	-- effect kind; each is a Counter, appended here from the table so no spelling is typed twice
	Kit.Profile.SkyCounters = table.freeze({
		FirstFlight = "skyFirstFlights",
		RooftopLanding = "skyRooftopLandings",
		CarriedFive = "skyCarriedFive",
	})
	do
		local sky: { string } = {}
		for _, stat in Kit.Profile.SkyCounters do
			table.insert(sky, stat)
		end
		table.sort(sky)
		for _, stat in sky do
			table.insert(Kit.Profile.Counters, stat)
		end
	end
end
