--!strict
-- Offline tests of the stadium DJs' acts in VenueStage (studio/club/VenueStage.luau): the real VenueStage, NpcBody,
-- VenueDjs, VenueRun, VenueGeometry and ClubLifeVenue over the real Kit.ShowVenues.hanmadang, SeoulPlan and DJ looks,
-- every Roblox call a fake. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/venuestage.luau kit studio/npc/tests/kit.luau studio/club/VenueStage.luau studio/npc/NpcBody.luau
-- The Luau command line can't give a required module globals (studio/npc/tests/kit.luau), so VenueStage and NpcBody come
-- in as text and load here behind a fake environment; `task` is a scheduler the tests pump, the walks are NpcWalk's
-- fake (they end when a test lets them, or when their keep answers false), and the music is the tests' own: a track
-- number and a queue of drops read on each tick of VenueSignals' fake clock.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc, stageSrc, bodySrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local ClubLifeNames = require("../ClubLifeNames")
local ClubLifeVenue = require("../ClubLifeVenue")
local ClubNames = require("../client/ClubNames")
local ClubSpots = require("../../npc/ClubSpots")
local ClubWarn = require("../client/ClubWarn")
local KeyedRandom = require("../client/Show/KeyedRandom")
local NpcDrive = require("../../npc/NpcDrive")
local SeoulLookData = require("../SeoulLookData")
local SeoulPlan = require("../../context/SeoulPlan")
local VenueCrowd = require("../VenueCrowd")
local VenueDjs = require("../VenueDjs")
local VenueGeometry = require("../VenueGeometry")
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
local VENUE = Kit.ShowVenues.hanmadang
local HEADLINER: string = VENUE.Djs.Cast.Headliner
-- the hype DJs on stage: the cast's first OnStage less the headliner
local HYPE: { string } = table.move(VENUE.Djs.Cast.Hype, 1, VENUE.Djs.OnStage - 1, 1, {})
local DROP_MOVE: string = VENUE.Djs.DropMove
local DROP = "drop" -- the fake beat's drop event
local PUMPS = 4 -- scheduler rounds that let every waiting thread go on as far as it can
local NO_MOVE = "NoSuchMove" -- a move name Kit does not have
local LIST = 1 -- the venue's list the tracks are read from
local LAND_ROUNDS = 100 -- pumps a walk is given to finish

-- ---------------------------------------------------------------- Roblox fakes
local V3: any = {}
function V3.new(x: number?, y: number?, z: number?): any
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__index = function(v: any, k: string): any
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	end
	return rawget(V3, k)
end
V3.__add = function(a: any, b: any): any
	return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a: any, b: any): any
	return V3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end

local FRAME: any = {}
FRAME.__index = FRAME
FRAME.__add = function(cf: any, v: any): any
	return setmetatable({ Position = cf.Position + v }, FRAME)
end
local function frameAt(p: any): any
	return setmetatable({ Position = p }, FRAME)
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

