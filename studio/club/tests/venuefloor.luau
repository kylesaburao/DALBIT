--!strict
-- Offline tests of a show venue's crowd on its floor (studio/club/VenueFloor.luau): the drift's span, the bodies' spots in
-- the real Claims, their walks in and out on fakes. Run from the repo root:
--     luau studio/club/tests/venuefloor.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the
-- tests' own. Left for Play: the real walks on the stadium floor.
local Claims = require("../../npc/Claims")
local VenueFloor = require("../VenueFloor")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	Claims.reset()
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

local ROOM = 1.5
local SPOTS = 20

local function keyOf(i: number): string
	return "spot" .. i
end

local function setUp(): any
	local h: any = { walks = {}, threads = {}, warned = {}, arrived = {}, left = {}, set = {}, other = nil, ok = true }
	local spots = {}
	for i = 1, SPOTS do
		table.insert(spots, { x = i, y = 2 * i, z = 0 })
	end
	h.spots = spots
	h.floor = VenueFloor.new({
		spots = spots,
		world = function(p: any): any
			return { X = p.x, Y = p.z, Z = -p.y, plan = p }
		end,
		key = keyOf,
		room = ROOM,
		claims = Claims,
		release = function(npc: any)
			Claims.release(keyOf(npc.spot), npc)
			npc.spot = nil
		end,
		body = function(_: number, _at: any, onIn: any, prepare: any): any
			local npc: any = { entered = true, model = { Parent = "folder" } }
			function npc.model.Destroy(self: any)
				self.Parent = nil
				self.destroyed = true
			end
			prepare(npc)
			h.onIn = onIn
			return npc
		end,
		dance = {
			named = function(npc: any, arrival: number)
				npc.arrival = arrival
			end,
			entered = function() end,
			arrived = function(npc: any)
				table.insert(h.arrived, npc)
			end,
			left = function(npc: any)
				table.insert(h.left, npc)
			end,
			freeSpot = function(): number?
				return h.other
			end,
		},
		walkTo = function(npc: any, feet: any): boolean
			table.insert(h.walks, { npc = npc, feet = feet })
			coroutine.yield()
			return h.ok
		end,
		setOnto = function(npc: any, feet: any)
			table.insert(h.set, { npc = npc, feet = feet })
		end,
		setAction = function(npc: any)
			npc.action = nil
		end,
		spawn = function(fn: () -> ())
			local co = coroutine.create(fn)
			table.insert(h.threads, co)
			assert(coroutine.resume(co))
		end,
		wait = function()
			coroutine.yield()
		end,
		waitIn = function() end,
		warn = function(reason: string)
			table.insert(h.warned, reason)
		end,
	})
	-- resumes every thread still waiting, once
	function h.pump()
		for _, co in table.clone(h.threads) do
			if coroutine.status(co) == "suspended" then
				assert(coroutine.resume(co))
			end
		end
	end
	return h
end

test("span: count times room, whole, at most every spot", function()
	eq(VenueFloor.span(0, ROOM, 100), 0, "no dancers")
	eq(VenueFloor.span(3, ROOM, 100), 5, "rounded up")
	eq(VenueFloor.span(90, ROOM, 100), 100, "at most the floor's")
end)

