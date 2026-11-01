--!strict
-- The settings (phase 5q, README section 29; Kit.Settings): each player's volumes, reduce motion and left-handed.
--   Load: on joining, the DataStore Store's key KeyPrefix .. UserId (GetAsync in a pcall, LoadTries tries LoadRetry
--     seconds apart), each value checked as a change is (SettingsRules.decode), then the player attributes
--     Client.Prefix .. name. A load that fails (Studio without API access among the causes) gives the player the
--     defaults with one warning, and nothing of theirs is saved that session.
--   Change: the RemoteEvent ReplicatedStorage.DalbitPlayer.<Client.Remote> (name, value), once the player has
--     loaded: a known name and the setting's type, a volume clamped and on a step (SettingsRules.check). Changes
--     apply at most once each ChangeGap seconds per player: one inside the gap waits for its end, and only each
--     setting's latest applies then.
--   Save: UpdateAsync of { v = Version, ... } SaveDelay seconds after a player's last change, and on leaving and at
--     shutdown (BindToClose), when there is anything unsaved; a failed save stays unsaved for the next.
-- The rules (SettingsRules) are the panel's own, from ReplicatedStorage.DalbitPlayer.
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
	pending: { [string]: any }, -- changes waiting for the gap
	waiting: boolean, -- a flush is due at the gap's end
	last: number, -- os.clock of the last applied change
	dirty: boolean, -- unsaved
	token: number, -- the save timer's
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
	if store == nil or not (s.canSave and s.dirty) then
		return
	end
	s.dirty = false
	local stored = SettingsRules.encode(rules, s.values, S.Version)
	local ok, err = pcall(store.UpdateAsync, store, keyOf(player), function()
		return stored
	end)
	if not ok then
		s.dirty = true
		warn(WARN .. "settings of " .. player.Name .. " not saved: " .. tostring(err))
	end
end

-- the pending changes apply, each setting's latest, and the save is due SaveDelay after
local function flush(player: Player, s: State)
	if next(s.pending) == nil then
		return
	end
	for name, v in s.pending do
		s.values[name] = v
		player:SetAttribute(C.Prefix .. name, v)
	end
	table.clear(s.pending)
	s.last = os.clock()
	s.dirty = true
	s.token += 1
	local my = s.token
	task.delay(S.SaveDelay, function()
		if states[player] == s and s.token == my then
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
		pending = {},
		waiting = false,
		last = -math.huge,
		dirty = false,
		token = 0,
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
remote.OnServerEvent:Connect(function(player: Player, name: any, value: any)
	local s = states[player]
	if s == nil or not s.loaded then
		warnOnce(player, "their settings have not loaded")
		return
	end
	local ok, v = SettingsRules.check(rules, name, value)
	if not ok then
		warnOnce(player, "not a known setting and value")
		return
	end
	s.pending[name] = v
	if s.waiting then
		return
	end
	local delay = SettingsRules.wait(s.last, os.clock(), C.ChangeGap)
	if delay == 0 then
		flush(player, s)
		return
	end
	s.waiting = true
	task.delay(delay, function()
		s.waiting = false
		if states[player] == s then
			flush(player, s)
		end
	end)
end)

Players.PlayerAdded:Connect(load)
for _, player in Players:GetPlayers() do
	task.spawn(load, player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	local s = states[player]
	states[player] = nil
	warned[player] = nil
	if s ~= nil then
		flush(player, s)
		save(player, s)
	end
end)

-- at shutdown every player's settings save at once, and the close waits for the last
game:BindToClose(function()
	local closing = coroutine.running()
	local yielded = false -- the close is waiting, so the last save resumes it
	local left = 0
	for _ in states do
		left += 1
	end
	for player, s in states do
		task.spawn(function()
			flush(player, s)
			save(player, s)
			left -= 1
			if left == 0 and yielded then
				task.spawn(closing)
			end
		end)
	end
	if left > 0 then
		yielded = true
		coroutine.yield()
	end
end)
