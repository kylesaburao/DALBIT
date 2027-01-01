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
