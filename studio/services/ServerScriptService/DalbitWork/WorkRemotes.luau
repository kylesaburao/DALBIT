--!strict
-- WorkRemotes: the instances the WORK server makes for its clients and the profile, each made once here (each replaced if
-- there) and destroyed with the scope: under ReplicatedStorage.<Client.Folder> the Configuration Client.Config (one attribute
-- per primitive WorkConfig.Client value; Client.ChipsAttribute the chips the roster has as JSON [{ id, group, word }] in
-- WorkConfig.Chips' order, Client.RecipesAttribute the recipes as JSON { [item] = { taps, method, ordered } }) and the
-- RemoteEvents Client.Request (client to server) and Client.State (to its own player); and ServerStorage.<Client.Folder>.
-- <Client.Event>, the BindableEvent the profile hooks: (player, WorkNames.ShiftEvent.ClockIn, role), (player, Job, stat or nil),
-- (player, ClockOut, WorkNames.ClockOutWhy or nil). ModuleScript at ServerScriptService.DalbitWork.WorkRemotes.
--
--   WorkRemotes.make(W, chips, scope) -> Remotes   { request: RemoteEvent, state: RemoteEvent, shift: BindableEvent }; nil
--                                       fields never: a missing ReplicatedStorage.<Client.Folder> is an error (Rojo owns it)
-- Types: Remotes.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)

export type Remotes = { request: RemoteEvent, state: RemoteEvent, shift: BindableEvent }

local WorkRemotes = {}

-- an instance of class named name under parent, replacing any there; destroyed with the scope
local function fresh<T>(scope: Scope.Scope, parent: Instance, instance: T & Instance, name: string): T
	local old = parent:FindFirstChild(name)
	if old ~= nil then
		old:Destroy()
	end
	instance.Name = name
	scope:add(instance)
	return instance
end

local function configuration(W: WorkConfig.Config, chips: { WorkConfig.Chip }): Configuration
	local config = Instance.new("Configuration")
	for name, value in W.Client do
		config:SetAttribute(name, value)
	end
	local list = {}
	for _, chip in chips do
		table.insert(list, { id = chip.id, group = chip.group, word = chip.word })
	end
	config:SetAttribute(W.Client.ChipsAttribute :: string, HttpService:JSONEncode(list))
	local recipes = {}
	for item, r in W.Bar.Recipes do
		recipes[item] = { taps = r.taps, method = r.method, ordered = r.ordered == true }
	end
	config:SetAttribute(W.Client.RecipesAttribute :: string, HttpService:JSONEncode(recipes))
	return config
end

function WorkRemotes.make(W: WorkConfig.Config, chips: { WorkConfig.Chip }, scope: Scope.Scope): Remotes
	local folder = ReplicatedStorage:FindFirstChild(W.Client.Folder :: string)
	assert(folder ~= nil, "DalbitWork.WorkRemotes: no ReplicatedStorage." .. tostring(W.Client.Folder))
	local config = fresh(scope, folder, configuration(W, chips), W.Client.Config :: string)
	local request = fresh(scope, folder, Instance.new("RemoteEvent"), W.Client.Request :: string)
	local state = fresh(scope, folder, Instance.new("RemoteEvent"), W.Client.State :: string)
	local serverFolder = ServerStorage:FindFirstChild(W.Client.Folder :: string)
	if serverFolder == nil then
		local made = Instance.new("Folder")
		made.Name = W.Client.Folder :: string
		made.Parent = ServerStorage
		scope:add(made)
		serverFolder = made
	end
	local shift = fresh(scope, serverFolder, Instance.new("BindableEvent"), W.Client.Event :: string)
	config.Parent, request.Parent, state.Parent, shift.Parent = folder, folder, folder, serverFolder
	return { request = request, state = state, shift = shift }
end

return WorkRemotes
