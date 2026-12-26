--!strict
-- Decode a complete goal section before accepting writes. Invalid or ambiguous data
-- raises a diagnostic for the profile preflight. Unknown safe siblings survive.
-- Tests: tests/goal_ledger.luau.
local Sections = require("../DalbitProfile/ProfileSections")
local Rules = require("./GoalRules")
local C = require("./GoalsConfig")
local N = require("./GoalsNames")

local Decode = { Version = 1, MaxToken = 160 }
export type Flags = { [string]: boolean }
export type History = { paid: Flags, keys: { [string]: { string } }, generation: { [string]: string } }
export type Section = {
	state: Rules.State,
	hidden: boolean,
	flight: Flags,
	purchases: Flags,
	goalLedgerVersion: number,
	daily: History,
	weekly: History,
	lifetime: Flags,
}

function Decode.history(): History
	return { paid = {}, keys = {}, generation = {} }
end

local function integer(n: any): boolean
	return type(n) == "number" and n >= 0 and n < math.huge and n == math.floor(n)
end
local function dictionary(value: any)
	assert(type(value) == "table", "expected goal dictionary")
	for k in value do
		assert(type(k) == "string" and k ~= "", "invalid goal key")
	end
end
local function flags(value: any)
	dictionary(value)
	for _, v in value do
		assert(type(v) == "boolean", "invalid goal flag")
	end
