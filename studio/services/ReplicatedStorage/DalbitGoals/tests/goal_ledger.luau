--!strict
-- Pure acceptance, migration and replay. Run from the repo root:
-- python3 -B studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitGoals/tests/goal_ledger.luau kit studio/npc/tests/kit.luau
local kit, stubs = ...
local Kit = require("../../../../npc/tests/kitload").load(kit, stubs, require("../../../../build/Plan"))
local Ledger = require("../GoalLedger")
local Decode = require("../GoalDecode")
local C = require("../GoalsConfig")
local N = require("../GoalsNames")
local P = require("../../DalbitProfile/ProfileRules")
local Kinds = require("../../DalbitProfile/ProfileKinds")
local Sections = require("../../DalbitProfile/ProfileSections")
local R = P.new(Kit.Profile, require("../../../../build/Catalogue"), Kit.Celeb.Stars)
local S, D, K = N.Slot, N.Tonight, N.Kind
local DAY = Kit.Profile.DaySeconds
local function input(token: string, kind: string?, offset: number?): Ledger.Input
	return {
		token = token,
		context = {
			now = (20813 + (offset or 0)) * DAY,
			daySeconds = DAY,
			seed = 13,
			roles = { N.Role.Host, N.Role.Server },
			umbraFound = false,
			missingCard = false,
			canGiftMoon = false,
		},
		event = if kind ~= nil then { kind = kind, delta = 1 } else nil,
		meals = 1,
		nights = 0,
		album = {},
		sets = {},
		flightStats = Kit.Profile.SkyCounters,
	}
end
type Section = Decode.Section
local function apply(section: Section?, op: Ledger.Operation): (Section, number)
	local before = Sections.copy(section)
	local page, awards = Ledger.apply(section, op)
	assert(Sections.equal(before, section), "mutated previous value")
	local p = P.fresh()
	p.sections[Ledger.name] = page
	local raw = P.encode(p, R)
	local nextPage = P.decode(raw, R).sections[Ledger.name]
	assert(Sections.equal(nextPage, page), "section lost during profile round trip")
	local total = 0
	for _, r in awards do
		total += r.points
	end
	return Decode.read(nextPage), total
end
local function weekly(page: Section, id: string)
	for _, row in page.state.week.goals do
		if row.id == id then
			return row
		end
	end
	error("missing weekly goal " .. id)
end
local seed = apply(nil, Ledger.bind(nil, input("seed")))
local meal = input("one", K.Meal)
local a = Ledger.bind(seed, meal)
assert(table.isfrozen(a) and table.isfrozen(a.context.roles) and table.isfrozen(a.daily[S.Table][1]), "immutable input")
local first = apply(seed, a)
local repeatMeal, pay = apply(first, a)
assert(Sections.equal(first, repeatMeal) and pay == 0, "partial replay")
local second = Ledger.bind(seed, input("two", K.Meal))
local completed, earned = apply(first, second)
assert(earned == C.Points.Tonight and weekly(completed, N.Week.Meals).have == 2, "independent writers")
local retry, paid = apply(completed, second)
assert(Sections.equal(retry, completed) and paid == 0, "complete replay")
local work = input("work", K.Job)
work.event = { kind = K.Job, role = N.Role.Server, delta = C.Tonight[D.Carry].need }
local dance = input("dance", K.Song)
dance.event = { kind = K.Song, delta = C.Tonight[D.Dance].need }
local night = apply(completed, Ledger.bind(seed, dance))
local all, bonus = apply(night, Ledger.bind(seed, work))
assert(all.state.tonight.allPaid and bonus == C.Points.Tonight + C.Points.TonightAll, "combined daily bonus")
local swap = input("swap")
swap.swap = S.Table
local replacement = Ledger.bind(seed, swap)
local changed = apply(first, replacement)
local late = apply(changed, second)
assert(late.state.tonight.slots[S.Table].swapped and weekly(late, N.Week.Meals).have == 2, "swap preserves weekly")
assert(Sections.equal(completed, (apply(completed, replacement))), "completed row survives swap")
local tomorrow = apply(seed, Ledger.bind(seed, input("next", nil, 1)))
local stale = apply(tomorrow, a)
assert(
	stale.state.tonight.day == tomorrow.state.tonight.day and weekly(stale, N.Week.Meals).have == 1,
	"same week only"
)
local nextWeek = apply(stale, Ledger.bind(stale, input("week", nil, C.Day.WeekDays)))
assert(Sections.equal(nextWeek, (apply(nextWeek, a))), "no week rollback")
local venue = input("visit", K.Enter)
venue.event = { kind = K.Enter, delta = 1, area = N.Area.Eclipse }
local visit = Ledger.bind(seed, venue)
local visited = apply(seed, visit)
assert(Sections.equal(visited, (apply(visited, visit))), "distinct replay")
assert(Sections.equal(tomorrow, (apply(tomorrow, visit))), "old venue day")
print("PASS frozen inputs, replay, bonus, swap, distinct and independent periods")
local raw: any = { state = Sections.copy(first.state), other = { unknown = true } }
local evidence = string.lower(Kinds.Kind.Fixed)
	.. ":"
	.. string.format(N.RewardId.Slot, first.state.tonight.day, S.Table)
