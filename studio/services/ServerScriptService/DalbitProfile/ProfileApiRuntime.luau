--!strict
-- ProfileApiRuntime: the working side of ProfileApi, on the profile server's own functions. It makes the grants other
-- systems ask for (through ProfileRules, so each is checked and counted once), reads sections and the profile, and
-- publishes the signals when the server tells it a grant landed, an area was entered or a purchase was made. Every
-- server function it needs comes in through the Deps, so the offline tests drive it with fakes.
--
--   ProfileApiRuntime.new(d) -> Runtime    binds ProfileApi to the profile's rules (d.api.bind)
--   ProfileApiRuntime.rolesOf(staff) -> { string }   the distinct roles of Kit.Npc.Staff's roster, in its order
--   runtime.loaded(player, s)              the player's profile has loaded (the server calls it once ready): fires loaded,
--                                          once per state however often it is called
--   runtime.landed(player, entry)          a grant rule's entry landed in the ledger: fires granted (the entry's Grant)
--                                          and stat (each stat it carries)
--   runtime.enter(player, state, area)     the player entered an area: fires granted with an Enter grant
--   runtime.order(player, state, tableKey)   a tablet order was accepted: fires granted with an Order grant (points 0)
--   runtime.purchased(player, itemId, currency, gift, paymentId?)   fires purchased
--   runtime.storeItem(player, state, itemId, gifted, buyer, receiptId)   a Robux store item landed for the player: fires granted
--                                          (GiftReceived for a gift, else Premium) and purchased for its buyer (the
--                                          player; for a gift, `buyer`, nil when they are not in this server)
--   runtime.storeMoon(player, state, moon, itemId, receiptId)   MOON bought with Robux landed (a pack, or a premium item the player
--                                          already owned, itemId): fires granted (Pack) and purchased
-- grantPlay(player, id, points, word, quiet?) passes quiet on to grant (the server skips the points toast for true; the
-- points land, count and fire granted as for any grant).
-- bump(player, stat, delta) (ProfileApi's) counts through Rules.count: a counter of Kit.Profile.Counters, delta a whole
-- number above 0, no MOON; the stat signal fires as the entry lands.
-- d: { api (ProfileApi), Rules, R, Catalogue, now, usable, ranksOf, stateOf, viewOf, isStaff, grant, changed, say }: usable(v,
-- staff, session) the roster roles a view may work and ranksOf(v) its ladders (ProfileRoles'); grant and changed the server's: the
-- toast and the save; stateOf(player) the state of a player whose profile is loaded here, else nil; say(key, message) a
-- warning, once per key. A call for a player with no loaded profile warns and gives false or nil.
-- Types: Deps, Runtime. Owner: the profile server. Offline test: tests/profile_api.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileApiRuntime. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau.
-- refreshed announces committed sections before delivering their verified grant effects.
local ProfileBookings = require("./ProfileBookings")
local ProfileApi = require("./ProfileApi")
local ProfileGrant = require("./ProfileGrant")
local ProfileKinds = require("../../ReplicatedStorage/DalbitProfile/ProfileKinds")
local ProfileState = require("./ProfileState")

local ProfileApiRuntime = {}

export type Deps = {
	bookings: ProfileBookings.Api?,
	api: typeof(ProfileApi),
	sessionOnly: boolean?,
	canGiftMoon: boolean,
	Rules: any,
	R: any,
	Catalogue: any,
	now: () -> number,
	usable: (v: any, staff: boolean, session: any) -> { string },
	ranksOf: (v: any) -> { [string]: ProfileApi.Rank },
	stateOf: (player: Player) -> ProfileState.State?,
	viewOf: (player: Player, s: ProfileState.State) -> any,
	isStaff: (player: Player) -> boolean,
	grant: (player: Player, s: ProfileState.State, ok: boolean, e: any, quiet: boolean?) -> boolean,
	changed: (player: Player, s: ProfileState.State) -> (),
	notify: ((Player, any) -> ())?,
	say: (key: string, message: string) -> (),
}
export type Runtime = {
	refreshed: (Player, ProfileState.State, { effects: { any }? }) -> (),
	loaded: (player: Player, s: ProfileState.State) -> (),
	landed: (player: Player, entry: any) -> (),
	enter: (player: Player, s: ProfileState.State, area: string) -> (),
	order: (player: Player, s: ProfileState.State, tableKey: string) -> (),
	purchased: (player: Player, itemId: string, currency: string, gift: boolean, paymentId: string?) -> (),
	storeItem: (
		player: Player,
		s: ProfileState.State,
		itemId: string,
		gifted: boolean,
		buyer: Player?,
		receiptId: string
	) -> (),
	storeMoon: (player: Player, s: ProfileState.State, moon: number, itemId: string?, receiptId: string) -> (),
}

-- the rule reasons that are not worth a warning: a repeat of a grant already counted
local QUIET = table.freeze({ granted = true, owned = true, same = true })

function ProfileApiRuntime.rolesOf(staff: { any }): { string }
	local seen: { [string]: boolean } = {}
	local roles: { string } = {}
	for _, member in staff do
		local role = member.role
		if type(role) == "string" and not seen[role] then
			seen[role] = true
			table.insert(roles, role)
		end
	end
	return roles
end

function ProfileApiRuntime.new(d: Deps): Runtime
	local Rules, R = d.Rules, d.R
	local enters = 0
	local orders = 0
	local stored = 0
	local announced: { [ProfileState.State]: boolean } = {}
	setmetatable(announced, { __mode = "k" })
	local K = ProfileKinds.Kind

	-- a grant of the store's, which has no ledger entry here: its id from the session's and a count
	local function storeGrant(player: Player, s: ProfileState.State, kind: string, points: number, itemId: string?)
		stored += 1
		local id = string.format("%s:store:%d", s.session.id, stored)
		d.api.granted:Fire(player, { kind = kind, points = points, id = id, item = itemId })
	end

	local function stateFor(call: string, player: Player): ProfileState.State?
		local s = d.stateOf(player)
		if s == nil then
			d.say(
				call,
				"DalbitProfile: ProfileApi." .. call .. " for " .. tostring(player) .. ", who has no profile here"
			)
		end
		return s
	end

	-- the rule's result: its reason warned unless it is a quiet one
	local function outcome(call: string, player: Player, ok: boolean, why: any): boolean
		if not ok and QUIET[why] ~= true then
			d.say(
				call .. ":" .. tostring(why),
				"DalbitProfile: ProfileApi." .. call .. " for " .. tostring(player) .. ": " .. tostring(why)
			)
		end
		return ok
	end

	local function earn(
		call: string,
		rule: (any, any, any) -> (boolean, any)
	): (Player, string, number, string, boolean?) -> boolean
		return function(player: Player, id: string, points: number, word: string, quiet: boolean?): boolean
			local s = stateFor(call, player)
			if s == nil then
				return false
			end
			local ok, e = rule(s.session, { id = id, points = points, word = word }, R)
			if not outcome(call, player, ok, e) then
				return false
			end
			return d.grant(player, s, ok, e, quiet)
		end
	end

	local function grantTitle(player: Player, titleId: string): boolean
		local s = stateFor("grantTitle", player)
		if s == nil then
			return false
		end
		local ok, e = Rules.title(s.session, titleId, R)
		if not outcome("grantTitle", player, ok, e) then
			return false
		end
		return d.grant(player, s, ok, e)
	end

	local function bump(player: Player, stat: string, delta: number, source: ProfileApi.Source?): boolean
		local s = stateFor("bump", player)
		if s == nil then
			return false
		end
		if type(delta) ~= "number" or delta ~= math.floor(delta) then
			return outcome("bump", player, false, "delta " .. tostring(delta) .. " is not a whole number")
		end
		local ok, e = Rules.count(s.session, stat, delta, d.now(), R)
		if ok and source ~= nil then
			e.source = table.freeze(table.clone(source))
		end
		if not ok then
			return outcome("bump", player, false, "stat " .. tostring(stat) .. " with delta " .. tostring(delta))
		end
		return d.grant(player, s, ok, e)
	end

	local function section(player: Player, name: string): { [string]: any }?
		local s = stateFor("section", player)
		if s == nil then
			return nil
		end
		return Rules.section(s.session, name, R)
	end

	local function setSection(player: Player, name: string, data: { [string]: any }): boolean
		local s = stateFor("setSection", player)
		if s == nil then
			return false
		end
		local ok, e = Rules.setSection(s.session, name, data, R)
		if not outcome("setSection", player, ok, e) then
			return false
		end
		return d.grant(player, s, ok, e)
	end

	local function acceptingWork(s: ProfileState.State): boolean
		return s.ready and not s.leaving
	end

	local function workFields(
		s: ProfileState.State,
		v: any,
		staff: boolean
	): ({ string }, { [string]: ProfileApi.Rank })
		return d.usable(v, staff, s.session), d.ranksOf(v)
	end

	local function workRead(player: Player): ProfileApi.WorkRead?
		local s = stateFor("workRead", player)
		if s == nil then
			return nil
		end
		-- With no entries, merging cannot change passes, unlocks or shifts, even with pending equips.
		local session = s.session
		local ledger = session.ledger
		local v = if ledger.loaded
				and session.stored ~= nil
				and #ledger.entries == 0
			then session.stored
			else d.viewOf(player, s)
		local staff = d.isStaff(player)
		local accepting = acceptingWork(s)
		local roles, ranks = workFields(s, v, staff)
		return { acceptingWork = accepting, roles = roles, ranks = ranks }
	end

	local function read(player: Player): ProfileApi.Read?
		local s = stateFor("read", player)
		if s == nil then
			return nil
		end
		local v = d.viewOf(player, s)
		local staff = d.isStaff(player)
		local album: { string } = {}
		for star in v.album do
			table.insert(album, star)
		end
		table.sort(album)
		-- the owned ids as of this read (the view's `owned`, which the OWNED tab lists), so owns never sees a later change
		local owned: { [string]: boolean } = {}
		for id in v.owned do
			owned[id] = true
		end
		local titles: { string } = {}
		for _, item in d.Catalogue.List do
			if item.slot == d.Catalogue.Title and Rules.usable(v, item.id, staff, R) then
				table.insert(titles, item.id)
			end
		end
		local accepting = acceptingWork(s)
		local nightsOut = Rules.stat(v, ProfileKinds.Stat.NightsOut)
		local meals = Rules.stat(v, ProfileKinds.Stat.Meals)
		local roles, ranks = workFields(s, v, staff)
		return {
			authoritative = s.session.ledger.loaded,
			sessionId = s.session.id,
			goalLedger = R.goals ~= nil,
			sessionOnly = d.sessionOnly == true,
			canGiftMoon = d.canGiftMoon,
			acceptingWork = accepting,
			nightsOut = nightsOut,
			meals = meals,
			umbraFound = v.umbra ~= nil,
			album = album,
			titles = titles,
			roles = roles,
			ranks = ranks,
			owns = function(itemId: string): boolean
				return type(itemId) == "string" and owned[itemId] == true
			end,
		}
	end

	local function landed(player: Player, entry: any)
		local grant = ProfileGrant.of(entry)
		local source = entry.source
		if source == nil then
			source = table.freeze({ token = entry.id, at = d.now() })
			if not table.isfrozen(entry) then
				entry.source = source
			end
		end
		if grant ~= nil then
			grant.at = source.at
			d.api.granted:Fire(player, grant)
		end
		for name, n in ProfileGrant.stats(entry) do
			d.api.stat:Fire(player, name, n, source)
		end
	end

	local function dispatch(player: Player, s: ProfileState.State, effects: { any })
		local notify = d.notify
		for _, entry in effects do
			if d.stateOf(player) ~= s or s.left then
				return
			end
			landed(player, entry)
			if notify ~= nil and not s.leaving then
				notify(player, entry)
			end
		end
	end

	local function refreshed(player: Player, s: ProfileState.State, result: { effects: { any }? })
		if d.stateOf(player) ~= s or s.left then
			return
		end
		local revision = s.session.stored
		if revision == s.session.memory.refreshed then
			return
		end
		s.session.memory.refreshed = revision
		d.api.refreshed:Fire(player)
		if result.effects ~= nil and s.session.stored == revision then
			dispatch(player, s, result.effects)
		end
	end

	local function progress(player: Player, s: ProfileState.State)
		if d.sessionOnly == true then
			s.session.memory.localProgress = true
			local _, _, _, effects = Rules.view(s.session, R)
			local current = s.session.ledger.entries[#s.session.ledger.entries]
			local accepted = {}
			for _, entry in effects do
				if entry.token == current.id then
					table.insert(accepted, entry)
				end
			end
			dispatch(player, s, accepted)
		end
		d.changed(player, s)
	end

	local function discoverWrap(player: Player, classic: string): boolean
		local s = stateFor("discoverWrap", player)
		if s == nil or not Rules.discoverWrap(s.session, classic, R) then
			return false
		end
		local known = s.session.ledger.loaded or d.sessionOnly == true
		progress(player, s)
		return known
	end

	local function goal(player: Player, op: ProfileApi.GoalOperation): boolean
		local s = stateFor("goal", player)
		if s == nil or not Rules.goal(s.session, op, R) then
			return false
		end
		progress(player, s)
		return true
	end

	local purchases = 0
	local function purchased(
		player: Player,
		item: string,
		currency: string,
		gift: boolean,
		paymentId: string?,
		receiptId: string?
	)
		local state = d.stateOf(player)
		local source: ProfileApi.Source? = nil
		if state ~= nil then
			purchases += 1
			local token = receiptId or paymentId or string.format("%s:purchase:%d", state.session.id, purchases)
			source = table.freeze({ token = token, at = d.now() })
		end
		-- Receipt retries keep their ledger identity across sessions. Only the
		-- opt-in reducer persists Robux acknowledgments in the goal section.
		local acknowledgment = if R.goals ~= nil and receiptId ~= nil then receiptId else paymentId
		d.api.purchased:Fire(player, item, currency, gift, acknowledgment, source)
	end
	d.api.bind({
		bookings = d.bookings,
		goal = goal,
		discoverWrap = discoverWrap,
		grantFixed = earn("grantFixed", Rules.fixed),
		grantPlay = earn("grantPlay", Rules.play),
		grantTitle = grantTitle,
		section = section,
		setSection = setSection,
		read = read,
		workRead = workRead,
		bump = bump,
	})

	return {
		loaded = function(player: Player, s: ProfileState.State)
			if not s.session.ledger.loaded or announced[s] == true then
				return
			end
			announced[s] = true
			d.api.loaded:Fire(player)
		end,
		landed = landed,
		refreshed = refreshed,
		enter = function(player: Player, s: ProfileState.State, area: string)
			enters += 1
			d.api.granted:Fire(player, ProfileGrant.enter(string.format("%s:enter:%d", s.session.id, enters), area))
		end,
		order = function(player: Player, s: ProfileState.State, tableKey: string)
			orders += 1
			d.api.granted:Fire(player, ProfileGrant.order(string.format("%s:order:%d", s.session.id, orders), tableKey))
		end,
		purchased = purchased,
		storeItem = function(
			player: Player,
			s: ProfileState.State,
			itemId: string,
			gifted: boolean,
			buyer: Player?,
			receiptId: string
		)
			storeGrant(player, s, if gifted then K.GiftReceived else K.Premium, 0, itemId)
			if not gifted then
				purchased(player, itemId, d.api.Currency.Robux, false, nil, receiptId)
			elseif buyer ~= nil then
				purchased(buyer, itemId, d.api.Currency.Robux, true, nil, receiptId)
			end
		end,
		storeMoon = function(player: Player, s: ProfileState.State, moon: number, itemId: string?, receiptId: string)
			storeGrant(player, s, K.Pack, moon, itemId)
			if itemId ~= nil then
				purchased(player, itemId, d.api.Currency.Robux, false, nil, receiptId)
			end
		end,
	}
end

return table.freeze(ProfileApiRuntime)
