--!strict
-- Local room tone and physical water surfaces on the media client's
-- existing room clock. One moving emitter per water zone covers even a
-- long pool without stacking copies of the recording. The residence owns
-- the sources, so Mixer applies Ambience independently of exterior sound.
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local RoomTween = require("../DalbitSound/RoomTween")
local Kit = require("./Kit")
local Scope = require("./Scope")
local SayOnce = require("./SayOnce")
local N = require("./Residence93Names")
local Tower = require("./TowerSound")
local Rules = require("./ResidenceAmbienceRules")
local Privacy = require("./ResidencePrivacyAudio")
local Cleaner = require("./ResidenceVacuum")
local R = N.Room
local S, Audio = Kit.Sound, Kit.Audio

type Roll = { mode: Enum.DistanceAttenuationMode, near: number, far: number }
type Layer = { key: string, level: number, roll: Roll?, speed: number? }
-- Gains relative to the approved takes. The constant air return sits
-- below the dry plant fan. Water also follows its room's server fader.
local LAYERS = table.freeze({
	[R.Gallery] = { key = S.Zones.Umbra.sounds[2], level = 0.18 },
	[R.Plant] = { key = S.Zones.Lobby.sounds[1], level = 0.18 },
	[R.Spa] = { key = S.Zones.Water.sounds[1], level = 0.28, roll = S.Zones.Water },
	[R.Garden] = { key = S.Outdoor.Water.sounds[1], level = 0.55, roll = S.Outdoor.Water },
	[R.West] = { key = S.Outdoor.Water.sounds[1], level = 0.32, roll = S.Zones.Fire },
	[Cleaner.Tag] = { key = S.Zones.Lobby.sounds[1], level = 0.12, roll = S.Zones.Fire, speed = 1.6 },
} :: { [string]: Layer })

type Channel = {
	life: Scope.Scope,
	player: AudioPlayer,
	level: (AudioPlayer?, number) -> (),
	anchor: Attachment?,
	filter: AudioFilter?,
	readyBy: number,
}
type Surfaces = { [BasePart]: string }
export type Controller = {
	add: (BasePart) -> (),
	remove: (BasePart) -> (),
	update: (Instance?, Vector3?, Vector3?, number) -> (),
}

local function open(home: Instance, layer: Layer, now: number, easing: TweenInfo): Channel
	local life = Scope.new()
	local player: AudioPlayer = life:add(Audio.player(home, layer.key, true, false))
	player.Volume = 0
	if layer.speed then
		player.PlaybackSpeed = layer.speed
	end
	local anchor: Attachment? = nil
	local filter: AudioFilter? = nil
	if layer.roll ~= nil then
		anchor = life:add(Instance.new("Attachment"))
		local emitter = Audio.emitter(anchor, layer.roll)
		filter = Privacy.filter(player)
		Audio.wire(player, player, filter)
		Audio.wire(filter, filter, emitter)
	else
		local output = Instance.new("AudioDeviceOutput")
		output.Parent = player
		Audio.wire(player, player, output)
	end
	local level = RoomTween.new(function(source: AudioPlayer)
		return source.Volume
	end, function(source: AudioPlayer, goal: number)
		local tween = TweenService:Create(source, easing, { Volume = goal })
		tween:Play()
		return tween
	end, function(tween: Tween)
		return tween.PlaybackState == Enum.PlaybackState.Playing
	end, function(tween: Tween)
		tween:Cancel()
	end)
	life:add(function()
		level(nil, 0)
	end)
	return {
		life = life,
		player = player,
		level = level,
		anchor = anchor,
		filter = filter,
		readyBy = now + S.Sync.loadTimeout,
	}
end

-- The lap pool can be longer than the audible range. Work from the
-- nearest edge in the installed surface's own frame, including its yaw.
local function nearest(surfaces: Surfaces, room: string, ear: Vector3, range: number): (BasePart?, Vector3?)
	local part: BasePart? = nil
	local point: Vector3? = nil
	for surface, key in surfaces do
		if key == room then
			local model = surface.Parent
			if room == Cleaner.Tag and (not model or model:GetAttribute(Cleaner.Running) ~= true) then
				continue
			end
			local p = surface.CFrame:PointToObjectSpace(ear)
			local h = surface.Size / 2
			local edge = Vector3.new(math.clamp(p.X, -h.X, h.X), math.clamp(p.Y, -h.Y, h.Y), math.clamp(p.Z, -h.Z, h.Z))
			local distance = (p - edge).Magnitude
			if distance < range then
				part, point, range = surface, edge, distance
			end
		end
	end
	return part, point
end

