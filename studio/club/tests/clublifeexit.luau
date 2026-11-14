--!strict
-- Offline tests of the club's door on the way out and in (studio/club/ClubLifeExit.luau, studio/club/ClubLifeDoors.luau): the
-- real modules, DoorHold, Kit.Npc.Doors and BuildNames, with a fake door and walks that end when a test lets them. A walk
-- out holds the door before its path through and lets go after; overlapping walkers keep it open until the last; the way in
-- holds it and a walk in the club does not; a B2B DJ's trip (studio/club/ClubLifeTrip.luau) holds it for its door legs alone;
-- the house's writes of HoldOpen and a door that isn't there. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/clublifeexit.luau kit studio/npc/tests/kit.luau studio/club/ClubLifeExit.luau studio/club/ClubLifeDoors.luau studio/club/ClubLifeTrip.luau
-- The Luau command line can't give a required module globals (studio/npc/tests/kit.luau), so the modules come in as text and
-- load here behind a fake environment; task.wait is a clock the tests pump.
local kitSrc, stubsHostSrc, exitSrc, doorsSrc, tripSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local B2B = require("../B2B")
local BuildNames = require("../../build/BuildNames")
local ClubLifeNames = require("../ClubLifeNames")
local ClubLifeRules = require("../ClubLifeRules")
local DoorHold = require("../DoorHold")
local FrontRow = require("../ClubLifeFrontRow")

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

local DOOR = BuildNames.Doors.Attr
local NAME, ZONE = "", Kit.ClubLife.SoundZone
for name, venue in Kit.Npc.Doors do
	if venue == ZONE then
		NAME = name
	end
end
local SWING = 2
local READY = SWING + Kit.Npc.DoorSettle
-- a route of walked points: the lift front, the door's outside, the vestibule, the DJ's front, one more
local VESTIBULE, ROUTE_POINTS = 3, 5

-- a point: only added to and scaled by the module
local function point(): any
	return setmetatable({}, {
		__add = function(a: any): any
			return a
		end,
		__mul = function(a: any): any
			return a
		end,
	})
end

local function fakeDoor(): any
	local attrs: { [string]: any } = { [DOOR.SwingTime] = SWING }
	local listeners: { () -> () } = {}
	local door: any = { Parent = {}, attrs = attrs }
	function door.GetAttribute(_: any, key: string): any
		return attrs[key]
	end
	function door.SetAttribute(_: any, key: string, value: any)
		attrs[key] = value
		if key == DOOR.HoldOpen then
			attrs[DOOR.Open] = value
			for _, fn in table.clone(listeners) do
				fn()
			end
		end
	end
	function door.GetAttributeChangedSignal(_: any, key: string): any
		eq(key, DOOR.HoldOpen, "the signal listened to")
		return {
			Connect = function(_: any, fn: () -> ()): any
				table.insert(listeners, fn)
				return {
					Disconnect = function() end,
				}
			end,
		}
	end
	return door
end

