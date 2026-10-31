-- The playlist music's transport (phase 5q, the staff's pause; README section 14): pure Luau, plain numbers, so the
-- server's Playlists and every client's MusicSync share one rule and the offline tests (studio/sound/tests/transport.luau)
-- drive it. A track is placed on the server clock by its start (the player's TrackStart attribute, a server time);
-- a paused track by PausedAt instead, the seconds into it where every copy holds still. Resuming sets a new start that
-- far before now, so the track carries on from where it stopped on every client at once.
--   Transport.at(start, pausedAt, now)        -- seconds into the track at server time now
--   Transport.pause(start, now, length)       -- PausedAt for a pause at now: the place reached, within the track
--   Transport.resume(pausedAt, now)           -- the new start for a resume at now
--   Transport.loadAt(start, length, lead, now) -- seconds from now until the next track is loaded, lead before the end
--   Transport.client(s)                       -- what a client does to its copy (MusicSync), from s: start, pausedAt,
--                                             -- now, ready (IsReady), length (TimeLength, 0 until known), position
--                                             -- (TimePosition), playing (IsPlaying) and tolerance; returns stop,
--                                             -- play (booleans) and seek (the TimePosition to set, or nil)
-- A client holds a paused copy stopped at PausedAt (seeking only past tolerance, as it does while playing). A playing
-- copy is started only while the clock is inside the track, from its start to its end, so one the server has stopped
-- is never started again past the end.
-- ModuleScript at ReplicatedStorage.DalbitSound.Transport. Mirror of studio/sound/client/Transport.luau in the project
-- folder.
local Transport = {}

function Transport.at(start: number, pausedAt: number?, now: number): number
	return pausedAt or now - start
end

function Transport.pause(start: number, now: number, length: number): number
	return math.clamp(now - start, 0, length)
end

function Transport.resume(pausedAt: number, now: number): number
	return now - pausedAt
end

function Transport.loadAt(start: number, length: number, lead: number, now: number): number
	return math.max(0, start + length - lead - now)
end

export type State = {
	start: number?,
	pausedAt: number?,
	now: number,
	ready: boolean,
	length: number,
	position: number,
	playing: boolean,
	tolerance: number,
}

function Transport.client(s: State): (boolean, boolean, number?)
	if type(s.start) ~= "number" or not s.ready then
		return false, false, nil
	end
	local at = Transport.at(s.start, s.pausedAt, s.now)
	local seek = if math.abs(s.position - at) > s.tolerance then at else nil
	if s.pausedAt then
		return s.playing, false, seek
	end
	-- inside the track: from its start to its end (TimeLength is 0 until it is known)
	if at < 0 or (s.length > 0 and at >= s.length) then
		return false, false, nil
	end
	return false, not s.playing, seek
end

return Transport