local function target(
	surfaces: Surfaces,
	ear: Vector3,
	zone: string?,
	room: string,
	layer: Layer
): (number, BasePart?, Vector3?)
	if zone == nil or (layer.roll == nil and room ~= R.Gallery and room ~= zone) then
		return 0, nil, nil
	end
	local volume = S.Assets[layer.key].volume * layer.level
	if layer.roll == nil then
		return volume, nil, nil
	end
	-- Water heard from the next room is a short spill. Keep the whole
	-- surface audible inside its own room, even for a long lap pool.
	local spill = room ~= Cleaner.Tag and zone ~= room
	local limit = if spill then math.min(S.Muffle.Open.reach, layer.roll.far) else layer.roll.far
	local part, point = nearest(surfaces, room, ear, limit)
	if part == nil then
		return 0, nil, nil
	elseif room == Cleaner.Tag then
		return volume, part, point
	end
	if spill then
		volume *= S.Muffle.Open.volume / S.Muffle.Inside.volume
	end
	local gain = part:GetAttribute(N.Attr.Volume)
	-- A water surface can stream in before the server publishes its gain.
	return if type(gain) == "number" then volume * gain else 0, part, point
end

local function move(anchor: Attachment?, part: BasePart?, point: Vector3?)
	if anchor ~= nil and part ~= nil and point ~= nil then
		if anchor.Position ~= point then
			anchor.Position = point
		end
		if anchor.Parent ~= part then
			anchor.Parent = part
		end
	end
end

local function play(channel: Channel, key: string, volume: number, now: number, say: SayOnce.Say)
	local player = channel.player
	if not player.IsReady then
		if now >= channel.readyBy then
			say(key, "ResidenceAmbience: recording unavailable " .. key)
			channel.readyBy = math.huge
		end
		return
	end
	if not player.IsPlaying then
		player:Play()
	end
	channel.level(player, volume)
end

local function new(owner: Scope.Scope, easing: TweenInfo): Controller
	local surfaces: Surfaces = {}
	local live: { [string]: Channel } = {}
	local say = SayOnce.new(warn)
	local function stop(room: string)
		live[room].life:clean()
		live[room] = nil
	end
	local function clear()
		for room in live do
			stop(room)
		end
	end
	owner:add(clear)

	local function update(home: Instance?, ear: Vector3?, root: Vector3?, now: number)
		if home == nil or ear == nil or root == nil then
			clear()
			return
		end
		local u, v = Tower.residence(root)
		if u == nil or v == nil then
			clear()
			return
		end
		local zone = Rules.zone(u, v)
		for room, layer in LAYERS do
			local level, part, point = target(surfaces, ear, zone, room, layer)
			local transmission = 1
			if part and point and level > 0 then
				transmission = Privacy.gain(ear, part.CFrame * point, part)
				level *= transmission
			end
			local previous = live[room]
			if
				previous ~= nil
				and (previous.player.Parent ~= home or (previous.anchor ~= nil and previous.anchor.Parent == nil))
			then
				stop(room)
			end
			local channel = live[room]
			if level > 0 then
				if channel == nil then
					channel = open(home, layer, now, easing)
					live[room] = channel
				end
				move(channel.anchor, part, point)
				if channel.filter then
					channel.filter.Frequency = Privacy.frequency(transmission)
				end
				play(channel, layer.key, level, now, say)
			elseif channel ~= nil then
				if channel.player.Volume == 0 then
					stop(room)
				else
					channel.level(channel.player, 0)
				end
			end
		end
	end
	local function remove(part: BasePart)
		local room = surfaces[part]
		surfaces[part] = nil
		if room ~= nil then
			local channel = live[room]
			if channel ~= nil and channel.anchor ~= nil and channel.anchor.Parent == part then
				stop(room)
			end
		end
	end
	-- Vacuums are client-local models beside the apartment in Workspace.
	-- Their motor is silent while parked. Follow a rigid chassis member.
	local machines: { [Instance]: BasePart } = {}
	local function addMachine(model: Instance)
		if not model:IsA("Model") or not model:IsDescendantOf(workspace) then
			return
		end
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				machines[model] = part
				surfaces[part] = Cleaner.Tag
				return
			end
		end
	end
	owner:add(CollectionService:GetInstanceAddedSignal(Cleaner.Tag):Connect(addMachine))
	owner:add(CollectionService:GetInstanceRemovedSignal(Cleaner.Tag):Connect(function(model)
		local part = machines[model]
		if part then
			remove(part)
			machines[model] = nil
		end
	end))
	for _, model in CollectionService:GetTagged(Cleaner.Tag) do
		addMachine(model)
	end
	return {
		update = update,
		add = function(part: BasePart)
			local room = part:GetAttribute(N.Attr.Room)
			if type(room) == "string" and LAYERS[room] ~= nil and LAYERS[room].roll ~= nil then
				surfaces[part] = room
			end
		end,
		remove = remove,
	}
end

return table.freeze({ new = new })
