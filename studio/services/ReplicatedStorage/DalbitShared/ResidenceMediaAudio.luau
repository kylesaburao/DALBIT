--!strict
-- Nearby 3D outputs for the residence. Kit owns the approved library,
-- attenuation curves and room acoustics. The existing Mixer routes the
-- final emitter wires through each player's own music and effects levels.
-- Only explicit device state starts a recording. No shared playlist writes.
local Kit = require("./Kit")
local N = require("./Residence93Names")
local Scope = require("./Scope")
local SayOnce = require("./SayOnce")
local Rules = require("./ResidenceMediaRules")
local Acoustics = require("./ResidenceMediaAcoustics")
local A, D, R, T = N.Attr, N.Device, N.Room, N.Tag
local S = Kit.Sound
local Z = S.Zones
local AUDIO = Kit.Audio
local LOAD = S.Sync.loadTimeout
local FULL = S.Muffle.Inside.frequency
local THROUGH = S.Muffle.Open.frequency
local RANGE = Z.Dining.far
local CITY, AIR, WATER = "City", "Vent", "Basin"
local VENT = Z.Lobby.sounds[1]
local FIRE = Z.Fire.sounds[1]
local STREAM = Z.Water.sounds[1]
local TRAFFIC = Z.City.sounds[1]

-- Device faders are relative to Kit's existing asset levels. Several
-- simultaneous jet seats share one pool, so each is a small layer.
local EFFECT = table.freeze({
	[AIR] = { key = VENT, roll = Z.Lobby, level = 0.3 },
	[CITY] = { key = TRAFFIC, roll = Z.City, level = 0.3 },
	[WATER] = { key = STREAM, roll = Z.Water, level = 0.22 },
	[D.Jet] = { key = STREAM, roll = Z.Fire, level = 0.18 },
	[D.Bidet] = { key = STREAM, roll = Z.Record, level = 0.28 },
	[D.Shower] = { key = STREAM, roll = Z.Fire, level = 0.8 },
	[D.TV] = { key = STREAM, roll = Z.Umbra, level = 0.6 },
	[D.Fire] = { key = FIRE, roll = Z.Fire, level = 1 },
	[D.Laundry] = { key = VENT, roll = Z.Fire, level = 1 },
	[D.Wok] = { key = S.Sizzle.loops[1], roll = Z.Fire, level = 1 },
})
type Roll = { mode: Enum.DistanceAttenuationMode, near: number, far: number }
type Effect = { key: string, roll: Roll, level: number }
type Source = { kind: string, room: string, part: BasePart, fx: Effect, continuous: boolean }
export type Meter = { player: AudioPlayer, analyzer: AudioAnalyzer }
type Channel = {
	scope: Scope.Scope,
	player: AudioPlayer,
	filter: AudioFilter,
	level: AudioFader,
	cut: number,
	epoch: number?,
	loop: boolean?,
	readyBy: number,
	meter: Meter?,
}
export type Controller = {
	home: (Instance) -> (),
	add: (string, BasePart) -> (),
	remove: (string, BasePart) -> (),
	update: (Vector3?, number) -> Meter?,
}
local Audio = { Range = RANGE }

local function effect(kind: string, part: BasePart): Effect?
	local effects: { [string]: Effect } = EFFECT
	local fx = effects[kind]
	if fx ~= nil then
		return fx
	end
	local track = part:GetAttribute(A.Track)
	local key = Rules.record(S.Playlists, kind, if type(track) == "number" then track else nil)
	if key == nil then
		return nil
	end
	return { key = key, roll = Z.Dining, level = 1 }
end

local function deck(kind: string): boolean
	return kind == D.Deck or kind == D.Vinyl
end

