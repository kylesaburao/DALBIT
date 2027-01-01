--!strict
-- Session-local circuits. Server actions write to the real appliances, not
-- to a player selection. The displays in one karaoke room share transport.
local Shared = require("./Residence93Shared")
local N, Rules = Shared.Names, Shared.Rules
local A, C, D, B = N.Attr, N.Control, N.Device, N.Deck
local MEDIA = table.freeze({ [D.Deck] = true, [D.Vinyl] = true } :: { [string]: boolean })
local TEXT = table.freeze({
	[D.Jet] = "JET",
	[D.Shower] = "SHOWER",
	[D.Fire] = "HEARTH",
	[D.Wok] = "WOK",
	[D.Laundry] = "LAUNDRY",
	[D.Piano] = "PIANO",
	[D.TV] = "TV",
	[D.Cinema] = "PROJECTOR",
	[D.Karaoke] = "KARAOKE",
	[D.Deck] = "DECK",
	[D.Vinyl] = "VINYL",
	[B.Fader] = "FADER",
	[B.Cue] = "CUE",
	[B.Sync] = "SYNC",
	[B.Loop] = "LOOP",
} :: { [string]: string })
local CYCLE = table.freeze({
	[D.Laundry] = 30,
	[D.Shower] = 120,
	[D.Wok] = 45,
} :: { [string]: number })

type Switch = Shared.Device | Shared.Deck
type Controls = { [ProximityPrompt]: Switch }
type Blackouts = { [Instance]: () -> () }
type Output = { kind: Shared.Device, state: Shared.DeviceState, controls: Controls, timer: thread? }
type Room = {
	state: Shared.RoomState,
	lamps: { Instance },
	ambience: { Instance },
	controls: { [ProximityPrompt]: Shared.Control },
	outputs: { [BasePart]: Output },
	sheers: { [Instance]: () -> () },
	groupKey: ProximityPrompt?,
}
export type Circuits = {
	room: (key: string) -> Room,
	blackouts: Blackouts,
	switch: (room: Room, kind: Shared.Control, button: BasePart, prompt: ProximityPrompt) -> (Player) -> (),
	output: (room: Room, target: BasePart, kind: Switch, prompt: ProximityPrompt) -> (Player) -> (),
	start: () -> (),
}

local function apply(room: Room, audioOnly: boolean?)
	if not audioOnly then
		for _, lamp in room.lamps do
			lamp:SetAttribute(A.Level, room.state.manual)
			lamp:SetAttribute(A.Scene, room.state.scene)
		end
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
	elseif kind == B.Cue then
		return word
	elseif kind == D.Fire then
		return `{word} {math.round(s.level * 100)}%`
	end
	return word .. (if s.active then " OFF" else " ON")
end

local function publish(target: BasePart, device: Output)
	local s = device.state
	if device.kind == D.TV and target:HasTag(N.Tag.Fabric) then
		local value = target:GetAttribute(A.Stroke)
		local stamp = if type(value) == "number" then value else 0
		if s.active ~= (stamp > 0) then
			stamp = Rules.reverse(stamp, workspace:GetServerTimeNow(), Rules.TV_SECONDS)
		end
		target:SetAttribute(A.Stroke, stamp)
	end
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
	return { state = Rules.room(key), lamps = {}, ambience = {}, controls = {}, outputs = {}, sheers = {} }
end

-- A mixed room closes on the first press. Use each motor's current
-- destination, so an interrupted stroke reverses from the visible pose.
local function allClosed(room: Room): boolean
	for sheet in room.sheers do
		if sheet:GetAttribute(A.Stroke) <= 0 then
			return false
		end
	end
	return true
end

local function describe(room: Room)
	if room.groupKey then
		room.groupKey.ActionText = if allClosed(room) then "OPEN ALL" else "CLOSE ALL"
	end
end

local function sheer(room: Room, sheet: Instance, move: () -> ()): () -> ()
	assert(not room.sheers[sheet], "Residence93: duplicate sheer")
	room.sheers[sheet] = move
	describe(room)
	return function()
		move()
		describe(room)
	end
end

local function roomSheers(room: Room, prompt: ProximityPrompt): () -> ()
	assert(not room.groupKey, "Residence93: duplicate room sheer key")
	room.groupKey = prompt
	prompt.ObjectText = "SHEERS"
	describe(room)
	return function()
		local close = not allClosed(room)
		for sheet, move in room.sheers do
			if (sheet:GetAttribute(A.Stroke) > 0) ~= close then
				move()
			end
		end
		describe(room)
	end
end

