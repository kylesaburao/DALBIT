--!strict
-- Offline tests of a show venue's dancing hooks (studio/club/VenueDance.luau): VenueDance.new over the real DanceCrowd,
-- DanceTempo, Kit.ClubLife and DanceBeats, with fake bodies, tracks and music. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/venuedance.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau in as `...`; KitShim (beside this test) loads Kit behind
-- those stubs. VenueDance.start's wiring is driven by studio/club/tests/venuestage.luau. The controller publishes each
-- move as a record; the fake setAction sets the move's track where a client places it as it is published
-- (NpcAnimPlace), so the tests read a move's rate and place off its track. It prints one line per test and ends with
-- the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local ClubCues = require("../client/ClubCues")
local DanceBeats = require("../client/DanceBeats")
local DanceCrowd = require("../DanceCrowd")
local DanceTempo = require("../client/DanceTempo")
local KeyedRandom = require("../client/Show/KeyedRandom")
local SoundNames = require("../../sound/client/SoundNames")
local Transport = require("../../sound/client/Transport")
local VenueDance = require("../VenueDance")
local NpcAnimNames = require("../../npc/NpcAnimNames")
local NpcAnimPlace = require("../../npc/NpcAnimPlace")

local CL = Kit.ClubLife
local ID = "testvenue"
local DROP_KIND: string = ClubCues.KIND.drop
local TRACK = "TestTrack" -- a key of the tests' own: on no list unless a test's hard list holds it
local BPM = 128 -- the tests' own tempo
local HARD_BPM = 150
local LAG = 0.25 -- the tests' own ClubDance.lag
local SERVER_NOW = 1763112345.5 -- the records' server clock: a server time's magnitude
local SHOT_ID = 4242 -- the records' animation id
local SHARE_SAMPLES = 3000 -- arrivals drawn for the clubbers' share
local SHARE_TOLERANCE = 0.03
local CLOSE = 1e-9
local HIGH_ROLL = 0.999 -- a draw over every chance: no sticks, no moment's share
local LOW_ROLL = 0 -- a draw under every chance
local NEVER = 1e9 -- seconds: past every test's clock

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end
local function near(a: number, b: number, what: string)
	if math.abs(a - b) > CLOSE then
		error(string.format("%s: expected %.6f, got %.6f", what, b, a), 2)
	end
end

DanceTempo.use({
	beats = DanceBeats,
	cues = { parse = ClubCues.parse },
	transport = Transport,
	music = SoundNames.Attr,
	fold = CL.TempoFold,
	hard = Kit.Sound.Party[CL.SoundZone],
	cycles = CL.HardCycle,
	maxRate = CL.MaxRate,
	bar = CL.BarBeats,
	steps = CL.SliderSteps,
	double = CL.DoubleStep,
	gain = CL.LockGain,
	clamp = CL.LockClamp,
	tolerance = CL.LockTolerance,
	bounce = { depth = CL.BounceDepth, attack = CL.BounceAttack, decay = CL.BounceDecay, skip = CL.BounceSkip },
	now = function(): number
		return 0
	end,
})

local function newTrack(name: string): any
	return {
		name = name,
		Looped = true,
		Speed = 1,
		TimePosition = 0,
		isPlaying = false,
		plays = 0,
		Play = function(self: any)
			self.isPlaying = true
			self.plays += 1
		end,
		Stop = function(self: any)
			self.isPlaying = false
		end,
		AdjustSpeed = function(self: any, speed: number)
			self.Speed = speed
		end,
	}
end

-- The fake bodies and throw hooks use the same Vector3 stand-in.
local function point(x: number, y: number, z: number): any
	return { X = x, Y = y, Z = z }
end

