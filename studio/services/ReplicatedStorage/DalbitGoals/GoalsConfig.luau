--!strict
-- GoalsConfig: every number and word of the retention rules, and the goal definitions. Pure data. Names come from
-- GoalsNames and WorkNames. ReplicatedStorage.DalbitGoals.GoalsConfig.
--
-- A goal definition (Def): words (the row's words), need (the count), kinds (the event kinds that advance it), and
-- optionally stat (a Stat or Job counter key), hintChips (station ids for WORK only), area, roles (any of these; empty or absent means any role; an event must carry one), drawRoles (the same
-- for the draw only, with requires = Roles: the goal is offered with one of them usable, and its events need no role), minCount (a Toast's
-- people), gift and currency (a Purchase's), distinct ("role" or "area": count different values), perDay (the distinct
-- values reset each UTC day), requires (a Need the context must meet), either (offered only as one of two goals in a slot).
-- TONIGHT's dance goal counts Song events: the runtime (GoalsDance, GoalsDanceWatch) makes one for each ECLIPSE track change
-- during which the player's character had EmoteNames.State.DancingAttribute true while the player was in ECLIPSE (their
-- last area entry, Enter or Visit).
local Work = require("../DalbitWork/WorkNames")
local N = require("./GoalsNames")

export type Def = {
	words: string,
	need: number,
	kinds: { string },
	stat: string?,
	area: string?,
	roles: { string }?,
	drawRoles: { string }?,
	hintChips: { string }?,
	minCount: number?,
	gift: boolean?,
	currency: string?,
	distinct: string?,
	perDay: boolean?,
	requires: string?,
	either: boolean?,
}

-- the optional fields of a Def, passed to def()
export type Extra = {
	stat: string?,
	area: string?,
	roles: { string }?,
	drawRoles: { string }?,
	hintChips: { string }?,
	minCount: number?,
	gift: boolean?,
	currency: string?,
	distinct: string?,
	perDay: boolean?,
	requires: string?,
	either: boolean?,
}

local T, W, F = N.Tonight, N.Week, N.First
local K = N.Kind
local R = N.Role
local carryRoles = { R.Server, R.LowerServer, R.Runner }

local function def(words: string, need: number, kinds: { string }, extra: Extra?): Def
	local d: Def = { words = words, need = need, kinds = kinds }
	if extra ~= nil then
		d.stat = extra.stat
		d.area = extra.area
		d.roles = extra.roles
		d.drawRoles = extra.drawRoles
		d.hintChips = extra.hintChips
		d.minCount = extra.minCount
		d.gift = extra.gift
		d.currency = extra.currency
		d.distinct = extra.distinct
		d.perDay = extra.perDay
		d.requires = extra.requires
		d.either = extra.either
	end
	return d
end

