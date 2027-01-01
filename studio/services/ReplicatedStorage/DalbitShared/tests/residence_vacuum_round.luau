--!strict
-- luau studio/services/ReplicatedStorage/DalbitShared/tests/residence_vacuum_round.luau
-- Run the shared service clock through each starting lane. Test the actual
-- approach, contact, and a pedestrian stepping across the reversing path.
local Drive = require("../ResidenceVacuum")
local Round = require("../ResidenceVacuumRound")
local Service = require("../ResidenceService")
local Plan = require("../Residence93Plan")
local dt = Drive.Pitch / Drive.Speed / 8
local work = Service.Cycle - Service.Quiet
local lanes = math.round((Drive.RightExtent + Drive.HalfWidth - 2 * Drive.Reach) / Drive.Pitch) + 1
local empty: { Drive.Obstacle } = {}
local previous = -1
local latest = 0
for i, path in Drive.Routes do
	local dock = path.dock
	local state = Round.new(i)
	assert(state.start > previous, "stagger departures")
	previous = state.start
	local seen: { [number]: boolean } = {}
	local function parked()
		local s = state.drive
		assert(state.phase == Round.Phase.Parked, path.name .. " missed return")
		assert(s.x == dock.x and s.y == dock.y and s.yaw == dock.yaw, "missed charging contacts")
		local reach = Drive.BrushOffset * math.sin(s.yaw + math.pi / 4) - Drive.Brush
		assert(math.min(s.y - Drive.Body, s.y + reach) >= Plan.ringWidth / 2, "parked in walking lane")
	end
	local wall = { x = dock.x, y = dock.y + Drive.Body + Drive.Brush / 10, w = Drive.Pitch, d = 0 }
	local stops = { wall }
	local covered = 0
	for round = 0, lanes - 1 do
		parked()
		local held, departed, cleaned = false, false, false
		for tick = 0, math.floor(Service.Cycle / dt) do
			local elapsed = dt * tick
			local now = Service.Cycle * round + elapsed
			local s = state.drive
			local x, y = s.x, s.y
			if not held and state.phase == Round.Phase.Dock then
				local person = { x = x, y = y, w = Drive.Reach, d = Drive.Reach }
				assert(not Round.step(state, now, dt, { person }), "drove into obstruction")
				assert(s.x == x and s.y == y and state.phase == Round.Phase.Dock, "blocked dock moved")
				held = true
			end
			local moved = Round.step(state, now, dt, stops)
			s = state.drive
			if elapsed < state.start or elapsed >= work then
				assert(not moved, "service clock violated")
				parked()
			end
			if moved then
				latest = math.max(latest, elapsed)
				if not departed then
					departed = true
					assert(not seen[s.lane], "repeated start lane")
					seen[s.lane] = true
					covered += 1
				end
			end
			assert((x - s.x) ^ 2 + (y - s.y) ^ 2 <= (Drive.Speed * dt) ^ 2 + 1e-12, "teleported")
			assert(s.y - Drive.Reach >= -Drive.RightExtent, "crossed into attendant lane")
			if state.phase == Round.Phase.Sweep then
				cleaned = true
			end
		end
		assert(held and departed and cleaned, path.name .. " missed work")
	end
	assert(covered == lanes, "coverage")
end
local late = Round.new(1)
assert(not Round.step(late, late.recall, dt, empty), "departed too late")
assert(Round.step(late, Service.Cycle, dt, empty), "missed next round")
assert(not Round.expired(late, Service.Cycle) and Round.expired(late, Service.Cycle + work), "stream state")
print("PASS staggered vacuum rounds, full lane coverage, charging contacts and shared rest", Service.Cycle - latest)
