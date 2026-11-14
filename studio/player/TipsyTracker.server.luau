--!strict
-- The tipsy tracker (6b3-D D4; contract C5, docs/detail-notes/6b/6b3-c5-tipsy.md), on the server: the one writer of
-- Kit.Food.Tipsy.LevelAttribute on every character Model, a player's and an NPC's alike. It keeps one Tipsy.State per
-- model (the pure machine, ReplicatedStorage.DalbitPlayer.Tipsy) and listens to the food runtime's BindableEvents in
-- ServerStorage.<Kit.Food.Tipsy.Folder>, bound as they appear (that folder's and its children's arrival, no polling):
--   - DrinkEvent (model, Tipsy.Drink) on every alcoholic sip or swig: Tipsy.feed, the level written when it changes,
--     and one task.delay per model to Tipsy.nextDrop (a DecayPeriod on at a reached level, the SettlePeriod on for
--     shots below TIPSY), where Tipsy.tick lowers it or clears the shots and writes again. Each time the drop is timed
--     or cleared, its time goes to the model's Kit.Food.Tipsy.DropAtAttribute (removed with no drop to come), and
--     the shots to its ShotsAttribute (removed at none), each written only when it moves: the drinker's indicator ring
--     fills from the shots and drains toward that time (Tipsy.amount). An event the machine ignores (counted 0) or
--     that isn't a model and a drink warns;
--   - ChaserEvent (model): the ChaserRelief animation on the model (Kit.Food.Tipsy.Chaser); the level and the decay
--     clock are untouched.
-- Every write (0 included) also calls TipsyLook.apply, so the cheeks replicate to every client. While the level shows
-- the hiccups (Tipsy.effects' Hiccups) the model hiccups every Tipsy.hiccupGap seconds: HiccupHop at Action priority on
-- its Animator (an NPC's through NpcAnimSlots' Shot slot) and the hiccup sound from its head (a legacy Sound named
-- Hiccup.SoundName there, which the Mixer puts in its LegacyGroup). An animation or sound id of 0 (a stand-in until
-- the user's upload) is skipped with a warning at most every Kit.Food.Tipsy.WarnGap seconds. NPCs fire the same
-- DrinkEvent with their model; the wobbly walk is each walker's own (TipsyWalk for the local player, the NPC side for
-- NPCs).
-- A model's state, timers and connections go when it is destroyed or leaves the DataModel (a player leaving or
-- respawning); a respawned character starts sober. The clock is workspace:GetServerTimeNow(), the drink events' time.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.TipsyTracker. Mirror of
-- studio/player/TipsyTracker.server.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local NAMES = table.freeze({
	Shared = "DalbitShared",
	Kit = "Kit",
	Player = "DalbitPlayer",
	Tipsy = "Tipsy",
	Look = "TipsyLook",
	Npcs = "DalbitNpcs",
	AnimSlots = "NpcAnimSlots",
	AnimNames = "NpcAnimNames",
	Humanoid = "Humanoid",
	Animator = "Animator",
	AssetPrefix = "rbxassetid://",
})

-- the modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type TipsyT = typeof(require(ReplicatedStorage.DalbitPlayer.Tipsy))
type TipsyLookT = typeof(require(ReplicatedStorage.DalbitPlayer.TipsyLook))
type SlotsT = typeof(require(ServerScriptService.DalbitNpcs.NpcAnimSlots))
type AnimNamesT = typeof(require(ServerScriptService.DalbitNpcs.NpcAnimNames))
type TipsyState = typeof(require(ReplicatedStorage.DalbitPlayer.Tipsy).new())

local playerFolder = ReplicatedStorage:WaitForChild(NAMES.Player)
local Kit = require(ReplicatedStorage:WaitForChild(NAMES.Shared):WaitForChild(NAMES.Kit)) :: KitT
local Tipsy = require(playerFolder:WaitForChild(NAMES.Tipsy)) :: TipsyT
local TipsyLook = require(playerFolder:WaitForChild(NAMES.Look)) :: TipsyLookT
local npcFolder = ServerScriptService:WaitForChild(NAMES.Npcs)
local NpcAnimSlots = require(npcFolder:WaitForChild(NAMES.AnimSlots)) :: SlotsT
local NpcAnimNames = require(npcFolder:WaitForChild(NAMES.AnimNames)) :: AnimNamesT

local RULES = Kit.Food.Tipsy
local LEVEL: string = RULES.LevelAttribute
local DROP_AT: string = RULES.DropAtAttribute
local SHOTS: string = RULES.ShotsAttribute
local HICCUP = RULES.Hiccup

type Entry = {
	model: Model,
	state: TipsyState,
	drop: thread?,
	hiccup: thread?,
	tracks: { [number]: AnimationTrack },
	connections: { RBXScriptConnection },
}