test("the drift's points follow the dancers, and are the floor's first", function()
	local h = setUp()
	local a = h.floor.adapter
	local bodies = {}
	for i = 1, 4 do
		bodies[i] = a.spawn(i, h.spots[1])
		a.walkTo(bodies[i], h.spots[i], function() end)
	end
	local points = h.floor.area.points
	eq(#points, VenueFloor.span(4, ROOM, SPOTS), "four dancers' span")
	eq(points[1].x, h.spots[1].x, "world x")
	eq(points[1].z, -h.spots[1].y, "world z")
	eq(bodies[1].area, h.floor.area, "each body's area")
	a.retire(bodies[4])
	eq(#points, VenueFloor.span(3, ROOM, SPOTS), "one gone")
end)

test("free reads Claims, and an arrival claims its spot", function()
	local h = setUp()
	local a = h.floor.adapter
	eq(h.floor.free(1), true, "free")
	local body = a.spawn(1, h.spots[1])
	a.walkTo(body, h.spots[1], function() end)
	eq(h.floor.free(1), false, "claimed")
	eq(body.spot, 1, "its spot")
	eq(h.walks[1].feet.plan, h.spots[1], "walks there")
end)

test("a spot a drift took meanwhile: another free one", function()
	local h = setUp()
	Claims.claim(keyOf(1), {})
	h.other = 7
	local body = h.floor.adapter.spawn(1, h.spots[1])
	h.floor.adapter.walkTo(body, h.spots[1], function() end)
	eq(body.spot, 7, "the other")
	eq(#h.warned, 0, "unwarned")
	eq(h.walks[1].feet.plan, h.spots[7], "walks to it")
end)

test("no other free: warned, and it stands on the one it was given", function()
	local h = setUp()
	Claims.claim(keyOf(1), {})
	local body = h.floor.adapter.spawn(1, h.spots[1])
	h.floor.adapter.walkTo(body, h.spots[1], function() end)
	eq(body.spot, 1, "the given one")
	eq(#h.warned, 1, "warned")
end)

test("arriving: dances then done; a walk that fails ends on its spot", function()
	local h = setUp()
	local done = 0
	local a = h.floor.adapter
	local body = a.spawn(1, h.spots[1])
	a.walkTo(body, h.spots[2], function()
		done += 1
	end)
	eq(#h.arrived, 0, "not yet")
	h.ok = false
	h.pump()
	eq(h.set[1].feet.plan, h.spots[2], "set on it")
	eq(h.arrived[1], body, "dancing")
	eq(done, 1, "done")
end)

test("walking out: off the dance and its spot at once, waits for a walk under way, then walks out", function()
	local h = setUp()
	local a = h.floor.adapter
	local body = a.spawn(1, h.spots[1])
	a.walkTo(body, h.spots[1], function() end)
	h.pump()
	body.walking = true -- a walk back under way
	eq(a.at(body), h.spots[1], "its exit reckoned from its spot")
	body.spot = 3 -- it drifted
	Claims.claim(keyOf(3), body)
	eq(a.at(body), h.spots[3], "from where it dances now")
	local out = 0
	a.walkTo(body, h.spots[9], function()
		out += 1
	end)
	eq(h.left[1], body, "off the dance")
	eq(h.floor.free(3), true, "its spot given up")
	eq(a.at(body), nil, "holds none")
	h.pump()
	eq(#h.walks, 1, "still waiting for the walk back")
	body.walking = false
	h.pump()
	eq(h.walks[2].feet.plan, h.spots[9], "walks out")
	h.pump()
	eq(out, 1, "done")
	eq(#h.arrived, 1, "not dancing again")
end)

test("a leaver superseding its arrival walk never dances", function()
	local h = setUp()
	local a = h.floor.adapter
	local body = a.spawn(1, h.spots[1])
	a.walkTo(body, h.spots[1], function() end)
	a.walkTo(body, h.spots[9], function() end)
	h.pump() -- the arrival's walk ends, superseded; the way out begins
	eq(#h.arrived, 0, "no stint")
	eq(h.walks[2].feet.plan, h.spots[9], "walks out, one walk at a time")
end)

test("retire: destroyed only once the walk under way has ended", function()
	local h = setUp()
	local a = h.floor.adapter
	local body = a.spawn(1, h.spots[1])
	a.walkTo(body, h.spots[1], function() end)
	a.retire(body)
	eq(h.left[1], body, "off the dance")
	eq(h.floor.free(1), true, "its spot given up")
	eq(body.model.destroyed, nil, "its walk first")
	h.pump()
	h.pump()
	eq(body.model.destroyed, true, "then gone")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
