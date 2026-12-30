--!strict
-- Pure GUST door rules. The server owns one State per portal. A single
-- expiring attribute carries a signed arrival time in server seconds:
-- positive towards open, negative towards shut. A late observer samples the
-- same stroke without replaying it. The authored pose is always open.
-- Tests: tests/data_centre_door.luau
local Door = {}
local STROKE = 0.65
local HOLD = 1.25
local RENEW = 1
local TIMEOUT = 3 * RENEW
local SHOULDER = 2.5 -- studs past either exposed jamb
local THROAT = 4 -- include a body beside either pocket
local IDLE = 6 -- stationary roots in front of the opening, short of the nearest desks
local BODY = 1.5 -- root to leading edge, also the required half-width in studs
local PAIR_TIME = 0.4 -- quintic stroke fractions giving body clearance at centre
local SINGLE_TIME = 0.6
local DRIFT = 1 -- ignore tiny seated velocity and transverse motion
local MARGIN = 0.25 -- seconds of round-trip transport and scheduling allowance
Door.Scan = 0.08

export type State = { arrival: number, holdUntil: number, publishAt: number }
export type Stair = { upper: number, lower: number, run: number, rise: number }
export type Opening = {
	clear: number,
	travel: number,
	enclosed: boolean,
	stair: Stair?,
}
export type Sensor = Opening & {
	single: boolean,
	turnDepth: number?,
}

function Door.stair(lengths: Vector3?, rise: unknown): Stair?
	if lengths == nil or type(rise) ~= "number" or rise <= 0 or math.min(lengths.X, lengths.Y, lengths.Z) <= 0 then
		return nil
	end
	return { upper = lengths.X, lower = lengths.Y, run = lengths.Z, rise = rise }
end

function Door.new(now: number): State
	return { arrival = now, holdUntil = now, publishAt = now }
end

-- Budget for the gap needed when the front of the body reaches the leaf.
-- A path at the jamb needs the entire stroke. Between centre and jamb the
-- eased displacement stays ahead of this linear increase in opening time.
local function reach(gate: Sensor, offset: number, speed: number): number
	local centre = if gate.single then SINGLE_TIME else PAIR_TIME
	local edge = math.min(1, offset / (gate.clear / 2 - BODY))
	local duration = STROKE * (centre + (1 - centre) * edge)
	return BODY + speed * (duration + Door.Scan + MARGIN)
end

-- Portal +Z points uphill. Reject the rack floor under the stair and the
-- walk above it. A paused player already on a flight can restart safely.
local function onLevel(gate: Opening, y: number, z: number): boolean
	local stair = gate.stair
	if stair == nil then
		return y >= -2 and y <= 12
	end
	local rest = if z >= 0 then stair.upper else stair.lower
	local floor = math.sign(z) * stair.rise * math.clamp((math.abs(z) - rest) / stair.run, 0, 1)
	return y >= floor and y < floor + stair.rise
end

-- A stationary occupant can wait just outside the throat. Only exposed Operations hardware
-- can sweep a player beside a pocket.
function Door.inside(gate: Opening, x: number, y: number, z: number, idle: boolean): boolean
	local depth = if idle then IDLE else THROAT
	local side = if gate.enclosed then 0 else SHOULDER + (if math.abs(z) <= THROAT then gate.travel else 0)
	return math.abs(z) <= depth and math.abs(x) <= gate.clear / 2 + side and onLevel(gate, y, z)
end

-- A nearby restart may outrun the first notification. Grow just the
-- needed clearance over the idle approach, reaching it at body contact.
function Door.bodyGap(gate: Opening, single: boolean, x: number, z: number, vx: number, vz: number): (number, boolean)
	local approaching = -math.sign(z) * vz > math.max(DRIFT, math.abs(vx))
	if not approaching and math.abs(z) > BODY then
		return 0, false
	end
	local needed = if single then gate.clear / 2 - x else math.abs(x)
	local progress = math.clamp((IDLE - math.abs(z)) / (IDLE - BODY), 0, 1)
	return math.min(gate.travel, needed + BODY) * progress, approaching
end

