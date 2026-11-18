--!strict
-- The settings (phase 5q, README section 29; Kit.Settings): each player's volumes, reduce motion and left-handed, and
-- the hidden flags (Kit.Settings.Client.Flags: FlashNotice's per-venue seen marks), which SettingsRules loads, checks
-- (a flag's known name, only true) and saves with them.
--   Load: on joining, the DataStore Store's key KeyPrefix .. UserId (GetAsync in a pcall, LoadTries tries LoadRetry
--     seconds apart), each value checked as a change is (SettingsRules.decode), then the player attributes
--     Client.Prefix .. name. A load that fails (Studio without API access among the causes) gives the player the
--     defaults with one warning, and nothing of theirs is saved that session.
--   Change: the RemoteEvent ReplicatedStorage.DalbitPlayer.<Client.Remote> (name, value), once the player has
--     loaded: a known name and the setting's type, a volume clamped and on a step (SettingsRules.check); or the reset
--     command (Client.Reset, true: SHOW HINTS AGAIN), which turns the hint flags it names off (SettingsRules.resetOf). Changes
--     apply at most once each ChangeGap seconds per player: one inside the gap waits for its end, and only each
--     setting's latest applies then.
--   Save: UpdateAsync of { v = Version, ... } SaveDelay seconds after a player's last change, and on leaving and at
--     shutdown (BindToClose), when there is anything unsaved; a failed save stays unsaved for the next.
-- The rules (SettingsRules) are the panel's own, from ReplicatedStorage.DalbitPlayer, the change and save scheduler
-- among them; this script keeps the timers, the attributes and the store.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Settings. Mirror of studio/player/Settings.server.luau
-- in the project folder.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local WARN = "DalbitPlayer.Settings: " -- this script's warnings start with its name

-- the modules by their paths in the place (both trees are there at the server's start)
local Kit = require(ServerStorage.DalbitBuild.Kit)
local folder = ReplicatedStorage.DalbitPlayer
local SettingsRules = require(folder.SettingsRules)
local S = Kit.Settings
local C = S.Client

local rules = SettingsRules.fromConfig(function(name: string): any
	return C[name]
end)

local old = folder:FindFirstChild(C.Remote)
if old ~= nil then
	old:Destroy()
end
local remote = Instance.new("RemoteEvent")
remote.Name = C.Remote
remote.Parent = folder

-- the store, or nil where DataStores can't be reached (a place not published, Studio without API access)
local store: DataStore? = nil
do
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, S.Store)
	if ok then
		store = result
	else
		warn(WARN .. "no DataStore (" .. tostring(result) .. "): every player has the defaults, unsaved")
	end
end

-- a player's settings on the server
type State = {
	values: { [string]: any }, -- the settings now
	canSave: boolean, -- loaded from the store
	loaded: boolean, -- the attributes are set
	schedule: SettingsRules.Scheduler, -- the changes waiting for the gap, and the saves due (os.clock)
}
local states: { [Player]: State } = {}

-- a rejected change's warning, once per player and reason (a client may send many)
local warned: { [Player]: { [string]: boolean } } = {}
local function warnOnce(player: Player, reason: string)
	local seen = warned[player]
	if seen == nil then
		seen = {}
		warned[player] = seen
	end
	if seen[reason] == nil then
		seen[reason] = true
		warn(WARN .. "a change from " .. player.Name .. " dropped: " .. reason)
	end
end

local function keyOf(player: Player): string
	return S.KeyPrefix .. player.UserId
end

local function save(player: Player, s: State)
	-- nothing unsaved, or nothing that may be saved (the load's failure warned, once)
	if store == nil or not SettingsRules.takeSave(s.schedule, s.canSave) then
		return
	end
	local stored = SettingsRules.encode(rules, s.values, S.Version)
	local ok, err = pcall(store.UpdateAsync, store, keyOf(player), function()
		return stored
	end)
	if not ok then
		SettingsRules.saveFailed(s.schedule)
		warn(WARN .. "settings of " .. player.Name .. " not saved: " .. tostring(err))
	end
end

-- the pending changes apply, each setting's latest, and the save is due SaveDelay after
local function flush(player: Player, s: State)
	local my = SettingsRules.flush(s.schedule, os.clock(), function(name: string, v: any)
		s.values[name] = v
		player:SetAttribute(C.Prefix .. name, v)
	end)
	if my == nil then
		return
	end
	task.delay(S.SaveDelay, function()
		if states[player] == s and SettingsRules.isLatest(s.schedule, my) then
			save(player, s)
		end
	end)
end

local function load(player: Player)
	if states[player] ~= nil then
		return
	end
	local s: State = {
		values = table.clone(rules.defaults),
		canSave = false,
		loaded = false,
		schedule = SettingsRules.scheduler(),
	}
	states[player] = s
	local ok, stored = false, nil
	local from = store
	if from ~= nil then
		for try = 1, S.LoadTries do
			ok, stored = pcall(from.GetAsync, from, keyOf(player))
			if ok or try == S.LoadTries then
				break
			end
			task.wait(S.LoadRetry)
		end
	end
	if states[player] ~= s then
		return -- left while loading: nothing of theirs to set or keep
	end
	if ok then
		s.values = SettingsRules.decode(rules, stored, S.Version)
		s.canSave = true
	else
		local why = if stored ~= nil then tostring(stored) else "no DataStore"
		warn(WARN .. "settings of " .. player.Name .. " not loaded (" .. why .. "): the defaults, unsaved this session")
	end
	for name, v in s.values do
		player:SetAttribute(C.Prefix .. name, v)
	end
	s.loaded = true
end

-- script-lifetime, as the next two: the server's whole run
-- a checked change queued: applied at once, or at the gap's end with each setting's latest
local function submit(player: Player, s: State, name: string, v: any)
	local delay = SettingsRules.queue(s.schedule, name, v, os.clock(), C.ChangeGap)
	if delay == nil then
		return -- a flush already waits for the gap's end, and it applies this latest value
	end
	if delay == 0 then
		flush(player, s)
		return
	end
	task.delay(delay, function()
		SettingsRules.gapEnded(s.schedule)
		if states[player] == s then
			flush(player, s)
		end
	end)
end

remote.OnServerEvent:Connect(function(player: Player, name: any, value: any)
	local s = states[player]
	if s == nil or not s.loaded then
		warnOnce(player, "their settings have not loaded")
		return
	end
	local cleared = SettingsRules.resetOf(rules, name, value)
	if cleared ~= nil then
		for _, flag in cleared do
			submit(player, s, flag, false)
		end
		return
	end
	local ok, v = SettingsRules.check(rules, name, value)
	if not ok then
		warnOnce(player, "not a known setting and value")
		return
	end
	submit(player, s, name, v)
end)

Players.PlayerAdded:Connect(load)
for _, player in Players:GetPlayers() do
	task.spawn(load, player)
end

-- the final saves (a leaving player's, and each player's at shutdown) still running: the close waits for them all
local finalSaves = 0
local closeWaiter: thread? = nil -- the close, yielded until the last final save ends
local function finalSave(player: Player, s: State)
	finalSaves += 1
	flush(player, s)
	save(player, s)
	finalSaves -= 1
	local waiter = closeWaiter
	if finalSaves == 0 and waiter ~= nil then
		closeWaiter = nil
		task.spawn(waiter)
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	local s = states[player]
	states[player] = nil
	warned[player] = nil
	if s ~= nil then
		finalSave(player, s)
	end
end)

-- at shutdown every player's settings save at once, and the close waits for the last, leave saves included
game:BindToClose(function()
	for player, s in states do
		task.spawn(finalSave, player, s)
	end
	if finalSaves > 0 then
		closeWaiter = coroutine.running()
		coroutine.yield()
	end
end)