-- The shared key recalls the settings at activation, including a TV
-- already playing or a blackout already closing. Reuse each real switch
-- so a reversal always starts at the current position, even mid-stroke.
local function movie(circuits: Circuits, panel: BasePart, prompt: ProximityPrompt): () -> ()
	local room = circuits.room(N.Room.Primary)
	local device = assert(room.outputs[panel], "Residence93: unregistered OLED")
	assert(device.kind == D.TV and panel:HasTag(N.Tag.Fabric), "Residence93: missing OLED")
	local unit = assert(panel.Parent, "Residence93: detached OLED")
	local chamber = assert(unit.Parent, "Residence93: detached bedroom")
	local bed = assert(chamber:FindFirstChild(N.Bed), "Residence93: missing bed")
	local lamps: { [Instance]: { level: number?, scene: string } } = {}
	local curtains: { [Instance]: boolean } = {}
	local power: boolean? = nil
	local night = Rules.level(N.Lighting.Scene.Night, nil, 1)
	prompt.ActionText = "CINEMA ON"
	return function()
		local prior = power
		if prior == nil then
			-- The sheer key owns the room for both courses in a pocket.
			-- The bedroom model also contains the sitting room's east pocket.
			for sheet in room.sheers do
				local pocket = assert(sheet.Parent, "Residence93: detached bedroom sheer")
				local blind = assert(pocket:FindFirstChild(N.Slide.Blackout), "Residence93: missing bedroom blackout")
				assert(circuits.blackouts[blind] ~= nil, "Residence93: unbound bedroom blackout")
				curtains[blind] = blind:GetAttribute(A.Stroke) > 0
			end
			power = device.state.active
			for _, lamp in room.lamps do
				if lamp:IsDescendantOf(bed) then
					local value, scene = lamp:GetAttribute(A.Level), lamp:GetAttribute(A.Scene)
					local level = if type(value) == "number" then value else nil
					assert(type(scene) == "string", "Residence93: uninitialised bedside lamp")
					lamps[lamp] = { level = level, scene = scene }
					lamp:SetAttribute(A.Level, math.min(night, Rules.level(scene, level, 1) / 2))
				end
			end
			prompt.ActionText = "CINEMA OFF"
		else
			for lamp, state in lamps do
				lamp:SetAttribute(A.Level, state.level)
				lamp:SetAttribute(A.Scene, state.scene)
			end
			power = nil
			prompt.ActionText = "CINEMA ON"
		end
		for blind, wasClosed in curtains do
			if (blind:GetAttribute(A.Stroke) > 0) ~= (prior == nil or wasClosed) then
				circuits.blackouts[blind]()
			end
		end
		if device.state.active ~= (prior == nil or prior) then
			Rules.press(device.state, device.kind, workspace:GetServerTimeNow(), nil)
			send(room, panel, device)
		end
	end
end

local function new(scope: Shared.Lifetime): Circuits
	local rooms: { [string]: Room } = {}
	local master = make(N.Room.Gallery)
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
			apply(group, kind == C.Volume)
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
		return function()
			Rules.press(device.state, action, workspace:GetServerTimeNow(), partner(zone, device))
			send(zone, target, device)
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
	return { room = room, switch = switch, output = output, start = start, blackouts = {} }
end

-- Fresh fittings have no power stamp. Rebinding a live residence keeps
-- the player's switch position, transport epoch and phono fader.
local function initial(target: BasePart, kind: Shared.Device, key: string): Shared.DeviceState
	local state = Rules.device()
	if Rules.autoplay(kind, key) then
		local start = target:GetAttribute(A.Start)
		if target:GetAttribute(A.Active) ~= false then
			Rules.press(state, kind, if type(start) == "number" then start else workspace:GetServerTimeNow(), nil)
		end
		local gain = target:GetAttribute(A.Gain)
		if kind == D.Vinyl and type(gain) == "number" then
			state.gain = gain
		end
	end
	return state
end

local function register(circuits: Circuits, inst: Instance, key: string)
	local zone = circuits.room(key)
	if inst:HasTag(N.Tag.Device) and inst:IsA("BasePart") then
		local name = inst:GetAttribute(A.Kind)
		assert(type(name) == "string", "Residence93Circuits: missing device")
		local kind: Shared.Device? = Rules.Kinds.device[name]
		if kind == nil then
			return
		end
		zone.outputs[inst] = { kind = kind, state = initial(inst, kind, key), controls = {} }
		table.insert(zone.ambience, inst)
	elseif inst:HasTag(N.Tag.Water) then
		table.insert(zone.ambience, inst)
	else
		table.insert(zone.lamps, inst)
	end
end

return table.freeze({ new = new, register = register, movie = movie, sheer = sheer, group = roomSheers })
