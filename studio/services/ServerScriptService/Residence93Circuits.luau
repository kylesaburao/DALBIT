--!strict
-- Session-local circuits. Server actions write to the real appliances, not
-- to a player selection. The displays in one karaoke room share transport.
local Shared = require("./Residence93Shared")
local Hands = require("./Residence93Hands")
local N, Rules = Shared.Names, Shared.Rules
local A, C, D, B = N.Attr, N.Control, N.Device, N.Deck
local MEDIA = table.freeze({ [D.Deck] = true, [D.Vinyl] = true } :: { [string]: boolean })
local TEXT = table.freeze({
	[D.Jet] = "JET",
	[D.Shower] = "SHOWER",
	[D.Bidet] = "BIDET",
	[D.Fire] = "HEARTH",
	[D.Wok] = "WOK",
	[D.Laundry] = "LAUNDRY",
	[D.Piano] = "PIANO",
	[D.TV] = "TV",
	[D.Cinema] = "PROJECTOR",
	[D.Karaoke] = "KARAOKE",
	[D.Deck] = "DECK",
	[D.Vinyl] = "VINYL",
	[D.Mic] = "MICROPHONE",
	[D.Sleeve] = "BORROW RECORD",
	[D.Mix] = "MIX HIGHBALL",
	[D.Glass] = "GLASS",
	[D.Wagashi] = "WAGASHI",
	[B.Fader] = "FADER",
	[B.Cue] = "CUE",
	[B.Sync] = "SYNC",
	[B.Loop] = "LOOP",
} :: { [string]: string })
local CYCLE = table.freeze({
	[D.Bidet] = 5,
	[D.Laundry] = 30,
	[D.Shower] = 120,
	[D.Wok] = 45,
} :: { [string]: number })

type Switch = Shared.Device | Shared.Deck
type Controls = { [ProximityPrompt]: Switch }
type Output = { kind: Shared.Device, state: Shared.DeviceState, controls: Controls, timer: thread? }
type Room = {
	state: Shared.RoomState,
	lamps: { Instance },
	ambience: { Instance },
	controls: { [ProximityPrompt]: Shared.Control },
	outputs: { [BasePart]: Output },
}
export type Circuits = {
	room: (key: string) -> Room,
	switch: (room: Room, kind: Shared.Control, button: BasePart, prompt: ProximityPrompt) -> (Player) -> (),
	output: (room: Room, target: BasePart, kind: Switch, prompt: ProximityPrompt) -> (Player) -> (),
	start: () -> (),
}

local function apply(room: Room)
	for _, lamp in room.lamps do
		lamp:SetAttribute(A.Level, room.state.manual)
		lamp:SetAttribute(A.Scene, room.state.scene)
	end
	for _, source in room.ambience do
		source:SetAttribute(A.Volume, room.state.volume)
	end
	for prompt, kind: Shared.Control in room.controls do
		prompt.ActionText = Rules.label(room.state, kind)
	end
end

local function label(kind: Switch, s: Shared.DeviceState): string
	local word = TEXT[kind]
	if kind == B.Fader then
		return `{word} {math.round(s.gain * 100)}%`
	elseif kind == B.Sync then
		return if s.synced then "UNSYNC" else word
	elseif kind == B.Loop then
		return if s.loop then "END LOOP" else word
	elseif kind == B.Cue or Rules.inHand(kind) then
		return word
	elseif kind == D.Fire then
		return `{word} {math.round(s.level * 100)}%`
	end
	return word .. (if s.active then " OFF" else " ON")
end

local function publish(target: BasePart, device: Output)
	local s = device.state
	if MEDIA[device.kind] == true then
		target:SetAttribute(A.Gain, s.gain)
		target:SetAttribute(A.Synced, s.synced)
		target:SetAttribute(A.Loop, s.loop)
	end
	target:SetAttribute(A.Start, s.start)
	target:SetAttribute(A.Level, s.level)
	target:SetAttribute(A.Active, s.active)
	for prompt, kind: Switch in device.controls do
		prompt.ActionText = label(kind, s)
		if Rules.loan(kind) then
			prompt.Enabled = not s.active
		end
	end