local function newNpc(name: string): any
	return {
		name = name,
		model = { Parent = "parent" },
		dances = {},
		walks = 0,
		align = { Enabled = false, CFrame = "unset" },
		spot = 1,
		area = { spots = { { X = 0, Z = 0 }, { X = 4, Z = 0 } }, key = tostring },
		humanoid = {
			AutoRotate = true,
			WalkSpeed = 0,
			MoveTo = function(self: any, to: any)
				self.movedTo = to
			end,
		},
		root = { CFrame = { Rotation = "as it stands" }, Position = point(0, 0, 0) },
	}
end

-- the records' names, clock and ids (DanceCrowd.Anim): every move's id SHOT_ID
local ANIM: DanceCrowd.Anim = {
	clock = NpcAnimNames.Clock,
	priority = NpcAnimNames.Priority.Action,
	shotPriority = NpcAnimNames.Priority.Action2,
	serverNow = function(): number
		return SERVER_NOW
	end,
	id = function(): number?
		return SHOT_ID
	end,
}

-- a venue's dancing on a real controller. h.roll is every rng draw's unit value; h.gap each MoveChange gap's seconds
local function harness(hard: { string }?): any
	local h: any = {
		now = 0,
		key = TRACK,
		bpm = BPM,
		seconds = 0,
		event = false,
		roll = HIGH_ROLL,
		gap = CL.MoveChange[1],
		stintFor = NEVER, -- each stint's seconds
		driftIn = NEVER, -- each drift gap's seconds
		cues = {},
		walkBacks = {}, -- the walks back under way, each a thread
		throws = {}, -- the crowd's throws
		free = nil, -- the spot a drift finds
		delays = {},
		sticks = 0,
		events = {},
		left = nil,
		playing = true,
		reads = 0,
		actions = {},
	}
	local rng: any = {
		NextNumber = function(_: any, lo: number?, _hi: number?): number
			if lo == CL.DanceTime[1] then
				return h.stintFor
			elseif lo == CL.DriftGap[1] then
				return h.driftIn
			end
			return if lo ~= nil then h.gap else h.roll
		end,
		NextInteger = function(_: any, lo: number): number
			return lo
		end,
	}
	local tempo: any = table.clone(DanceTempo)
	tempo.hyped = function(eventOn: boolean, key: string?): boolean
		return DanceTempo.hyped(eventOn, key, hard)
	end
	local crowd = DanceCrowd.new({
		C = CL,
		hard = if hard ~= nil then hard else {},
		tempo = tempo,
		rng = rng,
		clock = function(): number
			return h.now
		end,
		grid = function(): DanceCrowd.Grid?
			return h.grid
		end,
		music = function(): (string?, number?, number?)
			h.reads += 1
			return h.key, h.seconds, h.speed
		end,
		eventOn = function(): boolean
			return h.event
		end,
		setAction = function(npc: any, track: any, rec: DanceCrowd.Record?)
			if npc.action ~= track then
				if npc.action ~= nil then
					npc.action:Stop()
				end
				npc.action = track
				if track ~= nil then
					track:Play()
				end
			end
			if track ~= nil and rec ~= nil then
				local now = if rec.clock == NpcAnimNames.Clock.Music then h.seconds else SERVER_NOW
				track.Speed = rec.rate * (if rec.clock == ANIM.clock.Music and h.speed ~= nil then h.speed else 1)
				track.TimePosition = (now - NpcAnimPlace.begins(rec)) * rec.rate
				table.insert(
					h.actions,
					table.freeze({
						who = npc.name,
						track = track.name,
						record = table.freeze(table.clone(rec)),
						speed = track.Speed,
						position = track.TimePosition,
					})
				)
			end
		end,
		load = function(_: any, name: string): any
			return newTrack(name)
		end,
		flat = function(): (number, number)
			return 0, 0
		end,
		moving = function(): boolean
			return false
		end,
		facing = function(npc: any): any
			return npc.align.CFrame
		end,
		setFacing = function(npc: any, rotation: any)
			npc.align.CFrame = rotation
		end,
		toward = function(): any
			return "toward"
		end,
		sticks = function(): () -> ()
			h.sticks += 1
			return function()
				h.sticks -= 1
			end
		end,
		random = function(): any
			return rng
		end,
		drop = DROP_KIND,
		warn = function() end,
		published = function(): number?
			return h.bpm
		end,
		anim = ANIM,
	})
	h.crowd = crowd
	h.follower = {
		step = function(): { any }
			local events = h.events
			h.events = {}
			return events
		end,
	}
	h.dance = VenueDance.new({
		id = ID,
		C = CL,
		crowd = crowd,
		djs = crowd,
		rng = rng,
		clock = function(): number
			return h.now
		end,
		unit = KeyedRandom.unit,
		fromInt = KeyedRandom.fromInt,
		lag = function(): number
			return LAG
		end,
		loadDances = function(npc: any)
			for _, name in CL.Dances do
				npc.dances[name] = newTrack(name)
			end
		end,
		role = CL.Client.DjHype,
		dropKind = DROP_KIND,
		fire = function(cue: any)
			table.insert(h.cues, cue)
			crowd:cue(cue)
		end,
		delay = function(seconds: number, fn: () -> ())
			table.insert(h.delays, { seconds = seconds, fn = fn })
		end,
		player = function(): any
			return if h.playing then "player" else nil
		end,
		playing = function(): any
			return { key = h.key, pos = h.seconds, now = h.now, paused = false, nextStart = h.left }
		end,
		source = {
			track = function(): any
				return "track"
			end,
		} :: never,
		beat = {
			follow = function(): any
				return h.follower
			end,
			isPeak = function(e: any): boolean
				return e.kind == "peak"
			end,
			isMajor = function(e: any): boolean
				return e.major == true
			end,
		} :: never,
		seekJump = CL.Client.SeekJump,
		eventOn = function(): boolean
			return h.event
		end,
		hold = function(npc: any, anchored: boolean)
			npc.anchored = anchored
		end,
		setAction = function(npc: any)
			npc.action = nil
		end,
		animate = function() end,
		freeSpot = function(): number?
			return h.free
		end,
		release = function(key: string)
			h.released = key
		end,
		facing = function(): any
			return { Rotation = "faces the stage" }
		end,
		walkBack = function(npc: any): (boolean, string?)
			table.insert(h.walkBacks, coroutine.running())
			coroutine.yield()
			npc.humanoid.AutoRotate, npc.align.Enabled = false, true -- the walk puts them back as they were
			if h.walkBackFails == true then
				error("no path")
			end
			return true, nil
		end,
		spawn = function(fn: () -> ())
			assert(coroutine.resume(coroutine.create(fn)))
		end,
		warn = function(reason: string)
			h.warned = reason
		end,
		faces = point(0, 0, 0),
		throwFrom = function(model: any): boolean
			table.insert(h.throws, model)
			return true
		end,
		aim = point,
		anim = ANIM,
		shot = function(npc: any, rec: any)
			table.insert(h.shots, { npc = npc, rec = rec })
		end,
		stopShot = function(npc: any)
			table.insert(h.stopped, npc)
		end,
	})
	h.shots, h.stopped = {}, {}
	return h
