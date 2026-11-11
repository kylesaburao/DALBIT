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
-- Kit.Profile. landed(player, s, outcome) gets each landed write's outcome (ProfileRules.saved's: a refused purchase's
-- toast, the held gifts to deliver), before the publish.
-- Owner: the profile server. Values: Kit.Profile (SaveTries, AutosaveEvery, LeaveGrace, LeaveTries, LeaveGap,
-- LeaveRounds). ModuleScript at ServerScriptService.DalbitProfile.ProfileSaves. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileSaves.luau.
local ProfileLeave = require("./ProfileLeave")
local ProfileState = require("./ProfileState")

type Retry = { tries: number, gap: number } -- StoreRetry's Retry
-- the shared retry (ReplicatedStorage.DalbitShared.StoreRetry), passed in by the server
export type StoreRetry = {
	save: (update: () -> any, retry: Retry, wait: (seconds: number) -> ()) -> (boolean, string?),
}

local NO_STORE = "no DataStore"
local NO_TRANSFORM = "UpdateAsync returned without running the transform"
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
export type Outcome = { notEnough: boolean, deliver: { any }, cancelled: { any } }
-- ProfileRules' functions a write calls, with the rules' values R
export type Rules = {
	decode: (raw: any, R: any) -> any,
	encode: (p: any, R: any) -> any,
	merge: (stored: any, ledger: any, R: any, staff: boolean?) -> (any, boolean, { any }),
	saved: (session: any, stored: any, covered: number, refused: { any }) -> Outcome,
	release: (session: any) -> { any },
}
export type Deps = {
	store: DataStore?,
	key: (player: Player) -> string,
	publish: (player: Player, s: State) -> (),
	landed: (player: Player, s: State, outcome: Outcome) -> (),
	states: { [Player]: State },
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
export type Saves = {
	schedule: (player: Player, s: State, delay: number) -> (),
	leave: (player: Player, s: State) -> (),
	closeAll: () -> (),
	flush: (player: Player, s: State) -> (boolean, string?),
}

-- a thread parked on `list` until wakeAll; the caller rechecks its condition
local function park(list: { thread })
	table.insert(list, coroutine.running())
	coroutine.yield()
end
local function wakeAll(list: { thread })
	local threads = table.clone(list)
	table.clear(list)
	for _, thread in threads do
		task.spawn(thread)
	end
end

-- whether a write has anything to do: entries, an equip, or (the store known to hold nothing yet) a first-ever
-- profile, whose welcome is stored
local function unsaved(s: State): boolean
	local ledger = s.session.ledger
	return #ledger.entries > 0 or s.equipsDirty or (ledger.loaded and s.session.stored == nil)
end

local function warnRefused(player: Player, refused: { any })
	for _, e in refused do
		local item, price = tostring(e.item or e.gave), tostring(e.price)
		warn(string.format(REFUSED, item, player.Name, price))
	end
end

local ProfileSaves = {}

function ProfileSaves.new(d: Deps): Saves
	local K, Rules, R, StoreRetry = d.K, d.Rules, d.R, d.StoreRetry
	local saveRetry: Retry = { tries = K.SaveTries, gap = K.LeaveGap } -- the gap is unused at one try
	local leaveRetry: Retry = { tries = K.LeaveTries, gap = K.LeaveGap }
	local leaveValues: ProfileLeave.Leave = { grace = K.LeaveGrace, rounds = K.LeaveRounds }

	-- one write of what is unsaved now: true when it landed or there was nothing to write, else false and the error
	local function write(store: DataStore, player: Player, s: State, retry: Retry): (boolean, string?)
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
		local out, welcomed, refused = nil, false, {}
		local ok, err = StoreRetry.save(function()
			return store:UpdateAsync(d.key(player), function(old: any): any
				out, welcomed, refused = Rules.merge(Rules.decode(old, R), snap, R)
				return Rules.encode(out, R)
			end)
		end, retry, task.wait)
		s.saving = false
		local landed = ok and out ~= nil
		local outcome: Outcome? = nil
		if landed then
			outcome = Rules.saved(session, out, covered, refused)
			s.welcomeSaved = s.welcomeSaved or welcomed
		else
			s.equipsDirty = s.equipsDirty or equipsDirty
		end
		-- the ledger is settled: a write waiting on this one may start (before the publish, which may fail)
		wakeAll(s.saveWaiters)
		if outcome ~= nil then
			warnRefused(player, refused)
			d.landed(player, s, outcome)
			d.publish(player, s)
		end
		if ok and out == nil then
			return false, NO_TRANSFORM
		end
		return ok, err
	end

	local schedule: (player: Player, s: State, delay: number) -> ()

	-- the scheduled save; a leaver's writes are the leave's
	local function save(player: Player, s: State)
		local store = d.store
		if store == nil or s.leaving then
			return
		end
		s.due = nil
		local ok, err = write(store, player, s, saveRetry)
		if ok then
			s.warned[SAVE_WARNING] = nil
			return
		end
		if s.warned[SAVE_WARNING] == nil then
			s.warned[SAVE_WARNING] = true
			warn(string.format(NOT_SAVED, player.Name, tostring(err), K.AutosaveEvery))
		end
		if d.states[player] == s then
			schedule(player, s, K.AutosaveEvery)
		end
	end

	function schedule(player: Player, s: State, delay: number)
		local at = os.clock() + delay
		if s.due ~= nil and s.due <= at then
			return
		end
		s.due = at
		s.token += 1
		local my = s.token
		task.delay(delay, function()
			if d.states[player] == s and s.token == my then
				save(player, s)
			end
		end)
	end

	local function leave(player: Player, s: State)
		if s.leaving then
			return
		end
		s.leaving = true
		local store = d.store
		if store ~= nil then
			local ok, err = ProfileLeave.settle({
				save = function(): (boolean, string?)
					return write(store, player, s, leaveRetry)
				end,
				pending = function(): boolean
					return unsaved(s)
				end,
				wait = function(seconds: number)
					task.wait(seconds)
				end,
			}, leaveValues)
			if not ok then
				warn(string.format(NOT_SAVED_ON_LEAVING, player.Name, tostring(err)))
			end
		end
		if d.states[player] == s then
			d.states[player] = nil
		end
		Rules.release(s.session)
		s.left = true
		wakeAll(s.leftWaiters)
	end

	local function closeAll()
		local all = table.clone(d.states)
		for player, s in all do
			task.spawn(leave, player, s)
		end
		for _, s in all do
			while not s.left do
				park(s.leftWaiters)
			end
		end
	end

	-- a write of what is unsaved now, waiting for one in flight: true when it landed or there was nothing to write
	local function flush(player: Player, s: State): (boolean, string?)
		local store = d.store
		if store == nil then
			return false, NO_STORE
		end
		return write(store, player, s, saveRetry)
	end

	return { schedule = schedule, leave = leave, closeAll = closeAll, flush = flush }
end

return table.freeze(ProfileSaves)
