--!strict
-- GoalsText: the words the retention runtime publishes: the open work goal on the Player's GoalsWork attribute, the FIRST
-- NIGHT pill's line and the payload the owning client draws. Pure Luau, no Roblox API; the rules are passed in
-- (GoalsTypes.Rules). ModuleScript at ServerScriptService.DalbitGoals.GoalsText.
--
--   GoalsText.work(rules, state) -> (string, string?)   TONIGHT's work goal not yet done as "<words>  <have> / <need>"
--                                  (GoalsConfig.Words.WorkText) and its id (the GoalsConfig key); "" and nil with none
--                                  (no work goal drawn, or it is done)
--   GoalsText.pill(rules, state, hidden) -> string   "FIRST NIGHT 2/6: EAT A MEAL" (GoalsConfig.Words.Pill) while FIRST
--                                  NIGHT runs and the player has not hidden it, "" otherwise
--   GoalsText.payload(rules, state, hidden) -> Payload   { view = GoalRules.view(state), pill }
local GoalsTypes = require("./GoalsTypes")

type Rules = GoalsTypes.Rules
type State = GoalsTypes.State

local GoalsText = {}

function GoalsText.work(rules: Rules, state: State): (string, string?)
	local slot = state.tonight.slots[rules.Names.Slot.Work]
	if slot == nil or slot.done then
		return "", nil
	end
	local entry = slot.goals[1]
	local def = rules.Config.Tonight[entry.id]
	return string.format(rules.Config.Words.WorkText, def.words, entry.have, def.need), entry.id
end

function GoalsText.pill(rules: Rules, state: State, hidden: boolean): string
	local first = state.first
	if first == nil or hidden then
		return ""
	end
	local words = rules.FirstNightRules.current(first)
	if words == nil then
		return ""
	end
	local total = #rules.Config.FirstOrder
	local done = 0
	for _, id in rules.Config.FirstOrder do
		if first.steps[id].done then
			done += 1
		end
	end
	return string.format(rules.Config.Words.Pill, rules.Config.Words.First, done, total, words)
end

function GoalsText.payload(rules: Rules, state: State, hidden: boolean): GoalsTypes.Payload
	return { view = rules.GoalRules.view(state), pill = GoalsText.pill(rules, state, hidden) }
end

return table.freeze(GoalsText)
