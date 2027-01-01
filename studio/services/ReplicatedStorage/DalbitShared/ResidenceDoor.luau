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

-- Used only while completing a requested passage, never to initiate one.
function Door.occupied(width: number, height: number, x: number, y: number, z: number): boolean
	return math.abs(x) <= width / 2 + BODY and math.abs(y) <= height / 2 + BODY and math.abs(z) <= Door.Depth / 2
end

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

-- Contact starts or holds the stroke. A reversal covers just the remaining
-- travel at the same rate, even for a player already inside the opening.
function Door.step(state: State, now: number, contact: number?)
	if contact ~= nil then
		state.holdUntil = now + Door.Hold
	end
	local target = if now < state.holdUntil then 1 else 0
	if target == state.target then
		return
	end
	local from = phase(state, now)
	local duration = if target == 1 then (1 - from) * Door.Open else from * Door.Close
	state.from = from
	state.start = now
	state.finish = now + duration
	state.target = target
end

function Door.pose(state: State, now: number): (number, boolean)
	return phase(state, now), now < state.finish
end

-- A signed start time describes the entire straight stroke, even after
-- reversing partway. A late subscriber seeks it on the local render clock.
function Door.command(state: State): number
	return if state.target == 1 then state.finish - Door.Open else Door.Close - state.finish
end

function Door.follow(state: State, command: number, server: number, now: number)
	local opening = command > 0
	state.target = if opening then 1 else 0
	state.from = 1 - state.target
	state.start = now - math.max(0, server - math.abs(command))
	state.finish = state.start + (if opening then Door.Open else Door.Close)
end

return table.freeze(Door)
