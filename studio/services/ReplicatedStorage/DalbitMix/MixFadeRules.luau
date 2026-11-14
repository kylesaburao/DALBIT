--!strict
-- MixFadeRules: the micro-fade of a deck's channel around each discontinuity (brief 61 item 219b): a loop wrap, a cue or hot-cue
-- jump, a scrub or sync seek, a play or a stop. Pure, values passed in; requires nothing. A fade is a linear ramp over `seconds`
-- (MixConfig.Fade.Seconds, the caller's): a rising one starts at silence and ends at full gain (the gate before a seek or a
-- start), a falling one ends at silence (the ramp before a stop). No fade is full gain.
--   MixFadeRules.new() -> Fade                  no fade running
--   MixFadeRules.rise(f, now)                   start a rising fade at now (silence at once)
--   MixFadeRules.fall(f, now)                   start a falling fade at now unless one is already falling
--   MixFadeRules.gain(f, now, seconds) -> number   the gain at now, 0..1: 1 with no fade
--   MixFadeRules.active(f, now, seconds) -> boolean   a ramp is still running at now
--   MixFadeRules.stopDue(f, now, seconds) -> boolean   a falling ramp has reached silence: the stop is due
--   MixFadeRules.falling(f) -> boolean          a stop is waiting on its ramp
--   MixFadeRules.clear(f)                       full gain, nothing waiting
-- Types: Fade. Tested by tests/mix_fade_rules.luau.
export type Fade = { startedAt: number?, rising: boolean }

local MixFadeRules = {}

function MixFadeRules.new(): Fade
	return { startedAt = nil, rising = true }
end

function MixFadeRules.rise(f: Fade, now: number)
	f.startedAt, f.rising = now, true
end

function MixFadeRules.fall(f: Fade, now: number)
	if f.startedAt == nil or f.rising then
		f.startedAt, f.rising = now, false
	end
end

local function progress(f: Fade, now: number, seconds: number): number
	local startedAt = f.startedAt
	if startedAt == nil then
		return 1
	end
	return if seconds > 0 then math.clamp((now - startedAt) / seconds, 0, 1) else 1
end

function MixFadeRules.gain(f: Fade, now: number, seconds: number): number
	local p = progress(f, now, seconds)
	if f.startedAt == nil then
		return 1
	end
	return if f.rising then p else 1 - p
end

function MixFadeRules.active(f: Fade, now: number, seconds: number): boolean
	return f.startedAt ~= nil and progress(f, now, seconds) < 1
end

function MixFadeRules.stopDue(f: Fade, now: number, seconds: number): boolean
	return f.startedAt ~= nil and not f.rising and progress(f, now, seconds) >= 1
end

function MixFadeRules.falling(f: Fade): boolean
	return f.startedAt ~= nil and not f.rising
end

function MixFadeRules.clear(f: Fade)
	f.startedAt, f.rising = nil, true
end

return table.freeze(MixFadeRules)
