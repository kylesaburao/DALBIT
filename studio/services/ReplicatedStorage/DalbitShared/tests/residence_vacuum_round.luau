--!strict
-- luau studio/services/ReplicatedStorage/DalbitShared/tests/residence_vacuum_round.luau
-- Run the shared service clock through each starting lane. Test the actual
-- approach, uninterrupted motor, charging contacts and quiet interval.
local Drive = require("../ResidenceVacuum")
local Round = require("../ResidenceVacuumRound")
local Service = require("../ResidenceService")
local Plan = require("../Residence93Plan")
local dt = Drive.Pitch / Drive.Speed / 8
local work = Service.Cycle - Service.Quiet
local lanes = math.round((Drive.RightExtent + Drive.HalfWidth - 2 * Drive.Reach) / Drive.Pitch) + 1
local travel = Drive.Speed * dt
local maxYaw = travel / Drive.TurnRadius
local chord = 2 * Drive.TurnRadius * math.sin(maxYaw / 2)

-- A straight uses the full step. A circular turn at the minimum radius
-- gives the shortest possible chord. Only the final contact trims travel.
local function rolling(state: Round.State, x: number, y: number, yaw: number)
	local s = state.drive
	local turn = math.abs((s.yaw - yaw + math.pi) % (2 * math.pi) - math.pi)
	local dx, dy = s.x - x, s.y - y
	local distance = dx * dx + dy * dy
	assert(turn <= maxYaw + 1e-10, "yaw jumped")
	assert(distance <= travel ^ 2 + 1e-12, "teleported")
	if state.phase ~= Round.Phase.Parked then
		assert(distance >= chord ^ 2 - 1e-12, "stopped or slowed at a waypoint")
	end
	local forward = dx * math.cos(s.yaw) + dy * math.sin(s.yaw)
	local reversing = state.phase == Round.Phase.Dock or state.phase == Round.Phase.Parked
	assert(if reversing then forward < 0 else forward > 0, "travel reversed outside docking")
	local drift = dx * math.sin(s.yaw) - dy * math.cos(s.yaw)
	assert(math.abs(drift) <= travel * math.sin(turn) + 1e-10, "sliding sideways")
end

local function reentry(state: Round.State, now: number, round: number)
	local hidden = table.clone(state)
	hidden.drive = table.clone(state.drive)
	local previous = hidden.drive
	Round.resume(hidden, now)
	assert(hidden.drive == previous and hidden.phase == state.phase, "short absence reset a pass")
	local lastTick = Service.Cycle * round + work - dt
	Round.resume(hidden, lastTick)
	local at, dock = hidden.drive, state.drive.route.dock
	assert(hidden.phase == Round.Phase.Parked and at.x == dock.x and at.y == dock.y, state.drive.route.name)
	assert(not Round.step(hidden, lastTick, dt), "departed again after recall")
	assert(Round.step(hidden, Service.Cycle * (round + 1) + state.start, dt), "missed next departure")
end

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
		local arm = Drive.BrushForward * math.sin(s.yaw) + Drive.BrushLeft * math.cos(s.yaw)
		assert(math.min(s.y - Drive.Body, s.y + arm - Drive.Brush) > Plan.ringWidth / 2, "parked in walking lane")
	end
	local covered = 0
	for round = 0, lanes - 1 do
		parked()
		local departed, cleaned, docking = false, false, false
		for tick = 0, math.floor(Service.Cycle / dt) do
			local elapsed = dt * tick
			local now = Service.Cycle * round + elapsed
			local s = state.drive
			local x, y, yaw = s.x, s.y, s.yaw
			local phase = state.phase
			local moved = Round.step(state, now, dt)
			if phase ~= Round.Phase.Parked then
				assert(moved, path.name .. " stopped during " .. phase)
			end
			if phase == Round.Phase.Dock then
				docking = true
			end
			s = state.drive
			if elapsed < state.start or elapsed >= work then
				assert(not moved, "service clock violated")
				parked()
			end
			if moved then
				rolling(state, x, y, yaw)
				latest = math.max(latest, elapsed)
				if not departed then
					departed = true
					assert(not seen[s.lane], "repeated start lane")
					seen[s.lane] = true
					covered += 1
				end
			end
			assert(s.y - Drive.Reach >= -Drive.RightExtent, "crossed into attendant lane")
			if not cleaned and state.phase == Round.Phase.Sweep then
				reentry(state, now, round)
				cleaned = true
			end
		end
		assert(departed and cleaned and docking, path.name .. " missed work")
	end
	assert(covered == lanes, "coverage")
end
local late = Round.new(1)
assert(not Round.step(late, late.recall, dt), "departed too late")
assert(Round.step(late, Service.Cycle, dt), "missed next round")
Round.resume(late, Service.Cycle * 2)
assert(late.phase == Round.Phase.Parked and Round.step(late, Service.Cycle * 2, dt), "streamed over a cycle")
print("PASS rolling vacuum turns, staggered rounds, charging contacts and shared rest", Service.Cycle - latest)
