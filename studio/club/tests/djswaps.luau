--!strict
-- Offline tests of DjSwaps (studio/club/DjSwaps.luau), its adapters fakes: a swap's order, the lead, the door's hold, a
-- failed leg, a change during a walk, a stop.
-- Run from the repo root:
--     luau studio/club/tests/djswaps.luau
local DjSwapRoute = require("../DjSwapRoute")
local DjSwaps = require("../DjSwaps")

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
-- a straight way: spot, gate, gallery, ready, stand, 10 studs a leg
local function way(): { up: DjSwapRoute.Path, down: DjSwapRoute.Path }
	local points = {}
	for i = 0, 4 do
		table.insert(points, { x = i * 10, y = 0, z = 0 })
	end
	local reversed = {}
	for i = 5, 1, -1 do
		table.insert(reversed, points[i])
	end
	return {
		up = { points = points, holdBefore = 2, releaseAfter = 3, ready = 4 },
		down = { points = reversed, holdBefore = 4, releaseAfter = 5, ready = 5 },
	}
end
-- from the spot to the ready point's run over the speed, and the door
local LEAD = 30 / SPEED + DOOR_TIME

type Body = { cast: number }
local function harness(): any
	local h: any = { log = {}, legs = {}, warns = {}, fails = {}, doorHolds = 0, doorDones = {}, bodies = {} }
	for cast = 1, HYPE + 1 do
		h.bodies[cast] = { cast = cast }
	end
	local ways = {}
	for slot = 1, ON do
		ways[slot] = {}
		for spot = 1, HYPE - ON do
			ways[slot][spot] = way()
		end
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
		standYaw = { 1, 2, 3 },
		spotYaw = { 4, 5, 6 },
		doorTime = DOOR_TIME,
		adapters = {
			speedOf = function(_: Body): number
				return SPEED
			end,
			walkLeg = function(body: Body, point: any, _through: boolean, done: (boolean) -> ())
				note("leg " .. body.cast .. " " .. point.x)
				table.insert(h.legs, { body = body, point = point, done = done })
			end,
			place = function(body: Body, at: any, _yaw: number)
				note("place " .. body.cast .. " " .. at.x)
			end,
			settle = function(body: Body, yaw: number)
				note("settle " .. body.cast .. " " .. yaw)
			end,
			pickAct = function(body: Body, others: { Body })
				note("pick " .. body.cast .. " from " .. #others)
			end,
			holdDoor = function(done: () -> ())
				h.doorHolds += 1
				note("hold")
				table.insert(h.doorDones, done)
			end,
			releaseDoor = function()
				note("release")
			end,
			warn = function(message: string)
				table.insert(h.warns, message)
			end,
		},
	})
	-- lets the oldest leg under way finish; ok false fails it
	function h.step(ok: boolean?)
		local leg = table.remove(h.legs, 1)
		assert(leg ~= nil, "a leg is under way")
		leg.done(ok ~= false)
	end
	function h.openDoor()
		local done = table.remove(h.doorDones, 1)
		assert(done ~= nil, "a door is being held")
		done()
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
	return h
end

local GOING, COMING = 2, 5 -- at the first change: hype 1 goes, hype 4 comes

-- runs every leg and door under way until none is left
local function finish(h: any)
	while #h.legs > 0 or #h.doorDones > 0 do
		if #h.doorDones > 0 then
			h.openDoor()
		else
			h.step()
		end
	end
end

