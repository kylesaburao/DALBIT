--!strict
-- ProfileKinds: the names of the profile's grant kinds and which of them the play multiplier applies to. Pure Luau, no
-- Roblox API; the one place a kind's name is written, shared by ProfileRules (the ledger's kinds), ProfileMultiplier,
-- the profile server's grants and ProfileApi (which publishes them as ProfileApi.Kind).
--
--   ProfileKinds.Kind        every kind a grant, a purchase or a store entry can have
--   ProfileKinds.Stat        the stat names ProfileApi.read reports and the hooks count: Meals, NightsOut, PerfectPieces
--   ProfileKinds.Multiplied  { [kind]: true } the kinds earned by play: the multiplier applies to their points (MEAL,
--                            TOAST, JOB, SHIFT, VISIT, DAILY, CELEB, CARD, UMBRA, CHEF, TEAM and PLAY, the grants
--                            another system makes through ProfileApi.grantPlay)
--   ProfileKinds.Silent      { [kind]: true } the kinds that are the profile's own bookkeeping: they are not published
--                            as grants (ProfileApi.granted)
-- Never multiplied: Fixed (goal rewards, FIRST NIGHT, rank-ups, set rewards, NIGHTS OUT milestones), Pack, Gift,
-- GiftReceived, Refund and the welcome; Spill's debit is a price, never scaled.
-- Owner: ProfileRules. Offline test: tests/profile_multiplier.luau.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileKinds. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileKinds.luau.
local ProfileKinds = {}

ProfileKinds.Kind = table.freeze({
	Meal = "Meal",
	Toast = "Toast",
	Job = "Job",
	Shift = "Shift",
	Visit = "Visit",
	Enter = "Enter",
	Daily = "Daily",
	Celeb = "Celeb",
	Card = "Card",
	Umbra = "Umbra",
	Chef = "Chef",
	Spill = "Spill",
	Team = "Team",
	Play = "Play",
	Fixed = "Fixed",
	Order = "Order",
	Rank = "Rank",
	Unlock = "Unlock",
	Title = "Title",
	Buy = "Buy",
	Gift = "Gift",
	Gifted = "Gifted",
	GiftReceived = "GiftReceived",
	Refund = "Refund",
	Owed = "Owed",
	OwedSent = "OwedSent",
	GiftDone = "GiftDone",
	Pack = "Pack",
	Premium = "Premium",
	Moment = "Moment",
	MomentDone = "MomentDone",
	Receipt = "Receipt",
	Intent = "Intent",
	Section = "Section",
})

-- the counted stats ProfileApi.read reports (Kit.Profile.Counters' names)
ProfileKinds.Stat = table.freeze({ Meals = "meals", NightsOut = "nightsOut", PerfectPieces = "perfectPieces" })

local K = ProfileKinds.Kind

ProfileKinds.Multiplied = table.freeze({
	[K.Meal] = true,
	[K.Toast] = true,
	[K.Job] = true,
	[K.Shift] = true,
	[K.Visit] = true,
	[K.Daily] = true,
	[K.Celeb] = true,
	[K.Card] = true,
	[K.Umbra] = true,
	[K.Chef] = true,
	[K.Team] = true,
	[K.Play] = true,
})

ProfileKinds.Silent = table.freeze({
	[K.Receipt] = true,
	[K.Intent] = true,
	[K.MomentDone] = true,
	[K.Moment] = true,
	[K.Section] = true,
	[K.Owed] = true,
	[K.OwedSent] = true,
	[K.GiftDone] = true,
})

return table.freeze(ProfileKinds)
