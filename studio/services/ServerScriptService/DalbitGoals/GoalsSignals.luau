--!strict
-- GoalsSignals: each ProfileApi signal as one normalized GoalEvent (GoalMatch.Event). Pure Luau, no Roblox API; the rules
-- and names are passed in (GoalsTypes.Rules). ModuleScript at ServerScriptService.DalbitGoals.GoalsSignals.
--
--   GoalsSignals.eventOfGrant(rules, kinds, grant) -> Event?   a granted signal's event (kinds: ProfileApi.Kind, whose
--                                  spellings the grant's kind is matched against), nil for a kind no goal reads (Fixed, Gift,
--                                  Chef, Pack and the rest, and Daily, which only moves NIGHTS OUT). Its delta is one grant,
--                                  whatever its points (Enter carries none). Only the kinds in GoalsConfig.GrantEvents map
--   GoalsSignals.eventOfStat(rules, stat, delta) -> Event?   a counted stat's event (nil unless the delta is a finite positive integer)
--   GoalsSignals.eventOfDelivery(rules, worker, diner) -> Event?   a verified delivery to another player
--   GoalsSignals.eventOfPurchase(rules, currency, gift) -> Event?   a bought item's event (nil for a currency that is not MOON
--                                  or ROBUX)
--   GoalsSignals.eventOfSong(rules) -> Event   one ECLIPSE song danced (GoalsDance decides which track changes count)
--   GoalsSignals.eventOfSet(rules) -> Event   one set rated GOOD or better (DalbitMix's SetRated)
--   GoalsSignals.kindsMissing(rules, kinds) -> { string }   the GoalsNames.Grant spellings kinds (ProfileApi.Kind) lacks
local GoalsTypes = require("./GoalsTypes")

type Rules = GoalsTypes.Rules
type Grant = GoalsTypes.Grant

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

local GoalsSignals = {}

function GoalsSignals.eventOfGrant(rules: Rules, kinds: { [string]: string }, grant: Grant): Event?
	local kind: string? = nil
	local events: { [string]: string } = rules.Config.GrantEvents
	for spelling, goalKind in events do
		if kinds[spelling] == grant.kind then
			kind = goalKind
		end
	end
	if kind == nil then
		return nil
	end
	return {
		kind = kind,
		delta = 1,
		area = grant.area,
		role = grant.role,
		stat = if kind == rules.Names.Kind.Job then grant.jobStat else nil,
		star = grant.star,
		item = grant.item,
		count = grant.count,
	}
end

function GoalsSignals.eventOfStat(rules: Rules, stat: string, delta: number): Event?
	if delta <= 0 or delta >= math.huge or delta ~= math.floor(delta) then
		return nil
	end
	return { kind = rules.Names.Kind.Stat, delta = delta, stat = stat }
end

function GoalsSignals.eventOfDelivery(rules: Rules, worker: Player, diner: Player): Event?
	if diner == worker then
		return nil
	end
	return { kind = rules.Names.Kind.Delivery, delta = 1 }
end

function GoalsSignals.eventOfPurchase(rules: Rules, currency: string, gift: boolean): Event?
	local C = rules.Names.Currency
	if currency ~= C.Moon and currency ~= C.Robux then
		return nil
	end
	return { kind = rules.Names.Kind.Purchase, delta = 1, currency = currency, gift = gift }
end

function GoalsSignals.eventOfSong(rules: Rules): Event
	return { kind = rules.Names.Kind.Song, delta = 1 }
end

function GoalsSignals.eventOfSet(rules: Rules): Event
	return { kind = rules.Names.Kind.Set, delta = 1 }
end

function GoalsSignals.kindsMissing(rules: Rules, kinds: { [string]: string }): { string }
	local missing: { string } = {}
	local names: { [string]: string } = rules.Names.Grant
	for _, spelling in names do
		if kinds[spelling] ~= spelling then
			table.insert(missing, spelling)
		end
	end
	table.sort(missing)
	return missing
end

return table.freeze(GoalsSignals)
