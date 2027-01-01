--!strict
-- luau studio/services/ReplicatedStorage/DalbitShared/tests/residence_vacuum.luau
-- Test full out-and-back sweeps, live reversals and yielding, independent
-- of the client renderer. residence93_fit checks the fitted apartment.
local Drive = require("../ResidenceVacuum")
local Plan = require("../Residence93Plan")
local step = Drive.Pitch / Drive.Speed / 8 -- several samples through each turn
local empty: { Drive.Obstacle } = {}
local halfLanes = math.floor((Plan.ringWidth / 2 - Drive.Reach) / Drive.Pitch)
local right = math.round((Drive.RightExtent - Drive.Reach) / Drive.Pitch)
assert(halfLanes - right == 3, "right-hand attendant path")

local seen: { [string]: boolean } = {}
for _, path in Drive.Routes do
	assert(not seen[path.name], "unique appliance per route")
	seen[path.name] = true
	local s = Drive.new(path)
	local passes: { [number]: boolean } = {}
	local turns = 0
	local steps = math.ceil((2 * path.limit + math.pi * Drive.Pitch / 2) / (Drive.Speed * step)) + 2
	for _ = 1, 4 * halfLanes * steps do
		local x, y, direction = s.x, s.y, s.direction
		assert(Drive.step(s, step, empty), path.name .. " stopped without an obstruction")
		assert(math.abs(s.x) <= path.limit + Drive.Pitch / 2, "turn crosses end reserve")
		assert(math.abs(s.y) + Drive.Reach <= Plan.ringWidth / 2, "brush leaves ring")
		assert(Drive.Reach - s.y <= Drive.RightExtent, "brush enters attendant lane")
		local dx, dy = s.x - x, s.y - y
		assert(dx * math.cos(s.yaw) + dy * math.sin(s.yaw) > 0, "backwards or skipped motion")
		if s.direction ~= direction then
			turns += 1
			passes[s.lane] = true
		end
	end
	assert(turns >= 4 * halfLanes, "incomplete cycle")
	for lane = -right, halfLanes do
		assert(passes[lane], "missed sweep lane")
	end
end

local drive, idle = Drive.new(Drive.Routes[1]), Drive.new(Drive.Routes[1])
local obstacle = { x = Drive.LookAhead, y = drive.y, w = Drive.Reach, d = Drive.Pitch }
local side = { x = drive.x, y = drive.y + Drive.Pitch, w = Drive.Reach, d = 0 }
local both = { x = drive.x, y = drive.y - Drive.Pitch, w = Drive.Reach, d = 0 }
assert(Drive.available(drive, { obstacle }), "obstruction ahead should leave the present position free")
assert(not Drive.step(drive, step, { obstacle, side, both }), "boxed in")
assert(drive.x == idle.x and drive.y == idle.y and drive.turnAt == nil, "yield moved the cleaner")
assert(Drive.step(drive, step, { obstacle, side }), "available turn")
assert(drive.side == -1 and drive.turnAt ~= nil, "turn away from occupied side")
local stopped = table.clone(drive)
local person = { x = drive.x, y = drive.y, w = Drive.Body, d = Drive.Body }
assert(not Drive.available(drive, { person }), "defer appearance under a player")
assert(not Drive.step(drive, step, { person }), "hold mid-turn when a player steps in")
assert(drive.x == stopped.x and drive.y == stopped.y and drive.yaw == stopped.yaw, "mid-turn drift")
for _ = 1, math.ceil(math.pi * Drive.Pitch / (2 * step * Drive.Speed)) do
	assert(Drive.step(drive, step, { obstacle, side }), "resume turn")
end
assert(drive.direction == -1 and drive.y < idle.y and idle.direction == 1, "independent pass reversal")
print("PASS residence vacuum passes, turn envelopes, blocked paths, player entry and resume")
