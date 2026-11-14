--!strict
-- The pilot's input on this client (brief 69 items 3, 33, 34, 44, 45), read into SkyCarFlight's Input record each frame
-- while the local player pilots. The house's pattern (MoonInput): ContextActionService actions one step over Roblox's
-- High priority, sunk, bound only while piloting.
--   move and turn: the player's own controls (PlayerScripts' PlayerModule, its ControlModule's GetMoveVector), so WASD,
--     the arrows, the touch thumbstick and the gamepad's left stick all steer as they walk: forward and back move, left
--     and right turn. Without the controls (a custom PlayerModule) the stick reads still, warned once
--   UP, DOWN and BOOST: Kit.SkyCar.Flight.Keys' Up (E, RT), Down (Q, LT) and Boost (Shift, the left stick's click),
--     held, or the touch HUD's buttons (SkyCarPilotState.held)
--   LOCK (L) and EXIT (Space, B): SkyCarPilotState.lock and .exit on the press. EXIT is bound one step over the others,
--     so Space exits (when low) and never jumps; the seat's jump itself is SkyCarClient's lock (its NoJump sink), held
--     while the local player pilots
-- A key name that isn't an Enum.KeyCode warns once and binds nothing for it.
--   SkyCarPilotInput.new(keys, player) -> PilotInput   keys: Kit.SkyCar.Flight.Keys
--   SkyCarPilotInput.bind(input)        binds the actions (piloting starts)
--   SkyCarPilotInput.unbind(input)      unbinds them and lets every held key go (piloting ends)
--   SkyCarPilotInput.read(input, out)   this frame's input into out (SkyCarFlight.Input); allocates nothing
-- Types: Keys, PilotInput.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilotInput. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotInput.luau.
local ContextActionService = game:GetService("ContextActionService")

local SkyCarFlight = require("./SkyCarFlight")
local SkyCarFlightNames = require("./SkyCarFlightNames")
local SkyCarPilotState = require("./SkyCarPilotState")

export type Keys = {
	Up: { string },
	Down: { string },
	Boost: { string },
	Lock: { string },
	Exit: { string },
}
export type PilotInput = {
	player: Player,
	codes: { [string]: { Enum.KeyCode } },
	held: { [string]: boolean },
	-- the player's ControlModule (dynamic: Roblox's own script), found at the first bind
	controls: any,
	warned: { [string]: boolean },
}

local MODULE = "SkyCarPilotInput: "
local ACTION, BUTTON, ROBLOX = SkyCarFlightNames.Action, SkyCarFlightNames.Button, SkyCarFlightNames.Roblox
local PRIORITY = Enum.ContextActionPriority.High.Value + 1
local BEGIN, SINK = Enum.UserInputState.Begin, Enum.ContextActionResult.Sink
-- the held actions and their keys' names in Keys
local HOLDS = table.freeze({ ACTION.Up, ACTION.Down, ACTION.Boost })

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
	local input: PilotInput = { player = player, codes = {}, held = {}, controls = nil, warned = {} }
	input.codes[ACTION.Up] = codesOf(input, keys.Up)
	input.codes[ACTION.Down] = codesOf(input, keys.Down)
	input.codes[ACTION.Boost] = codesOf(input, keys.Boost)
	input.codes[ACTION.Lock] = codesOf(input, keys.Lock)
	input.codes[ACTION.Exit] = codesOf(input, keys.Exit)
	return input
end

local function findControls(input: PilotInput)
	if input.controls ~= nil then
		return
	end
	local scripts = input.player:FindFirstChild(ROBLOX.PlayerScripts)
	local module = if scripts ~= nil then scripts:FindFirstChild(ROBLOX.PlayerModule) else nil
	if module == nil or not module:IsA(ROBLOX.ModuleScript) then
		warnOnce(input, "no " .. ROBLOX.PlayerModule .. "; the stick reads still")
		return
	end
	local ok, playerModule = pcall(require, module :: ModuleScript)
	local controls = if ok and type(playerModule) == "table" then playerModule:GetControls() else nil
	if controls == nil then
		warnOnce(input, ROBLOX.PlayerModule .. " gave no controls; the stick reads still")
		return
	end
	input.controls = controls
end

function SkyCarPilotInput.bind(input: PilotInput)
	findControls(input)
	-- held from Begin to End or Cancel; an analog trigger's Change while held changes nothing
	local function hold(name: string, state: Enum.UserInputState): Enum.ContextActionResult
		if state == BEGIN then
			input.held[name] = true
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			input.held[name] = false
		end
		return SINK
	end
	for _, name in HOLDS do
		ContextActionService:BindActionAtPriority(name, hold, false, PRIORITY, table.unpack(input.codes[name]))
	end
	ContextActionService:BindActionAtPriority(ACTION.Lock, function(_: string, state: Enum.UserInputState)
		if state == BEGIN then
			SkyCarPilotState.lock()
		end
		return SINK
	end, false, PRIORITY, table.unpack(input.codes[ACTION.Lock]))
	ContextActionService:BindActionAtPriority(ACTION.Exit, function(_: string, state: Enum.UserInputState)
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
	ContextActionService:UnbindAction(ACTION.Lock)
	ContextActionService:UnbindAction(ACTION.Exit)
	table.clear(input.held)
end

function SkyCarPilotInput.read(input: PilotInput, out: SkyCarFlight.Input)
	local held = input.held
	local controls = input.controls
	local move: Vector3 = if controls ~= nil then controls:GetMoveVector() else Vector3.zero
	-- the controls' move vector: +X right, -Z forward
	out.move, out.turn = -move.Z, move.X
	out.up = held[ACTION.Up] == true or SkyCarPilotState.held(BUTTON.Up)
	out.down = held[ACTION.Down] == true or SkyCarPilotState.held(BUTTON.Down)
	out.boost = held[ACTION.Boost] == true or SkyCarPilotState.held(BUTTON.Boost)
end

return table.freeze(SkyCarPilotInput)
