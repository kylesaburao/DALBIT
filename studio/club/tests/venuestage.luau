--!strict
-- Offline tests of the stadium's crowd and DJs in VenueStage (studio/club/VenueStage.luau): the real VenueStage, VenueDance,
-- ClubDance, ClubLifeSpeech, DanceCrowd, DanceTempo, NpcBody, VenueCrowd, VenueDjs, VenueRun, VenueGeometry, ClubLifeVenue and
-- VenueHold (with DalbitMix's MixVenues.Stage, as VenueHoldWire wires it) over the real
-- Kit.ShowVenues.hanmadang, SeoulPlan and DJ looks, every Roblox call a fake. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/venuestage.luau kit studio/npc/tests/kit.luau studio/club/VenueStage.luau studio/npc/NpcBody.luau studio/club/ClubDance.luau studio/club/VenueDance.luau studio/club/ClubLifeSpeech.luau studio/club/ClubLifeSpots.luau studio/club/VenueStageParts.luau studio/club/VenueStageDjActs.luau studio/club/VenueStageSwaps.luau studio/club/VenueStageMix.luau studio/club/VenueStageDjs.luau studio/club/VenueStageCrowd.luau studio/club/VenueStageSetup.luau
-- The Luau command line can't give a required module globals (studio/npc/tests/kit.luau), so VenueStage, its parts (STAGE_PARTS,
-- in the command's order), NpcBody, ClubDance, VenueDance, ClubLifeSpeech and ClubLifeSpots come in as text and load here behind a fake environment; `task` is a scheduler the tests pump, the walks are
-- NpcWalk's fake (they end when a test lets them, or when their keep answers false), and the music is the tests' own: a
-- track number, a place and a queue of beat events read on each tick of VenueSignals' fake clock. The crowd is off but in
-- the tests that say so (o.crowd). Left for Play: the real AlignOrientation, a pair's turn, the sticks in the hands, the
-- animation tracks' playback, the real ClubBeat and published cue maps, a player's body pushing a dancer, its navmesh walk
-- back, and the thrown stick's flight.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc, stageSrc, bodySrc, danceSrc, venueDanceSrc, speechSrc, spotsSrc = ...
local partSrcs = { select(9, ...) }
-- VenueStage's parts, each required by the ones after it
local STAGE_PARTS = table.freeze({
	"VenueStageParts",
	"VenueStageDjActs",
	"VenueStageSwaps",
	"VenueStageMix",
	"VenueStageDjs",
	"VenueStageCrowd",
	"VenueStageSetup",
})
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local Claims = require("../../npc/Claims")
local ClubCrowdThrow = require("../ClubCrowdThrow")
local ClubLifeGeo = require("../ClubLifeGeo")
local ClubLifeNames = require("../ClubLifeNames")
local ClubLifeRules = require("../ClubLifeRules")
local ClubCues = require("../client/ClubCues")
local CueClock = require("../CueClock")
local DjMix = require("../DjMix")
local DjOnAirChange = require("../DjOnAirChange")
local ClubLifeVenue = require("../ClubLifeVenue")
local ClubNames = require("../client/ClubNames")
local ClubSpots = require("../../npc/ClubSpots")
local BuildNames = require("../../build/BuildNames")
local ClubWarn = require("../client/ClubWarn")
local DanceBeats = require("../client/DanceBeats")
local DanceCrowd = require("../DanceCrowd")
local DanceStint = require("../DanceStint")
local DanceRecord = require("../DanceRecord")
local DanceTempo = require("../client/DanceTempo")
local DjRoster = require("../DjRoster")
local DjSwapRoute = require("../DjSwapRoute")
local DjSwaps = require("../DjSwaps")
local KeyedRandom = require("../client/Show/KeyedRandom")
local MixShowStands = require("../../services/ReplicatedStorage/DalbitMix/MixShowStands")
local MixVenues = require("../../services/ReplicatedStorage/DalbitMix/MixVenues")
local NpcDrive = require("../../npc/NpcDrive")
local NpcGait = require("../../npc/NpcGait")
local NpcAnimNames = require("../../npc/NpcAnimNames")
local NpcAnimRecord = require("../../npc/NpcAnimRecord")
local NpcAnimSlots = require("../../npc/NpcAnimSlots")
local RaveLookData = require("../RaveLookData")
local SeoulNames = require("../../context/SeoulNames")
local SeoulPlan = require("../../context/SeoulPlan")
local SoundNames = require("../../sound/client/SoundNames")
local StaffLines = require("../../npc/StaffLines")
local Transport = require("../../sound/client/Transport")
local VenueBuilds = require("../VenueBuilds")
local VenueCrowd = require("../VenueCrowd")
local VenueDjs = require("../VenueDjs")
local VenueFloor = require("../VenueFloor")
local VenueGeometry = require("../VenueGeometry")
local VenueHold = require("../VenueHold")
local VenueNames = require("../client/VenueNames")
local VenueRun = require("../VenueRun")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local CL = Kit.ClubLife
local SEOUL_ROWS: any = SeoulNames.Rows
local VENUE = Kit.ShowVenues.hanmadang
local HEADLINER: string = VENUE.Djs.Cast.Headliner
-- the hype DJs on stage: the cast's first OnStage less the headliner
local HYPE: { string } = table.move(VENUE.Djs.Cast.Hype, 1, VENUE.Djs.OnStage - 1, 1, {})
local DROP_MOVE: string = VENUE.Djs.DropMove
-- the venue's DJ sets in the plan, the main set first
local VENUE_SETS: { { Set: number } } = SeoulPlan.Production.Spots.Sets
local PEAK_KIND = "peak" -- the fake beat's peak
local DROP = table.freeze({ kind = PEAK_KIND, time = -100 }) -- a peak long past, its move at once
local PUMPS = 4 -- scheduler rounds that let every waiting thread go on as far as it can
local NO_MOVE = "NoSuchMove" -- a move name Kit does not have
local LIST = 1 -- the venue's list the tracks are read from
local LAND_ROUNDS = 100 -- pumps a walk is given to finish
local LAND_FRAME = 1 -- seconds each of those rounds moves the swap walks and delays on
local BPM = 128 -- the tests' published tempo
local CLOSE = 1e-9

-- ---------------------------------------------------------------- Roblox fakes
local V3: any = {}
function V3.new(x: number?, y: number?, z: number?): any
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__index = function(v: any, k: string): any
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	end
	if k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return V3.new(v.X / m, v.Y / m, v.Z / m)
	end
	return rawget(V3, k)
end
V3.__add = function(a: any, b: any): any
	return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a: any, b: any): any
	return V3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end

-- the distance between two world points across the floor (the height left out), as NpcWalk measures arrival
local function flatApart(a: any, b: any): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local FRAME: any = {}
FRAME.__index = FRAME
FRAME.__add = function(cf: any, v: any): any
	return setmetatable({ Position = cf.Position + v }, FRAME)
end
FRAME.__mul = function(cf: any): any
	return cf
end
FRAME.Rotation = "a facing" -- every frame's, here
local function frameAt(p: any): any
	return setmetatable({ Position = p }, FRAME)
end

local function typeOf(v: any): string
	return if getmetatable(v) == V3 then "Vector3" else type(v)
end