end
local function array(value: any)
	assert(type(value) == "table", "expected goal array")
	for k in value do
		assert(integer(k) and k > 0 and k <= #value, "invalid goal position")
	end
	for i = 1, #value do
		assert(value[i] ~= nil, "missing goal position")
	end
end
local function distinct(list: any, limit: number)
	array(list)
	assert(#list <= limit, "too many goal witnesses")
	local seen: Flags = {}
	for _, key in list do
		assert(type(key) == "string" and key ~= "" and not seen[key], "invalid or duplicate goal witness")
		seen[key] = true
	end
end
local function entry(e: any, def: C.Def?, day: number)
	assert(def ~= nil and integer(e.have) and e.have <= def.need, "unknown goal or invalid count")
	assert(e.done == (e.have == def.need), "ambiguous completion")
	if def.distinct ~= nil then
		if e.seen ~= nil or e.have > 0 then
			distinct(e.seen, def.need)
			assert(#e.seen == e.have, "ambiguous distinct progress")
		end
		if def.perDay and (e.day ~= nil or e.have > 0) then
			assert(integer(e.day) and e.day <= day, "invalid venue day")
		else
			assert(e.day == nil, "unexpected distinct day")
		end
	else
		assert(e.seen == nil and e.day == nil, "unexpected distinct data")
	end
end
local function history(h: any, rows: { [string]: number }, daily: boolean)
	flags(h.paid)
	dictionary(h.keys)
	dictionary(h.generation)
	for id, list in h.keys do
		local limit = rows[id]
		assert(limit ~= nil, "unknown witness target")
		distinct(list, limit)
		for _, key in list do
			assert(#key <= Decode.MaxToken, "oversize source")
		end
	end
	for id, token in h.generation do
		assert(
			daily and C.Tonight[id] ~= nil and type(token) == "string" and #token > 0 and #token <= Decode.MaxToken,
			"invalid generation"
		)
	end
end
-- Only GoalRules.ensure has the context to redraw NIGHT. An unfinished
-- retired choice carries no payable completion and may precede a valid
-- partner. Keep both entries until ensure can preserve that partner.
local function choices(name: string, slot: Rules.Slot, pool: { string }, day: number, rows: { [string]: number })
	local first = slot.goals[1]
	assert(first ~= nil, "missing slot goal")
	local primary = C.Tonight[first.id]
	local repairable = name == N.Slot.Night and slot.done == false
	local retired = repairable and (primary == nil or primary.requires == N.Need.Unavailable)
	local either = primary ~= nil and primary.either == true
	local size = #slot.goals
	assert(size == (if either then 2 else 1) or (retired and size == 2), "invalid alternatives")
	local done = false
	for index, e in slot.goals do
		local def = C.Tonight[e.id]
		if repairable and def == nil then
			assert(
				type(e.id) == "string"
					and e.id ~= ""
					and C.Week[e.id] == nil
					and C.First[e.id] == nil
					and e.done == false
					and e.have == 0
					and e.seen == nil
					and e.day == nil
					and (index == 1 or either),
				"ambiguous retired NIGHT entry"
			)
			continue
		end
		assert(
			table.find(pool, e.id) ~= nil and (index == 1 or (e.id ~= first.id and def.either ~= true)),
			"invalid slot goal"
		)
		entry(e, def, day)
		assert(not (done and e.done), "multiple completed alternatives")
		done = done or e.done
		if not slot.done then
			rows[e.id] = e.have
		end
	end
	assert(slot.done == done, "slot completion mismatch")
end
local function daily(s: any): { [string]: number }
	local t = s.tonight
	assert(integer(t.day), "invalid day")
	dictionary(t.slots)
	local all = true
	local rows: { [string]: number } = {}
	for name, slot in t.slots do
		local pool = C.Pools[name]
		assert(pool ~= nil and type(slot.swapped) == "boolean", "invalid slot")
		array(slot.goals)
		choices(name, slot, pool, t.day, rows)
		all = all and slot.done
	end
	assert(
		t.slots[N.Slot.Table] ~= nil and t.slots[N.Slot.Night] ~= nil and t.allPaid == all,
		"incomplete daily draw or bonus"
	)
	return rows
end
local function checkedDraw(goals: { any })
	assert(#goals <= C.WeekGoals, "invalid weekly size")
	if #goals == C.WeekGoals then
		return
	end
	-- The draw drops candidates only above the configured cap. A shorter
	-- list must include every unconditional goal.
	for _, id in C.WeekOrder do
		if C.Week[id].requires == nil then
			local found = false
			for _, row in goals do
				if row.id == id then
					found = true
					break
				end
			end
			assert(found, "missing unconditional weekly goal")
		end
	end
end
local function weekly(s: any): { [string]: number }
	local w = s.week
	assert(integer(w.week) and w.week == Rules.weekKey(s.tonight.day, 1), "invalid week")
	array(w.goals)
	checkedDraw(w.goals)
	local rows: { [string]: number } = {}
	local previous = 0
	local all = true
	for _, e in w.goals do
		local position = table.find(C.WeekOrder, e.id)
		assert(position ~= nil and position > previous, "invalid weekly order")
		previous = position
		local def = C.Week[e.id]
		entry(e, def, s.tonight.day)
		if not e.done and def.distinct == nil then
			rows[e.id] = e.have
		end
		all = all and e.done
	end
	assert(w.allPaid == all, "ambiguous weekly bonus")
	return rows
end
local function lifetime(s: any)
	local m = s.milestones
	flags(m.paidNights)
	flags(m.paidSets)
	if m.nights == nil then
		m.nights = 0
		for _, tier in C.Nights do
			if m.paidNights[tostring(tier.nights)] then
				m.nights = math.max(m.nights, tier.nights)
			end
		end
	end
	assert(integer(m.nights), "invalid nights")
	local f = s.first
	if f ~= nil then
		dictionary(f.steps)
		local all = true
		for _, id in C.FirstOrder do
			local step = f.steps[id]
			assert(step.id == id, "wrong FIRST NIGHT step")
			entry(step, C.First[id], s.tonight.day)
			all = all and step.done
		end
		assert(f.allPaid == all, "ambiguous FIRST NIGHT bonus")
	end
end

function Decode.read(raw: any): Section
	assert(Sections.safe(raw), "unsafe goals section")
	local out = Sections.copy(raw)
	local s = out.state
	assert(s.v == C.Version, "unsupported goals version")
	local dr, wr = daily(s), weekly(s)
	lifetime(s)
	if out.hidden == nil then
		out.hidden = false
	end
	if out.flight == nil then
		out.flight = {}
	end
	if out.purchases == nil then
		out.purchases = {}
	end
	assert(type(out.hidden) == "boolean", "invalid hidden")
	flags(out.flight)
	flags(out.purchases)
	if out.goalLedgerVersion == nil then
		assert(out.daily == nil and out.weekly == nil and out.lifetime == nil, "unmarked goal evidence")
		out.goalLedgerVersion = Decode.Version
		out.daily, out.weekly, out.lifetime = Decode.history(), Decode.history(), {}
	else
		assert(out.goalLedgerVersion == Decode.Version, "unsupported goals ledger")
		history(out.daily, dr, true)
		history(out.weekly, wr, false)
		flags(out.lifetime)
	end
	return out
end
return table.freeze(Decode)