local function harness(found: boolean?): any
	local h: any = { now = 0, sleepers = {}, walks = {}, warnings = {}, log = {}, door = fakeDoor(), sets = {} }
	local function note(s: string)
		table.insert(h.log, s)
	end
	local building = {
		FindFirstChild = function(_: any, name: string, deep: boolean): any
			check(deep, "looked for through the Building")
			return if name == NAME and found ~= false then h.door else nil
		end,
	}
	h.life = { alive = true, held = {} }
	local deps = {
		Kit = Kit,
		BuildNames = BuildNames,
		LifeState = h.life,
		B2B = B2B,
		NpcBody = {
			setAction = function() end,
			loadTrack = function(): any
				return nil
			end,
			facing = function(): any
				return {}
			end,
		},
		NpcWalk = {
			walkTo = function(npc: any): (boolean, string?)
				note("walk " .. npc.name .. " held " .. tostring(h.door.attrs[DOOR.HoldOpen]))
				h.walks[npc.name] = coroutine.running()
				return coroutine.yield()
			end,
			setOnto = function(npc: any)
				note("set " .. npc.name)
			end,
		},
		Claims = {
			releaseAll = function() end,
		},
		EarlyDjs = {},
		GuestSet = {},
	}
	local env: any = {
		type = type,
		table = table,
		math = math,
		tostring = tostring,
		pcall = pcall,
		error = error,
		setmetatable = setmetatable,
		os = {
			clock = function(): number
				return h.now
			end,
		},
		task = {
			wait = function(seconds: number)
				note("wait " .. seconds)
				table.insert(h.sleepers, { at = h.now + seconds, co = coroutine.running() })
				coroutine.yield()
			end,
		},
		warn = function(message: string)
			table.insert(h.warnings, message)
		end,
		OverlapParams = {
			new = function(): any
				return {}
			end,
		},
		Enum = { RaycastFilterType = { Include = 0 }, AnimationPriority = { Action = 0 } },
		Vector3 = { new = point },
		workspace = {
			GetPartBoundsInRadius = function(): any
				return {}
			end,
		},
	}
	local function load(src: string, name: string, requires: { [string]: any }): any
		env.require = function(m: any): any
			return assert(requires[m], name .. " requires an unknown module: " .. tostring(m))
		end
		local chunk, err = loadstring(src, name)
		assert(chunk ~= nil, tostring(err))
		setfenv(chunk, env)
		return chunk()
	end
	local doors = load(doorsSrc, "ClubLifeDoors", {
		["./ClubLifeDeps"] = deps,
		["./ClubLifeNames"] = ClubLifeNames,
		["./ClubLifeState"] = {},
		["./ClubLifeRules"] = ClubLifeRules,
		["./DoorHold"] = DoorHold,
	})
	h.doors = doors
	h.exit = load(exitSrc, "ClubLifeExit", {
		["./ClubLifeDeps"] = deps,
		["./ClubLifeState"] = {},
		["./ClubLifeSpots"] = {
			enter = function() end,
		},
		["./ClubLifeSight"] = {
			unseen = function(): boolean
				return true
			end,
		},
		["./ClubLifeFrontRow"] = FrontRow,
		["./ClubLifeDoors"] = doors,
	})
	h.trip = load(tripSrc, "ClubLifeTrip", {
		["./ClubLifeDeps"] = deps,
		["./ClubLifeNames"] = ClubLifeNames,
		["./ClubLifeState"] = {},
		["./ClubLifeRules"] = ClubLifeRules,
		["./ClubLifeSpots"] = {
			spawnNpc = function(_: any, key: string): any
				return h.npc(key)
			end,
			enter = function() end,
		},
		["./ClubLifeDj"] = {},
		["./ClubLifeBooth"] = {},
		["./ClubLifeCast"] = {},
		["./ClubLifeSight"] = {
			unseen = function(): boolean
				return true
			end,
		},
		["./ClubLifeDoors"] = doors,
		-- the clients' play off: the trip's gestures are the server's tracks
		["./ClubAnim"] = {
			on = function(): boolean
				return false
			end,
		},
	})
	h.S = {
		venue = { id = "eclipse", zone = ZONE },
		dalbit = {
			FindFirstChild = function(_: any, name: string): any
				eq(name, ClubLifeNames.Inst.Building, "the Building")
				return building
			end,
		},
		connections = {},
		warned = {},
		heldDoors = {},
		npcs = {},
		cfg = { FloorExclude = {} },
		eventOn = false,
		kinds = {},
		benched = {},
		early = {},
		djs = {},
		gapLegs = {},
		trips = {},
		bodies = {},
		tripSide = {},
		geo = {
			Route = { Vestibule = VESTIBULE, Front = VESTIBULE + 1, Handover = ROUTE_POINTS },
			liftDoor = { 0, 0, 10, 0 },
			route = function(): any
				local route = {}
				for _ = 1, ROUTE_POINTS do
					table.insert(route, { walk = true })
				end
				return route
			end,
			routeFeet = point,
			worldDir = point,
		},
	}
	function h.npc(name: string): any
		return {
			name = name,
			model = {
				Parent = {},
				IsDescendantOf = function(): boolean
					return false
				end,
				Destroy = function() end,
			},
		}
	end
	-- npc sets off out, in its own thread
	function h.out(npc: any)
		coroutine.wrap(function()
			h.exit.walkOut(h.S, npc, function(): boolean
				return false
			end)
			note("out " .. npc.name)
		end)()
	end
	-- seconds pass: the waits due end, in time order
	function h.pass(seconds: number)
		h.now += seconds
		local due = {}
		for i = #h.sleepers, 1, -1 do
			if h.sleepers[i].at <= h.now then
				table.insert(due, table.remove(h.sleepers, i))
			end
		end
		for _, s in due do
			coroutine.resume(s.co)
		end
	end
	-- npc's walk ends
	function h.land(npc: any, ok: boolean?, why: string?)
		local co = h.walks[npc.name]
		assert(co ~= nil, npc.name .. " is walking")
		h.walks[npc.name] = nil
		coroutine.resume(co, ok ~= false, why)
	end
	function h.has(s: string): boolean
		return table.find(h.log, s) ~= nil
	end
	function h.held(): any
		return h.door.attrs[DOOR.HoldOpen]
	end
	return h
end

