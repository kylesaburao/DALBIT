--!strict
-- Offline tests of DjSwaps (studio/club/DjSwaps.luau), its adapters fakes, and DjSwapWalk (studio/club/DjSwapWalk.luau): a
-- swap's order, the lead, the door's hold by route position, a change during a walk, a walk back, a stop, the two sets, the
-- feet along a leg.
-- Run from the repo root:
--     luau studio/club/tests/djswaps.luau
local DjSwapRoute = require("../DjSwapRoute")
local DjSwaps = require("../DjSwaps")
local DjSwapWalk = require("../DjSwapWalk")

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

local HYPE, ON = 6, 3
local SPEED, DOOR_TIME = 2, 3
local SETS = 2
local SET_SHIFT = 100 -- set 2's ways run SET_SHIFT studs on from set 1's, so the log tells them apart
-- a straight way: spot, inside, outside, ready, stand, 10 studs a leg
local function way(set: number): { up: DjSwapRoute.Path, down: DjSwapRoute.Path }
	local points = {}
	for i = 0, 4 do
		table.insert(points, { x = (set - 1) * SET_SHIFT + i * 10, y = 0, z = 0 })
	end
	local reversed = {}
	for i = 5, 1, -1 do
		table.insert(reversed, points[i])
	end
	return {
		up = { points = points, holdBefore = 2, releaseAfter = 3, ready = 4 },
		down = { points = reversed, holdBefore = 3, releaseAfter = 4, ready = 5 },
	}
end
-- from the spot to the ready point's run over the speed; the door has its time before the first point
local TO_DOOR = 10 / SPEED
local LEAD = 30 / SPEED

