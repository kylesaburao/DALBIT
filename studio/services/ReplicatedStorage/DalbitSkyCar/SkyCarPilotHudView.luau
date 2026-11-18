--!strict
-- What the player sky car's flying screens show (brief 69 items 18, 20, 28, 33, 34, 44, 45, 53, 54; the boards
-- docs/ui-spec/player-sky-car/Pilot.dc.html at sky-car-69-boards 78423e104): the one mapping from the pilot's readout
-- (SkyCarPilotState.readout) to the panel's words, its controls' looks and its toast. Pure Luau, no Roblox API: the
-- words come in from Kit.SkyCar.Screen, the keys from Kit.SkyCar.Flight.Keys, so the offline test drives it.
--   SkyCarPilotHudView.state(r, words) -> string       the state word: BOOST while BOOST is held, else CLIMB (UP held),
--       DESCEND (DOWN held), CRUISE (moving) or HOVER (the car holds its hover, speed 0); UP and DOWN together cancel
--   SkyCarPilotHudView.states(words) -> { string }     every state word, the state slot's reserve (the board: the slot
--       holds its widest word, so nothing moves)
--   SkyCarPilotHudView.metres(studs, metersPerStud) -> number   whole metres, never negative
--   SkyCarPilotHudView.speed(studs, words, metersPerStud) -> string    "31 M/S": whole metres per second
--   SkyCarPilotHudView.height(studs, words, metersPerStud) -> string   "310 M": whole metres, the HEIGHT readout of the
--       altitude (Readout.altitude)
--   SkyCarPilotHudView.altitude(y, street) -> number   Root's world height y over the street's (nil street: the world's
--       zero plane): the HEIGHT readout's studs, no ray, so streaming cannot break it
--   SkyCarPilotHudView.clearance(studs, words, metersPerStud, reach) -> string   "4 M BELOW": the clearance line, whole
--       metres to the surface below; "" (the line hidden) on a probe miss (nil) or beyond reach studs
--   SkyCarPilotHudView.caps(keys, input, prefix) -> Caps    the key caps the desktop panel draws: LOCK's (L) on a keyboard and
--       EXIT's (SPACE on a keyboard, B on a gamepad); none on touch. The UP, DOWN and BOOST caps are never drawn (item 54).
--       keys: Kit.SkyCar.Flight.Keys (Enum.KeyCode names); prefix: the gamepad names' prefix (HousePromptRules.Name.GamepadPrefix)
--   SkyCarPilotHudView.controls(r, input, words, caps) -> Controls   the pilot's controls: LOCK (Lit while the seats are
--       limited to friends, then reads LOCKED), EXIT (Unavailable up high but still pressable: item 53), and on touch the
--       UP, DOWN and BOOST buttons (Lit while held); never on a gamepad or keyboard
--   SkyCarPilotHudView.toast(limit, tooHigh, words) -> string?   TOO HIGH while EXIT's answer shows, else TURN BACK
--       while the car is at a limit, else nil
--   SkyCarPilotHudView.marker(studs, words, metersPerStud) -> string   the indoor summon marker's label (item 9): "SKY CAR 42 M",
--       the car's distance in whole metres
--   SkyCarPilotHudView.passenger(r, name, words, metersPerStud, reach) -> Passenger   the passenger panel's words: title, the
--       pilot's name in its own case, speed, height and the clearance line; no state word, no controls (Parts section 7)
-- Names: Input, Look. Types: Look, Input, Readout, Words, Keys, Caps, Controls, Control, Passenger.
-- Test: tests/skycar_pilot_hud_view.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilotHudView. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHudView.luau.
export type Look = "Rest" | "Lit" | "Unavailable"
-- the last input's kind, HousePromptRules.Input's words (Keyboard, Gamepad, Touch): a plain string, since that module's
-- literal union is its own type and this module loads offline without it
export type Input = string
-- the flying readout's fields the screens read (SkyCarPilotState.Readout's)
export type Readout = {
	speed: number,
	height: number,
	altitude: number,
	clearance: number?,
	limit: boolean,
	low: boolean,
	stopped: boolean,
	locked: boolean,
	up: boolean,
	down: boolean,
	boost: boolean,
}
-- Kit.SkyCar.Screen.Words, the ones the flying screens read
export type Words = {
	Title: string,
	Hover: string,
	Climb: string,
	Descend: string,
	Cruise: string,
	Boost: string,
	Up: string,
	Down: string,
	Speed: string,
	Height: string,
	SpeedFormat: string,
	HeightFormat: string,
	ClearanceFormat: string,
	Lock: string,
	Locked: string,
	Exit: string,
	MarkerFormat: string,
	TooHigh: string,
	TurnBack: string,
}
export type Keys = { Lock: { string }, Exit: { string } }
export type Caps = { lock: string?, exit: string? }
-- one control: its words, its state and its key cap (nil: none)
export type Control = { text: string, state: Look, cap: string? }
export type Controls = { lock: Control, exit: Control, up: Control?, down: Control?, boost: Control? }
export type Passenger = { title: string, pilot: string, speed: string, height: string, clearance: string }

