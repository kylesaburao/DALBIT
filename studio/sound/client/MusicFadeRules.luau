--!strict
-- The crossfade's rules (brief 61 item 44; 6c-design.md decision 12): a zone whose DJ has set CROSSFADE (SoundSync's
-- Crossfade_<zone> seconds) starts each next track that many seconds before the playing one ends, and every client lays
-- the old track's tail under the new one's start, fading it out as the new one fades in. Pure Luau on plain numbers, so the
-- server's Playlists, every client's MusicFade and the offline tests (studio/sound/tests/musicfaderules.luau) share them.
--   MusicFadeRules.seconds(requested, length)  -- the overlap a request asks for, never more than half of `length` (the
--                                              -- track it overlaps); 0 for anything that is not a positive finite
--                                              -- number (nil, NaN, infinity, zero, negative): no overlap
--   MusicFadeRules.plannedEnd(start, length, fade) -- the server time the next track starts: the playing one's end less
--                                              -- the overlap
--   MusicFadeRules.tail(last, now, fade, tolerance) -- the old track's tail a client lays under a new track that took
--                                              -- over at `now`: { position (seconds into the old track now), remaining
--                                              -- (seconds of it left) }, or nil when there is no overlap set or the
--                                              -- change is no natural one (the old track had longer left than the
--                                              -- overlap and the tolerance: a skip or pick, a hard cut) or it has ended.
--                                              -- last: the old track { start (server time), length (seconds) }
--   MusicFadeRules.gains(age, seconds)         -- equal-power fade `age` seconds in over `seconds`: the outgoing gain
--                                              -- (1 down to 0) and the incoming (0 up to 1); with no span, out 0 and in 1
-- ModuleScript at ReplicatedStorage.DalbitSound.MusicFadeRules. Mirror of studio/sound/client/MusicFadeRules.luau in the
-- project folder.
local MusicFadeRules = {}

export type Last = { start: number, length: number }
export type Tail = { position: number, remaining: number }

local HALF = 2

function MusicFadeRules.seconds(requested: unknown, length: number): number
	if type(requested) ~= "number" or requested ~= requested or requested <= 0 or requested == math.huge then
		return 0
	end
	return math.min(requested, length / HALF)
end

function MusicFadeRules.plannedEnd(start: number, length: number, fade: number): number
	return start + length - fade
end

function MusicFadeRules.tail(last: Last, now: number, fade: number, tolerance: number): Tail?
	if fade <= 0 or last.length <= 0 then
		return nil
	end
	local remaining = last.start + last.length - now
	if remaining <= 0 or remaining > fade + tolerance then
		return nil
	end
	return { position = now - last.start, remaining = remaining }
end

function MusicFadeRules.gains(age: number, seconds: number): (number, number)
	if seconds <= 0 then
		return 0, 1
	end
	local t = math.clamp(age / seconds, 0, 1)
	return math.cos(t * math.pi / HALF), math.sin(t * math.pi / HALF)
end

return table.freeze(MusicFadeRules)
