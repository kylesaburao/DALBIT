--!strict
-- One local cleaner per dry reach. The household clock sets the departure
-- and recall windows. The motor runs from departure through docking.
-- See tests/residence_vacuum_round.luau.
local Drive = require("./ResidenceVacuum")
local Service = require("./ResidenceService")
local WORK = Service.Cycle - Service.Quiet
local PIVOT = Drive.Speed / Drive.Body
local JOIN = Drive.JoinYaw
type Phase =
	"Parked"
	| "Exit"
	| "TurnOut"
	| "Depart"
	| "Face"
	| "Sweep"
	| "Return"
	| "Align"
	| "Back"
	| "TurnIn"
	| "Dock"
local Phase = table.freeze({
	Parked = "Parked" :: Phase,
	Exit = "Exit" :: Phase,
	TurnOut = "TurnOut" :: Phase,
	Depart = "Depart" :: Phase,
	Face = "Face" :: Phase,
	Sweep = "Sweep" :: Phase,
	Return = "Return" :: Phase,
	Align = "Align" :: Phase,
	Back = "Back" :: Phase,
	TurnIn = "TurnIn" :: Phase,
	Dock = "Dock" :: Phase,
})
export type State = {
	drive: Drive.State,
	phase: Phase,
	start: number,
	recall: number,
	round: number?,
}

local function parked(path: Drive.Route): Drive.State
	local s = Drive.new(path)
	local dock = path.dock
	s.x, s.y, s.yaw = dock.x, dock.y, dock.yaw
	return s
end

local function new(index: number): State
	-- Launch through the first half of the working window. Reserve
	-- time to finish a U-turn, pivot and reverse down the approach.
	local fraction = (index - 1) / #Drive.Routes
	return {
		drive = parked(Drive.Routes[index]),
		phase = Phase.Parked,
		start = fraction * WORK / 2,
		recall = WORK - Service.Quiet * (0.5 + fraction),
		round = nil,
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

local function straight(state: State, dt: number, x: number, y: number, after: Phase)
	local s = state.drive
	local dx, dy = x - s.x, y - s.y
	local distance = math.sqrt(dx * dx + dy * dy)
	local step = Drive.Speed * dt
	if distance > step then
		x, y = s.x + dx * step / distance, s.y + dy * step / distance
	end
	s.x, s.y = x, y
	if distance <= step then
		state.phase = after
	end
end

local function face(state: State, dt: number, target: number, after: Phase)
	local s = state.drive
	local arc = (target - s.yaw + math.pi) % (2 * math.pi) - math.pi
	if math.abs(arc) <= PIVOT * dt then
		s.yaw, state.phase = target, after
	else
		s.yaw += math.sign(arc) * PIVOT * dt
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
		local s = state.drive
		local fresh = Drive.new(s.route, round)
		fresh.x, fresh.y, fresh.yaw = s.x, s.y, s.yaw
		state.drive, state.round = fresh, round
		state.phase = if s.route.dock.entry ~= s.x then Phase.Exit else Phase.Depart
	end
	local s = state.drive
	local dock = s.route.dock
	local y = s.lane * Drive.Pitch
	local x = dock.entry
	if state.phase == Phase.Exit then
		straight(state, dt, x, dock.y, Phase.TurnOut)
	elseif state.phase == Phase.TurnOut then
		face(state, dt, JOIN, Phase.Depart)
	elseif state.phase == Phase.Depart then
		straight(state, dt, x, y, Phase.Face)
	elseif state.phase == Phase.Face then
		face(state, dt, 0, Phase.Sweep)
	elseif state.phase == Phase.Sweep then
		local due = recalled(state, elapsed) or state.round ~= round
		if due and s.arc == nil then
			face(state, dt, if x < s.x then math.pi else 0, Phase.Return)
		else
			Drive.step(s, dt)
		end
	elseif state.phase == Phase.Return then
		straight(state, dt, x, y, Phase.Align)
	elseif state.phase == Phase.Align then
		face(state, dt, JOIN, if x == dock.x then Phase.Dock else Phase.Back)
	elseif state.phase == Phase.Back then
		straight(state, dt, x, dock.y, Phase.TurnIn)
	elseif state.phase == Phase.TurnIn then
		face(state, dt, dock.yaw, Phase.Dock)
	else
		straight(state, dt, dock.x, dock.y, Phase.Parked)
	end
	return true
end

return table.freeze({ new = new, step = step, resume = resume, Phase = Phase })