local GoalsConfig = {
	Day = { WeekDays = 7, WeekOffsetDays = 3 }, -- day 0 (1970-01-01) is a Thursday: Monday is day 4
	Version = 1,
	Labels = { Draw = "draw", Swap = "swap", Drop = "drop" }, -- the hash's labels: a swap and a draw never share a roll
	SeedMul = 65599,
	SeedMod = 4294967296,
	Points = {
		Step = 25,
		FirstAll = 50,
		Tonight = 20,
		TonightAll = 20,
		Week = 40,
		WeekAll = 100,
		Set = { [N.Set.Unbroken] = 150, [N.Set.All] = 300 },
	},
	-- the sky car's one-time goals (FlightRules): each pays Points.Step once, with its words on the toast, and draws no row
	Flight = {
		Order = { N.Flight.FirstFlight, N.Flight.RooftopLanding, N.Flight.CarriedFive },
		Goals = {
			[N.Flight.FirstFlight] = { id = "SkyCarFirstFlight", words = "FIRST FLIGHT" },
			[N.Flight.RooftopLanding] = { id = "SkyCarRooftop", words = "LAND ON A ROOFTOP" },
			[N.Flight.CarriedFive] = { id = "SkyCarCarryFive", words = "CARRY FIVE FRIENDS" },
		},
	},
	Friends = { Id = "friends:%s", Points = 10, Word = "WITH FRIENDS" }, -- a play grant (multiplied), once a meal
	-- the goal event kind each ProfileApi grant kind becomes (Daily is absent: it only moves NIGHTS OUT)
	GrantEvents = {
		[N.Grant.Meal] = K.Meal,
		[N.Grant.Toast] = K.Toast,
		[N.Grant.Job] = K.Job,
		[N.Grant.Shift] = K.Shift,
		[N.Grant.Visit] = K.Visit,
		[N.Grant.Enter] = K.Enter,
		[N.Grant.Celeb] = K.Celeb,
		[N.Grant.Card] = K.Card,
		[N.Grant.Order] = K.Order,
		[N.Grant.Rank] = K.Rank,
	},
	SetGroups = { [N.Set.Unbroken] = "UNBROKEN" }, -- the set's Kit.Celeb.Groups key; the All set is every Kit.Celeb.Stars id
	Request = { Gap = 0.5 }, -- seconds between a player's requests of one action
	WeekGoals = 5,
	RankWithinShifts = 3,
	MinRoles = 2,
	Nights = {
		{ nights = 3, points = 50 },
		{ nights = 7, points = 100 },
		{ nights = 14, points = 150 },
		{ nights = 30, points = 300 },
	},
	Words = {
		Goal = "GOAL",
		First = "FIRST NIGHT",
		NightsOut = "NIGHTS OUT",
		Set = "SET",
		Tonight = "TONIGHT",
		Week = "THIS WEEK",
		NightsRow = "%d NIGHTS OUT",
		EitherJoin = " OR ",
		Done = "DONE",
		Swap = "SWAP",
		Invite = "INVITE",
		Hide = "HIDE",
		Pill = "%s %d/%d: %s", -- FIRST NIGHT, the steps done, the steps, the next step's words
		WorkText = "%s  %d / %d", -- the open work goal's words, have, need
		Count = "%d / %d",
		ValueJoin = "  ", -- between a row's count and its MOON
		InviteRow = "BRING A FRIEND",
		Bonus = { -- each section's all-done bonus words
			[N.Section.First] = "ALL SIX",
			[N.Section.Tonight] = "ALL THREE",
			[N.Section.Week] = "ALL FIVE",
		},
		Moon = "+%d MOON",
		SetRow = { [N.Set.Unbroken] = "ALL FIVE UNBROKEN CARDS", [N.Set.All] = "ALL ELEVEN CARDS" },
	},
	SlotOrder = { N.Slot.Table, N.Slot.Work, N.Slot.Night },
	Pools = {
		[N.Slot.Table] = { T.Meals, T.Perfect, T.ToastThree, T.UmbraMeal, T.TerraceMeal },
		[N.Slot.Work] = { T.Carry, T.Seat, T.Coats, T.Wave, T.Welcome, T.Mix, T.Cook, T.Call, T.Play, T.Feed },
		[N.Slot.Night] = { T.Photo, T.SkyGarden, T.Star, T.Gift, T.Dance },
	},
	Tonight = {
		[T.Meals] = def("EAT 2 MEALS", 2, { K.Meal }),
		[T.Perfect] = def("GRILL 6 PIECES PERFECTLY", 6, { K.Stat }, { stat = N.Stat.PerfectPieces }),
		[T.ToastThree] = def("TOAST WITH 3 PEOPLE", 1, { K.Toast }, { minCount = 3 }),
		[T.UmbraMeal] = def("EAT IN UMBRA", 1, { K.Meal }, { area = N.Area.Umbra, requires = N.Need.UmbraFound }),
		[T.TerraceMeal] = def("EAT ON THE TERRACE", 1, { K.Meal }, { area = N.Area.Terrace }),
		[T.Carry] = def("CARRY 8 TRAYS", 8, { K.Job }, { roles = carryRoles, requires = N.Need.Roles }),
		[T.Seat] = def("SEAT 4 PARTIES", 4, { K.Job }, { roles = { R.Host }, requires = N.Need.Roles }),
		[T.Coats] = def("TAKE 6 COATS", 6, { K.Job }, { roles = { R.CoatCheck }, requires = N.Need.Roles }),
		[T.Wave] = def("WAVE IN 6 GROUPS", 6, { K.Job }, { roles = { R.Security }, requires = N.Need.Roles }),
		[T.Welcome] = def("WELCOME 6 GUESTS", 6, { K.Job }, { roles = { R.VipHost }, requires = N.Need.Roles }),
		[T.Mix] = def("MIX 6 DRINKS", 6, { K.Job }, {
			roles = { R.Bartender },
			stat = Work.JobStat.Mix,
			hintChips = { R.GlassBar, R.UmbraBar, R.Cart, R.EclipseBar },
			requires = N.Need.Roles,
		}),
		[T.Cook] = def("COOK 6 DISHES", 6, { K.Job }, { roles = { R.Cook }, requires = N.Need.Roles }),
		[T.Call] = def("CALL 8 PLATES", 8, { K.Job }, { roles = { R.Pass }, requires = N.Need.Roles }),
		[T.Play] = def(
			"PLAY 3 TRACKS",
			3,
			{ K.Job },
			{ roles = { R.Dj }, stat = Work.JobStat.Decks, hintChips = { R.HallDj }, requires = N.Need.Roles }
		),
		[T.Feed] = def(
			"FEED A PLAYER",
			1,
			{ K.Delivery },
			{ drawRoles = table.clone(carryRoles), requires = N.Need.Roles }
		),
		-- Completed saved rows still display Photo. No server event verifies it.
		[T.Photo] = def("TAKE A PHOTO", 1, {}, { requires = N.Need.Unavailable }),
		[T.SkyGarden] = def("SEE THE SKY GARDEN AT NIGHT", 1, { K.Stat }, { stat = N.Stat.SkyGardenNights }),
		[T.Star] = def("MEET A STAR", 1, { K.Celeb }, { either = true }),
		[T.Gift] = def(
			"GIFT SOMEONE",
			1,
			{ K.Purchase },
			{ gift = true, currency = N.Currency.Moon, requires = N.Need.MoonGift }
		),
		[T.Dance] = def("DANCE IN ECLIPSE FOR 2 SONGS", 2, { K.Song }),
	},
	WeekOrder = { W.Shifts, W.Roles, W.Meals, W.Venues, W.Card, W.Rank, W.PerfectDishes, W.Set },
	Week = {
		[W.Shifts] = def("WORK 3 SHIFTS", 3, { K.Shift }),
		[W.Roles] = def("WORK 2 DIFFERENT ROLES", 2, { K.Shift }, { distinct = "role", requires = N.Need.ManyRoles }),
		[W.Meals] = def("EAT 6 MEALS", 6, { K.Meal }),
		[W.Venues] = def("VISIT 4 VENUES IN ONE NIGHT", 4, { K.Visit, K.Enter }, { distinct = "area", perDay = true }),
		[W.Card] = def("COLLECT A NEW PHOTOCARD", 1, { K.Card }, { requires = N.Need.MissingCard }),
		[W.Rank] = def("REACH A NEW RANK", 1, { K.Rank }, { requires = N.Need.RankNear }),
		-- a set rated GOOD or better (MixSession); drawn only when the DJ role is usable
		[W.Set] = def("PLAY A GOOD SET", 1, { K.Set }, { drawRoles = { R.Dj }, requires = N.Need.Roles }),
		[W.PerfectDishes] = def(
			"COOK 3 PERFECT DISHES",
			3,
			{ K.Stat },
			{ stat = N.Stat.PerfectDishes, drawRoles = { R.Cook }, requires = N.Need.Roles }
		),
	},
	FirstOrder = { F.Order, F.Meal, F.Toast, F.Buy, F.Shift, F.Eclipse },
	First = {
		[F.Order] = def("SIT AND ORDER", 1, { K.Order, K.Meal }), -- an accepted tablet order counts; a meal also counts
		[F.Meal] = def("EAT A MEAL", 1, { K.Meal }),
		[F.Toast] = def("RAISE A TOAST", 1, { K.Toast }),
		[F.Buy] = def("BUY YOUR FIRST ITEM", 1, { K.Purchase }, { currency = N.Currency.Moon }),
		[F.Shift] = def("WORK YOUR FIRST SHIFT", 1, { K.Shift }),
		[F.Eclipse] = def("FIND ECLIPSE", 1, { K.Visit, K.Enter }, { area = N.Area.Eclipse }),
	},
}

local function freezeDeep(t: any): any
	for _, v in t do
		if type(v) == "table" then
			freezeDeep(v)
		end
	end
	return table.freeze(t)
end

return freezeDeep(GoalsConfig) :: typeof(GoalsConfig)
