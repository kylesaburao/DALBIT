--!strict
-- ProfileSaves: the profile's writes to its DataStore, for the profile server (ServerScriptService.DalbitProfile.Profile,
-- which owns the per-player states and passes them in).
--   A write: UpdateAsync with ProfileRules' transform, encode(merge(decode(old), ledger)), on a snapshot of the ledger
--     taken as it begins, through StoreRetry; one write per player at a time (a write asked for meanwhile waits for the
--     one in flight, whose snapshot doesn't cover what came after). The transform checks each purchase against the
--     stored balance (ProfileRules.merge, review F3-03); each it refuses is warned, and goes from the player's view at
--     the publish that follows.
--   schedule(player, s, delay): a save due `delay` seconds from now, unless one is due sooner. A scheduled save writes
--     with Kit.Profile.SaveTries tries; a failed one warns (once until a save lands) and is due again AutosaveEvery
--     later while the player stays.
--   bookings (optional): drain the original session before leave. A missed deadline is reported,
--     never an early verdict or release. Shutdown joins running leaves within the driver budget.
--   leave(player, s): the leave (and shutdown) saves (ProfileLeave.settle: LeaveGrace, then up to LeaveRounds writes of
--     LeaveTries tries LeaveGap apart). The state stays in `states`, taking grants, until they settle; a leave that
--     can't save warns. Then the state goes with its gifts still held released (ProfileRules.release: their recipients
--     may buy or be given the items), and s.left is set.
--   flush(player, s): one write of what is unsaved now (waiting for one in flight) with SaveTries tries, for a caller that
--     needs its entry saved before it goes on (the store's receipts and gift intents): (true) when it landed or there was
--     nothing to write, (false, why) otherwise, with no store included.
--   closeAll(): BindToClose's: leaves every state still here and waits (on events, not a poll) until every leave has
--     settled.
-- Deps: the store, the key, the server's publish, landed and states, ProfileRules and its values R, StoreRetry,
-- Kit.Profile, and `world` (the store's UpdateAsync, the task library and warn; nil: d.store's and Roblox's own, the
-- offline test's fakes otherwise). landed(player, s, outcome) gets each landed write's outcome (ProfileRules.saved's: a refused
-- purchase's toast, the held gifts to deliver or cancel) while the write still holds the player's ledger: whatever it
-- adds (a gift's refund) is there before a write waiting on this one, or a leave's next round, looks; a landed
-- that errors is warned and the waiters still go on. The publish follows.
-- Owner: the profile server. Values: Kit.Profile (SaveTries, AutosaveEvery, LeaveGrace, LeaveTries, LeaveGap,
-- LeaveRounds). ModuleScript at ServerScriptService.DalbitProfile.ProfileSaves. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileSaves.luau. Offline test: tests/profile_saves.luau.
local ProfileBookings = require("./ProfileBookings")
local ProfileLeave = require("./ProfileLeave")
local ProfileState = require("./ProfileState")
local StoreSaves = require("./StoreSaves")

type Retry = { tries: number, gap: number } -- StoreRetry's Retry
-- the shared retry (ReplicatedStorage.DalbitShared.StoreRetry), passed in by the server
export type StoreRetry = {
	save: (update: () -> any, retry: Retry, wait: (seconds: number) -> ()) -> (boolean, string?),
}

local NO_STORE = "no DataStore"
local LANDED_FAILED = "DalbitProfile: a landed save's outcome for %s failed (%s)"
-- the warnings: a refused purchase (the item, the player, its price), a failed scheduled save (the player, the error,
-- AutosaveEvery) and a failed leave (the player, the error)
local REFUSED = "DalbitProfile: %s for %s refused at the save: the stored balance can't cover %s MOON (spent elsewhere)"
local NOT_SAVED = "DalbitProfile: profile of %s not saved (%s): tried again within %d s while they stay, and on leaving"
local NOT_SAVED_ON_LEAVING =
	"DalbitProfile: profile of %s not saved on leaving (%s): its unsaved MOON and items are lost"
local SAVE_WARNING = "save" -- the warned key of a failed scheduled save

-- the profile server's per-player state (ProfileState), the fields used here: the session's ledger and stored value, the
-- save flags and the leave's
export type State = ProfileState.State
-- what a landed write settled (ProfileRules.saved): a refusal to toast, the held gifts delivered or cancelled
export type Outcome = {
	effects: { any }?,
	unlocks: { any }?,
	notEnough: boolean,
	deliver: { any },
	cancelled: { any },
	buys: { { id: string, item: string } }?,
}
-- the store's UpdateAsync on a key, the task library's resume (task.spawn of a thread), delay and wait, and warn
export type World = {
	update: ((key: string, transform: (old: any) -> any) -> ())?,
	resume: (thread: thread) -> (),
	delay: (seconds: number, fn: () -> ()) -> (),
	wait: (seconds: number) -> (),
	warn: (message: string) -> (),
}
-- ProfileRules' functions a write calls, with the rules' values R
export type Rules = {
	decode: (raw: any, R: any) -> any,
	encode: (p: any, R: any) -> any,
	merge: (stored: any, ledger: any, R: any, staff: boolean?) -> (any, boolean, { any }, { any }?),
	saved: (session: any, stored: any, covered: number, refused: { any }) -> Outcome,
	release: (session: any) -> { any },
}
export type Deps<P> = {
	bookings: (() -> ProfileBookings.Api?)?,
	store: DataStore?,
	world: World?,
	key: (player: P) -> string,
	publish: (player: P, s: State) -> (),
	closed: ((player: P) -> ())?,
	landed: (player: P, s: State, outcome: Outcome) -> (),
	states: { [P]: State },
	Rules: Rules,
	StoreRetry: StoreRetry,
	R: any,
	K: {
		SaveTries: number,
		AutosaveEvery: number,
		LeaveGrace: number,
		LeaveTries: number,
		LeaveGap: number,
		LeaveRounds: number,
	},
}
export type Saves<P> = {
	schedule: (player: P, s: State, delay: number) -> (),
	leave: (player: P, s: State) -> (),
	closeAll: () -> (),
	flush: (player: P, s: State) -> (boolean, string?),
}

-- a thread parked on `list` until wakeAll; the caller rechecks its condition
local function park(list: { thread })
	table.insert(list, coroutine.running())
	coroutine.yield()
end

-- whether a write has anything to do: entries, an equip, or (the store known to hold nothing yet) a first-ever
-- profile, whose welcome is stored
local function unsaved(s: State): boolean
	local ledger = s.session.ledger
	return #ledger.entries > 0 or s.equipsDirty or (ledger.loaded and s.session.stored == nil)
end

-- Roblox's world: the store's UpdateAsync (none without a store), the task library and warn
local function robloxWorld(store: DataStore?): World
	local update = nil
	if store ~= nil then
		update = function(key: string, transform: (old: any) -> any)
			store:UpdateAsync(key, transform)
		end
	end
	return {
		update = update,
		resume = function(thread: thread)
			task.spawn(thread)
		end,
		delay = function(seconds: number, fn: () -> ())
			task.delay(seconds, fn)
		end,
		wait = function(seconds: number)
			task.wait(seconds)
		end,
		warn = function(message: string)
			warn(message)
		end,
	}
end

type Candidate = {
	previous: any,
	out: any,
	welcomed: boolean,
	refused: { any },
	effects: { any }?,
}

local ProfileSaves = {}

function ProfileSaves.new<P>(d: Deps<P>): Saves<P>
	local K, Rules, R, StoreRetry = d.K, d.Rules, d.R, d.StoreRetry
	local world = if d.world ~= nil then d.world else robloxWorld(d.store)
	local saveRetry: Retry = { tries = K.SaveTries, gap = K.LeaveGap } -- the gap is unused at one try
	local leaveRetry: Retry = { tries = K.LeaveTries, gap = K.LeaveGap }
	local leaveValues: ProfileLeave.Leave = { grace = K.LeaveGrace, rounds = K.LeaveRounds }

	local function warnRefused(player: P, refused: { any })
		for _, e in refused do
			local item, price = tostring(e.item or e.gave), tostring(e.price)
			world.warn(string.format(REFUSED, item, tostring(player), price))
		end
	end

	local function wakeAll(list: { thread })
		local threads = table.clone(list)
		table.clear(list)
		for _, thread in threads do
			world.resume(thread)
		end
	end

	-- one write of what is unsaved now: true when it landed or there was nothing to write, else false and the error
	local function write(
		update: (key: string, transform: (old: any) -> any) -> (),
		player: P,
		s: State,
		retry: Retry
	): (boolean, string?)
		while s.saving do
			park(s.saveWaiters)
		end
		if not unsaved(s) then
			return true, nil
		end
		local session = s.session
		local ledger = session.ledger
		local covered = #ledger.entries
		s.saving = true
		local equipsDirty = s.equipsDirty
		s.equipsDirty = false
		-- the ledger as the write begins: entries added while UpdateAsync yields wait for the next write
		local snap = {
			loaded = ledger.loaded,
			entries = table.move(ledger.entries, 1, covered, 1, {}),
			equips = table.clone(ledger.equips),
		}
		local function prepare(old: any): (any, Candidate)
			local previous = Rules.decode(old, R)
			local out, welcomed, refused, effects = Rules.merge(previous, snap, R)
			return Rules.encode(out, R),
				{
					previous = previous,
					out = out,
					welcomed = welcomed,
					refused = refused,
					effects = effects,
				}
		end
		local candidate: Candidate? = nil
		local failure: string? = nil
		local ok, err = StoreRetry.save(function()
			candidate, failure = StoreSaves.transform(update, d.key(player), prepare)
			return candidate
		end, retry, world.wait)
		local landed = ok and candidate ~= nil
		if ok and candidate ~= nil then
			local out, previous, refused = candidate.out, candidate.previous, candidate.refused
			local saved = Rules.saved(session, out, covered, refused)
			-- Only the final transform knows which locks this write actually
			-- opened. Another server may already have paid for the same lock.
			local unlocks = {}
			for _, entry in snap.entries do
				local key = entry.unlock
				if key ~= nil and out.unlocked[key] and not (previous ~= nil and previous.unlocked[key]) then
					table.insert(unlocks, entry)
				end
			end
			saved.unlocks = unlocks
			saved.effects = candidate.effects
			s.welcomeSaved = s.welcomeSaved or candidate.welcomed

			-- the outcome goes into the ledger while this write still holds it (a refund the leave's next look must see)
			warnRefused(player, refused)
			local ran: boolean, why: unknown = pcall(d.landed, player, s, saved)
			if not ran then
				world.warn(string.format(LANDED_FAILED, tostring(player), tostring(why)))
			end
		else
			s.equipsDirty = s.equipsDirty or equipsDirty
		end
		-- the ledger is settled: a write waiting on this one may start (before the publish, which may fail)
		s.saving = false
		wakeAll(s.saveWaiters)
		if landed then
			d.publish(player, s)
		end
		return landed, if ok then failure else err
	end

	local schedule: (player: P, s: State, delay: number) -> ()

	-- the scheduled save; a leaver's writes are the leave's
	local function save(player: P, s: State)
		local update = world.update
		if update == nil or s.leaving then
			return
		end
		s.due = nil
		local ok, err = write(update, player, s, saveRetry)
		if ok then
			s.warned[SAVE_WARNING] = nil
			return
		end
		if s.warned[SAVE_WARNING] == nil then
			s.warned[SAVE_WARNING] = true
			world.warn(string.format(NOT_SAVED, tostring(player), tostring(err), K.AutosaveEvery))
		end
		if d.states[player] == s then
			schedule(player, s, K.AutosaveEvery)
		end
	end

	function schedule(player: P, s: State, delay: number)
		local at = os.clock() + delay
		if s.due ~= nil and s.due <= at then
			return
		end
		s.due = at
		s.token += 1
		local my = s.token
		world.delay(delay, function()
			if d.states[player] == s and s.token == my then
				save(player, s)
			end
		end)
	end

	local blocked: { [State]: boolean } = {}
	local function leave(player: P, s: State)
		if s.leaving then
			return
		end
		s.leaving = true
		local bookings = if d.bookings ~= nil then d.bookings() else nil
		if bookings ~= nil then
			local ok, drained = pcall(bookings.drain, s)
			if not ok or not drained then
				blocked[s] = true
				world.warn(
					"ProfileSaves: DJ drain failed for "
						.. tostring(player)
						.. ", session retained: "
						.. tostring(drained)
				)
				wakeAll(s.leftWaiters)
				return
			end
		end
		local update = world.update
		if update ~= nil then
			local ok, err = ProfileLeave.settle({
				save = function(): (boolean, string?)
					return write(update, player, s, leaveRetry)
				end,
				pending = function(): boolean
					-- An active write holds the equip dirty flag until it settles.
					return s.saving or unsaved(s)
				end,
				wait = world.wait,
			}, leaveValues)
			if not ok then
				world.warn(string.format(NOT_SAVED_ON_LEAVING, tostring(player), tostring(err)))
			end
		end
		if d.states[player] == s then
			d.states[player] = nil
		end
		Rules.release(s.session)
		s.left = true
		wakeAll(s.leftWaiters)
		if d.closed ~= nil then
			d.closed(player)
		end
	end

	local function closeAll()
		local all = table.clone(d.states)
		local bookings = if d.bookings ~= nil then d.bookings() else nil
		local expired = false
		if bookings ~= nil then
			local waiter = coroutine.running()
			world.delay(bookings.limit, function()
				expired = true
				for _, state in all do
					local index = table.find(state.leftWaiters, waiter)
					if index ~= nil then
						table.remove(state.leftWaiters, index)
						world.warn("ProfileSaves: shutdown budget insufficient for DJ settlement and final save")
						world.resume(waiter)
						return
					end
				end
			end)
		end
		for player, s in all do
			world.resume(coroutine.create(function()
				leave(player, s)
			end))
		end
		for _, s in all do
			while not s.left and not expired and not blocked[s] do
				park(s.leftWaiters)
			end
		end
	end

	-- a write of what is unsaved now, waiting for one in flight: true when it landed or there was nothing to write
	local function flush(player: P, s: State): (boolean, string?)
		local update = world.update
		if update == nil then
			return false, NO_STORE
		end
		return write(update, player, s, saveRetry)
	end

	return { schedule = schedule, leave = leave, closeAll = closeAll, flush = flush }
end

return table.freeze(ProfileSaves)
