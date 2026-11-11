--!strict
-- MilestoneRules: the lifetime rewards: NIGHTS OUT milestones and the photocard sets. Pure Luau on plain values, no
-- Roblox API. ReplicatedStorage.DalbitGoals.MilestoneRules. Values: GoalsConfig.Nights, Points.Set; names: GoalsNames.
-- The LOCAL title at the last milestone is a Catalogue earn rule (GoalsNames.Title.Local), not paid here.
--
--   MilestoneRules.new() -> State
--   MilestoneRules.nightsOut(state, nightsOut) -> (State, {Reward})   the nights seen so far kept; a reward for each
--                                                 milestone reached and not yet paid (paid flags in the state)
--   MilestoneRules.sets(state, albumIds, sets) -> (State, {Reward})   sets: { [GoalsNames.Set]: {cardId} }, the ids
--                                                 each set needs (the runtime reads them from Kit.Celeb); a reward for
--                                                 each set whose cards are all in albumIds and not yet paid
--   MilestoneRules.nextNights(state) -> Row?      the next unpaid milestone as a view row
-- The state is JSON-safe: { nights: number, paidNights: { [string]: boolean }, paidSets: { [string]: boolean } }.
local GoalMatch = require("./GoalMatch")
local GoalsConfig = require("./GoalsConfig")
local GoalsNames = require("./GoalsNames")

export type Reward = { id: string, points: number, word: string }
export type Row = GoalMatch.Row
export type State = { nights: number, paidNights: { [string]: boolean }, paidSets: { [string]: boolean } }

local MilestoneRules = {}

function MilestoneRules.new(): State
	return { nights = 0, paidNights = {}, paidSets = {} }
end

function MilestoneRules.nightsOut(state: State, nightsOut: number): (State, { Reward })
	local rewards: { Reward } = {}
	state.nights = math.max(state.nights, nightsOut)
	for _, m in GoalsConfig.Nights do
		local key = tostring(m.nights)
		if state.nights >= m.nights and not state.paidNights[key] then
			state.paidNights[key] = true
			table.insert(rewards, {
				id = string.format(GoalsNames.RewardId.Nights, m.nights),
				points = m.points,
				word = GoalsConfig.Words.NightsOut,
			})
		end
	end
	return state, rewards
end

local function hasAll(have: { [string]: boolean }, need: { string }): boolean
	if #need == 0 then
		return false
	end
	for _, id in need do
		if not have[id] then
			return false
		end
	end
	return true
end

function MilestoneRules.sets(state: State, albumIds: { string }, sets: { [string]: { string } }): (State, { Reward })
	local rewards: { Reward } = {}
	local have: { [string]: boolean } = {}
	for _, id in albumIds do
		have[id] = true
	end
	for _, name in { GoalsNames.Set.Unbroken, GoalsNames.Set.All } do
		local need = sets[name]
		if need ~= nil and not state.paidSets[name] and hasAll(have, need) then
			state.paidSets[name] = true
			table.insert(rewards, {
				id = string.format(GoalsNames.RewardId.Set, name),
				points = GoalsConfig.Points.Set[name],
				word = GoalsConfig.Words.Set,
			})
		end
	end
	return state, rewards
end

function MilestoneRules.nextNights(state: State): Row?
	for _, m in GoalsConfig.Nights do
		if not state.paidNights[tostring(m.nights)] then
			return {
				words = string.format(GoalsConfig.Words.NightsRow, m.nights),
				have = math.min(state.nights, m.nights),
				need = m.nights,
				points = m.points,
				done = false,
			}
		end
	end
	return nil
end

return MilestoneRules