end

local function stopTimer(device: Output)
	if device.timer ~= nil then
		task.cancel(device.timer)
		device.timer = nil
	end
end

local function send(room: Room, target: BasePart, device: Output)
	publish(target, device)
	if device.kind == D.Karaoke then
		for peer, other in room.outputs do
			if peer ~= target and other.kind == device.kind then
				other.state = table.clone(device.state)
				publish(peer, other)
			end
		end
	end
	stopTimer(device)
	local seconds = CYCLE[device.kind]
	if device.state.active and seconds ~= nil then
		device.timer = task.delay(seconds, function()
			device.timer = nil
			Rules.press(device.state, device.kind, workspace:GetServerTimeNow(), nil)
			publish(target, device)
		end)
	end
end

local function partner(room: Room, device: Output): number?
	local start: number? = nil
	for _, other in room.outputs do
		if other ~= device and other.state.active and MEDIA[other.kind] == true then
			if start == nil or other.state.start > start then
				start = other.state.start
			end
		end
	end
	return start
end

local function make(key: string): Room
	return { state = Rules.room(key), lamps = {}, ambience = {}, controls = {}, outputs = {} }
end

local function new(scope: Shared.Lifetime): Circuits
	local rooms: { [string]: Room } = {}
	local master = make(N.Room.Gallery)
	local hold = Hands.new(scope)
	local function room(key: string): Room
		local found = rooms[key]
		if found == nil then
			found = make(key)
			rooms[key] = found
		end
		return found
	end
	local function switch(zone: Room, kind: Shared.Control, button: BasePart, p: ProximityPrompt): (Player) -> ()
		local group = if kind == C.Central then master else zone
		group.controls[p] = kind
		if kind == C.Volume then
			table.insert(group.ambience, button)
		end
		return function()
			Rules.control(group.state, kind)
			apply(group)
			if group == master then
				for _, each in rooms do
					Rules.select(each.state, master.state.scene)
					apply(each)
				end
			end
		end
	end
	local function output(zone: Room, target: BasePart, action: Switch, p: ProximityPrompt): (Player) -> ()
		local device = assert(zone.outputs[target], "Residence93Circuits: missing device output")
		device.controls[p] = action
		local function press()
			Rules.press(device.state, action, workspace:GetServerTimeNow(), partner(zone, device))
			send(zone, target, device)
		end
		return function(player)
			if Rules.inHand(device.kind) then
				hold(player, device.kind, target, function(active)
					if active ~= device.state.active then
						press()
					end
				end)
			else
				press()
			end
		end
	end
	local function start()
		apply(master)
		for _, zone in rooms do
			apply(zone)
			for target, device in zone.outputs do
				publish(target, device)
			end
		end
	end
	scope:add(function()
		for _, zone in rooms do
			for _, device in zone.outputs do
				stopTimer(device)
			end
		end
	end)
	return { room = room, switch = switch, output = output, start = start }
end

local function register(circuits: Circuits, inst: Instance, key: string)
	local zone = circuits.room(key)
	if inst:HasTag(N.Tag.Device) and inst:IsA("BasePart") then
		local name = inst:GetAttribute(A.Kind)
		assert(type(name) == "string", "Residence93Circuits: missing device")
		local kind: Shared.Device = Rules.Kinds.device[name]
		assert(kind ~= nil, "Residence93Circuits: device kind missing")
		zone.outputs[inst] = { kind = kind, state = Rules.device(), controls = {} }
		table.insert(zone.ambience, inst)
	elseif inst:HasTag(N.Tag.Water) then
		table.insert(zone.ambience, inst)
	else
		table.insert(zone.lamps, inst)
	end
end

return table.freeze({ new = new, register = register })
