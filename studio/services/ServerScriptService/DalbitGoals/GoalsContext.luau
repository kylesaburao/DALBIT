--!strict
-- GoalsContext: the player's context for the goal rules (GoalRules.Ctx) from what ProfileApi.read gives, and the photocard
-- sets from Kit.Celeb. Pure Luau, no Roblox API; the rules and values are passed in. ModuleScript at
-- ServerScriptService.DalbitGoals.GoalsContext.
--
--   GoalsContext.build(rules, view, userId, now, daySeconds, sets) -> Ctx   the seed is the UserId; the next rank is the
--                                  usable role's nearest one (fewest shifts to go), nil with no ranks to climb
--   GoalsContext.sets(rules, celeb) -> { [Set]: {cardId} }   celeb is Kit.Celeb ({ Stars, Groups }): the All set is every
--                                  star id, the others their Kit.Celeb.Groups members (GoalsConfig.SetGroups)
local GoalsTypes = require("./GoalsTypes")

type Rules = GoalsTypes.Rules
type View = GoalsTypes.View

export type Celeb = { Stars: { [string]: any }, Groups: { [string]: { members: { string } } } }
export type Sets = { [string]: { string } }

local GoalsContext = {}

function GoalsContext.sets(rules: Rules, celeb: Celeb): Sets
	local sets: Sets = {}
	local all: { string } = {}
	for id in celeb.Stars do
		table.insert(all, id)
	end
	table.sort(all)
	sets[rules.Names.Set.All] = all
	for set, group in rules.Config.SetGroups do
		local g = celeb.Groups[group]
		if g ~= nil then
			sets[set] = table.clone(g.members)
		end
	end
	return sets
end

local function missingCard(view: View, sets: Sets, all: string): boolean
	local have: { [string]: boolean } = {}
	for _, id in view.album do
		have[id] = true
	end
	local ids = sets[all]
	if ids == nil then
		return false
	end
	for _, id in ids do
		if not have[id] then
			return true
		end
	end
	return false
end

-- the next rank of the role nearest to it: its name and the shifts to go
local function nextRank(rules: Rules, ranks: { [string]: GoalsTypes.RankInfo }): (string?, number?)
	local best: string?, bestShifts: number? = nil, nil
	for _, info in ranks do
		if info.nextAt ~= nil then
			local index = table.find(rules.Config.RankOrder, info.rank)
			local name = if index ~= nil then rules.Config.RankOrder[index + 1] else nil
			local togo = math.max(0, info.nextAt - info.shifts)
			if name ~= nil and (bestShifts == nil or togo < bestShifts) then
				best, bestShifts = name, togo
			end
		end
	end
	return best, bestShifts
end

function GoalsContext.build(
	rules: Rules,
	view: View,
	userId: number,
	now: number,
	daySeconds: number,
	sets: Sets
): GoalsTypes.Ctx
	local rank, togo = nextRank(rules, view.ranks)
	return {
		now = now,
		daySeconds = daySeconds,
		seed = userId,
		roles = view.roles,
		canGiftMoon = view.canGiftMoon == true,
		umbraFound = view.umbraFound == true,
		missingCard = missingCard(view, sets, rules.Names.Set.All),
		nextRank = rank,
		shiftsToRank = togo,
	}
end

return table.freeze(GoalsContext)
