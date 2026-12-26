--!strict
-- Pure admission and commit of immutable section operations. Server-injected
-- reducers decide membership and rewards. Projection never credits provisional
-- funds. A successful save owns delivery of the returned effects.
-- Offline: ServerScriptService/DalbitFood/tests/wrap_recovery.luau.
local Sections = require("./ProfileSections")
local Payments = require("./ProfilePayments")
local Kind = require("./ProfileKinds").Kind
local Progress = {}
type Paid = { [string]: boolean }
type Effects = { any }
export type Goal = { token: string, paymentId: string? }

function Progress.grantId(kind: string, id: string): string
	return string.lower(kind) .. ":" .. id
end

function Progress.owned(name: string, R: any): boolean
	return (R.wraps ~= nil and R.wraps.name == name) or (R.goals ~= nil and R.goals.name == name)
end

function Progress.preflight(raw: any, R: any)
	if raw == nil or (R.wraps == nil and R.goals == nil and R.legacyGoals == nil) then
		return
	end
	assert(type(raw) == "table", "ProfileProgress: malformed profile")
	local version = raw.v
	assert(
		version == nil or (type(version) == "number" and version >= 1 and version <= R.version and version % 1 == 0),
		"ProfileProgress: unsupported profile version"
	)
	local sections = raw.sections
	if sections == nil then
		return
	end
	assert(type(sections) == "table", "ProfileProgress: malformed sections")
	if R.wraps ~= nil then
		R.wraps.prepare(sections[R.wraps.name])
	end
	if R.goals ~= nil then
		local data = sections[R.goals.name]
		assert(data == nil or (type(data) == "table" and Sections.safe(data)), "ProfileProgress: unsafe goals")
	elseif R.legacyGoals ~= nil then
		R.legacyPage(sections[R.legacyGoals], nil)
	end
end

function Progress.prepare(out: any, seen: Paid, R: any)
	local goals = R.goals
	if goals ~= nil then
		out.sections[goals.name] = goals.prepare(out.sections[goals.name], seen)
	elseif R.legacyGoals ~= nil then
		out.sections[R.legacyGoals] = R.legacyPage(out.sections[R.legacyGoals], nil)
	end
	local wraps = R.wraps
	if wraps ~= nil then
		local book = wraps.prepare(out.sections[wraps.name])
		for classic in wraps.ids do
			local id = Progress.grantId(Kind.Play, wraps.prefix .. classic)
			if seen[id] == true then
				book = book or { [wraps.found] = {} }
				book[wraps.found][classic] = true
			end
		end
		out.sections[wraps.name] = book
	end
end

function Progress.snapshot(out: any, e: any, R: any): any
	if R.goals ~= nil then
		assert(e.sections[R.goals.name] == nil, "ProfileProgress: goals snapshot refused")
	elseif R.legacyGoals ~= nil then
		local name = R.legacyGoals
		if e.sections[name] ~= nil then
			e = table.clone(e)
			e.sections = table.clone(e.sections)
			e.sections[name] = R.legacyPage(e.sections[name], out.sections[name])
		end
	end
	local wraps = R.wraps
	if wraps ~= nil and e.sections[wraps.name] ~= nil then
		e = table.clone(e)
		e.sections = table.clone(e.sections)
		e.sections[wraps.name] = wraps.preserve(out.sections[wraps.name], e.sections[wraps.name])
	end
	return e
end

local function immutable(value: any): any
	if type(value) == "table" then
		for _, child in value do
			immutable(child)
		end
		table.freeze(value)
	end
	return value
end

function Progress.goal(session: any, op: Goal, R: any): boolean
	if R.goals == nil or type(op.token) ~= "string" or op.token == "" then
		return false
	end
	local entry = table.freeze({ id = op.token, goal = immutable(Sections.copy(op)) })
	table.insert(session.ledger.entries, entry)
	return true
end

function Progress.discover(session: any, classic: string, token: string, R: any): boolean
	local wraps = R.wraps
	if wraps == nil or not wraps.valid(classic) then
		return false
	end
	local stored = session.stored
	local book = if stored ~= nil then stored.sections[wraps.name] else nil
	if book ~= nil and book[wraps.found][classic] == true then
		return false
	end
	for _, e in session.ledger.entries do
		if e.wrap ~= nil and e.wrap.classic == classic then
			return false
		end
	end
	local points = R.earn.Wrap
	local factor = session.memory.factor
	if factor ~= nil and R.multiplier ~= nil then
		points = R.multiplier.scale(Kind.Play, points, factor())
	end
	local op = table.freeze({
		token = token,
		classic = classic,
		grantId = Progress.grantId(Kind.Play, wraps.prefix .. classic),
		points = points,
		word = R.wrapWord,
	})
	table.insert(session.ledger.entries, table.freeze({ id = token, wrap = op }))
	return true
end

local function wrap(out: any, op: any, seen: Paid, effects: Effects, R: any): number
	local wraps = R.wraps
	local book, award, ack = wraps.apply(out.sections[wraps.name], op, seen)
	out.sections[wraps.name] = book
	if ack then
		table.insert(effects, {
			id = op.grantId,
			kind = Kind.Play,
			points = op.points,
			word = op.word,
			stats = { [wraps.stat] = 1 },
			token = op.token,
		})
	end
	if not award then
		return 0
	end
	seen[op.grantId] = true
	table.insert(out.grants, op.grantId)
	out.stats[wraps.stat] = (out.stats[wraps.stat] or 0) + 1
	return op.points
end

function Progress.apply(out: any, e: any, seen: Paid, effects: Effects, R: any, projection: boolean): number
	if e.wrap ~= nil then
		return if projection then 0 else wrap(out, e.wrap, seen, effects, R)
	end
	local goals = R.goals
	local name = goals.name
	local section, rewards = goals.apply(out.sections[name], e.goal)
	assert(Sections.safe(section), "ProfileProgress: unsafe goal result")
	local purchases = Payments.sections(out, { sections = { [name] = section } }, R)
	if purchases ~= nil then
		section[R.purchaseField] = purchases
	end
	out.sections[name] = section
	if projection then
		return 0
	end
	local amount = 0
	for _, reward in rewards do
		local id = Progress.grantId(Kind.Fixed, reward.id)
		if seen[id] ~= true then
			seen[id] = true
			table.insert(out.grants, id)
			table.insert(
				effects,
				{ id = id, kind = Kind.Fixed, points = reward.points, word = reward.word, token = e.id }
			)
			amount += reward.points
		end
	end
	return amount
end

return table.freeze(Progress)
