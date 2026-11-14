--!strict
-- The server's model of every NPC body's animation slots (brief 61 item 242): the one way server code starts, stops and
-- reads a body's Act, Over, Shot, Walk and Pose animations (NpcAnimNames.Slot), and the publisher of a body's Path and
-- Seed.
-- Behind the switch (Kit.Npc.ClientAnim, read here once, so no server reader depends on start order; NpcAnimSwitch
-- mirrors it for the clients): off, it plays each track on the body's Animator as
-- the callers always did; on, it plays nothing and publishes each slot's packed record (NpcAnimRecord) on the model's
-- NpcAnimNames.SlotAttr attribute, which each client's runner plays. Either way it keeps the record each slot started
-- in the body's book (NpcAnimSlotBook), and server logic reads track state from here, never from the Animator.
--   NpcAnimSlots.register(npc)          -- NpcBody.spawn's: the body joins the model -> npc lookup, left when its
--                                       -- model is destroyed
--   NpcAnimSlots.forModel(model) -> Npc? -- the registered body of model (callers holding only a model)
--   NpcAnimSlots.play(npc, slot, rec)   -- slot starts rec (start and clock the caller's; a one-shot's seq its own or
--                                       -- the slot's next). Off: the track for rec's id (loaded once per body, looped
--                                       -- and priority set from rec) plays at rec's fade, weight and rate, its
--                                       -- TimePosition set when rec began in the past; the slot's previous track, when
--                                       -- another and still playing, stops at rec's fade (the Shot slot's go on, as
--                                       -- separate one-shots always did). On: the record is published. A record out of
--                                       -- range warns and starts nothing
--   NpcAnimSlots.shot(npc, id, opts?)   -- a one-shot of id on the Shot slot now, on clock Server; opts: priority,
--                                       -- fade, rate (1 where nil), weight, name. Its seq is the slot's next
--   NpcAnimSlots.stop(npc, slot, fade?) -- slot plays nothing: off, its track stops at fade (the Animator's default where
--                                       -- nil); on, the attribute is removed
--   NpcAnimSlots.isPlaying(npc, slot) -> boolean -- off, the slot's track's IsPlaying; on, the book's (a looped record
--                                       -- until stopped, a one-shot until its start plus Length over rate)
--   NpcAnimSlots.endsAt(npc, slot) -> number? -- the server time a slot's one-shot ends; nil for a looped one, a stopped
--                                       -- slot or a Length not loaded yet
--   NpcAnimSlots.record(npc, slot) -> Record? -- the record the slot last started, nil once stopped
--   NpcAnimSlots.onPlayed(npc, fn(slot, rec)) -> () -> () -- fn runs after each play or shot on the body; the returned
--                                       -- function disconnects it (dropped with the body too)
--   NpcAnimSlots.path(npc, path) / NpcAnimSlots.clearPath(npc) -- on: publishes or removes an anchored body's walk
--                                       -- (NpcAnimRecord path); off: nothing (the server moves the body)
--   NpcAnimSlots.seed(npc, name)        -- on: publishes the body's lag seed name; off: nothing
--   NpcAnimSlots.enabled() -> boolean   -- the switch: Kit.Npc.ClientAnim, read on first use and kept (or the reader
--                                       -- useSwitch set)
--   NpcAnimSlots.useSwitch(read)        -- the switch's reader in place of Kit's: the offline tests' (ServerStorage is
--                                       -- not there offline); the game never calls it
-- State: the model -> npc lookup, each animation id's Length (read from a track the server loads, played or not, for
-- one-shots only) and the switch and priority lookups, made on first use, are this module's own; a body's book, loaded
-- tracks and listeners live on its record under `animSlots`.
-- Roblox API is touched only inside the functions, so the offline tests can require NpcBody, which requires this.
-- ModuleScript at ServerScriptService.DalbitNpcs.NpcAnimSlots. Tested, with its pure part NpcAnimSlotBook, by
-- studio/npc/tests/npcanimslots.luau.
local NpcAnimNames = require("./NpcAnimNames")
local NpcAnimRecord = require("./NpcAnimRecord")
local NpcAnimPlace = require("./NpcAnimPlace")
local NpcAnimSlotBook = require("./NpcAnimSlotBook")

type Record = NpcAnimRecord.Record
type PathRecord = NpcAnimRecord.PathRecord

