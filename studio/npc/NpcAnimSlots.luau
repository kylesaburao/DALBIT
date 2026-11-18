--!strict
-- The server's model of every NPC body's animation slots (brief 61 item 242): the one way server code starts, stops and
-- reads a body's Act, Over, Shot, Walk and Pose animations (NpcAnimNames.Slot), and the publisher of a body's Path and
-- Seed.
-- The server plays nothing: it publishes each slot's packed record (NpcAnimRecord) on the model's NpcAnimNames.SlotAttr
-- attribute, which each client's runner plays. It keeps the record each slot started in the body's book
-- (NpcAnimSlotBook), and server logic reads track state from here, never from the Animator.
--   NpcAnimSlots.register(npc)          -- NpcBody.spawn's: the body joins the model -> npc lookup, left when its
--                                       -- model is destroyed
--   NpcAnimSlots.forModel(model) -> Npc? -- the registered body of model (callers holding only a model)
--   NpcAnimSlots.play(npc, slot, rec)   -- slot starts rec (start and clock the caller's; a one-shot's seq its own or
--                                       -- the slot's next): the record is published. A record out of range warns and
--                                       -- starts nothing
--   NpcAnimSlots.shot(npc, id, opts?)   -- a one-shot of id on the Shot slot now, on clock Server; opts: priority,
--                                       -- fade, rate (1 where nil), weight, name. Its seq is the slot's next
--   NpcAnimSlots.stop(npc, slot, fade?) -- slot plays nothing: the attribute is removed (each client stops the slot's
--                                       -- track at its last record's fade, so fade is unread)
--   NpcAnimSlots.isPlaying(npc, slot) -> boolean -- the book's: a looped record until stopped, a one-shot until its
--                                       -- start plus Length over rate
--   NpcAnimSlots.endsAt(npc, slot) -> number? -- the server time a slot's one-shot ends; nil for a looped one, a stopped
--                                       -- slot or a Length not loaded yet
--   NpcAnimSlots.record(npc, slot) -> Record? -- the record the slot last started, nil once stopped
--   NpcAnimSlots.onPlayed(npc, fn(slot, rec)) -> () -> () -- fn runs after each play or shot on the body; the returned
--                                       -- function disconnects it (dropped with the body too)
--   NpcAnimSlots.path(npc, path) / NpcAnimSlots.clearPath(npc) -- publishes or removes an anchored body's walk
--                                       -- (NpcAnimRecord path)
--   NpcAnimSlots.seed(npc, name)        -- publishes the body's lag seed name
-- State: the model -> npc lookup and each animation id's Length (read from a track the server loads and never plays,
-- for one-shots only) are this module's own; a body's book, loaded tracks and listeners live on its record under
-- `animSlots`.
-- Roblox API is touched only inside the functions, so the offline tests can require NpcBody, which requires this.
-- ModuleScript at ServerScriptService.DalbitNpcs.NpcAnimSlots. Tested, with its pure part NpcAnimSlotBook, by
-- studio/npc/tests/npcanimslots.luau.
local NpcAnimNames = require("./NpcAnimNames")
local NpcAnimRecord = require("./NpcAnimRecord")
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

-- a body's slot state: its book, its loaded tracks by id, the ids that did not load (warned once) and its listeners
export type State = {
	book: NpcAnimSlotBook.Book,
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

local function now(): number
	return workspace:GetServerTimeNow()
end

local function state(npc: Npc): State
	local s = npc.animSlots
	if s == nil then
		s = { book = NpcAnimSlotBook.new(), loaded = {}, failed = {}, listeners = {}, nextListener = 0 }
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
	if not rec.looped then
		lengthOf(npc, rec.id) -- loaded now, so isPlaying and endsAt know when it ends
	end
	publish(npc, slot, text)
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

function NpcAnimSlots.stop(npc: Npc, slot: string, _fade: number?)
	NpcAnimSlotBook.stop(state(npc).book, slot)
	publish(npc, slot, nil)
end

function NpcAnimSlots.record(npc: Npc, slot: string): Record?
	return NpcAnimSlotBook.record(state(npc).book, slot)
end

function NpcAnimSlots.isPlaying(npc: Npc, slot: string): boolean
	local s = state(npc)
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
	local text, err = NpcAnimRecord.encodePath(path)
	if text == nil then
		warn(MODULE .. ": " .. tostring(npc.name) .. "'s path not published: " .. tostring(err))
		return
	end
	publish(npc, SLOT.Path, text)
end

function NpcAnimSlots.clearPath(npc: Npc)
	publish(npc, SLOT.Path, nil)
end

function NpcAnimSlots.seed(npc: Npc, name: string)
	publish(npc, SLOT.Seed, name)
end

return table.freeze(NpcAnimSlots)
