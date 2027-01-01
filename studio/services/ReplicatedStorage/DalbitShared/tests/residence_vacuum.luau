--!strict
-- luau studio/services/ReplicatedStorage/DalbitShared/tests/residence_vacuum.luau
-- Test the full out-and-back sweeps independent of the client renderer.
-- residence93_fit checks the fitted apartment.
local Drive = require("../ResidenceVacuum")
local Plan = require("../Residence93Plan")
local step = Drive.Pitch / Drive.Speed / 8 -- several samples through each turn
local halfLanes = math.floor((Plan.ringWidth / 2 - Drive.Reach) / Drive.Pitch)
local right = math.round((Drive.RightExtent - Drive.Reach) / Drive.Pitch)
assert(halfLanes - right == 3, "right-hand attendant path")

local seen: { [string]: boolean } = {}
for _, path in Drive.Routes do
	assert(not seen[path.name], "unique appliance per route")
	seen[path.name] = true
	local s, idle = Drive.new(path), Drive.new(path)
	local passes: { [number]: boolean } = {}
	local turns = 0
	local steps = math.ceil((2 * path.limit + math.pi * Drive.Pitch / 2) / (Drive.Speed * step)) + 2
	for _ = 1, 4 * halfLanes * steps do
		local x, y, direction = s.x, s.y, s.direction
		local arc = s.arc
		Drive.step(s, step)
		if arc == nil and s.arc ~= nil then
			assert(direction * x + step * Drive.Speed >= path.limit, path.name .. " turned before the end of the lane")
		end
		assert(math.abs(s.x) <= path.limit + Drive.Pitch / 2, "turn crosses end reserve")
		assert(math.abs(s.y) + Drive.Reach <= Plan.ringWidth / 2, "brush leaves ring")
		assert(Drive.Reach - s.y <= Drive.RightExtent, "brush enters attendant lane")
		local dx, dy = s.x - x, s.y - y
		assert(dx * math.cos(s.yaw) + dy * math.sin(s.yaw) > 0, "backwards or skipped motion")
		if s.direction ~= direction then
			assert(path.limit - direction * s.x <= step * Drive.Speed and s.arc == nil, "incomplete turn")
			turns += 1
			passes[s.lane] = true
		end
	end
	assert(idle.x == 0 and idle.lane == path.lane and idle.direction == 1, "independent drives")
	assert(turns >= 4 * halfLanes, "incomplete cycle")
	for lane = -right, halfLanes do
		assert(passes[lane], "missed sweep lane")
	end
end

print("PASS residence vacuum full passes, end turns and independent drives")
