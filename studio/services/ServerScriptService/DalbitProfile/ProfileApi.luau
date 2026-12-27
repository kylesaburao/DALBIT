--!strict
-- ProfileApi: the profile's owner API for the other server systems (the roles slice, the title and quest systems): what
-- the profile publishes and the grants and saved data it takes. Require it from ServerScriptService.DalbitProfile. The
-- profile server binds the working side at start (ProfileApiRuntime); a call before that, or for a player without a
-- ready session here, warns and gives false or nil.
--
--   Signals (ProfileSignal; connect with :Connect and keep the connection)
--     ProfileApi.granted    (player, Grant)   after every grant lands in the session ledger, its points final (after
--                           the play multiplier); Grant (ProfileGrant): { kind, points, id, area?, role?, jobStat?, rank?, star?,
--                           item?, tableKey?, count? }. Kinds are ProfileApi.Kind: Meal, Toast, Job, Shift, Visit,
--                           Daily, Celeb, Card, Umbra, Chef, Spill, Fixed, Play, Buy, Gift, GiftReceived, Refund, Pack,
--                           Premium, Title and Unlock fire as grants land. Enter (points 0, area) fires on every entry to an
--                           area, not only the once-ever Visit. Order (points 0, tableKey) fires on each accepted
--                           tablet order. Rank (points 0, role, rank) fires on each rank-up of a role's ladder. Team is
--                           declared and not fired yet: Team grants arrive as Play through grantPlay.
--     ProfileApi.loaded     (player)   once per session, when the player's saved profile has loaded (at join, or later
--                           when a retry or a save succeeded)
--     ProfileApi.closed     (player)   after leave saves settle, including shutdown
--     ProfileApi.fed        (worker, diner, ticket)   once on a verified Carry to a seated player. No grant.
--     ProfileApi.stat       (player, statName, delta)   on every stat bump (a counter a grant carries)
--     ProfileApi.purchased  (player, itemId, currency, gift, paymentId?)   a shop item bought: currency ProfileApi.Currency.Moon or
--                           Robux; gift true when the buyer paid for another player. For a Robux pack itemId is the pack
--                           key; a gift bought with Robux fires for the buyer when they are in this server.
--   Grants
--     ProfileApi.grantFixed(player, id, points, word) -> boolean    points never multiplied; each id counts once; the
--                           toast reads "+N MOON <word>"
--     ProfileApi.grantPlay(player, id, points, word, quiet?) -> boolean     as grantFixed, multiplied (VIP 1.5x,
--                           DOUBLE MOON 2x, both 3x, STAFF none; rounded to the nearest whole, halves up). quiet true:
--                           the points land, count in the ledger and fire granted as usual, with no "+N MOON" toast
--     ProfileApi.grantTitle(player, titleId) -> boolean             an earned Catalogue title, owned from then on
--     ProfileApi.bump(player, stat, delta) -> boolean               a counted stat with no MOON: delta (a whole number
--                           above 0) more of a Kit.Profile.Counters name (greatSets and the like), in the session ledger
--                           like a grant's counter; fires stat, and an earned title the count reaches is owned from then
--                           on; false with a warning for an unknown stat, a bad delta or a player with no loaded profile
--   Saved sections
--     discoverWrap(player, classic) queues a validated discovery and reports known novelty only.
--     goal(player, operation) submits a goal event in ledger mode. refreshed fires after a successful save.
--     stat, fed and purchased accept trailing Source metadata for replayable events.
--     ProfileApi.section(player, name) -> { [string]: any }?        the section's saved table (a copy), nil when none
--     ProfileApi.setSection(player, name, data) -> boolean          save a JSON-safe table; the last write in a session
--                           wins per section; false for a bad name or value, or data equal to what is saved
--   Reading
--     ProfileApi.read(player) -> Read?   { authoritative (saved sections known), sessionOnly (no backing store), canGiftMoon (MOON gifts available),
--                           acceptingWork (can book a new paid shift), nightsOut, meals (the saved meals-eaten count), umbraFound (UMBRA found
--                           once ever, the flag UMBRA INITIATE reads), album (the card ids, the star
--                           ids, sorted), titles (the title ids the player can use: owned,
--                           earned, VIP's through the pass), roles (the roster roles usable: the free ones, those a role
--                           lock or its pass opened, those with a saved shift, every role for STAFF), ranks ({ [role] =
--                           { shifts, rank, nextAt, nextName } } for each ladder), owns(itemId) -> boolean (whether the profile
--                           owns the Catalogue item: the record the SHOP and OWNED tabs read, bought, given, earned or
--                           unlocked; never true for an item only usable through STAFF or the VIP pass; false for a
--                           non-string id; as of this read) }; nil without a ready session
--   ProfileApi.workRead(player) -> WorkRead?   same current role eligibility, ranks and acceptingWork as read, nil until ready
--   ProfileApi.onBookingsReady(fn)  deliver the initial DJ selection once, returning cancellation
--   ProfileApi.bookings()             optional DJ booking authority, fixed at bind
--   ProfileApi.bind(backend)             the profile server's, once at start
-- Types: Grant, Read, WorkRead, Rank, Backend. Owner: the profile server. Offline test: tests/profile_api.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileApi. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileApi.luau.
local ProfileBookings = require("./ProfileBookings")
local ProfileGrant = require("./ProfileGrant")
local ProfileKinds = require("../../ReplicatedStorage/DalbitProfile/ProfileKinds")
local ProfileSignal = require("./ProfileSignal")

