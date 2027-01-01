--!strict
-- Residence pocket doors. Build stamps each leaf's closed pose relative to
-- the sensor and signed travel in studs along sensor X. Clients animate
-- the stroke. Private portals follow an explicit server command instead
-- of predicting an approach. Time is in seconds, positions in studs.
-- Offline coverage in tests/residence_door.luau.
local Door = {
	Tag = "ResidencePocketDoor",
	Travel = "Travel",
	Closed = "Closed",
	Command = "PrivateDoorStroke",
	Depth = 5, -- stationary coverage on both sides of the wall
	Wake = 32, -- studs beyond the aperture for a sprint through an idle scan and opening stroke
	Scan = 0.08,
	IdleScan = 0.5,
	Open = 0.45,
	Close = 0.65,
	Hold = 1.25,
}

-- Only tagged apartment doors are eligible. Unlisted portals stay automatic.
local private: { [string]: string } = {
	FernStudy = "FERN STUDY",
	Primary = "PRIMARY SUITE",
	Bedchamber = "BEDROOM",
	StudyInner = "STUDY",
	StudyOuter = "STUDY",
	DressingWest = "WEST DRESSING ROOM",
	DressingEast = "EAST DRESSING ROOM",
	PrimaryBath = "PRIMARY BATH",
	Changing = "CHANGING ROOM",
	Sauna = "SAUNA",
	UpperReading = "UPSTAIRS STUDY",
}
for _, suffix in { "01", "02", "03", "04" } do
	private["Bedroom" .. suffix] = "BEDROOM " .. suffix
	private["Bath" .. suffix] = "BATHROOM"
	private["Wardrobe" .. suffix] = "WALK-IN WARDROBE"
end
for i = 1, 4 do
	private["WC" .. i] = "WC"
end
Door.Private = table.freeze(private)

local BODY = 1.5 -- root to leading edge in studs
local LEAD = Door.Open + 2 * Door.Scan -- allow a whole scan and scheduling jitter
local RAMP = 1 / 4 -- seconds at each end per second of full-speed travel

-- Used only while completing a requested passage, never to initiate one.
function Door.occupied(width: number, height: number, x: number, y: number, z: number): boolean
	return math.abs(x) <= width / 2 + BODY and math.abs(y) <= height / 2 + BODY and math.abs(z) <= Door.Depth / 2
end

export type State = {
	from: number,
	start: number,
	finish: number,
	ramp: number,
	target: number,
	holdUntil: number,
}

function Door.new(): State
	return { from = 0, start = 0, finish = 0, ramp = 0, target = 0, holdUntil = 0 }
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
	elseif now <= state.start then
		return state.from
	end
	local elapsed, left = now - state.start, state.finish - now
	local ramp = state.ramp
	-- Integrate a linear speed ramp at each end. A zero ramp is the
	-- automatic approach stroke, at constant speed all the way through.
	local speed = (state.target - state.from) / (state.finish - state.start - ramp)
	if elapsed < ramp then
		return state.from + speed * elapsed * elapsed / (2 * ramp)
	elseif left < ramp then
		return state.target - speed * left * left / (2 * ramp)
	end
	return state.from + speed * (elapsed - ramp / 2)
end

local function stroke(state: State, start: number, from: number, target: number, soft: number)
	local normal = if target == 1 then Door.Open else Door.Close
	local travel, ramp = normal * math.abs(target - from), normal * soft
	-- A short reopening has no cruise. Reduce peak speed so acceleration
	-- stays the same even if the leaf only just started closing.
	if travel < ramp then
		ramp = math.sqrt(ramp * travel)
		travel = ramp
	end
	state.from = from
	state.start = start
	state.finish = start + (travel + ramp)
	state.ramp = ramp
	state.target = target
end

local function advance(state: State, now: number, contact: boolean, soft: number)
	if contact then
		state.holdUntil = now + Door.Hold
	end
	local target = if now < state.holdUntil then 1 else 0
	if target ~= state.target then
		stroke(state, now, phase(state, now), target, soft)
	end
end

function Door.step(state: State, now: number, contact: number?)
	advance(state, now, contact ~= nil, 0)
end

-- A validated request starts a private cycle. Only an occupied threshold
-- or another request can renew it or reopen a closing leaf.
function Door.manual(state: State, now: number, requested: boolean)
	advance(state, now, requested, RAMP)
end

function Door.pose(state: State, now: number): (number, boolean)
	return phase(state, now), now < state.finish
end

-- Send the signed start time and actual origin together. A late observer
-- can seek even a shortened reversal without having seen its predecessor.
function Door.command(state: State): string
	local signed = if state.target == 1 then state.start else -state.start
	return `{signed} {state.from}`
end

function Door.follow(state: State, command: string, server: number, now: number, displayed: number?)
	local time, origin = string.match(command, "^(%S+) (%S+)$")
	local signed, from = assert(tonumber(time)), assert(tonumber(origin))
	local target = if signed > 0 then 1 else 0
	local age = math.max(0, server - math.abs(signed))
	stroke(state, now - age, from, target, RAMP)
	if displayed ~= nil and now < state.finish then
		-- A live command starts at the pose on screen, including on a
		-- safety reversal. Absorb network delay in the ramps, keeping
		-- cruise speed and at least half the normal soft start.
		local deadline = state.finish
		stroke(state, now, displayed, target, RAMP)
		local shorten = math.clamp(state.finish - deadline, 0, state.ramp / 2)
		state.ramp -= shorten
		state.finish -= shorten
		-- The core becomes solid at the server deadline. When even the
		-- shorter ramps cannot fit at cruise speed, compress the entire
		-- live close into the remaining time without skipping either ramp.
		if target == 0 and state.finish > deadline then
			state.ramp *= (deadline - now) / (state.finish - now)
			state.finish = deadline
		end
	end
end

return table.freeze(Door)
