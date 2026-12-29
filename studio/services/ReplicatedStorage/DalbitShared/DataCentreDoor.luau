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
local SHOULDER = 2.5 -- studs past either jamb and ahead of the approaching root
local THROAT = 4 -- include a body beside either pocket
local IDLE = 6 -- stationary roots in front of the opening, short of the nearest desks
local DRIFT = 1 -- ignore tiny seated velocity and transverse motion
local MARGIN = 0.25 -- seconds of round-trip transport and scheduling allowance
Door.Scan = 0.08

export type State = { arrival: number, holdUntil: number, publishAt: number }
export type Sensor = { clear: number, travel: number, enclosed: boolean }

function Door.new(now: number): State
	return { arrival = now, holdUntil = now, publishAt = now }
end

-- The longer field is for approach only. Once moving toward the plane,
-- budget for acceleration to a sprint before the next server measurement.
function Door.lead(z: number, velocityZ: number, sprint: number): number
	local toward = -math.sign(z) * velocityZ
	return if toward > DRIFT then math.max(sprint, toward) else 0
end

-- Coordinates in the fixed portal's frame, measured from the finished floor.
-- Enclosed leaves cannot sweep a person alongside a pocket. Restrict those
-- sensors to the opening, so the adjoining stair cannot hold the door open.
function Door.inside(
	x: number,
	y: number,
	z: number,
	clear: number,
	travel: number,
	sprint: number,
	enclosed: boolean?
): boolean
	if y < -2 or y > 12 then
		return false
	end
	local half = clear / 2
	if enclosed ~= true then
		half += SHOULDER
		if math.abs(z) <= THROAT and math.abs(x) <= half + travel then
			return true
		end
	end
	local reach = SHOULDER + sprint * (STROKE + Door.Scan + MARGIN)
	return math.abs(x) <= half and math.abs(z) <= math.max(IDLE, reach)
end

-- A diagonal sprint from a side walkway may only enter the opening's
-- width at the jamb. Check where that trajectory crosses the plane and
-- use the distance along it so a distant, glancing approach stays out.
function Door.approach(gate: Sensor, x: number, y: number, z: number, vx: number, vz: number, speed: number): boolean
	local lead = Door.lead(z, vz, speed)
	if gate.enclosed and math.abs(x) > gate.clear / 2 and lead > 0 then
		local lateral = -z * vx / vz
		x += lateral
		z = math.sqrt(z * z + lateral * lateral)
	end
	return Door.inside(x, y, z, gate.clear, gate.travel, lead, gate.enclosed)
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
	occupied: boolean
): (number, number, boolean)
	if arrival == nil or occupied then
		return 0, 0, false
	end
	local f = fraction(arrival, now)
	local eased = f * f * f * (10 + f * (6 * f - 15))
	local dx = (1 - eased) * travel
	return dx, -dx / radius, now < math.abs(arrival)
end

return table.freeze(Door)
