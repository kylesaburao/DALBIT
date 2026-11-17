--!strict
-- The pilot's one shared state on this client (brief 69 items 20, 44, 53; docs/ops/rules.md "Code quality": shared
-- state in one explicit module that names its owner). Owner: SkyCarPilot (ReplicatedStorage.DalbitSkyCar.SkyCarPilot),
-- which writes the readout each frame while the local player pilots and fires the flight's edges. Its readers and
-- writers, each through this API alone:
--   - the flying HUD (the boards at sky-car-69-boards 78423e104): reads the readout and follows onChanged; its touch UP,
--     DOWN and BOOST buttons call press; its LOCK and EXIT buttons call lock and exit; onTooHigh flashes TOO HIGH on
--     EXIT's press up high (item 53);
--   - the pilot rules' glue (sky-car-69-rules): sets the lock and exit actions (wire), the locked flag (setLocked), and
--     follows onFlew and onTouchdown for the MOON goals.
-- Pure Luau, no Roblox API.
--   SkyCarPilotState.readout: Readout   piloting, speed (studs/s), height (studs to the surface below, item 46, the flags' own),
--                                       altitude (Root over the street, the HUD's HEIGHT), clearance (studs to the
--                                       surface below, nil on a miss: the HUD's clearance line), limit
--                                       (TURN BACK, item 28), low (EXIT allowed, item 18), stopped (item 13), locked
--                                       (item 13's LOCK), up, down and boost (the pilot's UP, DOWN and BOOST held, by
--                                       key, trigger or touch button: the HUD's state word); read only
--   SkyCarPilotState.onChanged(fn) -> () -> ()   fn() when piloting, a flag, or the whole studs of speed, height, altitude
--                                       or clearance change; returns its disconnect
--   SkyCarPilotState.press(button, down)   a touch button (SkyCarFlightNames.Button) held or let go
--   SkyCarPilotState.held(button) -> boolean   a touch button held (SkyCarPilot reads it with the keys)
--   SkyCarPilotState.lock()             the pilot's LOCK (L, or the HUD): the wired lock action
--   SkyCarPilotState.exit()             the pilot's EXIT (Space, B, or the HUD): the wired exit action when low,
--                                       otherwise onTooHigh's listeners (no standing line, item 53)
--   SkyCarPilotState.wire(actions)      { lock: () -> (), exit: () -> () }; until wired a press warns and does nothing
--   SkyCarPilotState.setLocked(on)      the seats' lock as the rules hold it
--   SkyCarPilotState.onTooHigh(fn), .onFlew(fn), .onTouchdown(fn(roof))   -> disconnect
--   SkyCarPilotState.publish(fields, held)   the owner's frame: piloting, the flight's readout fields and the held UP,
--                                       DOWN and BOOST; fires onChanged
--   SkyCarPilotState.flew(), .touchdown(roof)   the owner's edges
--   SkyCarPilotState.release()          the owner's end of piloting: every held button let go, piloting off
-- Types: Readout, Actions, Fields.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilotState. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotState.luau.
local SkyCarFlightNames = require("./SkyCarFlightNames")

type Button = SkyCarFlightNames.Button

export type Readout = {
	piloting: boolean,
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
-- the pilot's held climb and boost inputs (SkyCarFlight.Input's)
export type Held = { up: boolean, down: boolean, boost: boolean }
export type Actions = { lock: () -> (), exit: () -> () }
export type Fields = {
	speed: number,
	height: number,
	altitude: number,
	clearance: number?,
	limit: boolean,
	low: boolean,
	stopped: boolean,
}

local MODULE = "SkyCarPilotState: "

local readout: Readout = {
	piloting = false,
	speed = 0,
	height = 0,
	altitude = 0,
	clearance = nil,
	limit = false,
	low = false,
	stopped = true,
	locked = false,
	up = false,
	down = false,
	boost = false,
}
local buttons: { [Button]: boolean } = {}
local actions: Actions? = nil

type Listeners<T...> = { (T...) -> () }
local changed: Listeners<> = {}
local tooHigh: Listeners<> = {}
local flewers: Listeners<> = {}
local downs: Listeners<boolean> = {}

local function listen<T...>(list: Listeners<T...>, fn: (T...) -> ()): () -> ()
	table.insert(list, fn)
	return function()
		local i = table.find(list, fn)
		if i ~= nil then
			table.remove(list, i)
		end
	end
end

local function fire(list: Listeners<>)
	for _, fn in table.clone(list) do
		fn()
	end
end

local SkyCarPilotState = {}

SkyCarPilotState.readout = readout

function SkyCarPilotState.onChanged(fn: () -> ()): () -> ()
	return listen(changed, fn)
end

function SkyCarPilotState.onTooHigh(fn: () -> ()): () -> ()
	return listen(tooHigh, fn)
end

function SkyCarPilotState.onFlew(fn: () -> ()): () -> ()
	return listen(flewers, fn)
end

function SkyCarPilotState.onTouchdown(fn: (roof: boolean) -> ()): () -> ()
	return listen(downs, fn)
end

function SkyCarPilotState.press(button: Button, down: boolean)
	buttons[button] = down
end

function SkyCarPilotState.held(button: Button): boolean
	return buttons[button] == true
end

function SkyCarPilotState.wire(a: Actions)
	actions = a
end

function SkyCarPilotState.lock()
	local a = actions
	if a == nil then
		warn(MODULE .. "LOCK before the pilot rules wired it; it does nothing")
		return
	end
	a.lock()
end

function SkyCarPilotState.exit()
	if not readout.low then
		fire(tooHigh)
		return
	end
	local a = actions
	if a == nil then
		warn(MODULE .. "EXIT before the pilot rules wired it; it does nothing")
		return
	end
	a.exit()
end

local function set(piloting: boolean, f: Fields?, held: Held?)
	local r = readout
	local was = r.piloting ~= piloting
	r.piloting = piloting
	if f ~= nil then
		was = was
			or math.floor(r.speed) ~= math.floor(f.speed)
			or math.floor(r.height) ~= math.floor(f.height)
			or math.floor(r.altitude) ~= math.floor(f.altitude)
			or (r.clearance == nil) ~= (f.clearance == nil)
			or (r.clearance ~= nil and f.clearance ~= nil and math.floor(r.clearance) ~= math.floor(f.clearance))
			or r.limit ~= f.limit
			or r.low ~= f.low
			or r.stopped ~= f.stopped
		r.speed, r.height, r.limit, r.low, r.stopped = f.speed, f.height, f.limit, f.low, f.stopped
		r.altitude, r.clearance = f.altitude, f.clearance
	end
	if held ~= nil then
		was = was or r.up ~= held.up or r.down ~= held.down or r.boost ~= held.boost
		r.up, r.down, r.boost = held.up, held.down, held.boost
	elseif not piloting then
		was = was or r.up or r.down or r.boost
		r.up, r.down, r.boost = false, false, false
	end
	if was then
		fire(changed)
	end
end

function SkyCarPilotState.setLocked(on: boolean)
	if readout.locked ~= on then
		readout.locked = on
		fire(changed)
	end
end

function SkyCarPilotState.publish(f: Fields, held: Held)
	set(true, f, held)
end

function SkyCarPilotState.flew()
	fire(flewers)
end

function SkyCarPilotState.touchdown(roof: boolean)
	for _, fn in table.clone(downs) do
		fn(roof)
	end
end

function SkyCarPilotState.release()
	table.clear(buttons)
	set(false, nil, nil)
end

return table.freeze(SkyCarPilotState)
