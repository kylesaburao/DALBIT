--!strict
-- FlightRules: the sky car's three one-time goals (FIRST FLIGHT, LAND ON A ROOFTOP, CARRY FIVE FRIENDS). Pure Luau on
-- plain values, no Roblox API. ReplicatedStorage.DalbitGoals.FlightRules. Values: GoalsConfig.Flight, Points.Step; names:
-- GoalsNames.Flight, RewardId. They draw no GOALS row and are no FIRST NIGHT step.
--
--   FlightRules.new() -> Done
--   FlightRules.decode(raw) -> Done                  a saved Done kept as far as it is this format's (known ids set true)
--   FlightRules.apply(done, stats, stat, delta) -> (Done, {Reward})   stats: { [GoalsNames.Flight]: stat name } (the runtime
--                                                    passes Kit.Profile.SkyCounters); a stat that is one goal's, with a delta
--                                                    above 0, marks it done and rewards it once; any other stat or a done
--                                                    goal rewards nothing
-- The state is JSON-safe: { [GoalsNames.Flight]: true }, a key only when done.
local GoalsConfig = require("./GoalsConfig")
local GoalsNames = require("./GoalsNames")

export type Reward = { id: string, points: number, word: string }
export type Done = { [string]: boolean }

local FlightRules = {}

function FlightRules.new(): Done
	return {}
end

function FlightRules.decode(raw: unknown): Done
	local done: Done = {}
	if type(raw) ~= "table" then
		return done
	end
	local t = raw :: { [string]: unknown }
	for _, key in GoalsConfig.Flight.Order do
		if t[key] == true then
			done[key] = true
		end
	end
	return done
end

function FlightRules.apply(done: Done, stats: { [string]: string }, stat: string, delta: number): (Done, { Reward })
	local rewards: { Reward } = {}
	if delta <= 0 then
		return done, rewards
	end
	for _, key in GoalsConfig.Flight.Order do
		if stats[key] == stat and not done[key] then
			done[key] = true
			local def = GoalsConfig.Flight.Goals[key]
			table.insert(rewards, {
				id = string.format(GoalsNames.RewardId.Flight, def.id),
				points = GoalsConfig.Points.Step,
				word = def.words,
			})
		end
	end
	return done, rewards
end

return FlightRules