test("no one sets off while the track's end is further than the walk", function()
	local h = harness()
	h.swaps.clock(LEAD + 1)
	h.swaps.clock(nil)
	eq(#h.log, 0, "nothing happens")
end)

test("the DJ coming sets off the walk's length before the change; the DJ going stays until it", function()
	local h = harness()
	h.swaps.clock(LEAD)
	check(h.has("hold"), "it holds the door first")
	h.openDoor()
	eq(h.log[#h.log], "leg " .. COMING .. " 10", "its first leg")
	check(not h.has("leg " .. GOING .. " 30"), "the DJ going has not left")
	eq(h.swaps.onCounter(GOING), true, "the DJ going still at its counter")
	h.step()
	h.step()
	h.step()
	eq(h.log[#h.log], "settle " .. COMING .. " 1", "it waits on its ready point with its act on")
	eq(#h.legs, 0, "no leg until the change")
end)

test("a swap's order: leave at the change, walk, arrive, the act restarts, on a move free of the others", function()
	local h = harness()
	h.swaps.clock(LEAD)
	h.openDoor()
	h.step()
	h.step()
	h.step()
	h.swaps.trackChanged()
	eq(h.swaps.onCounter(GOING), false, "the DJ going left at once")
	check(h.has("leg " .. GOING .. " 30"), "it walks")
	check(h.has("leg " .. COMING .. " 40"), "the DJ coming steps on")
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
	check(h.at("leg " .. GOING .. " 0") > h.at("hold"), "through the door")
	eq(#h.warns, 0, "no warning")
end)

test("a change with no set-off starts both at once", function()
	local h = harness()
	h.swaps.trackChanged()
	eq(h.swaps.onCounter(GOING), false, "gone")
	check(h.has("hold"), "the one coming takes the door")
	check(h.has("leg " .. GOING .. " 30"), "the one going walks")
end)

test("the door is held once for two walkers and let go when the last is through", function()
	local h = harness()
	h.swaps.clock(LEAD)
	eq(h.doorHolds, 1, "one hold")
	h.openDoor()
	h.step() -- to the gate
	h.step() -- past it: let go
	eq(h.log[#h.log] == "release" or h.has("release"), true, "let go once past")
	h.step()
	h.swaps.trackChanged()
	eq(h.doorHolds, 1, "no second hold yet")
	-- the DJ going walks down to its gate leg
	finish(h)
	eq(h.doorHolds, 2, "held again on the way down")
	local releases = 0
	for _, s in h.log do
		if s == "release" then
			releases += 1
		end
	end
	eq(releases, 2, "let go each time")
end)

test("two walkers at the door share one hold", function()
	local h = harness()
	h.swaps.trackChanged()
	-- the DJ going reaches the gate leg while the DJ coming still waits on the door
	h.step() -- 30
	h.step() -- 20
	eq(h.doorHolds, 1, "the DJ coming's hold")
	eq(#h.doorDones, 1, "one door to swing")
	h.openDoor()
	eq(#h.legs, 2, "both walk through")
end)

test("a failed leg places the body on its end, warned once, and the walk goes on", function()
	local h = harness()
	h.swaps.clock(LEAD)
	h.openDoor()
	h.step(false)
	check(h.has("place " .. COMING .. " 10"), "placed on the gate")
	eq(h.log[#h.log], "leg " .. COMING .. " 20", "and walks on")
	h.step(false)
	check(h.has("place " .. COMING .. " 20"), "placed again")
	check(h.has("release"), "a placed leg still lets the door go")
	eq(#h.warns, 1, "one warning")
	check(string.find(h.warns[1], "DjSwaps", 1, true) ~= nil, "it names the module")
end)

test("a change during a walk waits for that swap, and then starts, change passed", function()
	local h = harness()
	h.swaps.trackChanged()
	h.swaps.trackChanged()
	check(not h.has("leg 3 30"), "the next DJ going has not left")
	eq(h.swaps.onCounter(3), true, "at its counter")
	finish(h)
	eq(h.swaps.onCounter(GOING), false, "the first going is off")
	eq(h.swaps.onCounter(COMING), true, "the first coming is on")
	eq(h.swaps.onCounter(3), false, "the second going is off")
	eq(h.swaps.onCounter(6), true, "the second coming is on")
	check(h.at("leg 3 30") > h.at("pick " .. COMING .. " from 2"), "after the first swap")
end)

test("no set-off while a swap walks", function()
	local h = harness()
	h.swaps.trackChanged()
	local legs = #h.log
	h.swaps.clock(0)
	eq(#h.log, legs, "nothing new")
end)

test("a stop lets a held door go and nothing runs after", function()
	local h = harness()
	h.swaps.clock(LEAD)
	h.swaps.stop()
	check(h.has("release"), "let go")
	local n = #h.log
	h.openDoor()
	h.swaps.trackChanged()
	h.swaps.clock(0)
	eq(#h.log, n, "nothing after the stop")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
