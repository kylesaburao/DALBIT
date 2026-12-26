--!strict
-- GoalsNames: every name the retention rules (GoalRules, FirstNightRules, MilestoneRules, GoalMatch) and GoalsConfig
-- share, each defined once and frozen. Pure data, shares roster roles with WorkNames. ReplicatedStorage.DalbitGoals.GoalsNames.
--
--   Section    the profile section the goals' state is saved under, and the view's section ids
--   Kind       the normalized event kinds the runtime turns each profile signal into (GoalRules.apply)
--   Slot       TONIGHT's slots, one per pool
--   Role       roster role ids and station ids used for work hints
--   Zone       the sound zone whose track changes are songs (Kit.Sound.Playlists' key)
--   Area       the visit areas the goals name: Kit.Profile.VisitAreas' own spellings
--   Stat       the counted stats the goals read: Kit.Profile.Counters' own spellings (PhotoTaken has no server producer)
--   Currency   the purchase currencies (ProfileApi.purchased)
--   Rank       the work ranks, lowest first
--   Set        the photocard sets
--   Title      the title ids the view names (the earn rule is the Catalogue's, not this system's)
--   Need       what a goal needs from the player's context to be drawn
--   Flight     the sky car's one-time goals, keyed by the sky car's effect kinds (Kit.Profile.SkyCounters' keys, whose values are
--              their stats)
--   Tonight, Week, First   the goals' and steps' ids
--   Grant      ProfileApi.Kind's spellings the runtime reads (Daily is a milestone trigger, not a goal event)
--   Remote, Action, Field, Attr   the retention runtime's remotes under ReplicatedStorage, the request's actions, the
--              saved section's fields and the Player attributes the WORK client reads (Work the open work goal's
--              words, WorkId its id, the GoalsConfig key, nil with none)
--   Module     the modules and folders the runtime finds by name
local Work = require("../DalbitWork/WorkNames")
local GoalsNames = table.freeze({
	Section = table.freeze({
		Saved = "goals",
		First = "FirstNight",
		Tonight = "Tonight",
		Week = "Week",
		Nights = "NightsOut",
	}),
	Kind = table.freeze({
		Order = "Order",
		Meal = "Meal",
		Toast = "Toast",
		Job = "Job",
		Shift = "Shift",
		Visit = "Visit",
		Enter = "Enter",
		Celeb = "Celeb",
		Card = "Card",
		Delivery = "Delivery",
		Rank = "Rank",
		Purchase = "Purchase",
		Stat = "Stat",
		Song = "Song",
		Set = "Set",
	}),
	Grant = table.freeze({
		Meal = "Meal",
		Toast = "Toast",
		Job = "Job",
		Shift = "Shift",
		Visit = "Visit",
		Enter = "Enter",
		Celeb = "Celeb",
		Card = "Card",
		Order = "Order",
		Rank = "Rank",
		Daily = "Daily",
	}),
	Remote = table.freeze({ Folder = "DalbitGoals", View = "View", Request = "Request" }),
	Action = table.freeze({ Swap = "Swap", Hide = "Hide" }),
	Field = table.freeze({ State = "state", Hidden = "hidden", Flight = "flight", Purchases = "purchases" }),
	Attr = table.freeze({ Work = "GoalsWork", WorkId = "GoalsWorkId" }),
	Gui = table.freeze({ Hud = "DalbitGoals" }), -- the goals HUD's ScreenGui
	Tab = "Goals", -- the MOON panel tab the goals draw in (MoonTabs.register)
	Module = table.freeze({
		Shared = "DalbitShared",
		PlaceNames = "PlaceNames",
		Limiter = "Limiter",
		SayOnce = "SayOnce",
		Scope = "Scope",
		Profile = "DalbitProfile",
		ProfileApi = "ProfileApi",
		Food = "DalbitFood",
		Setting = "Setting",
		Npcs = "DalbitNpcs",
		Sound = "DalbitSound",
		SoundNames = "SoundNames",
		Player = "DalbitPlayer",
		EmoteNames = "EmoteNames",
		Mix = "DalbitMix",
		MixNames = "MixNames",
		MixLineNames = "MixLineNames",
		FoodNames = "FoodNames",
		FriendCache = "FriendCache",
		GoalRules = "GoalRules",
		FirstNightRules = "FirstNightRules",
		MilestoneRules = "MilestoneRules",
		FlightRules = "FlightRules",
		GoalsConfig = "GoalsConfig",
		GoalsNames = "GoalsNames",
	}),
	Slot = table.freeze({ Table = "Table", Work = "Work", Night = "Night" }),
	Role = table.freeze({
		Cook = "Cook",
		Pass = "Pass",
		Server = "Server",
		LowerServer = "LowerServer",
		Runner = "Runner",
		Bartender = Work.Role.Bartender,
		Dj = Work.Role.Dj,
		GlassBar = "GlassBar",
		UmbraBar = "UmbraBar",
		Cart = "Cart",
		EclipseBar = "EclipseBar",
		HallDj = "HallDj",
		Host = "Host",
		VipHost = "VipHost",
		Security = "Security",
		CoatCheck = "CoatCheck",
	}),
	Area = table.freeze({ Eclipse = "Eclipse", Umbra = "Umbra", Terrace = "Terrace" }),
	Zone = table.freeze({ Eclipse = "Eclipse" }), -- the sound zone (a Kit.Sound.Playlists key) whose track changes count as songs
	Stat = table.freeze({
		PerfectPieces = "perfectPieces",
		PerfectDishes = "perfectDishes",
		NightsOut = "nightsOut",
		PhotoTaken = "PhotoTaken",
		SkyGardenNights = "skyGardenNights",
	}),
	Currency = table.freeze({ Moon = "Moon", Robux = "Robux" }),
	Rank = table.freeze({ New = "NEW", Crew = "CREW", Senior = "SENIOR", Lead = "LEAD" }),
	Set = table.freeze({ Unbroken = "unbroken", All = "all" }),
	Title = table.freeze({ Local = "title_local" }),
	Need = table.freeze({
		MoonGift = "MoonGift",
		Unavailable = "Unavailable",
		UmbraFound = "UmbraFound",
		Roles = "Roles",
		ManyRoles = "ManyRoles",
		MissingCard = "MissingCard",
		RankNear = "RankNear",
	}),
	Tonight = table.freeze({
		Meals = "TonightMeals",
		Perfect = "TonightPerfect",
		ToastThree = "TonightToastThree",
		UmbraMeal = "TonightUmbraMeal",
		TerraceMeal = "TonightTerraceMeal",
		Carry = "TonightCarry",
		Seat = "TonightSeat",
		Coats = "TonightCoats",
		Wave = "TonightWave",
		Welcome = "TonightWelcome",
		Mix = "TonightMix",
		Cook = "TonightCook",
		Call = "TonightCall",
		Play = "TonightPlay",
		Feed = "TonightFeed",
		Photo = "TonightPhoto",
		SkyGarden = "TonightSkyGarden",
		Star = "TonightStar",
		Gift = "TonightGift",
		Dance = "TonightDance",
	}),
	Week = table.freeze({
		Shifts = "WeekShifts",
		Roles = "WeekRoles",
		Meals = "WeekMeals",
		Venues = "WeekVenues",
		Card = "WeekCard",
		Rank = "WeekRank",
		PerfectDishes = "WeekPerfectDishes",
		Set = "WeekSet",
	}),
	Flight = table.freeze({
		FirstFlight = "FirstFlight",
		RooftopLanding = "RooftopLanding",
		CarriedFive = "CarriedFive",
	}),
	First = table.freeze({
		Order = "Order",
		Meal = "Meal",
		Toast = "Toast",
		Buy = "Buy",
		Shift = "Shift",
		Eclipse = "Eclipse",
	}),
	-- the reward id patterns, string.format'd with the period and the part
	RewardId = table.freeze({
		Slot = "tonight:%d:%s",
		TonightAll = "tonight:%d:all",
		Week = "week:%d:%d",
		WeekAll = "week:%d:all",
		First = "first:%s",
		FirstAll = "first:all",
		Nights = "nights:%d",
		Set = "set:%s",
		Flight = "flight:%s",
	}),
})

export type Names = typeof(GoalsNames)

return GoalsNames