local entries: { [Model]: Entry } = {}
local random = Random.new()

-- ---------------------------------------------------------------- warnings
local lastWarn: { [string]: number } = {}
local function warnLimited(key: string, message: string)
	local now = os.clock()
	local last = lastWarn[key]
	if last ~= nil and now - last < RULES.WarnGap then
		return
	end
	lastWarn[key] = now
	warn("TipsyTracker: " .. message)
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- ---------------------------------------------------------------- animation and sound
-- the entry's track for animation id, loaded onto its Animator and kept on first use; nil (warned) where it has no
-- Animator or the load fails
local function trackFor(entry: Entry, id: number, what: string): AnimationTrack?
	local kept: AnimationTrack? = entry.tracks[id]
	if kept ~= nil then
		return kept
	end
	local humanoid = entry.model:FindFirstChildOfClass(NAMES.Humanoid)
	local animator: Animator? = if humanoid ~= nil
		then humanoid:FindFirstChildOfClass(NAMES.Animator) :: Animator?
		else nil
	if animator == nil then
		warnLimited("animator", entry.model:GetFullName() .. " has no Animator; " .. what .. " not played")
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = NAMES.AssetPrefix .. id
	local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
	if not ok then
		warnLimited("load" .. what, "cannot load " .. what .. " (" .. id .. "): " .. tostring(loaded))
		return nil
	end
	local track: AnimationTrack = loaded
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = false
	entry.tracks[id] = track
	return track
end

local function play(entry: Entry, id: number, what: string)
	if id == 0 then
		warnLimited(what, what .. " has no uploaded animation id yet (0 in Kit.Food.Tipsy); not played")
		return
	end
	local npc = NpcAnimSlots.forModel(entry.model)
	if npc ~= nil then
		NpcAnimSlots.shot(npc, id, { priority = NpcAnimNames.Priority.Action })
		return
	end
	local track = trackFor(entry, id, what)
	if track ~= nil then
		track:Play()
	end
end

local function hiccupSound(entry: Entry)
	if HICCUP.Sound == 0 then
		warnLimited("sound", "the hiccup sound has no uploaded id yet (Kit.Food.Tipsy.Hiccup.Sound 0); not played")
		return
	end
	local head = entry.model:FindFirstChild(RULES.Look.Head)
	if head == nil or not head:IsA("BasePart") then
		warnLimited("head", entry.model:GetFullName() .. " has no head part; its hiccup is not heard")
		return
	end
	local sound = head:FindFirstChild(HICCUP.SoundName)
	if sound == nil or not sound:IsA("Sound") then
		local made = Instance.new("Sound")
		made.Name = HICCUP.SoundName
		made.SoundId = NAMES.AssetPrefix .. HICCUP.Sound
		made.Volume = HICCUP.Volume
		made.Parent = head
		sound = made
	end
	(sound :: Sound):Play()
end

-- ---------------------------------------------------------------- the hiccups
local function stopHiccups(entry: Entry)
	local thread = entry.hiccup
	if thread ~= nil then
		task.cancel(thread)
		entry.hiccup = nil
	end
end

local function hiccups(entry: Entry)
	local on = Tipsy.effects(RULES, entry.state.level, false).Hiccups
	if not on then
		stopHiccups(entry)
		return
	end
	if entry.hiccup ~= nil then
		return
	end
	entry.hiccup = task.delay(Tipsy.hiccupGap(RULES, random:NextNumber()), function()
		entry.hiccup = nil
		if entries[entry.model] ~= entry then
			return
		end
		play(entry, HICCUP.Anim, "HiccupHop")
		hiccupSound(entry)
		hiccups(entry)
	end)
end

-- ---------------------------------------------------------------- the level
local function write(entry: Entry, level: number)
	entry.model:SetAttribute(LEVEL, level)
	TipsyLook.apply(entry.model, level)
	hiccups(entry)
end

-- the next drop's time on the model (nil removes it), written only when it moves
local function writeDropAt(entry: Entry, at: number?)
	if entry.model:GetAttribute(DROP_AT) ~= at then
		entry.model:SetAttribute(DROP_AT, at)
	end
end

-- the model's shots (nil removes them), written only when they move
local function writeShots(entry: Entry, shots: number?)
	if entry.model:GetAttribute(SHOTS) ~= shots then
		entry.model:SetAttribute(SHOTS, shots)
	end
end

