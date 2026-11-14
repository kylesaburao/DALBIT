--!strict
-- The sky car's sounds on each client (brief 68 answer 37; docs/detail-notes/68/runtime.md "Sound"), made the house way
-- (Kit.Audio's player, emitter and wire, as TaxiMotion's hum and the lifts' chime): each made here, local to this
-- client. The Mixer (ReplicatedStorage.DalbitPlayer.Mixer) puts each in its group by its own rule, which decides the
-- slider that sets it:
--   - the thruster loop: a looping AudioPlayer of one of Kit.SkyCar.Thrust's takes (the taxis' hum; the cars take them
--     in turn), wired to an emitter on the car's ThrustAt rolling off as Kit.SkyCar.ThrustRoll; its Volume (the take's
--     own times the pose's sound volume) and PlaybackSpeed (the pose's pitch) follow SkyCarPose's sound levels each
--     frame. Its group is the taxis' hum's: the Mixer groups by asset, and those takes are in no Kit.Settings group, so
--     Ambience (DefaultGroup);
--   - the chime: a one-shot AudioPlayer of Kit.SkyCar.Chime wired to an emitter at each of the car's boarding points
--     (SkyCarNames.Part.Doors' RideAt, so it sounds at either door of a car with no front) rolling off as
--     Kit.SkyCar.ChimeRoll, played at RIDE (the car's state turns Boarding) and at docking (Flying or Returning ends in
--     Landed or Docked). Its take is the lifts' chime, in Kit.Settings' Effects;
--   - the wind: Kit.SkyCar.Wind looping for the local rider in flight, on an emitter on the rider's own root part. It
--     sits in the rider's character, a model with a Humanoid, so the Mixer gives it the character group, Effects.
-- A car without ThrustAt has no thruster loop and one without a boarding point no chime there, each warned once by
-- name.
--   SkyCarSound.car(model, slot, cfg) -> CarSound     the car's thruster loop and chime; slot (from 1) picks its take
--   SkyCarSound.update(sound, levels)                 the loop's volume and pitch from the frame's levels
--   SkyCarSound.state(sound, from, to)                the car's state changed: the chime where it rings
--   SkyCarSound.destroy(sound)
--   SkyCarSound.wind(root, cfg) -> () -> ()           the wind on the rider's root part, and the function that ends it
-- Types: CarSound.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarSound. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSound.luau.
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local SkyCarNames = require("./SkyCarNames")
local SkyCarPose = require("./SkyCarPose")
local SkyCarTypes = require("./SkyCarTypes")

type Config = typeof(Kit.SkyCar)
type CarState = SkyCarTypes.CarState
-- an emitter's roll-off, as Kit.Audio.emitter reads it (Kit.Sound's entries)
type Roll = { mode: Enum.DistanceAttenuationMode, near: number, far: number }

export type CarSound = {
	thrust: AudioPlayer?,
	volume: number,
	chime: AudioPlayer?,
	-- ends its connections: a closure over its Scope, so no Scope type crosses a module's API
	clean: () -> (),
}

local MODULE = "SkyCarSound"
local PART, SOUND, STATE = SkyCarNames.Part, SkyCarNames.Sound, SkyCarNames.State
-- a volume or speed step under this is not written: far under what the ear tells apart
local STILL = 1e-3
-- the states a flight ends from, and those it rings on arriving at; Boarding rings for RIDE
local FLYING: { [string]: boolean } = { [STATE.Flying] = true, [STATE.Returning] = true }
local DOCKS: { [string]: boolean } = { [STATE.Landed] = true, [STATE.Docked] = true }

local SkyCarSound = {}

-- a player of the asset key on the first of ats, wired to an emitter on each rolling off as roll, all in the scope
local function chain(
	scope: Scope.Scope,
	ats: { Instance },
	key: string,
	roll: Roll,
	looping: boolean,
	names: { string }
)
	local player = scope:add(Kit.Audio.player(ats[1], key, looping, false, names[1])) :: AudioPlayer
	for _, at in ats do
		local emitter = scope:add(Kit.Audio.emitter(at, roll)) :: AudioEmitter
		emitter.Name = names[2]
		Kit.Audio.wire(player, player, emitter)
	end
	return player
end

function SkyCarSound.car(model: Model, slot: number, cfg: Config): CarSound
	local scope = Scope.new()
	local sound: CarSound = {
		thrust = nil,
		volume = 0,
		chime = nil,
		clean = function()
			scope:clean()
		end,
	}
	local thrustAt = model:FindFirstChild(PART.ThrustAt, true)
	if thrustAt ~= nil then
		local takes = cfg.Thrust
		local key = takes[(slot - 1) % #takes + 1]
		local thrust = chain(scope, { thrustAt }, key, cfg.ThrustRoll, true, { SOUND.Thrust, SOUND.ThrustEmitter })
		sound.thrust, sound.volume = thrust, thrust.Volume
		thrust:Play()
	else
		warn(MODULE .. ": " .. model:GetFullName() .. " has no " .. PART.ThrustAt .. "; it flies silent")
	end
	local rideAts: { Instance } = {}
	for _, door in PART.Doors do
		local rideAt = model:FindFirstChild(door.RideAt, true)
		if rideAt ~= nil then
			table.insert(rideAts, rideAt)
		else
			warn(MODULE .. ": " .. model:GetFullName() .. " has no " .. door.RideAt .. "; no chime sounds there")
		end
	end
	if #rideAts > 0 then
		sound.chime = chain(scope, rideAts, cfg.Chime, cfg.ChimeRoll, false, { SOUND.Chime, SOUND.ChimeEmitter })
	end
	return sound
end

function SkyCarSound.update(sound: CarSound, levels: SkyCarPose.Levels)
	local thrust = sound.thrust
	if thrust == nil then
		return
	end
	local volume = sound.volume * levels.sound.volume
	if math.abs(thrust.Volume - volume) > STILL then
		thrust.Volume = volume
	end
	if math.abs(thrust.PlaybackSpeed - levels.sound.pitch) > STILL then
		thrust.PlaybackSpeed = levels.sound.pitch
	end
end

function SkyCarSound.state(sound: CarSound, from: CarState, to: CarState)
	local chime = sound.chime
	local rings = to == STATE.Boarding or (FLYING[from] == true and DOCKS[to] == true)
	if chime ~= nil and rings then
		chime.TimePosition = 0
		chime:Play()
	end
end

function SkyCarSound.destroy(sound: CarSound)
	sound.clean()
end

function SkyCarSound.wind(root: BasePart, cfg: Config): () -> ()
	local scope = Scope.new()
	-- at the listener's own root, so no roll-off applies
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = SOUND.WindEmitter
	emitter.Parent = root
	scope:add(emitter)
	local player = scope:add(Kit.Audio.player(root, cfg.Wind, true, false, SOUND.Wind)) :: AudioPlayer
	Kit.Audio.wire(player, player, emitter)
	player:Play()
	return function()
		scope:clean()
	end
end

return table.freeze(SkyCarSound)
