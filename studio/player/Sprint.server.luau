-- The player's server script (studio/player): the movement values and the player settings.
-- Values for the clients: ReplicatedStorage.DalbitPlayer.Config (a Configuration) carries one attribute per Kit.Player
-- entry (SprintScale and the touch sprint disc's, read by Sprint, the client script); its child Settings one per
-- Kit.Settings.Client entry, and Settings' child Groups the Mixer's groups by asset: an attribute Asset<id> per
-- Kit.Settings.Groups asset, holding its group's name.
-- The settings (phase 5q, README section 27; Kit.Settings): each player's volumes and reduce motion.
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
-- One server script for the folder: studio/player maps to ReplicatedStorage, so a second ServerScriptService script
-- here would need its own project node.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Sprint. Mirror of studio/player/Sprint.server.luau in
-- the project folder.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local folder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local SettingsRules = require(folder:WaitForChild("SettingsRules"))
local S = Kit.Settings
local C = S.Client

-- ---------------------------------------------------------------- the values for the clients
for _, name in { "Config", C.Remote } do
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

local config = Instance.new("Configuration")
config.Name = "Config"
for name, value in Kit.Player do
	config:SetAttribute(name, value)
end
local settings = Instance.new("Configuration")
settings.Name = "Settings"
for name, value in C do
	settings:SetAttribute(name, value)
end
local groups = Instance.new("Configuration")
groups.Name = "Groups"
for group, keys in S.Groups do
	for _, key in keys do
		groups:SetAttribute("Asset" .. Kit.Sound.Assets[key].id, group)
	end
end
groups.Parent = settings
settings.Parent = config

-- ---------------------------------------------------------------- the settings
local rules = SettingsRules.fromConfig(function(name)
	return C[name]
end)

local remote = Instance.new("RemoteEvent")
remote.Name = C.Remote
remote.Parent = folder
config.Parent = folder -- last, so a client that finds Config finds the remote too

-- the store, or nil where DataStores can't be reached (a place not published, Studio without API access)
local okStore, store = pcall(DataStoreService.GetDataStore, DataStoreService, S.Store)
if not okStore then
	store = nil
end

-- per player: values (the settings now), canSave (loaded from the store), loaded (the attributes are set), pending
-- (changes waiting for the gap), waiting (a flush is due at the gap's end), last (os.clock of the last applied
-- change), dirty (unsaved), token (the save timer's)
local states = {}

local function keyOf(player: Player): string
	return S.KeyPrefix .. player.UserId
end

local function save(player: Player, s)
	if not (store and s.canSave and s.dirty) then
		return
	end
	s.dirty = false
	local stored = SettingsRules.encode(rules, s.values, S.Version)
	local ok, err = pcall(store.UpdateAsync, store, keyOf(player), function()
		return stored
	end)
	if not ok then
		s.dirty = true
		warn("DalbitPlayer: settings of " .. player.Name .. " not saved: " .. tostring(err))
	end
end

-- the pending changes apply, each setting's latest, and the save is due SaveDelay after
local function flush(player: Player, s)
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
	if states[player] then
		return
	end
	local s = { values = table.clone(rules.defaults), canSave = false, loaded = false, pending = {}, waiting = false,
		last = -math.huge, dirty = false, token = 0 }
	states[player] = s
	local ok, stored = false, nil
	if store then
		for try = 1, S.LoadTries do
			ok, stored = pcall(store.GetAsync, store, keyOf(player))
			if ok or try == S.LoadTries then
				break
			end
			task.wait(S.LoadRetry)
		end
	end
	if states[player] ~= s then
		return -- left while loading
	end
	if ok then
		s.values = SettingsRules.decode(rules, stored, S.Version)
		s.canSave = true
	else
		warn("DalbitPlayer: settings of " .. player.Name .. " not loaded (" .. tostring(stored or "no DataStore")
			.. "): the defaults, unsaved this session")
	end
	for name, v in s.values do
		player:SetAttribute(C.Prefix .. name, v)
	end
	s.loaded = true
end

remote.OnServerEvent:Connect(function(player, name, value)
	local s = states[player]
	if not (s and s.loaded) then
		return
	end
	local ok, v = SettingsRules.check(rules, name, value)
	if not ok then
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

Players.PlayerRemoving:Connect(function(player)
	local s = states[player]
	states[player] = nil
	if s then
		flush(player, s)
		save(player, s)
	end
end)

game:BindToClose(function()
	local left = 0
	for player, s in states do
		left += 1
		task.spawn(function()
			flush(player, s)
			save(player, s)
			left -= 1
		end)
	end
	while left > 0 do
		task.wait()
	end
end)