local ProfileApi = {}

export type Grant = ProfileGrant.Grant
export type Source = { token: string, at: number }
export type GoalOperation = { token: string, paymentId: string? }
export type Rank = { shifts: number, rank: string, nextAt: number?, nextName: string? }
export type WorkRead = {
	acceptingWork: boolean,
	roles: { string },
	ranks: { [string]: Rank },
}
export type Read = {
	authoritative: boolean,
	sessionId: string,
	goalLedger: boolean,
	sessionOnly: boolean,
	canGiftMoon: boolean,
	acceptingWork: boolean,
	nightsOut: number,
	meals: number,
	umbraFound: boolean,
	album: { string },
	titles: { string },
	roles: { string },
	ranks: { [string]: Rank },
	owns: (itemId: string) -> boolean,
}
export type Backend = {
	bookings: ProfileBookings.Api?,
	grantFixed: (player: Player, id: string, points: number, word: string) -> boolean,
	grantPlay: (player: Player, id: string, points: number, word: string, quiet: boolean?) -> boolean,
	grantTitle: (player: Player, titleId: string) -> boolean,
	section: (player: Player, name: string) -> { [string]: any }?,
	setSection: (player: Player, name: string, data: { [string]: any }) -> boolean,
	read: (player: Player) -> Read?,
	workRead: (player: Player) -> WorkRead?,
	discoverWrap: (player: Player, classic: string) -> boolean,
	goal: (player: Player, op: GoalOperation) -> boolean,
	bump: (player: Player, stat: string, delta: number, source: Source?) -> boolean,
}

ProfileApi.Kind = ProfileKinds.Kind
ProfileApi.Currency = table.freeze({ Moon = "Moon", Robux = "Robux" })

ProfileApi.refreshed = ProfileSignal.new() :: ProfileSignal.Signal<Player>
ProfileApi.closed = ProfileSignal.new() :: ProfileSignal.Signal<Player>
ProfileApi.loaded = ProfileSignal.new() :: ProfileSignal.Signal<Player>
ProfileApi.granted = ProfileSignal.new() :: ProfileSignal.Signal<Player, Grant>
ProfileApi.stat = ProfileSignal.new() :: ProfileSignal.Signal<Player, string, number, Source?>
ProfileApi.fed = ProfileSignal.new() :: ProfileSignal.Signal<Player, Player, number, Source?>
ProfileApi.purchased = ProfileSignal.new() :: ProfileSignal.Signal<Player, string, string, boolean, string?, Source?>

-- the working side, set once by the profile server (bind); until then every call warns
local backend: Backend? = nil
local startup = ProfileBookings.startup()
ProfileApi.onBookingsReady = startup.watch

local function unbound(call: string)
	warn("DalbitProfile: ProfileApi." .. call .. " before the profile server has started")
end

function ProfileApi.bookings(): ProfileBookings.Api?
	return if backend ~= nil then backend.bookings else nil
end

function ProfileApi.bind(b: Backend)
	if backend ~= nil then
		warn("DalbitProfile: ProfileApi.bind called twice; the first binding stays")
		return
	end
	backend = b
	startup.bind(b.bookings)
end

function ProfileApi.grantFixed(player: Player, id: string, points: number, word: string): boolean
	if backend == nil then
		unbound("grantFixed")
		return false
	end
	return backend.grantFixed(player, id, points, word)
end

function ProfileApi.grantPlay(player: Player, id: string, points: number, word: string, quiet: boolean?): boolean
	if backend == nil then
		unbound("grantPlay")
		return false
	end
	return backend.grantPlay(player, id, points, word, quiet)
end

function ProfileApi.grantTitle(player: Player, titleId: string): boolean
	if backend == nil then
		unbound("grantTitle")
		return false
	end
	return backend.grantTitle(player, titleId)
end

function ProfileApi.discoverWrap(player: Player, classic: string): boolean
	if backend == nil then
		unbound("discoverWrap")
		return false
	end
	return backend.discoverWrap(player, classic)
end

function ProfileApi.goal(player: Player, op: GoalOperation): boolean
	if backend == nil then
		unbound("goal")
		return false
	end
	return backend.goal(player, op)
end

function ProfileApi.bump(player: Player, stat: string, delta: number, source: Source?): boolean
	if backend == nil then
		unbound("bump")
		return false
	end
	return backend.bump(player, stat, delta, source)
end

function ProfileApi.section(player: Player, name: string): { [string]: any }?
	if backend == nil then
		unbound("section")
		return nil
	end
	return backend.section(player, name)
end

function ProfileApi.setSection(player: Player, name: string, data: { [string]: any }): boolean
	if backend == nil then
		unbound("setSection")
		return false
	end
	return backend.setSection(player, name, data)
end

function ProfileApi.read(player: Player): Read?
	if backend == nil then
		unbound("read")
		return nil
	end
	return backend.read(player)
end

function ProfileApi.workRead(player: Player): WorkRead?
	if backend == nil then
		unbound("workRead")
		return nil
	end
	return backend.workRead(player)
end

return table.freeze(ProfileApi)