local function scheduleDrop(entry: Entry)
	local thread = entry.drop
	if thread ~= nil then
		task.cancel(thread)
		entry.drop = nil
	end
	-- a drop already due (an event whose time was well behind now) is written before the next is timed
	local level, changed = Tipsy.tick(entry.state, RULES, now())
	if changed then
		write(entry, level)
	end
	local at = Tipsy.nextDrop(entry.state, RULES, now())
	local shots = entry.state.shots
	writeShots(entry, if shots > 0 then shots else nil)
	writeDropAt(entry, at)
	if at == nil then
		return
	end
	entry.drop = task.delay(math.max(at - now(), 0), function()
		entry.drop = nil
		if entries[entry.model] ~= entry then
			return
		end
		scheduleDrop(entry) -- writes the drop that is due, then times the next
	end)
end

-- ---------------------------------------------------------------- per model
local function forget(model: Model)
	local entry = entries[model]
	if entry == nil then
		return
	end
	entries[model] = nil
	for _, c in entry.connections do
		c:Disconnect()
	end
	stopHiccups(entry)
	local thread = entry.drop
	if thread ~= nil then
		task.cancel(thread)
	end
	-- a model that comes back (an NPC re-parented) starts sober, not at a level or a drop nothing tracks
	writeDropAt(entry, nil)
	writeShots(entry, nil)
	if entry.state.level ~= 0 then
		entry.state.level = 0
		model:SetAttribute(LEVEL, 0)
		TipsyLook.apply(model, 0)
	end
end

local function entryFor(model: Model): Entry
	local entry = entries[model]
	if entry ~= nil then
		return entry
	end
	local made: Entry = {
		model = model,
		state = Tipsy.new(),
		tracks = {},
		connections = {
			model.Destroying:Connect(function()
				forget(model)
			end),
			model.AncestryChanged:Connect(function()
				if not model:IsDescendantOf(game) then
					forget(model)
				end
			end),
		},
	}
	entries[model] = made
	return made
end

local function isModel(value: any): boolean
	return typeof(value) == "Instance" and value:IsA("Model") and value:IsDescendantOf(game)
end

local function onDrink(model: any, event: any)
	if not isModel(model) then
		warnLimited("drinkModel", "a drink event without a character model in the game; ignored")
		return
	end
	if type(event) ~= "table" or type(event.shots) ~= "number" or type(event.at) ~= "number" then
		warnLimited(
			"drinkEvent",
			"a drink event for " .. model:GetFullName() .. " without numeric shots and at; ignored"
		)
		return
	end
	if event.drink ~= nil and type(event.drink) ~= "string" then
		warnLimited("drinkId", "a drink event for " .. model:GetFullName() .. " with a non-string drink id; ignored")
		return
	end
	local entry = entryFor(model)
	local level, changed, counted = Tipsy.feed(entry.state, RULES, event)
	if counted == 0 then
		warnLimited("drinkCounted", "a drink event for " .. model:GetFullName() .. " counted nothing (bad shots or at)")
	end
	if changed then
		write(entry, level)
	end
	scheduleDrop(entry)
end

local function onChaser(model: any)
	if not isModel(model) then
		warnLimited("chaserModel", "a chaser event without a character model in the game; ignored")
		return
	end
	play(entryFor(model), RULES.Chaser.Anim, "ChaserRelief")
end

-- ---------------------------------------------------------------- the events
local eventConnections: { [Instance]: { RBXScriptConnection } } = {}

local function unbindEvent(event: Instance)
	local list = eventConnections[event]
	if list == nil then
		return
	end
	eventConnections[event] = nil
	for _, c in list do
		c:Disconnect()
	end
end

local function bindEvent(child: Instance)
	if eventConnections[child] ~= nil or not child:IsA("BindableEvent") then
		return
	end
	local handler = if child.Name == RULES.DrinkEvent
		then onDrink
		elseif child.Name == RULES.ChaserEvent then onChaser
		else nil
	if handler == nil then
		return
	end
	eventConnections[child] = {
		child.Event:Connect(handler),
		child.Destroying:Connect(function()
			unbindEvent(child)
		end),
	}
end

local folderConnections: { RBXScriptConnection } = {}
local function bindFolder(folder: Instance)
	if folder.Name ~= RULES.Folder then
		return
	end
	for _, child in folder:GetChildren() do
		bindEvent(child)
	end
	folderConnections[#folderConnections + 1] = folder.ChildAdded:Connect(bindEvent)
end

folderConnections[#folderConnections + 1] = ServerStorage.ChildAdded:Connect(bindFolder)
local existing = ServerStorage:FindFirstChild(RULES.Folder)
if existing ~= nil then
	bindFolder(existing)
end

local stopping: RBXScriptConnection
stopping = script.Destroying:Connect(function()
	stopping:Disconnect()
	for _, c in folderConnections do
		c:Disconnect()
	end
	for event in eventConnections do
		unbindEvent(event)
	end
	for model in entries do
		forget(model)
	end
end)
