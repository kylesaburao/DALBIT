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
-- A player's grants and spills count from the meal's own start: a new origin starts them again.
--
-- The player's own MOON is the private part (decision 23): their tally of the MOON they earned at the meal (the points of
-- every grant of a kind in deps.earnKinds: the meal's, the toasts', the chef's and the play grants) is kept apart from
-- the totals, never passes through `totals` or the Summary attribute, and goes out through deps.moonChanged alone
-- (FoodBondWorld sends it to that player on the OwnMoon remote). It is sent at their CHECK and again whenever a grant
-- of that meal lands within deps.lateSeconds after it: the meal's own MEAL and CHEF grants land when the meal ends,
-- after the CHECK, once the player's meal record is gone.
--
--   FoodSummary.new(deps) -> FoodSummary
--   granted(player, grant)      ProfileApi.granted's listener: a PERFECT or a new classic wrap of the player's meal is tallied,
--       and the MOON of an earning grant added to their own tally (a late one re-sends it)
--   spilled(player, count)      the Spill event's: the player's meal has `count` spills
--   write(key) -> boolean       the table's summary written on its tablet; false, with a warning once per table, when the
--       table has no tablet
--   checked(player, key) -> boolean   a CHECK at the table: write(key), then the player's own MOON for the summary just
--       written sent through deps.moonChanged (only sent to diners with their own record),
--       and again to each other diner of the table who has checked already, whose tablet's SummaryAt it replaced
--   moonOf(player) -> number    the player's own MOON of their latest meal (0 with none)
--   reset()                     forgets every tally (a new Building)
-- Types: Deps, FoodSummary. Values: deps.codec is the runtime's JSON encoder and decoder, deps.playKind ProfileApi.Kind.Play,
-- deps.earnKinds the kinds whose points are MOON earned at a meal (a set), deps.lateSeconds Kit.Food.Eat.Summary.LateSeconds;
-- the attribute names are EatDepthNames.ATTR (Summary, SummaryAt), the grant id prefixes EatDepthNames.GRANT.
-- ModuleScript at ServerScriptService.DalbitFood.FoodSummary. Mirror of
-- studio/services/ServerScriptService/DalbitFood/FoodSummary.luau.
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")
local ProfileKinds = require("../../ReplicatedStorage/DalbitProfile/ProfileKinds")
local FoodState = require("./FoodState")
local MealSummaryRules = require("../../ReplicatedStorage/DalbitFood/MealSummaryRules")

-- players and the tablet Model: Instances, typed as any so the offline luau-analyze, which has no Roblox type
-- definitions, reports only real problems
type Inst = any

export type Grant = { kind: string, id: string, points: number }
export type Deps = {
	st: FoodState.State,
	codec: MealSummaryRules.Codec,
	playKind: string, -- the grant kind a PERFECT or wrap grant has (ProfileApi.Kind.Play)
	earnKinds: { [string]: boolean }, -- the grant kinds whose points are MOON earned at a meal
	lateSeconds: number, -- how long after a CHECK a grant of that meal still counts and is sent
	moonChanged: (player: Inst, at: number, moon: number) -> (), -- the player's own MOON for the summary written at `at`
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
	checked: (player: Inst, key: string) -> boolean,
	moonOf: (player: Inst) -> number,
	prune: () -> (),
	reset: () -> (),
}

-- a player's tally for a single origin
-- (moon: their own MOON of it; at: SummaryAt of the summary their CHECK wrote, nil before one)
type Tally = {
	userId: number,
	perfect: number,
	wraps: { MealSummaryRules.WrapLine },
	spills: number,
	moon: number,
	at: number?,
}

local ATTR, GRANT = EatDepthNames.ATTR, EatDepthNames.GRANT

local FoodSummaryModule = {}

