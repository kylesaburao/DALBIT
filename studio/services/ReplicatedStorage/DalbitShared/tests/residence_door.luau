--!strict
-- luau studio/services/ReplicatedStorage/DalbitShared/tests/residence_door.luau
-- Independent test aperture and root distances in sensor coordinates.
local Door = require("../ResidenceDoor")
local player = require("../KitPlayer")()
local walk = 16 -- default Roblox WalkSpeed
local run = walk * player.SprintScale
local halfWidth, halfHeight = 3, 4.5
local body = 1.5 -- front edge of the test avatar, studs ahead of its root

local function settled(s: Door.State, now: number, target: number)
	local fraction, moving = Door.pose(s, now)
	assert(not moving and fraction == target, `expected settled {target} at {now}, got {fraction}`)
end

local function stroke(s: Door.State, start: number, from: number)
	local duration = Door.Open * (1 - from)
	for _, part in { 0, 0.25, 0.5, 0.75 } do
		local now = start + part * duration
		Door.step(s, now, 0)
		local fraction, moving = Door.pose(s, now)
		assert(
			moving and math.abs(fraction - (from + part * (1 - from))) < 1e-8,
			"linear opening through immediate contact"
		)
	end
	settled(s, start + duration, 1)
end

local function crossing(side: number, pace: number, slope: number, offset: number)
	local s = Door.new()
	local normal = pace / math.sqrt(1 + slope ^ 2)
	local start = 2 * pace -- begin outside the approach
	local touch = (start - body) / normal
	local first: number? = nil
	for now = 0, touch, Door.Scan do
		local d = start - now * normal
		local x = offset - slope * d
		local eta = Door.approach(halfWidth, halfHeight, x, 0, side * d, slope * normal, -side * normal)
		if first == nil and eta ~= nil then
			first = d
		end
		Door.step(s, now, eta)
	end
	assert(first ~= nil and first < start, "door activated across the room or never opened")
	settled(s, touch, 1)
	return first
end

for _, side in { -1, 1 } do
	local walking = crossing(side, walk, 0, 0)
	assert(crossing(side, run, 0, halfWidth - body) > walking, "sprint needs more lead")
	crossing(side, run, side / 2, 0)
	for _, slope in { -2, -0.5, 0, 0.5, 2 } do
		local normal = run / math.sqrt(1 + slope ^ 2)
		local door = Door.new()
		local angle = Door.approach(
			halfWidth,
			halfHeight,
			-slope * Door.Depth / 2,
			0,
			side * Door.Depth / 2,
			slope * normal,
			-side * normal
		)
		assert(angle ~= nil and angle < Door.Open, "short diagonal approach")
		Door.step(door, 0, angle)
		stroke(door, 0, 0)
	end
	local fixture = side * (Door.Depth / 2 + 1)
	assert(Door.approach(halfWidth, halfHeight, 0, 0, fixture, 0, 0) == nil, "stationary fixture")
	assert(Door.approach(halfWidth, halfHeight, 0, 0, fixture, run, 0) == nil, "along the corridor")
	assert(Door.approach(halfWidth, halfHeight, 0, 0, fixture, 0, side * run) == nil, "moving away")
	assert(Door.approach(halfWidth, halfHeight, 0, 0, fixture, run, -side * walk) == nil, "missing the jamb")
	assert(Door.approach(halfWidth, halfHeight, 0, side * (halfHeight + 1), 0, 0, 0) == nil, "different floor")
end
print("PASS residence door walk, sprint, diagonal entry and fixture privacy from either side")

local s, other = Door.new(), Door.new()
local throat = Door.approach(halfWidth, halfHeight, 0, 0, 0, 0, 0)
assert(throat == 0, "door streaming in on an occupant")
Door.step(s, 0, throat)
stroke(s, 0, 0)
settled(other, 0, 0)