-- a look's character, as ClubLooks.build gives it
local function buildBody(): any
	local animator = newAnimator()
	local humanoid: any = { HipHeight = 2, Sit = false, WalkSpeed = 0 }
	function humanoid.FindFirstChildOfClass(): any
		return animator
	end
	function humanoid.SetStateEnabled() end
	local root: any = {
		Position = V3.new(),
		Size = V3.new(2, 2, 1),
		Anchored = false,
		AssemblyLinearVelocity = V3.new(),
	}
	function root.SetNetworkOwner() end
	local model = newInstance()
	function model.ScaleTo() end
	function model.FindFirstChildOfClass(): any
		return humanoid
	end
	function model.FindFirstChild(): any
		return root
	end
	function model.GetDescendants(): { any }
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
		walkers = 0,
		halted = 0,
		arrive = false,
		waiting = {},
		Enum = enumProxy("Enum"),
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
	function h.tick()
		local tickers: { any } = table.clone(h.tickers)
		for _, fn in tickers do
			fn(0)
		end
		h.pump()
	end

	local club: any = table.clone(CL)
	if o.noDjLoops == true then
		club.Anim = table.clone(CL.Anim)
		for _, name in CL.DjLoops do
			club.Anim[name] = nil
		end
	end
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
	function context.FindFirstChild(): any
		return module
	end
	local serverStorage = newInstance()
	function serverStorage.FindFirstChild(): any
		return context
	end
	local workspaceFake = newInstance()
	function workspaceFake.FindFirstChild(): any
		return nil
	end
	function workspaceFake.WaitForChild(): any
		return newInstance()
	end

	local env: any = {
		-- the standard library the two modules read
		math = math,
		string = string,
		table = table,
		pcall = pcall,
		tostring = tostring,
		type = type,
		game = {
			GetService = function(): any
				return serverStorage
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
			end
			return assert(requires[m], name .. " requires an unknown module: " .. tostring(m))
		end
		local chunk, err = loadstring(src, name)
		assert(chunk ~= nil, tostring(err))
		setfenv(chunk, env)
		return chunk()
	end

	local NpcBody = load(bodySrc, "NpcBody", { ["./NpcDrive"] = NpcDrive })
	local bodyView = table.clone(NpcBody)
	function bodyView.spawn(look: any, build: any, cfg: any): (any, any)
		local npc, err = NpcBody.spawn(look, build, cfg)
		if npc ~= nil then
			h.bodies[look.name] = npc
		end
		return npc, err
	end
	h.NpcBody = NpcBody

	local deps = {
		Kit = kitView,
		NpcBody = bodyView,
		NpcWalk = {
			walkTo = function(
				npc: any,
				_goal: any,
				_reach: any,
				_through: any,
				_points: any,
				keep: any
			): (boolean, string?)
				h.walkers += 1
				while true do
					taskFake.wait()
					if keep ~= nil and not keep() then
						h.walkers -= 1
						h.halted += 1
						return false, "Halted"
					end
					NpcBody.animate(npc)
					if h.arrive then
						h.walkers -= 1
						return true
					end
				end
			end,
		},
		ClubLooks = { build = buildBody },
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
			isDrop = function(e: string): boolean
				return e == DROP
			end,
		},
		KeyedRandom = KeyedRandom,
		ClubWarn = ClubWarn,
		VenueCrowdRules = {},
		VenueNames = VenueNames,
		ClubNames = ClubNames,
		ClubSpots = ClubSpots,
		TrackData = {},
		sourceFor = function(): any
			return {
				track = function(): any
					return {}
				end,
			}
		end,
	}
	local Stage = load(stageSrc, "VenueStage", {
		["./ClubLifeDeps"] = deps,
		["./ClubLifeNames"] = ClubLifeNames,
		["./ClubLifeVenue"] = ClubLifeVenue,
		["./ClubLifeMusic"] = {
			playerOf = function(_: any, venue: any): any
				h.venue = venue
				return venue
			end,
			playingOf = function(): any
				return { key = h.venue.lists[LIST][h.track], pos = 0, now = 0, paused = false }
			end,
		},
		["./VenueCrowd"] = VenueCrowd,
		["./VenueDjs"] = VenueDjs,
		["./VenueGeometry"] = VenueGeometry,
		["./VenueLooks"] = {
			list = function(): any
				return SeoulLookData.DJ_LOOKS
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
		},
	})

	local entry: any = table.clone(VENUE)
	entry.Crowd = table.clone(VENUE.Crowd)
	entry.Crowd.Runner = false
	if o.dropMove ~= nil then
		entry.Djs = table.clone(VENUE.Djs)
		entry.Djs.DropMove = o.dropMove
	end
	local destroying: any = nil
	local owner: any = {
		Parent = newInstance(),
		Destroying = {
			Connect = function(_: any, fn: any): any
				destroying = fn
				return { Disconnect = function() end }
			end,
		},
	}
	function h.stop()
		destroying()
		h.pump()
	end
	Stage.start(owner, entry)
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
		out["rbxassetid://" .. id] = true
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

-- the next track that sends the headliner walking
local function walkOn(h: any)
	local walkers = h.walkers
	for _ = 1, #h.venue.lists[LIST] do
		h.track += 1
		h.tick()
		if h.walkers > walkers or h.halted > 0 then
			return
		end
	end
	error("no track change moved the headliner")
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

test("a walk clears the act and the same track starts again on arrival", function()
	local h = start()
	h.pump()
	h.tick()
	local npc = h.bodies[HEADLINER]
	local track, loaded = npc.action, #npc.animator.tracks
	walkOn(h)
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
	eq(drop.id, "rbxassetid://" .. CL.Anim[DROP_MOVE], "the venue's drop move")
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
