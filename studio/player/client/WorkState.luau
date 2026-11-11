--!strict
-- The shift server's side on this client (6c-design.md decisions 5 and 14): the one listener of its State, the one
-- outbox of its Request and the config every shift HUD reads, for WorkHud, BarHud, HostHud and DecksHud. The config is
-- built here, from the Kit and Plan this client holds (WorkConfig.build, the same call the server makes), so no value
-- waits on the server; only the State and Request RemoteEvents, ReplicatedStorage.<Client.Folder>.<Client.State> and
-- .<Client.Request>, are found as they appear. Until a State arrives view() is nil; a request made before Request is
-- found is dropped with a warning once per action (MoonRequests).
--   WorkState.get() -> State          the client's one State, made on the first call and never torn down (the HUDs live
--                                     as long as the client does)
--   state.config                      WorkConfig.build(Kit, Plan), frozen
--   state.T                           config.Client by name
--   state.dishes                      the menu's names by item key (MenuData.items), for a dish's words
--   state.rules                       WorkView.new over the config: the HUDs' rules
--   state.view() -> View?             the latest State, decoded (WorkView's rules.state); nil before one arrives
--   state.changed                     a signal fired after each State
--   state.send(action, ...)           a Request (a WorkNames.Request verb first), in order, at most one each
--                                     Client.RequestGap
--   state.profile(action, ...)        a request to the profile server (Kit.Profile.Actions: UnlockRole, BuyRobux), found as
--                                     it appears under ReplicatedStorage.<Kit.Profile.Client.Folder>.<Request>, queued as
--                                     send is
-- Once the State is listened to and the Request found, the server is told the client listens (WorkNames.Request.Ready):
-- it sends the State again whole, since one sent before this module connected is lost.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkState. Mirror of studio/player/client/WorkState.luau in the project
-- folder.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuData = require("../DalbitFood/MenuData")
local Kit = require("../DalbitShared/Kit")
local Plan = require("../DalbitShared/Plan")
local SayOnce = require("../DalbitShared/SayOnce")
local Scope = require("../DalbitShared/Scope")
local WorkConfig = require("../DalbitWork/WorkConfig")
local WorkNames = require("../DalbitWork/WorkNames")
local MoonRequests = require("./MoonRequests")
local WorkClientNames = require("./WorkClientNames")
local WorkView = require("./WorkView")

local WorkState = {}

export type State = {
	config: WorkConfig.Config,
	T: WorkView.Values,
	rules: WorkView.Rules,
	dishes: { [string]: string },
	view: () -> WorkView.View?,
	changed: RBXScriptSignal,
	send: (action: string, ...any) -> (),
	profile: (action: string, ...any) -> (),
}

local made: State? = nil

-- a State payload as the server sent it: JSON text, or a table
local function decode(payload: unknown): unknown
	if type(payload) ~= "string" then
		return payload
	end
	local ok, raw = pcall(HttpService.JSONDecode, HttpService, payload)
	if ok then
		return raw
	end
	return nil
end

local function make(): State
	local config = WorkConfig.build(Kit, Plan)
	local T: WorkView.Values = config.Client
	local rules = WorkView.new(WorkNames, T, config.Chips)
	local dishes: { [string]: string } = {}
	for _, item in MenuData.items do
		dishes[item.key] = item.name
	end
	local say = SayOnce.new(warn)
	local scope = Scope.new()
	local requests = MoonRequests.new(T.RequestGap)
	local profileRequests = MoonRequests.new(T.RequestGap)
	local profileClient = Kit.Profile.Client
	local changed = scope:add(Instance.new("BindableEvent"))
	local view: WorkView.View? = nil
	local listening, found = false, false

	local function ready()
		if listening and found then
			requests.send(WorkNames.Request.Ready)
		end
	end

	local function onState(payload: unknown)
		local v = rules.state(decode(payload))
		if v == nil then
			say("state", WorkClientNames.Warn .. "WorkState: a State dropped, it isn't a shift State")
			return
		end
		view = v
		changed:Fire()
	end

	local function onChild(c: Instance)
		if not c:IsA(WorkClientNames.Class.RemoteEvent) then
			return
		end
		local remote = c :: RemoteEvent
		if remote.Name == T.State and not listening then
			scope:add(remote.OnClientEvent:Connect(onState))
			listening = true
			ready()
		elseif remote.Name == T.Request and not found then
			requests.setRemote(remote)
			found = true
			ready()
		end
	end

	local attached = false
	local function attach(folder: Instance)
		if attached then
			return
		end
		attached = true
		scope:add(folder.ChildAdded:Connect(onChild))
		for _, c in folder:GetChildren() do
			onChild(c)
		end
	end
	local folder = ReplicatedStorage:FindFirstChild(T.Folder)
	if folder ~= nil then
		attach(folder)
	end
	-- the profile server's Request, for UNLOCK and the passes
	local profileFound = false
	local function onProfileChild(c: Instance)
		if not profileFound and c.Name == profileClient.Request and c:IsA(WorkClientNames.Class.RemoteEvent) then
			profileRequests.setRemote(c :: RemoteEvent)
			profileFound = true
		end
	end
	local function attachProfile(f: Instance)
		scope:add(f.ChildAdded:Connect(onProfileChild))
		for _, c in f:GetChildren() do
			onProfileChild(c)
		end
	end
	local profileFolder = ReplicatedStorage:FindFirstChild(profileClient.Folder)
	if profileFolder ~= nil then
		attachProfile(profileFolder)
	end
	scope:add(ReplicatedStorage.ChildAdded:Connect(function(c: Instance)
		if c.Name == T.Folder then
			attach(c)
		elseif c.Name == profileClient.Folder then
			attachProfile(c)
		end
	end))

	return {
		config = config,
		T = T,
		rules = rules,
		dishes = dishes,
		view = function()
			return view
		end,
		changed = changed.Event,
		send = requests.send,
		profile = profileRequests.send,
	}
end

function WorkState.get(): State
	local state = made
	if state == nil then
		state = make()
		made = state
	end
	return state :: State
end

return WorkState
