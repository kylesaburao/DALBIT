--!strict
-- A show venue's runner signals on the server (brief 42 answer 39 item 8): its crowd level, read from the sky's
-- Configuration, its clock, and its event folder and signals. Thin glue: the runners (VenueCrowd, VenueDjs) take these as
-- their injected readers and subscriptions. Every connection made goes into the caller's list, disconnected with the
-- venue's other connections; no module state.
--
--   VenueSignals.level(o) -> Level
--       -- the venue's resolved crowd level: the attribute o.attribute (VenueCrowdRules.levelAttribute(Kit.ShowCrowd,
--       -- id)) on ReplicatedStorage.<o.folder>.<o.name> (Kit.ShowCrowd's folder and name, written by the sky server).
--       -- While that Configuration or its attribute is absent the level reads nil, which the crowd reads as Low. The
--       -- sky's server may start after this reader and publishes when it does (changed fires), so an absence is only said
--       -- through o.warn (once, a ClubWarn warner) from VenueSignals.PUBLISH_GRACE seconds after the reader was made.
--       -- o: { id, folder, name, attribute, warn, connections (the venue's list) }
--   level.read() -> string?                  -- the level now (nil: unset)
--   level.changed(callback) -> disconnect    -- calls back on each change of the attribute, and when the
--                                            -- Configuration appears
--   VenueSignals.clock(alive, period) -> (callback(now)) -> disconnect
--       -- one loop for the venue: every period seconds (Kit.ClubLife.Tick) while alive() it calls each subscriber with
--       -- os.clock(); it starts with the first subscriber and ends once alive() is false
--   VenueSignals.mirror(o)
--       -- keeps o.target's attribute o.targetAttribute true while the boolean attribute o.attribute on
--       -- ReplicatedStorage.<o.folder>.<o.name> is true, and false otherwise, on that attribute's change signal, the
--       -- Configuration found as level finds it. A Configuration still absent after PUBLISH_GRACE is said once through
--       -- o.warn. o: { id, folder, name, attribute, target, targetAttribute, warn, connections }
--   VenueSignals.stateFolder(storage, event) -> Folder
--       -- a venue's club event folder, storage.<event.folder> (event: ClubLifeVenue's EventNames), made when missing,
--       -- its event attribute false and its count 0 when unset. Nothing yields between the look and the make, so two
--       -- callers share one folder
--   VenueSignals.bindable(folder, name) -> BindableEvent  -- the folder's BindableEvent called name, made when missing
-- Mirror of studio/club/VenueSignals.luau in the project folder. Tested by studio/club/tests/venuesignals.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./ClubLifeNames")

local VenueSignals = {}

-- seconds a reader waits for the sky's first publish before an absence counts as a real gap: startup order alone, not a
-- show value, so it lives here; well past a Play's server scripts all having started
VenueSignals.PUBLISH_GRACE = 30

export type Warner = (reason: string, detail: string?) -> ()
-- a venue's event folder names (ClubLifeVenue's EventNames)
export type EventNames = { folder: string, event: string, count: string }
export type LevelOpts = {
	id: string,
	folder: string,
	name: string,
	attribute: string,
	warn: Warner,
	connections: { RBXScriptConnection },
}
export type MirrorOpts = {
	id: string,
	folder: string,
	name: string,
	attribute: string,
	warn: Warner,
	connections: { RBXScriptConnection },
	target: Instance,
	targetAttribute: string,
}
export type Level = {
	read: () -> string?,
	changed: (callback: () -> ()) -> () -> (),
}

local REASON = table.freeze({
	NoLevel = "no crowd level published (the sky's Configuration or its attribute is still absent): the level is Low",
	NoMirror = "the sky's Configuration is still absent: the venue's event stays off",
})

-- finds ReplicatedStorage.<o.folder>.<o.name> whenever it appears: onConfig(it) when it does, fire on each change of
-- o.attribute and as it appears. Every connection goes in o.connections
local function watch(o: LevelOpts | MirrorOpts, onConfig: (Instance) -> (), fire: () -> ())
	local config: Instance? = nil
	local function hookConfig(child: Instance)
		if child.Name ~= o.name or config == child then
			return
		end
		config = child
		onConfig(child)
		table.insert(o.connections, child:GetAttributeChangedSignal(o.attribute):Connect(fire))
		fire()
	end
	local function hookFolder(child: Instance)
		if child.Name ~= o.folder then
			return
		end
		table.insert(o.connections, child.ChildAdded:Connect(hookConfig))
		local found = child:FindFirstChild(o.name)
		if found ~= nil then
			hookConfig(found)
		end
	end
	table.insert(o.connections, ReplicatedStorage.ChildAdded:Connect(hookFolder))
	local folder = ReplicatedStorage:FindFirstChild(o.folder)
	if folder ~= nil then
		hookFolder(folder)
	end
end

function VenueSignals.level(o: LevelOpts): Level
	local attribute = o.attribute
	local listeners: { () -> () } = {}
	local config: Instance? = nil
	local inGrace = true
	local function fire()
		for _, fn in table.clone(listeners) do
			fn()
		end
	end
	local function read(): string?
		local value = if config ~= nil then config:GetAttribute(attribute) else nil
		if type(value) ~= "string" then
			if not inGrace then
				o.warn(REASON.NoLevel, o.id)
			end
			return nil
		end
		return value
	end
	watch(o, function(child: Instance)
		config = child
	end, fire)
	task.delay(VenueSignals.PUBLISH_GRACE, function()
		inGrace = false
		read()
	end)
	return table.freeze({
		read = read,
		changed = function(callback: () -> ()): () -> ()
			table.insert(listeners, callback)
			return function()
				local i = table.find(listeners, callback)
				if i ~= nil then
					table.remove(listeners, i)
				end
			end
		end,
	})
end

function VenueSignals.mirror(o: MirrorOpts)
	local config: Instance? = nil
	watch(o, function(child: Instance)
		config = child
	end, function()
		local c = config :: Instance
		o.target:SetAttribute(o.targetAttribute, c:GetAttribute(o.attribute) == true)
	end)
	task.delay(VenueSignals.PUBLISH_GRACE, function()
		if config == nil then
			o.warn(REASON.NoMirror, o.id)
		end
	end)
end

function VenueSignals.clock(alive: () -> boolean, period: number): (callback: (now: number) -> ()) -> () -> ()
	local subscribers: { (now: number) -> () } = {}
	local running = false
	local function loop()
		while alive() do
			task.wait(period)
			local now = os.clock()
			for _, fn in table.clone(subscribers) do
				fn(now)
			end
		end
		running = false
	end
	return function(callback: (now: number) -> ()): () -> ()
		table.insert(subscribers, callback)
		if not running then
			running = true
			task.spawn(loop)
		end
		return function()
			local i = table.find(subscribers, callback)
			if i ~= nil then
				table.remove(subscribers, i)
			end
		end
	end
end

function VenueSignals.stateFolder(storage: Instance, event: EventNames): Folder
	local found = storage:FindFirstChild(event.folder) :: Folder?
	if found == nil then
		local made = Instance.new(N.Class.Folder) :: Folder
		made.Name = event.folder
		made.Parent = storage
		found = made
	end
	local folder = found :: Folder
	if folder:GetAttribute(event.event) == nil then
		folder:SetAttribute(event.event, false)
	end
	if folder:GetAttribute(event.count) == nil then
		folder:SetAttribute(event.count, 0)
	end
	return folder
end

function VenueSignals.bindable(folder: Instance, name: string): BindableEvent
	local found = folder:FindFirstChild(name)
	if found ~= nil and found:IsA(N.Class.BindableEvent) then
		return found :: BindableEvent
	end
	local made = Instance.new(N.Class.BindableEvent) :: BindableEvent
	made.Name = name
	made.Parent = folder
	return made
end

return table.freeze(VenueSignals)
