--!strict
-- GoalRules: TONIGHT (three goals a UTC day, one per pool, one free SWAP per slot) and THIS WEEK (five goals, Monday
-- 00:00 UTC), and the view of every section. Pure Luau on plain values, no Roblox API: the clock and the player's
-- context are passed in. ReplicatedStorage.DalbitGoals.GoalRules. Values: GoalsConfig; names: GoalsNames.
--
-- Context (Ctx), read by the runtime from the profile and Kit and passed in:
--   now, daySeconds (Kit.Profile.DaySeconds), seed (the player's id: draws are a seeded hash per player and period, no
--   Random), roles (the usable work role ids), umbraFound, canGiftMoon (a working MOON gift route), missingCard (a photocard is still missing), nextRank and
--   shiftsToRank (the next rank and the shifts to reach it; nil at the top rank).
--
--   GoalRules.dayKey(now, daySeconds) -> number, GoalRules.weekKey(now, daySeconds) -> number
--   GoalRules.ensure(state?, now, ctx) -> State   a new state, or the state with TONIGHT drawn afresh on a new day and
--                                                 THIS WEEK on a new week (mutates and returns it)
--   GoalRules.apply(state, event, ctx, targets?) -> (State, {Reward})   advances unfinished goals in targets (default all); a reward for each goal
--                                                 just done and, once a day or week, for all of them
--   GoalRules.swap(state, slot, now, ctx) -> (State, boolean)   replaces an unfinished slot's goal, once a slot a day
--   GoalRules.view(state) -> View                 TONIGHT day and sections of rows { words, have, need, points, done, slot?, swap? }
-- The state is JSON-safe: { v, first: FirstNight state?, milestones, tonight: { day, slots, allPaid }, week: { week,
-- goals (an array), allPaid } }. A slot is { goals (one entry, or two for an either-goal), done, swapped }.
local FirstNightRules = require("./FirstNightRules")
local GoalMatch = require("./GoalMatch")
local GoalsConfig = require("./GoalsConfig")
local GoalsNames = require("./GoalsNames")
local MilestoneRules = require("./MilestoneRules")

export type Ctx = {
	now: number,
	daySeconds: number,
	seed: number,
	roles: { string },
	umbraFound: boolean,
	missingCard: boolean,
	canGiftMoon: boolean,
	nextRank: string?,
	shiftsToRank: number?,
}
export type Reward = { id: string, points: number, word: string }
export type Slot = { goals: { GoalMatch.Entry }, done: boolean, swapped: boolean }
export type State = {
	v: number,
	first: FirstNightRules.State?,
	milestones: MilestoneRules.State,
	tonight: { day: number, slots: { [string]: Slot }, allPaid: boolean },
	week: { week: number, goals: { GoalMatch.Entry }, allPaid: boolean },
}
export type Row = GoalMatch.Row
export type Section = { id: string, words: string, rows: { Row }, bonus: number? }
export type View = { day: number, sections: { Section } }

local GoalRules = {}

function GoalRules.dayKey(now: number, daySeconds: number): number
	return math.floor(now / daySeconds)
end

function GoalRules.weekKey(now: number, daySeconds: number): number
	return math.floor((GoalRules.dayKey(now, daySeconds) + GoalsConfig.Day.WeekOffsetDays) / GoalsConfig.Day.WeekDays)
end

