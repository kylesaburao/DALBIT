--!strict
-- One local cleaner per dry reach. The household clock sets the departure
-- and recall windows. The motor runs from departure through docking.
-- See tests/residence_vacuum_round.luau.
local Drive = require("./ResidenceVacuum")
local Service = require("./ResidenceService")
local WORK = Service.Cycle - Service.Quiet
local RADIUS = Drive.TurnRadius
local QUARTER = math.pi * RADIUS / 2
type Phase = "Parked" | "Depart" | "Sweep" | "Dock"
local Phase = table.freeze({
	Parked = "Parked" :: Phase,
	Depart = "Depart" :: Phase,
	Sweep = "Sweep" :: Phase,
	Dock = "Dock" :: Phase,
})
export type State = {
	drive: Drive.State,
	phase: Phase,
	start: number,
	recall: number,
	round: number?,
	travel: number,
}

local function parked(path: Drive.Route): Drive.State
	local s = Drive.new(path)
	local dock = path.dock
	s.x, s.y, s.yaw = dock.x, dock.y, dock.yaw
	return s
end

local function new(index: number): State
	-- Launch through the first half of the working window. Reserve
	-- time to finish a U-turn and reverse down the approach.
	local fraction = (index - 1) / #Drive.Routes
	return {
		drive = parked(Drive.Routes[index]),
		phase = Phase.Parked,
		start = fraction * WORK / 2,
		recall = WORK - Service.Quiet * (0.5 + fraction),
		round = nil,
		travel = 0,
	}
end

local function recalled(state: State, elapsed: number): boolean
	local s = state.drive
	return elapsed + math.abs(s.route.dock.entry - s.x) / Drive.Speed >= state.recall
end

-- Only resume a hidden cleaner. If it has missed the time to head
-- home from its last position, show it at the charger. Retain the
-- served round so it cannot depart a second time in the same cycle.
local function resume(state: State, now: number)
	local round = state.round
	if state.phase ~= Phase.Parked and round ~= nil and recalled(state, now - round * Service.Cycle) then
		state.drive = parked(state.drive.route)
		state.phase = Phase.Parked
	end
end

-- Distance along the charger approach, up to the first tangent on
-- the lane. An end-wall shoe needs a second rounded corner on exit.
local function entryDistance(s: Drive.State): number
	local d = s.route.dock
	local across = math.abs(d.entry - d.x)
	local feed = d.y - s.lane * Drive.Pitch
	return feed - RADIUS + QUARTER + (if across > 0 then across - 2 * RADIUS + QUARTER else 0)
end

-- Travel from the charging contacts by arc length. The final straight
-- extends along the lane so the same curve can be followed in reverse.
local function approach(s: Drive.State, distance: number)
	local d = s.route.dock
	local along = d.entry - d.x
	local side = math.sign(along)
	if along ~= 0 then
		local first = math.abs(along) - RADIUS
		if distance < first then
			s.x, s.y, s.yaw = d.x + side * distance, d.y, d.yaw
			return
		elseif distance < first + QUARTER then
			local a = (distance - first) / RADIUS
			s.x = d.entry - side * RADIUS * (1 - math.sin(a))
			s.y = d.y - RADIUS * (1 - math.cos(a))
			s.yaw = d.yaw - side * a
			return
		end
	end
	local lane = s.lane * Drive.Pitch
	local past = distance - entryDistance(s)
	local dir = s.direction
	if past < -QUARTER then
		s.x, s.y, s.yaw = d.entry, lane + RADIUS - (past + QUARTER), Drive.JoinYaw
	elseif past < 0 then
		local a = (past + QUARTER) / RADIUS
		s.x = d.entry + dir * RADIUS * (1 - math.cos(a))
		s.y = lane + RADIUS * (1 - math.sin(a))
		s.yaw = Drive.JoinYaw + dir * a
	else
		s.x, s.y = d.entry + dir * (RADIUS + past), lane
		s.yaw = if dir > 0 then 0 else math.pi
	end
end

local function step(state: State, now: number, dt: number): boolean
	local elapsed, quiet = Service.clock(now)
	local round = math.floor(now / Service.Cycle)
	if quiet then
		return false
	end
	if state.phase == Phase.Parked then
		if state.round == round or elapsed < state.start or elapsed >= state.recall - Service.Quiet then
			return false
		end
		local fresh = Drive.new(state.drive.route, round)
		-- Join toward the far end if the near end has no room for a
		-- complete quarter turn.
		fresh.direction = if fresh.route.dock.entry + RADIUS > fresh.route.limit then -1 else 1
		state.drive, state.round = fresh, round
		state.phase, state.travel = Phase.Depart, 0
	end
	local s = state.drive
	local travel = Drive.Speed * dt
	if state.phase == Phase.Depart then
		state.travel += travel
		approach(s, state.travel)
		if state.travel >= entryDistance(s) then
			state.phase = Phase.Sweep
		end
		return true
	end
	if state.phase == Phase.Sweep then
		-- Finish any pass heading towards the charger. Reverse the wheels
		-- only once the nose points away and the turn fits behind us.
		local past = s.direction * (s.x - s.route.dock.entry) - RADIUS
		local due = recalled(state, elapsed) or state.round ~= round
		if not due or s.arc ~= nil or past < 0 then
			Drive.step(s, dt)
			return true
		end
		state.phase, state.travel = Phase.Dock, entryDistance(s) + past
	end
	state.travel = math.max(0, state.travel - travel)
	if state.travel == 0 then
		state.phase = Phase.Parked
		s.x, s.y, s.yaw = s.route.dock.x, s.route.dock.y, s.route.dock.yaw
	else
		approach(s, state.travel)
	end
	return true
end

return table.freeze({ new = new, step = step, resume = resume, Phase = Phase })
