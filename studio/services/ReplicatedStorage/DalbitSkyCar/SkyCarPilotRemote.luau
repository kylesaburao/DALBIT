--!strict
-- The player sky car screens' one client of the pilot remote (brief 69; SkyCarPilotNames.Remote, ReplicatedStorage.
-- DalbitSkyCar): typed verbs out, parsed replies in, so no screen touches the RemoteEvent or an untyped payload. The
-- protocol is the glue's (SkyCarPilotRemotes' header): the client fires (verb, arg?) with a SkyCarPilotNames.Verb; the
-- server answers (reply, payload...) with a SkyCarPilotNames.Reply. A reply that doesn't parse is dropped with a warning.
-- Pure Luau over a Wire (the glue wraps the RemoteEvent), so the offline test drives it with a fake wire.
--   SkyCarPilotRemote.link(wire) -> Client       a client over `wire` { fire(verb, arg?), listen(fn) -> disconnect, warn(message) }
--   SkyCarPilotRemote.connect(remote) -> Client  a client over a RemoteEvent (SkyCarPilotRemote.link of its FireServer and
--                                                OnClientEvent)
--   client.disconnect()              releases this client’s wire subscription at the end of its screen lifetime
--   client.summon()                  SUMMON SKY CAR
--   client.sendAway(car)             SEND AWAY: nil sends the sender's own car (instant); a registry number is staff's send of
--                                    another player's car (Rows' row.car)
--   client.lock(), client.unlock()   the pilot's LOCK on and off
--   client.exit()                    the pilot steps out
--   client.askSection(), client.askRows()   the VIP tab's state; the staff panel's rows (staff only)
--   client.onSection(fn(section)), client.onRows(fn(rows)), client.onFailed(fn(failed))   -> disconnect
--   SkyCarPilotRemote.parseSection(payload), .parseRows(payload), .parseFailed(what, reason)   one reply's payload, typed,
--                                    or nil when it isn't the shape
-- Types: Section, Row, Failed, Wire, Client.
-- Test: tests/skycar_pilot_remote.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilotRemote. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotRemote.luau.
local SkyCarPilotNames = require("./SkyCarPilotNames")

local MODULE = "SkyCarPilotRemote: "
local VERB, REPLY = SkyCarPilotNames.Verb, SkyCarPilotNames.Reply
-- the payload tables' field names, as the glue sends them
local FIELD = table.freeze({
	summon = "summon",
	wait = "wait",
	readyAt = "readyAt",
	getVip = "getVip",
	sendAway = "sendAway",
	car = "car",
	plate = "plate",
	pilot = "pilot",
	riders = "riders",
})

-- the VIP tab's state (the server's Section reply): the summon button's state, whole seconds of wait left when sent and
-- the workspace:GetServerTimeNow() at which it is ready (count down to it), GET VIP shown, SEND AWAY shown, the car's
-- registry number
export type Section = {
	summon: string,
	wait: number,
	readyAt: number,
	getVip: boolean,
	sendAway: boolean,
	car: number?,
}
-- a staff row: the car's registry number, its plate's word, the pilot's display name, the riders aboard besides the pilot
export type Row = { car: number, plate: string, pilot: string, riders: number }
-- a refusal: the verb or prompt refused (SkyCarPilotNames.Verb or Prompt) and why (SkyCarPilotNames.Reason)
export type Failed = { what: string, reason: string }

export type Wire = {
	fire: (verb: string, arg: number?) -> (),
	listen: (fn: (reply: unknown, a: unknown, b: unknown) -> ()) -> () -> (),
	warn: (message: string) -> (),
}
export type Client = {
	disconnect: () -> (),
	summon: () -> (),
	sendAway: (car: number?) -> (),
	lock: () -> (),
	unlock: () -> (),
	exit: () -> (),
	askSection: () -> (),
	askRows: () -> (),
	onSection: (fn: (Section) -> ()) -> () -> (),
	onRows: (fn: ({ Row }) -> ()) -> () -> (),
	onFailed: (fn: (Failed) -> ()) -> () -> (),
}

local SkyCarPilotRemote = {}

local function field(t: { [unknown]: unknown }, name: string): unknown
	return t[name]
end