end

-- a dancer through a whole arrival
local function arrive(h: any, name: string): any
	local npc = newNpc(name)
	h.dance.named(npc, #h.crowd.npcs + 1)
	h.dance.entered(npc)
	h.dance.arrived(npc)
	return npc
end

local function enlisted(h: any, name: string, move: string): any
	local npc = newNpc(name)
	h.dance.enlist(npc)
	npc.dances[move] = newTrack(move)
	h.dance.perform(npc, move)
	return npc
end

test("named: a look worn twice gives two names, and the arrival's key decides a clubber at ClubberShare", function()
	local h = harness()
	local a, b = newNpc("Look"), newNpc("Look")
	h.dance.named(a, 1)
	h.dance.named(b, 2)
	check(a.name ~= b.name, "the names differ: " .. tostring(a.name))
	local again = newNpc("Look")
	h.dance.named(again, 1)
	eq(again.clubber, a.clubber, "the same arrival, the same draw")
	local clubbers = 0
	for i = 1, SHARE_SAMPLES do
		local npc = newNpc("Look")
		h.dance.named(npc, i)
		if npc.clubber then
			clubbers += 1
		end
	end
	check(math.abs(clubbers / SHARE_SAMPLES - CL.ClubberShare) < SHARE_TOLERANCE, "the share: " .. clubbers)
end)

test("arrived: on the controller's list, in a stint, playing a move at the tempo, its facing held", function()
	local h = harness()
	local npc = arrive(h, "A")
	eq(h.crowd.npcs[1], npc, "on the list")
	eq(npc.club.stint, true, "in a stint")
	check(npc.action ~= nil, "playing")
	eq(npc.action.isPlaying, true, "the track plays")
	check(table.find(CL.Dances, npc.club.name) ~= nil, "a move of Dances: " .. tostring(npc.club.name))
	near(npc.action.Speed, DanceTempo.rate(npc.club.name, BPM, false), "its rate")
	eq(npc.align.Enabled, true, "the facing held")
	eq(npc.align.CFrame, "faces the stage", "the facing the stage's")
	eq(npc.humanoid.AutoRotate, false, "no turning of its own")
end)

test("the sticks are drawn at the stint's chance", function()
	local h = harness()
	h.roll = LOW_ROLL
	arrive(h, "A")
	eq(h.sticks, 1, "drawn")
	h.roll = HIGH_ROLL
	arrive(h, "B")
	eq(h.sticks, 1, "not drawn")
end)

test("step: a move changes at its MoveChange gap, not before", function()
	local h = harness()
	arrive(h, "A")
	-- a play counted, as a redraw may land on the same move
	local plays = 0
	local crowd = h.crowd
	local realPlay = crowd.play
	crowd.play = function(self: any, who: any)
		plays += 1
		realPlay(self, who)
	end
	h.dance.step(h.gap - 1)
	eq(plays, 0, "not yet")
	h.dance.step(h.gap)
	eq(plays, 1, "at its gap")
	h.dance.step(h.gap)
	eq(plays, 1, "a fresh gap")
	h.dance.step(2 * h.gap)
	eq(plays, 2, "the next gap")
	crowd.play = nil
end)

test("step: a dancer a moment holds takes no new move, and its gap starts again", function()
	local h = harness()
	local npc = arrive(h, "A")
	npc.club.busy = DanceCrowd.BUSY.Moment
	npc.club.busyTrack = npc.action
	local name = npc.club.name
	h.dance.step(h.gap)
	eq(npc.club.name, name, "held")
	eq(npc.club.busy, DanceCrowd.BUSY.Moment, "still held")
	npc.club.busy, npc.club.busyTrack = nil, nil
	local plays = 0
	local crowd = h.crowd
	local realPlay = crowd.play
	crowd.play = function(self: any, who: any)
		plays += 1
		realPlay(self, who)
	end
	h.dance.step(h.gap + 1)
	eq(plays, 0, "a fresh gap from the held step")
	h.dance.step(2 * h.gap)
	eq(plays, 1, "free again")
	crowd.play = nil
end)

test("step: a drift due takes the spot the rule finds and walks to it; a moment holds it", function()
	local h = harness()
	h.driftIn = 5
	h.free = 2
	local npc = arrive(h, "A")
	npc.club.busy = DanceCrowd.BUSY.Moment
	npc.club.busyTrack = npc.action
	h.dance.step(5)
	eq(npc.spot, 1, "held: no drift")
	npc.club.busy, npc.club.busyTrack = nil, nil
	h.now = 5
	h.dance.step(11)
	eq(npc.spot, 2, "the drift's spot")
	eq(h.released, "1", "the old one given up")
	eq(npc.humanoid.movedTo, npc.area.spots[2], "walks to it")
end)

test("step: pushed past WalkBackReach it walks back off the tick, unticked till it ends, npc.walking set", function()
	local h = harness()
	local npc = arrive(h, "A")
	npc.root.Position = { X = CL.WalkBackReach + 1, Z = 0 }
	h.dance.step(1)
	eq(#h.walkBacks, 1, "walking back, and the tick went on")
	eq(npc.walking, true, "npc.walking keeps a walk or a removal off it")
	h.dance.step(2)
	eq(#h.walkBacks, 1, "unticked")
	npc.root.Position = point(0, 0, 0)
	coroutine.resume(h.walkBacks[1])
	eq(npc.walking, false, "ended")
	check(npc.action ~= nil, "dancing again")
	h.dance.step(3)
	eq(#h.walkBacks, 1, "no second walk")
end)

test("left during a walk back: the stint is finished only as the walk ends, its posture let go", function()
	local h = harness()
	h.roll = LOW_ROLL
	local npc = arrive(h, "A")
	npc.root.Position = { X = CL.WalkBackReach + 1, Z = 0 }
	h.dance.step(1)
	h.dance.left(npc)
	eq(npc.walking, true, "still walking")
	coroutine.resume(h.walkBacks[1])
	eq(npc.walking, false, "ended")
	eq(npc.align.Enabled, false, "the facing let go")
	eq(npc.humanoid.AutoRotate, true, "it turns as it walks")
	eq(npc.action, nil, "no move")
	eq(h.sticks, 0, "sticks gone")
end)

test("a walk back that errors is warned, and the dancer is ticked again", function()
	local h = harness()
	h.walkBackFails = true
	local npc = arrive(h, "A")
	npc.root.Position = { X = CL.WalkBackReach + 1, Z = 0 }
	h.dance.step(1)
	coroutine.resume(h.walkBacks[1])
	check(h.warned ~= nil, "warned")
	eq(npc.walking, false, "not stuck walking")
end)

test("step: a stint run out starts the next at once, its sticks drawn again, the dancer on its spot", function()
	local h = harness()
	h.stintFor = 50
	h.roll = LOW_ROLL
	local npc = arrive(h, "A")
	eq(h.sticks, 1, "sticks")
	h.roll = HIGH_ROLL
	h.now = 50
	h.dance.step(50)
	eq(h.sticks, 0, "drawn again, none this time")
	eq(npc.club.stint, true, "in a new stint")
	eq(npc.align.Enabled, true, "still faced")
	eq(npc.spot, 1, "on its spot")
	check(npc.action ~= nil, "dancing")
end)

test("the event holds a stint past its stop", function()
	local h = harness()
	h.stintFor = 50
	h.roll = LOW_ROLL
	arrive(h, "A")
	h.event = true
	h.now = 60
	h.dance.step(60)
	eq(h.sticks, 1, "the same stint's sticks")
end)

test("a model gone leaves the stint list; a peak's throw is its dancers' with sticks, only on a peak", function()
	local h = harness()
	local function withStick(npc: any)
		npc.model.FindFirstChild = function(): any
			return "stick"
		end
	end
	local a, b = arrive(h, "A"), arrive(h, "B")
	withStick(a)
	withStick(b)
	local c = arrive(h, "C")
	c.model.FindFirstChild = function(): any
		return nil
	end
	h.dance.throwOnDrop({ peak = false })
	eq(#h.throws, 0, "no peak")
	h.dance.throwOnDrop({ peak = true })
	eq(#h.throws, 2, "the two holders (a draw over them, capped)")
	b.model.Parent = nil
	h.dance.step(1)
	table.clear(h.throws)
	h.dance.throwOnDrop({ peak = true })
	eq(#h.throws, 1, "a body gone throws nothing")
	eq(h.throws[1], a.model, "the one left")
end)

test("left: off the move changes, its sticks gone, its facing let go; said twice it is the same", function()
	local h = harness()
	h.roll = LOW_ROLL
	local npc = arrive(h, "A")
	eq(h.sticks, 1, "sticks")
	h.dance.left(npc)
	h.dance.left(npc)
	eq(h.sticks, 0, "gone once")
	eq(npc.club.stint, nil, "the stint over")
	eq(npc.align.Enabled, false, "the facing let go")
	eq(npc.humanoid.AutoRotate, true, "it turns as it walks")
	local action = npc.action
	h.dance.step(1000)
	eq(npc.action, action, "no move change")
end)

test("a retired dancer leaves the controller's list at its next tick", function()
	local h = harness()
	local a, b = arrive(h, "A"), arrive(h, "B")
	h.dance.left(a)
	a.model.Parent = nil
	h.crowd:tick()
	eq(#h.crowd.npcs, 1, "one left")
	eq(h.crowd.npcs[1], b, "the other")
end)

test("a peak fires the drop signal's shape, which the controller reads: a major peak moves the crowd", function()
	local h = harness()
	h.roll = LOW_ROLL
	local npc = arrive(h, "A")
	h.dance.music(function(callback: any): () -> ()
		h.tickFn = callback
		return function() end
	end)
	table.insert(h.events, { kind = "peak", time = 12.5, major = true })
	h.tickFn(0)
	eq(#h.cues, 1, "one cue")
	local cue = h.cues[1]
	eq(cue.track, TRACK, "its track")
	eq(cue.kind, DROP_KIND, "the drop kind")
	eq(cue.time, 12.5, "its time")
	eq(cue.peak, true, "the major flag")
	eq(npc.club.busy, DanceCrowd.BUSY.Moment, "a moment holds the dancer")
	table.insert(h.events, { kind = "peak", time = 20, major = false })
	h.tickFn(0)
	eq(h.cues[2].peak, false, "a minor peak's flag")
end)

test("a peak calls the DJs' listeners and the drop signal; no other event does either", function()
	local h = harness()
	h.dance.music(function(callback: any): () -> ()
		h.tickFn = callback
		return function() end
	end)
	local drops = 0
	table.insert(h.dance.onDrop, function()
		drops += 1
	end)
	table.insert(h.events, { kind = "section", time = 1 })
	h.tickFn(0)
	eq(drops, 0, "no listener on a section")
	eq(#h.cues, 0, "no signal on a section")
	table.insert(h.events, { kind = "peak", time = 2 })
	h.tickFn(0)
	eq(drops, 1, "a listener on a peak")
	eq(#h.cues, 1, "the signal on a peak")
end)

test("the music tick: a track change once, the clock each tick, nothing with no player", function()
	local h = harness()
	h.dance.music(function(callback: any): () -> ()
		h.tickFn = callback
		return function() end
	end)
	local tracks, clocks = {}, {}
	table.insert(h.dance.onTrack, function(key: string)
		table.insert(tracks, key)
	end)
	table.insert(h.dance.onClock, function(left: number?)
		table.insert(clocks, if left ~= nil then left else "none")
	end)
	h.left = 7
	h.tickFn(0)
	h.tickFn(0)
	eq(#tracks, 1, "one change")
	eq(tracks[1], TRACK, "its key")
	eq(#clocks, 2, "each tick")
	eq(clocks[1], 7, "the seconds left")
	h.playing = false
	h.tickFn(0)
	eq(#clocks, 2, "no player, no tick's work")
end)

test("a DJ enlisted: its draw stays the stage's; the controller only times it", function()
	local h = harness()
	h.roll = LOW_ROLL -- every chance taken
	local move = CL.DjLoops[1]
	local dj = enlisted(h, "Dj", move)
	eq(dj.role, CL.Client.DjHype, "a role")
	eq(h.sticks, 0, "no sticks")
	eq(dj.club.on, move, "the act the stage drew")
	near(dj.action.Speed, DanceTempo.rate(move, BPM, false), "at the track's rate")
	h.dance.step(1000)
	eq(dj.club.on, move, "no move change")
	h.dance.music(function(callback: any): () -> ()
		h.tickFn = callback
		return function() end
	end)
	table.insert(h.events, { kind = "peak", time = 1, major = true })
	h.tickFn(0)
	eq(dj.club.busy, nil, "a moment passes a DJ by")
	eq(dj.club.on, move, "still its act")
end)

-- Compare the published song-clock record with the move heard at this instant.
local function checkAction(h: any, index: number, npc: any, hyped: boolean)
	local action = h.actions[index]
	local rec = action.record
	local move = if npc.club.name ~= nil then npc.club.name else npc.club.on
	local speed = if h.speed ~= nil then h.speed else 1
	local bpm = if h.key == nil then nil else (if h.grid ~= nil then h.grid.bpm else h.bpm) * speed
	local rate = DanceTempo.rate(move, bpm, hyped)
	local lag = npc.club.lag
	local position = 0
	if bpm ~= nil then
		local songTime = h.seconds - (if lag ~= nil then lag else 0) * speed
		local beats = if h.grid ~= nil
			then h.grid.at(songTime)
			else (songTime - DanceTempo.downbeat(CL.Cues[h.key])) * h.bpm / 60
		position = assert(DanceTempo.positionAt(move, bpm, beats, hyped))
	end
	eq(action.who, npc.name, "dancer in publication order")
	eq(action.track, move, "playing track")
	eq(rec.name, move, "move")
	eq(rec.track, h.key, "song")
	eq(rec.clock, if h.key == nil then ANIM.clock.Server else ANIM.clock.Music, "clock")
	eq(rec.lag, if lag ~= nil then lag * speed else nil, "lag in song seconds")
	near(rec.rate, rate / speed, "rate per song second")
	near(action.speed, rate, "heard rate")
	near(action.position, position, "phase")
	eq(npc.club.pubKey, h.key, "published key")
	near(npc.club.pubRate, rate, "published rate")
	near(npc.club.beginsIn, -position / rate, "real seconds to start")
end

local function lock(h: any, expected: { any }, hyped: boolean)
	h.reads = 0
	table.clear(h.actions)
	h.crowd:lock()
	eq(h.reads, 1, "music reads")
	eq(#h.actions, #expected, "actions")
	for i, npc in expected do
		checkAction(h, i, npc, hyped)
	end
end

local DECK = "TestDeck"
test("lock: one sample for steady, full tempo and key changes, and a partial retime", function()
	local h = harness()
	local dancers = {}
	for i = 1, Kit.ShowVenues.hanmadang.Crowd.Counts.Full do
		table.insert(dancers, arrive(h, tostring(i)))
	end
	h.seconds = 11.375
	lock(h, {}, false)
	h.bpm = HARD_BPM
	lock(h, dancers, false)
	h.key = DECK
	lock(h, dancers, false)
	dancers[1].action = nil
	dancers[2].model.Parent = nil
	h.bpm = BPM
	lock(h, { table.unpack(dancers, 3) }, false)
	lock(h, {}, false)
end)

test("lock: deck speed, shared grid, cue fallback, lag, hype and independent venues", function()
	local h, other = harness(), harness()
	local a, b = arrive(h, "A"), arrive(h, "B")
	local dj = enlisted(other, "DJ", CL.DjLoops[1])
	a.club.name = CL.Moves.Hard[1]
	h.crowd:perform(a, a.club.name)
	a.club.lag, b.club.lag = LAG, LAG / 2
	h.key, h.speed, h.seconds, h.event = DECK, 1.25, 17.375, true
	h.grid = {
		bpm = HARD_BPM,
		at = function(t: number): number
			return t * HARD_BPM / 60 + 0.75
		end,
	}
	lock(h, { a, b }, true)
	other.bpm, other.seconds = HARD_BPM, 3.125
	lock(other, { dj }, false)
	h.grid, h.speed, h.seconds = nil, 0.875, 19.125
	lock(h, { a, b }, true)
	lock(other, {}, false)
	h.key, h.speed, h.seconds, h.event = nil, nil, nil, false
	lock(h, { a, b }, false)
end)

test("standalone actions read after the track and id guards and at the time of a delayed action or release", function()
	local h = harness()
	local npc = arrive(h, "A")
	local move = npc.club.on
	h.reads = 0
	h.crowd:perform(npc, "Absent")
	h.crowd.env.anim = table.clone(ANIM)
	h.crowd.env.anim.id = function()
		return nil
	end
	h.crowd:perform(npc, move)
	eq(h.reads, 0, "no reading for a missing track or id")
	h.crowd.env.anim = ANIM
	local function delayed()
		h.crowd:hold(npc, DanceCrowd.BUSY.Moment, move, NEVER, nil, LAG)
	end
	table.clear(h.actions)
	h.key, h.seconds, h.speed = DECK, 12.75, 1.25
	delayed()
	checkAction(h, 1, npc, false)
	h.key, h.seconds, h.speed = TRACK, 1.75, nil
	h.crowd:release(npc, true)
	checkAction(h, 2, npc, false)
end)

test("the lock retimes an enlisted DJ's act to a new tempo and leaves it alone on a walk", function()
	local h = harness()
	local move = CL.DjLoops[1]
	local dj = enlisted(h, "Dj", move)
	h.bpm = HARD_BPM
	h.crowd:lock()
	near(dj.action.Speed, DanceTempo.rate(move, HARD_BPM, false), "the new rate")
	local track = dj.action
	dj.action = nil -- a walk clears the act
	h.bpm = BPM
	h.crowd:lock()
	near(track.Speed, DanceTempo.rate(move, HARD_BPM, false), "no change while it walks")
end)

test("hype is the venue's: a track on its own hard list locks at the hard rate", function()
	local h = harness({ TRACK })
	local move = CL.DjLoops[1]
	local dj = enlisted(h, "Dj", move)
	near(dj.action.Speed, DanceTempo.rate(move, BPM, true), "the hyped rate")
	near(h.crowd:rate(move), DanceTempo.rate(move, BPM, true), "crowd:rate agrees")
	local hype = DanceTempo.hyped(false, TRACK)
	eq(hype, false, "ECLIPSE's own hard set does not hold it")
end)

test("a DJ's drop move is a Shot record on the song at once, onPlay stamped, a walk stops it", function()
	local h = harness()
	local dj = enlisted(h, "Dj", CL.DjLoops[1])
	local move = CL.B2B.DropMove
	local shot = newTrack(move)
	shot.Looped = false
	local stamps: { number } = {}
	h.dance.music(function(callback: any): () -> ()
		h.tickFn = callback
		return function() end
	end)
	table.insert(h.dance.onDrop, function()
		h.dance.dropMove(dj, shot, move, function(at: number?)
			table.insert(stamps, at :: number)
		end)
	end)
	-- to come: published now, on the song from the drop's time plus the lag
	h.seconds = 20
	table.insert(h.events, { kind = "peak", time = 20 })
	h.tickFn(0)
	eq(#h.shots, 1, "published at once")
	local rec = h.shots[1].rec
	eq(rec.clock, NpcAnimNames.Clock.Music, "clock")
	eq(rec.looped, false, "a one-shot")
	eq(rec.id, SHOT_ID, "id")
	eq(rec.priority, NpcAnimNames.Priority.Action2, "priority")
	eq(NpcAnimPlace.begins(rec), 20 + LAG, "starts at the drop plus the lag")
	eq(shot.plays, 0, "the server played the move")
	eq(#stamps, 0, "onPlay before the move starts")
	h.delays[1].fn()
	eq(stamps[1], SERVER_NOW + LAG, "onPlay stamped with the server time it starts")
	-- a walk before it starts stops it
	table.insert(h.events, { kind = "peak", time = 20 })
	h.tickFn(0)
	dj.walks += 1
	h.delays[2].fn()
	eq(#stamps, 1, "the walk cancels its line")
	eq(h.stopped[1], dj, "the walk stops the move")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