test("a leaver holds the door, waits for its swing and settle, walks, and lets go after", function()
	local h = harness()
	local a = h.npc("a")
	h.out(a)
	eq(h.held(), true, "held as it sets off")
	eq(h.log[1], "wait " .. READY, "the swing and the settle first")
	eq(h.walks.a, nil, "no path yet")
	h.pass(READY)
	eq(h.log[2], "walk a held true", "then its path, the door held")
	eq(a.outside, true, "it is outside")
	h.land(a)
	eq(h.held(), nil, "let go after")
	check(h.has("out a"), "it is out")
	eq(#h.warnings, 0, "no warning: " .. table.concat(h.warnings, "; "))
end)

test("two overlapping leavers keep it open until the last, and the second waits out only what is left", function()
	local h = harness()
	local a, b = h.npc("a"), h.npc("b")
	h.out(a)
	h.pass(1)
	h.out(b)
	check(h.has("wait " .. READY - 1), "the second waits out the swing's rest")
	h.pass(READY - 1)
	check(h.walks.a ~= nil and h.walks.b ~= nil, "both walk")
	h.land(a)
	eq(h.held(), true, "the other still holds it")
	h.land(b)
	eq(h.held(), nil, "let go by the last")
end)

test("a door already open and settled is walked through at once", function()
	local h = harness()
	h.door.attrs[DOOR.Open] = true
	local a = h.npc("a")
	h.out(a)
	eq(h.log[1], "walk a held true", "no wait")
	h.land(a)
end)

test("a leaver stuck behind the door is set onto the lift front, warned, and lets go", function()
	local h = harness()
	local a = h.npc("a")
	h.out(a)
	h.pass(READY)
	h.land(a, false, "NoPath")
	check(h.has("set a"), "set onto the front")
	eq(#h.warnings, 1, "warned")
	check(string.find(h.warnings[1], "NoPath", 1, true) ~= nil, "with the reason: " .. h.warnings[1])
	eq(h.held(), nil, "let go")
end)

test("a body outside walks in through a hold; once in, its walks leave the door alone", function()
	local h = harness()
	local a = h.npc("a")
	a.outside = true
	local walked = 0
	local co
	coroutine.wrap(function()
		co = coroutine.running()
		h.exit.through(h.S, a, function(): boolean
			walked += 1
			return coroutine.yield()
		end)
	end)()
	eq(h.held(), true, "held on the way in")
	eq(walked, 0, "the swing first")
	h.pass(READY)
	eq(walked, 1, "then the walk")
	coroutine.resume(co, false)
	eq(h.held(), nil, "let go")
	eq(a.outside, true, "short of its spot it is still outside")
	coroutine.wrap(function()
		co = coroutine.running()
		h.exit.through(h.S, a, function(): boolean
			return coroutine.yield()
		end)
	end)()
	eq(h.held(), true, "the next try holds it again")
	h.pass(READY)
	coroutine.resume(co, true)
	eq(a.outside, nil, "in")
	h.exit.through(h.S, a, function(): boolean
		walked += 1
		return true
	end)
	eq(walked, 2, "a walk in the club goes at once")
	eq(h.held(), nil, "with the door left alone")
end)

test("a B2B DJ's trip holds the door for its door legs alone, in and out", function()
	local h = harness()
	h.S.eventOn = true
	local dj = "dj"
	local ended = false
	coroutine.wrap(function()
		h.trip.trip(h.S, dj, 1)
		ended = true
	end)()
	local npc = { name = dj }
	local function walkHeld(what: string): any
		local line = h.log[#h.log]
		check(string.find(line, "walk " .. dj, 1, true) == 1, what .. " is a walk: " .. line)
		return h.held()
	end
	eq(walkHeld("the lift front to the door"), nil, "not held on the way to the door")
	h.land(npc)
	eq(h.log[#h.log], "wait " .. READY, "the swing and the settle before the door leg")
	eq(h.walks[dj], nil, "no path yet")
	h.pass(READY)
	eq(walkHeld("the door leg in"), true, "held for the door leg in")
	h.land(npc)
	eq(walkHeld("the vestibule to the front"), nil, "let go past the door")
	h.S.eventOn = false
	h.land(npc)
	eq(walkHeld("the front back to the vestibule"), nil, "not held in the club")
	h.land(npc)
	eq(h.log[#h.log], "wait " .. READY, "the swing and the settle on the way out")
	h.pass(READY)
	eq(walkHeld("the door leg out"), true, "held for the door leg out")
	h.land(npc)
	eq(walkHeld("the door to the lift front"), nil, "let go past the door")
	h.land(npc)
	eq(ended, true, "the trip is over at the lift front")
	eq(#h.warnings, 0, "no warning: " .. table.concat(h.warnings, "; "))
end)

test("the house clearing a door held here is set again; letting go leaves a door the house holds", function()
	local h = harness()
	local a = h.npc("a")
	h.out(a)
	h.door:SetAttribute(DOOR.HoldOpen, nil)
	eq(h.held(), true, "set again while a walker here holds it")
	h.life.held[h.door] = true
	h.pass(READY)
	h.land(a)
	eq(h.held(), true, "the house's walk still has it")
	h.life.held[h.door] = nil
	h.door:SetAttribute(DOOR.HoldOpen, nil)
	eq(h.held(), nil, "the house lets it go, with no walker here")
end)

test("a stop lets a held door go", function()
	local h = harness()
	h.out(h.npc("a"))
	h.doors.stop(h.S)
	eq(h.held(), nil, "let go")
end)

test("a door not in the Building is warned once, and the walks go unheld", function()
	local h = harness(false)
	local a, b = h.npc("a"), h.npc("b")
	h.out(a)
	h.out(b)
	eq(h.log[1], "walk a held nil", "walked at once, unheld")
	eq(#h.warnings, 1, "warned once: " .. table.concat(h.warnings, "; "))
	check(string.find(h.warnings[1], "ClubLifeDoors", 1, true) ~= nil, "names the module")
	h.land(a)
	h.land(b)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
