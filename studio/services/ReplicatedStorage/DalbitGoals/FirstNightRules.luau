--!strict
-- FirstNightRules: the six-step FIRST NIGHT checklist for a new player. Pure Luau on plain values, no Roblox API.
-- ReplicatedStorage.DalbitGoals.FirstNightRules. Values: GoalsConfig.First, Points, Words; names: GoalsNames.
--
--   FirstNightRules.start(profile) -> State?      a state only for a new player: profile.hasSection false and
--                                                 profile.meals 0; nil otherwise
--   FirstNightRules.apply(state, event) -> (State, {Reward})   advances the steps (any order), mutating and returning the
--                                                 state; a reward for each step just done and, once, for all six
--   FirstNightRules.current(state) -> string?     the words of the first step not done, nil when all are
--   FirstNightRules.finished(state) -> boolean
--   FirstNightRules.rows(state) -> {Row}          each step as a view row
-- The state is JSON-safe: { steps = { [stepId] = Entry }, allPaid = boolean }.
local GoalMatch = require("./GoalMatch")
local GoalsConfig = require("./GoalsConfig")
local GoalsNames = require("./GoalsNames")

export type Reward = { id: string, points: number, word: string }
export type Row = GoalMatch.Row
export type State = { steps: { [string]: GoalMatch.Entry }, allPaid: boolean }
export type Profile = { hasSection: boolean, meals: number }

local FirstNightRules = {}

function FirstNightRules.start(profile: Profile): State?
	if profile.hasSection or profile.meals > 0 then
		return nil
	end
	local steps: { [string]: GoalMatch.Entry } = {}
	for _, id in GoalsConfig.FirstOrder do
		steps[id] = GoalMatch.newEntry(id)
	end
	return { steps = steps, allPaid = false }
end

function FirstNightRules.finished(state: State): boolean
	for _, id in GoalsConfig.FirstOrder do
		if not state.steps[id].done then
			return false
		end
	end
	return true
end

function FirstNightRules.current(state: State): string?
	for _, id in GoalsConfig.FirstOrder do
		if not state.steps[id].done then
			return GoalsConfig.First[id].words
		end
	end
	return nil
end

function FirstNightRules.apply(state: State, event: GoalMatch.Event): (State, { Reward })
	local rewards: { Reward } = {}
	for _, id in GoalsConfig.FirstOrder do
		if GoalMatch.advance(state.steps[id], GoalsConfig.First[id], event, 0) then
			table.insert(rewards, {
				id = string.format(GoalsNames.RewardId.First, id),
				points = GoalsConfig.Points.Step,
				word = GoalsConfig.Words.First,
			})
		end
	end
	if not state.allPaid and FirstNightRules.finished(state) then
		state.allPaid = true
		table.insert(rewards, {
			id = GoalsNames.RewardId.FirstAll,
			points = GoalsConfig.Points.FirstAll,
			word = GoalsConfig.Words.First,
		})
	end
	return state, rewards
end

function FirstNightRules.rows(state: State): { Row }
	local rows: { Row } = {}
	for _, id in GoalsConfig.FirstOrder do
		local entry, def = state.steps[id], GoalsConfig.First[id]
		table.insert(rows, {
			words = def.words,
			have = entry.have,
			need = def.need,
			points = GoalsConfig.Points.Step,
			done = entry.done,
		})
	end
	return rows
end

return FirstNightRules