-- A second occupant remains after the first has cleared. A pause just
-- inside the aperture must renew the hold before it expires.
local second = Door.Hold - Door.Scan
Door.step(s, second, Door.approach(halfWidth, halfHeight, halfWidth, 0, -Door.Depth / 2, 0, 0))
local closing = second + Door.Hold
Door.step(s, closing - Door.Scan, nil)
settled(s, closing - Door.Scan, 1)
Door.step(s, closing, nil)
local reverse = closing + Door.Close / 4
local before, moving = Door.pose(s, reverse)
assert(moving and math.abs(before - 0.75) < 1e-8, "door did not close after the last occupant left")
local turn = Door.approach(halfWidth, halfHeight, 0, 0, Door.Depth / 2, 0, -run)
assert(turn ~= nil and turn > 0, "near sprint")
Door.step(s, reverse, turn)
assert(Door.pose(s, reverse) == before, "jump on reversal")
stroke(s, reverse, before)
local clear = reverse + Door.Open + Door.Hold
Door.step(s, clear, nil)
settled(s, clear + Door.Close, 0)
print("PASS residence door occupied arrival, overlapping holds, independent doors, reversal and full return")

local function manualStroke(state: Door.State, normal: number)
	local start, finish = state.start, state.finish
	local slice = state.ramp / 3
	assert(slice > 0 and finish > start + normal, "missing soft ends")
	local function distance(a: number, b: number): number
		return math.abs(Door.pose(state, b) - Door.pose(state, a))
	end
	local first = distance(start, start + slice)
	local secondStep = distance(start + slice, start + 2 * slice)
	local cruise = distance((start + finish - slice) / 2, (start + finish + slice) / 2)
	local penultimate = distance(finish - 2 * slice, finish - slice)
	local last = distance(finish - slice, finish)
	assert(first > 0 and first < secondStep and secondStep < cruise, "manual start at speed")
	assert(last > 0 and last < penultimate and penultimate < cruise, "manual hard stop")
	assert(math.abs(cruise - slice / normal) < 1e-8, "changed cruise speed")
	settled(state, finish, state.target)
end

local manual = Door.new()
local epoch = 1000
Door.manual(manual, epoch, true)
manualStroke(manual, Door.Open)
local shutting = epoch + Door.Hold
Door.manual(manual, shutting, false)
manualStroke(manual, Door.Close)
local delayed = Door.new()
-- Simulated packet delays include a congested connection and a fully
-- expired command. Sample one rendered step at each end of a live close.
for _, lag in { Door.Scan / 2, 0.2, 0.15, Door.Close / 2, Door.Hold } do
	Door.follow(delayed, Door.command(manual), shutting + lag, 0, 1)
	assert(delayed.finish <= manual.finish - shutting - lag + 1e-8, "visual close behind solid cores")
	settled(delayed, manual.finish - shutting - lag + 1e-8, 0)
	if delayed.finish > 0 then
		local first = Door.pose(delayed, 0)
		assert(first == 1, `close delayed {lag}s jumped to {first}`)
		local frame = 1 / 60
		local nextStep = Door.pose(delayed, frame)
		local lastStep = Door.pose(delayed, delayed.finish - frame)
		assert(first - nextStep < nextStep - Door.pose(delayed, 2 * frame), "delayed close hard start")
		assert(lastStep < Door.pose(delayed, delayed.finish - 2 * frame) - lastStep, "delayed close hard stop")
	end
end
print("PASS private acceleration, constant cruise, soft stops and closing deadline")

for _, elapsed in { Door.Scan / 2, Door.Close / 2, manual.finish - shutting - Door.Scan / 2 } do
	local state = table.clone(manual)
	local time = shutting + elapsed
	local closedTo = Door.pose(state, time)
	Door.manual(state, time, true)
	assert(Door.pose(state, time) == closedTo, "obstruction reversal jumped")
	local arriving = Door.new()
	for _, part in { 0, 0.25, 0.5, 0.75, 1 } do
		local when = time + part * (state.finish - time)
		local fraction = Door.pose(state, when)
		Door.follow(arriving, Door.command(state), when, 0)
		assert(math.abs(fraction - Door.pose(arriving, 0)) < 1e-8, "late observer missed reversal")
		assert(fraction >= closedTo and fraction <= 1, "continued closing across a player")
	end
	local lag = math.min(state.finish - time, Door.Scan) / 2
	Door.follow(delayed, Door.command(state), time + lag, time, closedTo)
	assert(Door.pose(delayed, time) == closedTo, "live reversal skipped the displayed pose")
	settled(delayed, time + Door.Hold, 1)
end
print("PASS early, mid and late private reversals, delayed observer and no overshoot")
