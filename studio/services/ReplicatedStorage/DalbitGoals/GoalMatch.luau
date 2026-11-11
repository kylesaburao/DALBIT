--!strict
-- GoalMatch: whether a normalized event advances a goal definition, and the progress entry both TONIGHT's slots, THIS
-- WEEK's goals and FIRST NIGHT's steps keep. Pure Luau on plain values, no Roblox API.
-- ReplicatedStorage.DalbitGoals.GoalMatch.
--
--   GoalMatch.amount(def, event) -> number                 how much the event adds to the goal (0 when it doesn't match)
--   GoalMatch.newEntry(id) -> Entry                        a fresh entry
--   GoalMatch.advance(entry, def, event, day) -> boolean   applies the event; true when the entry has just become done
--   GoalMatch.Row                                          a view row, { words, have, need, points, done, slot?, swap? }
--   GoalMatch.contains(list, value) -> boolean
-- An entry is JSON-safe: { id, have, done, seen: {string}? (the distinct values), day: number? (the day those are of) }.
local GoalsConfig = require("./GoalsConfig")

export type Event = {
	kind: string,
	delta: number,
	area: string?,
	role: string?,
	star: string?,
	item: string?,
	count: number?,
	gift: boolean?,
	stat: string?,
	currency: string?,
}
export type Row = {
	words: string,
	have: number,
	need: number,
	points: number,
	done: boolean,
	slot: string?,
	swap: boolean?,
}
export type Entry = { id: string, have: number, done: boolean, seen: { string }?, day: number? }

local GoalMatch = {}

function GoalMatch.contains(list: { string }, value: string?): boolean
	if value == nil then
		return false
	end
	return table.find(list, value) ~= nil
end

local function stillMatches(def: GoalsConfig.Def, event: Event): boolean
	if def.stat ~= nil and event.stat ~= def.stat then
		return false
	end
	if def.area ~= nil and event.area ~= def.area then
		return false
	end
	if def.roles ~= nil and #def.roles > 0 and not GoalMatch.contains(def.roles, event.role) then
		return false
	end
	if def.minCount ~= nil and (event.count == nil or event.count < def.minCount) then
		return false
	end
	if def.gift ~= nil and event.gift ~= def.gift then
		return false
	end
	if def.currency ~= nil and event.currency ~= def.currency then
		return false
	end
	return true
end

function GoalMatch.amount(def: GoalsConfig.Def, event: Event): number
	if not GoalMatch.contains(def.kinds, event.kind) or not stillMatches(def, event) then
		return 0
	end
	if event.delta > 0 then
		return event.delta
	end
	return 0
end

function GoalMatch.newEntry(id: string): Entry
	return { id = id, have = 0, done = false }
end

local function addDistinct(entry: Entry, def: GoalsConfig.Def, event: Event, day: number)
	local value = if def.distinct == "role" then event.role else event.area
	if def.perDay == true and entry.day ~= day then
		entry.seen = {}
		entry.day = day
	end
	local seen: { string } = entry.seen or {}
	entry.seen = seen
	if value ~= nil and not GoalMatch.contains(seen, value) then
		table.insert(seen, value)
	end
	entry.have = math.min(#seen, def.need)
end

function GoalMatch.advance(entry: Entry, def: GoalsConfig.Def, event: Event, day: number): boolean
	if entry.done then
		return false
	end
	local add = GoalMatch.amount(def, event)
	if add <= 0 then
		return false
	end
	if def.distinct ~= nil then
		addDistinct(entry, def, event, day)
	else
		entry.have = math.min(entry.have + add, def.need)
	end
	if entry.have >= def.need then
		entry.done = true
		return true
	end
	return false
end

return GoalMatch