local function connect(source: Source, outputs: { [BasePart]: string }, now: number): Channel
	local life = Scope.new()
	local part, fx = source.part, source.fx
	local player: AudioPlayer = life:add(AUDIO.player(part, fx.key, true, false))
	local low = S.Assets[fx.key].lowpass
	local cut = if low ~= nil then low else FULL
	local filter = life:add(Instance.new("AudioFilter"))
	filter.FilterType = S.lowpassFilter
	filter.Frequency = cut
	filter.Parent = player
	AUDIO.wire(player, player, filter)
	local level = life:add(Instance.new("AudioFader"))
	level.Volume = 0
	level.Parent = player
	AUDIO.wire(player, filter, level)
	local meter: Meter? = nil
	if source.kind == D.Karaoke then
		local analyzer = Instance.new("AudioAnalyzer")
		analyzer.SpectrumEnabled = false
		analyzer.Parent = player
		AUDIO.wire(player, player, analyzer)
		meter = { player = player, analyzer = analyzer }
	end
	local function emit(at: BasePart)
		local emitter = life:add(AUDIO.emitter(at, fx.roll))
		AUDIO.wire(player, level, emitter)
	end
	if deck(source.kind) then
		for tower, room in outputs do
			if room == source.room then
				emit(tower)
			end
		end
	else
		emit(part)
	end
	return {
		scope = life,
		player = player,
		filter = filter,
		level = level,
		cut = cut,
		readyBy = now + LOAD,
		meter = meter,
	}
end

-- AudioPlayer loads locally. Re-enter at the authoritative time when the
-- asset becomes ready or the user walks back in range.
local function transport(channel: Channel, source: Source, now: number, say: SayOnce.Say)
	local player = channel.player
	if not player.IsReady or player.TimeLength <= 0 then
		if now >= channel.readyBy then
			local key = source.fx.key
			say(key, "ResidenceMediaAudio: recording unavailable " .. key)
			channel.readyBy = math.huge
		end
		return
	end
	local part = source.part
	local epoch = if source.continuous then 0 else part:GetAttribute(A.Start)
	if type(epoch) ~= "number" then
		return
	end
	local loop = part:GetAttribute(A.Loop) == true
	local position, span = Rules.seek(now, epoch, player.TimeLength, loop)
	local reset = channel.epoch ~= epoch or channel.loop ~= loop
	if channel.loop ~= loop then
		player.LoopRegion = NumberRange.new(0, span)
	end
	if reset or math.abs(player.TimePosition - position) > S.Sync.tolerance then
		player.TimePosition = position
	end
	if not player.IsPlaying then
		player:Play()
	end
	channel.epoch = epoch
	channel.loop = loop
end

type Registry = {
	doors: Acoustics.Doors,
	speakers: { [BasePart]: string },
	lamps: { [BasePart]: string },
	controls: { [BasePart]: string },
	sources: { [BasePart]: Source },
	playing: { [BasePart]: Channel },
}

local function stop(reg: Registry, part: BasePart)
	local channel = reg.playing[part]
	if channel ~= nil then
		channel.scope:clean()
		reg.playing[part] = nil
	end
end

local function refreshPair(reg: Registry)
	for part, source in reg.sources do
		if deck(source.kind) then
			stop(reg, part)
		end
	end
end

local function register(reg: Registry, tag: string, part: BasePart, say: SayOnce.Say)
	local room = part:GetAttribute(A.Room)
	if type(room) ~= "string" then
		return
	end
	if tag == T.Door then
		local door = Acoustics.read(part)
		if door == nil then
			say(room, "ResidenceMediaAudio: incomplete sound door " .. part:GetFullName())
			return
		end
		reg.doors[part] = door
	elseif tag == T.Speaker then
		reg.speakers[part] = room
		refreshPair(reg)
	elseif tag == T.Button and part:GetAttribute(A.Kind) == N.Control.Volume then
		reg.controls[part] = room
	elseif tag == T.Glow then
		reg.lamps[part] = room
	elseif tag == T.Water or tag == T.Device then
		local basin = tag == T.Water
		if basin and room ~= R.Spa and room ~= R.West and room ~= R.Garden then
			return -- a still domestic bath makes no sound until its jets run
		end
		local kind = if basin then WATER else part:GetAttribute(A.Kind)
		if type(kind) == "string" then
			local fx = effect(kind, part)
			if fx ~= nil then
				reg.sources[part] = { part = part, room = room, kind = kind, fx = fx, continuous = basin }
			elseif deck(kind) then
				say(kind, "ResidenceMediaAudio: missing deck record at " .. part:GetFullName())
			end
		end
	end
end

