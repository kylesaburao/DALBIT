--!strict
-- Residence pocket doors. Build stamps each leaf's closed pose relative to
-- the sensor and signed travel in studs along sensor X. Clients own their
-- own stroke per streamed portal. Time is in seconds, positions in studs.
-- Offline coverage in tests/residence_door.luau.
local Door = {
	Tag = "ResidencePocketDoor",
	Travel = "Travel",
	Closed = "Closed",
	Depth = 5, -- stationary coverage on both sides of the wall
	Scan = 0.08,
	IdleScan = 0.5,
	Open = 0.45,
	Close = 0.65,
	Hold = 1.25,
}

local BODY = 1.5 -- root to leading edge in studs
local LEAD = Door.Open + 2 * Door.Scan -- allow a whole scan and scheduling jitter

export type State = {
	from: number,
	start: number,
	finish: number,
	target: number,
	holdUntil: number,
}

function Door.new(): State
	return { from = 0, start = 0, finish = 0, target = 0, holdUntil = 0 }
end

-- Seconds available to clear the entire opening. A stopped or departing
-- root still holds the throat. Outside it, project the actual path to avoid
-- opening for a passer walking along the corridor or into an adjacent room.
function Door.approach(
	halfWidth: number,
	halfHeight: number,
	x: number,
	y: number,
	z: number,
	vx: number,
	vz: number
): number?
	if math.abs(y) > halfHeight then
		return nil
	end
	local depth = math.abs(z)
	local occupied = depth <= Door.Depth / 2 and math.abs(x) <= halfWidth
	local toward = -math.sign(z) * vz
	if toward > 0 and (occupied or math.abs(x - z * vx / vz) <= halfWidth) then
		local contact = (depth - BODY) / toward
		if contact <= LEAD then
			return math.max(0, contact)
		end
	end
	if occupied then
		return if depth <= BODY then 0 else Door.Open
	end
	return nil
end

local function phase(state: State, now: number): number
	if now >= state.finish then
		return state.target
	end
	return state.from + (state.target - state.from) * ((now - state.start) / (state.finish - state.start))
end

-- A reversal continues at the current phase. Shorten an opening only
-- when a turn, acceleration or late stream would put the body there first.
function Door.step(state: State, now: number, contact: number?)
	if contact ~= nil then
		state.holdUntil = now + Door.Hold
	end
	local target = if now < state.holdUntil then 1 else 0
	if target == state.target and (contact == nil or now + contact >= state.finish) then
		return
	end
	local from = phase(state, now)
	local duration = if target == 1 then (1 - from) * Door.Open else from * Door.Close
	state.from = from
	state.start = now
	state.finish = now + (if contact == nil then duration else math.min(duration, contact))
	state.target = target
end

function Door.pose(state: State, now: number): (number, boolean)
	local f = phase(state, now)
	return f * f * (3 - 2 * f), now < state.finish
end

return table.freeze(Door)