-- the body fields this module reads (NpcBody's record carries them)
export type Npc = {
	name: string?,
	model: Model,
	animator: Animator,
	animSlots: State?,
	[string]: any,
}

-- a body's slot state: its book, the track each slot plays (off), its loaded tracks by id, the ids that did not load
-- (warned once) and its listeners
export type State = {
	book: NpcAnimSlotBook.Book,
	tracks: { [string]: AnimationTrack? },
	loaded: { [number]: AnimationTrack? },
	failed: { [number]: true },
	listeners: { [number]: (string, Record) -> () },
	nextListener: number,
}

export type ShotOpts = {
	priority: string?,
	fade: number?,
	rate: number?,
	weight: number?,
	name: string?,
}

local NpcAnimSlots = {}

local MODULE = "NpcAnimSlots"
local NAMES = table.freeze({
	AssetPrefix = "rbxassetid://",
})
local SLOT = NpcAnimNames.Slot
local SERVER = NpcAnimNames.Clock.Server

local bodies: { [Model]: Npc } = {}
local lengths: { [number]: number } = {}
local switchOn: (() -> boolean)? = nil
local priorities: { [string]: Enum.AnimationPriority }? = nil

-- the switch: Kit.Npc.ClientAnim, required on first use (ServerStorage is not there offline) and kept
function NpcAnimSlots.enabled(): boolean
	local fn = switchOn
	if fn == nil then
		local ServerStorage = game:GetService("ServerStorage")
		local on = require(ServerStorage.DalbitBuild.Kit).Npc.ClientAnim == true
		local read = function(): boolean
			return on
		end
		switchOn = read
		return on
	end
	return fn()
end

function NpcAnimSlots.useSwitch(read: () -> boolean)
	switchOn = read
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function state(npc: Npc): State
	local s = npc.animSlots
	if s == nil then
		s = { book = NpcAnimSlotBook.new(), tracks = {}, loaded = {}, failed = {}, listeners = {}, nextListener = 0 }
		npc.animSlots = s
	end
	return s :: State
end

-- ---------------------------------------------------------------- bodies
function NpcAnimSlots.register(npc: Npc)
	local model = npc.model
	bodies[model] = npc
	state(npc)
	local ending
	ending = model.Destroying:Connect(function()
		ending:Disconnect()
		if bodies[model] == npc then
			bodies[model] = nil
		end
		table.clear(state(npc).listeners)
	end)
end

function NpcAnimSlots.forModel(model: Model): Npc?
	return bodies[model]
end

-- ---------------------------------------------------------------- tracks
-- the body's track for id, loaded once (nil when it did not load: warned once)
local function trackFor(npc: Npc, id: number): AnimationTrack?
	local s = state(npc)
	local kept = s.loaded[id]
	if kept ~= nil or s.failed[id] ~= nil then
		return kept
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = NAMES.AssetPrefix .. id
	local ok, loaded = pcall(npc.animator.LoadAnimation, npc.animator, anim)
	if not ok then
		warn(MODULE .. ": cannot load animation " .. id .. ": " .. tostring(loaded))
		s.failed[id] = true
		return nil
	end
	local track: AnimationTrack = loaded
	s.loaded[id] = track
	return track
end

-- id's Length, cached once known (an AnimationTrack's Length reads 0 until it loads)
local function lengthOf(npc: Npc, id: number): number
	local known = lengths[id]
	if known ~= nil then
		return known
	end
	local t = trackFor(npc, id)
	local length = if t ~= nil then t.Length else 0
	if length > 0 then
		lengths[id] = length
	end
	return length
end

local function priorityOf(rec: Record): Enum.AnimationPriority?
	local name = rec.priority
	if name == nil then
		return nil
	end
	local byName = priorities
	if byName == nil then
		local built: { [string]: Enum.AnimationPriority } = {}
		for _, item in Enum.AnimationPriority:GetEnumItems() do
			built[item.Name] = item
		end
		byName = built
		priorities = built
	end
	return (byName :: { [string]: Enum.AnimationPriority })[name]
end

-- off: the slot's track plays rec (the header)
local function playTrack(npc: Npc, slot: string, rec: Record)
	local s = state(npc)
	local t = trackFor(npc, rec.id)
	local old = s.tracks[slot]
	if old ~= nil and old ~= t and slot ~= SLOT.Shot and old.IsPlaying then
		old:Stop(rec.fade)
	end
	if t == nil then
		s.tracks[slot] = nil
		return
	end
	local priority = priorityOf(rec)
	if priority ~= nil then
		t.Priority = priority
	end
	t.Looped = rec.looped
	local weight = if rec.weight ~= nil then rec.weight else 1
	t:Play(rec.fade, weight, rec.rate)
	local position = NpcAnimPlace.at(rec, if rec.clock == SERVER then now() else NpcAnimPlace.begins(rec), t.Length)
	if position > 0 then
		t.TimePosition = position
	end
	s.tracks[slot] = t