-- One room tone at a time. A cove stands beside its ventilation return.
-- Window rooms carry the filtered city bed. Staying in a room keeps the
-- same emitter while the listener walks between neighbouring fixtures.
local function bed(reg: Registry, previous: BasePart?, ear: Vector3): BasePart?
	local lamp: BasePart? = nil
	local best = RANGE
	for part in reg.lamps do
		local distance = (ear - part.Position).Magnitude
		if distance < best then
			lamp, best = part, distance
		end
	end
	if previous ~= nil and lamp ~= nil and reg.lamps[lamp] == reg.lamps[previous] then
		local prior = reg.sources[previous]
		if prior ~= nil and (ear - previous.Position).Magnitude < prior.fx.roll.far then
			return previous
		end
	end
	if previous ~= nil then
		stop(reg, previous)
		reg.sources[previous] = nil
	end
	if lamp ~= nil then
		local room = reg.lamps[lamp]
		local kind = if Rules.Windows[room] == true then CITY else AIR
		local fx = assert(effect(kind, lamp))
		reg.sources[lamp] = { part = lamp, kind = kind, room = room, fx = fx, continuous = true }
	end
	return lamp
end

local function settings(reg: Registry, source: Source): number
	if source.kind == CITY or source.kind == AIR then
		for part, room in reg.controls do
			if room == source.room then
				local level = part:GetAttribute(A.Volume)
				if type(level) == "number" then
					return level
				end
			end
		end
		return 1 -- rooms without a local audio dial retain the ambient mix
	end
	local part = source.part
	local volume = part:GetAttribute(A.Volume)
	if type(volume) ~= "number" then
		return 0
	end
	if deck(source.kind) then
		local outputs = 0
		for _, room in reg.speakers do
			if room == source.room then
				outputs += 1
			end
		end
		local gain = part:GetAttribute(A.Gain)
		return if outputs > 0 and type(gain) == "number" then volume * gain / outputs else 0
	elseif source.kind == D.Fire then
		local level = part:GetAttribute(A.Level)
		return if type(level) == "number" then volume * level else 0
	end
	return volume
end

local function mix(
	reg: Registry,
	source: Source,
	ear: Vector3,
	rays: RaycastParams,
	now: number,
	say: SayOnce.Say
): Meter?
	local part = source.part
	local volume = settings(reg, source)
	local sound = Acoustics.gain(reg.doors, source.room, part, ear, rays)
	if volume <= 0 or sound <= 0 then
		stop(reg, part)
		return nil
	end
	local channel = reg.playing[part]
	if channel == nil then
		channel = connect(source, reg.speakers, now)
		reg.playing[part] = channel
	end
	channel.level.Volume = source.fx.level * volume * sound
	channel.filter.Frequency = if sound < 1 then math.min(THROUGH, channel.cut) else channel.cut
	transport(channel, source, now, say)
	return channel.meter
end

function Audio.new(owner: Scope.Scope): Controller
	local reg: Registry = { doors = {}, speakers = {}, lamps = {}, controls = {}, sources = {}, playing = {} }
	local say = SayOnce.new(warn)
	local rays = RaycastParams.new()
	rays.RespectCanCollide = true
	rays.FilterType = Enum.RaycastFilterType.Include
	local root: Instance? = nil
	local current: BasePart? = nil
	local function remove(tag: string, part: BasePart)
		if tag == T.Speaker then
			reg.speakers[part] = nil
			refreshPair(reg)
		elseif tag == T.Door then
			reg.doors[part] = nil
		elseif tag == T.Button then
			reg.controls[part] = nil
		else
			if current == part then
				current = nil
			end
			reg.lamps[part] = nil
			reg.sources[part] = nil
			stop(reg, part)
		end
	end
	local function halt()
		for part in reg.playing do
			stop(reg, part)
		end
	end
	owner:add(halt)
	local function update(ear: Vector3?, now: number): Meter?
		if ear == nil then
			halt()
			return nil
		end
		current = bed(reg, current, ear)
		local meter: Meter? = nil
		for part, source in reg.sources do
			if
				(source.continuous or part:GetAttribute(A.Active) == true)
				and (part.Position - ear).Magnitude <= source.fx.roll.far
				and (source.kind ~= D.Karaoke or meter == nil)
			then
				local analyzer = mix(reg, source, ear, rays, now, say)
				if analyzer ~= nil then
					meter = analyzer
				end
			else
				stop(reg, part)
			end
		end
		return meter
	end
	return {
		home = function(home: Instance)
			if root ~= home then
				root = home
				rays.FilterDescendantsInstances = { home }
			end
		end,
		add = function(tag: string, part: BasePart)
			register(reg, tag, part, say)
		end,
		remove = remove,
		update = update,
	}
end

return table.freeze(Audio)