-- an enum whose items compare equal however they are reached
local function enumProxy(path: string): any
	return setmetatable({ Name = path }, {
		__index = function(t: any, k: any): any
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end

local function newInstance(): any
	local inst: any = { Parent = nil }
	function inst.Destroy(self: any)
		self.Parent = nil
		self.destroyed = true
	end
	return inst
end

local function newTrack(id: string): any
	return {
		id = id,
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

local function newAnimator(): any
	return {
		tracks = {},
		LoadAnimation = function(self: any, animation: any): any
			local track = newTrack(animation.AnimationId)
			table.insert(self.tracks, track)
			return track
		end,
	}
end

-- the slots each client plays on a body's Animator (the Walk slot and the gait are its runner's own; Path and Seed
-- are no tracks), by their attribute
local PLAYED: { [string]: string } = {}
for _, slot in { NpcAnimNames.Slot.Act, NpcAnimNames.Slot.Over, NpcAnimNames.Slot.Shot, NpcAnimNames.Slot.Pose } do
	PLAYED[NpcAnimNames.SlotAttr[slot]] = slot
end
local ASSET = "rbxassetid://" -- an AnimationId's form

-- a client as far as the tests read it: a published record of a played slot plays the body's track for its id (the
-- first loaded, else one loaded now) at the record's rate, the slot's last track stopped (the same looped track again
-- plays on at the new rate; a one-shot's new record, its seq changed, starts it again); a removed record stops it. An
-- attribute set to the text it holds changes nothing, as in the engine
local function clientPlay(animator: any, playing: { [string]: any }, attr: string, value: any)
	local slot = PLAYED[attr]
	if slot == nil then
		return
	end
	if playing[attr] == value then
		return
	end
	playing[attr] = value
	local old = playing[slot]
	if value == nil then
		if old ~= nil then
			old:Stop()
		end
		playing[slot] = nil
		return
	end
	local rec = assert(NpcAnimRecord.decode(value), "a record")
	local id = ASSET .. rec.id
	local track: any = nil
	for _, t in animator.tracks do
		if t.id == id then
			track = t
			break
		end
	end
	if track == nil then
		track = animator:LoadAnimation({ AnimationId = id })
	end
	if old ~= nil and old ~= track then
		old:Stop()
	end
	if not rec.looped or old ~= track or not track.isPlaying then
		track:Play()
	end
	track.Speed = rec.rate
	playing[slot] = track
end

-- a look's character, as ClubLooks.build gives it
local function buildBody(): any
	local animator = newAnimator()
	local humanoid: any = { HipHeight = 2, Sit = false, WalkSpeed = 0 }
	function humanoid.MoveTo(self: any, to: any)
		self.movedTo = to
	end
	function humanoid.FindFirstChildOfClass(): any
		return animator
	end
	function humanoid.SetStateEnabled() end
	local root: any = {
		CFrame = { Rotation = "rotation" },
		Position = V3.new(),
		Size = V3.new(2, 2, 1),
		Anchored = false,
		AssemblyLinearVelocity = V3.new(),
	}
	function root.SetNetworkOwner() end
	local model = newInstance()
	local attributes: { [string]: any } = {}
	function model.GetAttribute(_: any, name: string): any
		return attributes[name]
	end
	local playing: { [string]: any } = {}
	function model.SetAttribute(_: any, name: string, value: any)
		attributes[name] = value
		clientPlay(animator, playing, name, value)
	end
	function model.ScaleTo() end
	model.tags = {}
	function model.AddTag(self: any, tag: string)
		self.tags[tag] = true
	end
	model.Destroying = {
		Connect = function(): any
			return { Disconnect = function() end }
		end,
	}
	function model.FindFirstChildOfClass(): any
		return humanoid
	end
	function model.FindFirstChild(): any
		return root
	end
	function model.GetDescendants(): { any }
		return {}
	end
	function model.GetChildren(): { any }
		return {}
	end
	function model.PivotTo(_: any, cf: any)
		root.Position = cf.Position
	end
	return model
end

-- ---------------------------------------------------------------- the harness
-- one venue started on fakes. opts: dropMove (the entry's, in place of Kit's), noDjLoops (Kit.ClubLife.Anim without the
-- DJ loops' ids)
local function start(opts: any?): any
	local o: any = if opts ~= nil then opts else {}
	local h: any = {
		bodies = {}, -- look name -> npc
		warnings = {},
		tickers = {},
		events = {},
		track = 1,
		walkers = 0, -- the headliner's walks under way
		allWalkers = 0, -- every DJ's
		goals = {}, -- each walk's goal, by the walking npc
		halted = 0,
		arrive = false,
		failing = false, -- walks fail instead of arriving
		waiting = {},
		doorAttrs = {},
		doorSets = 0,
		delays = {}, -- task.delay's: run by h.frame at their time
		now = 0,
		heartbeat = nil,
		Enum = enumProxy("Enum"),
		pos = 0, -- the track's place
		length = 0, -- the zone player's TimeLength
		mixSeconds = 0, -- ClubLifeMusic.swapAt's seconds into the track
		configAttrs = {}, -- what the stage writes on the venue's Configuration
		configs = {}, -- ReplicatedStorage's Configurations by name
		stateAttrs = {}, -- the event folder's attributes
		cues = {}, -- the drop signal's fires
		spawned = {}, -- every body, in order
		level = nil, -- the crowd level (nil: Low)
		trackAsks = 0, -- the beat source's lookups
		said = {}, -- the staff speech's lines: { model, action }
		throws = {}, -- ClubThrow.throwFrom's: { model, aim }
		walkBacks = {}, -- NpcWalk.walkBack's: { npc, goal }
		players = {}, -- NpcWalk.playerRoots'
	}

	local function resume(co: thread, ...: any)
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			error(err, 0)
		end
	end
	local taskFake = {
		spawn = function(fn: any, ...: any)
			resume(coroutine.create(fn), ...)
		end,
		wait = function()
			table.insert(h.waiting, coroutine.running())
			coroutine.yield()
		end,
		delay = function(seconds: number, fn: any)
			table.insert(h.delays, { at = h.now + seconds, fn = fn })
		end,
	}
	function h.pump()
		for _ = 1, PUMPS do
			local now = h.waiting
			h.waiting = {}
			for _, co in now do
				resume(co)
			end
		end
	end
	-- lets the walks under way finish: each leg of a walk's path takes a round
	function h.land()
		h.arrive = true
		for _ = 1, LAND_ROUNDS do
			if h.walkers == 0 then
				break
			end
			h.pump()
		end
		eq(h.walkers, 0, "the walk ended")
		h.arrive = false
	end
	-- lets every walk under way, and the legs after it, finish
	function h.landAll()
		h.arrive = true
		for _ = 1, LAND_ROUNDS do
			h.pump()
			h.frame(LAND_FRAME)
		end
		h.arrive = false
	end
	-- one frame of dt seconds: the delays due, then the Heartbeat
	function h.frame(dt: number)
		h.now += dt
		local due: { any } = {}
		for i = #h.delays, 1, -1 do
			if h.delays[i].at <= h.now then
				table.insert(due, table.remove(h.delays, i))
			end
		end
		table.sort(due, function(a: any, b: any): boolean
			return a.at < b.at
		end)
		for _, d in due do
			d.fn()
		end
		if h.heartbeat ~= nil then
			h.heartbeat(dt)
		end
		h.pump()
	end
	function h.tickAt(at: number)
		local tickers: { any } = table.clone(h.tickers)
		for _, fn in tickers do
			fn(at)
		end
		h.pump()
	end
	function h.tick()
		h.tickAt(0)
	end

	local club: any = table.clone(CL)
	if o.noDjLoops == true then
		club.Anim = table.clone(CL.Anim)
		for _, name in CL.DjLoops do
			club.Anim[name] = nil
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
	local kitView: any = setmetatable({
		ClubLife = club,
		world = function(x: number, y: number, z: number): any
			return V3.new(x, z, -y)
		end,
	}, { __index = Kit })

	-- the fake place
	local module = newInstance()
	function module.IsA(): boolean
		return true
	end
	local context = newInstance()
	local namesModule = newInstance()
	function namesModule.IsA(): boolean
		return true
	end
	function context.FindFirstChild(_: any, name: string): any
		return if name == DjSwapRoute.PLAN.Names then namesModule else module
	end
	local serverStorage = newInstance()
	function serverStorage.FindFirstChild(): any
		return context
	end
	serverStorage.DalbitBuild = { Kit = "Kit" }
	local replicatedStorage: any = {
		-- the modules ClubDance.start requires by path
		DalbitClub = { DanceTempo = "DanceTempo", ClubCues = "ClubCues", ClubWarn = "ClubWarn" },
		FindFirstChild = function(_: any, name: string): any
			return h.configs[name]
		end,
	}
	local workspaceFake = newInstance()
	-- the green room's door leaf at the plan's hinge, alone in the Below section
	local route = assert(DjSwapRoute.fromPlan(SeoulPlan.Below, SEOUL_ROWS, {
		base = SeoulPlan.Root.z,
		spots = #VENUE.Djs.Cast.Hype + 1 - VENUE.Djs.OnStage,
		spacing = CL.SpotSpacing,
		inset = CL.AgentRadius,
		body = CL.StandRoom / 2,
		standStep = CL.StandStep,
		agentHeight = CL.AgentHeight,
	}))
	h.route = route
	local DOOR = BuildNames.Doors.Attr
	h.DOOR = DOOR
	h.doorAttrs[DOOR.Hinge] = kitView.world(route.gate.hinge.x, route.gate.hinge.y, route.gate.hinge.z)
	h.doorAttrs[DOOR.SwingTime] = 1
	local leaf: any = {}
	function leaf.GetAttribute(_: any, name: string): any
		return h.doorAttrs[name]
	end
	function leaf.SetAttribute(_: any, name: string, value: any)
		h.doorAttrs[name] = value
		h.doorSets += 1
	end
	local section: any = {}
	function section.GetDescendants(): { any }
		return if o.noDoor == true then {} else { leaf }
	end
	local seoulRoot: any = {}
	function seoulRoot.FindFirstChild(): any
		return section
	end
	function workspaceFake.FindFirstChild(_: any, name: string): any
		return if name == SeoulNames.Root then seoulRoot else nil
	end
	function workspaceFake.WaitForChild(): any
		return newInstance()
	end
	function workspaceFake.GetServerTimeNow(): number
		return h.now
	end

	-- ClubAnim over the fakes: each record published on the body's slot attribute (NpcAnimRecord, as NpcAnimSlots
	-- publishes NpcBody's), read back by h.record; a walk's legs as ClubAnim.walk runs them, each waiting out its seconds
	-- on the fake clock (h.frame) with the body set on the leg's start and end poses
	local shotSeq = 0
	local function publish(npc: any, slot: string, rec: any)
		npc.model:SetAttribute(NpcAnimNames.SlotAttr[slot], if rec ~= nil then NpcAnimRecord.encode(rec) else nil)
	end
	local function pose(npc: any, feet: any)
		npc.root.Position = V3.new(feet.X, feet.Y + npc.humanoid.HipHeight + npc.root.Size.Y / 2, feet.Z)
	end
	local clubAnim = {
		names = function(): any
			return NpcAnimNames
		end,
		anim = function(C: any): any
			return {
				clock = NpcAnimNames.Clock,
				priority = NpcAnimNames.Priority.Action,
				shotPriority = NpcAnimNames.Priority.Action2,
				serverNow = function(): number
					return h.now
				end,
				id = function(name: string): number?
					local id = C.Anim[name]
					return if id ~= nil and id ~= 0 then id else nil
				end,
			}
		end,
		mark = function() end,
		play = function(npc: any, _venue: string, slot: string, rec: any)
			if not rec.looped and rec.seq == nil then
				shotSeq += 1
				rec = table.clone(rec)
				rec.seq = shotSeq
			end
			publish(npc, slot, rec)
		end,
		shot = function(npc: any, id: number, opts: any)
			shotSeq += 1
			publish(npc, NpcAnimNames.Slot.Shot, {
				id = id,
				clock = NpcAnimNames.Clock.Server,
				start = h.now,
				rate = if opts ~= nil and opts.rate ~= nil then opts.rate else 1,
				looped = false,
				name = if opts ~= nil then opts.name else nil,
				priority = if opts ~= nil then opts.priority else nil,
				fade = if opts ~= nil then opts.fade else nil,
				seq = shotSeq,
			})
		end,
		stop = function(npc: any, slot: string)
			publish(npc, slot, nil)
		end,
		pose = function(npc: any, feet: any)
			pose(npc, feet)
		end,
		walk = function(npc: any, legs: { any }, isCurrent: () -> boolean): boolean
			local w = { co = coroutine.running(), cut = false }
			w.legs = legs
			npc.fakeWalk = w
			for _, leg in legs do
				if leg.seconds > 0 then
					pose(npc, leg.from)
					taskFake.delay(leg.seconds, function()
						if npc.fakeWalk == w and not w.cut then
							resume(w.co)
						end
					end)
					coroutine.yield()
					if w.cut or not isCurrent() then
						return false
					end
				end
				pose(npc, leg.to)
			end
			npc.fakeWalk = nil
			return true
		end,
		cancel = function(npc: any)
			local w = npc.fakeWalk
			if w ~= nil then
				npc.fakeWalk = nil
				w.cut = true
				resume(w.co)
			end
		end,
	}
	-- the record a body's slot holds (nil: none)
	function h.record(npc: any, slot: string): any
		local text = npc.model:GetAttribute(NpcAnimNames.SlotAttr[slot])
		return if text ~= nil then NpcAnimRecord.decode(text) else nil
	end

	local runService: any = {
		Heartbeat = {
			Connect = function(_: any, fn: any): any
				h.heartbeat = fn
				return {
					Disconnect = function()
						h.heartbeat = nil
					end,
				}
			end,
		},
	}
	local env: any = {
		-- the standard library the modules read
		math = math,
		string = string,
		table = table,
		os = os,
		Random = {
			new = function(): any
				return {
					NextNumber = function(_: any, lo: number?, hi: number?): number
						if lo ~= nil and hi ~= nil then
							return lo + math.random() * (hi - lo)
						end
						return math.random()
					end,
					NextInteger = function(_: any, lo: number, hi: number): number
						return math.random(lo, hi)
					end,
				}
			end,
		},
		pcall = pcall,
		tostring = tostring,
		type = type,
		typeof = typeOf,
		game = {
			GetService = function(_: any, name: string): any
				if name == "ReplicatedStorage" then
					return replicatedStorage
				end
				return if name == "RunService" then runService else serverStorage
			end,
		},
		workspace = workspaceFake,
		task = taskFake,
		warn = function(message: string)
			table.insert(h.warnings, message)
		end,
		Enum = h.Enum,
		Vector3 = V3,
		CFrame = {
			new = frameAt,
			lookAt = function(at: any): any
				return frameAt(at)
			end,
			Angles = function(): any
				return frameAt(V3.new())
			end,
		},
		Instance = {
			new = function(): any
				return newInstance()
			end,
		},
	}

	local function load(src: string, name: string, requires: { [string]: any }): any
		env.require = function(m: any): any
			if m == module then
				return SeoulPlan
			elseif m == namesModule then
				return SeoulNames
			end
			return assert(requires[m], name .. " requires an unknown module: " .. tostring(m))
		end
		local chunk, err = loadstring(src, name)
		assert(chunk ~= nil, tostring(err))
		setfenv(chunk, env)
		return chunk()
	end

	local NpcBody = load(bodySrc, "NpcBody", {
		["./NpcDrive"] = NpcDrive,
		["./NpcGait"] = NpcGait,
		["./NpcAnimNames"] = NpcAnimNames,
		["./NpcAnimRecord"] = NpcAnimRecord,
		["./NpcAnimSlots"] = NpcAnimSlots,
	})
	local bodyView = table.clone(NpcBody)
	function bodyView.spawn(look: any, build: any, cfg: any): (any, any)
		local npc, err = NpcBody.spawn(look, build, cfg)
		if npc ~= nil then
			h.bodies[look.name] = npc
			table.insert(h.spawned, npc)
		end
		-- building a body yields, in the place: the venue's tick may run meanwhile
		if o.tickDuringSpawn == true then
			local tickers: { any } = table.clone(h.tickers)
			for _, fn in tickers do
				fn(0)
			end
		end
		return npc, err
	end
	h.NpcBody = NpcBody
	Claims.reset()

	local Dance = load(danceSrc, "ClubDance", {
		["./DanceCrowd"] = DanceCrowd,
		["./ClubStick"] = { HANDS = {} },
		["./ClubLifeNames"] = ClubLifeNames,
		["./ClubAnim"] = clubAnim,
	})
	local danceView = table.clone(Dance)
	function danceView.start(options: any): any
		local crowd = Dance.start(options)
		if options.gridSwitch == ClubLifeNames.Attr.ShowBeatDancers then
			h.danceOptions, h.crowd = options, crowd
		else
			h.djOptions = options
		end
		return crowd
	end
	-- a drop's lag on a Random the fake environment gives
	function danceView.lag(C: any, key: string, time: number, who: string): number
		return DanceCrowd.lag(C, key, time, who, env.Random.new)
	end
	-- the event folder and its drop signal, whose fire reaches its listeners as a BindableEvent's does
	local signalListeners: { any } = {}
	h.signal = {
		Name = CL.DropSignal,
		IsA = function(): boolean
			return true
		end,
		Event = {
			Connect = function(_: any, fn: any): any
				table.insert(signalListeners, fn)
				return { Disconnect = function() end }
			end,
		},
		Fire = function(_: any, cue: any)
			table.insert(h.cues, cue)
			for _, fn in signalListeners do
				fn(cue)
			end
		end,
	}
	h.config = {
		SetAttribute = function(_: any, name: string, value: any)
			h.configAttrs[name] = value
		end,
	}
	h.state = {
		GetAttribute = function(_: any, name: string): any
			return h.stateAttrs[name]
		end,
		FindFirstChild = function(_: any, name: string): any
			return if name == CL.DropSignal then h.signal else nil
		end,
		ChildAdded = {
			Connect = function(): any
				return { Disconnect = function() end }
			end,
		},
	}
	local deps = {
		Kit = kitView,
		ClubDance = danceView,
		ClubCues = ClubCues,
		BuildNames = BuildNames,
		NpcBody = bodyView,
		Claims = Claims,
		Clubbers = {
			prefer = function(free: { number }): { number }
				return free
			end,
		},
		ClubLooks = { build = buildBody },
		NpcWalk = {
			playerRoots = function(): { any }
				return h.players
			end,
			setOnto = function(npc: any, goal: any)
				npc.root.Position = goal + V3.new(0, NpcBody.rootHeight(npc), 0)
			end,
			walkBack = function(npc: any, goal: any): (boolean, string?)
				table.insert(h.walkBacks, { npc = npc, goal = goal })
				while not h.arrive do
					taskFake.wait()
				end
				npc.root.Position = goal + V3.new(0, NpcBody.rootHeight(npc), 0)
				return true, nil
			end,
			walkTo = function(
				npc: any,
				goal: any,
				reach: number,
				_through: any,
				_points: any,
				keep: any
			): (boolean, string?)
				local isHead = npc == h.bodies[HEADLINER]
				h.goals[npc] = h.goals[npc] or {}
				table.insert(h.goals[npc], goal)
				-- as the real walk: a body already within reach of goal has arrived, where it stands
				local feet = npc.root.Position - V3.new(0, NpcBody.rootHeight(npc), 0)
				if flatApart(feet, goal) <= reach then
					return true
				end
				h.allWalkers += 1
				if isHead then
					h.walkers += 1
				end
				local function ended()
					h.allWalkers -= 1
					if isHead then
						h.walkers -= 1
					end
				end
				while true do
					taskFake.wait()
					if keep ~= nil and not keep() then
						ended()
						if isHead then
							h.halted += 1
						end
						return false, "Halted"
					end
					NpcBody.animate(npc)
					if h.failing then
						ended()
						return false, "NoPath"
					end
					if h.arrive then
						ended()
						npc.root.Position = goal + V3.new(0, NpcBody.rootHeight(npc), 0)
						return true
					end
				end
			end,
		},
		ClubBeat = {
			follow = function(): any
				return {
					step = function(): { string }
						local events = h.events
						h.events = {}
						return events
					end,
				}
			end,
			isPeak = function(e: any): boolean
				return e.kind == PEAK_KIND
			end,
			isMajor = function(e: any): boolean
				return e.major == true
			end,
		},
		KeyedRandom = KeyedRandom,
		ClubWarn = ClubWarn,
		CueClock = CueClock,
		VenueCrowdRules = {
			levelAttribute = function(): string
				return "Level"
			end,
			eventAttribute = function(_: any, id: string): string
				return "Event_" .. id
			end,
		},
		VenueNames = VenueNames,
		ClubNames = ClubNames,
		ClubSpots = ClubSpots,
		TrackData = {},
		staffSpeech = function(): any
			if o.noSpeech == true then
				return nil
			end
			return {
				ACTION = StaffLines.ACTION,
				say = function(model: any, action: string): boolean
					table.insert(h.said, { model = model, action = action })
					return true
				end,
			}
		end,
		sourceFor = function(venue: any): any
			h.beatVenue = venue
			return {
				track = function(): any
					h.trackAsks += 1
					return if h.noBeatTrack == true then nil else {}
				end,
			}
		end,
	}
	local VenueDance = load(venueDanceSrc, "VenueDance", {
		["./ClubLifeNames"] = ClubLifeNames,
		["./DanceCrowd"] = DanceCrowd,
		["./DanceStint"] = DanceStint,
		["./ClubCrowdThrow"] = ClubCrowdThrow,
		["./DanceRecord"] = DanceRecord,
		["./ClubAnim"] = clubAnim,
	})
	local Spots = load(spotsSrc, "ClubLifeSpots", {
		["./ClubLifeDeps"] = deps,
		["./ClubLifeNames"] = ClubLifeNames,
		["./ClubLifeState"] = {},
		["./ClubLifeRules"] = ClubLifeRules,
		["./ClubLifeGeo"] = ClubLifeGeo,
		["./ClubLifeCast"] = {},
	})
	local Speech = load(speechSrc, "ClubLifeSpeech", {
		["./ClubLifeDeps"] = deps,
		["./ClubLifeNames"] = ClubLifeNames,
		["./ClubLifeRules"] = ClubLifeRules,
	})
	local stageRequires: { [string]: any } = {
		-- ClubDance.start's, required as it runs
		DanceTempo = DanceTempo,
		ClubCues = ClubCues,
		ClubWarn = ClubWarn,
		Kit = kitView,
		["./ClubLifeDeps"] = deps,
		["./ClubLifeSpots"] = Spots,
		["./ClubThrow"] = {
			throwFrom = function(model: any, aim: any): boolean
				table.insert(h.throws, { model = model, aim = aim })
				return true
			end,
		},
		["./VenueDance"] = VenueDance,
		["./VenueFloor"] = VenueFloor,
		["./ClubAnim"] = clubAnim,
		-- the stadium's door pass (its own test is stadiumdoors.luau): here every walk runs unheld
		["./StadiumDoorPass"] = {
			new = function(): any
				return {
					walk = function(_: any, _: any, run: () -> boolean): boolean
						return run()
					end,
					stop = function() end,
				}
			end,
		},
		["./DjMix"] = DjMix,
		["./DjOnAirChange"] = DjOnAirChange,
		["./DjRoster"] = DjRoster,
		["./DjSwapRoute"] = DjSwapRoute,
		["./DjSwaps"] = DjSwaps,
		["./ClubLifeNames"] = ClubLifeNames,
		["./ClubLifeSpeech"] = Speech,
		["./ClubLifeVenue"] = ClubLifeVenue,
		["./ClubLifeMusic"] = {
			playerOf = function(_: any, venue: any): any
				h.venue = venue
				return {
					-- what DanceTempo.track reads: on the fake clock's zero, its start the place back from it
					GetAttribute = function(_: any, name: string): any
						if name == SoundNames.Attr.Track then
							return h.key()
						end
						return if name == SoundNames.Attr.TrackStart then -h.pos else nil
					end,
				}
			end,
			playingOf = function(): any
				return {
					key = h.key(),
					pos = h.pos,
					now = 0,
					paused = false,
					length = h.length,
					start = -h.pos,
					nextStart = h.left,
				}
			end,
			-- ClubLifeMusic.swapAt's seconds into the track of the mix's end; the Configuration it was given kept
			swapAt = function(venue: any): (number?, number)
				h.mixVenue = venue
				return nil, h.mixSeconds
			end,
			PLAYERS = table.freeze(string.split(CL.Client.DjPlayers, ",")),
		},
		["./VenueConfig"] = {
			publish = function(venue: any, geometry: any): (() -> (), any)
				h.published = { venue = venue, geometry = geometry }
				local config = if o.noConfig == true then nil else h.config
				return function() end, config
			end,
		},
		["./VenueBuilds"] = VenueBuilds,
		["./VenueCrowd"] = VenueCrowd,
		["./VenueDjs"] = VenueDjs,
		["./VenueGeometry"] = VenueGeometry,
		["./VenueLooks"] = {
			list = function(): any
				return RaveLookData.DJ_LOOKS
			end,
			nameOf = function(look: any): string
				return look.name
			end,
		},
		["./VenueRun"] = VenueRun,
		["./VenueSignals"] = {
			clock = function(): any
				return function(callback: any): () -> ()
					table.insert(h.tickers, callback)
					return function()
						table.remove(h.tickers, table.find(h.tickers, callback))
					end
				end
			end,
			level = function(): any
				return {
					read = function(): string?
						return h.level
					end,
					changed = function(callback: any): () -> ()
						h.levelChanged = callback
						return function() end
					end,
				}
			end,
			mirror = function(mirrored: any)
				h.mirrored = mirrored
			end,
			stateFolder = function(_: any, event: any): any
				h.stateNames = event
				return h.state
			end,
			bindable = function(_: any, name: string): any
				eq(name, CL.DropSignal, "the drop signal's name")
				return h.signal
			end,
		},
	}
	-- VenueStage's parts, each loaded with the requires before it; VenueStage loads last, so its requires stay bound
	for i, name in STAGE_PARTS do
		stageRequires["./" .. name] = load(partSrcs[i], name, stageRequires)
	end
	local Stage = load(stageSrc, "VenueStage", stageRequires)

	-- the dancers on the floor now
	function h.dancers(): number
		local n = 0
		for _, npc in h.spawned do
			if npc.spot ~= nil then
				n += 1
			end
		end
		return n
	end
	local entry: any = table.clone(VENUE)
	entry.Crowd = table.clone(VENUE.Crowd)
	entry.Crowd.Runner = o.crowd == true
	entry.Djs = table.clone(VENUE.Djs)
	entry.Djs.Runner = o.noDjs ~= true
	if o.dropMove ~= nil then
		entry.Djs.DropMove = o.dropMove
	end
	if o.noHypeAction == true then
		entry.Djs.HypeAction = nil
	end
	-- the track key playing: a test's own, else the track number's on the first list
	function h.key(): string
		return if h.keyOverride ~= nil then h.keyOverride else h.venue.lists[LIST][h.track]
	end
	local destroying: { any } = {}
	local owner: any = {
		Parent = newInstance(),
		Destroying = {
			Connect = function(_: any, fn: any): any
				table.insert(destroying, fn)
				return { Disconnect = function() end }
			end,
		},
	}
	function h.stop()
		for _, fn in destroying do
			fn()
		end
		owner.Parent = nil
		h.pump()
	end
	h.handle = Stage.start(owner, entry)
	return h
end

local function action(h: any): any
	return h.Enum.AnimationPriority.Action
end

local function action2(h: any): any
	return h.Enum.AnimationPriority.Action2
end

local function idsOf(names: { string }, anim: { [string]: number }): { [string]: boolean }
	local out = {}
	for _, name in names do
		local id = anim[name]
		check(id ~= nil and id ~= 0, name .. " has an animation id in Kit.ClubLife.Anim")
		out[ASSET .. id] = true
	end
	return out
end

local function playingCount(npc: any): number
	local n = 0
	for _, track in npc.animator.tracks do
		if track.isPlaying then
			n += 1
		end
	end
	return n
end

-- the DJs at counters: the hype cast the roster has on stage after n changes
local function onStageAt(track: number): { string }
	local names: { string } = {}
	local hype = VENUE.Djs.Cast.Hype
	for _, seat in DjRoster.at(track, #hype, VENUE.Djs.OnStage - 1).on do
		table.insert(names, hype[seat.cast - 1])
	end
	return names
end

-- the next track that sends the DJs walking to the other set
local function walkOn(h: any)
	local walkers = h.walkers
	for _ = 1, #h.venue.lists[LIST] do
		h.track += 1
		h.tick()
		if h.walkers > walkers or h.halted > 0 then
			return
		end
	end
	error("no track change moved the DJs")
end

-- ---------------------------------------------------------------- the tests
test("the real stadium starts its whole cast, with no warning", function()
	local h = start()
	eq(h.bodies[HEADLINER] ~= nil, true, "the headliner spawns")
	for _, name in HYPE do
		eq(h.bodies[name] ~= nil, true, name .. " spawns")
	end
	h.pump()
	h.tick()
	eq(#h.warnings, 0, "warnings: " .. table.concat(h.warnings, "; "))
end)

test("the venue's Configuration is published from the stage's venue and geometry", function()
	local h = start()
	eq(h.published.venue.id, VENUE.Id, "the venue")
	eq(h.published.geometry.Zone ~= nil, true, "the geometry's Zone")
end)

test("no act plays before the body is in", function()
	local h = start()
	eq(h.bodies[HEADLINER].action, nil, "the headliner, entering")
	eq(h.bodies[HYPE[1]].action, nil, "a hype DJ, entering")
end)

test("the headliner plays a looped DjLoops track at Action at its counter", function()
	local h = start()
	h.pump()
	local npc = h.bodies[HEADLINER]
	local track = npc.action
	check(track ~= nil, "it has an action")
	check(idsOf(CL.DjLoops, CL.Anim)[track.id] == true, "its action is one of DjLoops: " .. tostring(track.id))
	eq(track.Priority, action(h), "at Action")
	eq(track.Looped, true, "looped")
	eq(track.isPlaying, true, "playing")
	eq(npc.acting, true, "the gait is suppressed")
	eq(npc.root.Anchored, true, "anchored at its counter")
end)

test("each hype DJ plays a looped Dances track at Action at its counter", function()
	local h = start()
	h.pump()
	local dances = idsOf(CL.Dances, CL.Anim)
	for _, name in HYPE do
		local npc = h.bodies[name]
		local track = npc.action
		check(track ~= nil, name .. " has an action")
		check(dances[track.id] == true, name .. "'s action is one of Dances: " .. tostring(track.id))
		eq(track.Priority, action(h), name .. " at Action")
		eq(track.Looped, true, name .. " looped")
		eq(track.isPlaying, true, name .. " playing")
		eq(npc.acting, true, name .. "'s gait is suppressed")
	end
end)

-- the hype DJs on stage, by look name, and whether each is the DJ playing
local function heads(h: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for name, body in h.bodies do
		if body.root.Anchored and body.model:GetAttribute(CL.Client.DjRole) ~= nil then
			out[name] = body.isHead == true
		end
	end
	return out
end

test("a walk clears the act and the same track starts again on arrival", function()
	local h = start()
	h.pump()
	h.tick()
	local before = heads(h)
	local tracks: { [string]: any } = {}
	for name in before do
		tracks[name] = { h.bodies[name].action, #h.bodies[name].animator.tracks }
	end
	walkOn(h)
	-- a DJ that walks and neither takes nor hands over the role keeps its act
	local name: string? = nil
	for n, was in before do
		local npc = h.bodies[n]
		if not was and npc.isHead ~= true and npc.root.Anchored == false then
			name = n
		end
	end
	assert(name ~= nil, "a DJ walking that keeps its role")
	local npc = h.bodies[name]
	local track, loaded = tracks[name][1], tracks[name][2]
	eq(npc.action, nil, "no action on the walk")
	eq(npc.acting, false, "the gait plays")
	eq(track.isPlaying, false, "the act is stopped")
	eq(npc.root.Anchored, false, "free to walk")
	h.land()
	eq(npc.action, track, "the same track")
	eq(track.isPlaying, true, "it plays again")
	eq(track.plays, 2, "started once more")
	eq(npc.acting, true, "the gait is suppressed again")
	eq(npc.root.Anchored, true, "anchored on arrival")
	eq(#npc.animator.tracks, loaded, "no track loaded by the walk")
	eq(npc.base, nil, "no base track under the act")
end)

test("the headliner alone is the primary DJ, the others hype, standing: not on a walk, and again on arrival", function()
	local h = start()
	h.pump()
	h.tick()
	local npc = h.bodies[HEADLINER]
	local attr, primary, hype = CL.Client.DjRole, CL.Client.DjPrimary, CL.Client.DjHype
	eq(npc.model:GetAttribute(attr), primary, "primary at its counter")
	for i, body in h.bodies do
		if i ~= HEADLINER then
			eq(body.model:GetAttribute(attr), hype, i .. " is a hype DJ, never DjHandsUp's pick")
		end
	end
	walkOn(h)
	eq(npc.model:GetAttribute(attr), nil, "no role on the walk")
	h.land()
	eq(npc.model:GetAttribute(attr), primary, "primary again on arrival")
end)

test("the playing DJ's stand is its deck for the clients' gear: walking on a walk, no slot on any other", function()
	local h = start()
	h.pump()
	h.tick()
	local attr = CL.Client.DjSlot
	eq(h.bodies[HEADLINER].model:GetAttribute(attr), CL.Client.DjDeck, "the deck at the first stand, playing first")
	for i, body in h.bodies do
		if i ~= HEADLINER then
			eq(body.model:GetAttribute(attr), nil, i .. " has no slot, so no gear acts")
		end
	end
	walkOn(h)
	local npc: any = nil
	for i, body in h.bodies do
		if body.isHead == true then
			npc = body
		else
			eq(body.model:GetAttribute(attr), nil, i .. " not playing: no slot")
		end
	end
	assert(npc ~= nil, "a DJ playing")
	eq(npc.model:GetAttribute(attr), CL.Client.DjWalking, "walking")
	h.land()
	eq(npc.model:GetAttribute(attr), CL.Client.DjDeck, "the deck where it stands now")
end)

test(
	"the Configuration carries the mix's state: the other player on air each track, the mix's end each start",
	function()
		local h = start()
		local on, mixEnd = CL.Client.DjOnAir, CL.Client.DjMixEnd
		local players = string.split(CL.Client.DjPlayers, ",")
		eq(h.configAttrs[on], players[1], "the first player on air, before any tick")
		h.pump()
		h.pos = 10
		h.mixSeconds = 32
		h.tick()
		eq(h.configAttrs[on], players[1], "joining a track changes no player")
		eq(h.configAttrs[mixEnd], -10 + 32, "the mix's end, its start plus swapAt's seconds")
		eq(h.mixVenue.config, h.config, "swapAt reads the venue's Configuration")
		h.track += 1
		h.pos = 0
		h.tick()
		eq(h.configAttrs[on], players[2], "a new track: the other player")
		eq(h.configAttrs[mixEnd], 32, "the new start's end")
		h.track += 1
		h.tick()
		eq(h.configAttrs[on], players[1], "and back")
		eq(#h.warnings, 0, "no warning: " .. table.concat(h.warnings, "; "))
	end
)

test("the Configuration carries the stage: the set's plan number and the stand playing, moved by a track", function()
	local h = start()
	local ATTR = Kit.ShowVenueAttr
	eq(h.configAttrs[ATTR.DjSet], VENUE_SETS[1].Set, "the main set's plan number at the start, before any tick")
	eq(h.configAttrs[ATTR.DjStand], 1, "stand 1 plays first")
	h.pump()
	h.tick()
	h.track += 1
	h.tick()
	eq(h.configAttrs[ATTR.DjStand], 2, "the next stand plays the next track")
	local known = false
	for _, set in VENUE_SETS do
		known = known or set.Set == h.configAttrs[ATTR.DjSet]
	end
	check(known, "the set is one of the plan's")
	eq(#h.warnings, 0, "no warning: " .. table.concat(h.warnings, "; "))
end)

test("no published Configuration: the mix and the stage warned once each, the DJs run on", function()
	local h = start({ noConfig = true })
	h.pump()
	h.tick()
	local found = 0
	for _, line in h.warnings do
		if string.find(line, "no published Configuration", 1, true) ~= nil then
			found += 1
		end
	end
	eq(found, 1, "warned once")
	eq(h.bodies[HEADLINER] ~= nil, true, "the headliner spawns")
	h.track += 1
	h.tick()
	local stage = 0
	for _, line in h.warnings do
		if string.find(line, "Configuration is not published", 1, true) ~= nil then
			stage += 1
		end
	end
	eq(stage, 1, "no stage, warned once over two stages")
end)

test("a track change during a walk halts it: one walker, and one restart on the last arrival", function()
	local h = start()
	h.pump()
	h.tick()
	local npc = h.bodies[HEADLINER]
	local track = npc.action
	walkOn(h)
	local plays = track.plays
	walkOn(h)
	h.pump()
	eq(h.halted, 1, "the superseded walk halted")
	eq(h.walkers, 1, "one walker")
	eq(npc.action, nil, "still no action on the second walk")
	eq(track.isPlaying, false, "the act stays stopped")
	eq(npc.root.Anchored, false, "still free to walk")
	h.land()
	eq(npc.action, track, "the same track")
	eq(track.isPlaying, true, "it plays again")
	check(track.plays >= plays + 1, "started again")
	eq(npc.root.Anchored, true, "anchored on arrival")
end)

test("a drop's move plays once at Action2 over the hype DJs' looped act, on the same track each drop", function()
	local h = start()
	h.pump()
	h.tick()
	local npc = h.bodies[HYPE[1]]
	local act, loaded = npc.action, #npc.animator.tracks
	table.insert(h.events, DROP)
	h.tick()
	eq(#npc.animator.tracks, loaded + 1, "one track loaded for the move")
	local drop = npc.animator.tracks[loaded + 1]
	eq(drop.id, ASSET .. CL.Anim[DROP_MOVE], "the venue's drop move")
	eq(drop.Priority, action2(h), "at Action2")
	eq(drop.Looped, false, "not looped")
	eq(drop.isPlaying, true, "playing")
	eq(act.isPlaying, true, "the act plays on under it")
	eq(npc.action, act, "the act stays the body's action")
	table.insert(h.events, DROP)
	h.tick()
	eq(#npc.animator.tracks, loaded + 1, "no new track on the next drop")
	eq(drop.plays, 2, "the same track plays again")
end)

test("the headliner plays no drop move", function()
	local h = start()
	h.pump()
	h.tick()
	local npc = h.bodies[HEADLINER]
	local loaded = #npc.animator.tracks
	table.insert(h.events, DROP)
	h.tick()
	eq(#npc.animator.tracks, loaded, "no track loaded")
end)

-- the lines said so far by npc
local function linesOf(h: any, npc: any): number
	local n = 0
	for _, line in h.said do
		if line.model == npc.model then
			eq(line.action, StaffLines.ACTION.StadiumDjHype, "the stadium's hype line")
			n += 1
		end
	end
	return n
end

test("a drop's move says each hype DJ's line at a counter: the headliner and the DJs waiting say none", function()
	local h = start()
	h.pump()
	h.tick()
	table.insert(h.events, DROP)
	h.tick()
	h.frame(0) -- the moves start now: their lines are said
	eq(#h.said, #HYPE, "one line a DJ on stage")
	for _, name in HYPE do
		eq(linesOf(h, h.bodies[name]), 1, name .. "'s line")
	end
	eq(linesOf(h, h.bodies[HEADLINER]), 0, "the headliner's")
end)

test("the stage's bodies name their crowd folder, for a failed walk's count of bodies", function()
	local h = start()
	h.pump()
	h.tick()
	local cfg = h.bodies[HEADLINER].cfg
	eq(#cfg.CrowdFolders, 1, "one folder")
	eq(cfg.CrowdFolders[1], cfg.FloorExclude[1], "the crowd's own")
end)

test("an entry naming no hype action says DjHype, ECLIPSE's", function()
	local h = start({ noHypeAction = true })
	h.pump()
	h.tick()
	table.insert(h.events, DROP)
	h.tick()
	h.frame(0) -- the moves start now: their lines are said
	eq(#h.said, #HYPE, "one line a DJ on stage")
	for _, line in h.said do
		eq(line.action, StaffLines.ACTION.DjHype, "the line")
	end
end)

test("a drop's line waits for the DJ's lag with its move, and a stop meanwhile says nothing", function()
	local h = start()
	h.pump()
	h.tick()
	h.pos = 10
	table.insert(h.events, { kind = PEAK_KIND, time = 10 })
	h.tick()
	eq(#h.said, 0, "it waits")
	h.frame(CL.MomentLag.cap + 1)
	eq(#h.said, #HYPE, "said with the moves")
	h.pos = 20
	table.insert(h.events, { kind = PEAK_KIND, time = 20 })
	h.tick()
	h.stop()
	h.frame(CL.MomentLag.cap + 1)
	eq(#h.said, #HYPE, "no line after the stop")
end)

test("no staff speech: the line is warned once across DJs and drops, and the moves still play", function()
	local h = start({ noSpeech = true })
	h.pump()
	h.tick()
	local npc = h.bodies[HYPE[1]]
	local loaded = #npc.animator.tracks
	table.insert(h.events, DROP)
	h.tick()
	h.frame(0)
	table.insert(h.events, DROP)
	h.tick()
	h.frame(0)
	eq(npc.animator.tracks[loaded + 1].plays, 2, "the move plays at each drop")
	eq(#h.warnings, 1, "one warning: " .. table.concat(h.warnings, "; "))
	check(string.find(h.warnings[1], "ClubLifeSpeech", 1, true) ~= nil, "it names the module")
end)

test("a stop leaves no track playing on any body and removes them", function()
	local h = start()
	h.pump()
	h.tick()
	table.insert(h.events, DROP)
	h.tick()
	h.stop()
	for name, npc in h.bodies do
		eq(playingCount(npc), 0, name .. "'s playing tracks")
		eq(npc.action, nil, name .. "'s action")
		eq(npc.base, nil, name .. "'s base")
		eq(npc.model.destroyed, true, name .. "'s model is removed")
	end
end)

test("a stop during a walk ends it and nothing starts again", function()
	local h = start()
	h.pump()
	h.tick()
	walkOn(h)
	h.stop()
	h.pump()
	eq(h.walkers, 0, "the walk ended")
	eq(h.halted, 1, "halted, not arrived")
	eq(playingCount(h.bodies[HEADLINER]), 0, "nothing plays on the headliner")
end)

test("a stop while the bodies are entering starts no act", function()
	local h = start()
	h.stop()
	h.pump()
	for name, npc in h.bodies do
		eq(playingCount(npc), 0, name .. "'s playing tracks")
		eq(npc.action, nil, name .. "'s action")
	end
end)

test("a move with no animation is warned once and the DJ idles", function()
	local h = start({ noDjLoops = true })
	h.pump()
	h.tick()
	local npc = h.bodies[HEADLINER]
	eq(npc.action, nil, "no action")
	eq(npc.base, h.NpcBody.Track.Idle, "the headliner idles")
	eq(#h.warnings, 1, "one warning: " .. table.concat(h.warnings, "; "))
	check(string.find(h.warnings[1], "VenueStage", 1, true) ~= nil, "it names the module")
	check(h.bodies[HYPE[1]].action ~= nil, "the hype DJs still dance")
	walkOn(h)
	h.land()
	eq(npc.root.Anchored, true, "anchored on arrival")
	eq(#h.warnings, 1, "still one warning")
end)

test("a drop move with no animation is warned once across DJs and drops", function()
	local h = start({ dropMove = NO_MOVE })
	h.pump()
	h.tick()
	local npc = h.bodies[HYPE[1]]
	local act, loaded = npc.action, #npc.animator.tracks
	table.insert(h.events, DROP)
	h.tick()
	table.insert(h.events, DROP)
	h.tick()
	eq(#npc.animator.tracks, loaded, "nothing loaded")
	eq(act.isPlaying, true, "the act plays on")
	eq(#h.warnings, 1, "one warning: " .. table.concat(h.warnings, "; "))
	check(string.find(h.warnings[1], NO_MOVE, 1, true) ~= nil, "it names the move")
end)

test("the whole cast spawns, the DJs off stage in the green room", function()
	local h = start()
	h.pump()
	for _, name in VENUE.Djs.Cast.Hype do
		check(h.bodies[name] ~= nil, name .. " spawns")
	end
	local waiter = h.bodies[VENUE.Djs.Cast.Hype[VENUE.Djs.OnStage]]
	local nearest = math.huge
	for _, spot in h.route.spots do
		local world = V3.new(spot.at.x, spot.at.z + h.NpcBody.rootHeight(waiter), -spot.at.y)
		nearest = math.min(nearest, (waiter.root.Position - world).Magnitude)
	end
	check(nearest < CL.SpotReach, "a waiting DJ stands on a spot, off by " .. nearest)
	eq(#h.warnings, 0, "warnings: " .. table.concat(h.warnings, "; "))
end)

test("a walk does not walk to the point the body stands on", function()
	local h = start()
	h.pump()
	h.tick()
	local npc = h.bodies[HEADLINER]
	local stand = npc.root.Position - V3.new(0, h.NpcBody.rootHeight(npc), 0)
	walkOn(h)
	h.pump()
	local goal = h.goals[npc][1]
	check((goal - stand).Magnitude > CL.SpotReach, "its first leg goes somewhere")
	h.land()
end)

test("a leg that fails sets the body on its end, warned once, and the walk arrives", function()
	local h = start()
	h.pump()
	h.tick()
	local npc = h.bodies[HEADLINER]
	h.failing = true
	walkOn(h)
	for _ = 1, LAND_ROUNDS do
		h.pump()
	end
	eq(h.walkers, 0, "no walk left")
	eq(npc.root.Anchored, true, "anchored on arrival")
	eq(npc.action ~= nil, true, "its act plays again")
	local count = 0
	for _, w in h.warnings do
		if string.find(w, "set on the leg's end", 1, true) ~= nil then
			count += 1
		end
	end
	eq(count, 1, "one warning: " .. table.concat(h.warnings, "; "))
end)

test("the DJs on stage dance distinct moves, and a DJ swapped in takes one none of them uses", function()
	local h = start()
	h.pump()
	h.tick()
	local function assertDistinct(names: { string })
		local seen: { [string]: boolean } = {}
		for _, name in names do
			local act = h.bodies[name].actName
			check(act ~= nil, name .. " has a move")
			check(not seen[act], name .. " shares " .. tostring(act))
			seen[act] = true
		end
	end
	assertDistinct(onStageAt(1))
	for track = 2, 2 * #VENUE.Djs.Cast.Hype do
		h.track = (track - 1) % #h.venue.lists[LIST] + 1
		h.tick()
		h.landAll()
		assertDistinct(onStageAt(track))
	end
end)

-- whether the body has left from: set off it, or on a walk under way (its Path legs, which the clients move it along)
local function moved(h: any, npc: any, from: any): boolean
	return npc.fakeWalk ~= nil or (npc.root.Position - from).Magnitude > h.NpcBody.rootHeight(npc) / 4
end

test("a swap: the DJ coming sets off before the change, the DJ going at it, the door held and let go", function()
	local h = start()
	h.pump()
	h.tick()
	local hype = VENUE.Djs.Cast.Hype
	local going = h.bodies[hype[1]]
	local coming = h.bodies[hype[VENUE.Djs.OnStage]]
	local act = coming.action
	local spot, stand = coming.root.Position, going.root.Position
	local attr, hypeRole = CL.Client.DjRole, CL.Client.DjHype
	check(act ~= nil, "the DJ coming dances while it waits")
	eq(coming.model:GetAttribute(attr), hypeRole, "the DJ coming is a hype DJ while it stands")
	h.left = math.huge
	h.tick()
	check(not moved(h, coming, spot), "not yet")
	h.left = 0
	h.tick()
	eq(h.doorAttrs[h.DOOR.HoldOpen], true, "the door held")
	h.frame(2)
	h.frame(1)
	check(moved(h, coming, spot), "it set off")
	eq(coming.action, nil, "its act cleared for the walk")
	eq(coming.model:GetAttribute(attr), nil, "no role on the swap")
	eq(going.action ~= nil, true, "the DJ going still dances")
	eq(going.model:GetAttribute(attr), hypeRole, "the DJ going keeps its role till it leaves")
	eq(going.root.Anchored, true, "the DJ going still stands")
	h.left = nil
	h.landAll()
	eq(coming.root.Anchored, true, "it waits on its ready point")
	eq(coming.action, act, "its act on while it waits")
	eq(coming.model:GetAttribute(attr), hypeRole, "its role on while it waits")
	eq(h.doorAttrs[h.DOOR.HoldOpen], nil, "the door let go behind it")
	h.track += 1
	h.tick()
	h.pump()
	eq(going.action, nil, "the DJ going leaves at the change")
	h.frame(1)
	check(moved(h, going, stand), "it walks")
	eq(going.model:GetAttribute(attr), nil, "no role on its walk")
	h.landAll()
	eq(coming.root.Anchored, true, "the DJ coming stands at the counter")
	check(coming.action ~= nil, "its act plays again")
	local role = if coming.isHead == true then CL.Client.DjPrimary else hypeRole
	eq(coming.model:GetAttribute(attr), role, "its role at the stand: primary when its stand plays")
	local primaries = 0
	for _, body in h.bodies do
		if body.model:GetAttribute(attr) == CL.Client.DjPrimary then
			primaries += 1
		end
	end
	eq(primaries, 1, "one DJ playing")
	eq(going.root.Anchored, true, "the DJ going stands in the green room")
	check(going.action ~= nil, "its act plays again there")
	eq(h.doorAttrs[h.DOOR.HoldOpen], nil, "the door let go at the end")
	eq(h.doorSets, 4, "the door was held and let go twice")
end)

test("the track playing while the bodies spawn is not lost: the first change after a set-off swaps", function()
	local h = start({ tickDuringSpawn = true })
	h.pump()
	h.tick()
	local hype = VENUE.Djs.Cast.Hype
	local going = h.bodies[hype[1]]
	local coming = h.bodies[hype[VENUE.Djs.OnStage]]
	local spot, stand = coming.root.Position, going.root.Position
	h.left = 0
	h.tick()
	h.landAll()
	check(moved(h, coming, spot), "the DJ coming set off")
	check(not moved(h, going, stand), "the DJ going waits for the change")
	h.track += 1
	h.tick()
	h.frame(1)
	check(moved(h, going, stand), "the first change sends the DJ going")
	h.landAll()
	eq(going.root.Anchored, true, "it stands in the green room")
end)

test(
	"a swapping DJ walks anchored, upright at its hip height over the route's feet, on its walk gait with no act",
	function()
		local h = start()
		h.pump()
		h.tick()
		local coming = h.bodies[VENUE.Djs.Cast.Hype[VENUE.Djs.OnStage]]
		h.left = 0
		h.tick()
		h.frame(2)
		h.frame(1)
		eq(coming.root.Anchored, true, "anchored")
		eq(coming.action, nil, "no act")
		-- the gait is the clients' to play: its base the walk's for the speed, and each leg a Path of that speed
		local speed = coming.humanoid.WalkSpeed
		local gait = h.NpcBody.gait(
			speed,
			coming.humanoid.HipHeight / coming.cfg.StrideHipHeight,
			coming.baseTracks[h.NpcBody.Track.Run] ~= nil,
			coming.cfg
		)
		eq(coming.base, gait, "its walk base")
		local leg = assert(coming.fakeWalk, "a walk under way").legs[1]
		local run = V3.new(leg.to.X - leg.from.X, 0, leg.to.Z - leg.from.Z).Magnitude
		check(math.abs(run / leg.seconds - speed) < CLOSE, "its first leg at the walking speed")
		-- the feet are on the green room's floor, the root its height above
		local feet = coming.root.Position.Y - h.NpcBody.rootHeight(coming)
		check(math.abs(feet - h.route.inside.z) < 1e-6, "its feet on the plan's floor: " .. feet)
		h.left = nil
		h.landAll()
		eq(coming.base, nil, "the walk base ends on arrival")
		check(coming.action ~= nil, "and its act plays")
		eq(#h.warnings, 0, "no warning: " .. table.concat(h.warnings, "; "))
	end
)

test(
	"the venue's beat source reads the cue maps on its Configuration, its absence warned through the venue's warner",
	function()
		local h = start()
		h.pump()
		h.tick()
		check(h.beatVenue ~= nil, "a beat source was asked for")
		eq(h.beatVenue.config, VENUE.Names.Config, "the venue's Configuration")
		check(h.beatVenue.warn ~= nil, "its warner")
		h.beatVenue.warn("the reason", VENUE.Names.Config)
		h.beatVenue.warn("the reason", VENUE.Names.Config)
		local said = 0
		for _, w in h.warnings do
			if string.find(w, "the reason", 1, true) ~= nil then
				said += 1
			end
		end
		eq(said, 1, "said once")
	end
)

-- the fake Configuration of the venue, its attributes attrs
local function publish(h: any, attrs: { [string]: any })
	h.configs[VENUE.Names.Config] = {
		GetAttribute = function(_: any, name: string): any
			return attrs[name]
		end,
	}
end

-- a key's published tempo, on the venue's Configuration
local function publishTempo(h: any, key: string)
	publish(h, { [CL.TempoAttribute .. key] = BPM })
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > CLOSE then
		error(string.format("%s: expected %.6f, got %.6f", what, b, a), 2)
	end
end

test("the controller starts on the venue's zone, hard list, Configuration and event folder", function()
	local h = start()
	local o = h.danceOptions
	eq(o.venue, VENUE.Id, "its venue")
	eq(o.zone, VENUE.Zone, "its zone")
	eq(o.hard, Kit.Sound.Party[VENUE.Zone], "its Kit.Sound.Party list")
	eq(o.config, VENUE.Names.Config, "its Configuration")
	eq(o.eventAttribute, VENUE.Names.Event.event, "its event attribute")
	eq(o.dropSignal, CL.DropSignal, "the drop signal")
	eq(o.clubState, h.state, "its event folder")
	eq(h.stateNames, VENUE.Names.Event, "by its names")
	eq(o.gridSwitch, ClubLifeNames.Attr.ShowBeatDancers, "the crowd on the Dancers switch")
	eq(h.djOptions.gridSwitch, ClubLifeNames.Attr.ShowBeatDjs, "the DJs on theirs")
	local m = h.mirrored
	eq(m.folder, Kit.ShowCrowd.folder, "the sky's event read from its folder")
	eq(m.name, Kit.ShowCrowd.name, "and Configuration")
	eq(m.attribute, "Event_" .. VENUE.Id, "by the rules' name for the venue")
	eq(m.target, h.state, "onto the event folder")
	eq(m.targetAttribute, VENUE.Names.Event.event, "its event attribute")
end)

test("each DJ's act keeps its draw and plays at the track's rate; a new tempo retimes it on the lock", function()
	local h = start()
	h.pump()
	h.tick()
	local dances = idsOf(CL.Dances, CL.Anim)
	local loops = idsOf(CL.DjLoops, CL.Anim)
	local dj, head = h.bodies[HYPE[1]], h.bodies[HEADLINER]
	check(dances[dj.action.id] == true, "a hype DJ's act from Dances")
	check(loops[head.action.id] == true, "the headliner's from DjLoops")
	publishTempo(h, h.key())
	h.pump()
	near(dj.action.Speed, DanceTempo.rate(dj.actName, BPM, false), "the hype DJ's rate")
	near(head.action.Speed, DanceTempo.rate(head.actName, BPM, false), "the headliner's rate")
end)

test("a track on the venue's own hard list hypes the DJs' rate; its event does too", function()
	local h = start()
	h.pump()
	h.tick()
	local dj = h.bodies[HYPE[1]]
	local hard = Kit.Sound.Party[VENUE.Zone][1]
	eq(DanceTempo.hyped(false, hard), false, "not ECLIPSE's hard set")
	h.keyOverride = hard
	publishTempo(h, hard)
	h.pump()
	near(dj.action.Speed, DanceTempo.rate(dj.actName, BPM, true), "hyped on the hard track")
	h.keyOverride = h.venue.lists[LIST][1]
	publishTempo(h, h.keyOverride)
	h.pump()
	near(dj.action.Speed, DanceTempo.rate(dj.actName, BPM, false), "a club track: not hyped")
	h.stateAttrs[VENUE.Names.Event.event] = true
	h.pump()
	near(dj.action.Speed, DanceTempo.rate(dj.actName, BPM, true), "hyped in the event")
end)

test("a walk clears the act and the lock leaves it; on arrival it is retimed", function()
	local h = start()
	h.pump()
	h.tick()
	local npc = h.bodies[HEADLINER]
	local track = npc.action
	walkOn(h)
	eq(npc.action, nil, "no act on the walk")
	publishTempo(h, h.key())
	h.pump()
	h.land()
	eq(npc.action, track, "the same track")
	near(track.Speed, DanceTempo.rate(npc.actName, BPM, false), "retimed on arrival")
end)

test("a drop's move is published at the rate, to begin after the DJ's lag when the drop is still in its lag", function()
	local h = start()
	h.pump()
	h.tick()
	local npc = h.bodies[HYPE[1]]
	local key = h.key()
	publishTempo(h, key)
	h.pos = 10
	table.insert(h.events, { kind = PEAK_KIND, time = 10 })
	h.tick()
	local rec = assert(h.record(npc, NpcAnimNames.Slot.Shot), "the drop's move is published")
	eq(rec.clock, NpcAnimNames.Clock.Music, "on the song's clock")
	eq(rec.track, key, "on the playing track")
	check(rec.start > h.pos, "it begins after the song's place now: " .. rec.start)
	check(rec.start <= h.pos + CL.MomentLag.cap, "within the lag's cap: " .. rec.start)
	near(rec.rate, DanceTempo.rate(DROP_MOVE, BPM, false), "at the track's rate")
	eq(#h.said, 0, "its line waits for it")
	h.frame(CL.MomentLag.cap + 1)
	eq(#h.said, #HYPE, "and is said as it begins")
end)

test("a stop while a drop's move waits for its lag plays nothing", function()
	local h = start()
	h.pump()
	h.tick()
	local npc = h.bodies[HYPE[1]]
	local loaded = #npc.animator.tracks
	h.pos = 10
	table.insert(h.events, { kind = PEAK_KIND, time = 10 })
	h.tick()
	local drop = npc.animator.tracks[loaded + 1]
	h.stop()
	h.frame(CL.MomentLag.cap + 1)
	eq(drop.isPlaying, false, "nothing plays")
end)

test("a peak fires the drop signal in its shape, and no other event does", function()
	local h = start()
	h.pump()
	h.tick()
	table.insert(h.events, { kind = PEAK_KIND, time = 42, major = true })
	h.tick()
	eq(#h.cues, 1, "one cue")
	local cue = h.cues[1]
	eq(cue.track, h.key(), "its track")
	eq(cue.kind, ClubCues.KIND.drop, "the drop kind")
	eq(cue.time, 42, "its time")
	eq(cue.peak, true, "the major flag")
	table.insert(h.events, { kind = "section", time = 43 })
	h.tick()
	eq(#h.cues, 1, "no cue for a section")
end)

test("the Dancers switch is read on the venue's Configuration at each lookup, its warnings naming the venue", function()
	local h = start()
	h.pump()
	h.tick()
	local asks = h.trackAsks
	h.pump()
	eq(h.trackAsks, asks, "off: the lock asks the source for no track")
	-- no Track for the key: with a switch on the grid asks for it, and warns once
	publish(h, { [ClubLifeNames.Attr.ShowBeatDancers] = true })
	h.noBeatTrack = true
	h.pump()
	check(h.trackAsks > asks, "on: the grid asks")
	local said = 0
	for _, w in h.warnings do
		if string.find(w, VENUE.Id, 1, true) ~= nil and string.find(w, "shared beat", 1, true) ~= nil then
			said += 1
		end
	end
	eq(said, 1, "one warning, naming the venue: " .. table.concat(h.warnings, "; "))
end)

-- a crowd stadium running: the arrivals' first bodies on their spots
local function crowdUp(o: any?): any
	local opts: any = if o ~= nil then o else {}
	opts.crowd = true
	local h = start(opts)
	h.pump()
	-- CrowdFlow's first step only starts its clock
	h.tickAt(0)
	h.tickAt(1 / VENUE.Crowd.ArriveRate)
	check(#h.spawned > 0, "an arrival")
	h.arrive = true
	h.pump()
	h.arrive = false
	return h
end

test("with the crowd alone the music tick runs and a dancer dances through the controller", function()
	local h = crowdUp({ noDjs = true })
	local npc = h.spawned[1]
	eq(h.crowd.npcs[1], npc, "on the controller's list")
	check(npc.action ~= nil, "it dances")
	check(table.find(CL.Dances, npc.club.name) ~= nil, "a move of Dances")
	eq(npc.align.Enabled, true, "its facing held")
	eq(npc.humanoid.AutoRotate, false, "no turning of its own")
	check(string.find(npc.name, "#", 1, true) ~= nil, "a unique name: " .. npc.name)
	table.insert(h.events, { kind = PEAK_KIND, time = 1, major = false })
	h.tick()
	eq(#h.cues, 1, "the music tick fired the signal")
	eq(#h.warnings, 0, "no warning: " .. table.concat(h.warnings, "; "))
end)

test("a dancer that leaves goes off the moves as it walks, and the controller's list when it is gone", function()
	local h = crowdUp({ noDjs = true })
	local npc = h.spawned[1]
	h.level = Kit.ShowCrowd.Level.Off
	h.levelChanged()
	h.tickAt(2 / VENUE.Crowd.ArriveRate)
	h.tickAt(2 / VENUE.Crowd.ArriveRate + 1 / VENUE.Crowd.LeaveRate)
	h.pump()
	eq(npc.club.stint, nil, "the stint over as it walks")
	eq(npc.action, nil, "no move on the way out")
	eq(npc.align.Enabled, false, "its facing let go")
	h.arrive = true
	for _ = 1, PUMPS do
		h.pump()
	end
	h.arrive = false
	eq(npc.model.destroyed, true, "retired")
	h.pump()
	eq(table.find(h.crowd.npcs, npc), nil, "off the list")
end)

test(
	"a dancer stands unanchored on a spot it holds in Claims, facing the stage, and Crowd.DriftRoom bounds its drift",
	function()
		local h = crowdUp({ noDjs = true })
		local npc = h.spawned[1]
		eq(npc.root.Anchored, false, "a player's body can move it")
		eq(npc.spot, 1, "the spot nearest the stage")
		eq(npc.humanoid.WalkSpeed, CL.DriftSpeed, "drift speed")
		eq(Claims.owner(h.venue.keys.pit(1)), npc, "held in Claims")
		local dancers = h.dancers()
		eq(#npc.area.points, VenueFloor.span(dancers, VENUE.Crowd.DriftRoom, #npc.area.spots), "its drift's points")
		check(#npc.area.points < #npc.area.spots, "far fewer than the floor's")
	end
)

test("a drift due takes another free spot within DriftReach, off the first, through the shared rule", function()
	local h = crowdUp({ noDjs = true })
	-- the level's whole crowd in: a drift needs room near it, which a span of a dancer or two has none of
	local at0 = 1 / VENUE.Crowd.ArriveRate
	h.arrive = true
	for i = 2, 2 * VENUE.Crowd.Counts.Low do
		h.tickAt(i * at0)
	end
	h.arrive = false
	eq(h.dancers(), VENUE.Crowd.Counts.Low, "the crowd in")
	local npc = h.spawned[1]
	local before = npc.spot
	local goal = npc.area.spots[before]
	-- past its gap, within its stint, with room for it: DriftGap's end is under DanceTime's start
	h.tickAt(os.clock() + CL.DriftGap[2] + 1)
	h.pump()
	check(npc.spot ~= before, "it drifted")
	check(Claims.owner(h.venue.keys.pit(before)) ~= npc, "the old spot given up")
	eq(Claims.owner(h.venue.keys.pit(npc.spot)), npc, "the new one held")
	local at = npc.area.spots[npc.spot]
	local d = (at - goal).Magnitude
	check(d >= CL.DriftReach[1] and d <= CL.DriftReach[2], "a drift's reach: " .. d)
	eq(npc.humanoid.movedTo, at, "walks to it")
end)

test(
	"pushed off the floor's reach a dancer walks back through NpcWalk, npc.walking keeping a removal off it",
	function()
		local h = crowdUp({ noDjs = true })
		local npc = h.spawned[1]
		local goal = npc.area.spots[npc.spot]
		npc.root.Position = goal + V3.new(CL.WalkBackReach + 1, 0, 0)
		h.tick()
		eq(#h.walkBacks, 1, "walking back")
		eq(h.walkBacks[1].goal, goal, "to its spot")
		eq(npc.walking, true, "walking")
		h.tick()
		eq(#h.walkBacks, 1, "unticked meanwhile")
		h.stop()
		eq(npc.model.destroyed, nil, "its walk first")
		h.arrive = true
		h.pump()
		eq(npc.walking, false, "ended")
		h.pump()
		eq(npc.model.destroyed, true, "then gone")
		eq(npc.club.stint, nil, "the stint over")
	end
)

test("a peak drop: its stick holders throw through ClubThrow, toward the floor's centre, by the shared rule", function()
	local h = crowdUp({ noDjs = true })
	-- the fake model finds a "stick" in every hand: every dancer on a spot holds one. The controller's own moment on the
	-- peak draws its lag from the place's Random: off here, the crowd's throw is this test's
	h.crowd.cue = function() end
	table.insert(h.events, { kind = PEAK_KIND, time = 1, major = true })
	h.tick()
	eq(h.cues[1].peak, true, "the signal's cue")
	check(#h.throws >= 1, "a throw")
	local Config = require("../ClubThrowConfig")
	check(#h.throws <= Config.NpcThrows.max, "no more than the rule's")
	eq(h.throws[1].model, h.spawned[1].model, "a dancer's")
	check(h.throws[1].aim.Y > 0, "rising")
	table.clear(h.throws)
	table.insert(h.events, { kind = PEAK_KIND, time = 2, major = false })
	h.tick()
	eq(#h.throws, 0, "a drop that is no peak throws nothing")
end)

test("a stop retires the dancers and ends their sticks' stints", function()
	local h = crowdUp({ noDjs = true })
	local npc = h.spawned[1]
	h.stop()
	eq(npc.club.stint, nil, "the stint over")
	eq(npc.model.destroyed, true, "removed")
end)

test("a stop during a swap walk ends it, and nothing moves after", function()
	local h = start()
	h.pump()
	h.tick()
	local coming = h.bodies[VENUE.Djs.Cast.Hype[VENUE.Djs.OnStage]]
	h.left = 0
	h.tick()
	h.frame(2)
	h.frame(1)
	local at = coming.root.Position
	h.stop()
	eq(h.heartbeat, nil, "the frame disconnected")
	eq(h.doorAttrs[h.DOOR.HoldOpen], nil, "the door let go")
	h.frame(1)
	eq(coming.root.Position, at, "it stays")
end)

test("a door not found is warned once and the swap still walks", function()
	local h = start({ noDoor = true })
	h.pump()
	h.tick()
	local found = 0
	for _, w in h.warnings do
		if string.find(w, "door leaf", 1, true) ~= nil then
			found += 1
		end
	end
	eq(found, 1, "one warning")
	local coming = h.bodies[VENUE.Djs.Cast.Hype[VENUE.Djs.OnStage]]
	local spot = coming.root.Position
	h.left = 0
	h.tick()
	h.frame(1)
	check(moved(h, coming, spot), "it set off")
end)

-- the house hold's spot (VenueDjs.HoldSpot): the player's stand, room made at stands 2 and 3, the tests' own step back
local HOLD_SPOT = table.freeze({ stand = 2, room = table.freeze({ 2, 3 }), back = 1.5 })
local DECK_KEY = "DeckTrack" -- the deck's track on air, a key of the tests' own
-- a deck's Playing on air at pos (DeckPlaying's shape)
local function onAir(pos: number): any
	return { key = DECK_KEY, pos = pos, now = 0, paused = false, length = 100, start = -pos, nextStart = nil }
end

test("a hold: the DJs dance the drop and say no line, the stage shows the player's stand at the main set", function()
	local h = start()
	h.pump()
	h.tick()
	h.handle.hold(true, function(): any
		return onAir(0)
	end, HOLD_SPOT)
	h.landAll()
	local ATTR = Kit.ShowVenueAttr
	eq(h.configAttrs[ATTR.DjSet], VENUE_SETS[1].Set, "the main set's plan number")
	eq(h.configAttrs[ATTR.DjStand], HOLD_SPOT.stand, "the player's stand")
	local npc = h.bodies[HYPE[1]]
	local loaded = #npc.animator.tracks
	table.insert(h.events, DROP)
	h.tick()
	h.frame(0)
	eq(#h.said, 0, "no line while held")
	eq(#npc.animator.tracks, loaded + 1, "the drop move still plays")
	h.track += 1
	h.tick()
	eq(h.configAttrs[ATTR.DjStand], HOLD_SPOT.stand, "the zone player's change is not on air: the stage holds")
	h.handle.hold(false)
	h.tick() -- the zone player on air again: the next play
	h.landAll()
	h.tick()
	table.insert(h.events, DROP)
	h.tick()
	h.frame(0)
	check(#h.said > 0, "the lines come back after the hold")
	eq(#h.warnings, 0, "no warning: " .. table.concat(h.warnings, "; "))
end)

test("a hold's music on air: the drops follow the source's track, nothing while it gives none", function()
	local h = start()
	h.pump()
	h.tick()
	local air: any = nil
	h.handle.hold(true, function(): any
		return air
	end, HOLD_SPOT)
	h.landAll()
	local asks, cues = h.trackAsks, #h.cues
	h.tick()
	eq(h.trackAsks, asks, "no beat while the source gives nothing, never the zone player's")
	air = onAir(10)
	table.insert(h.events, DROP)
	h.tick()
	eq(#h.cues, cues + 1, "the drop fires")
	eq(h.cues[#h.cues].track, DECK_KEY, "on the deck's track")
	h.handle.hold(false)
	h.tick()
	eq(h.cues[#h.cues].track, DECK_KEY, "no new drop yet")
	table.insert(h.events, DROP)
	h.tick()
	eq(h.cues[#h.cues].track, h.key(), "the zone player's track again")
end)

test(
	"a hold's deck jumping back keeps the player on air, its mix's end retimed (catches a hot cue read as a new track)",
	function()
		local h = start()
		h.pump()
		h.tick()
		local on, mixEnd = CL.Client.DjOnAir, CL.Client.DjMixEnd
		local air: any = onAir(60)
		h.handle.hold(true, function(): any
			return air
		end, HOLD_SPOT)
		h.landAll()
		h.mixSeconds = 32
		h.tick()
		local player, ended = h.configAttrs[on], h.configAttrs[mixEnd]
		eq(ended, -60 + 32, "the deck's mix's end, its start plus swapAt's seconds")
		air = onAir(12) -- a hot cue, a CUE return or a loop wrap: the same track, back past the seek jump
		h.tick()
		eq(h.configAttrs[on], player, "the same player on air")
		eq(h.configAttrs[mixEnd], -12 + 32, "the mix's end at the deck's moved start, for DjGear's timing")
		air = table.clone(onAir(0))
		air.key = DECK_KEY .. "Next"
		h.tick()
		check(h.configAttrs[on] ~= player, "a new track on the deck swaps the player")
		eq(h.configAttrs[mixEnd], 32, "and publishes its own mix's end")
		eq(#h.warnings, 0, "no warning: " .. table.concat(h.warnings, "; "))
	end
)

test("a hold naming no music on air is warned once, and the beat stays the zone player's", function()
	local h = start()
	h.pump()
	h.tick()
	h.handle.hold(true, nil, HOLD_SPOT)
	table.insert(h.events, DROP)
	h.tick()
	eq(h.cues[#h.cues].track, h.key(), "the zone player's track")
	local found = 0
	for _, line in h.warnings do
		if string.find(line, "no music on air", 1, true) ~= nil then
			found += 1
		end
	end
	eq(found, 1, "warned once")
end)

test("a player's hand steps the room's DJs back by the stage's step; the release puts them back", function()
	local h = start()
	h.pump()
	h.tick()
	-- the hold as VenueHoldWire wires it: VenueHold over the stage's handle, with MixVenues.Stage's spot
	local Stage = MixVenues.Stage
	local hand = VenueHold.new({
		hold = h.handle.hold,
		source = function(): any
			return onAir(0)
		end,
		spot = { stand = Stage.Stands[1], room = Stage.Stands, back = Stage.NpcStepBackStuds },
		lit = Stage.Stands,
		stands = function() end,
		encode = MixShowStands.encode,
	})
	local function feetOf(npc: any): any
		return npc.root.Position - V3.new(0, h.NpcBody.rootHeight(npc), 0)
	end
	local stood: { [any]: any } = {}
	for _, npc in h.bodies do
		stood[npc] = feetOf(npc)
	end
	hand.handed(true)
	h.landAll()
	local stepped = 0
	for npc, feet in stood do
		local moved = flatApart(feetOf(npc), feet)
		if math.abs(moved - Stage.NpcStepBackStuds) < CLOSE then
			stepped += 1
		else
			eq(moved, 0, "a DJ at a stand the hold makes no room at stays on it")
		end
	end
	eq(stepped, #Stage.Stands, "the DJs at the room's stands stand the step back")
	hand.handed(false)
	h.landAll()
	for npc, feet in stood do
		eq(flatApart(feetOf(npc), feet), 0, "at the release each DJ is back on its stand")
	end
	eq(#h.warnings, 0, "no warning: " .. table.concat(h.warnings, "; "))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