end

local function publish(npc: Npc, slot: string, text: string?)
	npc.model:SetAttribute(NpcAnimNames.SlotAttr[slot], text)
end

-- ---------------------------------------------------------------- slots
function NpcAnimSlots.play(npc: Npc, slot: string, rec: Record)
	local s = state(npc)
	if not rec.looped and rec.seq == nil then
		local copy = table.clone(rec)
		copy.seq = NpcAnimSlotBook.nextSeq(s.book, slot)
		rec = copy
	end
	local text, err = NpcAnimRecord.encode(rec)
	if text == nil then
		warn(MODULE .. ": " .. tostring(npc.name) .. "'s " .. slot .. " not played: " .. tostring(err))
		return
	end
	NpcAnimSlotBook.start(s.book, slot, rec)
	if NpcAnimSlots.enabled() then
		if not rec.looped then
			lengthOf(npc, rec.id) -- loaded now, so isPlaying and endsAt know when it ends
		end
		publish(npc, slot, text)
	else
		playTrack(npc, slot, rec)
	end
	for _, fn in table.clone(s.listeners) do
		fn(slot, rec)
	end
end

function NpcAnimSlots.shot(npc: Npc, id: number, opts: ShotOpts?)
	local o: ShotOpts = if opts ~= nil then opts else {}
	NpcAnimSlots.play(npc, SLOT.Shot, {
		id = id,
		clock = SERVER,
		start = now(),
		rate = if o.rate ~= nil then o.rate else 1,
		looped = false,
		name = o.name,
		weight = o.weight,
		priority = o.priority,
		fade = o.fade,
	})
end

function NpcAnimSlots.stop(npc: Npc, slot: string, fade: number?)
	local s = state(npc)
	NpcAnimSlotBook.stop(s.book, slot)
	if NpcAnimSlots.enabled() then
		publish(npc, slot, nil)
		return
	end
	local t = s.tracks[slot]
	s.tracks[slot] = nil
	if t ~= nil then
		t:Stop(fade)
	end
end

function NpcAnimSlots.record(npc: Npc, slot: string): Record?
	return NpcAnimSlotBook.record(state(npc).book, slot)
end

function NpcAnimSlots.isPlaying(npc: Npc, slot: string): boolean
	local s = state(npc)
	if not NpcAnimSlots.enabled() then
		local t = s.tracks[slot]
		return t ~= nil and t.IsPlaying
	end
	local rec = NpcAnimSlotBook.record(s.book, slot)
	if rec == nil then
		return false
	end
	return NpcAnimSlotBook.isPlaying(s.book, slot, now(), lengthOf(npc, rec.id))
end

function NpcAnimSlots.endsAt(npc: Npc, slot: string): number?
	local s = state(npc)
	local rec = NpcAnimSlotBook.record(s.book, slot)
	if rec == nil then
		return nil
	end
	return NpcAnimSlotBook.endsAt(s.book, slot, lengthOf(npc, rec.id))
end

function NpcAnimSlots.onPlayed(npc: Npc, fn: (string, Record) -> ()): () -> ()
	local s = state(npc)
	s.nextListener += 1
	local key = s.nextListener
	s.listeners[key] = fn
	return function()
		s.listeners[key] = nil
	end
end

-- ---------------------------------------------------------------- club publishers
function NpcAnimSlots.path(npc: Npc, path: PathRecord)
	if not NpcAnimSlots.enabled() then
		return
	end
	local text, err = NpcAnimRecord.encodePath(path)
	if text == nil then
		warn(MODULE .. ": " .. tostring(npc.name) .. "'s path not published: " .. tostring(err))
		return
	end
	publish(npc, SLOT.Path, text)
end

function NpcAnimSlots.clearPath(npc: Npc)
	if NpcAnimSlots.enabled() then
		publish(npc, SLOT.Path, nil)
	end
end

function NpcAnimSlots.seed(npc: Npc, name: string)
	if NpcAnimSlots.enabled() then
		publish(npc, SLOT.Seed, name)
	end
end

return table.freeze(NpcAnimSlots)