local known = Ledger.prepare(raw, { [evidence] = true })
local restored = Ledger.prepare(known, {})
local repaired, zero = apply(restored, second)
assert(repaired.state.tonight.slots[S.Table].done and zero == 0, "retained grant then eviction")
local migrated = Ledger.prepare(raw, {})
local unknown, once = apply(migrated, second)
assert(once == C.Points.Tonight and (Sections.copy(unknown)).other.unknown, "legacy ambiguous completion and siblings")
for _, mutate in
	{
		function(t: any)
			t.state.v += 1
		end,
		function(t: any)
			t.state.week.goals[1].id = "removed"
		end,
		function(t: any)
			t.state.tonight.slots[S.Table].done = true
		end,
		function(t: any)
			t.state.week.goals[1].have = -1
		end,
		function(t: any)
			t.purchases = { receipt = 1 }
		end,
		function(t: any)
			t.goalLedgerVersion = Decode.Version + 1
		end,
	}
do
	local bad = Sections.copy(raw)
	mutate(bad)
	assert(not pcall(Decode.read, bad), "unsafe import accepted")
end
for _, delta in { 0, -1, 0.5, math.huge, 0 / 0 } do
	local invalid = input("invalid")
	invalid.event = { kind = K.Meal, delta = delta }
	assert(not pcall(Ledger.bind, seed, invalid), "invalid progress accepted")
end
print("PASS migration, unknown sibling, invalid schema and amounts")
local fresh = input("fresh")
fresh.meals = 0
local newcomer = apply(nil, Ledger.bind(nil, fresh))
local buy = input("buy")
buy.event = { kind = K.Purchase, delta = 1, currency = N.Currency.Moon }
buy.paymentId = "receipt"
local purchased, stepPay = apply(newcomer, Ledger.bind(newcomer, buy))
assert(stepPay == C.Points.Step and purchased.purchases.receipt, "purchase acknowledgment")
buy.token = "replayed"
local replay, none = apply(purchased, Ledger.bind(purchased, buy))
assert(none == 0 and Sections.equal(replay, purchased), "purchase replay")
local achieve = input("lifetime")
achieve.hide = true
achieve.nights = C.Nights[1].nights
achieve.sets[N.Set.Unbroken] = { "card" }
achieve.album = { "card" }
achieve.event = { kind = K.Stat, stat = Kit.Profile.SkyCounters[N.Flight.FirstFlight], delta = 1 }
local progress, total = apply(purchased, Ledger.bind(purchased, achieve))
assert(total == C.Nights[1].points + C.Points.Set[N.Set.Unbroken] + C.Points.Step, "milestone, set, flight")
local ended = apply(progress, Ledger.bind(newcomer, input("later", nil, C.Day.WeekDays)))
assert(
	ended.hidden
		and ended.flight[N.Flight.FirstFlight]
		and ended.state.milestones.nights == achieve.nights
		and ended.purchases.receipt,
	"lifetime evidence"
)
print("PASS purchase replay, FIRST NIGHT, milestone, set, flight and hidden")
