--!strict
-- The meal summary's writer (brief 74 item 13): at a CHECK it writes the table's totals on the table's tablet Model as
-- the Summary attribute (JSON, MealSummaryRules.encode) and SummaryAt (the server time). The attribute reaches every
-- client, so it holds the table's totals alone: no player's own MOON is ever written to the tablet Model (decision 23).
-- Pure Luau on injected deps, no Roblox API besides the tablet's SetAttribute: FoodBondWorld wires the real ones, the
-- offline test its own.
--
-- Where each total comes from, over the players whose meal is at the table (FoodState's meals and tabs):
--   dishes   the items served to them (Meal.items, summed)
--   perfect  the PERFECT grants of their meal (ProfileApi.granted: kind Play, id with the prefix EatDepthNames.GRANT.Perfect)
--   wraps    the new classic wraps of their meal (granted: kind Play, id with the prefix GRANT.Wrap; the classic's name from
--            deps.classicName); a wrap that is not a new classic pays no grant, so it is not listed
--   toasts   the table's toasts this sitting (deps.toastsAt, FoodBond's)
--   bond     the table's bond now (deps.bondOf, FoodBond's)
--   spills   each player's spills of their meal (the Spill event's count, kept by `spilled`)
-- A player's grants and spills count from the meal's own start: a new meal (another Meal.startMs) starts them again.
--
--   FoodSummary.new(deps) -> FoodSummary
--   granted(player, grant)      ProfileApi.granted's listener: a PERFECT or a new classic wrap of the player's meal is tallied
--   spilled(player, count)      the Spill event's: the player's meal has `count` spills
--   write(key) -> boolean       the table's summary written on its tablet; false, with a warning once per table, when the
--       table has no tablet
--   reset()                     forgets every tally (a new Building)
-- Types: Deps, FoodSummary. Values: deps.codec is the runtime's JSON encoder and decoder, deps.playKind ProfileApi.Kind.Play;
-- the attribute names are EatDepthNames.ATTR (Summary, SummaryAt), the grant id prefixes EatDepthNames.GRANT.
-- ModuleScript at ServerScriptService.DalbitFood.FoodSummary. Mirror of
-- studio/services/ServerScriptService/DalbitFood/FoodSummary.luau.
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")
local FoodState = require("./FoodState")
local MealSummaryRules = require("./MealSummaryRules")

-- players and the tablet Model: Instances, typed as any so the offline luau-analyze, which has no Roblox type
-- definitions, reports only real problems
type Inst = any

export type Grant = { kind: string, id: string, points: number }
export type Deps = {
	st: FoodState.State,
	codec: MealSummaryRules.Codec,
	playKind: string, -- the grant kind a PERFECT or wrap grant has (ProfileApi.Kind.Play)
	now: () -> number,
	tabletOf: (key: string) -> Inst?, -- the table's tablet Model, nil without one
	bondOf: (key: string) -> number,
	toastsAt: (key: string) -> number,
	classicName: (id: string) -> string?, -- a classic wrap's name by its id (Kit.Food.Wraps.Classics)
	say: (why: string) -> (),
}
export type FoodSummary = {
	granted: (player: Inst, grant: Grant) -> (),
	spilled: (player: Inst, count: number) -> (),
	write: (key: string) -> boolean,
	reset: () -> (),
}

-- a player's tally for the meal that began at `start`
type Tally = { start: number, perfect: number, wraps: { MealSummaryRules.WrapLine }, spills: number }

local ATTR, GRANT = EatDepthNames.ATTR, EatDepthNames.GRANT

local FoodSummaryModule = {}

function FoodSummaryModule.new(deps: Deps): FoodSummary
	local tallies: { [number]: Tally } = {} -- by the player's UserId
	local warned: { [string]: boolean } = {}

	-- the player's tally for their meal now, begun fresh when the meal is another; nil without a meal
	local function tallyOf(player: Inst): Tally?
		local meal = deps.st.meals[player]
		if meal == nil then
			return nil
		end
		local tally = tallies[player.UserId]
		if tally == nil or tally.start ~= meal.startMs then
			tally = { start = meal.startMs, perfect = 0, wraps = {}, spills = 0 }
			tallies[player.UserId] = tally
		end
		return tally
	end

	local function granted(player: Inst, grant: Grant)
		if grant.kind ~= deps.playKind then
			return
		end
		local tally = tallyOf(player)
		if tally == nil then
			return
		end
		if string.sub(grant.id, 1, #GRANT.Perfect) == GRANT.Perfect then
			tally.perfect += 1
		elseif string.sub(grant.id, 1, #GRANT.Wrap) == GRANT.Wrap then
			local classic = string.sub(grant.id, #GRANT.Wrap + 1)
			local name = deps.classicName(classic)
			if name == nil then
				deps.say("a wrap grant names no classic: " .. grant.id)
				return
			end
			table.insert(tally.wraps, { title = name, classic = true, new = true })
		end
	end

	local function spilled(player: Inst, count: number)
		local tally = tallyOf(player)
		if tally ~= nil then
			tally.spills = count
		end
	end

	-- the table's totals over the meals and tabs at it
	local function totals(key: string): MealSummaryRules.Summary
		local summary: MealSummaryRules.Summary = {
			dishes = 0,
			perfect = 0,
			wraps = {},
			toasts = deps.toastsAt(key),
			bond = deps.bondOf(key),
			spills = 0,
			moon = 0,
		}
		for _, records in { deps.st.meals, deps.st.tabs } do
			for player, meal in records do
				if meal.key == key then
					for _, n in meal.items do
						summary.dishes += n
					end
					local tally = tallies[player.UserId]
					if tally ~= nil and tally.start == meal.startMs then
						summary.perfect += tally.perfect
						summary.spills += tally.spills
						for _, wrap in tally.wraps do
							table.insert(summary.wraps, wrap)
						end
					end
				end
			end
		end
		return summary
	end

	local function write(key: string): boolean
		local tablet = deps.tabletOf(key)
		if tablet == nil then
			if warned[key] ~= true then
				warned[key] = true
				deps.say("the table " .. key .. " has no tablet: its meal summary is not shown")
			end
			return false
		end
		tablet:SetAttribute(ATTR.Summary, MealSummaryRules.encode(totals(key), deps.codec))
		tablet:SetAttribute(ATTR.SummaryAt, deps.now())
		return true
	end

	return {
		granted = granted,
		spilled = spilled,
		write = write,
		reset = function()
			table.clear(tallies)
			table.clear(warned)
		end,
	}
end

return table.freeze(FoodSummaryModule)
