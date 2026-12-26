--!strict
-- Immutable goal inputs for ProfileRules. prepare validates and imports legacy
-- evidence, bind fixes the original targets, apply returns a private section and
-- unprefixed fixed awards. No callbacks, clock reads or balance changes.
-- Tests: tests/goal_ledger.luau.
local Decode = require("./GoalDecode")
local Rules = require("./GoalRules")
local First = require("./FirstNightRules")
local Flight = require("./FlightRules")
local Milestones = require("./MilestoneRules")
local Match = require("./GoalMatch")
local C = require("./GoalsConfig")
local N = require("./GoalsNames")
local Sections = require("../DalbitProfile/ProfileSections")
local Kinds = require("../DalbitProfile/ProfileKinds")
type Section = Decode.Section
type Flags = Decode.Flags
type Reward = Rules.Reward
type History = Decode.History
type Strings = { [string]: string }
export type Input = {
	token: string,
	context: Rules.Ctx,
	event: Match.Event?,
	paymentId: string?,
	swap: string?,
	hide: boolean?,
	meals: number,
	nights: number,
	album: { string },
	sets: { [string]: { string } },
	flightStats: Strings,
}
type Target = { id: string, generation: string? }
type Draw = { [string]: { Target } }
export type Operation = Input & { daily: Draw, weekly: { string }, night: { Target }?, replacement: Rules.Slot? }
local Ledger = { name = N.Section.Saved }
local ID = N.RewardId
local FIXED = string.lower(Kinds.Kind.Fixed) .. ":"

function Ledger.marked(raw: any): boolean
	return type(raw) == "table" and raw.goalLedgerVersion ~= nil
end

function Ledger.prepare(raw: any, paid: Flags): Section?
	if raw == nil then
		return nil
	end
	local page = Decode.read(raw)
	if Ledger.marked(raw) then
		return page
	end
	local state = page.state
	local function remember(map: Flags, id: string, done: boolean?)
		if done == true or paid[FIXED .. id] == true then
			map[id] = true
		end
	end
	local t, w = state.tonight, state.week
	for name, slot in t.slots do
		remember(page.daily.paid, string.format(ID.Slot, t.day, name), slot.done)
	end
	remember(page.daily.paid, string.format(ID.TonightAll, t.day), t.allPaid)
	for i, e in w.goals do
		remember(page.weekly.paid, string.format(ID.Week, w.week, i), e.done)
	end
	remember(page.weekly.paid, string.format(ID.WeekAll, w.week), w.allPaid)
	local first = state.first
	for _, step in C.FirstOrder do
		remember(page.lifetime, string.format(ID.First, step), first ~= nil and first.steps[step].done)
	end
	remember(page.lifetime, ID.FirstAll, first ~= nil and first.allPaid)
	for _, tier in C.Nights do
		remember(
			page.lifetime,
			string.format(ID.Nights, tier.nights),
			state.milestones.paidNights[tostring(tier.nights)]
		)
	end
	for _, set in { N.Set.Unbroken, N.Set.All } do
		remember(page.lifetime, string.format(ID.Set, set), state.milestones.paidSets[set])
	end
	for _, key in C.Flight.Order do
		remember(page.lifetime, string.format(ID.Flight, C.Flight.Goals[key].id), page.flight[key])
	end
	return page
end

local function freeze(t: any)
	if type(t) ~= "table" or table.isfrozen(t) then
		return
	end
	for _, v in t do
		freeze(v)
	end
	table.freeze(t)
end

local function targets(page: Section, name: string): { Target }
	local list: { Target } = {}
	local slot = page.state.tonight.slots[name]
	if slot ~= nil then
		for _, e in slot.goals do
			table.insert(list, { id = e.id, generation = page.daily.generation[e.id] })
		end
	end
	return list
end

local function project(section: Section?, input: Input): Section
	local ctx = input.context
	if section == nil then
		local state = Rules.ensure(nil, ctx.now, ctx)
		state.first = First.start({ hasSection = false, meals = input.meals })
		return Decode.read({ state = state })
	end
	local page: Section = Sections.copy(section)
	local state = page.state
	local day = Rules.dayKey(ctx.now, ctx.daySeconds)
	local week = Rules.weekKey(ctx.now, ctx.daySeconds)
	if day > state.tonight.day then
		local draw = Rules.ensure(nil, ctx.now, ctx)
		state.tonight, page.daily = draw.tonight, Decode.history()
		if week > state.week.week then
			state.week, page.weekly = draw.week, Decode.history()
		else
			for _, entry in state.week.goals do
				if not entry.done and C.Week[entry.id].perDay then
					entry.day, entry.have, entry.seen = day, 0, {}
				end
			end
		end
	end
	return page
end

local NIGHT = N.Slot.Night
local function replace(page: Section, name: string, slot: Rules.Slot, token: string)
	local previous = page.state.tonight.slots[name]
	local history = page.daily
	local kept: { Match.Entry } = {}
	for _, nextEntry in slot.goals do
		local survivor: Match.Entry? = nil
		for _, entry in previous.goals do
			if entry.id == nextEntry.id then
				survivor = entry
			end
		end
		if survivor == nil then
			history.generation[nextEntry.id] = token
		end
		table.insert(kept, survivor or Sections.copy(nextEntry))
	end
	for _, entry in previous.goals do
		if table.find(kept, entry) == nil then
			history.generation[entry.id], history.keys[entry.id] = nil, nil
		end
	end
	previous.goals, previous.swapped = kept, slot.swapped
end