type Body = { cast: number }
-- setOf: the stage's set for a play (set 1 throughout when nil)
local function harness(doorTime: number?, setOf: ((play: number) -> number)?): any
	local h: any = { log = {}, walks = {}, warns = {}, delays = {}, now = 0, bodies = {} }
	for cast = 1, HYPE + 1 do
		h.bodies[cast] = { cast = cast }
	end
	local ways = {}
	for set = 1, SETS do
		ways[set] = {}
		for slot = 1, ON do
			ways[set][slot] = {}
			for spot = 1, HYPE - ON do
				ways[set][slot][spot] = way(set)
			end
		end
	end
	local function setAt(_: number): number
		return 1
	end
	local function note(s: string)
		table.insert(h.log, s)
	end
	h.swaps = DjSwaps.new({
		id = "test",
		start = 1,
		hype = HYPE,
		onHype = ON,
		bodies = h.bodies,
		ways = ways,
		set = 1,
		setOf = if setOf ~= nil then setOf else setAt,
		standYaw = { 1, 2 },
		spotYaw = { 4, 5, 6 },
		doorTime = if doorTime ~= nil then doorTime else DOOR_TIME,
		adapters = {
			speedOf = function(_: Body): number
				return SPEED
			end,
			walk = function(body: Body, points: any, from: number, upto: number, _speed: number, done: () -> ())
				note("walk " .. body.cast .. " " .. points[from].x .. " to " .. points[upto].x)
				table.insert(h.walks, { done = done })
			end,
			delay = function(seconds: number, fn: () -> ())
				table.insert(h.delays, { at = h.now + seconds, fn = fn })
			end,
			settle = function(body: Body, yaw: number)
				note("settle " .. body.cast .. " " .. yaw)
			end,
			pickAct = function(body: Body, others: { Body })
				note("pick " .. body.cast .. " from " .. #others)
			end,
			holdDoor = function()
				note("hold")
			end,
			releaseDoor = function()
				note("release")
			end,
			warn = function(message: string)
				table.insert(h.warns, message)
			end,
		},
	})
	-- lets the oldest walk under way finish
	function h.step()
		local w = table.remove(h.walks, 1)
		assert(w ~= nil, "a walk is under way")
		w.done()
	end
	-- runs the delays due within seconds, in time order
	function h.pass(seconds: number)
		local till = h.now + seconds
		while true do
			local best: any = nil
			for _, d in h.delays do
				if d.at <= till and (best == nil or d.at < best.at) then
					best = d
				end
			end
			if best == nil then
				break
			end
			table.remove(h.delays, table.find(h.delays, best))
			h.now = best.at
			best.fn()
		end
		h.now = till
	end
	function h.has(s: string): boolean
		return table.find(h.log, s) ~= nil
	end
	-- the log's index of s
	function h.at(s: string): number
		local i = table.find(h.log, s)
		assert(i ~= nil, s .. " is in the log: " .. table.concat(h.log, "; "))
		return i
	end
	function h.count(s: string): number
		local n = 0
		for _, line in h.log do
			if line == s then
				n += 1
			end
		end
		return n
	end
	return h
end

local GOING, COMING = 2, 5 -- at the first change: hype 1 goes, hype 4 comes

-- runs every walk and delay under way until none is left
local function finish(h: any)
	while #h.walks > 0 or #h.delays > 0 do
		h.pass(1000)
		if #h.walks > 0 then
			h.step()
		end
	end
end

test("no one sets off while the track's end is further than the walk", function()
	local h = harness()
	h.swaps.clock(LEAD + 1, 0)
	h.swaps.clock(nil, 0)
	eq(#h.log, 0, "nothing happens")
end)

test("the DJ coming sets off the walk's length before the change; the DJ going stays until it", function()
	local h = harness()
	h.swaps.clock(LEAD, 0)
	eq(h.log[1], "walk " .. COMING .. " 0 to 30", "it walks to its ready point")
	eq(h.swaps.onCounter(GOING), true, "the DJ going still at its counter")
	h.step()
	eq(h.log[#h.log], "settle " .. COMING .. " 1", "it waits on its ready point with its act on")
	eq(#h.walks, 0, "no walk until the change")
end)

test("a walker holds the door by route position: its time before the point, let go past it", function()
	local h = harness()
	h.swaps.clock(LEAD, 0)
	check(not h.has("hold"), "not at the start: the door's time is less than the way to it")
	h.pass(TO_DOOR - DOOR_TIME)
	check(h.has("hold"), "the door's time before the point")
	h.pass(30 / SPEED - TO_DOOR)
	eq(h.count("release"), 1, "let go as it reaches the point past the door")
end)

test("a walker nearer the door than its time waits out the difference, and the lead counts it", function()
	local door = TO_DOOR + 2
	local h = harness(door)
	h.swaps.clock(LEAD + 3, 0)
	eq(#h.log, 0, "the lead is the walk and the wait")
	h.swaps.clock(LEAD + 2, 0)
	eq(h.log[1], "hold", "the door held at once")
	eq(#h.walks, 0, "it waits")
	h.pass(2)
	eq(h.log[2], "walk " .. COMING .. " 0 to 30", "then walks")
	check(not h.has("release"), "the door held")
	h.pass(20 / SPEED)
	check(h.has("release"), "let go past it")
end)

test("a swap's order: leave at the change, walk, arrive, the act restarts, on a move free of the others", function()
	local h = harness()
	h.swaps.clock(LEAD, 0)
	h.step()
	h.pass(1000)
	h.swaps.trackChanged()
	eq(h.swaps.onCounter(GOING), false, "the DJ going left at once")
	check(h.has("walk " .. GOING .. " 40 to 0"), "it walks")
	check(h.has("walk " .. COMING .. " 30 to 40"), "the DJ coming steps on")
	eq(h.swaps.onCounter(COMING), false, "not at the counter until it arrives")
	finish(h)
	eq(h.swaps.onCounter(COMING), true, "at the counter")
	local last = 0
	for i, line in h.log do
		if line == "settle " .. COMING .. " 1" then
			last = i
		end
	end
	check(h.at("pick " .. COMING .. " from 2") < last, "a free move, then the act")
	check(h.has("settle " .. GOING .. " 4"), "the DJ going settles on the spot")
	eq(#h.warns, 0, "no warning")
end)

test("a change with no set-off starts both at once", function()
	local h = harness()
	h.swaps.trackChanged()
	eq(h.swaps.onCounter(GOING), false, "gone")
	check(h.has("walk " .. COMING .. " 0 to 30"), "the one coming walks")
	check(h.has("walk " .. GOING .. " 40 to 0"), "the one going walks")
end)

test("two walkers share one hold: let go when the last is past", function()
	local h = harness()
	h.swaps.trackChanged()
	-- up: the door's time before 10 studs in; down: before 20 studs in, let go at 30
	h.pass(TO_DOOR - DOOR_TIME)
	eq(h.count("hold"), 1, "the DJ coming holds it")
	h.pass(20 / SPEED - (TO_DOOR - DOOR_TIME))
	eq(h.count("hold"), 1, "the DJ going joins the same hold")
	check(not h.has("release"), "the DJ going is not through")
	h.pass(10 / SPEED)
	eq(h.count("release"), 1, "let go once")
end)

test("a change during a walk waits for that swap, and then starts, change passed", function()
	local h = harness()
	h.swaps.trackChanged()
	h.swaps.trackChanged()
	check(not h.has("walk 3 40 to 0"), "the next DJ going has not left")
	eq(h.swaps.onCounter(3), true, "at its counter")
	finish(h)
	eq(h.swaps.onCounter(GOING), false, "the first going is off")
	eq(h.swaps.onCounter(COMING), true, "the first coming is on")
	eq(h.swaps.onCounter(3), false, "the second going is off")
	eq(h.swaps.onCounter(6), true, "the second coming is on")
	check(h.at("walk 3 40 to 0") > h.at("pick " .. COMING .. " from 2"), "after the first swap")
end)

test("no set-off while a swap walks", function()
	local h = harness()
	h.swaps.trackChanged()
	local lines = #h.log
	h.swaps.clock(0, 0)
	eq(#h.log, lines, "nothing new")
end)

-- the DJ coming, set off and standing on its ready point
local function standing(h: any)
	h.swaps.clock(LEAD, 0)
	h.step()
	h.pass(1000)
	h.log = {}
end

-- lets the DJ walking back down arrive on its spot, through the door
local function walkBack(h: any)
	eq(h.log[1], "walk " .. COMING .. " 30 to 0", "it walks back down from its ready point")
	h.step()
	h.pass(1000)
	check(h.has("release"), "the door let go")
	check(h.has("settle " .. COMING .. " 4"), "it stands on its spot with its act on")
end

test("a next start moved beyond the walk sends the DJ waiting back to its spot, and it comes up again", function()
	local h = harness()
	standing(h)
	h.swaps.clock(LEAD - 1, 1)
	eq(#h.log, 0, "it stands while the start is near")
	h.swaps.clock(LEAD + 1, 2)
	walkBack(h)
	eq(h.swaps.onCounter(GOING), true, "the DJ going never left")
	eq(#h.warns, 1, "warned")
	check(string.find(h.warns[1], DjSwaps.REASON.NO_CHANGE, 1, true) ~= nil, "named: " .. h.warns[1])
	h.log = {}
	h.swaps.clock(LEAD - 1, 3)
	eq(#h.log, 0, "no set-off until a start is beyond the walk again")
	h.swaps.clock(LEAD + 1, 4)
	h.swaps.clock(LEAD, 5)
	check(h.has("walk " .. COMING .. " 0 to 30"), "it sets off for the next one")
end)

test("a start unknown or past stands the DJ only the walk's length, and a late change still swaps", function()
	local h = harness()
	standing(h)
	h.swaps.clock(nil, 10)
	h.swaps.clock(-1, 10 + LEAD / 2)
	eq(#h.log, 0, "it stands a while: a skip's next start is coming")
	h.swaps.clock(1, 10 + LEAD)
	eq(#h.log, 0, "a start published again clears the wait")
	h.swaps.clock(nil, 20 + LEAD)
	eq(#h.log, 0, "a new wait")
	h.swaps.clock(nil, 20 + 2 * LEAD)
	h.swaps.trackChanged()
	eq(h.swaps.onCounter(GOING), true, "the change waits for the walk back")
	h.swaps.clock(0, 21 + 2 * LEAD)
	walkBack(h)
	eq(h.swaps.onCounter(GOING), false, "then its swap runs")
	check(h.has("walk " .. GOING .. " 40 to 0"), "the DJ going walks")
	finish(h)
	eq(h.swaps.onCounter(COMING), true, "and the DJ coming takes the counter")
end)

test("a stop lets a held door go and nothing runs after", function()
	local h = harness()
	h.swaps.clock(LEAD, 0)
	h.pass(TO_DOOR - DOOR_TIME)
	check(h.has("hold"), "held")
	h.swaps.stop()
	check(h.has("release"), "let go")
	local n = #h.log
	h.pass(1000)
	h.step()
	h.swaps.trackChanged()
	h.swaps.clock(0, 0)
	eq(#h.log, n, "nothing after the stop")
end)

local POINTS = {
	{ x = 0, y = 0, z = 0 },
	{ x = 6, y = 8, z = 5 }, -- 10 flat
	{ x = 6, y = 8, z = 7 }, -- a step up with no run
	{ x = 6, y = 18, z = 7 },
}

test("two sets: the DJ coming walks to the set of its play, the DJ going down from the stage's set", function()
	local h = harness(nil, function(play: number): number
		return if play >= 2 then 2 else 1
	end)
	h.swaps.clock(LEAD, 0)
	eq(h.log[1], "walk " .. COMING .. " 100 to 130", "up to set 2's ready point, the set of play 2")
	h.step()
	eq(h.log[#h.log], "settle " .. COMING .. " 2", "facing set 2's way")
	h.swaps.trackChanged()
	check(h.has("walk " .. GOING .. " 40 to 0"), "the DJ going leaves set 1, where the stage stood")
	h.swaps.setChanged(2)
	finish(h)
	eq(h.swaps.slotOf(COMING), 1, "the DJ coming holds the slot the other left")
	eq(h.swaps.slotOf(GOING), nil, "the DJ going holds none")
	eq(#h.warns, 0, "no warning: the stage moved to the set it walked to")
	h.swaps.trackChanged()
	check(h.has("walk 3 140 to 100"), "the next DJ going leaves set 2")
end)

test("two sets: a DJ coming that reaches a set the stage has left (two changes in its walk up) is warned", function()
	local h = harness(nil, function(play: number): number
		return if play == 2 then 2 else 1
	end)
	h.swaps.clock(LEAD, 0)
	h.swaps.trackChanged()
	h.swaps.setChanged(2)
	h.swaps.trackChanged()
	h.swaps.setChanged(1)
	finish(h)
	eq(h.swaps.onCounter(COMING), true, "it stands")
	eq(#h.warns, 1, "one warning")
	check(string.find(h.warns[1], DjSwaps.REASON.LEFT_SET, 1, true) ~= nil, "the reason")
end)

test("a walk's feet run each leg's height evenly along its flat run, at the speed, facing along the leg", function()
	local w = DjSwapWalk.new(POINTS, 1, 4, 2)
	eq(DjSwapWalk.step(w, 2.5), false, "half along")
	eq(w.x, 3, "x")
	eq(w.y, 4, "y")
	eq(w.z, 2.5, "the height half up")
	eq(w.yaw, math.atan2(8, 6), "along the leg")
	eq(DjSwapWalk.step(w, 5), false, "over the corner and its step")
	eq(w.x, 6, "on the next leg")
	eq(w.y, 13, "5 studs along it")
	eq(w.z, 7, "up the step")
	eq(w.yaw, math.pi / 2, "turned")
	eq(DjSwapWalk.step(w, 100), true, "arrived")
	eq(w.y, 18, "on the last point")
	local exact = DjSwapWalk.new(POINTS, 1, 4, 2)
	eq(DjSwapWalk.step(exact, 5 - 0.5), false, "not yet")
	eq(DjSwapWalk.step(exact, 0.5), false, "the first leg's end")
	eq(DjSwapWalk.step(exact, 5), true, "the length over the speed")
end)

test("a walk starts and ends on the points asked, and with no speed arrives at once", function()
	local w = DjSwapWalk.new(POINTS, 2, 3, 2)
	eq(w.x, 6, "from points[2]")
	eq(w.z, 5, "its height")
	eq(DjSwapWalk.step(w, 0), true, "a leg with no run takes no time")
	eq(w.z, 7, "at points[3]")
	local none = DjSwapWalk.new(POINTS, 1, 4, 0)
	eq(DjSwapWalk.step(none, 0.01), true, "at once")
	eq(none.y, 18, "on the end")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
