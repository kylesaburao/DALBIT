--!strict
-- MixDeckFade: the Roblox glue of MixFadeRules on one deck's chain (brief 61 item 219b), for MixEngine. The deck's channel
-- volume is its base (what MixAudioRules.playback gives) times the fade's gain; a seek or start is gated to silence first and
-- ramps in over MixConfig.Fade.Seconds, a stop ramps out and the player stops when it reaches silence. The ramps are
-- stepped by the caller's frame connection while any deck's is running.
--   MixDeckFade.gate(d, now)         silence at once, ramping in: call just before a seek or a play
--   MixDeckFade.stop(d, now)         begin the ramp out of a playing deck; the player stops when MixDeckFade.step finds it done
--   MixDeckFade.resume(d, now)       a deck waiting to stop that is wanted playing again: ramps back in
--   MixDeckFade.apply(d, now, base)  the channel volume for this pass's base volume, times the fade's gain
--   MixDeckFade.step(d, now) -> boolean   one frame: writes the volume, stops the player when the ramp out is done; true
--                                    when the player stopped on this frame
--   MixDeckFade.running(d, now) -> boolean   a ramp is still running or a stop is waiting
--   MixDeckFade.reset(d)             full gain, nothing waiting: a new track or a torn down chain
-- Types: Fading (the fields of MixEngine's chain it uses). ModuleScript at ReplicatedStorage.DalbitPlayer.MixDeckFade.
local MixConfig = require("../DalbitMix/MixConfig")
local MixFadeRules = require("../DalbitMix/MixFadeRules")

export type Fading = {
	player: AudioPlayer,
	channel: AudioFader,
	fade: MixFadeRules.Fade,
	base: number, -- the channel volume before the fade
}

local MixDeckFade = {}
local SECONDS = MixConfig.Fade.Seconds

local function write(d: Fading, now: number)
	d.channel.Volume = d.base * MixFadeRules.gain(d.fade, now, SECONDS)
end

function MixDeckFade.gate(d: Fading, now: number)
	MixFadeRules.rise(d.fade, now)
	write(d, now)
end

function MixDeckFade.stop(d: Fading, now: number)
	MixFadeRules.fall(d.fade, now)
end

function MixDeckFade.resume(d: Fading, now: number)
	if MixFadeRules.falling(d.fade) then
		MixFadeRules.rise(d.fade, now)
	end
end

function MixDeckFade.apply(d: Fading, now: number, base: number)
	d.base = base
	write(d, now)
end

function MixDeckFade.step(d: Fading, now: number): boolean
	write(d, now)
	if MixFadeRules.stopDue(d.fade, now, SECONDS) then
		MixFadeRules.clear(d.fade)
		d.player:Stop()
		write(d, now)
		return true
	end
	return false
end

function MixDeckFade.running(d: Fading, now: number): boolean
	return MixFadeRules.active(d.fade, now, SECONDS) or MixFadeRules.falling(d.fade)
end

function MixDeckFade.reset(d: Fading)
	MixFadeRules.clear(d.fade)
end

return table.freeze(MixDeckFade)