-- Count both legs of a tight turn. Only a transverse approach from the
-- adjoining aisle needs advance notice. Keep an existing stroke through
-- a pause opposite the aperture without activating the entire landing.
local function turning(gate: Sensor, x: number, z: number, vx: number, vz: number, active: boolean): boolean
	local depth = if gate.single then gate.clear + SHOULDER else gate.turnDepth
	local west = depth ~= nil and z < 0 and -z <= depth
	local alongside = west or (not gate.single and z >= -THROAT and z <= gate.clear / 2)
	if not alongside then
		return false
	end
	if active and math.abs(x) <= gate.clear / 2 and math.max(math.abs(vx), math.abs(vz)) <= DRIFT then
		return true
	end
	if gate.single and x <= 0 then
		return false
	end
	local lateral = -math.sign(x) * vx
	return lateral > math.max(DRIFT, math.abs(vz)) and math.abs(x) + math.abs(z) <= reach(gate, 0, lateral)
end

function Door.approach(gate: Sensor, x: number, y: number, z: number, vx: number, vz: number, active: boolean): boolean
	if Door.inside(gate, x, y, z, math.max(math.abs(vx), math.abs(vz)) <= DRIFT) then
		return true
	end
	if not onLevel(gate, y, z) then
		return false
	end
	local stair = gate.stair
	if stair ~= nil then
		if math.abs(x) > gate.clear / 2 then
			return false
		end
		local rest = if z >= 0 then stair.upper else stair.lower
		if active and math.abs(z) <= rest + stair.run and math.abs(vz) <= DRIFT then
			return true
		end
	elseif gate.enclosed and turning(gate, x, z, vx, vz, active) then
		return true
	end
	local toward = -math.sign(z) * vz
	if toward <= DRIFT then
		return false
	end
	-- Project a diagonal onto the opening. Budget for the lateral offset
	-- at first contact as well as at the plane, using normal speed only.
	local crossing = x - z * vx / vz
	if math.abs(crossing) > gate.clear / 2 then
		return false
	end
	local front = crossing - BODY * vx / toward
	return math.abs(z) <= reach(gate, math.max(math.abs(front), math.abs(crossing)), toward)
end

local function fraction(arrival: number, now: number): number
	local remaining = math.clamp((math.abs(arrival) - now) / STROKE, 0, 1)
	return if arrival > 0 then 1 - remaining else remaining
end

-- Only direction changes and occasional proof that the controller is
-- running replicate. Reversal preserves the exact fraction already travelled.
function Door.step(s: State, now: number, busy: boolean): string?
	if busy then
		s.holdUntil = now + HOLD
	end
	local open = now < s.holdUntil
	if open ~= (s.arrival > 0) then
		local f = fraction(s.arrival, now)
		s.arrival = if open then now + STROKE * (1 - f) else -(now + STROKE * f)
	elseif now < s.publishAt then
		return nil
	end
	s.publishAt = now + RENEW
	return string.format("%.6f %.6f", s.arrival, now + TIMEOUT)
end

-- Missing, malformed and expired commands all park open. Decode once per
-- update, leaving the moving frame step entirely numeric.
function Door.read(token: unknown, now: number): (number?, number?)
	if type(token) ~= "string" then
		return nil, nil
	end
	local a, b = string.match(token, "^(%-?%d+%.%d+) (%d+%.%d+)$")
	local arrival, expiry = tonumber(a), tonumber(b)
	if
		arrival == nil
		or expiry == nil
		or arrival == 0
		or expiry <= now
		or expiry > now + TIMEOUT + MARGIN
		or math.abs(arrival) > expiry
	then
		return nil, nil
	end
	return arrival, expiry
end

-- Displacement from the open pose along portal X for the left leaf.
-- A paired leaf travels oppositely. Both pulleys pay out the same length of belt.
function Door.stroke(
	arrival: number?,
	now: number,
	travel: number,
	radius: number,
	requiredGap: number?
): (number, number, boolean)
	if arrival == nil then
		return 0, 0, false
	end
	local f = fraction(arrival, now)
	local eased = f * f * f * (10 + f * (6 * f - 15))
	local dx = math.min((1 - eased) * travel, travel - (requiredGap or 0))
	return dx, -dx / radius, now < math.abs(arrival)
end

return table.freeze(Door)