function FoodSummaryModule.new(deps: Deps): FoodSummary
	local tallies: { [string]: Tally } = {}
	local latest: { [number]: string } = {}
	local warned: { [string]: boolean } = {}

	local function tallyOf(player: Inst, meal: FoodState.Meal?): Tally?
		if meal == nil then
			return nil
		end
		local id = meal.origin.id
		local tally = tallies[id]
		if tally == nil then
			tally = { userId = player.UserId, perfect = 0, wraps = {}, spills = 0, moon = 0, at = nil }
			tallies[id] = tally
		end
		latest[player.UserId] = id
		return tally
	end

	local function expired(tally: Tally): boolean
		return tally.at == nil or deps.now() - tally.at > deps.lateSeconds
	end

	local function prune()
		local active: { [string]: boolean } = {}
		for _, records in { deps.st.meals, deps.st.tabs } do
			for _, meal in records do
				active[meal.origin.id] = true
			end
		end
		for id, tally in tallies do
			if active[id] ~= true and expired(tally) then
				tallies[id] = nil
				if latest[tally.userId] == id then
					latest[tally.userId] = nil
				end
			end
		end
	end

	-- MEAL and CHEF carry the id after their kind. A delayed grant never falls through to another visit.
	local function grantOrigin(grant: Grant): string?
		if grant.kind == ProfileKinds.Kind.Meal or grant.kind == ProfileKinds.Kind.Chef then
			return string.match(grant.id, "^[^:]+:(.+)$")
		elseif string.sub(grant.id, 1, #GRANT.Bond) == GRANT.Bond then
			return string.sub(grant.id, #GRANT.Bond + 1)
		elseif string.sub(grant.id, 1, #GRANT.Perfect) == GRANT.Perfect then
			return string.match(string.sub(grant.id, #GRANT.Perfect + 1), "^(.+):%d+$")
		end
		return nil
	end

	local function earningTally(player: Inst, grant: Grant): Tally?
		local id = grantOrigin(grant)
		local meal, tab = deps.st.meals[player], deps.st.tabs[player]
		if id == nil or (meal ~= nil and meal.origin.id == id) then
			return tallyOf(player, meal)
		end
		if tab ~= nil and tab.origin.id == id then
			return tallyOf(player, tab)
		end
		local late = tallies[id]
		return if late ~= nil and late.userId == player.UserId and not expired(late) then late else nil
	end

	local function tallyPlay(tally: Tally, grant: Grant)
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

	local function granted(player: Inst, grant: Grant)
		if deps.earnKinds[grant.kind] ~= true then
			return
		end
		-- ProfileRules.outside namespaces each Play id before ProfileGrant publishes it.
		if grant.kind == deps.playKind then
			local prefix = string.lower(deps.playKind) .. ":"
			if string.sub(grant.id, 1, #prefix) == prefix then
				grant = { kind = grant.kind, id = string.sub(grant.id, #prefix + 1), points = grant.points }
			end
		end
		local tally = earningTally(player, grant)
		if tally == nil then
			return
		end
		if grant.kind == deps.playKind then
			tallyPlay(tally, grant)
		end
		tally.moon += grant.points
		if tally.at ~= nil then
			deps.moonChanged(player, tally.at, tally.moon)
		end
	end

	local function spilled(player: Inst, count: number)
		local tally = tallyOf(player, deps.st.meals[player])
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
			for _, meal in records do
				if meal.key == key then
					for _, n in meal.items do
						summary.dishes += n
					end
					local tally = tallies[meal.origin.id]
					if tally ~= nil then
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

	-- the table's summary on its tablet: the SummaryAt written, nil without a tablet (warned once per table)
	local function writeAt(key: string): number?
		local tablet = deps.tabletOf(key)
		if tablet == nil then
			if warned[key] ~= true then
				warned[key] = true
				deps.say("the table " .. key .. " has no tablet: its meal summary is not shown")
			end
			return nil
		end
		local at = deps.now()
		tablet:SetAttribute(ATTR.Summary, MealSummaryRules.encode(totals(key), deps.codec))
		tablet:SetAttribute(ATTR.SummaryAt, at)
		return at
	end

	local function write(key: string): boolean
		return writeAt(key) ~= nil
	end

	local function checked(player: Inst, key: string): boolean
		local at = writeAt(key)
		if at == nil then
			return false
		end
		local tally = tallyOf(player, FoodState.mealAt(deps.st, player, key))
		if tally ~= nil then
			tally.at = at
		end
		-- the table's SummaryAt is new for everyone: each diner of it who has checked already is sent their MOON for it again
		for _, records in { deps.st.meals, deps.st.tabs } do
			for diner, meal in records do
				local theirs = tallies[meal.origin.id]
				if meal.key == key and theirs ~= nil and theirs.at ~= nil then
					theirs.at = at
					deps.moonChanged(diner, at, theirs.moon)
				end
			end
		end
		return true
	end

	return {
		granted = granted,
		spilled = spilled,
		write = write,
		checked = checked,
		moonOf = function(player: Inst): number
			local tally = tallies[latest[player.UserId]]
			return if tally ~= nil then tally.moon else 0
		end,
		prune = prune,
		reset = function()
			table.clear(latest)
			table.clear(tallies)
			table.clear(warned)
		end,
	}
end

return table.freeze(FoodSummaryModule)