-- a deterministic integer from the seed, the period and a label (a polynomial hash kept inside a double's exact range)
local function hash(seed: number, period: number, label: string): number
	local text = string.format("%d:%d:%s", seed, period, label)
	local h = 0
	for i = 1, #text do
		h = (h * GoalsConfig.SeedMul + string.byte(text, i)) % GoalsConfig.SeedMod
	end
	return h
end

local function qualifies(def: GoalsConfig.Def, ctx: Ctx): boolean
	local need = def.requires
	if need == nil then
		return true
	elseif need == GoalsNames.Need.Unavailable then
		return false
	elseif need == GoalsNames.Need.MoonGift then
		return ctx.canGiftMoon == true
	elseif need == GoalsNames.Need.UmbraFound then
		return ctx.umbraFound
	elseif need == GoalsNames.Need.Roles then
		local roles: { string }? = if def.drawRoles ~= nil then def.drawRoles else def.roles
		if roles == nil or #roles == 0 then
			return #ctx.roles > 0
		end
		for _, role in roles do
			if GoalMatch.contains(ctx.roles, role) then
				return true
			end
		end
		return false
	elseif need == GoalsNames.Need.ManyRoles then
		return #ctx.roles >= GoalsConfig.MinRoles
	elseif need == GoalsNames.Need.MissingCard then
		return ctx.missingCard
	elseif need == GoalsNames.Need.RankNear then
		return ctx.nextRank ~= nil and ctx.shiftsToRank ~= nil and ctx.shiftsToRank <= GoalsConfig.RankWithinShifts
	end
	warn(`[GoalRules] unknown need {need}: goal not drawn`)
	return false
end

-- the goals of a pool the context allows, minus the excluded ids, and minus either-goals when plain is set
local function candidates(
	pool: { string },
	defs: { [string]: GoalsConfig.Def },
	ctx: Ctx,
	skip: { string },
	plain: boolean
): { string }
	local out: { string } = {}
	for _, id in pool do
		local def = defs[id]
		if not GoalMatch.contains(skip, id) and qualifies(def, ctx) and not (plain and def.either == true) then
			table.insert(out, id)
		end
	end
	return out
end

local function partner(
	name: string,
	ctx: Ctx,
	day: number,
	label: string,
	skip: { string },
	id: string
): GoalMatch.Entry?
	local plain = candidates(GoalsConfig.Pools[name], GoalsConfig.Tonight, ctx, skip, true)
	if #plain == 0 then
		return nil
	end
	return GoalMatch.newEntry(plain[hash(ctx.seed, day, label .. name .. id) % #plain + 1])
end

local function drawSlot(slotName: string, ctx: Ctx, day: number, label: string, skip: { string }): { GoalMatch.Entry }?
	local list = candidates(GoalsConfig.Pools[slotName], GoalsConfig.Tonight, ctx, skip, false)
	if #list == 0 then
		return nil
	end
	local id = list[hash(ctx.seed, day, label .. slotName) % #list + 1]
	local goals = { GoalMatch.newEntry(id) }
	if GoalsConfig.Tonight[id].either == true then
		local other = partner(slotName, ctx, day, label, skip, id)
		if other == nil then
			return nil -- never offer an either-goal alone
		end
		table.insert(goals, other)
	end
	return goals
end

local function drawTonight(day: number, ctx: Ctx): { day: number, slots: { [string]: Slot }, allPaid: boolean }
	local slots: { [string]: Slot } = {}
	for _, name in GoalsConfig.SlotOrder do
		local goals = drawSlot(name, ctx, day, GoalsConfig.Labels.Draw, {})
		if goals ~= nil then
			slots[name] = { goals = goals, done = false, swapped = false }
		end
	end
	return { day = day, slots = slots, allPaid = false }
end

local function drawWeek(week: number, ctx: Ctx): { week: number, goals: { GoalMatch.Entry }, allPaid: boolean }
	local ids = candidates(GoalsConfig.WeekOrder, GoalsConfig.Week, ctx, {}, false)
	while #ids > GoalsConfig.WeekGoals do
		table.remove(ids, hash(ctx.seed, week, GoalsConfig.Labels.Drop .. #ids) % #ids + 1)
	end
	local goals: { GoalMatch.Entry } = {}
	for _, id in ids do
		table.insert(goals, GoalMatch.newEntry(id))
	end
	return { week = week, goals = goals, allPaid = false }
end

-- Keep valid entries in place, including their progress. A missing partner for an
-- either-goal must be a plain choice. Repair never consumes or restores a swap.
local function repairNight(slot: Slot?, day: number, ctx: Ctx)
	if slot == nil or slot.done then
		return
	end
	local name = GoalsNames.Slot.Night
	local valid = slot.goals
	for i = #valid, 1, -1 do
		local definition = GoalsConfig.Tonight[valid[i].id]
		if definition == nil or not qualifies(definition, ctx) then
			table.remove(valid, i)
		end
	end
	local label = if slot.swapped then GoalsConfig.Labels.Swap else GoalsConfig.Labels.Draw
	if #valid == 0 then
		slot.goals = assert(drawSlot(name, ctx, day, label, {}), "NIGHT requires a reachable goal")
	elseif #valid == 1 and GoalsConfig.Tonight[valid[1].id].either == true then
		local other = assert(partner(name, ctx, day, label, {}, valid[1].id), "NIGHT requires a plain goal")
		table.insert(valid, other)
	end
end

function GoalRules.ensure(state: State?, now: number, ctx: Ctx): State
	local day, week = GoalRules.dayKey(now, ctx.daySeconds), GoalRules.weekKey(now, ctx.daySeconds)
	local s: State
	if state == nil then
		s = {
			v = GoalsConfig.Version,
			milestones = MilestoneRules.new(),
			tonight = drawTonight(day, ctx),
			week = drawWeek(week, ctx),
		}
		return s
	end
	if state.tonight.day ~= day then
		state.tonight = drawTonight(day, ctx)
	else
		repairNight(state.tonight.slots[GoalsNames.Slot.Night], day, ctx)
	end
	if state.week.week ~= week then
		state.week = drawWeek(week, ctx)
	end
	return state
end

type Targets = { [GoalMatch.Entry]: boolean }

local function applyTonight(state: State, event: GoalMatch.Event, day: number, rewards: { Reward }, targets: Targets?)
	local tonight = state.tonight
	local allDone = true
	for _, name in GoalsConfig.SlotOrder do
		local slot = tonight.slots[name]
		if slot ~= nil and not slot.done then
			for _, entry in slot.goals do
				if
					(targets == nil or targets[entry] == true)
					and GoalMatch.advance(entry, GoalsConfig.Tonight[entry.id], event, day)
				then
					slot.done = true
					table.insert(rewards, {
						id = string.format(GoalsNames.RewardId.Slot, tonight.day, name),
						points = GoalsConfig.Points.Tonight,
						word = GoalsConfig.Words.Goal,
					})
					break
				end
			end
		end
		if slot ~= nil and not slot.done then
			allDone = false
		end
	end
	if allDone and not tonight.allPaid and next(tonight.slots) ~= nil then
		tonight.allPaid = true
		table.insert(rewards, {
			id = string.format(GoalsNames.RewardId.TonightAll, tonight.day),
			points = GoalsConfig.Points.TonightAll,
			word = GoalsConfig.Words.Goal,
		})
	end
end

local function applyWeek(state: State, event: GoalMatch.Event, day: number, rewards: { Reward }, targets: Targets?)
	local week = state.week
	local allDone = true
	for n, entry in week.goals do
		if
			(targets == nil or targets[entry] == true)
			and GoalMatch.advance(entry, GoalsConfig.Week[entry.id], event, day)
		then
			table.insert(rewards, {
				id = string.format(GoalsNames.RewardId.Week, week.week, n),
				points = GoalsConfig.Points.Week,
				word = GoalsConfig.Words.Goal,
			})
		end
		if not entry.done then
			allDone = false
		end
	end
	if allDone and not week.allPaid and #week.goals > 0 then
		week.allPaid = true
		table.insert(rewards, {
			id = string.format(GoalsNames.RewardId.WeekAll, week.week),
			points = GoalsConfig.Points.WeekAll,
			word = GoalsConfig.Words.Goal,
		})
	end
end

function GoalRules.apply(state: State, event: GoalMatch.Event, ctx: Ctx, targets: Targets?): (State, { Reward })
	local rewards: { Reward } = {}
	local day = GoalRules.dayKey(ctx.now, ctx.daySeconds)
	applyTonight(state, event, day, rewards, targets)
	applyWeek(state, event, day, rewards, targets)
	return state, rewards
end

function GoalRules.swap(state: State, slotName: string, now: number, ctx: Ctx): (State, boolean)
	GoalRules.ensure(state, now, ctx)
	local slot = state.tonight.slots[slotName]
	if slot == nil or slot.done or slot.swapped then
		return state, false
	end
	local skip: { string } = {}
	for _, entry in slot.goals do
		table.insert(skip, entry.id)
	end
	local goals = drawSlot(slotName, ctx, state.tonight.day, GoalsConfig.Labels.Swap, skip)
	if goals == nil then
		return state, false
	end
	slot.goals, slot.swapped = goals, true
	return state, true
end

local function slotRow(name: string, slot: Slot): Row
	local best = slot.goals[1]
	local words: { string } = {}
	for _, entry in slot.goals do
		table.insert(words, GoalsConfig.Tonight[entry.id].words)
		if entry.have > best.have then
			best = entry
		end
	end
	return {
		words = table.concat(words, GoalsConfig.Words.EitherJoin),
		have = best.have,
		need = GoalsConfig.Tonight[best.id].need,
		points = GoalsConfig.Points.Tonight,
		done = slot.done,
		slot = name,
		swap = not slot.done and not slot.swapped,
	}
end

local function tonightSection(state: State): Section
	local rows: { Row } = {}
	for _, name in GoalsConfig.SlotOrder do
		local slot = state.tonight.slots[name]
		if slot ~= nil then
			table.insert(rows, slotRow(name, slot))
		end
	end
	return {
		id = GoalsNames.Section.Tonight,
		words = GoalsConfig.Words.Tonight,
		rows = rows,
		bonus = GoalsConfig.Points.TonightAll,
	}
end

local function weekSection(state: State): Section
	local rows: { Row } = {}
	for _, entry in state.week.goals do
		local def = GoalsConfig.Week[entry.id]
		table.insert(rows, {
			words = def.words,
			have = entry.have,
			need = def.need,
			points = GoalsConfig.Points.Week,
			done = entry.done,
		})
	end
	return {
		id = GoalsNames.Section.Week,
		words = GoalsConfig.Words.Week,
		rows = rows,
		bonus = GoalsConfig.Points.WeekAll,
	}
end

function GoalRules.view(state: State): View
	local sections: { Section } = {}
	local first = state.first
	if first ~= nil and not FirstNightRules.finished(first) then
		table.insert(sections, {
			id = GoalsNames.Section.First,
			words = GoalsConfig.Words.First,
			rows = FirstNightRules.rows(first),
			bonus = GoalsConfig.Points.FirstAll,
		})
	end
	table.insert(sections, tonightSection(state))
	table.insert(sections, weekSection(state))
	local rows: { Row } = {}
	local nextNights = MilestoneRules.nextNights(state.milestones)
	if nextNights ~= nil then
		table.insert(rows, nextNights)
	end
	table.insert(sections, { id = GoalsNames.Section.Nights, words = GoalsConfig.Words.NightsOut, rows = rows })
	return { day = state.tonight.day, sections = sections }
end

return GoalRules
