--!strict
-- The pilot's input on this client (brief 69 items 3, 33, 34, 44, 45), read into SkyCarFlight's Input record each frame
-- while the local player pilots. The house's pattern (MoonInput): ContextActionService actions one step over Roblox's
-- High priority, sunk, bound only while piloting; no PlayerScripts' PlayerModule is read (the place ships none).
--   move and turn (SkyCarPilotAxes ranks the sources): Kit.SkyCar.Flight.Keys' Forward and Back (W, S, the up and
--     down arrows) move, Left and Right (A, D, the left and right arrows) turn, held; else its Stick (the gamepad's left
--     stick) moves with its Y and turns with its X past StickDeadzone; else, on a touch screen, Roblox's touch
--     thumbstick through the pilot's Humanoid.MoveDirection against the camera's level look
--   UP, DOWN and BOOST: Kit.SkyCar.Flight.Keys' Up (E, RT), Down (Q, LT) and Boost (Shift, the left stick's click),
--     held, or the touch HUD's buttons (SkyCarPilotState.held)
--   LOCK (L) and EXIT (Space, B): SkyCarPilotState.lock and .exit on the press. EXIT is bound one step over the others,
--     so Space exits (when low) and never jumps; the seat's jump itself is SkyCarClient's lock (its NoJump sink), held
--     while the local player pilots
-- A focused text box owns new key presses. Releases still end existing holds.
-- A key name that isn't an Enum.KeyCode warns once and binds nothing for it; a pilot with no Humanoid at bind warns
-- once and reads no touch move.
--   SkyCarPilotInput.new(keys, player) -> PilotInput   keys: Kit.SkyCar.Flight.Keys
--   SkyCarPilotInput.bind(input)        binds the actions (piloting starts)
--   SkyCarPilotInput.unbind(input)      unbinds them and lets every held key and the stick go (piloting ends)
--   SkyCarPilotInput.read(input, out)   this frame's input into out (SkyCarFlight.Input); allocates nothing
-- Types: Keys, PilotInput.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilotInput. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotInput.luau.
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

local SkyCarFlight = require("./SkyCarFlight")
local SkyCarFlightNames = require("./SkyCarFlightNames")
local SkyCarPilotAxes = require("./SkyCarPilotAxes")
local SkyCarPilotState = require("./SkyCarPilotState")

export type Keys = {
	Up: { string },
	Down: { string },
	Boost: { string },
	Lock: { string },
	Exit: { string },
	Forward: { string },
	Back: { string },
	Left: { string },
	Right: { string },
	Stick: { string },
	StickDeadzone: number,
}
export type PilotInput = {
	player: Player,
	codes: { [string]: { Enum.KeyCode } },
	held: { [string]: boolean },
	deadzone: number,
	-- the stick's last position (X right, Y forward), at rest when it ends
	stickX: number,
	stickY: number,
	-- the pilot's Humanoid, found at bind: its MoveDirection is the touch thumbstick's move
	humanoid: Humanoid?,
	warned: { [string]: boolean },
}

local MODULE = "SkyCarPilotInput: "
local ACTION, BUTTON, ROBLOX = SkyCarFlightNames.Action, SkyCarFlightNames.Button, SkyCarFlightNames.Roblox
local PRIORITY = Enum.ContextActionPriority.High.Value + 1
local BEGIN, SINK = Enum.UserInputState.Begin, Enum.ContextActionResult.Sink
local END, CANCEL = Enum.UserInputState.End, Enum.UserInputState.Cancel
local TOUCH = Enum.UserInputType.Touch
-- the held actions; each one's keys are Keys' entry of the same name
local HOLDS = table.freeze({
	ACTION.Up,
	ACTION.Down,
	ACTION.Boost,
	ACTION.Forward,
	ACTION.Back,
	ACTION.Left,
	ACTION.Right,
})

local SkyCarPilotInput = {}

local function warnOnce(input: PilotInput, what: string)
	if not input.warned[what] then
		input.warned[what] = true
		warn(MODULE .. what)
	end
end

local function codesOf(input: PilotInput, names: { string }): { Enum.KeyCode }
	local out = {}
	for _, name in names do
		local found: Enum.KeyCode? = nil
		for _, code in Enum.KeyCode:GetEnumItems() do
			if code.Name == name then
				found = code
			end
		end
		if found ~= nil then
			table.insert(out, found)
		else
			warnOnce(input, "no Enum.KeyCode " .. name .. "; nothing is bound to it")
		end
	end
	return out
end

function SkyCarPilotInput.new(keys: Keys, player: Player): PilotInput
	local input: PilotInput = {
		player = player,
		codes = {},
		held = {},
		deadzone = keys.StickDeadzone,
		stickX = 0,
		stickY = 0,
		humanoid = nil,
		warned = {},
	}
	input.codes[ACTION.Up] = codesOf(input, keys.Up)
	input.codes[ACTION.Down] = codesOf(input, keys.Down)
	input.codes[ACTION.Boost] = codesOf(input, keys.Boost)
	input.codes[ACTION.Lock] = codesOf(input, keys.Lock)
	input.codes[ACTION.Exit] = codesOf(input, keys.Exit)
	input.codes[ACTION.Forward] = codesOf(input, keys.Forward)
	input.codes[ACTION.Back] = codesOf(input, keys.Back)
	input.codes[ACTION.Left] = codesOf(input, keys.Left)
	input.codes[ACTION.Right] = codesOf(input, keys.Right)
	input.codes[ACTION.Stick] = codesOf(input, keys.Stick)
	return input
