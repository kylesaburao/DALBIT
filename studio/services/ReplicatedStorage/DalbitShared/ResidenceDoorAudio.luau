--!strict
-- One spatial effects chain per nearby residence portal. ResidenceDoorClient
-- supplies the actual stroke and owns the chain until exit or stream-out.
-- The motor and catch use approved Effects recordings through the house Mixer.
local Kit = require("./Kit")
local Door = require("./ResidenceDoor")
local Privacy = require("./ResidencePrivacyAudio")
local Scope = require("./Scope")
local SayOnce = require("./SayOnce")
local SOUND, AUDIO = Kit.Sound, Kit.Audio
local DOORS = SOUND.Doors
-- Keep the approach and a following camera in the direct field. Fade
-- linearly from there to the same outer limit as the other house doors.
local ROLL = table.freeze({
	mode = Enum.DistanceAttenuationMode.Linear,
	near = 16, -- studs to a third-person listener behind the approaching player
	far = DOORS.far,
})

-- Pitch and level relative to the recordings. Keep the latch short on
-- domestic pockets. The thick corridor pair seats with a deeper thud.
local LIGHT = table.freeze({ pitch = 1.8, gain = 0.35, catch = DOORS.Flush.open })
local PAIR = table.freeze({ pitch = 1.25, gain = 0.55, catch = DOORS.Flush.open })
local STACK = table.freeze({ pitch = 1.5, gain = 0.65, catch = DOORS.Flush.open })
local HEAVY = table.freeze({ pitch = 0.8, gain = 0.8, catch = DOORS.Flush.close })
-- Foreground gain only for the direct path. The short latch needs
-- more attack than the sustained motor over the room tone.
local MOTOR_GAIN, CATCH_GAIN = 4, 6
local CATCH = NumberRange.new(0, 0.3) -- just the attack, in recording seconds
local OPEN_CATCH, SHUT_CATCH = 0.18, 0.32 -- pocket cushion versus meeting stiles
local RETURN_PITCH = math.sqrt(Door.Open / Door.Close) -- slower return under load
local RAMP = 0.15 -- share of travel at each end for motor attack and release
local ROLLER_DIP = 0.55 -- audible handoff between successive telescoping tracks

export type Channel = {
	destroy: () -> (),
	sample: (listener: Vector3, fraction: number, moving: boolean) -> (),
	update: (fraction: number, target: number, active: boolean, now: number) -> (),
}
local Audio = {}

local function mechanism(sensor: BasePart, count: number, tracks: number)
	if sensor:FindFirstAncestor(Kit.Residence.Lobby) ~= nil then
		return HEAVY
	elseif count == 1 then
		return LIGHT
	elseif tracks > 1 then
		return STACK
	end
	return PAIR
end

local function ready(player: AudioPlayer, late: boolean, say: SayOnce.Say): boolean
	if player.IsReady then
		return true
	end
	if late then
		say(player.Asset, "ResidenceDoorAudio: unavailable effect " .. player.Asset)
	end
	return false
end

function Audio.new(sensor: BasePart, count: number, tracks: number, now: number, say: SayOnce.Say): Channel
	local profile = mechanism(sensor, count, tracks)
	local scope = Scope.new()
	local emitter = scope:add(AUDIO.emitter(sensor, ROLL))
	-- A steady section of the craft recording gives the rail motor its
	-- own voice. No link to any cabin, lift playback or global output.
	local motor: AudioPlayer = scope:add(AUDIO.player(sensor, Kit.Lifts.Hum, false, false, "PocketMotor"))
	local catch: AudioPlayer = scope:add(AUDIO.player(sensor, profile.catch, false, false, "PocketCatch"))
	local level = motor.Volume * profile.gain
	local impact = catch.Volume * profile.gain
	catch.PlaybackRegion = CATCH
	catch.PlaybackSpeed = profile.pitch
	local filter = Privacy.filter(emitter)
	AUDIO.wire(filter, motor, filter)
	AUDIO.wire(filter, catch, filter)
	AUDIO.wire(emitter, filter, emitter)
	local readyBy = now + SOUND.Sync.loadTimeout
	local drive, stop = level, impact
	local function sample(listener: Vector3, fraction: number, active: boolean)
		Privacy.portal(sensor, fraction)
		if active then
			local transmission = Privacy.gain(listener, sensor.Position, sensor)
			local open = Privacy.openness(transmission)
			drive = level * transmission * (1 + open * (MOTOR_GAIN - 1))
			stop = impact * transmission * (1 + open * (CATCH_GAIN - 1))
			filter.Frequency = Privacy.frequency(transmission)
		end
	end

	local moving = false
	local function update(fraction: number, target: number, active: boolean, clock: number)
		if not active then
			if moving then
				moving = false
				motor:Stop()
				if ready(catch, clock >= readyBy, say) then
					catch.Volume = stop * (if target == 1 then OPEN_CATCH else SHUT_CATCH)
					catch.TimePosition = 0
					catch:Play()
				end
			end
			return
		end
		if not moving then
			moving = true
			catch:Stop()
		end
		-- The same take runs through a reversal. Follow the new speed and
		-- the displayed extension, including a partially reopened stack.
		local ramp = math.min(1, fraction / RAMP, (1 - fraction) / RAMP)
		local ripple = if tracks > 1 then ROLLER_DIP * math.cos(math.pi * tracks * fraction) ^ 2 else 0
		motor.Volume = drive * ramp * (1 - ripple)
		motor.PlaybackSpeed = profile.pitch * (if target == 1 then 1 else RETURN_PITCH)
		if not motor.IsPlaying and ready(motor, clock >= readyBy, say) then
			motor.TimePosition = motor.TimeLength / 2
			motor:Play()
		end
	end
	return {
		destroy = function()
			Privacy.portal(sensor, nil)
			scope:clean()
		end,
		sample = sample,
		update = update,
	}
end

return table.freeze(Audio)
