-- The WORK server's side on this client (phase 6c2; docs/detail-notes/6c/6c2-plan.md "Slice 2 contract"): the one
-- listener of ReplicatedStorage.DalbitWork's State (decoded once by WorkView.state), its Config (Kit.Work.Client, one
-- attribute each, the chips and recipes as JSON) and the one outbox of its Request, for WorkHud, BarHud and HostHud
-- (and any other WORK client: DecksHud may read State here too). Nothing here waits on the server: until Config arrives
-- T reads nil and ready() is false, until a State arrives view() is nil, and a request with no Request yet is dropped.
--   WorkState.T                      -- Kit.Work.Client read by name (Config's attributes; nil before Config)
--   WorkState.ready() -> boolean     -- Config is here
--   WorkState.view() -> view?        -- the latest State, as WorkView.state reads it
--   WorkState.configValues()         -- every Config attribute by name ({} before Config): for a family of words
--                                    -- (Step_, Class_) a HUD measures together
--   WorkState.chips()                -- Config's chips (WorkView.chips: { { id, group, word } })
--   WorkState.recipes()              -- Config's recipes JSON, decoded (nil without)
--   WorkState.send(...)              -- a Request, in order, at most one each RequestGap (the server drops a verb's
--                                    -- repeat inside it)
--   WorkState.changed                -- a signal fired after each State
--   WorkState.configChanged          -- a signal fired when Config arrives or one of its attributes changes
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkState. Mirror of studio/player/client/WorkState.luau in the
-- project folder.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = script.Parent
local WorkView = require(folder:WaitForChild("WorkView"))
local SettingsRules = require(folder:WaitForChild("SettingsRules"))

local WorkState = {}

local config: Configuration? = nil
local request: RemoteEvent? = nil
local view = nil
local chips = {}
local recipes = nil
local changedEvent = Instance.new("BindableEvent")
local configEvent = Instance.new("BindableEvent")
WorkState.changed = changedEvent.Event
WorkState.configChanged = configEvent.Event

local function cfg(name: string): any
	return if config then config:GetAttribute(name) else nil
end
WorkState.T = setmetatable({}, {
	__index = function(_, name)
		return cfg(name)
	end,
})

function WorkState.ready(): boolean
	return config ~= nil
end

function WorkState.view()
	return view
end

function WorkState.chips()
	return chips
end

function WorkState.configValues(): { [string]: any }
	return if config then config:GetAttributes() else {}
end

function WorkState.recipes()
	return recipes
end

local function decode(json: any): any
	if type(json) ~= "string" then
		return nil
	end
	local ok, raw = pcall(HttpService.JSONDecode, HttpService, json)
	return if ok then raw else nil
end

-- ---------------------------------------------------------------- requests
local outbox, lastSent, sending = {}, -math.huge, false
function WorkState.send(...)
	if not request then
		return
	end
	table.insert(outbox, table.pack(...))
	if sending then
		return
	end
	sending = true
	task.spawn(function()
		while #outbox > 0 do
			local wait = SettingsRules.wait(lastSent, os.clock(), cfg("RequestGap") or 0)
			if wait > 0 then
				task.wait(wait)
			end
			local a = table.remove(outbox, 1)
			if request then
				request:FireServer(table.unpack(a, 1, a.n))
			end
			lastSent = os.clock()
		end
		sending = false
	end)
end

-- ---------------------------------------------------------------- Config and State
local function readConfig()
	chips = WorkView.chips(decode(cfg("ChipsAttribute") and cfg(cfg("ChipsAttribute"))))
	recipes = decode(cfg("RecipesAttribute") and cfg(cfg("RecipesAttribute")))
	configEvent:Fire()
end

local function onState(json: any)
	local v = WorkView.state(decode(json))
	if v then
		view = v
		changedEvent:Fire()
	end
end

-- once the State is heard and the Request is found, the server is told the client listens ("Ready"): it sends the State
-- again whole, since one sent before this script connected is lost
local listening, readied = false, false
local function ready()
	if listening and request and not readied then
		readied = true
		WorkState.send("Ready")
	end
end

-- the State and Request are named in Config, so a child is matched once Config is here (and again when it comes)
local pending: { Instance } = {}
local function child(c: Instance)
	if c.Name == WorkView.CONFIG and c:IsA("Configuration") then
		if config == c then
			return
		end
		config = c
		c.AttributeChanged:Connect(readConfig)
		readConfig()
		local waiting = pending
		pending = {}
		for _, p in waiting do
			child(p)
		end
		return
	end
	if not c:IsA("RemoteEvent") then
		return
	end
	if not config then
		table.insert(pending, c)
	elseif c.Name == cfg("State") then
		c.OnClientEvent:Connect(onState)
		listening = true
		ready()
	elseif c.Name == cfg("Request") then
		request = c
		ready()
	end
end

local attached = false
local function attach(f: Instance)
	if attached then
		return
	end
	attached = true
	f.ChildAdded:Connect(child)
	for _, c in f:GetChildren() do
		if c.Name == WorkView.CONFIG then
			child(c)
		end
	end
	for _, c in f:GetChildren() do
		if c.Name ~= WorkView.CONFIG then
			child(c)
		end
	end
end
local work = ReplicatedStorage:FindFirstChild(WorkView.FOLDER)
if work then
	attach(work)
end
ReplicatedStorage.ChildAdded:Connect(function(c)
	if c.Name == WorkView.FOLDER then
		attach(c)
	end
end)

return WorkState