local Input: { Keyboard: Input, Gamepad: Input, Touch: Input } =
	table.freeze({ Keyboard = "Keyboard", Gamepad = "Gamepad", Touch = "Touch" })
-- a control's look; the glue maps each to the house Button's state (HudNames.ButtonState)
local Look: { Rest: Look, Lit: Look, Unavailable: Look } =
	table.freeze({ Rest = "Rest" :: Look, Lit = "Lit" :: Look, Unavailable = "Unavailable" :: Look })
local State = Look

local SkyCarPilotHudView = {}

SkyCarPilotHudView.Input = Input
SkyCarPilotHudView.Look = Look

function SkyCarPilotHudView.state(r: Readout, words: Words): string
	if r.boost then
		return words.Boost
	elseif r.up and not r.down then
		return words.Climb
	elseif r.down and not r.up then
		return words.Descend
	elseif r.stopped then
		return words.Hover
	end
	return words.Cruise
end

function SkyCarPilotHudView.states(words: Words): { string }
	return { words.Hover, words.Climb, words.Descend, words.Cruise, words.Boost }
end

function SkyCarPilotHudView.metres(studs: number, metersPerStud: number): number
	return math.floor(math.max(studs, 0) * metersPerStud + 0.5)
end

local metres = SkyCarPilotHudView.metres

function SkyCarPilotHudView.speed(studs: number, words: Words, metersPerStud: number): string
	return string.format(words.SpeedFormat, metres(studs, metersPerStud))
end

function SkyCarPilotHudView.height(studs: number, words: Words, metersPerStud: number): string
	return string.format(words.HeightFormat, metres(studs, metersPerStud))
end

function SkyCarPilotHudView.altitude(y: number, street: number?): number
	return if street ~= nil then y - street else y
end

function SkyCarPilotHudView.clearance(studs: number?, words: Words, metersPerStud: number, reach: number): string
	if studs == nil or studs > reach then
		return ""
	end
	return string.format(words.ClearanceFormat, metres(studs, metersPerStud))
end

-- the first key of `names` that is (or is not) a gamepad button
local function keyOf(names: { string }, prefix: string, pad: boolean): string?
	for _, name in names do
		local isPad = string.sub(name, 1, #prefix) == prefix and #name > #prefix
		if isPad == pad then
			return if pad then string.sub(name, #prefix + 1) else string.upper(name)
		end
	end
	return nil
end

function SkyCarPilotHudView.caps(keys: Keys, input: Input, prefix: string): Caps
	if input == Input.Touch then
		return { lock = nil, exit = nil }
	elseif input == Input.Gamepad then
		-- the gamepad's LOCK has no button (L is a key): only EXIT's B is drawn
		return { lock = nil, exit = keyOf(keys.Exit, prefix, true) }
	end
	return { lock = keyOf(keys.Lock, prefix, false), exit = keyOf(keys.Exit, prefix, false) }
end

local function held(text: string, on: boolean): Control
	return { text = text, state = if on then State.Lit else State.Rest, cap = nil }
end

function SkyCarPilotHudView.controls(r: Readout, input: Input, words: Words, caps: Caps): Controls
	local controls: Controls = {
		lock = {
			text = if r.locked then words.Locked else words.Lock,
			state = if r.locked then State.Lit else State.Rest,
			cap = caps.lock,
		},
		-- up high the button looks Unavailable (item 53); the glue still routes its press to TOO HIGH
		exit = { text = words.Exit, state = if r.low then State.Rest else State.Unavailable, cap = caps.exit },
		up = nil,
		down = nil,
		boost = nil,
	}
	if input == Input.Touch then
		controls.up = held(words.Up, r.up)
		controls.down = held(words.Down, r.down)
		controls.boost = held(words.Boost, r.boost)
	end
	return controls
end

function SkyCarPilotHudView.toast(limit: boolean, tooHigh: boolean, words: Words): string?
	if tooHigh then
		return words.TooHigh
	elseif limit then
		return words.TurnBack
	end
	return nil
end

function SkyCarPilotHudView.marker(studs: number, words: Words, metersPerStud: number): string
	return string.format(words.MarkerFormat, metres(studs, metersPerStud))
end

function SkyCarPilotHudView.passenger(
	r: Readout,
	name: string,
	words: Words,
	metersPerStud: number,
	reach: number
): Passenger
	return {
		title = words.Title,
		pilot = name,
		speed = SkyCarPilotHudView.speed(r.speed, words, metersPerStud),
		height = SkyCarPilotHudView.height(r.altitude, words, metersPerStud),
		clearance = SkyCarPilotHudView.clearance(r.clearance, words, metersPerStud, reach),
	}
end

return table.freeze(SkyCarPilotHudView)