local function repair(page: Section, op: Operation)
	local ctx = op.context
	local t = page.state.tonight
	local slot = t.slots[NIGHT]
	if
		t.day ~= Rules.dayKey(ctx.now, ctx.daySeconds)
		or slot.done
		or not Sections.equal(op.night, targets(page, NIGHT))
	then
		return
	end
	local candidate = Rules.ensure(Sections.copy(page.state), ctx.now, ctx)
	local repaired = candidate.tonight.slots[NIGHT]
	if not Sections.equal(slot, repaired) then
		replace(page, NIGHT, repaired, op.token)
	end
end

function Ledger.bind(section: Section?, input: Input): Operation
	assert(#input.token > 0 and #input.token <= Decode.MaxToken, "invalid goal source")
	local e = input.event
	assert(e == nil or (e.delta > 0 and e.delta < math.huge and e.delta == math.floor(e.delta)), "invalid goal amount")
	local page = project(section, input)
	local op: Operation = Sections.copy(input)
	op.night = targets(page, NIGHT)
	repair(page, op)
	op.daily, op.weekly = {}, {}
	local ctx = op.context
	local state = page.state
	if state.tonight.day == Rules.dayKey(ctx.now, ctx.daySeconds) then
		for name in state.tonight.slots do
			op.daily[name] = targets(page, name)
		end
		local name = input.swap
		if name ~= nil then
			local _, changed = Rules.swap(state, name, ctx.now, ctx)
			if changed then
				op.replacement = state.tonight.slots[name]
			end
		end
	end
	if state.week.week == Rules.weekKey(ctx.now, ctx.daySeconds) then
		for _, entry in state.week.goals do
			table.insert(op.weekly, entry.id)
		end
	end
	freeze(op)
	return op
end

local function advance(page: Section, op: Operation, event: Match.Event): { Reward }
	local state, ctx = page.state, op.context
	local day = Rules.dayKey(ctx.now, ctx.daySeconds)
	local allowed: { [Match.Entry]: boolean } = {}
	local function offer(row: Match.Entry, def: C.Def, h: History)
		if row.done or Match.amount(def, event) <= 0 then
			return
		end
		if def.distinct == nil then
			local list = h.keys[row.id] or {}
			if table.find(list, op.token) ~= nil then
				return
			end
			table.insert(list, op.token)
			h.keys[row.id] = list
		elseif def.perDay and day < state.tonight.day then
			return
		end
		allowed[row] = true
	end
	if state.tonight.day == day then
		for name, slot in state.tonight.slots do
			if slot.done or op.daily[name] == nil then
				continue
			end
			for _, row in slot.goals do
				for _, target in op.daily[name] do
					if target.id == row.id and target.generation == page.daily.generation[row.id] then
						offer(row, C.Tonight[row.id], page.daily)
					end
				end
			end
		end
	end
	if state.week.week == Rules.weekKey(ctx.now, ctx.daySeconds) then
		for i, row in state.week.goals do
			if op.weekly[i] == row.id then
				offer(row, C.Week[row.id], page.weekly)
			end
		end
	end
	local _, rewards = Rules.apply(state, event, ctx, allowed)
	for _, slot in state.tonight.slots do
		if slot.done then
			for _, row in slot.goals do
				page.daily.keys[row.id] = nil
			end
		end
	end
	for _, row in state.week.goals do
		if row.done then
			page.weekly.keys[row.id] = nil
		end
	end
	return rewards
end

local function lifetime(page: Section, op: Operation): { Reward }
	local state = page.state
	local _, rewards = Milestones.nightsOut(state.milestones, op.nights)
	local function add(batch: { Reward })
		for _, r in batch do
			table.insert(rewards, r)
		end
	end
	local _, sets = Milestones.sets(state.milestones, op.album, op.sets)
	add(sets)
	local event = op.event
	if event ~= nil then
		if state.first ~= nil then
			local _, steps = First.apply(state.first, event)
			add(steps)
		end
		if event.stat ~= nil then
			local _, flight = Flight.apply(page.flight, op.flightStats, event.stat, event.delta)
			add(flight)
		end
	end
	return rewards
end

function Ledger.apply(section: Section?, op: Operation): (Section, { Reward })
	local page = project(section, op)
	local payment = op.paymentId
	if payment ~= nil then
		if page.purchases[payment] then
			return page, {}
		end
		page.purchases[payment] = true
	end
	repair(page, op)
	if op.hide then
		page.hidden = true
	end
	local name = op.swap
	local t = page.state.tonight
	if name ~= nil and op.replacement ~= nil and t.day == Rules.dayKey(op.context.now, op.context.daySeconds) then
		local slot = t.slots[name]
		if
			slot ~= nil
			and not slot.done
			and not slot.swapped
			and Sections.equal(op.daily[name], targets(page, name))
		then
			replace(page, name, op.replacement, op.token)
		end
	end
	local grants: { Reward } = {}
	local function accept(map: Flags, r: Reward)
		if map[r.id] ~= true then
			table.insert(grants, r)
		end
		map[r.id] = true
	end
	for _, r in lifetime(page, op) do
		accept(page.lifetime, r)
	end
	if op.event ~= nil then
		for _, r in advance(page, op, op.event) do
			local daily = r.id == string.format(ID.TonightAll, t.day)
			for nameOfSlot in t.slots do
				if r.id == string.format(ID.Slot, t.day, nameOfSlot) then
					daily = true
				end
			end
			accept(if daily then page.daily.paid else page.weekly.paid, r)
		end
	end
	return page, grants
end

return table.freeze(Ledger)