end

local function findHumanoid(input: PilotInput)
	local character = input.player.Character
	local found = if character ~= nil then character:FindFirstChildOfClass(ROBLOX.Humanoid) else nil
	if found ~= nil and found:IsA(ROBLOX.Humanoid) then
		input.humanoid = found :: Humanoid
	else
		input.humanoid = nil
		warnOnce(input, "no " .. ROBLOX.Humanoid .. " on the pilot; the touch thumbstick reads still")
	end
end

function SkyCarPilotInput.bind(input: PilotInput)
	findHumanoid(input)
	-- held from Begin to End or Cancel; an analog trigger's Change while held changes nothing
	local function hold(name: string, state: Enum.UserInputState): Enum.ContextActionResult
		if state == BEGIN and UserInputService:GetFocusedTextBox() ~= nil then
			return Enum.ContextActionResult.Pass
		end
		if state == BEGIN then
			input.held[name] = true
		elseif state == END or state == CANCEL then
			input.held[name] = false
		end
		return SINK
	end
	for _, name in HOLDS do
		ContextActionService:BindActionAtPriority(name, hold, false, PRIORITY, table.unpack(input.codes[name]))
	end
	-- the stick's position on each change, at rest when it ends
	ContextActionService:BindActionAtPriority(
		ACTION.Stick,
		function(_: string, state: Enum.UserInputState, object: InputObject)
			if state == END or state == CANCEL then
				input.stickX, input.stickY = 0, 0
			else
				input.stickX, input.stickY = object.Position.X, object.Position.Y
			end
			return SINK
		end,
		false,
		PRIORITY,
		table.unpack(input.codes[ACTION.Stick])
	)
	ContextActionService:BindActionAtPriority(ACTION.Lock, function(_: string, state: Enum.UserInputState)
		if state == BEGIN and UserInputService:GetFocusedTextBox() ~= nil then
			return Enum.ContextActionResult.Pass
		end
		if state == BEGIN then
			SkyCarPilotState.lock()
		end
		return SINK
	end, false, PRIORITY, table.unpack(input.codes[ACTION.Lock]))
	ContextActionService:BindActionAtPriority(ACTION.Exit, function(_: string, state: Enum.UserInputState)
		if state == BEGIN and UserInputService:GetFocusedTextBox() ~= nil then
			return Enum.ContextActionResult.Pass
		end
		if state == BEGIN then
			SkyCarPilotState.exit()
		end
		return SINK
	end, false, PRIORITY + 1, table.unpack(input.codes[ACTION.Exit]))
end

function SkyCarPilotInput.unbind(input: PilotInput)
	for _, name in HOLDS do
		ContextActionService:UnbindAction(name)
	end
	ContextActionService:UnbindAction(ACTION.Stick)
	ContextActionService:UnbindAction(ACTION.Lock)
	ContextActionService:UnbindAction(ACTION.Exit)
	table.clear(input.held)
	input.stickX, input.stickY = 0, 0
	input.humanoid = nil
end

-- the touch thumbstick's move and turn: on a touch screen only, so a seated Humanoid's MoveDirection never steers a
-- keyboard or gamepad pilot
local function touchAxes(input: PilotInput): (number, number)
	local humanoid = input.humanoid
	local camera = workspace.CurrentCamera
	if humanoid == nil or camera == nil or UserInputService:GetLastInputType() ~= TOUCH then
		return 0, 0
	end
	local dir, look = humanoid.MoveDirection, camera.CFrame.LookVector
	return SkyCarPilotAxes.world(dir.X, dir.Z, look.X, look.Z)
end

function SkyCarPilotInput.read(input: PilotInput, out: SkyCarFlight.Input)
	local held = input.held
	local keyMove, keyTurn = SkyCarPilotAxes.keys(
		held[ACTION.Forward] == true,
		held[ACTION.Back] == true,
		held[ACTION.Left] == true,
		held[ACTION.Right] == true
	)
	local stickMove, stickTurn = SkyCarPilotAxes.stick(input.stickX, input.stickY, input.deadzone)
	local touchMove, touchTurn = touchAxes(input)
	out.move, out.turn = SkyCarPilotAxes.pick(keyMove, keyTurn, stickMove, stickTurn, touchMove, touchTurn)
	out.up = held[ACTION.Up] == true or SkyCarPilotState.held(BUTTON.Up)
	out.down = held[ACTION.Down] == true or SkyCarPilotState.held(BUTTON.Down)
	out.boost = held[ACTION.Boost] == true or SkyCarPilotState.held(BUTTON.Boost)
end

return table.freeze(SkyCarPilotInput)
