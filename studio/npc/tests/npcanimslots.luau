-- Offline tests for the server's NPC animation slots: NpcAnimSlotBook (a slot's record, a one-shot's end, the seq),
-- NpcAnimSlots with the switch off (each slot's track plays on the body's Animator as the callers always did, nothing
-- published) and on (each slot's record published on its attribute, nothing played, the book read for isPlaying and
-- endsAt), its listeners, and NpcBody's switch: off it plays the action and walk tracks, on it keeps their state and
-- publishes the Act and Walk slots. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/npc/tests/npcanimslots.luau studio/npc/NpcAnimSlots.luau studio/npc/NpcBody.luau
-- NpcAnimSlots and NpcBody come in as text and load behind a fake environment (the Luau command line can't give a
-- required module globals): a fake Animator, model, clock and Kit (the switch's value). It prints one line per test and
-- ends with the totals; it exits with an error when a test fails. The values below are the tests' own.
local slotsSrc, bodySrc = ...
local NpcAnimNames = require("../NpcAnimNames")
local NpcAnimRecord = require("../NpcAnimRecord")
local NpcAnimPlace = require("../NpcAnimPlace")
local NpcAnimSlotBook = require("../NpcAnimSlotBook")
local NpcDrive = require("../NpcDrive")
local NpcGait = require("../NpcGait")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local SLOT, ATTR = NpcAnimNames.Slot, NpcAnimNames.SlotAttr
local SERVER, MUSIC = NpcAnimNames.Clock.Server, NpcAnimNames.Clock.Music
local STAMP = 1763112345.5 -- a server time's magnitude
local LENGTH = 2 -- every fake track's Length, in seconds
local PREFIX = "rbxassetid://" -- an AnimationId's form, as Roblox writes it

-- ---------------------------------------------------------------- fakes
-- a fake AnimationTrack for id: logs its plays and stops
local function newTrack(id: number, log: { string }): any
	return {
		Animation = { AnimationId = PREFIX .. id },
		Length = LENGTH,
		Speed = 1,
		AdjustSpeed = function(self: any, speed: number)
			self.Speed = speed
		end,
		Looped = false,
		Priority = { Name = "Core" },
		IsPlaying = false,
		TimePosition = 0,
		Play = function(self: any, fade: number?, weight: number?, rate: number?)
			self.IsPlaying = true
			self.played = { fade = fade, weight = weight, rate = rate }
			table.insert(log, "play " .. id)
		end,
		Stop = function(self: any, fade: number?)
			self.IsPlaying = false
			self.stopFade = fade
			table.insert(log, "stop " .. id)
		end,
	}
end

-- a world: the switch, the clock, the warnings, the play log, and NpcAnimSlots and NpcBody loaded behind it
local function world(on: boolean): any
	local w: any = { kit = { Npc = { ClientAnim = on } }, now = STAMP, warnings = {}, log = {} }
	local KIT = {} -- Kit's place, as ServerStorage.DalbitBuild.Kit reads
	local priorities = {}
	for _, name in NpcAnimNames.Priority do
		table.insert(priorities, { Name = name })
	end
	local env: any = {
		math = math,
		string = string,
		table = table,
		pcall = pcall,
		tostring = tostring,
		tonumber = tonumber,
		type = type,
		warn = function(message: string)
			table.insert(w.warnings, message)
		end,
		game = {
			GetService = function(): any
				return { DalbitBuild = { Kit = KIT } }
			end,
		},
		workspace = {
			GetServerTimeNow = function(): number
				return w.now
			end,
		},
		Instance = {
			new = function(): any
				return {}
			end,
		},
		-- the root's flat speed (NpcBody.animate reads only its Magnitude)
		Vector3 = {
			new = function(x: number, y: number, z: number): any
				return { X = x, Y = y, Z = z, Magnitude = math.sqrt(x * x + y * y + z * z) }
			end,
		},
		Enum = {
			AnimationPriority = {
				GetEnumItems = function(): { any }
					return priorities
				end,
			},
		},
	}
	local requires: { [any]: any } = {
		["./NpcAnimNames"] = NpcAnimNames,
		["./NpcAnimRecord"] = NpcAnimRecord,
		["./NpcAnimPlace"] = NpcAnimPlace,
		["./NpcAnimSlotBook"] = NpcAnimSlotBook,
		["./NpcDrive"] = NpcDrive,
		["./NpcGait"] = NpcGait,
		[KIT] = w.kit,
	}
	env.require = function(m: any): any
		return assert(requires[m], "an unknown module: " .. tostring(m))
	end
	local function load(src: string, name: string): any
		local chunk, err = loadstring(src, name)
		assert(chunk ~= nil, tostring(err))
		setfenv(chunk, env)
		return chunk()
	end
	w.Slots = load(slotsSrc, "NpcAnimSlots")
	requires["./NpcAnimSlots"] = w.Slots
	w.Body = load(bodySrc, "NpcBody")
	return w
end

-- a body: a fake model with attributes, an Animator whose tracks log to w.log, NpcBody's state fields
local function body(w: any): any
	local attrs: { [string]: any } = {}
	local model: any = {
		Destroying = {
			Connect = function(_: any, fn: () -> ()): any
				w.destroy = fn
				return { Disconnect = function() end }
			end,
		},
		SetAttribute = function(_: any, name: string, value: any)
			attrs[name] = value
		end,
	}
	local animator: any = {
		loads = 0,
		LoadAnimation = function(self: any, anim: any): any
			self.loads += 1
			local id = tonumber(string.sub(anim.AnimationId, #PREFIX + 1))
			return newTrack(id :: number, w.log)
		end,
	}
	local npc: any = {
		name = "Test",
		model = model,
		animator = animator,
		attrs = attrs,
		humanoid = { Sit = false, HipHeight = 2 },
		root = { AssemblyLinearVelocity = { X = 0, Y = 0, Z = 0 } },
		baseTracks = {},
		cfg = {
			Fade = 0.3,
			Default = { Walk = 1 },
			MovingSpeed = 0.5,
			RunSpeed = 12,
			WalkStride = 6,
			RunStride = 12,
			StrideHipHeight = 2,
			Drive = { Rate = 0.05 },
		},
	}
	w.Slots.register(npc)
	return npc
end

local function loop(id: number, start: number): any
	return { id = id, clock = SERVER, start = start, rate = 1, looped = true, priority = "Action", fade = 0.2 }
end

-- ---------------------------------------------------------------- NpcAnimSlotBook
test(
	"NpcAnimSlotBook: a slot's record, a one-shot's end at its begin plus length over rate, a looped one's none",
	function()
		local book = NpcAnimSlotBook.new()
		eq(NpcAnimSlotBook.record(book, SLOT.Shot), nil, "empty")
		eq(NpcAnimSlotBook.isPlaying(book, SLOT.Shot, STAMP, LENGTH), false, "nothing plays")
		local shot = { id = 5, clock = SERVER, start = STAMP, rate = 2, looped = false, lag = 0.5 }
		NpcAnimSlotBook.start(book, SLOT.Shot, shot)
		near(NpcAnimSlotBook.endsAt(book, SLOT.Shot, LENGTH) :: number, STAMP + 0.5 + 1, "begins + length / rate")
		eq(NpcAnimSlotBook.isPlaying(book, SLOT.Shot, STAMP + 1.4, LENGTH), true, "before its end")
		eq(NpcAnimSlotBook.isPlaying(book, SLOT.Shot, STAMP + 1.5, LENGTH), false, "at its end")
		eq(NpcAnimSlotBook.endsAt(book, SLOT.Shot, 0), nil, "a length not loaded")
		eq(NpcAnimSlotBook.isPlaying(book, SLOT.Shot, STAMP + 9, 0), true, "unknown end: playing")
		NpcAnimSlotBook.start(book, SLOT.Act, loop(6, STAMP))
		eq(NpcAnimSlotBook.endsAt(book, SLOT.Act, LENGTH), nil, "looped: no end")
		eq(NpcAnimSlotBook.isPlaying(book, SLOT.Act, STAMP + 99, LENGTH), true, "looped: till stopped")
		NpcAnimSlotBook.stop(book, SLOT.Act)
		eq(NpcAnimSlotBook.record(book, SLOT.Act), nil, "stopped")
	end
)

test("NpcAnimSlotBook: a slot's seq runs on from its last one-shot's", function()
	local book = NpcAnimSlotBook.new()
	eq(NpcAnimSlotBook.nextSeq(book, SLOT.Shot), 0, "first")
	NpcAnimSlotBook.start(book, SLOT.Shot, { id = 5, clock = SERVER, start = STAMP, rate = 1, looped = false, seq = 4 })
	eq(NpcAnimSlotBook.nextSeq(book, SLOT.Shot), 5, "one past")
	NpcAnimSlotBook.stop(book, SLOT.Shot)
	eq(NpcAnimSlotBook.nextSeq(book, SLOT.Shot), 5, "kept past a stop")
end)

-- ---------------------------------------------------------------- the switch
test("the switch is Kit.Npc.ClientAnim, read once and kept, whatever starts first", function()
	local w = world(true)
	eq(w.Slots.enabled(), true, "on")
	w.kit.Npc.ClientAnim = false
	eq(w.Slots.enabled(), true, "kept")
	w.Slots.useSwitch(function(): boolean
		return false
	end)
	eq(w.Slots.enabled(), false, "a test's reader")
end)

-- ---------------------------------------------------------------- the switch off
test("switch off: a slot plays its track as today, publishing nothing; the next stops it, stop stops it", function()
	local w = world(false)
	local npc = body(w)
	eq(w.Slots.enabled(), false, "Kit.Npc.ClientAnim")
	w.Slots.play(npc, SLOT.Act, loop(7, STAMP))
	eq(table.concat(w.log, ","), "play 7", "played")
	eq(npc.attrs[ATTR.Act], nil, "nothing published")
	eq(w.Slots.isPlaying(npc, SLOT.Act), true, "the track's IsPlaying")
	w.Slots.play(npc, SLOT.Act, loop(8, STAMP))
	eq(table.concat(w.log, ","), "play 7,stop 7,play 8", "the slot's old track stops")
	w.Slots.stop(npc, SLOT.Act, 0.1)
	eq(table.concat(w.log, ","), "play 7,stop 7,play 8,stop 8", "stopped")
	eq(w.Slots.isPlaying(npc, SLOT.Act), false, "nothing plays")
	eq(w.Slots.record(npc, SLOT.Act), nil, "the book's slot is empty")
end)

test("switch off: a track loads once per id, set from the record, placed where a past start has it", function()
	local w = world(false)
	local npc = body(w)
	local rec = loop(7, STAMP - 0.5)
	rec.weight, rec.rate = 0.4, 2
	w.Slots.play(npc, SLOT.Over, rec)
	w.Slots.stop(npc, SLOT.Over)
	w.Slots.play(npc, SLOT.Over, rec)
	eq(npc.animator.loads, 1, "loaded once")
	local t = npc.animSlots.loaded[7]
	eq(t.Looped, true, "looped from the record")
	eq(t.Priority.Name, "Action", "priority from the record")
	eq(t.played.fade, 0.2, "fade")
	eq(t.played.weight, 0.4, "weight")
	eq(t.played.rate, 2, "rate")
	near(t.TimePosition, 1, "half a second in at rate 2")
end)

test("switch off: one-shots on the Shot slot each play out, with their own seqs", function()
	local w = world(false)
	local npc = body(w)
	w.Slots.shot(npc, 9, { priority = "Action", fade = 0.1 })
	w.Slots.shot(npc, 10)
	eq(table.concat(w.log, ","), "play 9,play 10", "the first goes on")
	eq((w.Slots.record(npc, SLOT.Shot) :: any).seq, 1, "the second's seq")
	eq((w.Slots.record(npc, SLOT.Shot) :: any).start, STAMP, "now, on the server clock")
end)

test("switch off: listeners hear each play, until disconnected or the body goes", function()
	local w = world(false)
	local npc = body(w)
	local heard = {}
	local stop = w.Slots.onPlayed(npc, function(slot: string, rec: any)
		table.insert(heard, slot .. " " .. rec.id)
	end)
	w.Slots.onPlayed(npc, function(slot: string)
		table.insert(heard, "second " .. slot)
	end)
	w.Slots.play(npc, SLOT.Act, loop(7, STAMP))
	stop()
	w.Slots.shot(npc, 9)
	eq(table.concat(heard, ","), "Act 7,second Act,second Shot", "both, then the second alone")
	eq(w.Slots.forModel(npc.model), npc, "registered")
	w.destroy()
	eq(w.Slots.forModel(npc.model), nil, "gone with its model")
	w.Slots.shot(npc, 9)
	eq(#heard, 3, "no listener after")
end)

test("switch off: a path and a seed publish nothing (the server moves the body)", function()
	local w = world(false)
	local npc = body(w)
	local pose = { x = 0, y = 0, z = 0, yaw = 0 }
	w.Slots.path(npc, { clock = SERVER, start = STAMP, duration = 1, from = pose, to = pose })
	w.Slots.seed(npc, "Mina")
	eq(npc.attrs[ATTR.Path], nil, "no path")
	eq(npc.attrs[ATTR.Seed], nil, "no seed")
end)

-- ---------------------------------------------------------------- the switch on
test("switch on: a slot publishes its packed record and plays nothing; stop removes it", function()
	local w = world(true)
	local npc = body(w)
	local rec = loop(7, 312.5)
	rec.clock, rec.name = MUSIC, "Shuffle"
	w.Slots.play(npc, SLOT.Act, rec)
	eq(npc.attrs[ATTR.Act], NpcAnimRecord.encode(rec), "published")
	eq(#w.log, 0, "nothing played")
	eq(npc.animator.loads, 0, "a looped record loads nothing")
	eq(w.Slots.isPlaying(npc, SLOT.Act), true, "looped: till stopped")
	w.Slots.stop(npc, SLOT.Act)
	eq(npc.attrs[ATTR.Act], nil, "removed")
	eq(w.Slots.isPlaying(npc, SLOT.Act), false, "stopped")
end)

test("switch on: a one-shot plays till its start plus Length over rate, by the book", function()
	local w = world(true)
	local npc = body(w)
	w.Slots.shot(npc, 9, { rate = 2 })
	eq(#w.log, 0, "nothing played")
	eq(npc.animator.loads, 1, "loaded for its Length")
	local text = npc.attrs[ATTR.Shot]
	eq((NpcAnimRecord.decode(text) :: any).seq, 0, "its seq published")
	near(w.Slots.endsAt(npc, SLOT.Shot) :: number, STAMP + LENGTH / 2, "ends")
	w.now = STAMP + 0.9
	eq(w.Slots.isPlaying(npc, SLOT.Shot), true, "playing")
	w.now = STAMP + 1
	eq(w.Slots.isPlaying(npc, SLOT.Shot), false, "over")
	w.Slots.shot(npc, 9)
	eq((NpcAnimRecord.decode(npc.attrs[ATTR.Shot]) :: any).seq, 1, "the same id again is a new record")
end)

test("switch on: a path and a seed publish; a record out of range warns and starts nothing", function()
	local w = world(true)
	local npc = body(w)
	local pose = { x = 1, y = 2, z = 3, yaw = 0 }
	local path = { clock = SERVER, start = STAMP, duration = 1, from = pose, to = pose }
	w.Slots.path(npc, path)
	eq(npc.attrs[ATTR.Path], NpcAnimRecord.encodePath(path), "path")
	w.Slots.clearPath(npc)
	eq(npc.attrs[ATTR.Path], nil, "cleared")
	w.Slots.seed(npc, "Mina")
	eq(npc.attrs[ATTR.Seed], "Mina", "seed")
	local bad = loop(7, STAMP)
	bad.rate = -1
	w.Slots.play(npc, SLOT.Over, bad)
	eq(npc.attrs[ATTR.Over], nil, "not published")
	eq(w.Slots.record(npc, SLOT.Over), nil, "not in the book")
	eq(#w.warnings, 1, "warned")
end)

test("switch on: listeners hear each play at once, with the record the book keeps", function()
	local w = world(true)
	local npc = body(w)
	local heard: any = nil
	w.Slots.onPlayed(npc, function(slot: string, rec: any)
		heard = { slot = slot, rec = rec }
	end)
	w.Slots.shot(npc, 9)
	eq(heard.slot, SLOT.Shot, "the slot")
	eq(heard.rec, w.Slots.record(npc, SLOT.Shot), "the book's record")
end)

-- ---------------------------------------------------------------- NpcBody's switch
test("NpcBody switch off: setAction plays and stops the track, setBase the base, as today", function()
	local w = world(false)
	local npc = body(w)
	local idle = newTrack(1, w.log)
	npc.baseTracks.Idle = idle
	local dance = newTrack(7, w.log)
	w.Body.setAction(npc, dance)
	eq(npc.acting, true, "acting")
	eq(table.concat(w.log, ","), "play 7", "the action plays, no base")
	w.Body.setAction(npc, nil)
	eq(table.concat(w.log, ","), "play 7,stop 7,play 1", "stopped; the idle plays")
	eq(npc.attrs[ATTR.Act], nil, "nothing published")
end)

test("NpcBody switch on: setAction keeps its state and publishes Act from the track; nil stops it", function()
	local w = world(true)
	local npc = body(w)
	npc.baseTracks.Idle = newTrack(1, w.log)
	local dance = newTrack(7, w.log)
	dance.Looped, dance.Priority = true, { Name = "Action" }
	w.Body.setAction(npc, dance)
	eq(npc.action, dance, "the action's track")
	eq(npc.acting, true, "acting")
	eq(npc.base, nil, "no base")
	local rec = NpcAnimRecord.decode(npc.attrs[ATTR.Act]) :: any
	eq(rec.id, 7, "the track's id")
	eq(rec.clock, SERVER, "the server clock")
	eq(rec.start, STAMP, "now")
	eq(rec.looped, true, "looped")
	eq(rec.priority, "Action", "priority")
	eq(rec.fade, 0.3, "cfg.Fade")
	w.Body.setAction(npc, nil)
	eq(npc.attrs[ATTR.Act], nil, "stopped")
	eq(npc.acting, false, "not acting")
	eq(npc.base, "Idle", "the base state picked")
	eq(#w.log, 0, "nothing played")
end)

test("NpcBody switch on: setAction with a record publishes it; the same track without one is nothing new", function()
	local w = world(true)
	local npc = body(w)
	local dance = newTrack(7, w.log)
	local rec = loop(7, 40)
	rec.clock, rec.name = MUSIC, "Shuffle"
	w.Body.setAction(npc, dance, rec)
	eq(npc.attrs[ATTR.Act], NpcAnimRecord.encode(rec), "the caller's record")
	w.now = STAMP + 5
	w.Body.setAction(npc, dance)
	eq(npc.attrs[ATTR.Act], NpcAnimRecord.encode(rec), "unchanged")
	rec = loop(7, 44)
	w.Body.setAction(npc, dance, rec)
	eq(npc.attrs[ATTR.Act], NpcAnimRecord.encode(rec), "republished")
end)

test("NpcBody switch on: setWalk publishes a loop other than the default, clears it for the default", function()
	local w = world(true)
	local npc = body(w)
	npc.walkTracks = {}
	eq(w.Body.setWalk(npc, 2), true, "published")
	local rec = NpcAnimRecord.decode(npc.attrs[ATTR.Walk]) :: any
	eq(rec.id, 2, "the loop")
	eq(rec.looped, true, "looped")
	eq(rec.priority, NpcAnimNames.Priority.Movement, "at Movement")
	eq(npc.walkId, 2, "kept")
	eq(w.Body.setWalk(npc, nil), true, "the default")
	eq(npc.attrs[ATTR.Walk], nil, "cleared")
	eq(w.Body.setWalk(npc, 0), false, "id 0: no animation")
	eq(#w.log, 0, "nothing played")
end)

test("NpcBody switch on: setBase keeps the base name and plays nothing", function()
	local w = world(true)
	local npc = body(w)
	npc.baseTracks.Walk = newTrack(1, w.log)
	w.Body.setBase(npc, "Walk")
	eq(npc.base, "Walk", "the state")
	eq(#w.log, 0, "nothing played")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