function SkyCarPilotRemote.parseSection(payload: unknown): Section?
	if type(payload) ~= "table" then
		return nil
	end
	local t = payload :: { [unknown]: unknown }
	local summon, wait, readyAt = field(t, FIELD.summon), field(t, FIELD.wait), field(t, FIELD.readyAt)
	local getVip, sendAway, car = field(t, FIELD.getVip), field(t, FIELD.sendAway), field(t, FIELD.car)
	if type(summon) ~= "string" or type(wait) ~= "number" or type(readyAt) ~= "number" then
		return nil
	elseif type(getVip) ~= "boolean" or type(sendAway) ~= "boolean" then
		return nil
	elseif car ~= nil and type(car) ~= "number" then
		return nil
	end
	local carNumber: number? = if type(car) == "number" then car else nil
	return { summon = summon, wait = wait, readyAt = readyAt, getVip = getVip, sendAway = sendAway, car = carNumber }
end

function SkyCarPilotRemote.parseRows(payload: unknown): { Row }?
	if type(payload) ~= "table" then
		return nil
	end
	local rows: { Row } = {}
	for _, entry in payload :: { unknown } do
		if type(entry) ~= "table" then
			return nil
		end
		local t = entry :: { [unknown]: unknown }
		local car, plate, pilot, riders =
			field(t, FIELD.car), field(t, FIELD.plate), field(t, FIELD.pilot), field(t, FIELD.riders)
		if type(car) ~= "number" or type(plate) ~= "string" or type(pilot) ~= "string" or type(riders) ~= "number" then
			return nil
		end
		table.insert(rows, { car = car, plate = plate, pilot = pilot, riders = riders })
	end
	return rows
end

function SkyCarPilotRemote.parseFailed(what: unknown, reason: unknown): Failed?
	if type(what) ~= "string" or type(reason) ~= "string" then
		return nil
	end
	return { what = what, reason = reason }
end

-- listeners of one reply kind
type Listeners<T> = { (T) -> () }

local function notify<T>(list: Listeners<T>, value: T)
	for _, fn in table.clone(list) do
		fn(value)
	end
end

local function listen<T>(list: Listeners<T>, fn: (T) -> ()): () -> ()
	table.insert(list, fn)
	return function()
		local at = table.find(list, fn)
		if at ~= nil then
			table.remove(list, at)
		end
	end
end

function SkyCarPilotRemote.link(wire: Wire): Client
	local sections: Listeners<Section> = {}
	local rows: Listeners<{ Row }> = {}
	local failures: Listeners<Failed> = {}
	local disconnect = wire.listen(function(reply: unknown, a: unknown, b: unknown)
		if reply == REPLY.Section then
			local section = SkyCarPilotRemote.parseSection(a)
			if section == nil then
				wire.warn(MODULE .. "a Section reply isn't the protocol's shape; dropped")
				return
			end
			notify(sections, section)
		elseif reply == REPLY.Rows then
			local list = SkyCarPilotRemote.parseRows(a)
			if list == nil then
				wire.warn(MODULE .. "a Rows reply isn't the protocol's shape; dropped")
				return
			end
			notify(rows, list)
		elseif reply == REPLY.Failed then
			local failed = SkyCarPilotRemote.parseFailed(a, b)
			if failed == nil then
				wire.warn(MODULE .. "a Failed reply isn't the protocol's shape; dropped")
				return
			end
			notify(failures, failed)
		end
	end)
	local client: Client = {
		disconnect = disconnect,
		summon = function()
			wire.fire(VERB.Summon, nil)
		end,
		sendAway = function(car: number?)
			wire.fire(VERB.SendAway, car)
		end,
		lock = function()
			wire.fire(VERB.Lock, nil)
		end,
		unlock = function()
			wire.fire(VERB.Unlock, nil)
		end,
		exit = function()
			wire.fire(VERB.Exit, nil)
		end,
		askSection = function()
			wire.fire(VERB.Section, nil)
		end,
		askRows = function()
			wire.fire(VERB.Rows, nil)
		end,
		onSection = function(fn: (Section) -> ())
			return listen(sections, fn)
		end,
		onRows = function(fn: ({ Row }) -> ())
			return listen(rows, fn)
		end,
		onFailed = function(fn: (Failed) -> ())
			return listen(failures, fn)
		end,
	}
	return client
end

function SkyCarPilotRemote.connect(remote: RemoteEvent): Client
	return SkyCarPilotRemote.link({
		fire = function(verb: string, arg: number?)
			if arg == nil then
				remote:FireServer(verb)
			else
				remote:FireServer(verb, arg)
			end
		end,
		warn = function(message: string)
			warn(message)
		end,
		listen = function(fn: (reply: unknown, a: unknown, b: unknown) -> ()): () -> ()
			local connection = remote.OnClientEvent:Connect(fn)
			return function()
				connection:Disconnect()
			end
		end,
	})
end

return table.freeze(SkyCarPilotRemote)
