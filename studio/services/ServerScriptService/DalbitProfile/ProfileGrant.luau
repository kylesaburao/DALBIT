--!strict
-- ProfileGrant: a ledger entry as the Grant ProfileApi.granted publishes. Pure Luau on the entry's values, no Roblox API.
--
--   ProfileGrant.of(e) -> Grant?        the grant of a ledger entry (ProfileRules'), nil for an entry that is the
--                                       profile's bookkeeping (ProfileKinds.Silent) or has no kind (a counted stat)
--   ProfileGrant.enter(id, area) -> Grant   the Enter grant: points 0, the area entered
--   ProfileGrant.order(id, tableKey) -> Grant   the Order grant: points 0, the table ordered at
--   ProfileGrant.stats(e) -> { [string]: number }   the stat increments an entry carries (empty when none)
-- Grant: { kind (ProfileKinds.Kind), points (final, after the multiplier), id, area?, role?, jobStat?, rank?, star?, item?,
-- tableKey?, count? }. From the entry: points its points (0 when none); area a Visit's or Meal's area; role a Shift's or Job's role; jobStat a Job's sole unit counter; star
-- a Celeb's or Card's star; item the item a purchase, gift or title names; tableKey a Meal's seat key; count a Toast's
-- people at the table. A Gifted entry (an item given to this player) is kind GiftReceived.
-- Types: Grant. Owner: ProfileApi. Offline test: tests/profile_api.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileGrant. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileGrant.luau.
local ProfileKinds = require("../../ReplicatedStorage/DalbitProfile/ProfileKinds")

local ProfileGrant = {}

export type Grant = {
	kind: string,
	points: number,
	id: string,
	at: number?,
	area: string?,
	role: string?,
	jobStat: string?,
	rank: string?,
	star: string?,
	item: string?,
	tableKey: string?,
	count: number?,
}

local K = ProfileKinds.Kind

local function firstKey(t: any): string?
	if type(t) ~= "table" then
		return nil
	end
	for key in t do
		return key
	end
	return nil
end

local function stringOf(x: any): string?
	return if type(x) == "string" then x else nil
end

-- ProfileShift.job carries at most one counter. Ambiguous entries prove no specific job.
local function jobStat(stats: unknown): string?
	if type(stats) ~= "table" then
		return nil
	end
	local result: string? = nil
	for name, delta in stats :: { [unknown]: unknown } do
		if result ~= nil or type(name) ~= "string" or delta ~= 1 then
			return nil
		end
		result = name
	end
	return result
end

function ProfileGrant.of(e: any): Grant?
	if type(e) ~= "table" or type(e.kind) ~= "string" or ProfileKinds.Silent[e.kind] == true then
		return nil
	end
	local onceKey = if type(e.once) == "table" then stringOf(e.once.key) else nil
	local kind: string = if e.kind == K.Gifted then K.GiftReceived else e.kind
	local star = if kind == K.Card then onceKey elseif type(e.met) == "table" then stringOf(e.met[1]) else nil
	return {
		kind = kind,
		points = if type(e.points) == "number" then e.points else 0,
		id = e.id,
		area = if kind == K.Visit then onceKey elseif kind == K.Meal then stringOf(e.area) else nil,
		role = if kind == K.Shift then firstKey(e.shifts) elseif kind == K.Job then stringOf(e.role) else nil,
		jobStat = if kind == K.Job then jobStat(e.stats) else nil,
		star = star,
		item = stringOf(e.item) or stringOf(e.gave),
		tableKey = stringOf(e.tableKey),
		count = if type(e.people) == "number" then e.people else nil,
	}
end

function ProfileGrant.enter(id: string, area: string): Grant
	return { kind = K.Enter, points = 0, id = id, area = area }
end

function ProfileGrant.order(id: string, tableKey: string): Grant
	return { kind = K.Order, points = 0, id = id, tableKey = tableKey }
end

function ProfileGrant.stats(e: any): { [string]: number }
	local out: { [string]: number } = {}
	if type(e) == "table" and type(e.stats) == "table" then
		for name, n in e.stats do
			if type(name) == "string" and type(n) == "number" then
				out[name] = n
			end
		end
	end
	return out
end

return table.freeze(ProfileGrant)
