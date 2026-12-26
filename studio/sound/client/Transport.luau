--!strict
-- The playlist music's transport (phase 5q, the staff's pause; README section 14): pure Luau, plain numbers, so the
-- server's Playlists and every client's MusicSync share one rule and the offline tests (studio/sound/tests/transport.luau)
-- drive it. Each preload's caller owns its refresh and cleanup closures. A track is placed on the server clock by its start (the player's TrackStart attribute, a server time);
-- a paused track by PausedAt instead, the seconds into it where every copy holds still. Resuming sets a new start that
-- far before now, so the track carries on from where it stopped on every client at once.
--   Transport.at(start, pausedAt, now)        -- seconds into the track at server time now
--   Transport.pause(start, now, length)       -- PausedAt for a pause at now: the place reached, within the track
--   Transport.resume(pausedAt, now)           -- the new start for a resume at now
--   Transport.seek(seconds, length)           -- the place a seek goes to: seconds into the track, or from its end
--                                             -- when negative (-15: 15 s before the end), within the track; its
--                                             -- new start is resume's from it
--   Transport.loadAt(start, length, lead, now) -- seconds from now until the next track is loaded, lead before the end
--   Transport.nextStart(start, length)        -- a track's natural end: when the next starts (the player's NextStart)
--   Transport.pressAt(now, pressLead)         -- a skip or pick's start, once its track has loaded: one reach on
--   Transport.nextAt(planned, now, pressLead) -- when the next track starts: the planned time while it is still ahead,
--                                             -- else (it loaded late) one reach on
--   Transport.offset(start, now)              -- the TimePosition a track starting at `start` plays from at now
--   Transport.client(s)                       -- what a client does to its copy (MusicSync), from s: start, pausedAt,
--                                             -- now, ready (IsReady), length (TimeLength, 0 until known), position
--                                             -- (TimePosition), playing (IsPlaying) and tolerance; returns stop,
--                                             -- play (booleans) and seek (the TimePosition to set, or nil)
--   Transport.preload(read, load)           -- reconcile the initial and changed NextAsset, returning refresh and cleanup
--   Transport.handAt(value) -- a finite published handoff stamp or nil
--   Transport.handDelay(at, now, dj)        -- remaining time on this client's music clock, nil for house, zero for decks
--   Transport.held(remaining, mark, seen)        -- whether a client holds its copy stopped for a player DJ's hand-over
--                                             -- (SoundSync's Handed_<zone>, Playlists.hand), and the mark it keeps:
--                                             -- seen is the copy's { start (TrackStart), asset } now; while handed it
--                                             -- holds, marking the track it had; after, it holds on while the copy
--                                             -- still shows that marked track (the release's new start not arrived
--                                             -- yet), and lets go (no mark) once either has changed
-- A client holds a paused copy stopped at PausedAt (seeking only past tolerance, as it does while playing). A playing
-- copy is started only while the clock is inside the track, from its start to its end, so one the server has stopped
-- is never started again past the end.
-- ModuleScript at ReplicatedStorage.DalbitSound.Transport. Mirror of studio/sound/client/Transport.luau in the project
-- folder.
local Transport = {}

-- a copy's track as a client sees it: its TrackStart (nil before one is set) and its asset
export type Mark = { start: number?, asset: string }

function Transport.at(start: number, pausedAt: number?, now: number): number
	return if pausedAt ~= nil then pausedAt else now - start
end

function Transport.pause(start: number, now: number, length: number): number
	return math.clamp(now - start, 0, length)
end

function Transport.resume(pausedAt: number, now: number): number
	return now - pausedAt
end

function Transport.seek(seconds: number, length: number): number
	return math.clamp(if seconds < 0 then length + seconds else seconds, 0, length)
end

function Transport.loadAt(start: number, length: number, lead: number, now: number): number
	return math.max(0, start + length - lead - now)
end

function Transport.nextStart(start: number, length: number): number
	return start + length
end

function Transport.pressAt(now: number, pressLead: number): number
	return now + pressLead
end

function Transport.nextAt(planned: number, now: number, pressLead: number): number
	return if now <= planned then planned else Transport.pressAt(now, pressLead)
end

function Transport.offset(start: number, now: number): number
	return math.max(0, now - start)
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

function Transport.preload(read: () -> (unknown, string), load: (string) -> () -> ()): (() -> (), () -> ())
	local loading: string? = nil
	local drop: (() -> ())? = nil
	local function clear()
		if drop ~= nil then
			drop()
			drop = nil
			loading = nil
		end
	end
	local function refresh()
		local nextAsset, current = read()
		if type(nextAsset) ~= "string" or nextAsset == "" or nextAsset == current then
			clear()
		elseif loading ~= nextAsset then
			clear()
			loading = nextAsset
			drop = load(nextAsset)
		end
	end
	refresh()
	return refresh, clear
end

function Transport.handAt(value: unknown): number?
	return if type(value) == "number" and math.abs(value) < math.huge then value else nil
end

function Transport.handDelay(at: unknown, now: number, dj: boolean): number?
	local stamp = Transport.handAt(at)
	if stamp == nil then
		return nil
	end
	return if dj then 0 else math.max(0, stamp - now)
end

function Transport.held(remaining: number?, mark: Mark?, seen: Mark): (boolean, Mark?)
	-- A change of clock mode can move us back into the lead. The house still owns that interval.
	if remaining ~= nil and remaining > 0 then
		return false, nil
	end
	if remaining == 0 then
		return true, if mark ~= nil then mark else seen
	end
	if mark ~= nil and mark.start == seen.start and mark.asset == seen.asset then
		return true, mark
	end
	return false, nil
end

function Transport.client(s: State): (boolean, boolean, number?)
	if type(s.start) ~= "number" or not s.ready then
		return false, false, nil
	end
	local at = Transport.at(s.start, s.pausedAt, s.now)
	local seek = if math.abs(s.position - at) > s.tolerance then at else nil
	if s.pausedAt ~= nil then
		return s.playing, false, seek
	end
	-- inside the track: from its start to its end (TimeLength is 0 until it is known)
	if at < 0 or (s.length > 0 and at >= s.length) then
		return false, false, nil
	end
	return false, not s.playing, seek
end

return Transport
