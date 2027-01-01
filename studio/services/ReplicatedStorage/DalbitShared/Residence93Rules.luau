--!strict
-- Pure residence controls. One room state per circuit per residence, one
-- device state per output and one request for closeness per occupant.
-- Automatic scenes track the local sky. Manual levels always take priority.
local N = require("./Residence93Names")
local D, C, P, B = N.Device, N.Control, N.Pose, N.Deck
local Rules = {}

local SCENE = N.Lighting.Scene
local NEXT_SCENE = table.freeze({
	[SCENE.Auto] = SCENE.Evening,
	[SCENE.Evening] = SCENE.Read,
	[SCENE.Read] = SCENE.Night,
	[SCENE.Night] = SCENE.Auto,
})
local LEVELS = table.freeze({ 0.25, 0.5, 0.75, 1 })
local VOLUME = table.freeze({ 0, 0.25, 0.5, 0.75, 1 })
local DEFAULT_GAIN = VOLUME[#VOLUME]
local FIRE = table.freeze({ 0, 0.45, 1 })

export type Room = { scene: string, manual: number?, volume: number }
export type Device = { active: boolean, level: number, start: number, gain: number, loop: boolean, synced: boolean }

local function cycle(values: { number }, value: number?): number
	local index = if value ~= nil then table.find(values, value) else nil
	return values[((index or 0) % #values) + 1]
end

function Rules.room(room: string): Room
	local scene = N.Lighting.initial(room)
	return { scene = scene, volume = VOLUME[3] }
end

function Rules.control(state: Room, action: N.Control)
	if action == C.Volume then
		state.volume = cycle(VOLUME, state.volume)
	elseif action == C.Brightness then
		state.manual = cycle(LEVELS, state.manual)
	else
		state.scene = NEXT_SCENE[state.scene]
		state.manual = nil
	end
end

-- Central scene changes leave each room's audio settings alone.
function Rules.select(state: Room, scene: string)
	state.scene = scene
	state.manual = nil
end

function Rules.label(state: Room, action: N.Control): string
	if action == C.Volume then
		return `VOLUME {math.round(state.volume * 100)}%`
	end
	if action == C.Brightness then
		return if state.manual == nil then "BRIGHTNESS" else `BRIGHTNESS {math.round(state.manual * 100)}%`
	end
	return if action == C.Central then "ALL " .. state.scene else state.scene
end

-- Sun elevation is a normalised sine. Reduce the fill in daylight in
-- discrete steps so a moving sun does not rewrite every lens every frame.
function Rules.daylight(elevation: number): number
	return 1 - math.round(math.clamp(elevation, 0, 1) * 10) / 20
end

Rules.level = N.Lighting.level

function Rules.device(): Device
	return { active = false, level = 0, start = 0, gain = DEFAULT_GAIN, loop = false, synced = false }
end

-- A playing partner's epoch is supplied only for another deck in this room.
function Rules.press(state: Device, action: N.Device | N.Deck, now: number, partner: number?)
	if action == B.Fader then
		state.gain = cycle(VOLUME, state.gain)
	elseif action == B.Loop then
		state.loop = not state.loop
	elseif action == B.Cue then
		state.start = now
		state.synced = false
	elseif action == B.Sync then
		state.synced = partner ~= nil and not state.synced
		if state.synced and partner ~= nil then
			state.start = partner
		end
	elseif action == D.Fire then
		state.level = cycle(FIRE, state.level)
		state.active = state.level > 0
	else
		state.active = not state.active
		state.level = if state.active then 1 else 0
		if state.active then
			if state.synced and partner ~= nil then
				state.start = partner
			else
				state.start = now
				state.synced = false
			end
		end
	end
end

local HELD = table.freeze(
	{ [D.Glass] = true, [D.Wagashi] = true, [D.Mix] = true, [D.Mic] = true, [D.Sleeve] = true } :: { [string]: boolean }
)
function Rules.inHand(kind: string): boolean
	return HELD[kind] == true
end

-- Only one visitor can borrow a particular sleeve or microphone.
function Rules.loan(kind: string): boolean
	return kind == D.Sleeve or kind == D.Mic
end

-- A second visit puts a prop back. Mixing hands the actual drink to Eat.
function Rules.take(held: string?, action: N.Device): string?
	return if held == action or action == D.Mix then nil else action
end

-- Pose selection never forces a neighbour into a coupled pose.
function Rules.lean(side: number, wants: boolean, otherWants: boolean): number
	return if wants and otherWants then -side else 0
end

function Rules.canRest(kind: string): boolean
	return kind ~= P.Sit and kind ~= P.WC
end

function Rules.permitted(distance: number, reach: number, alive: boolean, clear: boolean): boolean
	return alive and clear and distance <= reach
end

-- Index only by a built action. An unrecognised kind registers no handler.
local deviceKeys: { [string]: N.Device } = {}
for _, value in N.Device do
	assert(type(value) == "string", "Residence93Rules: invalid Device key")
	deviceKeys[value] = value :: N.Device
end
local deckKeys: { [string]: N.Deck } = {}
for _, value in N.Deck do
	assert(type(value) == "string", "Residence93Rules: invalid Deck key")
	deckKeys[value] = value :: N.Deck
end
local poseKeys: { [string]: N.Pose } = {}
for _, value in N.Pose do
	assert(type(value) == "string", "Residence93Rules: invalid Pose key")
	poseKeys[value] = value :: N.Pose
end
local controlKeys: { [string]: N.Control } = {}
for _, value in N.Control do
	assert(type(value) == "string", "Residence93Rules: invalid Control key")
	controlKeys[value] = value :: N.Control
end
local slideKeys: { [string]: N.Slide } = {}
for _, value in N.Slide do
	assert(type(value) == "string", "Residence93Rules: invalid Slide key")
	slideKeys[value] = value :: N.Slide
end
Rules.Kinds = table.freeze({
	device = table.freeze(deviceKeys),
	deck = table.freeze(deckKeys),
	pose = table.freeze(poseKeys),
	control = table.freeze(controlKeys),
	slide = table.freeze(slideKeys),
})

-- A saved fitting can carry a retired stamp until the next rebuild.
-- Do not create a prompt, trigger or output state for an unknown kind.
function Rules.button(kind: string): boolean
	return deviceKeys[kind] ~= nil or deckKeys[kind] ~= nil or controlKeys[kind] ~= nil or slideKeys[kind] ~= nil
end

-- One signed start time represents both direction and current travel.
-- Epochs are server seconds. Zero means the authored, stationary pose.
local CLOTH_TIME = 1.6
function Rules.cloth(stamp: number, now: number): (number, boolean)
	if stamp == 0 then
		return 0, false
	end
	local phase = math.clamp((now - math.abs(stamp)) / CLOTH_TIME, 0, 1)
	return if stamp > 0 then phase else 1 - phase, phase < 1
end

function Rules.reverse(stamp: number, now: number): number
	local phase = Rules.cloth(stamp, now)
	return if stamp > 0 then -(now - (1 - phase) * CLOTH_TIME) else now - phase * CLOTH_TIME
end

-- Fold the moving fabric towards the fixed end of its track. Distances
-- and width are measured on the authored (parked) fabric in studs.
function Rules.fabric(distance: number, width: number, fraction: number): (number, number)
	local expansion = (1 / N.CurtainStack - 1) * fraction
	return distance * expansion, width * (1 + expansion)
end

function Rules.roller(height: number, stroke: number, fraction: number): (number, number)
	local travel = math.min(stroke, height * (1 - N.CurtainStack)) * fraction
	return travel / 2, height - travel
end

return table.freeze(Rules)
